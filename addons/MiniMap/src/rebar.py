# Rebuild a zone's walk file so routes can't cross the dark wall lines drawn on the map picture.
# usage: rebar.py <LSB .nav> <map bmp> <out .nav>   (Abyssea - Attohwa: map 53551, scale 1, offset -264 -272)
import sys,collections,numpy as np,cv2
sys.path.insert(0,'/home/claude/nav')
from navpack import build,pack
Q=2
TOL=float(sys.argv[4]) if len(sys.argv)>4 else 3
def lines(m):
    # the dark ink lines (walls, cliff edges): darker than the paper around them
    g=cv2.cvtColor(m,cv2.COLOR_BGR2GRAY)
    bh=cv2.morphologyEx(g,cv2.MORPH_BLACKHAT,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(11,11)))
    b=m[...,0].astype(int);gg=m[...,1].astype(int);r=m[...,2].astype(int)
    line=((bh>28)&(r-b<110)).astype(np.uint8)
    # not the map grid or label pointer lines (long and dead straight)
    for k in ((1,60),(60,1)):
        line[cv2.morphologyEx(line,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_RECT,k))>0]=0
    hl=cv2.HoughLinesP(line*255,1,np.pi/360,60,minLineLength=45,maxLineGap=3)
    if hl is not None:
        for x1,y1,x2,y2 in hl.reshape(-1,4): cv2.line(line,(int(x1),int(y1)),(int(x2),int(y2)),0,3)
    # the conflux/portal markers (purple) hide the lines under them: count the whole marker as wall (you can still walk
    # to the conflux itself: a walk may end inside a wall piece)
    pur=((b>gg+40)&(r>gg+30)).astype(np.uint8)
    n_,lab_,st_,_=cv2.connectedComponentsWithStats(pur,connectivity=8)
    pur[np.isin(lab_,np.flatnonzero(st_[:,cv2.CC_STAT_AREA]<20))]=0
    pur=cv2.dilate(pur,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(7,7)))
    line=cv2.morphologyEx(line,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(3,3)))
    n,lab,st,_=cv2.connectedComponentsWithStats(line,connectivity=8)
    line[np.isin(lab,np.flatnonzero(st[:,cv2.CC_STAT_AREA]<25))]=0
    line[pur>0]=1
    return line
VL,P,L,J=build(sys.argv[1])
A=np.array(VL)
sgn=0
for p in P[:200]:
    s=0
    for i in range(len(p)):
        a,b=VL[p[i]],VL[p[(i+1)%len(p)]];s+=a[0]*b[1]-b[0]*a[1]
    sgn+=np.sign(s)
CCW=sgn>0
C=2  # cell = 1 yalm = 2 half-yalm units
x0=int(A[:,0].min())//C*C-C; x1=int(A[:,0].max())//C*C+2*C
yt=int(A[:,1].max())//C*C+2*C; yb=int(A[:,1].min())//C*C-C
NX=(x1-x0)//C; NY=(yt-yb)//C
print('grid',NX,NY)
ID=np.full((NY,NX),-1,np.int32); H=np.full((NY,NX),np.nan,np.float32)
planes=[]
for i,p in enumerate(P):
    pts=A[p]
    M_=np.c_[pts[:,0],pts[:,1],np.ones(len(pts))].astype(float)
    sol,res,rk,_=np.linalg.lstsq(M_,pts[:,2].astype(float),rcond=None)
    pl=tuple(sol) if rk==3 else (0,0,pts[:,2].mean())
    pl=pl+(pts[:,2].min(),pts[:,2].max())
    planes.append(pl)
# draw polys: cell centre coords; draw bigger polys first so small ones (in overlaps) win? use height check instead
order=sorted(range(len(P)),key=lambda i:-abs(cv2.contourArea(A[P[i]][:,:2].astype(np.float32))))
cnt=np.zeros((NY,NX),np.uint8)
for i in order:
    pts=A[P[i]][:,:2].astype(np.float64)
    q=np.stack([(pts[:,0]-x0)/C-0.5,(yt-pts[:,1])/C-0.5],1)
    m=np.zeros((NY,NX),np.uint8)
    cv2.fillPoly(m,[np.round(q*16).astype(np.int32)],1,lineType=cv2.LINE_8,shift=4)
    ID[m>0]=i; cnt+=m
print('cells',int((ID>=0).sum()),'overlap',int((cnt>1).sum()))
# wall lines from the map picture
img=cv2.imread(sys.argv[2]);sc,ox,oy=1,-264,-272
line=lines(img)*255
# sample at every cell centre
cx=(x0+C*(np.arange(NX)+0.5))/Q; cy=(yt-C*(np.arange(NY)+0.5))/Q
mx=((sc/5*cx-ox)*4).astype(np.float32); my=((-sc/5*cy-oy)*4).astype(np.float32)
MX,MY=np.meshgrid(mx,my)
bar=cv2.remap(line,MX,MY,cv2.INTER_LINEAR)>100
import os
SL=np.array([np.hypot(p[0],p[1]) for p in planes]+[0])
slope=SL[ID]
MODE=os.environ.get('MODE','lines'); TH=float(os.environ.get('TH','0.8'))
print('slope pct',[round(float(np.percentile(slope[ID>=0],q)),2) for q in (50,90,95,99)])
if MODE=='slope': bar=slope>TH
elif MODE=='none': bar=np.zeros_like(bar)
elif MODE=='both': bar=bar&(cv2.dilate((slope>TH).astype(np.uint8),np.ones((5,5),np.uint8))>0)
WALL=bar.copy() if MODE=='soft' else None
if MODE=='soft': bar=np.zeros_like(bar)
walk=(ID>=0)&~bar
# leave out little bits
n,lab,st,_=cv2.connectedComponentsWithStats(walk.astype(np.uint8),connectivity=4)
small=np.isin(lab,np.flatnonzero(st[:,cv2.CC_STAT_AREA]<150))
walk&=~small
ID[~walk]=-1
print('walk cells',int(walk.sum()))
# rectangles of one poly each (wall cells in their own)
NP_=len(P)
RID=ID.copy()
if WALL is not None: RID[(ID>=0)&WALL]+=NP_
R=np.full((NY,NX),-1,np.int32);rects=[]
prev={}  # (c0,c1,id) -> rect index open from row above
for r in range(NY):
    row=RID[r];cur={}
    c=0
    ch=np.flatnonzero(np.diff(row))+1;st_=np.concatenate([[0],ch]);en=np.concatenate([ch,[NX]])
    for s,e in zip(st_,en):
        i=row[s]
        if i<0: continue
        k=(s,e,i)
        if k in prev: ri=prev[k];rects[ri][1]=r
        else: ri=len(rects);rects.append([r,r,s,e,i%NP_,i>=NP_])
        cur[k]=ri;R[r,s:e]=ri
    prev=cur
print('rects',len(rects))
V={};VL2=[]
def vid(x,y,h):
    k=(int(x),int(y),int(round(h)))
    if k not in V: V[k]=len(VL2);VL2.append(k)
    return V[k]
def hz(i,x,y):
    a,b,c,lo,hi=planes[i];return min(max(a*x+b*y+c,lo),hi)
P2=[]
for r0,r1,c0,c1,i,_w in rects:
    xa,xb=x0+C*c0,x0+C*c1; ya,yb_=yt-C*(r1+1),yt-C*r0
    cs=[(xa,ya),(xb,ya),(xb,yb_),(xa,yb_)]
    if not CCW: cs=cs[::-1]
    P2.append([vid(x,y,hz(i,x,y)) for x,y in cs])
# links between touching rectangles
ADJ=collections.defaultdict(set)
for a_,b_,_,_ in L: ADJ[a_].add(b_);ADJ[b_].add(a_)
HOPS=int(sys.argv[5]) if len(sys.argv)>5 else 1
def near(i,j):
    if i==j or j in ADJ[i]: return True
    if HOPS>1: return bool(ADJ[i]&ADJ[j])
    return False
REJ=[0]
def okh(ia,ib,x,y):
    ok=(HOPS>0 and near(ia,ib)) or abs(hz(ia,x,y)-hz(ib,x,y))<=TOL*Q
    if not ok: REJ[0]+=1
    return ok
links=[]
seg=collections.defaultdict(list)
a=R[:,:-1];b=R[:,1:];m=(a>=0)&(b>=0)&(a!=b)
for r,c in zip(*np.nonzero(m)):
    seg[('v',a[r,c],b[r,c],c+1)].append(r)
a=R[:-1,:];b=R[1:,:];m=(a>=0)&(b>=0)&(a!=b)
for r,c in zip(*np.nonzero(m)):
    seg[('h',a[r,c],b[r,c],r+1)].append(c)
for (k,ra,rb,line_),cells in seg.items():
    ia,ib=rects[ra][4],rects[rb][4]
    cells.sort();runs=[[cells[0],cells[0]]]
    for t in cells[1:]:
        if t==runs[-1][1]+1: runs[-1][1]=t
        else: runs.append([t,t])
    for lo,hi in runs:
        if k=='v':
            x=x0+C*line_;ya,yb_=yt-C*(hi+1),yt-C*lo
            if not(okh(ia,ib,x,ya) and okh(ia,ib,x,yb_)): continue
            # ra is west of rb; portal ends as seen leaving ra (left, right)
            pa=(vid(x,yb_,hz(ia,x,yb_)),vid(x,ya,hz(ia,x,ya)))
            pb=(vid(x,ya,hz(ib,x,ya)),vid(x,yb_,hz(ib,x,yb_)))
        else:
            y=yt-C*line_;xa,xb=x0+C*lo,x0+C*(hi+1)
            if not(okh(ia,ib,xa,y) and okh(ia,ib,xb,y)): continue
            # ra is north of rb
            pa=(vid(xa,y,hz(ia,xa,y)),vid(xb,y,hz(ia,xb,y)))
            pb=(vid(xb,y,hz(ib,xb,y)),vid(xa,y,hz(ib,xa,y)))
        if not CCW: pa=pa[::-1];pb=pb[::-1]
        links.append((ra,rb)+pa);links.append((rb,ra)+pb)
# jumps: carry over by where they start and land
def rect_at(x,y):
    c=int((x-x0)//C);r=int((yt-y)//C)
    if 0<=r<NY and 0<=c<NX and R[r,c]>=0: return R[r,c]
    for d in ((0,1),(1,0),(0,-1),(-1,0),(1,1),(-1,-1),(1,-1),(-1,1)):
        rr,cc=r+d[0],c+d[1]
        if 0<=rr<NY and 0<=cc<NX and R[rr,cc]>=0: return R[rr,cc]
jumps=[]
for pa,pb,va,vb in J:
    A_,B_=VL[va],VL[vb];ra,rb=rect_at(A_[0],A_[1]),rect_at(B_[0],B_[1])
    if ra is None or rb is None or ra==rb: continue
    jumps.append((ra,rb,vid(*A_),vid(*B_)))
# drop little pieces that no longer join anything
par=list(range(len(P2)))
def f(x):
    while par[x]!=x: par[x]=par[par[x]];x=par[x]
    return x
for a_,b_,_,_ in links+jumps: par[f(a_)]=f(b_)
gs=collections.Counter()
for k,(r0,r1,c0,c1,i,_w) in enumerate(rects): gs[f(k)]+=(r1-r0+1)*(c1-c0)
keep=[k for k in range(len(P2)) if gs[f(k)]>=200]
nid={o:n for n,o in enumerate(keep)}
P2=[P2[k] for k in keep]; rects=[rects[k] for k in keep]
links=[(nid[a_],nid[b_],x,y) for a_,b_,x,y in links if a_ in nid]
jumps=[(nid[a_],nid[b_],x,y) for a_,b_,x,y in jumps if a_ in nid and b_ in nid]
lut=np.full(len(par)+1,-1,np.int32);lut[keep]=np.arange(len(keep));R=np.where(R>=0,lut[R],-1)
print('rejected',REJ[0],'groups kept',len(set(f(k) for k in keep)),'of',len(gs))
# pack treats links that aren't shared edges as explicit ones
out=pack(VL2,P2,links,jumps)
pw=[k for k,rc in enumerate(rects) if rc[5]]
if pw:
    import struct
    ex=bytearray(b'PEN1');
    def vi(n):
        while n>=0x80: ex.append((n&0x7f)|0x80);n>>=7
        ex.append(n)
    vi(len(pw));last=0
    for k in pw: vi(k-last);last=k;ex.append(int(os.environ.get('PW','20')))
    out+=bytes(ex)
print('wall pieces',len(pw))
open(sys.argv[3],'wb').write(out)
print('verts',len(VL2),'polys',len(P2),'links',len(links),'jumps',len(jumps),'bytes',len(out))
np.save('/tmp/rebar_walk.npy',walk)
