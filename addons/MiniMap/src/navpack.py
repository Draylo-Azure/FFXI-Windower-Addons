# LandSandBoat navmesh (.nav) -> MiniMap walk file (nav/<zone>.nav)
# format 'MMN1': all little-endian
#   u32 nverts, u32 npolys, u32 nlinks, u32 njumps
#   verts: per vert zigzag-varint deltas of x, y, height (in half yalms; x east, y north, height like Windower's z)
#   polys: per poly u8 count, then zigzag-varint delta of each vertex index from the last one written
#   links (edges between polys that don't share both corners): varint a, varint b, varint va, varint vb (portal ends)
#   jumps (one-way drops/jumps): varint from poly, varint to poly, varint va, varint vb (take-off, landing)
# polys sharing an edge (same two corners, opposite way round) are joined by the reader itself
import sys,struct,math,collections
Q=2.0
def rd(path):
    d=open(path,'rb').read()
    nt=struct.unpack_from('<i',d,8)[0];o=40;tiles=[]
    for i in range(nt):
        if o+8>len(d): break
        size=struct.unpack_from('<i',d,o+4)[0];t=d[o+8:o+8+size];o+=8+size
        if not size: break
        h=struct.unpack_from('<15i',t,0)
        pc,vc,ml,dm,dv,dt,bv,oc,ob=h[6],h[7],h[8],h[9],h[10],h[11],h[12],h[13],h[14]
        verts=struct.unpack_from('<%df'%(vc*3),t,100)
        polys=[];p=100+vc*12
        for k in range(pc):
            vs=struct.unpack_from('<6H',t,p+4);ns=struct.unpack_from('<6H',t,p+16);n=t[p+30];at=t[p+31]
            polys.append((vs[:n],ns[:n],at>>6));p+=32
        p+=ml*12+dm*12+dv*12+dt*4+bv*16
        cons=[]
        for k in range(oc):
            f=struct.unpack_from('<7f',t,p);fl=t[p+30];cons.append((f[0:3],f[3:6],f[6],fl&1));p+=36
        tiles.append((verts,polys,cons))
    return tiles
def W(v): return (round(v[0]*Q),round(-v[2]*Q),round(-v[1]*Q))
def build(path,minarea=150):
    T=rd(path)
    V={};VL=[]
    def vid(k):
        if k not in V: V[k]=len(VL);VL.append(k)
        return V[k]
    P=[];links=[];border=[];cons=[]
    for verts,polys,cc in T:
        idx=[vid(W(verts[i:i+3])) for i in range(0,len(verts),3)]
        loc={}
        for k,(vs,ns,ty) in enumerate(polys):
            if ty==1: continue
            p=[idx[a] for a in vs]
            # drop corners that merged together
            q=[]
            for a in p:
                if not q or q[-1]!=a: q.append(a)
            if len(q)>1 and q[0]==q[-1]: q.pop()
            if len(q)<3: continue
            loc[k]=len(P);P.append(q)
        for k,(vs,ns,ty) in enumerate(polys):
            if k not in loc: continue
            pi=loc[k];n=len(vs)
            for e in range(n):
                a,b=idx[vs[e]],idx[vs[(e+1)%n]]
                if a==b: continue
                if ns[e]&0x8000: border.append((pi,a,b))
                elif ns[e] and (ns[e]-1) in loc: links.append((pi,loc[ns[e]-1],a,b))
        cons+=cc
    E={}
    for pi,a,b in border: E.setdefault((min(a,b),max(a,b)),[]).append((pi,a,b))
    rest=[]
    for k,l in E.items():
        if len(l)==2 and l[0][1]==l[1][2]:
            (p1,a1,b1),(p2,a2,b2)=l;links.append((p1,p2,a1,b1));links.append((p2,p1,a2,b2))
        else: rest+=l
    L=collections.defaultdict(list)
    for pi,a,b in rest:
        A,B=VL[a],VL[b]
        if A[0]==B[0]: L[('x',A[0])].append((pi,a,b,1))
        elif A[1]==B[1]: L[('y',A[1])].append((pi,a,b,0))
    for key,l in L.items():
        for i in range(len(l)):
            for j in range(i+1,len(l)):
                p1,a1,b1,ax=l[i];p2,a2,b2,_=l[j]
                if p1==p2: continue
                s1=sorted((VL[a1][ax],VL[b1][ax]));s2=sorted((VL[a2][ax],VL[b2][ax]))
                lo,hi=max(s1[0],s2[0]),min(s1[1],s2[1])
                if hi-lo<1: continue
                def h(a,b,t):
                    A,B=VL[a],VL[b];d=B[ax]-A[ax];return A[2]+(B[2]-A[2])*((t-A[ax])/d if d else 0)
                if abs(h(a1,b1,lo)-h(a2,b2,lo))>4 or abs(h(a1,b1,hi)-h(a2,b2,hi))>4: continue
                def pt(t,a,b):
                    A=list(VL[a]);A[ax]=t;A[2]=round(h(a,b,t));return vid(tuple(A))
                x,y=pt(lo,a1,b1),pt(hi,a1,b1)
                links.append((p1,p2,x,y));links.append((p2,p1,y,x))
    # where the drops/jumps start and land
    G=collections.defaultdict(list);C=8*Q
    for i,p in enumerate(P):
        xs=[VL[a][0] for a in p];ys=[VL[a][1] for a in p]
        for gx in range(int(min(xs)//C),int(max(xs)//C)+1):
            for gy in range(int(min(ys)//C),int(max(ys)//C)+1): G[(gx,gy)].append(i)
    def inside(x,y,p):
        c=False;n=len(p)
        for i in range(n):
            x1,y1=VL[p[i]][:2];x2,y2=VL[p[(i+1)%n]][:2]
            if (y1>y)!=(y2>y) and x<(x2-x1)*(y-y1)/(y2-y1)+x1: c=not c
        return c
    def height(x,y,p):
        # plane through the first three corners
        A,B,Cc=VL[p[0]],VL[p[1]],VL[p[2]]
        ux,uy,uz=B[0]-A[0],B[1]-A[1],B[2]-A[2];vx,vy,vz=Cc[0]-A[0],Cc[1]-A[1],Cc[2]-A[2]
        nz=ux*vy-uy*vx
        if not nz: return sum(VL[a][2] for a in p)/len(p)
        nx=uy*vz-uz*vy;ny=uz*vx-ux*vz
        return A[2]-(nx*(x-A[0])+ny*(y-A[1]))/nz
    def at(pt,r):
        x,y,z=pt;best=None
        for i in G.get((int(x//C),int(y//C)),()):
            if inside(x,y,P[i]):
                d=abs(height(x,y,P[i])-z)
                if d<=r*Q+2 and (best is None or d<best[0]): best=(d,i)
        return best and best[1]
    jumps=[]
    for s,e,rad,bi in cons:
        a,b=W(s),W(e);pa,pb=at(a,rad+1),at(b,rad+1)
        if pa is None or pb is None or pa==pb: continue
        va,vb=vid(a),vid(b)
        jumps.append((pa,pb,va,vb))
        if bi: jumps.append((pb,pa,vb,va))
    # leave out little islands nobody stands on
    par=list(range(len(P)))
    def f(x):
        while par[x]!=x: par[x]=par[par[x]];x=par[x]
        return x
    for a,b,_,_ in links+jumps: par[f(a)]=f(b)
    def area(p):
        s=0
        for i in range(len(p)):
            A,B=VL[p[i]],VL[p[(i+1)%len(p)]];s+=A[0]*B[1]-B[0]*A[1]
        return abs(s)/2/Q/Q
    ar=collections.Counter()
    for i,p in enumerate(P): ar[f(i)]+=area(p)
    keep=[i for i in range(len(P)) if ar[f(i)]>=minarea]
    nid={o:n for n,o in enumerate(keep)}
    P2=[P[i] for i in keep]
    links=[(nid[a],nid[b],x,y) for a,b,x,y in links if a in nid and b in nid]
    jumps=[(nid[a],nid[b],x,y) for a,b,x,y in jumps if a in nid and b in nid]
    # renumber the corners in use, in order of first use
    vm={};VL2=[]
    def nv(a):
        if a not in vm: vm[a]=len(VL2);VL2.append(VL[a])
        return vm[a]
    P2=[[nv(a) for a in p] for p in P2]
    links=[(a,b,nv(x),nv(y)) for a,b,x,y in links];jumps=[(a,b,nv(x),nv(y)) for a,b,x,y in jumps]
    return VL2,P2,links,jumps
def zz(n): return (n<<1) if n>=0 else ((-n<<1)-1)
def vint(out,n):
    while n>=0x80: out.append((n&0x7f)|0x80);n>>=7
    out.append(n)
def pack(VL,P,links,jumps):
    se=set()
    for p in P:
        for i in range(len(p)): se.add((p[i],p[(i+1)%len(p)]))
    ext=sorted(set(l for l in links if not ((l[3],l[2]) in se and (l[2],l[3]) in se)))
    out=bytearray(struct.pack('<4sIIII',b'MMN1',len(VL),len(P),len(ext),len(jumps)))
    last=(0,0,0)
    for v in VL:
        for k in range(3): vint(out,zz(v[k]-last[k]))
        last=v
    li=0
    for p in P:
        out.append(len(p))
        for a in p: vint(out,zz(a-li));li=a
    for l in ext+sorted(jumps):
        for k in l: vint(out,k)
    return bytes(out)
if __name__=='__main__':
    import zlib
    VL,P,L,J=build(sys.argv[1]);b=pack(VL,P,L,J)
    print('verts',len(VL),'polys',len(P),'links',len(L),'jumps',len(J),'bytes',len(b),'z',len(zlib.compress(b,9)))
