"""米制曲面工坊。内部坐标 +Y 向上，右手面序。向 Godot 写出时反转面序。"""
from math import sin, cos, pi, sqrt, atan2
from collections import OrderedDict
import numpy as np
from mathutils import Vector
from functools import lru_cache

T = 2*pi
V = Vector
UP = V((0,1,0))


@lru_cache(None)
def linear(code):
    return tuple(((n/255+.055)/1.055)**2.4 if n>10 else n/3294.6 for n in bytes.fromhex(code))


def blend(a,b,t):
    if isinstance(a,str): a = linear(a)
    if isinstance(b,str): b = linear(b)
    return tuple(k+(v-k)*t for k,v in zip(a,b))


def at(p, yaw=0., center=(0,0,0)):
    a,b,c=p
    return (center[0]+a*cos(yaw)-c*sin(yaw),center[1]+b,center[2]+a*sin(yaw)+c*cos(yaw))


class Patch:
    def __init__(self):
        self.data=[]
        self.faces=[]

    def grid(self, cols, rows, fn, color, flip, repeat):
        base = len(self.data)
        for j in range(rows+1):
            v=j/rows
            for i in range(cols+1):
                u=i/cols
                p=fn(u,v,i,j)
                c=color(u,v,i,j) if callable(color) else color
                self.data.append((*p, u*repeat[0], v*repeat[1], *(linear(c) if isinstance(c,str) else c)))
        for j in range(rows):
            for i in range(cols):
                k=base+j*(cols+1)+i
                a,b,c,d=k,k+cols+1,k+cols+2,k+1
                self.faces.extend(((a,c,b),(a,d,c)) if flip else ((a,b,c),(a,c,d)))

    def finish(self):
        d=np.asarray(self.data,dtype='<f4')
        f=np.asarray(self.faces,dtype='<i4')
        p=d[:,0:3]
        fn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
        ok=np.linalg.norm(fn,axis=1)>1.e-10
        f,fn=f[ok],fn[ok]
        vn=np.zeros_like(p)
        for k in range(3):
            np.add.at(vn,f[:,k],fn)
        # 合并 UV 缝处同位法线。色带和不同材质仍独立。
        key=np.round(p*1.e5).astype('i')
        _, ii = np.unique(key,axis=0,return_inverse=True)
        ii=ii.ravel()
        acc=np.zeros_like(vn)
        np.add.at(acc,ii,vn)
        vn=acc[ii]
        lengths=np.linalg.norm(vn,axis=1)
        vn[lengths<1.e-12]=[0,1,0]
        vn /= np.maximum(1.e-12,np.linalg.norm(vn,axis=1))[:,None]
        assert len(f) and np.all(np.isfinite(vn))
        return d,vn,f


class Artisan:
    def __init__(self,low=False):
        self.low=low
        self.parts=OrderedDict()
        self.sockets={}

    def n(self,n,f=.49,minimum=3):
        return max(minimum,round(n*f)) if self.low else n

    def point(self,name,p):
        self.sockets[name]=list(p)

    def grid(self,mat,cols,rows,fn,col='ffffff',flip=False,repeat=(1,1)):
        self.parts.setdefault(mat,Patch()).grid(cols,rows,fn,col,flip,repeat)

    def lathe(self,mat,p,profile,col='ffffff',n=32,distort=None,repeat=(1,1)):
        def fn(u,v,i,j):
            a=u*T
            r,h=profile[j]
            x,y,z=r*cos(a),h,r*sin(a)
            if distort: x,y,z=distort(x,y,z,a,v)
            return (x+p[0],y+p[1],z+p[2])
        self.grid(mat,self.n(n,minimum=6),len(profile)-1,fn,col,False,repeat)

    def egg(self,mat,p,r,col='ffffff',n=14,yaw=0.,distort=None):
        def fn(u,v,i,j):
            a,b=u*T,(v-.5)*pi
            x,y,z=r[0]*cos(a)*cos(b),r[1]*sin(b),r[2]*sin(a)*cos(b)
            if distort: x,y,z=distort(x,y,z,a,b)
            return at((x,y,z),yaw,p)
        self.grid(mat,self.n(n,minimum=5),self.n(max(4,n//2),minimum=3),fn,col)

    def tube(self,mat,points,radii,col='ffffff',sides=9,ell=.999,repeat=(1,1),cap=True):
        pts=[V(p) for p in points]
        rad=list(radii) if isinstance(radii,(tuple,list)) else [radii]*len(pts)
        # 端盖保留很小倒角，避免共面重叠。
        if cap:
            pts = [pts[0]]+pts+[pts[-1]]
            rad = [0.]+rad+[0.]
        frames=[]
        d0=pts[2 if cap else 1]-pts[0]
        ref=V((0,0,1)) if abs(d0.normalized().z)<.8 else V((1,0,0))
        ref=d0.cross(ref).normalized()
        for j in range(len(pts)):
            idx=max(1,min(j,len(pts)-2)) if cap else j
            tangent=(pts[min(idx+1,len(pts)-1)]-pts[max(0,idx-1)]).normalized()
            axis=ref-tangent*ref.dot(tangent)
            if axis.length_squared<1.e-8: axis=tangent.orthogonal()
            ref=axis.normalized()
            frames.append((ref,ref.cross(tangent)))
        def fn(u,v,i,j):
            a,b=frames[j]
            return pts[j]+(a*cos(T*u)+b*(ell*sin(T*u)))*rad[j]
        self.grid(mat,self.n(sides,minimum=3),len(pts)-1,fn,col,False,repeat)

    def hoop(self,mat,p,r,t,col='ffffff',n=36,vertical=False,squash=1.,yaw=0.):
        def fn(u,v,i,j):
            w=r+t*cos(T*v)
            x,z=w*cos(T*u),w*sin(T*u)*squash
            y=t*sin(T*v)
            return at((x,z,-y) if vertical else (x,y,z),yaw,p)
        self.grid(mat,self.n(n,minimum=7),self.n(9),fn,col)

    def plank(self,mat,p,dims,col='ffffff',yaw=0.,bevel=.025):
        a,b,c=[v*.5 for v in dims]
        e=min(bevel,a*.4,b*.45,c*.4)
        path=[(a-e,c),(-a+e,c),(-a,c-e),(-a,-c+e),(-a+e,-c),(a-e,-c),(a,-c+e),(a,c-e)]
        prof=[(-b,0),(-b,.96),(-b+e,1),(b-e,1),(b,.96),(b,0)]
        def fn(u,v,i,j):
            x,z=path[i%8]
            y,s=prof[j]
            return at((x*s,y,z*s),yaw,p)
        self.grid(mat,8,5,fn,col,repeat=(max(.6,(a+c)*2),1.))

    def ribbon(self,mat,mids,widths,col='ffffff',yaw=0.,fold=.18):
        def fn(u,v,i,j):
            w=widths[j]
            return at(((u-.5)*w,0,(abs(u-.5)*fold+sin(v*7.+u*3.)*.15)*w),yaw,mids[j])
        self.grid(mat,2 if self.low else 6,len(mids)-1,fn,col)

    def sit(self):
        drop=min(v[1] for p in self.parts.values() for v in p.data)
        for a in self.parts.values():
            a.data=[(v[0],v[1]-drop,*v[2:]) for v in a.data]
        for xyz in self.sockets.values():
            xyz[1]-=drop
