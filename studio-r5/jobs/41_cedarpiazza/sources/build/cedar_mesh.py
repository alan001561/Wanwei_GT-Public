"""桂柱白石城，米制 Y 向上。面按朝外逆时针创作，写入 Godot 时反向。"""
from pathlib import Path
from math import sin,cos,atan2,hypot,sqrt,pi,tau,floor,ceil,exp
import json,struct,zlib,random,hashlib,os
from array import array
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
if (ROOT/'ready.json').exists():
    raise RuntimeError('这里是已封存的固定版本。在独立编辑目录中操作源件。')
SRC=ROOT/'sources'
RUN=ROOT/'project/districts/glass_deep/41_cedarpiazza'
LIB=RUN/'materials'
GEO=RUN/'meshes'
for directory in (LIB,GEO,SRC/'surfaces',SRC/'masters',RUN/'sound',ROOT/'proof'):
    directory.mkdir(exist_ok=True,parents=True)

def dump(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,indent=1,allow_nan=False)+'\n',encoding='utf8')

def write_asset(path, data):
    """另写同目录新文件再换名，保留已经交付的硬链接原字节。"""
    if path.is_file() and path.stat().st_nlink > 1:
        fresh = path.with_suffix(path.suffix + '.new')
        with fresh.open('xb') as target:
            target.write(data)
        fresh.replace(path)
    else:
        path.write_bytes(data)

def add(a,b):return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b):return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,t):return (a[0]*t,a[1]*t,a[2]*t)
def dot(a,b):return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a):return sqrt(dot(a,a))
def unit(a):return mul(a,1/max(1e-12,norm(a)))
def rot(p,a):
    x,y,z=p;c,s=cos(a),sin(a)
    return (x*c+z*s,y,z*c-x*s)
def mix(a,b,t):return add(mul(a,1-t),mul(b,t))
def tint(rgb):
    if isinstance(rgb,(int,float)):return (rgb,rgb,rgb)
    return rgb
UP=(0,1,0);Z=(0,0,1);X=(1,0,0);ORIGIN=(0,0,0)
# id，名称，基色，微观粗糙度，UV 每米重复数，表面工艺
MATS=[('limestone','蜜砂灰岩','d5bd91',.79,.53,'stone'), ('chalk','贝灰切石','dfd1b1',.74,.7,'stone'),('foot','潮痕基座','908371',.87,.62,'stone'),('slate','深板岩','575c5c',.77,.59,'slate'),('flag','轮痕路石','b7a68d',.8,.28,'paving'),
('roof','陶瓦','ae5133',.65,.6,'tiles'),('wood','榉木','805437',.69,.77,'grain'),('gold','旧铜金','c18d4e',.39,1.3,'metal'),('malachite','铜绿釉','397b70',.43,1.0,'ceramic'),('leaf','桂叶','478054',.66,.9,'leaf'),
('bread','麦香饼','de9849',.65,2.05,'bread'),('flour','细粉','f3e1b9',.86,2.1,'powder'),('cloth','胭脂织物','b55038',.81,1.6,'cloth'),('linen','原麻','e0c497',.89,1.6,'cloth'),('cliff','层理崖岩','8c7763',.91,.071,'strata'),
('tuff','岩藓','676c51',.96,.28,'moss'),('gravel','泥与砾','997754',.97,.66,'gravel'),('light','灯火','ffd278',.53,1,'light'),('water','流泉','458d8a',.18,.25,'water'),('cobalt','夜蓝彩釉','264953',.54,.8,'ceramic'),
('brick','砂岩砌缝','cbb48c',.85,.29,'bricks'),('inlay','桂枝嵌带','af8551',.62,.87,'inlay'),('bark','桂木树皮','684631',.98,.81,'bark'),('wine','陶盅','b9633b',.51,.98,'ceramic'),('black','炭与焦痕','45352e',.95,.96,'slate')]
ID={m[0]:i for i,m in enumerate(MATS)}
class Mesh:
    def __init__(self,seed=41):
        self.random=random.Random(seed); self.part='主体'; self.data=array('f'); self.sections=[]; self.pins={}; self._key=None
    def mark(self,part):self.part=part
    def pin(self,key,pos):self.pins[key]=pos
    def _tag(self):
        if self.part!=self._key:
            self.sections.append([self.part,len(self.data)//12]);self._key=self.part
    def tri(self,a,b,c,m='limestone',k=1,uv=None,aim=None,nrm=None):
        n=cross(sub(b,a),sub(c,a)); length=norm(n)
        if length<1e-9:return
        n=mul(n,1/length); flip=aim is not None and dot(n,aim)<0
        if flip:n=mul(n,-1)
        idx=ID[m]
        if uv is None:
            scale=MATS[idx][4]; x,y,z=map(abs,n)
            if y>=max(x,z):uv=[(q[0]*scale,q[2]*scale) for q in (a,b,c)]
            elif z>=x:uv=[(q[0]*scale,-q[1]*scale) for q in (a,b,c)]
            else:uv=[(q[2]*scale,-q[1]*scale) for q in (a,b,c)]
        if nrm is None:nrm=(n,n,n)
        self._tag();rgb=tint(k);ps=[a,b,c]
        for j in ((0,2,1) if flip else (0,1,2)):
            self.data.extend((*ps[j],*nrm[j],*uv[j],*rgb,idx))
    def quad(self,a,b,c,d,m='limestone',k=1,uv=None,aim=None,nrm=None):
        self.tri(a,b,c,m,k,uv[:3] if uv else None,aim,nrm[:3] if nrm else None)
        self.tri(a,c,d,m,k,(uv[0],uv[2],uv[3]) if uv else None,aim,(nrm[0],nrm[2],nrm[3]) if nrm else None)
    def join(self,other,p=ORIGIN,yaw=0,scale=1,part=None,shade=1):
        if len(other.data)==0:return
        if part:self.mark(part)
        self._tag(); a=np.frombuffer(other.data,dtype=np.float32).reshape(-1,12).copy()
        c=cos(yaw);s=sin(yaw);basis=np.array(((c,0,-s),(0,1,0),(s,0,c)),dtype=np.float32)
        a[:,:3]=(a[:,:3]*scale)@basis+p;a[:,3:6]=(a[:,3:6]/scale)@basis
        a[:,3:6]/=np.maximum(np.linalg.norm(a[:,3:6],axis=1,keepdims=True),.000001); a[:,8:11]*=shade
        self.data.frombytes(a.tobytes())
    def box(self,p,dims,m='limestone',k=1,bevel=0,yaw=0,base=False):
        x,y,z=(d*.5 for d in dims)
        if base:p=add(p,(0,y,0))
        w=min(bevel,x*.7,y*.68,z*.7)
        if w<=.0002:
            ring=[(-x,-z),(-x,z),(x,z),(x,-z)];rings=[(ring,-y),(ring,y)]
        else:
            ring=[(-x,-z+w),(-x,z-w),(-x+w,z),(x-w,z),(x,z-w),(x,-z+w),(x-w,-z),(-x+w,-z)]
            end=[(a*(1-w*.67/x),b*(1-w*.67/z)) for a,b in ring]
            rings=[(end,-y),(ring,-y+w),(ring,y-w),(end,y)]
        strips=[[add(p,rot((a,h,b),yaw)) for a,b in line] for line,h in rings];n=len(ring)
        for a,b in zip(strips,strips[1:]):
            for i in range(n):
                j=(i+1)%n; self.quad(a[i],a[j],b[j],b[i],m,k)
        for i in range(1,n-1):
            self.tri(strips[0][0],strips[0][i+1],strips[0][i],m,k)
            self.tri(strips[-1][0],strips[-1][i],strips[-1][i+1],m,k)
    def beam(self,a,b,r,m='wood',k=1,n=8,r2=None,caps=True,phase=0):
        w=unit(sub(b,a));v=unit(cross(w,UP if abs(w[1])<.93 else X));u=cross(v,w)
        if r2 is None:r2=r
        def q(i,p,d):
            a=tau*i/n+phase
            return add(p,add(mul(u,d*cos(a)),mul(v,d*sin(a))))
        for i in range(n):
            A=q(i,a,r);B=q(i+1,a,r);C=q(i+1,b,r2);D=q(i,b,r2)
            self.quad(A,B,C,D,m,k,aim=sub(A,a))
            if caps:self.tri(a,B,A,m,k,aim=mul(w,-1));self.tri(b,D,C,m,k,aim=w)
    def lathe(self,p,profile,m='chalk',k=1,n=24,flute=0,amp=0,arc=tau,start=0,smooth=True):
        # 轮廓从下向上，外沿至内壁，半径与相对高度
        rings=[];uvscale=MATS[ID[m]][4];circ=max(max(t[0] for t in profile),.01)*arc*uvscale
        for r,y in profile:
            row=[]
            for i in range(n+1):
                a=start+arc*i/n;d=r*(1-amp*(.5-.5*cos(flute*a)))
                row.append(add(p,(cos(a)*d,y,sin(a)*d)))
            rings.append(row)
        h=0
        for j,(lo,hi) in enumerate(zip(rings,rings[1:])):
            dr=profile[j+1][0]-profile[j][0]; dy=profile[j+1][1]-profile[j][1];hh=h+hypot(dy,dr)*uvscale
            for i in range(n):
                aa=start+arc*i/n;bb=aa+arc/n
                normal=lambda a:unit((cos(a)*dy,-dr,sin(a)*dy))
                na,nb=normal(aa),normal(bb)
                ns=(na,nb,nb,na) if smooth and not flute else None
                s=i/n*circ;t=(i+1)/n*circ
                uv=[(s,-h),(t,-h),(t,-hh),(s,-hh)] if abs(dy)>.0001 else None
                self.quad(lo[i],lo[i+1],hi[i+1],hi[i],m,k,uv,normal((aa+bb)*.5),ns)
            h=hh
    def ring(self,p,r,y,t,m='gold',k=1,n=22):self.lathe(p,[(r-t,y),(r,y-t),(r+t,y),(r,y+t),(r-t,y)],m,k,n)
    def ellipsoid(self,p,r,m='leaf',k=1,n=9,l=5,rough=0,yaw=0):
        rows=[];ns=[]
        for j in range(l+1):
            b=pi*(j/l-.5);row=[];nn=[]
            for i in range(n):
                a=tau*i/n;v=(cos(a)*cos(b),sin(b),sin(a)*cos(b));u=1+(self.random.uniform(-rough,rough) if j not in (0,l) else 0)
                row.append(add(p,rot(tuple(r[t]*v[t]*u for t in range(3)),yaw)))
                nn.append(rot(unit(tuple(v[t]/r[t] for t in range(3))),yaw))
            rows.append(row);ns.append(nn)
        for j in range(l):
            for i in range(n):
                b=(i+1)%n;pts=(rows[j][i],rows[j][b],rows[j+1][b],rows[j+1][i]);nr=(ns[j][i],ns[j][b],ns[j+1][b],ns[j+1][i])
                self.quad(*pts,m,k,aim=nr[2],nrm=nr if rough<.07 else None)
    def wedge(self,p,r0,r1,a,b,thick,m='limestone',k=1,yaw=0,skew=1,ev=0):
        # 拱券逐块拱石，厚度沿 Z
        rings=[]
        for z in (-thick*.5,thick*.5):
            rings.append([add(p,rot((cos(u)*r,sin(u)*r*skew+ev,z),yaw)) for u,r in ((a,r0),(a,r1),(b,r1),(b,r0))])
        front=rot(Z,yaw);lo,hi=rings
        self.quad(*lo,m,k,aim=mul(front,-1));self.quad(*hi,m,k,aim=front)
        for i in range(4):
            j=(i+1)%4;self.quad(lo[i],lo[j],hi[j],hi[i],m,k)
    def arch(self,p,r,w,thick,m='chalk',n=15,yaw=0,skew=1,keystone=True):
        for i in range(n):
            key=keystone and i==n//2
            self.wedge(p,r-(w*.1 if key else 0),r+w*(1.27 if key else 1),i*pi/n+.003,(i+1)*pi/n-.003,thick*(1.12 if key else 1),m,self.random.uniform(.88,1.0),yaw,skew)
    def bounds(self):
        a=np.frombuffer(self.data,dtype=np.float32).reshape(-1,12);return [list(map(float,t)) for t in (a[:,:3].min(0),a[:,:3].max(0))]
    def save(self,name,editable=False):
        a=np.frombuffer(self.data,dtype=np.float32).reshape(-1,12);assert np.isfinite(a).all() and len(a)%3==0 and len(a)>0,name
        if editable:
            directory=ROOT/'scratch'/'mesh';directory.mkdir(exist_ok=True)
            (directory/(name+'.bin')).write_bytes(self.data.tobytes());dump(directory/(name+'.json'),dict(sections=self.sections,pins=self.pins,bounds=self.bounds(),triangles=len(a)//3,materials=sorted(set(map(int,a[:,11])))))
        # 顶点完全一致时复用，保留硬边、色差、UV 接缝
        raw=np.ascontiguousarray(a).view('V48').reshape(-1)
        _,inds,index=np.unique(raw,return_index=True,return_inverse=True)
        pts=a[inds];ix=index.reshape(-1,3)[:,::-1].astype('<i4');blocks=[pts[:,:3],pts[:,3:6],pts[:,6:8],np.column_stack((pts[:,8:11],pts[:,11]/32.0)),ix]
        binary=b''.join(b.tobytes() for b in blocks);packed=zlib.compress(binary,4)
        write_asset(GEO/('41_'+name+'.m41'),struct.pack('<4sIII',b'CP41',len(pts),len(ix)*3,len(binary))+packed)
        return dict(triangles=len(ix),vertices=len(pts),bounds=self.bounds(),pins=self.pins)
