"""以右手 Y 轴向上、米制建立实体。法线在面角拆分，引擎输出转为顺时针索引。"""
from paths37 import *
import math, struct, zlib, random
from math import pi, tau, cos, sin, sqrt, atan2, hypot
from array import array

X,Y,Z=(1.,0.,0.),(0.,1.,0.),(0.,0.,1.)
O=(0.,0.,0.)
def mul(p,k): return (p[0]*k,p[1]*k,p[2]*k)
def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def ax(a,d,k): return (a[0]+d[0]*k,a[1]+d[1]*k,a[2]+d[2]*k)
def lerp(a,b,k): return ax(a,sub(b,a),k)
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def length(d): return sqrt(dot(d,d))
def unit(d): return mul(d,1/max(1e-10,length(d)))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def ry(p,t): return (p[0]*cos(t)+p[2]*sin(t),p[1],-p[0]*sin(t)+p[2]*cos(t))
def rz(p,t): return (p[0]*cos(t)-p[1]*sin(t),p[0]*sin(t)+p[1]*cos(t),p[2])
def rx(p,t): return (p[0],p[1]*cos(t)-p[2]*sin(t),p[1]*sin(t)+p[2]*cos(t))
def ring(n): return [tau*i/n for i in range(n)]
def seq(n): return [i/n for i in range(n+1)]
def rounded(p): return [round(k,5) for k in p]
def octagon(w,h,b):
    u,v=w*.5,h*.5
    b=min(b,u*.86,v*.86)
    if b<.0002: return [(-u,-v),(u,-v),(u,v),(-u,v)]
    return [(-u+b,-v),(u-b,-v),(u,-v+b),(u,v-b),(u-b,v),(-u+b,v),(-u,v-b),(-u,-v+b)]

class Geo:
    def __init__(self,lod=0):
        self.lod=lod
        self.pos=array('f')
        self.normal=array('f')
        self.uv=array('f')
        self.mi=array('f')
        self.idx=array('I')
        self.anchor={}
        self.n=(20,12,6)[lod]
        self.mats=set()
    def point(self,name,p,axis=Y):
        self.anchor[name]=[rounded(p),rounded(axis)]
    def face(self,p,m,v=1,uv=None,out=None,ns=None):
        n=cross(sub(p[1],p[0]),sub(p[2],p[0]))
        if dot(n,n)<1e-20: return
        n=unit(n)
        if out is not None and dot(out,n)<0:
            p=p[::-1]
            if uv: uv=uv[::-1]
            if ns: ns=ns[::-1]
            n=mul(n,-1)
        if uv is None:
            u=unit(sub(p[1],p[0]))
            w=cross(u,n)
            uv=[(dot(a,u)*.6,dot(a,w)*.77) for a in p]
        off=len(self.pos)//3
        for i,a in enumerate(p):
            self.pos.extend(a)
            self.normal.extend(n if ns is None else ns[i])
            self.uv.extend(uv[i])
            self.mi.extend((m,v))
        for i in range(2,len(p)):
            self.idx.extend((off,off+i,off+i-1))
        self.mats.add(m)
    def strip(self,rows,m,v=1,closed=False,out=None,u_step=.5,v_step=.67,smooth=None):
        for i,(a,b) in enumerate(zip(rows,rows[1:])):
            for j in range(len(a) if closed else len(a)-1):
                k=(j+1)%len(a)
                p=(a[j],a[k],b[k],b[j])
                ns=None if smooth is None else (smooth[i][j],smooth[i][k],smooth[i+1][k],smooth[i+1][j])
                uv=[(u_step*ii,v_step*jj) for ii,jj in ((i,j),(i,j+1),(i+1,j+1),(i+1,j))]
                self.face(p,m,v,uv,out,ns)
    def beam(self,a,b,w,h,m=CEDAR,bevel=.016,v=1,roll=0,trim=True):
        # 正截面宽、高和倒棱。竖直构件用 Z 为矢向基，木理沿轴线。
        d=sub(b,a)
        l=length(d)
        if min(l,w,h)<1e-5: return
        d=unit(d)
        s=unit(cross(Y,d)) if abs(d[1])<.995 else X
        q=unit(cross(d,s))
        s=cross(q,d)
        s,q=add(mul(s,cos(roll)),mul(q,sin(roll))),add(mul(q,cos(roll)),mul(s,-sin(roll)))
        r=octagon(w,h,bevel if self.lod==0 or (self.lod==1 and min(w,h)>.21) else 0)
        pts=[add(mul(s,j),mul(q,k)) for j,k in r]
        ar=[add(a,t) for t in pts]
        br=[add(b,t) for t in pts]
        if trim:
            self.face(ar[::-1],m,v*.83)
            self.face(br,m,v*.91)
        offset=(a[0]*.23+a[1]*.61+a[2]*.41)%1
        for i in range(len(r)):
            j=(i+1)%len(r)
            span=length(sub(pts[i],pts[j]))
            u=l*(.44 if m<4 else .66)
            t=span*(1.12 if m<4 else .66)
            self.face([ar[i],ar[j],br[j],br[i]],m,v*(.96 if i%2 else 1),
                [(0,offset),(0,offset+t),(u,offset+t),(u,offset)])
            offset+=t
    def timber(self,o,size,m=CEDAR,b=.017,v=1,grain=None):
        dx,dy,dz=size
        g=size.index(max(size)) if grain is None else grain
        d=(X,Y,Z)[g]
        w,h=((dz,dy),(dx,dz),(dx,dy))[g]
        self.beam(ax(o,d,-size[g]*.5),ax(o,d,size[g]*.5),w,h,m,b,v)
    def lathe(self,o,p,m,n=None,v=1,axis=Y,cap=True,aspect=1,offset=0,smooth=True):
        # p 元素为沿轴米数与半径。允许返折剖面，杯碗留口。
        n=n or self.n
        d=unit(axis)
        u=X if abs(d[0])<.01 else unit(cross(Y,d))
        if length(u)<.5: u=Z
        u=unit(sub(u,mul(d,dot(d,u))))
        t=cross(d,u)
        rr=[add(mul(u,cos(k+offset)),mul(t,sin(k+offset)*aspect)) for k in ring(n)]
        rows=[[ax(ax(o,d,h),a,r) for a in rr] for h,r in p]
        if cap:
            self.face(rows[0][::-1],m,v*.76,out=mul(d,-1))
            self.face(rows[-1],m,v,out=d)
        s=0
        for j,(row,nxt) in enumerate(zip(rows,rows[1:])):
            h0,r0=p[j]
            h1,r1=p[j+1]
            lengthp=hypot(h1-h0,r1-r0)
            if lengthp<1e-6: continue
            ss=s+lengthp*.64
            normal=[unit(add(mul(a,h1-h0),mul(d,r0-r1))) for a in rr]
            for i in range(n):
                k=(i+1)%n
                u0=round(max(1,r0*tau*1.3))*i/n
                u1=round(max(1,r0*tau*1.3))*(i+1)/n
                ns=(normal[i],normal[k],normal[k],normal[i]) if smooth else None
                self.face((row[i],row[k],nxt[k],nxt[i]),m,v,((s,u0),(s,u1),(ss,u1),(ss,u0)),ns=ns)
            s=ss
    def tube(self,a,b,r,m,n=None,v=1,r2=None,cap=True):
        u=sub(b,a)
        if length(u)<.0001: return
        self.lathe(a,[(0,r),(length(u),r if r2 is None else r2)],m,n,v,unit(u),cap)
    def arc(self,c,u,v,r,w,m,t0=0,t1=tau,n=None,seg=5,scale=1):
        if n is None: n=self.n
        angles=[t0+(t1-t0)*s for s in seq(n)]
        rows=[]
        ns=[]
        k=cross(u,v)
        for t in angles:
            rad=add(mul(u,cos(t)),mul(v,sin(t)))
            base=add(add(c,mul(u,r*cos(t))),mul(v,r*sin(t)*scale))
            normals=[add(mul(rad,cos(j)),mul(k,-sin(j))) for j in ring(seg)]
            rows.append([ax(base,a,w) for a in normals])
            ns.append(normals)
        self.strip(rows,m,1,True,u_step=r*(t1-t0)/n,v_step=tau*w/seg,smooth=ns)
    def sweep(self,path,w,h,m,v=1):
        # 横向铺开并连续转向的檐椽、斜撑、卷草。
        rows=[]
        for i,c in enumerate(path):
            d=unit(sub(path[min(i+1,len(path)-1)],path[max(i-1,0)]))
            t=unit(cross(Z,d))
            if length(t)<.5: t=Y
            u=cross(t,d)
            rows.append([ax(ax(c,u,j),t,k) for j,k in octagon(w,h,0)])
        self.strip(rows,m,v,True,u_step=.17,v_step=.11)
        self.face(rows[0][::-1],m,v)
        self.face(rows[-1],m,v)
    def save(self,key):
        assert self.idx and len(self.idx)%3==0,key
        vc=len(self.pos)//3
        assert len(self.normal)==vc*3 and len(self.uv)==vc*2 and len(self.mi)==vc*2
        raw=b''.join(a.tobytes() for a in (self.pos,self.normal,self.uv,self.mi,self.idx))
        body=struct.pack('<III',len(raw),vc,len(self.idx))+zlib.compress(raw,4)
        filename=f'37_{key}_{self.lod}.m37'
        (MESH/filename).write_bytes(body)
        bounds=[rounded([func(self.pos[i::3]) for i in range(3)]) for func in (min,max)]
        return dict(file=filename,vertices=vc,triangles=len(self.idx)//3,bounds=bounds,materials=sorted(self.mats),anchors=self.anchor)

if __name__=='__main__':
    g=Geo()
    g.beam(O,X,.1,.1)
    g.lathe(O,[(0,.4),(1,.4)],1)
    assert len(g.idx)>12
    print('实体构件内核',len(g.idx)//3,'三角面')
