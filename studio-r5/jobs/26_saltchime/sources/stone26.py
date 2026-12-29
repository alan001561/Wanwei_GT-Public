"""雪盐曲廊的可编辑母件工具。米制 Y 向上，三角面在导出给 Godot 时反绕。

所有可踩面只建一次，同时喂给画面、碰撞及楼层查询。其余物件用相同剖面的
杆脚和外皮来挡路。UV 是母件自带的展开坐标，纹理细节由材质在局部空间生成。
"""
from math import sin, cos, pi, sqrt, atan2, hypot, floor, ceil, acos, exp, log, tan, radians
from collections import defaultdict
import os, json, struct, random, zipfile
from functools import lru_cache
from pathlib import Path
import numpy as np

TAU = pi * 2
HOME = Path(__file__).resolve().parent
OUT = HOME.parent / 'project' / 'districts' / 'glass_deep' / '26_saltchime'
ORIGIN = (-8192., -228., 4096.)
UP = (0.,1.,0.)
FROST, SLATE, HALITE, CLIFF, WATER, WOOD, GLAZE, BRASS, CLOTH, LIGHT, LEAF, SAND, FOAM, INK, FLAME, RIBBON, STEAM, WELL, LACE, FRUIT, DRIP, WET, PEARL, ETCH, EMBER = range(25)
KINDS = ['盐坪','deep_slate_01','方解盐晶','沉岩','靛河','烟木','釉陶','旧铜','棉布','暖灯','叶','陶土','水沫','墨纹','火舌','飘幡','蒸汽','浓卤','经纬','食材','垂水','水位','玉盐','凿印','炭心']
SEED = 260718

def add(a,b): return a[0]+b[0],a[1]+b[1],a[2]+b[2]
def sub(a,b): return a[0]-b[0],a[1]-b[1],a[2]-b[2]
def mul(a,k): return a[0]*k,a[1]*k,a[2]*k
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]
def length(a): return sqrt(dot(a,a))
def unit(a): return mul(a,1./max(length(a),1e-9))
def lerp(a,b,t): return add(mul(a,1.-t),mul(b,t))
def tr(a,dx=0,dy=0,dz=0): return a[0]+dx,a[1]+dy,a[2]+dz
def rotate(p,yaw):
    ca,sa=cos(yaw),sin(yaw)
    return (p[0]*ca+p[2]*sa,p[1],-p[0]*sa+p[2]*ca)
def world(pos,p,yaw=0,scale=1.): return add(pos,mul(rotate(p,yaw),scale))
def rnd(seed): return random.Random(SEED+seed)
def clamp(x,a=0.,b=1.): return max(a,min(b,x))
def azimuth(v): return atan2(v[0],v[2])

@lru_cache(maxsize=512)
def parse_color(color):
    return tuple(int(color[i:i+2],16)/255. for i in (0,2,4))
def rgb(color):
    return parse_color(color) if isinstance(color,str) else color
def tint(color,k):
    return tuple(clamp(v*k) for v in rgb(color))
def mix(c,d,t):
    return lerp(rgb(c),rgb(d),t)

def curve(points,spacing=1.,between=3):
    """过控制点的非均匀 Hermite 曲线。避免短段被邻接长段拉成反弧。"""
    result=[]
    def tangent(i):
        n=len(points)
        return unit(sub(points[min(i+1,n-1)],points[max(i-1,0)]))
    for i,(a,b) in enumerate(zip(points,points[1:])):
        dist=length(sub(a,b))
        size=max(between,ceil(dist/spacing))
        m0,m1=mul(tangent(i),dist),mul(tangent(i+1),dist)
        for k in range(size):
            t=k/size
            m=t*t*(3-2*t)
            result.append(add(lerp(a,b,m),add(mul(m0,t*(1-t)**2),mul(m1,t*t*(t-1)))))
    return result+[points[-1]]

class Surface:
    def __init__(self):
        self.v=[]
        self.c=[]
        self.uv=[]
        self.f=[]
    def vert(self,p,c,uv):
        self.v.append(p)
        self.c.append(rgb(c))
        self.uv.append(uv)
        return len(self.v)-1
    def export(self):
        v=np.asarray(self.v,np.float32)
        f=np.asarray(self.f,np.int32)
        uv=np.asarray(self.uv,np.float32)
        colors=np.asarray(self.c,np.float32)
        assert len(f)>0 and np.isfinite(v).all() and np.isfinite(uv).all()
        a,b,c=(v[f[:,i]] for i in range(3))
        raw=np.cross(b-a,c-a)
        mag=np.linalg.norm(raw,axis=1)
        keep=mag>1e-8
        f=f[keep]
        if not len(f): return None
        raw=raw[keep]/mag[keep,None]
        n=np.zeros_like(v)
        for i in range(3): np.add.at(n,f[:,i],raw)
        norm=np.linalg.norm(n,axis=1)
        n[norm<1e-6]=[0,1,0]
        n/=np.maximum(1e-9,np.linalg.norm(n,axis=1,keepdims=True))
        return v,n,uv,colors,f

class Piece:
    def __init__(self,name):
        self.name=name
        self.s=defaultdict(Surface)
        self.walk=[]
        self.walls=[]
        self.blocks=[]
        self.circles=[]
        self.lights=[]
    def face(self,m,pts,color,uv=None,collision=0,up=False):
        obj=self.s[m]
        if uv is None:
            # 任意倾角的木料和铜箍端面落到主法向的正交平面，避免竖直端盖挤成线。
            normal=(0.,0.,0.)
            for i in range(1,len(pts)-1):
                normal=add(normal,cross(sub(pts[i],pts[0]),sub(pts[i+1],pts[0])))
            k=max(range(3),key=lambda j:abs(normal[j]))
            a,b=[j for j in range(3) if j!=k]
            uv=[(p[a]-pts[0][a],p[b]-pts[0][b]) for p in pts]
        inds=[obj.vert(p,color if not isinstance(color,list) else color[j],uv[j]) for j,p in enumerate(pts)]
        for j in range(1,len(pts)-1):
            self._tri(obj,inds[0],inds[j],inds[j+1],collision,up)
    def _tri(self,obj,a,b,c,collision,up):
        if up or collision:
            pa,pb,pc=obj.v[a],obj.v[b],obj.v[c]
            nor=cross(sub(pb,pa),sub(pc,pa))
            if dot(nor,nor)<1e-15: return
            if up and nor[1]<0:
                b,c=c,b
                pb,pc=pc,pb
            if collision==1: self.walk.append((pa,pb,pc))
            if collision==2: self.walls.append((pa,pb,pc))
        obj.f.append((a,b,c))
    def net(self,m,rows,color,closed=False,uv=None,collision=0,up=False,flip=False):
        obj=self.s[m]
        n=len(rows[0])
        last=None
        for j,row in enumerate(rows):
            assert len(row)==n
            inds=[]
            for i,p in enumerate(row):
                tex=uv(j,i) if uv else (i/(n if closed else n-1),j/(len(rows)-1))
                inds.append(obj.vert(p,color(j,i) if callable(color) else color,tex))
            if last is not None:
                for i in range(n if closed else n-1):
                    h=(i+1)%n
                    a,b,c,d=last[i],last[h],inds[h],inds[i]
                    if flip: b,d=d,b
                    self._tri(obj,a,b,c,collision,up)
                    self._tri(obj,a,c,d,collision,up)
            last=inds
    def lathe(self,m,p,profile,color,n=16,yaw=0,stretch=1.,drift=(0.,0.),flutes=0,groove=0):
        rows=[]
        for y,r in profile:
            row=[]
            for i in range(n):
                a=TAU*i/n
                radius=max(0.,r)*(1+groove*cos(flutes*a))
                row.append(add(p,rotate((radius*cos(a)+drift[0]*y,y,radius*sin(a)*stretch+drift[1]*y),yaw)))
            rows.append(row)
        self.net(m,rows,lambda j,i: tint(color(j,i) if callable(color) else color,0.87+0.13*j/(len(rows)-1)),True,flip=True)
    def bead(self,m,p,r,color,n=10,layers=6,yaw=0):
        rx,ry,rz=r if isinstance(r,tuple) or isinstance(r,list) else (r,r,r)
        self.lathe(m,p,[(ry*sin(pi*(i/layers-.5)),rx*cos(pi*(i/layers-.5))) for i in range(layers+1)],color,n,yaw,rz/rx)
    def tube(self,m,points,r,color,n=8,caps=True,roll=0,flat=1.,solid=False):
        ax=None
        rows=[]
        for i,p in enumerate(points):
            forward=unit(sub(points[min(len(points)-1,i+1)],points[max(i-1,0)]))
            if ax is None: ax=(1.,0.,0.) if abs(forward[0])<.9 else (0.,0.,1.)
            side=unit(cross(forward,ax))
            ax=unit(cross(side,forward))
            radius=r[i] if isinstance(r,list) else r
            row=[]
            for k in range(n):
                a=TAU*k/n+roll
                row.append(add(p,add(mul(ax,radius*cos(a)),mul(side,radius*sin(a)*flat))))
            rows.append(row)
        self.net(m,rows,color,True,collision=2 if solid else 0)
        if caps:
            self.face(m,rows[0][::-1],color(0,0) if callable(color) else color,collision=2 if solid else 0)
            self.face(m,rows[-1],color(len(points)-1,0) if callable(color) else color,collision=2 if solid else 0)
    def ring(self,m,p,r,wire,color,n=20,sides=5,stretch=1.,start=0,end=TAU,yaw=0):
        pts=[add(p,rotate((r*cos(a),0,r*stretch*sin(a)),yaw)) for a in [start+(end-start)*i/n for i in range(n+1)]]
        self.tube(m,pts,wire,color,sides,caps=False)
    def board(self,m,p,dims,color,yaw=0,rim=.016,solid=False):
        """以底座中心为原点的倒角木料。"""
        a,h,b=dims[0]*.5,dims[1],dims[2]*.5
        d=min(rim,a*.34,b*.34,h*.34)
        poly=[(-a+d,-b),(-a,-b+d),(-a,b-d),(-a+d,b),(a-d,b),(a,b-d),(a,-b+d),(a-d,-b)]
        rings=[]
        for y,inset in [(0,d),(d,0),(h-d,0),(h,d)]:
            rings.append([world(p,(x*(1-inset/a),y,z*(1-inset/b)),yaw) for x,z in poly])
        self.net(m,rings,lambda j,i:tint(color,[.68,.83,.99,1.10][j]),True,flip=True,collision=2 if solid else 0)
        self.face(m,rings[0][::-1],tint(color,.65))
        self.face(m,rings[3],tint(color,1.04),collision=2 if solid else 0,up=True)
        if solid: self.blocks.append([*p,a,b,h,yaw])
    def column(self,p,r,h,color='824035',m=WOOD,n=10,solid=True):
        self.lathe(m,p,[(0,r*1.04),(.08*h,r),(.92*h,r*.91),(h,r*.96),(h,0)],color,n)
        if solid: self.block(p,r,h,n)
    def block(self,p,r,h,n=10):
        self.circles.append([*p,r,h])
        top=[]
        for i in range(n):
            a,b=TAU*i/n,TAU*(i+1)/n
            pa=tr(p,r*cos(a),0,r*sin(a))
            pb=tr(p,r*cos(b),0,r*sin(b))
            qa,qb=tr(pa,0,h),tr(pb,0,h)
            self.walls.extend([(pa,qa,qb),(pa,qb,pb)])
            top.append(qa)
        self.walls.extend([(top[0],top[i+1],top[i]) for i in range(1,n-1)])
    def light(self,p,energy=.75,radius=5.):
        self.lights.append([*p,energy,radius])

class Atelier:
    def __init__(self):
        self.parts={}
        self.places=[]
        self.layout={'origin':ORIGIN,'kinds':KINDS,'paths':[],'pools':[],'sites':[],'stories':[],'gates':[],'rooms':[],'views':[]}
    def make(self,name):
        assert name not in self.parts,name
        self.parts[name]=Piece(name)
        return self.parts[name]
    def place(self,obj,pos=(0,0,0),yaw=0,scale=1.,end=190.,key='',trim=0):
        name=obj.name if isinstance(obj,Piece) else obj
        assert name in self.parts
        self.places.append([name,*pos,yaw,scale,end,key,trim])
    def pack(self):
        meta={'version':5,'surfaces':{},'places':self.places,'layout':self.layout}
        use={a[0] for a in self.places}
        assert set(self.parts)==use,set(self.parts)-use
        counts=[0,0,0,0]
        def put(z,key,b):
            f=zipfile.ZipInfo(key,(2026,12,27,0,0,0))
            z.writestr(f,b,compress_type=zipfile.ZIP_DEFLATED,compresslevel=3)
        with zipfile.ZipFile(OUT/'26_vault.bin','w') as z:
            for key,obj in self.parts.items():
                fields=[]
                blob=bytearray()
                for m,src in sorted(obj.s.items()):
                    data=src.export()
                    if data is None: continue
                    v,n,uv,c,f=data
                    fields.append([m,len(v),len(f)*3])
                    counts[0]+=len(v)
                    counts[1]+=len(f)
                    for seq in [v,n,uv,c,f[:,[0,2,1]]]:
                        blob.extend(seq.tobytes())
                assert len(fields),key
                put(z,'g/'+key,blob)
                physics=[len(obj.walk)*3,len(obj.walls)*3]
                if sum(physics):
                    put(z,'p/'+key,np.asarray(obj.walk+obj.walls,np.float32)[:,[0,2,1]].tobytes())
                counts[2]+=len(obj.walk)
                counts[3]+=len(obj.walls)
                meta['surfaces'][key]=[fields,physics,obj.blocks,obj.circles,obj.lights]
            put(z,'26_index.json',json.dumps(meta,ensure_ascii=False,separators=(',',':')).encode())
        print('母件、放置',len(self.parts),len(self.places),'唯一顶点、面、踩面、围挡面',counts, '压缩字节', (OUT/'26_vault.bin').stat().st_size)
