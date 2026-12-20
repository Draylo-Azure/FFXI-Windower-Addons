# MiniMap: walk/<map file>.wlk, the "clearer paths" darkening for a map.
# 1. the walkable ground from the zone's nav file (LandSandBoat's navmesh), 4 pixels a map unit;
# 2. the walls drawn inside it on the map picture (pale blobs in outlines), found by colour;
# 3. hand fixes for what 2 misses (Attohwa's plateau);
# then per pixel: 0 ground (left as it is), 1 the edge just off it (darkest), 2 the rest (darkened).
# python3 walkmask.py <nav file> <map picture, 2048 x 2048, as MiniMap cuts it> <out.wlk> [zone]
# walkable ground of a zone (from MiniMap's nav file) drawn onto its map: 4 pixels a map unit (2048 x 2048)
import sys,struct
import numpy as np, cv2
sys.path.insert(0,'/home/claude/nav')
def read_nav(path):
    d=open(path,'rb').read();nv,np_,nl,nj=struct.unpack_from('<IIII',d,4);o=20
    def vint():
        nonlocal o;r=0;s=0
        while True:
            c=d[o];o+=1;r|=(c&0x7f)<<s
            if not c&0x80: return r
            s+=7
    def zz(): u=vint();return -(u>>1)-1 if u&1 else u>>1
    V=[];lx=ly=lz=0
    for i in range(nv): lx+=zz();ly+=zz();lz+=zz();V.append((lx/2,ly/2,lz/2))
    P=[];li=0
    for i in range(np_):
        c=d[o];o+=1;p=[]
        for k in range(c): li+=zz();p.append(li)
        P.append(p)
    return V,P
def mask(nav,rec,res=2048,floor=None):
    V,P=read_nav(nav);sc,ox,oy=rec[2],rec[3],rec[4];k=res/512
    m=np.zeros((res,res),np.uint8)
    for p in P:
        pts=np.array([[ (sc/5*V[a][0]-ox)*k, (-sc/5*V[a][1]-oy)*k ] for a in p],np.float32)
        cv2.fillPoly(m,[np.round(pts*8).astype(np.int32)],255,lineType=cv2.LINE_8,shift=3)
    # fill small holes (trees, rocks), smooth the edge a little
    m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
    inv=255-m;n,lab,st,_=cv2.connectedComponentsWithStats(inv,8)
    for i in range(1,n):
        if st[i,cv2.CC_STAT_AREA]<120: m[lab==i]=255
    return m
def classes(m):
    walk=m>0
    near=cv2.dilate(m,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))>0
    c=np.full(m.shape,2,np.uint8);c[near]=1;c[walk]=0
    return c
def pack(c):
    out=bytearray(b'MMW1'+struct.pack('<H',c.shape[0]))
    for row in c:
        ch=np.flatnonzero(np.diff(row.astype(np.int16)))+1
        starts=np.concatenate([[0],ch]);ends=np.concatenate([ch,[len(row)]])
        out+=struct.pack('<H',len(starts))
        for s,e in zip(starts,ends): out+=struct.pack('<BH',int(row[s]),int(e-s))
    return bytes(out)

def walls(img,m):
    lab=cv2.cvtColor(img,cv2.COLOR_BGR2Lab).astype(np.float32)
    L=cv2.GaussianBlur(lab[:,:,0],(0,0),2.0)
    ok=(m&(lab[:,:,0]>120)).astype(np.float32)
    bg=cv2.GaussianBlur(lab[:,:,0]*ok,(0,0),30)/np.maximum(cv2.GaussianBlur(ok,(0,0),30),1e-3)
    hi=(L-bg)>4
    line=cv2.cvtColor(img,cv2.COLOR_BGR2HSV)[:,:,2]<175
    # the map's grid lines are no walls' edges: long straight runs, left out
    lu=cv2.dilate(line.astype(np.uint8),np.ones((3,3),np.uint8))
    grid=cv2.morphologyEx(lu,cv2.MORPH_OPEN,np.ones((1,80),np.uint8))|cv2.morphologyEx(lu,cv2.MORPH_OPEN,np.ones((80,1),np.uint8))
    line&=~(cv2.dilate(grid,np.ones((3,3),np.uint8))>0)
    w=np.zeros(m.shape,bool)
    for dil,maxa in ((1,25000),(2,4000)):
        ln=cv2.dilate(line.astype(np.uint8),np.ones((dil*2+1,)*2,np.uint8))>0
        n,lb,st,_=cv2.connectedComponentsWithStats(((~ln)&m).astype(np.uint8),4)
        frac=np.bincount(lb.ravel(),weights=hi.ravel(),minlength=n)/np.maximum(st[:,4],1)
        ext=st[:,4]/np.maximum(st[:,2]*st[:,3],1)          # boxes cut out by the map's grid lines fill their box: not walls
        c=(frac>0.55)&(st[:,4]<maxa)&(st[:,4]>40);c[0]=False
        w|=cv2.dilate(c[lb].astype(np.uint8),np.ones((dil*2+1,)*2,np.uint8))>0
        if dil==1:
            # where an outline has a gap, a wall runs into the ground round it: there, go by the colour alone
            big=(st[:,4]>=maxa);big[0]=False
            p=(((L-bg)>7)&big[lb]).astype(np.uint8)
            p=cv2.morphologyEx(p,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(7,7)))
            p=cv2.morphologyEx(p,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
            n2,l2,s2,_=cv2.connectedComponentsWithStats(p,8)
            keep=s2[:,4]>=250;keep[0]=False
            w|=keep[l2]
    # big pale tops (a plateau): a softer test, but only for wide patches
    p=(((L-bg)>3)&m).astype(np.uint8)
    p=cv2.morphologyEx(p,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(15,15)))
    n,lb,st,_=cv2.connectedComponentsWithStats(p,8)
    keep=st[:,4]>=8000;keep[0]=False
    w|=keep[lb]
    # inside a ring of wall (the plateau): almost closed rings count, so close small gaps first, then fill what's inside
    wc=cv2.morphologyEx(w.astype(np.uint8),cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(25,25)))
    n,lb,st,_=cv2.connectedComponentsWithStats((1-wc)&m.astype(np.uint8),4)
    hole=(st[:,4]<30000)&(st[:,4]>2000);hole[0]=False
    w|=hole[lb]
    # ground shut in all round by a wall is the top of that wall
    n,lb,st,_=cv2.connectedComponentsWithStats((m&~w).astype(np.uint8),4)
    shut=(st[:,4]<5000);shut[0]=False
    edge=np.zeros(n,bool)
    ring=cv2.dilate(m.astype(np.uint8),np.ones((3,3),np.uint8))>0
    edge[np.unique(lb[ring&~m])]=False
    w|=shut[lb]&~w&m
    return w&m

FIXES={53551:[[(1260,1032),(1315,1030),(1368,1042),(1370,1120),(1364,1178),(1320,1178),(1280,1170),(1260,1150),(1257,1080)]]}
RECS={53551:(0,53551,1,-264,-272)}
if __name__=='__main__':
    nav,pic,out=sys.argv[1:4];fid=int(sys.argv[4]) if len(sys.argv)>4 else 53551
    m=mask(nav,RECS[fid])>0
    w=walls(cv2.imread(pic),m)
    for poly in FIXES.get(fid,[]):
        f=np.zeros(m.shape,np.uint8);cv2.fillPoly(f,[np.array(poly,np.int32)],1);w|=(f>0)&m
    near=cv2.dilate(m.astype(np.uint8)*255,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))>0
    c=np.full(m.shape,2,np.uint8);c[near]=1;c[m]=0;c[w]=2
    open(out,'wb').write(pack(c))
