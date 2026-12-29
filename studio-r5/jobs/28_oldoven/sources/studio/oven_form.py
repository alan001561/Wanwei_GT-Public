"""28 工坊。坐标按 Godot 米制，面在母件里按右手制绕序记录。
每个动态部位单独留原点。生成器不依赖 Blender，母件可由同目录装配脚本回读。
"""
from math import sin, cos, pi, sqrt, atan2, radians, floor, ceil, exp, tan, acos
import json
from pathlib import Path
import random
import struct
import hashlib
from functools import lru_cache
from array import array

ROOT = Path(__file__).resolve().parents[2]
DIST = ROOT / "project/districts/glass_deep/28_oldoven"
FORM = DIST / "forms"
FORM.mkdir(parents=True, exist_ok=True)
TAU = 2*pi
X, Y, Z, O = (1,0,0),(0,1,0),(0,0,1),(0,0,0)
WOOD, CLAY, ROCK, FABRIC, BRASS, IRON, SPIKE, BREAD, LIGHT, WATER, GLAZE, LEAF, EARTH, PAPER, FLOUR, COAL = range(16)
CEDAR = (WOOD,'995838')
BEAM = (WOOD,'663628')
BOARD = (WOOD,'c78a49')
OAK = (WOOD,'b16a37')
EDGE = (WOOD,'edbb73')
SHALE = (ROCK,'514656')
GRANITE = (ROCK,'8a776b')
LIME = (ROCK,'dac49a')
TILE = (CLAY,'9b3e29')
KILN = (CLAY,'c7572b')
TERRA = (CLAY,'e68143')
ASH = (COAL,'281f2a')
METAL = (IRON,'494051')
GOLD = (BRASS,'e69942')
BRONZE = (BRASS,'a35631')
COPPER = (GLAZE,'317071')
JADE = (GLAZE,'4b9691')
MILK = (GLAZE,'f9dfaa')
GRAIN = (SPIKE,'f0aa39')
DRY = (FABRIC,'e0a448')
HAY = (FABRIC,'f4ca77')
CLOTH = (FABRIC,'ebd2a1')
TEAL = (FABRIC,'19777b')
RUST = (FABRIC,'c24123')
GLOW = (LIGHT,'ffb647')
LAMP = (LIGHT,'ffdc87')
DOUGH = (BREAD,'f9d282')
HONEY = (BREAD,'e69a35')
CRUST = (BREAD,'b2531e')
R = random.Random(2800)
ITEMS=[]

def add(a,b):return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b):return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,s):return (a[0]*s,a[1]*s,a[2]*s)
def dot(a,b):return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def length(a):return sqrt(dot(a,a))
def unit(a):
    n=length(a)
    return mul(a,1/n) if n>1e-9 else Y
def lerp(a,b,f):return add(a,mul(sub(b,a),f))
def turn(a,angle):return (cos(angle)*a[0]+sin(angle)*a[2],a[1],cos(angle)*a[2]-sin(angle)*a[0])
def ringpoint(r,theta,y=0):return (r*cos(theta),y,r*sin(theta))
def axis(b,u,v,w):return add(mul(u,b[0]),add(mul(v,b[1]),mul(w,b[2])))

@lru_cache(maxsize=None)
def col(h):
    return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
def tint(m,f=1):
    c=col(m[1]) if isinstance(m[1],str) else m[1]
    return (m[0],tuple(min(1,max(0,x*f)) for x in c))
def grade(m,n,f):
    c=tint(m)[1]
    d=tint(n)[1]
    return (m[0],lerp(c,d,max(0,min(f,1))))

class Model:
    def __init__(self,key,title,group):
        self.key = key
        self.title=title
        self.group=group
        self.p,self.n,self.uv,self.tags,self.rgb,self.indices=[array('f') for i in range(5)]+[array('i')]
        self.cache = {}
        self.degenerate=0
        R.seed(28+sum((i+1)*ord(c) for i,c in enumerate(key)))
    def face(self,points,m,out=None,normals=None,uv=None,sway=0.0,colors=None):
        n=cross(sub(points[1],points[0]),sub(points[2],points[0]))
        if length(n)<1e-9:
            self.degenerate+=1
            if len(points)==4:
                self.face([points[0],points[2],points[3]],m,out)
            return
        rev=out is not None and dot(n,out)<0
        n=unit(mul(n,-1) if rev else n)
        if uv is None:
            k=max(range(3),key=lambda i:abs(n[i]))
            uv=[(p[2] if k==0 else p[0],p[2] if k==1 else p[1]) for p in points]
        c=tint(m)[1]
        face_ids=[]
        for j,p in enumerate(points):
            v=normals[j] if normals is not None else n
            w=sway[j] if type(sway) in (tuple,list) else sway
            color=colors[j] if colors is not None else c
            key=(p,v,uv[j],m[0],w,color)
            i=self.cache.get(key,-1)
            if i<0:
                i=len(self.p)//3
                self.p.extend(p)
                self.n.extend(v)
                self.uv.extend(uv[j])
                self.tags.extend((m[0],w))
                self.rgb.extend((*color,1.0))
                self.cache[key]=i
            face_ids.append(i)
        for k in range(1,len(points)-1):
            if length(cross(sub(points[k],points[0]),sub(points[k+1],points[0])))<1e-9:
                self.degenerate+=1
                continue
            # Godot 的正面绕序为顺时针
            self.indices.extend((face_ids[0],face_ids[k if rev else k+1],face_ids[k+1 if rev else k]))
    def save(self):
        count=len(self.p)//3
        path=FORM/('28_'+self.key+'.m28')
        assert count>2 and self.indices and max(self.indices)<count
        with path.open('wb') as f:
            f.write(struct.pack('<4sII',b'OV28',count,len(self.indices)))
            for part in (self.p,self.n,self.uv,self.tags,self.rgb,self.indices):
                part.tofile(f)
        def boundary(fun):
            return [round(fun(self.p[i::3]),5) for i in range(3)]
        ITEMS.append(dict(key=self.key,title=self.title,group=self.group,vertices=count,triangles=len(self.indices)//3,
            bounds=[boundary(min),boundary(max)],bytes=path.stat().st_size,sha256=hashlib.sha256(path.read_bytes()).hexdigest()))

def start(key,title,group='陈设'):
    global M
    M=Model(key,title,group)
def end(): M.save()
def finish():
    assert len(ITEMS)==len(set(row['key'] for row in ITEMS))
    (ROOT/'sources/studio/28_forms.json').write_text(json.dumps(ITEMS,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print(f'原点独立的网格 {len(ITEMS)}，三角面 {sum(t["triangles"] for t in ITEMS):,}，字节 {sum(t["bytes"] for t in ITEMS):,}')
def face(*args,**kw): M.face(*args,**kw)

def block(c,d,m,bevel=.016,yaw=0,basis=None,shade=True):
    """沿长轴留切角，木料和切石各面具有局部纹理坐标。"""
    if basis is None:basis=(turn(X,yaw),Y,turn(Z,yaw))
    h=[s*.5 for s in d]
    r=min(bevel,min(h)*.65)
    def put(p):return add(c,axis(p,*basis))
    def q(i,a,j,b,k,v):
        p=[0.0]*3
        p[i]=a;p[j]=b;p[k]=v
        return tuple(p)
    for i in range(3):
        j,k=(i+1)%3,(i+2)%3
        for s in (-1,1):
            pts=[q(i,s*h[i],j,a*(h[j]-r),k,b*(h[k]-r)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
            u,v=(j,k) if d[j]>=d[k] else (k,j)
            mm=tint(m,.86 if i==1 and s<0 else .95 if i==2 else 1.0) if shade else m
            face([put(p) for p in pts],mm,mul(basis[i],s),uv=[(p[u],p[v]) for p in pts])
        if r<=0:continue
        for a in (-1,1):
            for b in (-1,1):
                pts=[q(i,s*(h[i]-r),j,a*(h[j]-r*f),k,b*(h[k]-r*(1-f))) for s,f in ((-1,0),(1,0),(1,1),(-1,1))]
                face([put(p) for p in pts],tint(m,1.065),add(mul(basis[j],a),mul(basis[k],b)),uv=[(p[i],p[j]+p[k]) for p in pts])
    if r:
        for x in (-1,1):
            for y in (-1,1):
                for z in (-1,1):
                    signs=(x,y,z)
                    pts=[tuple(signs[k]*(h[k]-(0 if k==i else r)) for k in range(3)) for i in range(3)]
                    face([put(p) for p in pts],tint(m,1.075),axis(signs,*basis))

def beam(a,b,w,t,m,bevel=.012,ref=Y):
    u=unit(sub(b,a))
    if abs(dot(u,ref))>.995:ref=Z
    z=unit(cross(u,ref))
    v=cross(z,u)
    block(lerp(a,b,.5),(length(sub(b,a)),w,t),m,bevel,basis=(u,v,z))

def tube(a,b,r,m,r2=None,steps=10,caps=True,smooth=True,sway=0.0):
    if r2 is None:r2=r
    axis0=sub(b,a)
    h=length(axis0)
    if h<.00001:return
    axis0=unit(axis0)
    u=unit(cross(axis0,Y if abs(axis0[1])<.94 else X))
    v=cross(axis0,u)
    rays=[add(mul(u,cos(TAU*i/steps)),mul(v,sin(TAU*i/steps))) for i in range(steps)]
    A=[add(a,mul(p,r)) for p in rays]
    B=[add(b,mul(p,r2)) for p in rays]
    N=[unit(add(p,mul(axis0,(r-r2)/h))) for p in rays]
    for i in range(steps):
        j=(i+1)%steps
        n=[N[i],N[j],N[j],N[i]]
        t0,t1=TAU*r*i/steps,TAU*r*(i+1)/steps
        face([A[i],A[j],B[j],B[i]],m,n[0],normals=n if smooth else None,uv=[(0,t0),(0,t1),(h,t1),(h,t0)],sway=sway)
    if caps:
        face(A,tint(m,.84),mul(axis0,-1))
        face(B,tint(m,1.025),axis0)

def curve(path,r,m,steps=6):
    for i in range(len(path)-1):
        tube(path[i],path[i+1],r,m,steps=steps,caps=False)

def ellipse(c,r,m,steps=14,levels=7,yaw=0,sway=0.0):
    def point(i,k):
        a=TAU*i/steps
        f=k*pi/levels-pi*.5
        v=(cos(f)*cos(a),sin(f),cos(f)*sin(a))
        p=turn(tuple(v[j]*r[j] for j in range(3)),yaw)
        n=unit(turn(tuple(v[j]/r[j] for j in range(3)),yaw))
        return add(c,p),n,(r[0]*a,r[1]*f)
    for k in range(levels):
        for i in range(steps):
            corners=[point(i,k),point(i+1,k),point(i+1,k+1),point(i,k+1)]
            if k==0:corners.pop(1)
            if k==levels-1:corners.pop(2)
            pts,n,uv=map(list,zip(*corners))
            face(pts,m,n[1],normals=n,uv=uv,sway=sway)

def spin(c,profile,m,steps=20,arc=(0,TAU),axis0=Y,rough=0):
    # 剖面由底外缘沿外壁向上，经翻口到内缘。可为每段指定不同胎色。
    u=X if abs(axis0[0])<.9 else Y
    v=cross(u,axis0)
    rad=[add(mul(u,cos(arc[0]+(arc[1]-arc[0])*i/steps)),mul(v,sin(arc[0]+(arc[1]-arc[0])*i/steps))) for i in range(steps+1)]
    rand=[R.uniform(-rough,rough) for i in range(steps)];rand.append(rand[0])
    for k in range(len(profile)-1):
        r,y=profile[k];s,h=profile[k+1]
        mat=m[k] if isinstance(m,list) else m
        for i in range(steps):
            p=[add(add(c,mul(rad[j],max(.0005,a*(1+rand[j])))),mul(axis0,b)) for j,a,b in ((i,r,y),(i+1,r,y),(i+1,s,h),(i,s,h))]
            n=[unit(add(mul(rad[j],h-y),mul(axis0,r-s))) for j in (i,i+1,i+1,i)]
            dx=(arc[1]-arc[0])*max(r,s)/steps
            face(p,mat,n[0],normals=n,uv=[(i*dx,y+r*.43),((i+1)*dx,y+r*.43),((i+1)*dx,h+s*.43),(i*dx,h+s*.43)])

def hoop(c,r,thick,m,axis0=Y,steps=24,cuts=6,arc=(0,TAU)):
    profile=[(r+thick*cos(TAU*j/cuts),thick*sin(TAU*j/cuts)) for j in range(cuts+1)]
    spin(c,profile,m,steps,arc,axis0)

def arch_segment(c,r0,r1,a,b,depth,m):
    def p(r,t,z):return add(c,(r*cos(t),r*sin(t),z))
    front=[p(r,t,depth*.5) for r,t in ((r0,a),(r1,a),(r1,b),(r0,b))]
    back=[sub(q,(0,0,depth)) for q in front]
    face(front,m,Z)
    face(back,tint(m,.87),mul(Z,-1))
    mid=add(c,((r0+r1)*.5*cos((a+b)*.5),(r0+r1)*.5*sin((a+b)*.5),0))
    for i in range(4):
        j=(i+1)%4
        v=sub(lerp(front[i],front[j],.5),mid)
        face([front[i],front[j],back[j],back[i]],tint(m,.75 if i==3 else 1.05),(v[0],v[1],0))

def rivet(p,r=.023,m=GOLD):
    tube(sub(p,(0,0,.01)),add(p,(0,0,.022)),r,m,r*.78,steps=6)

def wheel(c,r,m=CEDAR,depth=.096,spokes=10):
    for i in range(spokes):
        arch_segment(c,r*.82,r,i*TAU/spokes+.005,(i+1)*TAU/spokes-.005,depth,tint(m,R.uniform(.88,1.06)))
        a=(i+.5)*TAU/spokes
        tube(c,add(c,(r*.86*cos(a),r*.86*sin(a),0)),r*.047,BOARD,r*.035,steps=6)
        rivet(add(c,(r*.905*cos(a),r*.905*sin(a),depth*.51)),r*.032)
    hoop(c,r,.028,METAL,Z,steps=spokes*2,cuts=4)
    tube(add(c,(0,0,-depth)),add(c,(0,0,depth)),r*.18,OAK,r*.22,steps=12)
    tube(add(c,(0,0,depth)),add(c,(0,0,depth+.016)),r*.128,BRONZE,steps=10)

def pot(c,s,m=JADE):
    spin(c,[(r*s,h*s) for r,h in ((.01,.015),(.21,0),(.24,.035),(.31,.22),(.30,.34),(.22,.46),(.245,.48),(.25,.528),(.19,.53),(.18,.47),(.24,.35),(.01,.17))],
        [m,m,m,m,m,milk(m),m,m,m, tint(m,.53),tint(m,.32)],16)
    for k in (0,1):
        hoop(add(c,(0,(.227+.045*k)*s,0)),(.309-.004*k)*s,.008*s,MILK,steps=16,cuts=4)
def milk(m):return grade(m,MILK,.35)

def bowl(c,s,m=JADE,full=True):
    spin(c,[(r*s,h*s) for r,h in ((.01,.005),(.12,0),(.132,.03),(.199,.067),(.257,.166),(.265,.201),(.236,.197),(.219,.133),(.125,.056),(.001,.048))],
        [m,m,m,m,m,MILK,MILK,MILK,MILK],18)
    if full:ellipse(add(c,(0,.16*s,0)),(.229*s,.061*s,.229*s),DOUGH,14,5)

def table(c,w,d,h,bench=False):
    n=max(2,round(d/.22))
    top=c[1]+h
    for i in range(n):
        block(add(c,(0,h-.054,-d*.5+d*(i+.5)/n)),(w,.108,d/n-.005),tint(BOARD,R.uniform(.84,1.05)),.012)
    for x in (-w*.37,w*.37):
        block(add(c,(x,h-.156,0)),(.134,.107,d*.9),BEAM)
        for z in (-d*.315,d*.315):
            a=add(c,(x*1.065,0,z*1.18));b=add(c,(x,h-.159,z))
            beam(a,b,.109,.111,CEDAR,.009)
            if not bench:
                beam(add(c,(x,h*.39,z)),add(c,(x*.52,h-.114,z)),.068,.071,OAK,.005)
        rivet(add(c,(x,h-.158,d*.446)),.021)
    beam(add(c,(-w*.39,h*.3,0)),add(c,(w*.39,h*.3,0)),.082,.077,CEDAR)

def cloth_panel(a,b,h,m,n=12,wind=.6,hem=HAY,pattern=True):
    # 下摆加绣线和牙纹，顶边固定。
    def p(i,f):
        s=i/n
        return add(lerp(a,b,s),(0,-h*f-.049*sin(pi*s)*f, .044*sin(5*pi*s+.34)*(.33+.67*f)))
    for i in range(n):
        for k,l in ((0,.076),(.076,.83),(.83,.872),(.872,.98),(.98,1)):
            q=[p(i,k),p(i+1,k),p(i+1,l),p(i,l)]
            face(q,hem if k in (.83,.98) else m,Z,uv=[(i/n,k),((i+1)/n,k),((i+1)/n,l),(i/n,l)],sway=[wind*k,wind*k,wind*l,wind*l])
        if pattern and i%2==0:
            q=[add(lerp(p(i,.51),p(i+1,.51),.5),(0,0,.009)),add(p(i+1,.68),(0,0,.009)),add(p(i,.68),(0,0,.009))]
            face(q,hem,Z,sway=[wind*.51,wind*.68,wind*.68])
