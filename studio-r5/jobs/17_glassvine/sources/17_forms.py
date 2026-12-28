"""琥藤酿谷的母件工具。米制，Y 上。按顺时针导出，显式存法线和两套 UV。"""
import math
import random
import struct
from functools import lru_cache
from math import sin, cos, pi, tau, sqrt, atan2, exp
from pathlib import Path
import numpy as np

JOB = Path(__file__).resolve().parent.parent
RUN = JOB / 'project/districts/glass_deep/17_glassvine'
STAGE = JOB / 'project/.17_build'
ORIGIN = (-4096., -228., -4096.)
UP, X, Z = (0., 1., 0.), (1., 0., 0.), (0., 0., 1.)
STONE, BARK, WOOD, COPPER, GLAZE, GLASS, LEAF, BERRY, CLOTH, WATER, NECTAR, INLAY, WICK, LIME, CORK, STREAM = range(16)
SLATE, SHALE, JADE, CHALK = '51616c', '35485b', '607d78', 'c6ba98'
DARK, ROOT, ASH, OAK, PINE, RATTAN = '372839', '65404a', '77464a', '985a40', 'c3804b', 'd6a262'
BRASS, GOLD, PALE, SUN, LEMON, FIRE = 'b58342', 'f0b760', 'f5db96', 'ffb539', 'ffe7a3', 'ff8531'
VIOLET, LILAC, TEAL, MINT, SAGE = '633568', 'ae77a7', '276b6a', '8dbb8a', '63855a'
CERAMIC, OXIDE, BONE, SEAL, WINE = '326c73', '9e5243', 'ead7b4', 'bf5745', 'a73c60'

def add(a,b): return a[0]+b[0],a[1]+b[1],a[2]+b[2]
def sub(a,b): return a[0]-b[0],a[1]-b[1],a[2]-b[2]
def mul(a,s): return a[0]*s,a[1]*s,a[2]*s
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b): return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def mag(a): return sqrt(dot(a,a))
def unit(a, fallback=UP):
    length=mag(a)
    return mul(a,1/length) if length>1e-9 else fallback
def mix(a,b,t): return add(mul(a,1-t), mul(b,t))
def polar(a,r=1.,y=0.): return cos(a)*r,y,sin(a)*r
def pivot(p,yaw):
    c,s=cos(yaw),sin(yaw)
    return c*p[0]+s*p[2],p[1],-s*p[0]+c*p[2]
def sample_curve(path,n=8):
    """每段插值都经过其节点，支点不做位置近似。"""
    out=[]
    for i,(a,b) in enumerate(zip(path,path[1:])):
        before=path[max(i-1,0)]
        after=path[min(len(path)-1,i+2)]
        for j in range(n):
            t=j/n
            out.append(tuple(a[k]+.5*t*(b[k]-before[k]+t*(2*before[k]-5*a[k]+4*b[k]-after[k]+t*(3*a[k]-3*b[k]+after[k]-before[k]))) for k in range(3)))
    return out+[path[-1]]

@lru_cache(None)
def tint(col):
    if isinstance(col,str):
        return tuple((((int(col[i:i+2],16)/255)+.055)/1.055)**2.4 for i in (0,2,4))
    return col
def shade(col,f):
    a=tint(col)
    return tuple(max(.002,min(1,c*f)) for c in a)

class Form:
    """一个物件的三角面集。UV2 为工种和细部遮蔽，顶点色用线性色。"""
    def __init__(self,key):
        self.key=key
        self.vertices=[]
        self.faces=[]

    def v(self,p,n,uv,col,kind,ambient=1.):
        self.vertices.append((*p,*n,*uv,float(kind),float(ambient),*tint(col),1.))
        return len(self.vertices)-1

    def tri(self,a,b,c,normal=None):
        A,B,C=self.vertices[a],self.vertices[b],self.vertices[c]
        f=cross(sub(B,A),sub(C,A))
        if dot(f,f)<1e-18: return
        if normal is None:
            normal=add(add(A[3:6],B[3:6]),C[3:6])
        if dot(f,normal)>0: self.faces.append((a,c,b))
        else: self.faces.append((a,b,c))

    def strip(self,r,s):
        for i in range(len(r)-1):
            self.tri(r[i],s[i],s[i+1])
            self.tri(r[i],s[i+1],r[i+1])

    def quad(self,a,b,c,d,col,k=STONE,normal=None,tile=1.,uv=None,ao=1.):
        n=unit(cross(sub(b,a),sub(c,a)))
        if normal is not None and dot(n,normal)<0: n=mul(n,-1)
        if uv is None:
            width=mag(sub(b,a))*tile
            height=mag(sub(d,a))*tile
            uv=((0,0),(width,0),(width,height),(0,height))
        ix=[self.v(p,n,t,col,k,ao) for p,t in zip((a,b,c,d),uv)]
        self.tri(ix[0],ix[1],ix[2])
        self.tri(ix[0],ix[2],ix[3])

    def floor(self,x0,z0,x1,z1,y,col=SLATE,k=STONE,far_y=None):
        h=y if far_y is None else far_y
        self.quad((x0,y,z0),(x1,y,z0),(x1,h,z1),(x0,h,z1),col,k,UP,
                  uv=((x0,z0),(x1,z0),(x1,z1),(x0,z1)))

    def lathe(self,o,profile,col,k=GLAZE,n=16,flute=0.,petals=8,phase=0.,oval=1.):
        """母线自底向上，允许越过壶口回折成内壁。"""
        rows=[]
        run=0.
        for j,(y,r) in enumerate(profile):
            ya,ra=profile[max(0,j-1)]
            yb,rb=profile[min(len(profile)-1,j+1)]
            if j: run+=math.hypot(y-ya,r-ra)
            row=[]
            for i in range(n+1):
                a=tau*i/n+phase
                m=1.+flute*(.75*cos(petals*a)+.25*sin(3*a+run*5))
                p=(r*cos(a)*m,y,r*sin(a)*m*oval)
                nr=unit((cos(a)*(yb-ya),ra-rb,sin(a)*(yb-ya)/oval))
                row.append(self.v(add(o,p),nr,(a*max(.05,r),run),col,k,.92+.08*min(1,r/.1)))
            if rows:self.strip(rows[-1],row)
            rows.append(row)

    def hoop(self,o,r,wire,col=BRASS,k=COPPER,n=18,q=5,oval=1.):
        self.lathe(o,[(sin(i*tau/q)*wire,r+cos(i*tau/q)*wire) for i in range(q+1)],col,k,n,oval=oval)

    def drop(self,o,radii,col,k=GLAZE,n=10,q=6,lean=0.,dimple=0.):
        rx,ry,rz=radii
        previous=None
        for j in range(q+1):
            a=(j/q-.5)*pi
            row=[]
            for i in range(n+1):
                b=tau*i/n
                v=(cos(a)*cos(b),sin(a),cos(a)*sin(b))
                nr=unit((v[0]/rx,v[1]/ry,v[2]/rz))
                h=v[1]*ry
                p=(rx*v[0]*(1-lean*v[1]),h-dimple*max(0,v[1])**12,rz*v[2]*(1-lean*v[1]))
                row.append(self.v(add(o,p),nr,(i/n,j/q),col,k,.78+.22*j/q))
            if previous:self.strip(previous,row)
            previous=row

    def tube(self,path,radii,col,k=BARK,n=8,phase=0.,rib=0.,cap=True):
        if isinstance(radii,(float,int)): radii=[radii]*len(path)
        rows=[]
        last=None
        run=0.
        for i,p in enumerate(path):
            f=unit(sub(path[min(i+1,len(path)-1)],path[max(0,i-1)]))
            if last is None:last=X if abs(f[0])<.85 else Z
            side=unit(cross(f,last),Z)
            last=unit(cross(side,f),X)
            if i:run+=mag(sub(p,path[i-1]))
            row=[]
            for j in range(n+1):
                a=phase+tau*j/n
                direction=add(mul(last,cos(a)),mul(side,sin(a)))
                m=1+rib*(cos(5*a+run*.63)+.27*sin(3*a-run))
                row.append(self.v(add(p,mul(direction,radii[i]*m)),direction,(a*radii[i],run),col,k,.93+.07*cos(5*a+run*.63)))
            if rows:self.strip(rows[-1],row)
            if cap and i in (0,len(path)-1):
                normal=mul(f,-1 if i==0 else 1)
                pivot_index=self.v(p,normal,(0.,0.),shade(col,.82),k)
                for j in range(n):self.tri(pivot_index,row[j],row[j+1],normal)
            rows.append(row)

    def beam(self,a,b,w,h,col=OAK,k=WOOD,bevel=.025,roll=0.):
        """沿长轴刨角。木纹随构件方向，避免转动后横切。"""
        f=unit(sub(b,a))
        side=unit(cross(f,UP if abs(f[1])<.97 else X))
        top=unit(cross(side,f))
        side,top=add(mul(side,cos(roll)),mul(top,sin(roll))),add(mul(top,cos(roll)),mul(side,-sin(roll)))
        u,v=w*.5,h*.5
        e=min(bevel,.45*u,.45*v)
        outline=[(-u+e,-v),(u-e,-v),(u,-v+e),(u,v-e),(u-e,v),(-u+e,v),(-u,v-e),(-u,-v+e)]
        angles=[add(mul(side,x),mul(top,y)) for x,y in outline]
        for i,d in enumerate(angles):
            nxt=angles[(i+1)%8]
            self.quad(add(a,d),add(a,nxt),add(b,nxt),add(b,d),shade(col,1.12 if i%2==1 else 1.),k,add(d,nxt))
        for p,normal in ((a,mul(f,-1)),(b,f)):
            center=self.v(p,normal,(0.,0.),col,k)
            ids=[self.v(add(p,d),normal,t,col,k) for t,d in zip(outline,angles)]
            for i in range(8):self.tri(center,ids[i],ids[(i+1)%8])

    def leaf(self,o,tip,broad,width,col,fold=.22,k=LEAF,vein=False):
        """分裂的藤叶，主脉向下弯，左右半叶错落。"""
        f=unit(sub(tip,o))
        normal=unit(cross(f,broad))
        if normal[1]<0:normal=mul(normal,-1)
        b=unit(sub(broad,mul(f,dot(f,broad))),X)
        previous=None
        stem=[]
        for t,w in ((0.,.09),(.12,.76),(.26,1.),(.36,.62),(.44,.94),(.62,.7),(.7,.42),(.76,.54),(1.,.015)):
            center=add(mix(o,tip,t),mul(normal,sin(pi*t)*width*.35))
            stem.append(add(center,mul(normal,.008*width)))
            row=[]
            for s in (-1,0,1):
                p=add(add(center,mul(b,width*w*s*(1+.065*s))),mul(normal,-abs(s)*w*width*fold))
                nr=unit(add(normal,mul(b,s*fold)))
                row.append(self.v(p,nr,(.5+.5*s*w,t),shade(col,1.09 if s==0 else .91),k,.72+.28*t))
            if previous:self.strip(previous,row)
            previous=row
        if vein:self.tube(stem,[max(.001,width*.032*(1-t/9)) for t in range(9)],shade(col,1.7),k,n=4,cap=False)

    def append(self,form,offset=(0,0,0),yaw=0.,scale=1.):
        start=len(self.vertices)
        for v in form.vertices:
            self.vertices.append((*add(offset,mul(pivot(v,yaw),scale)),*pivot(v[3:6],yaw),*v[6:]))
        self.faces.extend((i+start,j+start,k+start) for i,j,k in form.faces)

    def save(self,folder=STAGE):
        v=np.asarray(self.vertices,dtype='<f4')
        f=np.asarray(self.faces,dtype='<i4')
        assert np.all(np.isfinite(v)) and len(v)>0 and len(f)>0, self.key
        assert np.min(f)>=0 and np.max(f)<len(v)
        xyz=v[f,:3]
        area=np.linalg.norm(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]),axis=1)
        mask=area>1.e-9
        f=f[mask]
        path=folder/('17_'+self.key+'.bin')
        with path.open('wb') as target:
            target.write(struct.pack('<II',len(v),len(f)))
            for part in (v[:,:3],v[:,3:6],v[:,6:8],v[:,8:10],v[:,10:14],f):
                target.write(part.tobytes())
        return dict(key=self.key,verts=len(v),faces=len(f),min=v[:,:3].min(axis=0).tolist(),max=v[:,:3].max(axis=0).tolist())
