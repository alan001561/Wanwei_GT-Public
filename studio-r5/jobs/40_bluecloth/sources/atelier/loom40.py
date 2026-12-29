"""以米为单位的独立器物工坊。Y 向上，Z 向南，表面以右手法线记载。
直接写入结构与顶点通道。Godot 导入步骤反转绕序，Blender 保留可编辑分件。
"""
import json,math,struct
from pathlib import Path
from math import pi,cos,sin,sqrt,hypot
from collections import OrderedDict

BASE=Path(__file__).resolve().parents[2]
TEMP=BASE/".local"/"40_models"
TEMP.mkdir(exist_ok=True,parents=True)
TAU=2*pi
UP=(0.,1.,0.)
Z=(0.,0.,1.)
X=(1.,0.,0.)
ZERO=(0.,0.,0.)
def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,k): return (a[0]*k,a[1]*k,a[2]*k)
def mix(a,b,k): return add(mul(a,1.-k),mul(b,k))
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(a): return sqrt(dot(a,a))
def norm(a,fallback=UP):
    n=length(a)
    return mul(a,1./n) if n>1e-10 else fallback
def polar(r,t,y=0.): return (cos(t)*r,y,sin(t)*r)
def plane(tangent):
    x=norm(cross(tangent,UP if abs(tangent[1])<.95 else Z))
    return x,cross(tangent,x)

class Part:
    def __init__(self,mat,name):
        self.mat,self.name=mat,name
        self.vertices=[]
        self.indices=[]
    def point(self,p,n,uv,weights=(0.,0.)):
        self.vertices.append((*p,*norm(n),*uv,*weights))
        return len(self.vertices)-1
    def tri(self,a,b,c):
        p,q,r=[self.vertices[i] for i in (a,b,c)]
        n=cross(sub(q,p),sub(r,p))
        if dot(n,n)<1e-20:return
        nv=add(add(p[3:6],q[3:6]),r[3:6])
        if dot(n,nv)<0.: b,c=c,b
        self.indices.extend((a,b,c))
    def face(self,a,b,c,d):
        self.tri(a,b,c)
        self.tri(a,c,d)

class Model:
    def __init__(self,key,title,family,low):
        self.key,self.title,self.family,self.low=key,title,family,low
        self.parts=OrderedDict()
        self.hooks={}
        self.data={}
        self.current="器身"
        self.weights=lambda p:(0.,0.)
    def part(self,tag):
        self.current=tag
    def channel(self,mat):
        key=(self.current,mat)
        if key not in self.parts:self.parts[key]=Part(mat,self.current)
        return self.parts[key]
    def hook(self,key,position):
        self.hooks[key]=[round(q,6) for q in position]
    def surface(self,mat,nu,nv,fn,direction=1,smooth=True,uv=lambda u,v:(u,v),wrap=False,weights=None):
        # 面片用于荷瓣、瓦脊、折扇和绢帐。边沿可给独立的开合系数。
        ch=self.channel(mat)
        arr=[[fn(i/nu,j/nv) for i in range(nu+1)] for j in range(nv+1)]
        if smooth:
            first=len(ch.vertices)
            for j,row in enumerate(arr):
                for i,p in enumerate(row):
                    du=sub(row[i+1 if i<nu else (1 if wrap else nu)],row[i-1 if i>0 else (nu-1 if wrap else 0)])
                    dv=sub(arr[min(j+1,nv)][i],arr[max(j-1,0)][i])
                    n=norm(cross(du,dv))
                    w=weights(i/nu,j/nv) if weights else self.weights(p)
                    ch.point(p,mul(n,direction),uv(i/nu,j/nv),w)
            for j in range(nv):
                for i in range(nu):
                    k=first+j*(nu+1)+i
                    ch.face(k,k+1,k+nu+2,k+nu+1)
        else:
            for j in range(nv):
                for i in range(nu):
                    a,b,c,d=arr[j][i],arr[j][i+1],arr[j+1][i+1],arr[j+1][i]
                    n=mul(norm(cross(sub(b,a),sub(d,a))),direction)
                    start=len(ch.vertices)
                    for p,ii,jj in ((a,i,j),(b,i+1,j),(c,i+1,j+1),(d,i,j+1)):
                        ch.point(p,n,uv(ii/nu,jj/nv),self.weights(p) if not weights else weights(ii/nu,jj/nv))
                    ch.face(start,start+1,start+2,start+3)
    def quad(self,mat,a,b,c,d,normal=None,uv=((0.,0.),(1.,0.),(1.,1.),(0.,1.))):
        ch=self.channel(mat)
        n=normal or norm(cross(sub(b,a),sub(c,a)))
        k=len(ch.vertices)
        for p,t in zip((a,b,c,d),uv):ch.point(p,n,t,self.weights(p))
        ch.face(k,k+1,k+2,k+3)
    def beam(self,mat,a,b,width,depth=None,roll=0.):
        if length(sub(a,b))<.00001:return
        t=norm(sub(b,a))
        x,y=plane(t)
        dx=mul(add(mul(x,cos(roll)),mul(y,sin(roll))),width*.5)
        dy=mul(add(mul(y,cos(roll)),mul(x,-sin(roll))),(depth or width)*.5)
        corners=[add(mul(dx,i),mul(dy,j)) for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]
        for i in range(4):
            j=(i+1)%4
            self.quad(mat,add(a,corners[i]),add(a,corners[j]),add(b,corners[j]),add(b,corners[i]),norm(add(corners[i],corners[j])))
        for p,n in ((a,mul(t,-1.)),(b,t)):
            self.quad(mat,*(add(p,c) for c in corners),n)
    def disk(self,mat,p,r,n=UP,sides=None):
        if r<1e-6:return
        sides=sides or (8 if self.low else 20)
        x,y=plane(n)
        ch=self.channel(mat)
        center=ch.point(p,n,(.5,.5),self.weights(p))
        for i in range(sides+1):
            a=TAU*i/sides
            d=add(mul(x,cos(a)),mul(y,sin(a)))
            b=add(p,mul(d,r))
            ch.point(b,n,(.5+.5*cos(a),.5+.5*sin(a)),self.weights(b))
            if i>0:ch.tri(center,center+i,center+i+1)
    def pipe(self,mat,path,r,sides=None,caps=True,closed=False):
        if len(path)<2:return
        n=sides or (4 if self.low else 7)
        ch=self.channel(mat)
        first=len(ch.vertices)
        length_uv=0.
        x=None
        for j,p in enumerate(path):
            t=norm(sub(path[j+1 if j+1<len(path) else (1 if closed else j)],path[j-1 if j>0 else (-2 if closed else 0)]))
            if x is None:x,y=plane(t)
            else:
                x=norm(sub(x,mul(t,dot(t,x))),plane(t)[0])
                y=cross(t,x)
            if j:length_uv+=length(sub(path[j],path[j-1]))
            radius=r[j] if isinstance(r,(list,tuple)) else r
            for i in range(n+1):
                a=TAU*i/n
                normal=add(mul(x,cos(a)),mul(y,sin(a)))
                b=add(p,mul(normal,radius))
                ch.point(b,normal,(i/n,length_uv*2),self.weights(b))
            if j>0:
                for i in range(n):
                    k=first+(j-1)*(n+1)+i
                    ch.face(k,k+1,k+n+2,k+n+1)
        if caps and not closed:
            self.disk(mat,path[0],r[0] if isinstance(r,(list,tuple)) else r,norm(sub(path[0],path[1])),n)
            self.disk(mat,path[-1],r[-1] if isinstance(r,(list,tuple)) else r,norm(sub(path[-1],path[-2])),n)
    def lathe(self,mat,profile,p=ZERO,segments=None,warp=None,smooth=True,caps=False,repeat=1.,phase=0.):
        count=segments or (10 if self.low else 28)
        def point(u,v):
            h,rad=profile[round(v*(len(profile)-1))]
            angle=TAU*u+phase
            pos=polar(rad,angle,h)
            if warp:pos=warp(pos,angle,v)
            return add(p,pos)
        self.surface(mat,count,len(profile)-1,point,-1,smooth,lambda u,v:(repeat*u,1.-v),True)
        if caps:
            self.disk(mat,add(p,(0.,profile[0][0],0.)),profile[0][1],(0.,-1.,0.),count)
            self.disk(mat,add(p,(0.,profile[-1][0],0.)),profile[-1][1],UP,count)
    def bead(self,mat,p,r,sides=None,steps=None):
        rx,ry,rz=r if isinstance(r,(list,tuple)) else (r,r,r)
        def surf(u,v):
            a,b=TAU*u,(v-.5)*pi*.997
            return add(p,(rx*cos(a)*cos(b),ry*sin(b),rz*sin(a)*cos(b)))
        self.surface(mat,sides or (6 if self.low else 12),steps or (4 if self.low else 8),surf,-1,True,wrap=True)
    def ring(self,mat,p,r,wire,count=None,axis=UP,sides=None):
        n=count or (10 if self.low else 26)
        x,y=plane(norm(axis))
        path=[add(p,add(mul(x,cos(i*TAU/n)*r),mul(y,sin(i*TAU/n)*r))) for i in range(n+1)]
        self.pipe(mat,path,wire,sides or (4 if self.low else 6),False,True)
    def export(self,stream):
        parts=[]
        lo=[float("inf")]*3
        hi=[-float("inf")]*3
        tris=0
        for ch in self.parts.values():
            if not ch.indices:continue
            offset=stream.tell()
            raw=bytearray(len(ch.vertices)*40)
            pack=struct.Struct("<10f").pack_into
            for i,v in enumerate(ch.vertices):
                if not all(math.isfinite(f) for f in v): raise ValueError(self.key)
                for j in range(3):lo[j],hi[j]=min(lo[j],v[j]),max(hi[j],v[j])
                pack(raw,i*40,*v)
            stream.write(raw)
            stream.write(struct.pack("<%di"%len(ch.indices),*ch.indices))
            parts.append({"mat":ch.mat,"part":ch.name,"offset":offset,"points":len(ch.vertices),"indices":len(ch.indices)})
            tris+=len(ch.indices)//3
        return dict(key=self.key,title=self.title,family=self.family,low=self.low,parts=parts,hooks=self.hooks,traits=self.data,triangles=tris,
                    bounds=[[round(v,6) for v in p] for p in (lo,hi)])

def export_all(factories):
    index=[]
    stats=[]
    with (TEMP/'40_arrays.bin').open("wb") as file:
        for factory in factories:
            high,low=[factory(detail).export(file) for detail in (False,True)]
            index.extend((high,low))
            if high['hooks']!=low['hooks']: raise ValueError("挂点不一致："+high['key'])
            if low['triangles']>=high['triangles']: raise ValueError("简化无效："+high['key'])
            size=[round(b-a,4) for a,b in zip(*high["bounds"])]
            print(high["key"],high["title"],high["triangles"],low["triangles"],size)
            stats.append({k:v for k,v in high.items() if k not in ('parts','low')})
            stats[-1]["size"]=size
            stats[-1]["low_triangles"]=low["triangles"]
            stats[-1]["mats"]=sorted(set(s["mat"] for s in high["parts"]))
    (TEMP/'40_models.json').write_text(json.dumps(index,ensure_ascii=False,separators=(',',':')),encoding='utf8')
    (BASE/'sources'/'design'/'40_models.json').write_text(json.dumps(stats,indent=2,ensure_ascii=False),encoding='utf8')
    print("单件",len(stats),"高档三角",sum(i['triangles'] for i in stats),"低档三角",sum(i["low_triangles"] for i in stats))
