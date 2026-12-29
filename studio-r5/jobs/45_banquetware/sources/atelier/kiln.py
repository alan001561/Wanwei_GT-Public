"""瓷宴馆的米制曲面小工坊。右手坐标，Y 向上。所有三角形按几何法线逆时针存储。"""
from pathlib import Path
from math import sin,cos,tau,pi,sqrt,atan2,hypot,radians,exp
from collections import defaultdict
import json,struct,zlib,random,hashlib,os,tempfile
from contextlib import contextmanager
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'project/districts/glass_deep/45_banquetware/art'
SRC = ROOT / 'sources'
PROOF = ROOT / 'proof'
ORIGIN=(0.,0.,0.)
UP=(0.,1.,0.)
@contextmanager
def new_source(path):
    """新制件在同目录成形再换名，后续再制也不会改写同卷固定版所指向的数据。"""
    path=Path(path)
    if (ROOT/'ready.json').exists() or path.is_symlink() or not path.resolve().is_relative_to(ROOT):
        raise RuntimeError('请在本组未冻结的工作副本中制作')
    with tempfile.NamedTemporaryFile(mode='wb',dir=path.parent,prefix='45_make_',suffix='.partial',
                                     delete=False) as out:
        yield out
        out.flush()
    os.replace(out.name,path)

def put_source(path,content):
    with new_source(path) as output:
        output.write(content)

def out_json(path, value, indent=None):
    text=json.dumps(value,ensure_ascii=False,indent=indent,allow_nan=False,separators=(',',':'))+'\n'
    put_source(path,text.encode('utf-8'))

def plus(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def diff(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,k): return (a[0]*k,a[1]*k,a[2]*k)
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b):
    return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(a): return sqrt(dot(a,a))
def norm(a): return mul(a,1/max(length(a),1e-14))
def mix(a,b,t): return plus(mul(a,1-t),mul(b,t))
def shift(p,x=0,y=0,z=0): return plus(p,(x,y,z))
def rot(p,a):
    c,s=cos(a),sin(a)
    return (c*p[0]+s*p[2],p[1],-s*p[0]+c*p[2])
def polar(r,a,h=0): return (r*cos(a),h,r*sin(a))
def ramp(c,f):
    return ''.join(f'{min(255,max(0,int(int(c[j:j+2],16)*f))):02x}' for j in (0,2,4))
def rgb(s):
    return tuple(int(s[i:i+2],16) for i in (0,2,4))

class Part:
    def __init__(self):
        self.v,self.uv,self.f,self.c=[],[],[],[]
        self.seams=[]
    def add(self,verts,uvs,faces,col,seams=()):
        n=len(self.v)
        self.v.extend(verts)
        self.uv.extend(uvs)
        self.f.extend((a+n,b+n,c+n) for a,b,c in faces)
        self.seams.extend((a+n,b+n) for a,b in seams)
        if isinstance(col,str):
            self.paint(len(self.v),col)
        else:
            for last,c in col: self.paint(last+n,c)
    def paint(self,last,c):
        if len(self.c) and self.c[-1][1]==c: self.c[-1]=(last,c)
        else: self.c.append((last,c))
    def binary(self):
        v=np.asarray(self.v,dtype='<f4')
        f=np.asarray(self.f,dtype='<i4')
        uv=np.asarray(self.uv,dtype='<f4')
        assert len(v)==len(uv) and len(v)==self.c[-1][0]
        assert np.isfinite(v).all() and np.isfinite(uv).all()
        a,b,c=(v[f[:,i]] for i in range(3))
        fn=np.cross(b-a,c-a)
        valid=(fn*fn).sum(axis=1)>1.e-24
        if not valid.all(): f,fn=f[valid],fn[valid]
        assert len(f)
        n=np.zeros_like(v)
        # 面积加权，不跨独立断面抹平棱角。闭合的 UV 缝两侧使用同一法线。
        for i in range(3): np.add.at(n,f[:,i],fn)
        if self.seams:
            s,t=np.array(self.seams).T
            n[s]=n[t]=n[s]+n[t]
        ll=np.linalg.norm(n,axis=1)
        bad=ll<1.e-14
        n[bad]=(0,1,0)
        n[~bad]/=ll[~bad,None]
        # UV 微分和 Gram-Schmidt。零 UV 面用局部正交向量，避免汤底和底足的极点出现 NaN。
        e1=v[f[:,1]]-v[f[:,0]];e2=v[f[:,2]]-v[f[:,0]]
        d1=uv[f[:,1]]-uv[f[:,0]];d2=uv[f[:,2]]-uv[f[:,0]]
        det=d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]
        use=abs(det)>1.e-11
        det[use]=1/det[use];det[~use]=0
        tangent=(e1*d2[:,1,None]-e2*d1[:,1,None])*det[:,None]
        bitangent=(e2*d1[:,0,None]-e1*d2[:,0,None])*det[:,None]
        u=np.zeros_like(v);vv=np.zeros_like(v)
        for i in range(3):
            np.add.at(u,f[:,i],tangent);np.add.at(vv,f[:,i],bitangent)
        u-=n*(u*n).sum(axis=1)[:,None]
        mask=np.linalg.norm(u,axis=1)<1.e-7
        fallback=n[mask]
        axis=np.eye(3,dtype=np.float32)[abs(fallback).argmin(axis=1)]
        u[mask]=np.cross(fallback,axis)
        u/=np.linalg.norm(u,axis=1)[:,None]
        hand=np.where((np.cross(n,u)*vv).sum(axis=1)<0,-1.,1.)
        tt=np.column_stack([u,hand]).astype('<f4')
        # Godot 采用顺时针正面，母件编辑器回读时再反转。
        return (v.tobytes()+n.tobytes()+uv.tobytes()+tt.tobytes()+f[:,[0,2,1]].tobytes(),
                [len(v),len(f)*3,self.c],v.min(axis=0),v.max(axis=0))

class Mesh:
    def __init__(self):
        self.parts=defaultdict(Part)
        self.sockets={}
    def socket(self,id,p):
        self.sockets[id]=list(p)
    def put(self,m,pos=ORIGIN,yaw=0,scale=(1,1,1),pitch=0,roll=0,paint=None):
        cx,sx=cos(pitch),sin(pitch)
        cy,sy=cos(yaw),sin(yaw)
        cz,sz=cos(roll),sin(roll)
        def apply(p):
            x,y,z=p[0]*scale[0],p[1]*scale[1],p[2]*scale[2]
            if roll: x,y=cz*x-sz*y,sz*x+cz*y
            if pitch: y,z=cx*y-sx*z,sx*y+cx*z
            return (pos[0]+cy*x+sy*z,pos[1]+y,pos[2]-sy*x+cy*z)
        for mat,q in m.parts.items():
            self.parts[mat].add(map(apply,q.v),q.uv,q.f,paint or q.c,q.seams)
    def quad(self,vs,mat,col,uv=None,flip=False):
        uvs=uv if uv is not None else [(0,0),(1,0),(1,1),(0,1)]
        self.parts[mat].add(vs,uvs,[(0,2,1),(0,3,2)] if flip else [(0,1,2),(0,2,3)],col)
    def tri(self,vs,mat,col,uv=None):
        self.parts[mat].add(vs,uv or [(0,0),(1,0),(.5,1)],[(0,1,2)],col)
    def grid(self,rows,mat,col,uv=None,flip=False,wrap=False,close=False):
        # 列方向 × 行方向给出正面。
        h,w=len(rows),len(rows[0])
        f=[]; seams=[]
        for j in range(h-1):
            for i in range(w-1):
                a=j*w+i
                f.extend(((a,a+w,a+1),(a+1,a+w,a+w+1)) if flip else
                         ((a,a+1,a+w),(a+1,a+w+1,a+w)))
        if wrap: seams+=[(j*w,j*w+w-1) for j in range(h)]
        if close: seams+=[(i,i+w*(h-1)) for i in range(w)]
        self.parts[mat].add((p for r in rows for p in r),
            (uv(i,j) if uv else (i/(w-1),j/(h-1)) for j in range(h) for i in range(w)),f,col,seams)
    def lathe(self,p,profile,mat,col,n=32,petals=0,wave=0,ratio=1,repeat=1,deform=None,inward=False):
        # 剖面从底心出发，沿外壁上行，收至内底心。
        rows=[]; run=[0.]
        for j,(r,h) in enumerate(profile):
            row=[]
            if j: run.append(run[-1]+hypot(r-profile[j-1][0],h-profile[j-1][1]))
            for i in range(n+1):
                a=tau*i/n
                rr=r*(1+wave*cos(a*petals)) if petals else r
                t=(rr*cos(a),h,rr*sin(a)*ratio)
                if deform: t=deform(t,a,j)
                row.append(plus(p,t))
            rows.append(row)
        self.grid(rows,mat,col,lambda i,j:(repeat*i/n,run[j]/max(.000001,run[-1])),not inward,True)
    def hoop(self,p,r,rim,mat,col,n=36,steps=6,ratio=1,petals=0,wave=0,slim=1):
        prof=[(r+rim*cos(tau*i/steps),slim*rim*sin(tau*i/steps)) for i in range(steps+1)]
        self.lathe(p,prof,mat,col,n,petals,wave,ratio)
    def ovoid(self,p,d,mat,col,n=16,h=9,yaw=0,bend=None):
        def ell(t,a,j):
            v=(t[0]*d[0],t[1]*d[1],t[2]*d[2])
            if bend: v=bend(v,a,j/h)
            return rot(v,yaw)
        self.lathe(p,[(max(0,cos(pi*(j/h-.5))),sin(pi*(j/h-.5))) for j in range(h+1)],
                   mat,col,n,deform=ell)
    def tube(self,path,r,mat,col,n=8,ratio=1,repeat=1,caps=True,hint=None):
        # 用前一截面的法向作平行移动，弯曲面条和绳索保持横截面连续。
        rows=[]; run=[0.]
        last=hint
        for j,p in enumerate(path):
            tangent=norm(diff(path[min(j+1,len(path)-1)],path[max(0,j-1)]))
            if j: run.append(run[-1]+length(diff(p,path[j-1])))
            if last is None or abs(dot(last,tangent))>.995:
                last=(1,0,0) if abs(tangent[0])<.9 else (0,0,1)
            u=norm(diff(last,mul(tangent,dot(tangent,last))))
            v=cross(tangent,u)
            rad=r[j] if isinstance(r,(tuple,list,np.ndarray)) else r
            rows.append([plus(p,plus(mul(u,rad*cos(tau*i/n)),mul(v,ratio*rad*sin(tau*i/n)))) for i in range(n+1)])
            last=u
        self.grid(rows,mat,col,lambda i,j:(i/n,repeat*run[j]/max(.000001,run[-1])),wrap=True)
        if caps:
            for j in (0,-1):
                self.parts[mat].add(rows[j][:-1]+[path[j]],
                   [(.5+.5*cos(tau*i/n),.5+.5*sin(tau*i/n)) for i in range(n)]+[(.5,.5)],
                   [(n,(i+1)%n,i) if j==0 else (n,i,(i+1)%n) for i in range(n)],col)
    def block(self,p,d,mat,col,b=.0,yaw=0,freq=1):
        # 以实际长宽投影各面，做出四角切边和上下沿倒角。
        x,y,z=[q*.5 for q in d]
        b=min(b,x*.66,y*.66,z*.66)
        def ring(r,h,k):
            seq=[(-x+r+k,-z+r),(x-r-k,-z+r),(x-r,-z+r+k),(x-r,z-r-k),
                 (x-r-k,z-r),(-x+r+k,z-r),(-x+r,z-r-k),(-x+r,-z+r+k)]
            if b==0: seq=seq[::2]
            return [plus(p,rot((u,h,v),yaw)) for u,v in seq]
        levels=[ring(b,-y,b*.45),ring(0,-y+b,b),ring(0,y-b,b),ring(b,y,b*.45)] if b else [ring(0,-y,0),ring(0,y,0)]
        count=len(levels[0])
        for j,s in enumerate(levels[:-1]):
            t=levels[j+1]
            for i in range(count):
                a,b1=s[i-1],s[i]
                c,d=t[i],t[i-1]
                w=length(diff(a,b1))*freq; h=length(diff(b1,c))*freq
                self.quad((a,b1,c,d),mat,col,[(0,0),(w,0),(w,h),(0,h)],True)
        for j in [0,-1]:
            self.parts[mat].add(levels[j],[(u[0]*freq,u[2]*freq) for u in levels[j]],
                [(0,i,i+1) if j==0 else (0,i+1,i) for i in range(1,count-1)],col)

class Bank:
    """一个按件随机读取的本地网格库。无对象反序列化，无运行脚本。"""
    def __init__(self,name):
        self.name=name
        self.writer=new_source(ART/(name+'.bin'))
        self.data=self.writer.__enter__()
        self.data.write(b'BW45.02\n')
        self.index={}
    def add(self,key,m):
        assert key not in self.index,key
        parts=[]; chunks=[]; mins=[];maxs=[]
        for mat,p in m.parts.items():
            if not p.f: continue
            buf,meta,vmin,vmax=p.binary()
            chunks.append(buf)
            parts.append([mat]+meta)
            mins.append(vmin);maxs.append(vmax)
        assert parts,key
        a=np.min(mins,axis=0).round(6).tolist()
        b=np.max(maxs,axis=0).round(6).tolist()
        raw=b''.join(chunks)
        compressed=zlib.compress(raw,4)
        self.index[key]={'at':self.data.tell(),'size':len(compressed),'raw':len(raw),'s':parts,
                        'min':a,'max':b,'sockets':m.sockets}
        self.data.write(compressed)
    def close(self):
        self.writer.__exit__(None,None,None)
        out_json(ART/(self.name+'.json'),self.index)
        print(self.name,'网格',len(self.index),'三角面',sum(s[2]//3 for k in self.index.values() for s in k['s']),
              '压缩字节',self.data.tell() if not self.data.closed else (ART/(self.name+'.bin')).stat().st_size)

def load_part(raw,start,n,ni):
    a=np.frombuffer(raw,dtype='<f4',offset=start,count=n*8)
    faces=np.frombuffer(raw,dtype='<i4',offset=start+n*48,count=ni).reshape(-1,3)[:,[0,2,1]]
    return (a[:3*n].reshape(-1,3),a[3*n:6*n].reshape(-1,3),a[6*n:].reshape(-1,2),
            faces,start+48*n+4*ni)
