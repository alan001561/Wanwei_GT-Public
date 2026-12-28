"""白绒冰坊 · 以米为单位的曲面工坊。Godot 右手坐标，Y 向上。

顶点保留实际切面、UV、分部颜色。网格流由 18_mesh.gd 解码，生成和运行均不依赖网络。
"""
import math
import struct
import json
import random
import zlib
import io
from math import sin, cos, pi, atan2, sqrt, hypot, floor, ceil, radians, exp
from collections import defaultdict
from pathlib import Path
from array import array

ROOT = Path(__file__).resolve().parents[2]
RUNTIME = ROOT / "project" / "districts" / "glass_deep" / "18_snowcell"
ART = RUNTIME / "18_art"
ART.mkdir(exist_ok=True, parents=True)
PI2 = pi * 2.0
UP = (0., 1., 0.)
X = (1., 0., 0.)
Z = (0., 0., 1.)
O = (0., 0., 0.)
DOWN = (0., -1., 0.)
RNG = random.Random(180518)
ICE1, ICE2, ICE3, SLATE, BASALT, CEDAR, BRONZE, GLAZE, CLOTH, LAMP, FROST, WATER, FIRE, INK, MILK, TILE, CORD, WINDOW, EMBER, COPPER, SNOW = range(21)
# 十六进制为绘制色卡。着色器按渲染器实际色彩空间转换。
PALETTE = [
    "8bd8e1", "4fa9c9", "305f93", "4b6476", "283f5e", "91503a", "cd974f",
    "e3eddd", "a64432", "ffb457", "c9ebec", "226692", "ffb332", "24344b",
    "fff3d3", "326079", "d8a674", "ffb25f", "ff6924", "b3623b", "e1f2f6"]
def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,r): return (a[0]*r,a[1]*r,a[2]*r)
def shift(a,x=0.,y=0.,z=0.): return (a[0]+x, a[1]+y, a[2]+z)
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(a): return sqrt(dot(a,a))
def dist(a,b): return length(sub(a,b))
def norm(a):
    n=length(a)
    return mul(a,1/n) if n>0.00000001 else O
def mix(a,b,t): return add(a,mul(sub(b,a),t))
def along(a,v,t): return add(a,mul(v,t))
def clamp(t,l=0.,h=1.): return min(h,max(l,t))
def unit(a): return (cos(a),0.,sin(a))
def xz(a): return a[0],0.,a[2]
def turn(a): return -a[2],0.,a[0]
def yawdir(angle): return (sin(angle),0.,cos(angle))
def yawof(v): return atan2(v[0],v[2])
def color(value):
    if isinstance(value,str):
        return tuple(int(value[i:i+2],16)/255 for i in (0,2,4))
    return value
def tint(col,factor): return mul(color(col),factor)
def absolute(p): return p
def point32(p): return struct.unpack("<3f",struct.pack("<3f",*p))

class Frame:
    def __init__(self,p=O,yaw=0.):
        self.p=p
        self.yaw=yaw
        self.xx=unit(-yaw)
        self.zz=yawdir(yaw)
    def __call__(self,x,y=None,z=None):
        if y is None: x,y,z=x
        return shift(self.p,self.xx[0]*x+self.zz[0]*z,y,self.xx[2]*x+self.zz[2]*z)
    def orient(self,p):
        return shift(O,self.xx[0]*p[0]+self.zz[0]*p[2],p[1],self.xx[2]*p[0]+self.zz[2]*p[2])
    def child(self,p,yaw=0.): return Frame(self(p),self.yaw+yaw)

class Surface:
    def __init__(self):
        self.xyz=array('f')
        self.normals=array('f')
        self.uv=array('f')
        self.col=array('f')
        self.idx=array('I')
    def vertex(self,p,n,uv,c):
        self.xyz.extend(p)
        self.normals.extend(n)
        self.uv.extend(uv)
        self.col.extend(c)
        self.col.append(1.)
    def save(self,f,mid):
        f.write(struct.pack("<III",mid,len(self.xyz)//3,len(self.idx)))
        for block in [self.xyz,self.normals,self.uv,self.col,self.idx]:
            block.tofile(f)

class Mesh:
    def __init__(self):
        self.s=defaultdict(Surface)
        self.count=0
    def face(self,m,pts,c=None,expect=None,uv=None,normals=None,shade=1.):
        """传入几何点按数学逆时针序。翻转索引以供 Godot 顺时针正面使用。"""
        a,b,d=pts[0],pts[1],pts[-1]
        n=norm(cross(sub(b,a),sub(d,a)))
        if n==O:
            if len(pts)==4:
                return self.face(m,pts[1:],c,expect,shade=shade)
            return
        rev=expect is not None and dot(n,expect)<0
        if rev: n=mul(n,-1.)
        col=tint(PALETTE[m] if c is None else c,shade)
        if uv is None:
            w=dist(b,a)
            h=dist(d,a)
            uv=((0.,0.),(w,0.),(w,h),(0.,h)) if len(pts)==4 else ((0.,0.),(w,0.),(0.,h))
        s=self.s[m]
        k=len(s.xyz)//3
        for i,p in enumerate(pts):
            s.vertex(p,n if normals is None else normals[i],uv[i],col)
        for i in range(1,len(pts)-1):
            s.idx.extend((k,k+i,k+i+1) if rev else (k,k+i+1,k+i))
            self.count+=1
    def quad(self,m,a,b,p,d,**opt): self.face(m,[a,b,p,d],**opt)
    def tri(self,m,a,b,p,**opt): self.face(m,[a,b,p],**opt)
    def box(self,m,center,size,c=None,frame=None,bevel=0.):
        f=frame if frame else Frame()
        if bevel>0.:
            w,h,d=mul(size,.5)
            k=min(w*.66,h*.66,d*.66,bevel)
            pts=[(-w+k,-d),(w-k,-d),(w,-d+k),(w,d-k),(w-k,d),(-w+k,d),(-w,d-k),(-w,-d+k)]
            rings=[]
            for y,sx,sz in [(-h,(w-k*.65)/w,(d-k*.65)/d),(-h+k,1.,1.),(h-k,1.,1.),(h,(w-k*.65)/w,(d-k*.65)/d)]:
                rings.append([f(shift(center,px*sx,y,pz*sz)) for px,pz in pts])
            for j in range(3):
                for i in range(8):
                    a,b=rings[j][i-1],rings[j][i]
                    self.quad(m,a,b,rings[j+1][i],rings[j+1][i-1],c=c,expect=sub(a,f(center)),shade=[.72,1.,1.12][j])
            for k,normal,sh in [(0,DOWN,.72),(-1,UP,1.06)]:
                for i in range(1,7):
                    self.tri(m,rings[k][0],rings[k][i],rings[k][i+1],c=c,expect=normal,shade=sh)
            return
        center=f(center)
        axes=[mul(f.xx,size[0]/2),mul(UP,size[1]/2),mul(f.zz,size[2]/2)]
        for i,axis in enumerate(axes):
            u=axes[(i+1)%3]
            v=axes[(i+2)%3]
            if length(u)<length(v): u,v=v,u
            for k in (-1,1):
                mid=along(center,axis,k)
                p=[add(along(mid,u,x),mul(v,y)) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]]
                self.face(m,p,c,expect=mul(axis,k),shade=1.07 if i==1 and k==1 else (.73 if i==1 else .96))
    def beam(self,m,a,b,r,depth=None,c=None,ref=UP):
        direction=norm(sub(b,a))
        if direction==O: return
        if abs(dot(direction,ref))>.995: ref=X
        u=mul(norm(cross(direction,ref)),r*.5)
        v=mul(norm(cross(u,direction)),(depth or r)*.5)
        vertices=[add(mul(u,x),mul(v,y)) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))]
        for i,t in enumerate(vertices):
            s=vertices[i-1]
            self.quad(m,add(a,s),add(b,s),add(b,t),add(a,t),c=c,expect=add(s,t))
        for p,sd in [(a,-1),(b,1)]:
            self.face(m,[add(p,vx) for vx in vertices],c,expect=mul(direction,sd),shade=.83)
    def rod(self,m,a,b,r,end=None,n=8,c=None,caps=True):
        direction=norm(sub(b,a))
        if direction==O: return
        u=norm(cross(direction,UP if abs(direction[1])<.98 else Z))
        v=cross(direction,u)
        end=r if end is None else end
        verts=[add(mul(u,cos(PI2*i/n)),mul(v,sin(PI2*i/n))) for i in range(n)]
        for i,t in enumerate(verts):
            s=verts[i-1]
            self.quad(m,along(a,s,r),along(b,s,end),along(b,t,end),along(a,t,r),c=c,expect=add(s,t))
            if caps:
                self.tri(m,a,along(a,s,r),along(a,t,r),c=c,expect=mul(direction,-1.),shade=.81)
                self.tri(m,b,along(b,s,end),along(b,t,end),c=c,expect=direction,shade=1.07)
    def tube(self,m,path,r,c=None,n=7,caps=True):
        prev=None
        ref=Z if abs(norm(sub(path[1],path[0]))[1])>.95 else UP
        lengths=0.
        for j,p in enumerate(path):
            ax=norm(sub(path[min(len(path)-1,j+1)],path[max(j-1,0)]))
            u=norm(cross(ax,ref))
            if u==O: u=norm(cross(ax,X))
            ref=cross(u,ax)
            rr=r if isinstance(r,(float,int)) else r[j]
            ring=[along(along(p,u,cos(i*PI2/n)*rr),ref,sin(i*PI2/n)*rr) for i in range(n)]
            for i in range(n):
                if prev:
                    a,b=prev[i-1],prev[i]
                    self.quad(m,a,ring[i-1],ring[i],b,c=c,expect=sub(mix(a,b,.5),path[j-1]))
                if caps and j in (0,len(path)-1):
                    self.tri(m,p,ring[i-1],ring[i],c=c,expect=mul(ax,1 if j else -1))
            prev=ring
    def lathe(self,m,p,profile,c=None,n=14,scale=(1.,1.),angle=0.,caps=True):
        """剖面由底至顶 (高, 半径[, 材质, 色值])，可沿内壁折返。"""
        last=None
        f=Frame(p,angle)
        for j,section in enumerate(profile):
            h,r=section[:2]
            mat=section[2] if len(section)>2 else m
            col=section[3] if len(section)>3 else (c if mat==m else None)
            ring=[f(scale[0]*r*cos(i*PI2/n),h,scale[1]*r*sin(i*PI2/n)) for i in range(n)]
            for i in range(n):
                if last:
                    a,b=last[i-1],last[i]
                    prev=profile[j-1]
                    t=(i-.5)*PI2/n
                    d=f.orient((cos(t)*(h-prev[0])/scale[0],prev[1]-r,sin(t)*(h-prev[0])/scale[1]))
                    self.quad(mat,a,b,ring[i],ring[i-1],c=col,expect=d)
                if caps and j in (0,len(profile)-1):
                    self.tri(mat,shift(p,y=h),ring[i-1],ring[i],c=col,expect=DOWN if j==0 else UP)
            last=ring
    def orb(self,m,p,s,c=None,n=12,h=7,angle=0.):
        self.lathe(m,p,[(s[1]*sin(pi*(i/h-.5)),max(.004,cos(pi*(i/h-.5)))) for i in range(h+1)],c,n,(s[0],s[2]),angle)
    def save(self,name):
        if self.count==0: return
        path=ART/("18_"+name+".s18")
        data=io.BytesIO()
        for mat,s in sorted(self.s.items()): s.save(data,mat)
        raw=data.getvalue()
        with path.open('wb') as f:
            f.write(b"S18G")
            f.write(struct.pack("<III",2,len(self.s),len(raw)))
            f.write(zlib.compress(raw,5))
        return {"name":name,"tri":self.count,"surfaces":len(self.s),"bytes":path.stat().st_size}

def save_json(path,document):
    path.write_text(json.dumps(document,ensure_ascii=False,separators=(',',':'))+'\n',encoding="utf-8")

def arch(t,height=1.): return 4.*t*(1.-t)*height
