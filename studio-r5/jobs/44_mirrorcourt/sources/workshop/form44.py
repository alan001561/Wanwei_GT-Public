"""镜花食府共用造型刀具。右手米制 +Y 上，前面朝 +Z。面序采用 Blender 的逆时针。"""
from math import sqrt,sin,cos,atan2,pi,tau,hypot
from dataclasses import dataclass
import json,struct,zlib,random
import numpy as np
from field44 import FIELDS,SRC,OUT,require_working_files

X=(1.,0.,0.)
Y=(0.,1.,0.)
Z=(0.,0.,1.)
O=(0.,0.,0.)
XYZ=(X,Y,Z)
def add(a,b):return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b):return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,b):return (a[0]*b,a[1]*b,a[2]*b)
def mix(a,b,t):return add(a,mul(sub(b,a),t))
def dot(a,b):return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(v):return sqrt(dot(v,v))
def norm(v):
    n=length(v)
    return mul(v,1/n) if n>1e-12 else O
def axes(v,ref=Y):
    y=norm(v)
    if abs(dot(y,ref))>.97:ref=Z if abs(dot(y,Z))<.96 else X
    x=norm(cross(y,ref))
    return x,y,cross(x,y)
def turn(a):return ((cos(a),0,-sin(a)),Y,(sin(a),0,cos(a)))
def roll(a):return ((cos(a),sin(a),0),(-sin(a),cos(a),0),Z)
def tilt(a):return (X,(0,cos(a),sin(a)),(0,-sin(a),cos(a)))
def tr(p,A):return add(add(mul(A[0],p[0]),mul(A[1],p[1])),mul(A[2],p[2]))
def combine(A,B):return tuple(tr(a,A) for a in B)
def place(o,p,A=XYZ):return add(o,tr(p,A))
def tint(m,a):
    return m[0],''.join('%02x'%min(255,max(0,round(v*a))) for v in bytes.fromhex(m[1]))
def pal(idx,h):return (idx,h)
STONE=(0,'9c9c90'); ASH=(0,'686f68'); MILK=(0,'ccc5aa'); DARK=(0,'424f53')
OAK=(1,'69392f'); VERM=(1,'963f31'); TEA=(1,'a06943'); WENGE=(1,'3c2928'); RED=(1,'b54b38')
PLASTER=(2,'dbd0b5'); TILE=(3,'345359'); RIDGE=(3,'527371')
GOLD=(4,'d7a257'); BRONZE=(4,'946033'); PATINA=(4,'4e8277')
SILK=(5,'de8563'); CYAN=(5,'3d8377'); PAPER=(5,'f4deb3')
CEL=(6,'93c1ad'); BLUE=(6,'285e67'); WHITE=(6,'dcd7bf'); INK=(6,'253d49')
JADE=(7,'347a53'); GREEN=(7,'669751'); MINT=(7,'90ac61'); ROSE=(7,'e67482'); PETAL=(7,'ffdcca')
CAKE=(8,'f3d7a0'); YOLK=(8,'d99239'); SEED=(8,'cbd17c'); FILL=(8,'843c49')
ROCK=(9,'566464'); LIME=(9,'80887e'); ROAD=(10,'878b80'); MOSS=(11,'6e864b')
GRIT=(12,'8a785b'); PEARL=(13,'c9dfc0'); GLOW=(14,'ffc277'); BARK=(15,'634639')
class Geo:
    def __init__(self,lod):
        self.lod=lod
        self.hi=lod==0
        self.fine=lod<2
        self.v=[];self.t=[];self.f=[];self.g=[]
        self.part='胎体'
        self.socket={}
        self.mats={}
        self.hit=[]
    def n(self,a,b,c):return (a,b,c)[self.lod]
    def group(self,name):self.part=name
    def pin(self,name,pos,direction=Z):self.socket[name]=[pos,direction]
    def hull(self,o,d,a=0):
        self.hit.append([o,d,a])
    def point(self,p,uv,m,bright=1.0):
        key=m
        if key not in self.mats:
            k=FIELDS[m[0]]
            self.mats[key]=(tuple(i/255 for i in bytes.fromhex(m[1]))+(m[0]/15,),1/k[2],1/k[3])
        rgba,tx,ty=self.mats[key]
        if bright!=1.0:rgba=tuple(min(1,q*bright) for q in rgba[:3])+(rgba[3],)
        self.v.append((*p,uv[0]*tx,uv[1]*ty,*rgba))
        self.t.append(m)
        return len(self.v)-1
    def face(self,a,b,c,rev=False):
        self.f.append((a,c,b) if rev else (a,b,c))
        self.g.append(self.part)
    def fan(self,pts,m,normal,uv_axes=None):
        if len(pts)<3:return
        p=tuple(sum(x)/len(pts) for x in zip(*pts))
        if uv_axes is None: uv_axes=axes(normal)
        rev=dot(normal,cross(sub(pts[0],p),sub(pts[1],p)))<0
        def vert(pt):
            return self.point(pt,(dot(pt,uv_axes[0]),dot(pt,uv_axes[2])),m)
        if len(pts)==4:
            a,b,c,d=map(vert,pts)
            self.face(a,b,c,rev);self.face(a,c,d,rev)
        else:
            a=vert(p)
            vs=list(map(vert,pts))
            for j,b in enumerate(vs):self.face(a,b,vs[(j+1)%len(vs)],rev)
    def quad(self,a,b,c,d,m,normal=None,uv=None,light=(1,1,1,1)):
        if uv is None:
            s=length(sub(a,b)); t=length(sub(b,c)); uv=((0,0),(s,0),(s,t),(0,t))
        rev=normal is not None and dot(normal,cross(sub(b,a),sub(c,a)))<0
        x,y,z,w=(self.point(p,q,m,t) for p,q,t in zip((a,b,c,d),uv,light))
        self.face(x,y,z,rev);self.face(x,z,w,rev)
    def grid(self,rows,m,size=(1,1),rev=False,shade=None,uv=None):
        h,w=len(rows)-1,len(rows[0])-1
        inds=[]
        for j,row in enumerate(rows):
            line=[]
            for i,p in enumerate(row):
                duv=(i/w*size[0],j/h*size[1]) if uv is None else uv(i/w,j/h)
                a=1 if not shade else shade(i/w,j/h)
                line.append(self.point(p,duv,m,a))
            inds.append(line)
        for j in range(h):
            for i in range(w):
                a,b=inds[j][i:i+2]
                d,c=inds[j+1][i:i+2]
                self.face(a,d,c,rev);self.face(c,b,a,rev)
    def box(self,o,d,m,b=0,A=XYZ):
        rx,ry,rz=(q*.5 for q in d)
        b=min(b,rx*.83,ry*.83,rz*.83) if self.hi else 0
        shape=[(1,1),(-1,1),(-1,-1),(1,-1)]
        def ring(y,off):
            return [place(o,((rx-off)*x,y,(rz-off)*z),A) for x,z in shape]
        rows=([ring(-ry,b),ring(-ry+b,0),ring(ry-b,0),ring(ry,b)] if b else [ring(-ry,0),ring(ry,0)])
        self.fan(rows[0],m,mul(A[1],-1),A)
        self.fan(rows[-1],m,A[1],A)
        for j in range(len(rows)-1):
            for i in range(4):
                k=(i+1)%4
                self.quad(rows[j][i],rows[j][k],rows[j+1][k],rows[j+1][i],m,mul(cross(sub(rows[j][k],rows[j][i]),A[1]),-1))
    def beam(self,p,q,w,h,m,b=0,ref=Y):
        v=sub(q,p)
        self.box(mix(p,q,.5),(w,length(v),h),m,b,axes(v,ref))
    def lathe(self,o,prof,m,n=None,A=XYZ,caps=True,ripple=None,ratio=1):
        n=n or self.n(20,12,7)
        rmax=max(r for y,r in prof)
        rows=[]
        for j,(y,r) in enumerate(prof):
            row=[]
            for i in range(n+1):
                t=tau*i/n
                r1=max(.00004,r)*(ripple(t,j) if ripple else 1)
                row.append(place(o,(cos(t)*r1,y,sin(t)*r1*ratio),A))
            rows.append(row)
        self.grid(rows,m,(tau*rmax,sum(hypot(a-c,b-d) for (a,b),(c,d) in zip(prof,prof[1:]))))
        if caps:
            self.fan(rows[0][:-1],m,mul(A[1],-1),A)
            self.fan(rows[-1][:-1],m,A[1],A)
    def rod(self,p,q,r,m,r2=None,n=None):
        v=sub(q,p)
        if length(v)<.0001:return
        self.lathe(p,[(0,r),(length(v),r2 if r2 is not None else r)],m,n or self.n(10,7,5),axes(v))
    def sphere(self,o,r,m,A=XYZ,n=None,bands=None):
        n=n or self.n(14,9,6);bands=bands or self.n(8,5,4)
        rx,ry,rz=(r,r,r) if isinstance(r,(float,int)) else r
        self.lathe(o,[(sin(t)*ry,cos(t)*rx) for t in (pi*(j/bands-.5) for j in range(bands+1))],m,n,A,False,ratio=rz/rx)
    def torus(self,o,r,w,m,A=XYZ,n=None,ratio=1,section=None):
        n=n or self.n(24,14,8)
        k=section or self.n(7,5,4)
        self.lathe(o,[(sin(tau*j/k)*w,r+cos(tau*j/k)*w) for j in range(k+1)],m,n,A,False,ratio=ratio)
    def cord(self,line,r,m,n=None):
        rings=[]
        n=n or self.n(7,5,4)
        ref=Y
        dist=0
        for j,p in enumerate(line):
            unit=norm(sub(line[min(j+1,len(line)-1)],line[max(0,j-1)]))
            A=axes(unit,ref);ref=A[2]
            if j:dist+=length(sub(p,line[j-1]))
            w=r[j] if isinstance(r,list) else r
            rings.append([place(p,(w*cos(i*tau/n),0,w*sin(i*tau/n)),A) for i in range(n+1)])
        self.grid(rings,m,(tau*(r[0] if isinstance(r,list) else r),dist))
    def leaf(self,o,d,w,m,arch=.16,curl=.1,spin=0):
        # 纵向收尖、两侧卷曲，包含正反面可见的连续中脊。
        v=norm(d); r=norm(cross(Y,v))
        if length(r)<.1:r=X
        u=norm(cross(v,r)); r=add(mul(r,cos(spin)),mul(u,sin(spin)));u=norm(cross(v,r))
        nx,ny=self.n(6,4,2),self.n(9,5,3)
        rows=[]
        for j in range(ny+1):
            t=j/ny
            width=max(.003,sin(pi*t)**.69)*w
            p=add(add(o,mul(d,t)),mul(u,arch*sin(t*pi)))
            rows.append([add(add(p,mul(r,a*width)),mul(u,width*(abs(a)*curl-.055*(1-abs(a))))) for a in (2*i/nx-1 for i in range(nx+1))])
        self.grid(rows,m,(1,1),shade=lambda s,t:.69+.31*t+.065*abs(2*s-1),uv=lambda s,t:((s-.5)*FIELDS[m[0]][2],t*FIELDS[m[0]][3]))
    def arrays(self):
        v=np.array(self.v,dtype='<f4')
        fi=np.array(self.f,dtype='<i4')
        pos=v[:,:3]
        a,b,c=pos[fi].transpose(1,0,2)
        fn=np.cross(b-a,c-a)
        keep=np.sum(fn*fn,axis=1)>1.e-19
        fi=fi[keep]; fn=fn[keep]
        normal=np.zeros_like(pos)
        for j in range(3):np.add.at(normal,fi[:,j],fn)
        ln=np.linalg.norm(normal,axis=1)
        normal[ln<1.e-12]=(0,1,0)
        normal/=np.linalg.norm(normal,axis=1)[:,None]
        assert np.isfinite(v).all() and np.isfinite(normal).all()
        return v,normal,fi,keep
    def packed(self):
        v,n,f,keep=self.arrays()
        p=v[:,:3]
        data=b''.join((p.tobytes(),n.tobytes(),v[:,3:5].tobytes(),v[:,5:].tobytes(),f[:,[0,2,1]].tobytes()))
        meta={"vertices":len(v),"triangles":len(f),"bytes":len(data),
              "min":p.min(axis=0).round(6).tolist(),"max":p.max(axis=0).round(6).tolist()}
        return zlib.compress(data,5),meta

items={}
def model(code,name,usage):
    def register(f):
        items[code]=(name,usage,f)
        return f
    return register
def write_catalog():
    require_working_files(OUT/'44_forms.m44',OUT/'44_catalog.json')
    lib={}
    OUT.mkdir(parents=True,exist_ok=True)
    with (OUT/'44_forms.m44').open('wb') as file:
        file.write(b'M44G')
        for code,(name,usage,make) in items.items():
            record={"name":name,"use":usage,"lod":[]}
            for lod in range(3):
                g=Geo(lod)
                make(g)
                if lod==0:
                    record.update({"sockets":g.socket,"boxes":g.hit,
                        "materials":sorted({FIELDS[m[0]][0]+'/'+m[1] for m in g.t}),
                        "groups":list(dict.fromkeys(g.g))})
                part,meta=g.packed()
                meta.update({"offset":file.tell(),"compressed":len(part)})
                record["lod"].append(meta)
                file.write(part)
            counts=[s["triangles"] for s in record["lod"]]
            print(f'{code:16s}',name,*counts,'√' if counts[0]>counts[1]>counts[2] else '需查简化')
            lib[code]=record
    (OUT/'44_catalog.json').write_text(json.dumps(lib,ensure_ascii=False,indent=1),encoding='utf8')
    print('独立款',len(lib),'模型档',3*len(lib),'压缩字节',(OUT/'44_forms.m44').stat().st_size)
