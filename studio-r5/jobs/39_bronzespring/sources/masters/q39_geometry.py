# -*- coding: utf-8 -*-
"""米制曲面工坊。工作系与 Godot 相同，+Y 向上，+Z 面向访客；Blender 中 -Y 朝访客。"""
from math import sin, cos, pi, tau, sqrt, atan2, hypot
from pathlib import Path
from collections import defaultdict
import json, math, struct, zlib
import numpy as np

JOB = Path(__file__).resolve().parents[2]
ART = JOB/'project/districts/glass_deep/39_bronzespring/art'
ORIGIN = (0.,0.,0.)
UP=(0.,1.,0.)
FRONT=(0.,0.,1.)
RIGHT=(1.,0.,0.)
MATERIALS = {
# 纹理、色罩、金属性、粗糙度乘数、法线力度、自发光
 'cast':['bronze','ebeddb',.66,1.0,.82,0],
 'oxidized':['bronze','79b5a3',.42,1.11,1.0,0],
 'rubbed':['gilt','ecbf94',.68,1.22,.8,0],
 'gilt':['gilt','fff6cc',.66,1.08,.76,0],
 'black':['bronze','4d5551',.43,1.19,.72,0],
 'pearl':['glaze','fff5e5',.025,1.08,.85,0],
 'jade':['glaze','6abdac',.045,.97,.93,0],
 'lake':['glaze','448599',.025,1.05,.94,0],
 'rose':['glaze','e48d73',.03,1.08,.83,0],
 'plum':['glaze','a27ea6',.045,1.02,.85,0],
 'amber':['glaze','f2bb5d',.02,1.18,.84,0],
 'sumi':['glaze','344c5e',.035,1.13,.89,0],
 'moss':['glaze','96bf79',.02,1.14,.8,0],
 'bark':['cedar','ab907b',0.,1.12,.94,0],
 'lacquer':['cedar','ffb69b',.035,.77,.87,0],
 'timber':['cedar','eccdab',0.,1.06,.98,0],
 'bluestone':['slate','b1c4c4',0.,1.,1.,0],
 'rock':['slate','8a999c',0.,1.15,1.28,0],
 'darkrock':['slate','687c86',0.,1.16,1.3,0],
 'deep_slate_01':['slate','9eafa9',0.,1.,1.,0],
 'wet':['slate','8cabac',.04,.54,.86,0],
 'tufa':['travertine','f0e6cc',0.,1.,1.03,0],
 'ochre':['travertine','c89061',0.,1.06,1.2,0],
 'brick':['travertine','c47758',0.,1.17,1.21,0],
 'porous':['travertine','a2b8a4',0.,1.02,1.1,0],
 'tile':['tile','f2f0eb',.08,1.,.85,0],
 'teal':['tile','96e9c7',.11,.91,1.,0],
 'paving':['pave','ece1cc',0.,1.,1.06,0],
 'paving_wet':['pave','adc6c1',.015,.55,.97,0],
 'earth':['slate','947764',0.,1.22,.93,0],
 'fern':['leaf','81bf84',0.,1.17,.73,0],
 'leaf':['leaf','d2f299',0.,1.1,.77,0],
 'reed':['leaf','e5bc78',0.,1.2,.74,0],
 'tea':['leaf','c49256',0.,1.15,.81,0],
 'vermilion':['silk','d54826',0.,1.05,.94,0],
 'linen':['silk','e7d7a2',0.,1.,1.,0],
 'indigo':['silk','26585d',0.,1.,.96,0],
 'plait':['silk','ae864c',0.,1.12,1.12,0],
 'paper':['silk','ffd884',0.,1.,.76,1.28],
 'wick':['silk','ff8734',0.,1.12,.75,1.08],
 'coal':['slate','493738',0.,1.1,1.14,0],
 'ember':['slate','e25834',0.,1.04,1.06,.86],
 'salt':['glaze','ebcc86',.05,1.23,.84,0]
}
GLAZES=['jade','rose','amber','sumi','lake','moss','plum','pearl','jade','amber','rose','lake']
def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,t): return (a[0]*t,a[1]*t,a[2]*t)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a):
    l=sqrt(sum(k*k for k in a))
    return mul(a,1/l) if l>1e-10 else UP
def axis(a): return (sin(a),0,cos(a))
def polar(a,r,h=0): return (r*sin(a),h,r*cos(a))
def ry(p,a): return (cos(a)*p[0]+sin(a)*p[2],p[1],cos(a)*p[2]-sin(a)*p[0])
def at(p,a,r,h=0): return add(p,polar(a,r,h))
def bez(a,b,c,d,n=9):
    return [tuple((1-t)**3*u+3*(1-t)**2*t*v+3*(1-t)*t*t*w+t**3*z for u,v,w,z in zip(a,b,c,d)) for t in (i/n for i in range(n+1))]
def frame(d):
    # 局部 x, z 两轴，保证 x × y = z。
    d=norm(d)
    u=norm(cross(d,FRONT if abs(d[2])<.85 else (0,-1,0)))
    return u,norm(cross(u,d))
def basis(p,u,v,w,a,b,c):return add(p,add(add(mul(u,a),mul(v,b)),mul(w,c)))

class Part:
    def __init__(self):
        self.p=[]
        self.uv=[]
        self.tri=[]
        self.seams=[]
    def grid(self,rows,uv=None,flip=False,closed=False):
        base=len(self.p)
        m=len(rows)
        n=len(rows[0])
        for j,row in enumerate(rows):
            assert len(row)==n
            self.p.extend(row)
            self.uv.extend(uv[j] if uv else [(i/(n-1),j/(m-1)) for i in range(n)])
            if closed:self.seams.append((base+j*n,base+j*n+n-1))
        for j in range(m-1):
            for i in range(n-1):
                a=base+i+j*n
                b=a+1
                c=b+n
                d=a+n
                self.tri.extend([(a,c,b),(a,d,c)] if flip else [(a,b,c),(a,c,d)])
    def close(self):
        p=np.asarray(self.p,dtype='<f4')
        uv=np.asarray(self.uv,dtype='<f4')
        t=np.asarray(self.tri,dtype='<i4')
        e1=p[t[:,1]]-p[t[:,0]]
        e2=p[t[:,2]]-p[t[:,0]]
        raw=np.cross(e1,e2)
        lengths=np.linalg.norm(raw,axis=1)
        sel=lengths>1e-11
        t=t[sel]
        e1,e2=e1[sel],e2[sel]
        raw=raw[sel]/lengths[sel,None]
        u1=uv[t[:,1]]-uv[t[:,0]]
        u2=uv[t[:,2]]-uv[t[:,0]]
        det=u1[:,0]*u2[:,1]-u2[:,0]*u1[:,1]
        det[abs(det)<1e-12]=1.
        s=(e1*u2[:,1,None]-e2*u1[:,1,None])/det[:,None]
        b=(e2*u1[:,0,None]-e1*u2[:,0,None])/det[:,None]
        def smooth(x):
            buf=np.zeros_like(p)
            for i in range(3):np.add.at(buf,t[:,i],x)
            if self.seams:
                a,b=np.asarray(self.seams).T
                buf[a]+=buf[b]
                buf[b]=buf[a]
            return buf/np.maximum(np.linalg.norm(buf,axis=1)[:,None],1e-10)
        nor=smooth(raw)
        tangent=smooth(s)
        tangent-=nor*np.sum(nor*tangent,axis=1)[:,None]
        bad=np.linalg.norm(tangent,axis=1)<1e-5
        tangent[bad]=np.cross(nor[bad],np.where(abs(nor[bad,0,None])<.8,[[1.,0,0]],[[0.,1.,0]]))
        tangent/=np.maximum(np.linalg.norm(tangent,axis=1)[:,None],1e-10)
        sign=np.where(np.sum(np.cross(nor,tangent)*smooth(b),axis=1)<0.,-1.,1.)
        tangent=np.column_stack((tangent,sign)).astype('<f4')
        keep=np.unique(t)
        lookup=np.zeros(len(p),dtype='<i4')
        lookup[keep]=np.arange(len(keep))
        assert np.isfinite(p).all() and np.isfinite(uv).all() and len(keep)>0
        return p[keep],nor[keep],tangent[keep],uv[keep],lookup[t]

class Work:
    def __init__(self,key,low=False):
        self.key=key
        self.low=low
        self.parts=defaultdict(Part)
        self.hooks={}
    def res(self,n,m):return m if self.low else n
    def hook(self,key,p):self.hooks[key]=[round(v,6) for v in p]
    def grid(self,m,*args,**kw):
        assert m in MATERIALS,m
        self.parts[m].grid(*args,**kw)
    def spin(self,m,p,profile,n=32,d=UP,lobes=0,flute=0.,ell=(1.,1.),tile=(1,1),phase=0):
        # 从底到顶再沿内壁折返。可选多瓣口与波纹壁，沿剖线弧长分配 UV。
        u,w=frame(d)
        v=norm(d)
        rows=[]
        uv=[]
        lengths=[0]
        for (r,h),(s,k) in zip(profile,profile[1:]):
            lengths.append(lengths[-1]+hypot(s-r,k-h))
        for j,(r,h) in enumerate(profile):
            row=[]
            for i in range(n+1):
                a=tau*i/n+phase
                rr=r*(1+flute*cos(lobes*a))
                row.append(basis(p,u,v,w,rr*sin(a)*ell[0],h,rr*cos(a)*ell[1]))
            rows.append(row)
            uv.append([(i/n*tile[0],(1-lengths[j]/lengths[-1])*tile[1]) for i in range(n+1)])
        self.grid(m,rows,uv,closed=True)
    def ring(self,m,p,r,t,n=36,k=7,d=UP,**kw):
        self.spin(m,p,[(r+t*cos(tau*j/k),t*sin(tau*j/k)) for j in range(k+1)],n,d,**kw)
    def oval(self,m,p,rx,ry,rz,n=16,k=8,d=UP):
        self.spin(m,p,[(cos(pi*(j/k-.5)),ry*sin(pi*(j/k-.5))) for j in range(k+1)],n,d,ell=(rx,rz))
    def stem(self,m,a,b,r,s=None,n=10):
        v=sub(b,a)
        h=math.dist(a,b)
        if s is None:s=r
        self.spin(m,a,[(0,0),(r,0),(s,h),(0,h)],n,norm(v))
    def sweep(self,m,pts,r,n=8,cap=True):
        rows=[]
        uv=[]
        lengths=[0.]
        for a,b in zip(pts,pts[1:]):lengths.append(lengths[-1]+math.dist(a,b))
        for j,p in enumerate(pts):
            v=norm(sub(pts[min(j+1,len(pts)-1)],pts[max(0,j-1)]))
            if j==0:u,w=frame(v)
            else:
                w=norm(cross(u,v))
                u=norm(cross(v,w))
            s=r[j] if isinstance(r,list) else r
            ring=[basis(p,u,v,w,s*sin(tau*i/n),0,s*cos(tau*i/n)) for i in range(n+1)]
            rows.append(ring)
            uv.append([(i/n,1-lengths[j]/lengths[-1]) for i in range(n+1)])
        if cap:
            rows.insert(0,[pts[0]]*(n+1))
            rows.append([pts[-1]]*(n+1))
            uv.insert(0,[(i/n,1.025) for i in range(n+1)])
            uv.append([(i/n,-.025) for i in range(n+1)])
        self.grid(m,rows,uv,closed=True)
    def hewn(self,m,p,dims,bevel=.025,yaw=0.,lean=0.,grain=1.0):
        # 倒角木枋及石板，原点为底面中心。lean 为绕局部 z 的弧度倾斜。
        x,h,z=dims[0]*.5,dims[1],dims[2]*.5
        b=min(bevel,x*.42,z*.42,h*.36)
        def pt(xx,yy,zz):
            return add(p,ry((xx*cos(lean)-yy*sin(lean),xx*sin(lean)+yy*cos(lean),zz),yaw))
        rows=[]
        uv=[]
        for hh,shrink in ((0,b),(b,0),(h-b,0),(h,b)):
            xx=x-shrink
            zz=z-shrink
            c=b*.63
            corners=[(-xx+c,zz),(xx-c,zz),(xx,zz-c),(xx,-zz+c),(xx-c,-zz),(-xx+c,-zz),(-xx,-zz+c),(-xx,zz-c),(-xx+c,zz)]
            rows.append([pt(a,hh,k) for a,k in corners])
            uv.append([((i//2+(i%2)*.94)*grain,(h-hh)*grain) for i in range(9)])
        for idx,hh in [(0,0),(-1,h)]:
            inside=[pt(0,hh,0)]*9
            plane=[((.5+a/(2*x))*grain,(.5+k/(2*z))*grain) for a,k in corners]
            self.grid(m,[rows[idx],inside],[plane,[(.5*grain,.5*grain)]*9],flip=idx==0)
        self.grid(m,rows,uv,closed=True)
    def write(self):
        name='39_'+self.key+('_low' if self.low else '')
        data=bytearray()
        slots=[]
        count=0
        mins=[]
        maxs=[]
        for m,part in self.parts.items():
            p,n,t,uv,f=part.close()
            mins.append(p.min(axis=0))
            maxs.append(p.max(axis=0))
            slots.append([m,len(p),int(f.size)])
            # 文件按 Godot 正面顺时针保存，Blender 读入时还原右手绕序。
            for arr in (p,n,t,uv,f[:,[0,2,1]]):
                data.extend(arr.tobytes())
            count+=len(f)
        mi=np.min(mins,axis=0).astype(float)
        ma=np.max(maxs,axis=0).astype(float)
        meta={'key':name,'slots':slots,'bytes':len(data),'min':mi.round(6).tolist(),'max':ma.round(6).tolist(),
              'size':(ma-mi).round(6).tolist(),'triangles':count,'hooks':self.hooks}
        block=json.dumps(meta,separators=(',',':')).encode()
        (ART/(name+'.39mesh')).write_bytes(struct.pack('<4sI',b'Q39M',len(block))+block+zlib.compress(data,6))
        return meta

def read_mesh(path):
    buf=path.read_bytes()
    tag,sz=struct.unpack_from('<4sI',buf)
    assert tag==b'Q39M'
    info=json.loads(buf[8:8+sz])
    data=zlib.decompress(buf[8+sz:])
    assert info['bytes']==len(data)
    slots={}
    k=0
    for mat,n,f in info['slots']:
        arr=[]
        for dtype,count,dim in (('<f4',n,3),('<f4',n,3),('<f4',n,4),('<f4',n,2),('<i4',f//3,3)):
            arr.append(np.frombuffer(data,dtype,count*dim,k).reshape(-1,dim))
            k+=count*dim*4
        slots[mat]=arr
    assert k==len(data)
    return info,slots
