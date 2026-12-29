"""38 · 按米建模，共用的截面扫掠、雕刻和材质分组。右手坐标，Y 朝上。
导出物保存非共享的 UV 缝，法线和正向均可独立检查。只使用 Python 标准库。
"""
from math import sqrt, cos, sin, pi, tau, atan2
from pathlib import Path
from array import array
import random, struct, zlib, json

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"project/districts/glass_deep/38_orchidshade/forms"
OUT.mkdir(exist_ok=True)
UP=(0.,1.,0.)
X=(1.,0.,0.)
Z=(0.,0.,1.)
WHITE=(1.,1.,1.)
ZERO=(0.,0.,0.)

def add(a,b):return a[0]+b[0],a[1]+b[1],a[2]+b[2]
def sub(a,b):return a[0]-b[0],a[1]-b[1],a[2]-b[2]
def dot(a,b):return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def mul(a,f):return a[0]*f,a[1]*f,a[2]*f
def mix(a,b,t):return add(a,mul(sub(b,a),t))
def cross(a,b):return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def mag(a):return sqrt(dot(a,a))
def unit(a):
    m=mag(a)
    return mul(a,1/m) if m>1e-8 else UP
def polar(t,r=1.,h=0.):return (cos(t)*r,h,sin(t)*r)
def offset(p,x=0.,y=0.,z=0.):return p[0]+x,p[1]+y,p[2]+z
def frame(d):
    a=unit(cross(d,UP if abs(d[1])<.92 else X))
    return a,cross(d,a)
def tint(c,s):return tuple(max(.001,min(v*s,1.)) for v in c)

class Surface:
    def __init__(self):
        self.pos,self.nor,self.uv,self.color=[array('f') for _ in range(4)]
        self.idx=array('I')
    def v(self,p,n,uv,c):
        self.pos.extend(p);self.nor.extend(n);self.uv.extend(uv)
        self.color.extend(c)
        if len(c)==3:self.color.append(1.)
        return len(self.pos)//3-1
    def quad(self,a,b,c,d):
        self.idx.extend((a,b,c,a,c,d))
    def grid(self,start,rows,cols,flip=False):
        for i in range(rows-1):
            for j in range(cols-1):
                a=start+i*cols+j
                if flip:self.quad(a,a+cols,a+cols+1,a+1)
                else:self.quad(a,a+1,a+cols+1,a+cols)
    def size(self):return len(self.pos)//3
    def split_sharp(self):
        # 枝杈回折处和器口内缘如果跨越了法线半球，将这一面切为硬边。
        # 保持原三角的空间位置、绕序与 UV，不强迫远侧法线参与本面插值。
        for j in range(0,len(self.idx),3):
            ia,ib,ic=self.idx[j:j+3]
            a,b,c=(self.pos[k*3:k*3+3] for k in (ia,ib,ic))
            normal=cross(sub(b,a),sub(c,a))
            avg=tuple(self.nor[ia*3+k]+self.nor[ib*3+k]+self.nor[ic*3+k] for k in range(3))
            if dot(normal,avg)<-1e-14:
                normal=unit(normal)
                for i,k in enumerate((ia,ib,ic)):
                    self.idx[j+i]=self.v(self.pos[k*3:k*3+3],normal,self.uv[k*2:k*2+2],self.color[k*4:k*4+4])

class Model:
    def __init__(self,desc="",seed=38,low=0):
        self.desc=desc
        self.s={}
        self.r=random.Random(seed)
        self.mounts={}
        self.low=low
    def surface(self,m):
        if m not in self.s:self.s[m]=Surface()
        return self.s[m]
    def hook(self,name,p):
        self.mounts[name]=[round(n,5) for n in p]
    def face(self,m,points,c=WHITE,scale=1.,flip=False):
        if flip:points=points[::-1]
        s=self.surface(m);a=s.size()
        q=points[0];u=unit(sub(points[1],q))
        n=unit(cross(u,sub(points[-1],q)));v=cross(n,u)
        for p in points:
            d=sub(p,q)
            s.v(p,n,(dot(u,d)*scale,dot(v,d)*scale),c)
        for i in range(1,len(points)-1):s.idx.extend((a,a+i,a+i+1))
    def tube(self,m,path,radii,c=WHITE,n=8,wrinkle=0.,caps=True,uvscale=1.,smooth=True):
        if isinstance(radii,(int,float)):radii=[radii]*len(path)
        s=self.surface(m);a=s.size();height=0.;u=None
        if not smooth:n=max(4,n)
        for i,p in enumerate(path):
            f=max(i-1,0);b=min(i+1,len(path)-1)
            d=unit(sub(path[b],path[f]))
            if u is None or abs(dot(d,u))>.98:u,v=frame(d)
            else:u=unit(sub(u,mul(d,dot(u,d))));v=cross(d,u)
            if i:height+=mag(sub(p,path[i-1]))
            slope=(radii[b]-radii[f])/max(.0001,mag(sub(path[b],path[f])))
            for j in range(n+1):
                t=tau*j/n
                w=add(mul(u,cos(t)),mul(v,sin(t)))
                r=radii[i]*(1+wrinkle*(.42*cos(5*t+i*.24)+.74*sin(3*t-i*.3)+.22*sin(8*t+i*.6)))
                color=tint(c,1+wrinkle*.55*sin(5*t+i*.5))
                s.v(add(p,mul(w,r)),unit(sub(w,mul(d,slope))),(j/n*max(.22,radii[0]*tau)*uvscale,height*uvscale),color)
        s.grid(a,len(path),n+1)
        if caps:
            for i in (0,len(path)-1):
                pts=[tuple(s.pos[(a+i*(n+1)+j)*3:(a+i*(n+1)+j)*3+3]) for j in range(n)]
                self.face(m,pts,tint(c,.92),scale=uvscale,flip=i==0)
    def beam(self,m,a,b,width,height=None,c=WHITE,bevel=.012,up=UP):
        d=unit(sub(b,a))
        if abs(dot(d,up))>.99:up=X
        u=unit(cross(up,d));v=cross(d,u)
        w=width*.5;h=(height or width)*.5
        k=0 if self.low else min(w*.68,h*.68,bevel)
        profile=[(-w,-h),(w,-h),(w,h),(-w,h)] if not k else [
          (-w+k,-h),(w-k,-h),(w,-h+k),(w,h-k),(w-k,h),(-w+k,h),(-w,h-k),(-w,-h+k)]
        aa=[add(a,add(mul(u,x),mul(v,y))) for x,y in profile]
        bb=[add(p,sub(b,a)) for p in aa]
        for i in range(len(aa)):
            self.face(m,[aa[i-1],aa[i],bb[i],bb[i-1]],c)
        self.face(m,aa,tint(c,.89),flip=True);self.face(m,bb,tint(c,.89))
    def lathe(self,m,p,profile,c=WHITE,n=16,flute=0.,lobes=5,tilt=0.,scale=1.):
        # 剖面从下到上。可反向收口形成器皿内壁。
        s=self.surface(m);a=s.size()
        for i,(r,y) in enumerate(profile):
            ra,ya=profile[max(i-1,0)];rb,yb=profile[min(i+1,len(profile)-1)]
            col=c[i] if isinstance(c,list) else c
            for j in range(n+1):
                t=-tau*j/n
                radius=max(.00015,r)*(1+flute*cos(t*lobes+y*2))
                q=add(p,polar(t,radius,y))
                s0=max(.0000001,sqrt((r-ra)**2+(y-ya)**2))
                s1=max(.0000001,sqrt((rb-r)**2+(yb-y)**2))
                normal=unit(polar(t,(y-ya)/s0+(yb-y)/s1,-((r-ra)/s0+(rb-r)/s1)))
                s.v(offset(q,x=tilt*y),normal,(scale*j/n,scale*i/(len(profile)-1)),col)
        s.grid(a,len(profile),n+1)
    def bulb(self,m,p,size,c=WHITE,n=10,h=6,rough=0.,direction=UP):
        if isinstance(size,(int,float)):size=(size,)*3
        d=unit(direction)
        u,v=(X,mul(Z,-1)) if d==UP else frame(d)
        s=self.surface(m);a=s.size()
        for i in range(h+1):
            phi=(i/h-.5)*(pi-.014)
            for j in range(n+1):
                t=tau*j/n
                q=cos(phi)*cos(t),sin(phi),cos(phi)*sin(t)
                off=add(add(mul(u,q[0]*size[0]),mul(v,q[2]*size[2])),mul(d,q[1]*size[1]))
                f=1+rough*cos(phi)**2*(.37*sin(t*4+phi*3)+.4*cos(3*t-phi)*cos(phi)+.27*sin(6*phi+t))
                normal=unit(add(add(mul(u,q[0]/size[0]),mul(v,q[2]/size[2])),mul(d,q[1]/size[1])))
                s.v(add(p,mul(off,f)),normal,(j/n,i/h),tint(c,1+rough*.3*sin(t+phi)))
        s.grid(a,h+1,n+1)
    def leaf(self,p,d,width,c=WHITE,curl=.015,segments=5,m="leaf",twist=0.,saw=.0):
        along=unit(d)
        side,bend=frame(along)
        u=add(mul(side,cos(twist)),mul(bend,sin(twist)))
        norm=unit(cross(u,along))
        if norm[1]<0:u=mul(u,-1);norm=mul(norm,-1)
        s=self.surface(m);a=s.size()
        for j in range(segments+1):
            t=j/segments
            arc=sin(t*pi)
            w=width*(.025+arc**.72*(1.18-.37*t))*(1-saw*(j%2))
            center=add(add(p,mul(d,t)),mul(norm,curl*(1.8*arc-t)))
            for k in (-1,0,1):
                wp=add(add(center,mul(u,k*w)),mul(norm,abs(k)*w*(.26+.12*t)))
                no=unit(add(norm,add(mul(u,-k*.24),mul(along,.29*(2*t-1)))))
                s.v(wp,no,((k+1)*.5,t),tint(c,.78+.22*t))
        s.grid(a,segments+1,3)
    def dump(self,key):
        labels=[k for k,s in self.s.items() if s.idx]
        raw=bytearray(struct.pack("<I",len(labels)));tot=0
        bounds=[[],[],[]]
        stats={}
        for m in labels:
            s=self.s[m]
            if m not in ("leaf","petal"):s.split_sharp()
            assert len(m)<16
            assert s.size()*2==len(s.uv) and s.size()*4==len(s.color)
            raw.extend(struct.pack("<16sII",m.encode("ascii"),s.size(),len(s.idx)))
            for data in (s.pos,s.nor,s.uv,s.color,s.idx):raw.extend(data.tobytes())
            for i in range(3):
                numbers=s.pos[i::3]
                bounds[i].extend((min(numbers),max(numbers)))
            stats[m]=len(s.idx)//3;tot+=stats[m]
        entry={"label":self.desc,"detail":self.low,"triangles":tot,"materials":stats,"mounts":self.mounts,
               "min":[round(min(v),5) for v in bounds],"max":[round(max(v),5) for v in bounds]}
        data=b"O38M"+struct.pack("<I",len(raw))+zlib.compress(raw,3)
        (OUT/("38_"+key+".mesh38")).write_bytes(data)
        return entry

def decode(path):
    data=path.read_bytes()
    assert data[:4]==b"O38M"
    raw=zlib.decompress(data[8:]);assert len(raw)==int.from_bytes(data[4:8],"little")
    off=4
    for _ in range(int.from_bytes(raw[:4],"little")):
        m,n,ni=struct.unpack_from("<16sII",raw,off);off+=24
        slots=[]
        for typecode,count in (('f',n*3),('f',n*3),('f',n*2),('f',n*4),('I',ni)):
            val=array(typecode);val.frombytes(raw[off:off+count*4]);off+=count*4
            slots.append(val)
        yield m.rstrip(b'\0').decode(),slots
    assert off==len(raw)
