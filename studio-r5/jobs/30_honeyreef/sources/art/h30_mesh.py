"""蜜蜡花礁的可编辑曲面工具。世界轴与 Godot 一致，所有尺寸为米。"""
from __future__ import annotations
from array import array
from math import sin, cos, sqrt, pi, tau, atan2, floor
from pathlib import Path
import json
import struct
import sys

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "project/districts/glass_deep/30_honeyreef/art"
ART.mkdir(exist_ok=True, parents=True)
STONE, WOOD, WAX, BRASS, CLAY, LEAF, PETAL, WATER, LIGHT, FABRIC, PAVE, FOAM, FUR, SLATE, DUST, GLAZE = range(16)
PIGMENTS = ("层岩","木纹","蜂蜡","锻铜","陶胎","叶脉","花瓣","水面","灯芯","绢布","石街","水沫","绒毛","deep_slate_01","花粉","釉")
U=(0.,1.,0.)
X=(1.,0.,0.)
Z=(0.,0.,1.)
O=(0.,0.,0.)

def add(a,b): return a[0]+b[0], a[1]+b[1], a[2]+b[2]
def sub(a,b): return a[0]-b[0], a[1]-b[1], a[2]-b[2]
def mul(a,b): return a[0]*b, a[1]*b, a[2]*b
def had(a,b): return a[0]*b[0],a[1]*b[1],a[2]*b[2]
def mix(a,b,t): return add(mul(a,1-t),mul(b,t))
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]
def length(a): return sqrt(dot(a,a))
def norm(a): return mul(a,1.0/max(1.e-12,length(a)))
def polar(t,r=1.,y=0.): return sin(t)*r, y, cos(t)*r
def turn(p,t): return p[0]*cos(t)+p[2]*sin(t),p[1],p[2]*cos(t)-p[0]*sin(t)
def pose(p,c,yaw): return add(c,turn(p,yaw))
def scale(c,f): return mul(rgb(c),f)
def tint(c,d,t): return mix(rgb(c),rgb(d),t)
def rgb(c):
    if isinstance(c, str): c=int(c.lstrip("#"),16)
    if isinstance(c, int): return ((c>>16)&255)/255., ((c>>8)&255)/255., (c&255)/255.
    return c

def writejson(path, value):
    path.write_text(json.dumps(value,ensure_ascii=False,allow_nan=False,separators=(",",":")),encoding="utf-8")

def round3(p): return [round(v,5) for v in p]

class Surface:
    """作者侧使用右手外法线。写出时统一反转为 Godot 的顺时针前脸。"""
    def __init__(self,name,caption=""):
        self.name=name
        self.caption=caption
        self.pos=array('f')
        self.nor=array('f')
        self.col=array('f')
        self.uv=array('f')
        self.fx=array('f')
        self.idx=array('i')
        self.skip=0

    def vertex(self,p,n,c,mat,uv=(0.,0.),f=0.):
        i=len(self.pos)//3
        self.pos.extend(p)
        self.nor.extend(n)
        self.col.extend((*rgb(c),1.))
        self.uv.extend(uv)
        self.fx.extend((mat,f))
        return i

    def face(self,a,b,c,rev=False):
        self.idx.extend((a,b,c) if rev else (a,c,b))

    def tri(self,a,b,c,col,mat=STONE,up=None,uv=None,f=0.):
        n=cross(sub(b,a),sub(c,a))
        if dot(n,n)<1e-20:
            self.skip+=1
            return
        n=norm(n)
        rev=up is not None and dot(n,up)<0
        if rev: n=mul(n,-1.)
        uv=uv or ((0.,0.),(1.,0.),(1.,1.))
        i=self.vertex(a,n,col,mat,uv[0],f)
        self.vertex(b,n,col,mat,uv[1],f)
        self.vertex(c,n,col,mat,uv[2],f)
        self.face(i,i+1,i+2,rev)

    def quad(self,a,b,c,d,col,mat=STONE,up=None,f=0.,uvscale=(1.,1.)):
        u,v=uvscale
        n=cross(sub(b,a),sub(d,a))
        if dot(n,n)<1e-18 or dot(cross(sub(b,a),sub(c,a)),cross(sub(c,a),sub(d,a)))<1e-20:
            self.tri(a,b,c,col,mat,up,[(0,0),(u,0),(u,v)],f)
            self.tri(a,c,d,col,mat,up,[(0,0),(u,v),(0,v)],f)
            return
        n=norm(n)
        rev=up is not None and dot(n,up)<0
        if rev: n=mul(n,-1.)
        i=self.vertex(a,n,col,mat,(0.,0.),f)
        self.vertex(b,n,col,mat,(u,0.),f)
        self.vertex(c,n,col,mat,(u,v),f)
        self.vertex(d,n,col,mat,(0.,v),f)
        self.face(i,i+1,i+2,rev)
        self.face(i,i+2,i+3,rev)

    def grid(self,rows,col,mat,flip=False,fx=0.,closed=False,hard=False,tex=(1.,1.)):
        """顺序为每一行沿 u、逐行沿 v，法线 du×dv。可为色带和拂动量传回调。"""
        nv=len(rows)-1
        nu=len(rows[0])-1
        color=col if callable(col) else lambda u,v: col
        factor=fx if callable(fx) else lambda u,v: fx
        if hard:
            for j in range(nv):
                for i in range(nu):
                    a,b=rows[j][i:i+2]
                    d,c=rows[j+1][i:i+2]
                    if flip: a,b,c,d=b,a,d,c
                    self.quad(a,b,c,d,color((i+.5)/nu,(j+.5)/nv),mat,f=factor((i+.5)/nu,(j+.5)/nv),uvscale=(tex[0]/nu,tex[1]/nv))
            return
        origin=len(self.pos)//3
        for j,row in enumerate(rows):
            v=j/nv
            for i,p in enumerate(row):
                u=i/nu
                k=i-1 if i else (nu-1 if closed else 0)
                l=i+1 if i<nu else (1 if closed else nu)
                du=sub(row[l],row[k])
                dv=sub(rows[min(nv,j+1)][i],rows[max(0,j-1)][i])
                n=norm(cross(du,dv))
                if dot(n,n)<.8: n=U
                self.vertex(p,mul(n,-1) if flip else n,color(u,v),mat,(u*tex[0],v*tex[1]),factor(u,v))
                if i and j:
                    d=origin+j*(nu+1)+i-1
                    a=d-nu-1
                    self.face(a,a+1,d+1,flip)
                    self.face(a,d+1,d,flip)

    def lathe(self,c,profile,col,mat,n=16,angle=0.,stretch=(1.,1.),caps=True,hard=False,fx=0.):
        """沿纵轴旋出的胎体；断面采样从下到上。"""
        rings=[]
        for y,r in profile:
            pts=[]
            for i in range(n+1):
                a=angle+tau*i/n
                pts.append(add(c,(sin(a)*r*stretch[0],y,cos(a)*r*stretch[1])))
            rings.append(pts)
        self.grid(rings,col,mat,closed=True,hard=hard,fx=fx)
        if caps:
            for j,up in ((0,(0,-1,0)),(-1,U)):
                mid=add(c,(0,profile[j][0],0))
                color=col(.5,0 if j==0 else 1) if callable(col) else col
                for i in range(n):
                    self.tri(mid,rings[j][i],rings[j][i+1],color,mat,up)

    def oval(self,c,s,col,mat,n=10,m=6,yaw=0.,tilt=0.,fx=0.):
        rows=[]
        for j in range(m+1):
            b=(j/m-.5)*(pi-.09)
            pts=[]
            for i in range(n+1):
                a=i/n*tau
                x,y,z=had(polar(a,cos(b),sin(b)),s)
                pts.append(add(c,turn((x,y*cos(tilt)-z*sin(tilt),z*cos(tilt)+y*sin(tilt)),yaw)))
            rows.append(pts)
        self.grid(rows,col,mat,closed=True,fx=fx)
        # 小的收尖盖口也保留，避免从上方看穿。
        for j,k in ((0,-1),(-1,1)):
            pole=add(c,turn((0,k*s[1]*cos(tilt),k*s[1]*sin(tilt)),yaw))
            for i in range(n):
                self.tri(pole,rows[j][i],rows[j][i+1],col(0,0 if j==0 else 1) if callable(col) else col,mat,sub(pole,c),f=fx if not callable(fx) else fx(0,0))

    def stem(self,path,radii,col,mat,n=7,cap=True,hard=False,axis=None,phase=0.,fx=0.):
        """平行移动截面，曲线的相邻截面共用切线。"""
        if isinstance(radii,(float,int)): radii=[radii]*len(path)
        rings=[]
        last=None
        for j,p in enumerate(path):
            t=norm(sub(path[min(j+1,len(path)-1)],path[max(0,j-1)]))
            if last is None: last=axis if axis is not None else (X if abs(t[0])<.83 else Z)
            e=norm(sub(last,mul(t,dot(last,t))))
            if dot(e,e)<.5: e=norm(cross(t,U if abs(t[1])<.9 else X))
            d=cross(t,e)
            r=radii[j]
            rings.append([add(p,add(mul(e,r*cos(phase+tau*i/n)),mul(d,r*sin(phase+tau*i/n)))) for i in range(n+1)])
            last=e
        self.grid(rings,col,mat,closed=True,hard=hard,fx=fx)
        if cap:
            for j,k in ((0,1),(-1,-2)):
                up=sub(path[j],path[k])
                for i in range(n):
                    self.tri(path[j],rings[j][i],rings[j][i+1],col(.5,0 if j==0 else 1) if callable(col) else col,mat,up)

    def timber(self,a,b,w,h,col,mat=WOOD,bev=.09,vec=None,taper=1.0):
        """带倒角、端纹和收分的方木，也用作铆接的板条。"""
        axis=norm(sub(b,a))
        ref=vec or (U if abs(axis[1])<.94 else Z)
        e=norm(cross(ref,axis))
        d=cross(axis,e)
        x,y=w*.5,h*.5
        q=min(w,h)*bev
        shape=[(-x,-y+q),(-x+q,-y),(x-q,-y),(x,-y+q),(x,y-q),(x-q,y),(-x+q,y),(-x,y-q)]
        rows=[[add(p,mul(add(mul(e,t),mul(d,z)),k)) for t,z in shape] for p,k in [(a,1),(b,taper)]]
        for i in range(8):
            k=(i+1)%8
            color=scale(col,1.075 if i%2==0 else (.91 if i==1 else 1.))
            self.quad(rows[0][i],rows[0][k],rows[1][k],rows[1][i],color,mat,uvscale=(1.,length(sub(b,a))/max(.02,w)))
            self.tri(a,rows[0][i],rows[0][k],scale(col,.90),mat,mul(axis,-1))
            self.tri(b,rows[1][i],rows[1][k],scale(col,1.02),mat,axis)

    def ring(self,c,r,s,col,mat,n=18,axis=U,sides=5,flatten=1.):
        e=norm(cross(axis, X if abs(axis[0])<.85 else Z))
        d=cross(axis,e)
        path=[add(c,add(mul(e,r*cos(tau*i/n)),mul(d,r*flatten*sin(tau*i/n)))) for i in range(n+1)]
        self.stem(path,s,col,mat,sides,False,axis=axis)

    def petal(self,c,a,L,w,rise,bow,col,mat=PETAL,taper=.8,detail=5,wind=0.,curl=0.):
        """单瓣具有侧缘起伏、主脉和卷尖。不同花型基于纵剖面变化。"""
        rows=[]
        sides=4 if detail>3 else 2
        for j in range(detail+1):
            v=j/detail
            radius=w*(.025+.975*max(0.,sin(pi*v**taper))**.67)
            row=[]
            for i in range(sides+1):
                u=i*2/sides-1
                z=L*v + curl*abs(u)*v**3
                y=rise*v+bow*sin(v*pi)+radius*(abs(u)**1.75*.35-.075*cos(pi*u))
                row.append(add(c,turn((u*radius,y,z),a)))
            rows.append(row)
        self.grid(rows,lambda u,v:scale(col,(.69+.36*v+.105*abs(2*u-1))),mat,flip=True,fx=lambda u,v:wind*v)

    def copy(self,other,c=O,yaw=0.,s=(1.,1.,1.)):
        start=len(self.pos)//3
        inv=tuple(1./v for v in s)
        for a in range(0,len(other.pos),3):
            self.pos.extend(pose(had(other.pos[a:a+3],s),c,yaw))
            self.nor.extend(norm(turn(had(other.nor[a:a+3],inv),yaw)))
        self.col.extend(other.col)
        self.uv.extend(other.uv)
        self.fx.extend(other.fx)
        self.idx.extend(i+start for i in other.idx)

    def save(self,stream):
        assert len(self.pos)>0 and len(self.idx)>0 and len(self.pos)%3==0
        n=len(self.pos)//3
        assert len(self.nor)==n*3 and len(self.col)==n*4 and len(self.uv)==len(self.fx)==n*2
        assert min(self.idx)>=0 and max(self.idx)<n
        meta=[stream.tell(),n,len(self.idx),self.caption]
        for block in (self.pos,self.nor,self.col,self.uv,self.fx,self.idx):
            block.tofile(stream)
        return meta

class Library:
    def __init__(self,tag):
        self.tag=tag
        self.models={}
        self.file=(ART/f"30_{tag}.h30").open("wb")
        self.file.write(b"HONEY30\x01")
        assert sys.byteorder=="little"

    def store(self,m):
        assert m.name not in self.models,m.name
        self.models[m.name]=m.save(self.file)

    def close(self):
        self.file.close()
        writejson(ART/f"30_{self.tag}.json",self.models)
        print(f"{self.tag} · {len(self.models)} 个曲面件 · {sum(m[2] for m in self.models.values())//3:,} 三角面 · {sum(m[1] for m in self.models.values()):,} 顶点")
