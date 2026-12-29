"""玉乳飞瀑共用的工艺函数。模型以米制、+Y 向上保存，Blender 端映射 (x,-z,y)。
顶点第四分量为表面工艺索引。正面在此按右手法则，写入 Godot 时翻转绕序。
"""
from math import pi, tau, sqrt, sin, cos, atan2, floor, ceil, radians, dist
from random import Random
from struct import pack
from array import array
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
UP=(0,1,0)
X=(1,0,0)
Z=(0,0,1)
O=(0,0,0)
def add(a,b): return a[0]+b[0],a[1]+b[1],a[2]+b[2]
def sub(a,b): return a[0]-b[0],a[1]-b[1],a[2]-b[2]
def mul(a,k): return a[0]*k,a[1]*k,a[2]*k
def shift(a,x=0,y=0,z=0): return a[0]+x,a[1]+y,a[2]+z
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def unit(a): return mul(a,1/max(1e-12,sqrt(dot(a,a))))
def lerp(a,b,t): return add(a,mul(sub(b,a),t))
def yaw(a,t):
    return (cos(t)*a[0]+sin(t)*a[2],a[1],-sin(t)*a[0]+cos(t)*a[2])
def upturn(a): return (-a[1],a[0],a[2])
def rotz(a,t): return (cos(t)*a[0]-sin(t)*a[1],sin(t)*a[0]+cos(t)*a[1],a[2])
def pol(t,rad,y=0): return (rad*cos(t),y,rad*sin(t))
def palette(c,k=1.0):
    if isinstance(c,str): c=tuple(bytes.fromhex(c))
    return tuple(min(255,max(0,round(v*k))) for v in c[:3])
def mixcol(c,d,k): return tuple(round(a+(b-a)*k) for a,b in zip(palette(c),palette(d)))

SLATE,TRAV,WOOD,CORD,BRONZE,GLAZE,LIT,CLOTH,MOSS,CLAY,CURD,WET,CRYSTAL,LACQUER,LEAF,SHADE=range(1,17)
PINE="724740"
IRON="364451"
SUN="ffbe65"
TEAL="347b7a"
BRICK="b94b2c"
SILK="ffdc9c"
GOLD="e7a34d"
INK="263746"
REED="c28c52"
SHELL="efe6c0"
MINT="98daca"
JADE="428e8a"
FIR="30565b"

class Mesh:
    def __init__(self,name,shader="surface"):
        self.name=name
        self.shader=shader
        self.v=array('f')
        self.n=array('f')
        self.uv=array('f')
        self.color=bytearray()
        self.indices=array('I')

    def face(self,pts,c,k=SLATE,ref=None,uv=None,normals=None):
        n=cross(sub(pts[1],pts[0]),sub(pts[2],pts[0]))
        if dot(n,n)<1e-18: return
        n=unit(n)
        flip=ref is not None and dot(n,ref)<0
        if flip: n=mul(n,-1)
        if uv is None:
            axis=unit(sub(pts[1],pts[0]))
            side=cross(axis,n)
            uv=[(dot(sub(p,pts[0]),axis),dot(sub(p,pts[0]),side)) for p in pts]
        col=bytes((*palette(c),k))
        start=len(self.v)//3
        for j,p in enumerate(pts):
            self.v.extend(p)
            self.n.extend(n if normals is None else normals[j])
            self.uv.extend(uv[j])
            self.color.extend(col)
        for j in range(1,len(pts)-1):
            self.indices.extend((start,start+j,start+j+1) if flip else (start,start+j+1,start+j))

    def append(self,mesh,p=O,a=0,scale=1.0):
        ix=len(self.v)//3
        for j in range(0,len(mesh.v),3):
            self.v.extend(add(p,mul(yaw(mesh.v[j:j+3],a),scale)))
            self.n.extend(yaw(mesh.n[j:j+3],a))
        self.uv.extend(mesh.uv)
        self.color.extend(mesh.color)
        self.indices.extend(ix+i for i in mesh.indices)

    def dump(self,f):
        assert len(self.v)==len(self.n)==len(self.uv)*3//2==len(self.color)*3//4
        for data in (self.v,self.n,self.uv,self.color,self.indices):
            raw=bytes(data)
            f.write(pack('<I',len(raw)))
            f.write(raw)

def strip(m,a,b,c,k,center=None,wrap=False,uv0=0,uv1=1):
    for j in range(len(a) if wrap else len(a)-1):
        i=(j+1)%len(a)
        pts=[a[j],a[i],b[i],b[j]]
        ref=None if center is None else sub(lerp(pts[0],pts[2],.5),center)
        s=j/len(a)
        e=(j+1)/len(a)
        m.face(pts,c,k,ref,[(s,uv0),(e,uv0),(e,uv1),(s,uv1)])

def frame(d):
    u=unit(cross(d,UP if abs(dot(d,UP))<.96 else Z))
    return u,unit(cross(d,u))

def hoop(p,u,v,r,n=10,twist=0):
    return [add(p,add(mul(u,r*cos(tau*j/n+twist)),mul(v,r*sin(tau*j/n+twist)))) for j in range(n)]

def pipe(m,pts,r,c,k=CORD,n=7,caps=True):
    """可变径弯管，最小旋转运送截面，接缝跨越拐角。"""
    us=None
    vlen=0.0
    for j,p in enumerate(pts):
        d=unit(sub(pts[min(j+1,len(pts)-1)],pts[max(0,j-1)]))
        if us is None: us,v=frame(d)
        else:
            v=unit(cross(d,us))
            us=unit(cross(v,d))
        h=hoop(p,us,v,r[j] if isinstance(r,(list,tuple)) else r,n)
        if j:
            length=dist(pts[j-1],p)
            strip(m,last,h,c,k,lerp(pts[j-1],p,.5),True,vlen,vlen+length)
            vlen+=length
        elif caps:
            m.face(h,c,k,mul(d,-1))
        last=h
    if caps: m.face(h,c,k,d)

def rod(m,a,b,r,c,k=WOOD,n=8,r2=None):
    pipe(m,[a,b],r if r2 is None else [r,r2],c,k,n)

def lathe(m,p,shape,c,k=GLAZE,n=18,bands=None,sx=1,sz=1,closed=True):
    # 按 (高,半径) 描外轮廓与内壁。空口由末段内收。
    old=None
    for i,(h,r) in enumerate(shape):
        ring=[shift(p,cos(tau*j/n)*r*sx,h,sin(tau*j/n)*r*sz) for j in range(n)]
        if old:
            dy=h-shape[i-1][0]
            dr=r-shape[i-1][1]
            for j in range(n):
                l=(j+1)%n
                cc,kk=(bands or {}).get(i,(c,k))
                ref=pol(tau*(j+.5)/n,dy,-dr)
                m.face([old[j],old[l],ring[l],ring[j]],cc,kk,ref,
                       [(j/n,shape[i-1][0]),((j+1)/n,shape[i-1][0]),((j+1)/n,h),(j/n,h)])
        elif closed: m.face(ring,palette(c,.78),k,(0,-1,0))
        old=ring
    if closed: m.face(old,c,k,UP)

def bead(m,p,rad,c,k=GLAZE,n=10):
    x,y,z=rad
    lathe(m,p,[(y*sin(t),cos(t)) for t in (-1.45,-.92,-.35,.18,.73,1.21,1.48)],
          c,k,n,sx=x,sz=z)

def timber(m,a,b,w,h,c=PINE,k=WOOD,bevel=.1,axis=None):
    """倒棱，纵向纹理与长边平行。"""
    d=unit(sub(b,a))
    if axis is None: u,v=frame(d)
    else:
        u=unit(cross(axis,d))
        v=unit(cross(d,u))
    x=w*.5
    y=h*.5
    r=min(x,y)*bevel
    coords=[(x-r,y),(-x+r,y),(-x,y-r),(-x,r-y),(r-x,-y),(x-r,-y),(x,r-y),(x,y-r)]
    if bevel==0: coords=[(x,y),(-x,y),(-x,-y),(x,-y)]
    def section(p):
        return [add(p,add(mul(u,ux),mul(v,vy))) for ux,vy in coords]
    s0=section(a)
    s1=section(b)
    strip(m,s0,s1,c,k,lerp(a,b,.5),True,0,dist(a,b))
    m.face(s0,palette(c,.81),k,mul(d,-1))
    m.face(s1,palette(c,.9),k,d)

def board(m,p,size,c=PINE,k=WOOD,bevel=.12):
    x,y,z=size
    timber(m,shift(p,-x/2),shift(p,x/2),z,y,c,k,bevel,UP)

def torus(m,p,R,r,c,k=BRONZE,n=16,sides=5,axis=UP):
    u,v=frame(axis)
    pts=hoop(p,u,v,R,n)
    pipe(m,pts+[pts[0]],r,c,k,sides,False)

def tie(m,p,R,r=.014,loops=4,axis=UP,color=REED):
    u,v=frame(axis)
    pts=[]
    for i in range(loops*9+1):
        t=i/9
        pts.append(add(add(p,mul(axis,(t-loops*.5)*r*2.05)),
                       add(mul(u,R*cos(t*tau)),mul(v,R*sin(t*tau)))))
    pipe(m,pts,r,color,CORD,5)

def curve(a,b,dip,n=10):
    return [shift(lerp(a,b,i/n),0,-4*dip*i/n*(1-i/n)) for i in range(n+1)]

def write_binary(dest,meta,meshes,buffers):
    # 工具流非运行时依赖；导入时再组装 Godot 原生 ArrayMesh 与碰撞数组。
    meta=dict(meta)
    meta["mesh_list"]=[[mesh.name,mesh.shader] for mesh in meshes]
    meta["blocks"]=list(buffers.keys())
    text=json.dumps(meta,ensure_ascii=False,separators=(',',':')).encode('utf-8')
    with Path(dest).open('wb') as out:
        out.write(pack('<I',len(text)))
        out.write(text)
        for mesh in meshes: mesh.dump(out)
        for buf in buffers.values():
            data=bytes(buf)
            out.write(pack('<I',len(data)))
            out.write(data)
