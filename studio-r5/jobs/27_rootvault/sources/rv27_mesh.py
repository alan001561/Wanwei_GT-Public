"""27 盘根药圃的米制网格工坊。作者面序为右手，导出给 Godot 时翻面一次。"""
import json
import math
from math import sin, cos, pi, sqrt, atan2, hypot, tau
import os
import random
import struct
from pathlib import Path
from functools import lru_cache
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / 'project'
MODULE = PROJECT / 'districts' / 'glass_deep' / '27_rootvault'
TEMP = ROOT / 'local' / 'scratch' / 'raw'
ART = MODULE / 'art'
for p in (TEMP, ART, MODULE/'data', MODULE/'fx', MODULE/'logic', PROJECT/'demo', PROJECT/'tests'):
    p.mkdir(exist_ok=True, parents=True)

STONE, BARK, WOOD, BRASS, GLAZE, LEAF, GLOW, GLASS, WATER, EARTH, SILK, PAVE, PETAL, FIBRE, SLATE, JADE = range(16)
O = (0.,0.,0.)
X = (1.,0.,0.)
Y = (0.,1.,0.)
Z = (0.,0.,1.)
def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def diff(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,f): return (a[0]*f,a[1]*f,a[2]*f)
def mad(a,b,f): return (a[0]+f*b[0],a[1]+f*b[1],a[2]+f*b[2])
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(a): return sqrt(dot(a,a))
def unit(a): return mul(a,1./max(1.e-12,length(a)))
def dist(a,b): return length(diff(a,b))
def mix(a,b,t): return mad(a,diff(b,a),t)
def clamp(t): return min(1,max(0,t))
def smooth(t): return clamp(t)**2*(3-2*clamp(t))
def xyz(x,y,z): return float(x),float(y),float(z)
def radial(t): return (cos(t),0.,sin(t))
def yaw(p,t):
    c,s = cos(t),sin(t)
    return (p[0]*c+p[2]*s,p[1],p[2]*c-p[0]*s)
def polar(o,r,y,t): return (o[0]+r*cos(t),o[1]+y,o[2]+r*sin(t))
def between(a,b,t=0.5): return mix(col(a),col(b),t)
@lru_cache(None)
def hexcol(s):
    s=s.replace('#','')
    return tuple(int(s[i:i+2],16)/255. for i in range(0,6,2))
def col(c): return hexcol(c) if isinstance(c,str) else c
def tint(c,f): return mul(col(c),f)
def roundv(p,d=5): return [round(float(x),d) for x in p]
def write_json(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'),allow_nan=False),encoding='utf8')
def curve(points, steps=8):
    # 均匀 Hermite，控制点恰在曲线上
    out=[]
    for i in range(len(points)-1):
        p0,p1,p2,p3=[points[max(0,min(len(points)-1,i+j))] for j in (-1,0,1,2)]
        for j in range(steps):
            t=j/steps
            out.append(tuple(k+(l-h)*t*.5+(h-2.5*k+2*l-.5*m)*t*t+(.5*(m-h)+1.5*(k-l))*t*t*t
                             for h,k,l,m in zip(p0,p1,p2,p3)))
    return out+[points[-1]]

class Mesh:
    """位置、面、法线、sRGB 染色、UV、材质编号与风权重。按局部枢轴保存。"""
    def __init__(self):
        self.p=[];self.n=[];self.c=[];self.u=[];self.f=[];self.kind=[]
    def vert(self,p,n,c,uv,m,w=0.):
        i=len(self.p)
        self.p.append(p);self.n.append(n);self.c.append(col(c));self.u.append(uv)
        self.kind.append((m,w))
        return i
    def tri(self,i,j,k,rev=False):
        self.f.append((i,k,j) if rev else (i,j,k))
    def quad(self,i,j,k,l,rev=False):
        self.tri(i,j,k,rev);self.tri(k,l,i,rev)
    def grid(self,rows,rev=False):
        for a,b in zip(rows,rows[1:]):
            for i in range(len(a)-1):
                self.quad(a[i],a[i+1],b[i+1],b[i],rev)
    def face(self,pts,c,m,uv=None,n=None,w=0):
        a,b,d=pts[0],pts[1],pts[-1]
        n=n or unit(cross(diff(b,a),diff(d,a)))
        u,v=unit(diff(b,a)),unit(diff(d,a))
        ids=[self.vert(p,n,c,uv[j] if uv else (dot(diff(p,a),u),dot(diff(p,a),v)),m,w) for j,p in enumerate(pts)]
        for j in range(1,len(ids)-1): self.tri(ids[0],ids[j],ids[j+1])
    def join(self,src,pos=O,rot=0.,size=1.,dye=1.):
        if not src.p: return
        base=len(self.p)
        self.p.extend(add(pos,mul(yaw(p,rot),size)) for p in src.p)
        self.n.extend(yaw(n,rot) for n in src.n)
        self.c.extend(tint(c,dye) for c in src.c)
        self.kind.extend(src.kind);self.u.extend(src.u)
        self.f.extend((a+base,b+base,c+base) for a,b,c in src.f)
    def tube(self,pts,radii,c,m,sides=8,end=True,rough=0,flat=1.,wind=0,seed=0):
        """平行移动局部标架，沿枝或茎扫掠，保留粗糙根皮的纵向褶。"""
        if len(pts)<2:return
        if isinstance(radii,(float,int)): radii=[radii]*len(pts)
        run=0.; rows=[]; U=None
        colors=c if isinstance(c,list) else [col(c)]*len(pts)
        for i,p in enumerate(pts):
            d=unit(diff(pts[min(i+1,len(pts)-1)],pts[max(0,i-1)]))
            if U is None: U=unit(cross(d,Y if abs(d[1])<.91 else Z))
            else: U=unit(diff(U,mul(d,dot(U,d))))
            V=cross(d,U); row=[]
            if i>0: run+=dist(pts[i-1],p)
            t=i/(len(pts)-1); r=max(.0004,radii[i])
            for j in range(sides+1):
                a=tau*j/sides
                wave=sin(3*a+seed+t*.87)*.52+cos(5*a-t*1.2+seed)*.31+sin(a*9+seed)*.17
                rad=r*(1+rough*wave)
                normal=unit(add(mul(U,cos(a)),mul(V,sin(a)/flat)))
                pos=add(p,add(mul(U,rad*cos(a)),mul(V,rad*flat*sin(a))))
                value=(.88+.12*normal[1])*(1+rough*.6*wave)
                row.append(self.vert(pos,normal,tint(colors[i],value),(a*radii[0],run),m,wind*t))
            rows.append(row)
        self.grid(rows)
        if end:
            for i,sg in [(0,-1),(-1,1)]:
                n=unit(diff(pts[i],pts[i-sg]))
                row=[self.p[j] for j in rows[i][:-1]]
                if sg<0: row.reverse()
                self.face(row,tint(colors[i],1.04),m,n=n)
    def branch(self,points,r,c,m=BARK,sides=12,steps=5,**kw):
        # 直径随生长点过渡
        if not isinstance(r,(list,tuple)):r=[r]*len(points)
        s=curve([(*p,a) for p,a in zip(points,r)],steps)
        self.tube([p[:3] for p in s],[max(p[3],.0008) for p in s],c,m,sides,**kw)
    def hoop(self,p,R,r,c,m=BRASS,axis=Y,count=18,sides=6,start=0,span=tau,stretch=1.):
        axis=unit(axis);u=unit(cross(axis,Z if abs(axis[2])<.97 else Y));v=cross(axis,u)
        pts=[]
        for i in range(count+1):
            a=start+i*span/count
            pts.append(add(p,add(mul(u,cos(a)*R),mul(v,sin(a)*R*stretch))))
        self.tube(pts,r,c,m,sides,False)
    def lathe(self,p,profile,c,m,count=18,irreg=0.,offset=0.,squash=1.,wind=0):
        """剖面由下到上，内壁反折。可做瓮、釜、珠、柱础和矮岩。"""
        rows=[];run=0
        for i,(r,h) in enumerate(profile):
            if i: run+=hypot(r-profile[i-1][0],h-profile[i-1][1])
            before,after=profile[max(0,i-1)],profile[min(len(profile)-1,i+1)]
            dr,dy=after[0]-before[0],after[1]-before[1]; row=[]
            for j in range(count+1):
                a=tau*j/count; t=i/(len(profile)-1)
                noise=irreg*(.61*sin(3*a+t*2.2+offset)+.39*cos(5*a+offset))
                rad=max(r,.0001)*(1+noise)
                pos=(p[0]+rad*cos(a),p[1]+h,p[2]+rad*squash*sin(a))
                n=unit((cos(a)*dy,-dr,sin(a)*dy/squash))
                cc=c[i] if isinstance(c,list) else c
                row.append(self.vert(pos,n,tint(cc,(.9+.1*n[1])*(1+noise*.72)),(a*max(.05,profile[len(profile)//2][0]),run),m,wind*t))
            rows.append(row)
        self.grid(rows,True)
    def pod(self,p,r,c,m,count=10,rings=6,**kwargs):
        rx,h,rz=r if isinstance(r,(list,tuple)) else [r]*3
        self.lathe(p,[(max(.00008,rx*sin(pi*i/rings)),-h*cos(pi*i/rings)) for i in range(rings+1)],c,m,count,squash=rz/rx,**kwargs)
    def beam(self,a,b,w,h,c,m=WOOD,chamfer=.13,up=Y,cap=True):
        """八棱倒角榫木，长边顺纹，尽头有色差。"""
        n=unit(diff(b,a));L=dist(a,b)
        if abs(dot(n,up))>.97: up=Z
        u=unit(cross(up,n));v=cross(n,u);x,y=w/2,h/2;d=min(x,y)*chamfer
        section=[(-x+d,-y),(x-d,-y),(x,-y+d),(x,y-d),(x-d,y),(-x+d,y),(-x,y-d),(-x,-y+d)]
        ends=[[add(p,add(mul(u,i),mul(v,j))) for i,j in section] for p in (a,b)]
        for i in range(8):
            j=(i+1)%8; f=dist(ends[0][i],ends[0][j])
            self.face([ends[0][i],ends[0][j],ends[1][j],ends[1][i]],tint(c,(.77,.89,.94,1.05,1.06,.99,.92,.88)[i]),m,[(0,0),(f,0),(f,L),(0,L)])
        if cap:
            self.face(ends[0][::-1],tint(c,.85),m)
            self.face(ends[1],tint(c,.92),m)
    def board(self,p,dims,c,m=WOOD,rot=0):
        x,y,z=dims
        axis=yaw((x*.5,0,0),rot)
        self.beam(diff(p,axis),add(p,axis),z,y,c,m)
    def rug(self,p,rx,rz,c,m,steps=20,seed=0,wrinkle=.05,tilt=0):
        pts=[]
        for i in range(steps):
            a=-tau*i/steps;r=1+wrinkle*cos(a*5+seed)+wrinkle*.7*sin(a*3+seed)
            pts.append((p[0]+rx*cos(a)*r,p[1]+tilt*sin(a),p[2]+rz*sin(a)*r))
        # 三角扇使用中心点，避免非凸轮廓重叠
        cen=self.vert(p,Y,c,(0,0),m)
        ids=[self.vert(q,Y,tint(c,.78),(q[0]-p[0],q[2]-p[2]),m) for q in pts]
        for i,v in enumerate(ids): self.tri(cen,ids[i-1],v)
    def export(self,key,origin=O,folder=TEMP):
        if not self.f: raise ValueError(key+' 缺少面')
        p=np.asarray(self.p,dtype='<f4')-np.asarray(origin,dtype='<f4')
        n=np.asarray(self.n,dtype='<f4')
        bad=np.linalg.norm(n,axis=1)<.5
        if np.any(bad): raise ValueError((key,'法线长度',np.sum(bad)))
        f=np.asarray(self.f,dtype='<i4')
        # 曲率半径小于局部管径、叶缘反卷时按实际点积核对每个面的外侧
        a,b,d=(p[f[:,i]] for i in range(3))
        face_cross=np.cross(b-a,d-a)
        area=np.linalg.norm(face_cross,axis=1)
        assert float(area.min())>1.e-11, (key,'零面积')
        inside=np.einsum('ij,ij->i',face_cross,n[f].sum(axis=1))<0.
        f[inside]=f[inside,::-1]
        f=f[:,::-1].copy()
        c=np.clip(np.asarray(self.c,dtype='<f4'),0,1)
        c=np.concatenate([c,np.ones((len(c),1),dtype='<f4')],axis=1)
        u=np.asarray(self.u,dtype='<f4'); k=np.asarray(self.kind,dtype='<f4')
        if not all(np.all(np.isfinite(a)) for a in [p,n,c,u,k]):raise ValueError(key+' 非有限数据')
        with open(folder/('27_'+key+'.rvmesh'),'wb') as h:
            h.write(b'RV27');h.write(struct.pack('<II',len(p),f.size))
            for a in (p,n,c,u,k,f):h.write(a.tobytes('C'))
        return {'key':key,'v':len(p),'f':len(f),'min':roundv(p.min(0)),'max':roundv(p.max(0))}
