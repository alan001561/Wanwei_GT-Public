"""桂火长宴的米制建模工具。右手，Y 向上；母件面序逆时针，写 Godot 时反转。"""
from math import sin, cos, pi, tau, sqrt, atan2, acos, floor, ceil
from array import array
from pathlib import Path
from random import Random
import struct, json, itertools

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
RUNTIME = ROOT / 'project' / 'districts' / 'glass_deep' / '35_reunion'
STAGE = ROOT / '.sandbox' / 'models'
STAGE.mkdir(parents=True, exist_ok=True)
ORIGIN = (0., 0., 0.)
Y = (0., 1., 0.)
X = (1., 0., 0.)
Z = (0., 0., 1.)

def add(a,b): return a[0]+b[0], a[1]+b[1], a[2]+b[2]
def sub(a,b): return a[0]-b[0], a[1]-b[1], a[2]-b[2]
def mul(a,k): return a[0]*k, a[1]*k, a[2]*k
def offset(a,b,k): return a[0]+b[0]*k,a[1]+b[1]*k,a[2]+b[2]*k
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def length(a): return sqrt(dot(a,a))
def unit(a): return mul(a,1./max(length(a),1e-12))
def lerp(a,b,t): return offset(a,sub(b,a),t)
def rotate(a,t): return a[0]*cos(t)+a[2]*sin(t),a[1],a[2]*cos(t)-a[0]*sin(t)
def radial(t,r=1,h=0): return sin(t)*r,h,cos(t)*r
def polar(center,t,r,h=0): return add(center,radial(t,r,h))
def cubic(p,a,b,q,t):
    return tuple((1-t)**3*x+3*t*(1-t)**2*y+3*t*t*(1-t)*z+t**3*w for x,y,z,w in zip(p,a,b,q))
def curve(points,n=12): return [cubic(*points,i/n) for i in range(n+1)]
def rgb(h): return tuple(int(h[i:i+2],16)/255. for i in (0,2,4))

# 色值为画师输入的 sRGB，材质种类和局部参数保存在第二 UV。
def finish(h,kind=0,accent=0.0): return (*rgb(h),kind,accent)
def tint(c,k): return (*[min(.999,max(.003,v*k)) for v in c[:3]],*c[3:])
def custom(c,w): return (*c[:4],w)
SLATE=finish('536775',0)
LIME=finish('88918a',0)
BASALT=finish('334758',0)
PALE=finish('b9b091',0)
WOOD=finish('995534',1)
PINE=finish('67382c',1)
LACQUER=finish('ab3825',2)
BLACK=finish('372634',2)
JASPER=finish('236160',2)
JADE=finish('67ab95',2)
CREAM=finish('f7e8c4',2)
GOLD=finish('efb456',3)
BRONZE=finish('965433',3)
TEA=finish('627d39',4)
LEAF=finish('2e7451',4)
BARK=finish('6c4835',5)
SILK=finish('bb4423',6)
INDIGO=finish('26435c',6)
PAPER=finish('f2bc62',7)
HONEY=finish('ffb531',8)
RICE=finish('fff4d5',8)
RIVER=finish('28878d',9)
GLOW=finish('ffd781',10)
POOL=finish('76d6d0',11)
PETAL=finish('ffca52',12)
VINE=finish('74943e',13)
TILE=finish('2e595c',14)
MOSS=finish('486854',15)
ROPE=finish('cd965b',16)
SAND=finish('bd8560',17)
RAMIE=finish('efddaa',6)

def oriented_path(points):
    last = None
    distance = 0.0
    for i,p in enumerate(points):
        if i: distance += length(sub(p,points[i-1]))
        t=unit(sub(points[min(i+1,len(points)-1)],points[max(0,i-1)]))
        if last is None: last= X if abs(t[0])<.92 else Z
        u=unit(sub(last,mul(t,dot(t,last))))
        v=cross(t,u)
        last=u
        yield p,t,u,v,distance

class Mesh:
    def __init__(self,name):
        self.name=name
        self.v=[];self.n=[];self.uv=[];self.feature=[];self.c=[];self.idx=[]
    def vertex(self,p,n,uv,c):
        self.v.append(p); self.n.append(n); self.uv.append(uv)
        self.feature.append((float(c[3]),c[4]))
        self.c.append((*c[:3],1.))
        return len(self.v)-1
    def triangle(self,a,b,c,guide=None):
        vec=cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a]))
        if dot(vec,vec)<1.e-19: return
        if guide is not None and dot(vec,guide)<0:b,c=c,b
        self.idx.extend((a,b,c))
    def face(self,pts,c,hint=None,uv=None,normals=None,cols=None):
        n=unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])))
        if length(n)<.5:
            if len(pts)<4:return
            n=unit(cross(sub(pts[2],pts[0]),sub(pts[3],pts[0])))
            if length(n)<.5:return
        if hint is not None and dot(n,hint)<0: n=mul(n,-1)
        if uv is None:
            u=unit(sub(pts[1],pts[0]))
            v=cross(n,u)
            uv=[(dot(sub(p,pts[0]),u),dot(sub(p,pts[0]),v)) for p in pts]
        first=len(self.v)
        for i,p in enumerate(pts):self.vertex(p,n if normals is None else normals[i],uv[i],c if cols is None else cols[i])
        for i in range(1,len(pts)-1):self.triangle(first,first+i,first+i+1,n)
    def quad(self,a,b,c,d,col,hint=None,**kw):self.face([a,b,c,d],col,hint,**kw)
    def strip(self,sections,col,hint=None):
        for i in range(len(sections)-1):
            a,b=sections[i];d,c=sections[i+1]
            self.quad(a,b,c,d,col,hint)
    def sew(self,rows,guide=None):
        for i in range(1,len(rows)):
            for j in range(1,len(rows[i])):
                a,b,c,d=rows[i-1][j-1],rows[i-1][j],rows[i][j],rows[i][j-1]
                n=guide if guide else self.n[a]
                self.triangle(a,b,c,n);self.triangle(a,c,d,n)
    def sweep(self,points,r,c,n=8,cap=True,flute=0.,flat=1.,twist=0.):
        rs = [r]*len(points) if isinstance(r,(float,int)) else r
        rows=[]; centers=[]
        for i,(p,t,u,v,s) in enumerate(oriented_path(points)):
            row=[]
            ri=rs[i]
            prev=max(0,i-1);nxt=min(len(points)-1,i+1)
            slope=(rs[nxt]-rs[prev])/max(.0001,length(sub(points[nxt],points[prev])))
            for j in range(n+1):
                a=tau*j/n
                theta=a+twist*i
                disp=add(mul(u,cos(theta)),mul(v,sin(theta)*flat))
                k=1+flute*(sin(a*5+i*.43)+.55*sin(a*3-i*.37))
                q=offset(p,disp,ri*k)
                normal=unit(offset(add(mul(u,cos(theta)),mul(v,sin(theta)/flat)),t,-slope))
                row.append(self.vertex(q,normal,(a*rs[0],s),tint(c,1+(k-1)*.74) if flute else c))
            rows.append(row);centers.append((p,t))
        self.sew(rows)
        if cap:
            for i,sign in [(0,-1),(-1,1)]:
                row=rows[i];p,t=centers[i]
                self.face([self.v[j] for j in row[:-1]],c,mul(t,sign))
    def lathe(self,p,profile,c,n=20,stretch=1.,yaw=0.,rip=0.,closed=True):
        # profile 自底向上，内壁由上向下，允许轮廓回转。
        rows=[];s=0.
        for i,(r,h) in enumerate(profile):
            r0,h0=profile[max(0,i-1)];r1,h1=profile[min(len(profile)-1,i+1)]
            if i:s+=sqrt((r-r0)**2+(h-h0)**2)
            row=[]
            for j in range(n+1):
                a=tau*j/n
                rr=r*(1+rip*cos(a*8))
                normal=unit(rotate((sin(a)*(h1-h0),r0-r1,cos(a)*(h1-h0)/stretch),yaw))
                if length(normal)<.5:normal=radial(a+yaw)
                point=add(p,rotate((sin(a)*rr,h,cos(a)*rr*stretch),yaw))
                row.append(self.vertex(point,normal,(a*max(r,.001),s),c))
            rows.append(row)
        self.sew(rows)
        if closed:
            for i,sign in [(0,-1),(-1,1)]:
                if profile[i][0]>.00001:
                    self.face([self.v[k] for k in rows[i][:-1]],c,mul(Y,sign))
    def torus(self,p,r,w,c,n=24,m=6,stretch=1.,yaw=0.,start=0.,end=tau):
        rows=[]
        for i in range(n+1):
            a=start+(end-start)*i/n
            o=add(p,rotate((sin(a)*r,0,cos(a)*r*stretch),yaw))
            axis=unit(rotate((sin(a),0,cos(a)/stretch),yaw))
            row=[]
            for j in range(m+1):
                b=tau*j/m
                normal=add(mul(axis,cos(b)),mul(Y,sin(b)))
                row.append(self.vertex(offset(o,normal,w),normal,(a*r,b*w),c))
            rows.append(row)
        self.sew(rows)
    def beam(self,a,b,w,d,c,bevel=.07,reference=Y,top_scale=1.):
        # 带斜切棱的木料、石料。第一根横轴朝外，第二根为厚度。
        t=unit(sub(b,a))
        if abs(dot(t,reference))>.999:reference=Z
        u=unit(cross(t,reference));v=unit(cross(u,t))
        f=1-2*bevel
        ring=[(-f,-1),(f,-1),(1,-f),(1,f),(f,1),(-f,1),(-1,f),(-1,-f)]
        def make(p,k):return [offset(offset(p,u,w*x*k/2),v,d*y*k/2) for x,y in ring]
        r0=make(a,1.);r1=make(b,top_scale)
        for j in range(8):
            k=(j+1)%8
            hint=sub(lerp(r0[j],r0[k],.5),a)
            self.quad(r0[j],r1[j],r1[k],r0[k],tint(c,1.06 if j%2 else 1),hint)
        self.face(r0,c,mul(t,-1));self.face(r1,c,t)
    def sphere(self,p,rx,ry,rz,c,n=10,m=6,yaw=0.,rip=0.):
        prof=[(rx*cos(pi*(i/m-.5)),ry*sin(pi*(i/m-.5))) for i in range(m+1)]
        self.lathe(p,prof,c,n,rz/rx,yaw,rip,False)
    def paste(self,other,point=ORIGIN,yaw=0.,scale=1.):
        k=len(self.v)
        if isinstance(scale,(int,float)):scale=(scale,)*3
        self.v.extend(add(point,rotate(tuple(q*s for q,s in zip(p,scale)),yaw)) for p in other.v)
        self.n.extend(unit(rotate(tuple(q/s for q,s in zip(p,scale)),yaw)) for p in other.n)
        self.uv.extend(other.uv);self.feature.extend(other.feature);self.c.extend(other.c)
        self.idx.extend(i+k for i in other.idx)
    def bounds(self):
        return [list(map(min,zip(*self.v))),list(map(max,zip(*self.v)))]
    def save(self):
        if not self.idx:raise ValueError(self.name)
        with (STAGE/(self.name+'.m35')).open('wb') as f:
            f.write(struct.pack('<4sII',b'M35A',len(self.v),len(self.idx)))
            for data in (self.v,self.n,self.uv,self.feature,self.c):
                array('f',itertools.chain.from_iterable(data)).tofile(f)
            # 母件保留右手 CCW，二进制转 Godot 时统一翻面。
            array('I',self.idx).tofile(f)
        return dict(name=self.name,vertices=len(self.v),triangles=len(self.idx)//3,
                    bounds=[[round(x,5) for x in a] for a in self.bounds()])

def save_json(path,body,pretty=False):
    path.parent.mkdir(exist_ok=True,parents=True)
    path.write_text(json.dumps(body,ensure_ascii=False,indent=2 if pretty else None,
                               separators=None if pretty else (',',':'),allow_nan=False)+'\n',encoding='utf-8')
