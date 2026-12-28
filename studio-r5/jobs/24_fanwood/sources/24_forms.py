"""青扇风林 · 母件工房。长度为米。输入与中间件为 Godot 的 Y 向上，入 Blender 时改 Z 向上。"""
from math import sin, cos, atan2, sqrt, pi, tau, radians, floor
from pathlib import Path
import struct
import random
import sys

ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT / ".scratch"
STAGE.mkdir(exist_ok=True)
UP = (0, 1, 0)
X = (1, 0, 0)
Z = (0, 0, 1)
ZERO = (0, 0, 0)
ROCK, WOOD, COPPER, LEAF, SILK, CLOTH, GLAZE, CANE, LIGHT, RICE, WET, TILE = range(12)
BARK="633b2b"
CEDAR="9a5430"
HONEY="d59b55"
GOLD="ecbb63"
DEEP="1f453f"
JADE="4f9d7d"
MILK="fff0c4"
VERMILION="db5232"
BRONZE="ab7541"
SLATE="48605d"
INK="27343a"
PROJECT={}

def add(a,b):
    return a[0]+b[0],a[1]+b[1],a[2]+b[2]
def sub(a,b):
    return a[0]-b[0],a[1]-b[1],a[2]-b[2]
def mul(a,s):
    return a[0]*s,a[1]*s,a[2]*s
def mad(a,b,t):
    return add(a,mul(b,t))
def lerp(a,b,t):
    return mad(a,sub(b,a),t)
def cross(a,b):
    return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def dot(a,b):
    return sum(x*y for x,y in zip(a,b))
def unit(a):
    return mul(a,1/max(1e-12,sqrt(dot(a,a))))
def polar(a):
    return cos(a),0,sin(a)
def radial(a):
    return cos(a),sin(a),0
def orth(v):
    return unit(cross(v,UP if abs(v[1])<.92 else Z))
def clamp(x):
    return min(1,max(0,x))
def rgb(c):
    if isinstance(c,str):
        return tuple(int(c[i:i+2],16)/255 for i in [0,2,4])
    return c
def tint(a,t):
    return tuple(clamp(x*t) for x in rgb(a))
def mix(a,b,t):
    return lerp(rgb(a),rgb(b),clamp(t))
def bez(a,b,c,t):
    return lerp(lerp(a,b,t),lerp(b,c,t),t)

class Work:
    """单一可编辑物件。第二套 UV 的 X 为材质族，Y 为随风权重。"""
    def __init__(self,key,label):
        self.key="24_"+key
        self.label=label
        self.v=[]; self.n=[]; self.col=[]; self.uv=[]; self.extra=[]; self.i=[]
        assert self.key not in PROJECT
        PROJECT[self.key]=self
    def put(self,p,n,col,uv,kind,wind=0.):
        self.v.append(p)
        self.n.append(unit(n))
        self.col.append((*rgb(col),1))
        self.uv.append(uv)
        self.extra.append((float(kind),wind))
        return len(self.v)-1
    def face(self,a,b,c):
        h=cross(sub(self.v[b],self.v[a]),sub(self.v[c],self.v[a]))
        if dot(h,h)<1.e-16: return
        if dot(h,add(add(self.n[a],self.n[b]),self.n[c]))>0:
            self.i.extend((a,c,b))
        else:
            self.i.extend((a,b,c))
    def weave(self,row,last):
        if not last: return
        for j in range(len(row)-1):
            self.face(last[j],row[j],row[j+1])
            self.face(last[j],row[j+1],last[j+1])
    def patch(self,P,nu,nv,col,kind,wind=0,flip=1):
        prev=None
        for j in range(nv+1):
            row=[]
            v=j/nv
            for i in range(nu+1):
                u=i/nu
                x=sub(P(clamp(u+.001),v),P(clamp(u-.001),v))
                y=sub(P(u,clamp(v+.001)),P(u,clamp(v-.001)))
                normal=mul(unit(cross(x,y)),flip)
                if dot(normal,normal)<.96: normal=UP
                row.append(self.put(P(u,v),normal,col(u,v) if callable(col) else col,(u,v),kind,
                                    wind(u,v) if callable(wind) else wind))
            self.weave(row,prev)
            prev=row
    def tube(self,path,rads,col,kind=WOOD,n=7,caps=True,wind=0.,uv=1.):
        pts=list(path)
        rr=rads if isinstance(rads,(list,tuple)) else [rads]*len(pts)
        h=None
        previous=None
        rings=[]
        length=0.
        for k,p in enumerate(pts):
            d=unit(sub(pts[min(k+1,len(pts)-1)],pts[max(k-1,0)]))
            if k: length+=sqrt(dot(sub(p,pts[k-1]),sub(p,pts[k-1])))
            h=orth(d) if h is None else unit(sub(h,mul(d,dot(h,d))))
            side=cross(d,h)
            u=k/(len(pts)-1)
            row=[]
            for j in range(n+1):
                q=j*tau/n
                no=mad(mul(h,cos(q)),side,sin(q))
                row.append(self.put(mad(p,no,rr[k]),no,col(u) if callable(col) else col,
                                    (j/n,length*uv),kind,wind(u) if callable(wind) else wind))
            self.weave(row,previous)
            rings.append(row)
            previous=row
        if caps:
            for k,l in [(0,1),(-1,-2)]:
                d=unit(sub(pts[k],pts[l]))
                ring=[self.put(self.v[a],d,self.col[a][:3],(cos(tau*j/n)*.5+.5,sin(tau*j/n)*.5+.5),
                               kind,self.extra[a][1]) for j,a in enumerate(rings[k][:-1])]
                for j in range(1,n-1):
                    self.face(ring[0],ring[j],ring[j+1])
    def rod(self,p,q,r,c,kind=WOOD,n=7):
        self.tube([p,q],r,c,kind,n)
    def band(self,o,axis,r,width,col,kind=COPPER,n=16):
        axis=unit(axis)
        self.tube([mad(o,axis,-.5*width),mad(o,axis,.5*width)],r,col,kind,n)
    def loop(self,o,axis,r,w,c,kind=COPPER,n=20,b=5):
        d=unit(axis)
        u=orth(d)
        v=cross(d,u)
        self.tube([add(o,mad(mul(u,r*cos(tau*i/n)),v,r*sin(tau*i/n))) for i in range(n+1)],w,c,kind,b,False)
    def turn(self,o,profile,col,kind,n=18,axis=UP,squash=1.0,crimp=None):
        ax=unit(axis)
        u=orth(ax)
        v=cross(ax,u)
        prev=None
        for k,(y,r) in enumerate(profile):
            left=profile[max(0,k-1)]
            right=profile[min(k+1,len(profile)-1)]
            rise,run=right[0]-left[0],right[1]-left[1]
            row=[]
            for j in range(n+1):
                a=j*tau/n
                radius=r*(1+(crimp(a,k) if crimp else 0))
                p=add(mad(o,ax,y),mad(mul(u,radius*cos(a)),v,radius*sin(a)*squash))
                normal=mad(mul(ax,-run),mad(mul(u,cos(a)),v,sin(a)/squash),rise)
                if dot(normal,normal)<1e-16: normal=ax
                tone=col(k,a) if callable(col) else col
                row.append(self.put(p,normal,tone,(j/n,y),kind))
            self.weave(row,prev)
            prev=row
    def almond(self,p,axis,r,h,col,kind=RICE,n=10,sy=.68):
        self.turn(p,[(-h,0),(-.76*h,r*.63),(-.21*h,r),(.39*h,r*.9),(.8*h,r*.48),(h,0)],col,kind,n,axis,sy)
    def beam(self,p,q,w,h,col,kind=WOOD,out=UP,bevel=.14):
        d=unit(sub(q,p))
        a=unit(cross(d,out))
        if dot(a,a)<.01: a=orth(d)
        b=unit(cross(a,d))
        keys=[(-1+bevel,-1),(1-bevel,-1),(1,-1+bevel),(1,1-bevel),(1-bevel,1),(-1+bevel,1),(-1,1-bevel),(-1,-1+bevel)]
        ring=[mad(mul(a,x*w*.5),b,y*h*.5) for x,y in keys]
        L=sqrt(dot(sub(q,p),sub(q,p)))
        for i in range(8):
            v0,v1=ring[i],ring[(i+1)%8]
            n=unit(cross(d,sub(v1,v0)))
            if dot(n,v0)<0: n=mul(n,-1)
            c=tint(col,1.06 if i%2 else .96)
            pts=[self.put(add(point,offset),n,c,uv,kind) for point,offset,uv in
                 [(p,v0,(0,0)),(q,v0,(0,L)),(q,v1,(1,L)),(p,v1,(1,0))]]
            self.face(*pts[:3]); self.face(pts[0],pts[2],pts[3])
        for point,f in [(p,-1),(q,1)]:
            ids=[self.put(add(point,offset),mul(d,f),tint(col,.82),keys[j],kind) for j,offset in enumerate(ring)]
            for j in range(1,7): self.face(ids[0],ids[j],ids[j+1])

def blade(m,p,d,length,width,col,rich=True,bend=.35,wind=.6):
    d=unit(d)
    a=orth(d)
    b=cross(a,d)
    def pos(u,v):
        span=(u-.5)*2
        center=mad(mad(p,d,length*v),UP,-bend*v*v)
        breadth=(.006+sin(pi*v)**.72)*width*span
        return mad(mad(center,a,breadth),b,width*abs(span)*.25*sin(pi*v))
    m.patch(pos,2,5 if rich else 2,lambda u,v:mix(tint(col,.48),col,.25+v*.72+abs(u-.5)*.12),LEAF,lambda u,v:wind*v)
    if rich:
        m.tube([mad(pos(.50,j/5),UP,.009) for j in range(6)],[.012,.012,.009,.007,.004,.001],
               mix(col,MILK,.37),LEAF,3,False,lambda v:wind*v)

def fan(m,p,az,tilt,L,spread,c,folds=10,rich=True):
    """整片扇有锯齿、扇折、开缝、背光浅脉。梢部沿叶柄顺风下垂。"""
    forward=polar(az)
    side=polar(az+pi/2)
    stem=mad(mul(forward,cos(tilt)),UP,sin(tilt))
    normal=unit(cross(side,stem))
    def pos(u,v):
        q=spread*(u-.5)
        seam=abs(((u*folds+.5)%1)-.5)*2
        edge=1.-.08*seam-.07*(sin(9.7*u+az)**2)
        vein=mad(mul(stem,cos(q)),side,sin(q))
        f=(.014+.986*v)*L*edge
        point=mad(p,vein,f)
        point=mad(point,normal,(.026*seam-.10*q*q)*f)
        return mad(point,UP,-.33*f*v*v)
    def dye(u,v):
        rib=abs(((u*folds+.5)%1)-.5)*2
        return tint(mix(DEEP,c,v**.72),.92+.13*rib+.08*sin(12*u+az))
    m.patch(pos,folds*2,5 if rich else 2,dye,LEAF,lambda u,v:.06+.92*v)
    if rich:
        for j in range(folds+1):
            u=j/folds
            m.tube([mad(pos(u,k/5),normal,.007) for k in range(6)],
                   [L*.004,L*.004,L*.003,L*.002,L*.0016,L*.0007],
                   mix(c,MILK,.49),LEAF,3,False,lambda v:.06+.92*v)

def wind_tree(short=False,far=False):
    m=Work(("bonsai" if short else "crown")+("_far" if far else ""),
           ("崖边反弓扇" if short else "听风大扇木")+(" · 林冠简化" if far else ""))
    rng=random.Random(553 if short else 67)
    H=5.4 if short else 9.4
    path=[(0,-.27,0),(.18,.28,0),(.19,1.2,.22),(-.21,H*.42,.21),(.04,H*.68,-.14),(.68,H*.93,-.25),(.9,H,-.17)]
    if short: path=[mad(p,X,clamp(p[1]/H)**1.9*2.) for p in path]
    m.tube(path,[.71,.55,.38,.34,.27,.15,.084],lambda t:mix("332d2a","b98f53",t),WOOD,5 if far else 11)
    if not far:
        for j in range(7):
            d=polar(j*2.398)
            m.tube([add(path[2],mul(d,.2)),mad(path[1],d,.43),mad((0,.095,0),d,.9),mad((0,-.15,0),d,1.3+rng.random()*.47)],
                   [.18,.23,.135,.014],tint(BARK,.94+rng.random()*.32),WOOD,6)
        for j in range(3):
            m.tube([mad(p,polar(.7+j*1.96+k*.45),v) for k,(p,v) in enumerate(zip(path,[.65,.54,.36,.33,.27,.14,.075]))],
                   [.047,.06,.058,.04,.026,.016,.007],"bb9060",WOOD,4)
    count=5 if short else 7
    for i in range(count):
        az=i*2.395+rng.random()*.47
        branch=path[3+int(i*3/count)]
        length=(1.8 if short else 2.65)*(1.-.5*i/count)
        tip=mad(mad(branch,polar(az),length),UP,.98+.56*i/count)
        mid=mad(mad(branch,polar(az),length*.4),UP,.22)
        tip=mad(tip,X,.77)
        m.tube([branch,mid,tip],[.14,.105,.057],lambda t:mix(BARK,"c3ab57",t),WOOD,4 if far else 7)
        palette=["73bd86","91c576","47ad91","4aaa87","80bf85","c8ca70","70b88a"]
        fan(m,tip,az,.41+.46*i/count,2.43 if short else 3.65,2.30,palette[i],4 if far else 9,not far)
        if not far and i%2==0:
            blade(m,mid,add(polar(az+.76),(.38,.35,0)),1.55,.26,"679c68")
            m.tube([mid,mad(mid,UP,-.64),add(mid,(.36,-1.57,.06))],[.028,.02,.003],"b7bf75",LEAF,4,False,lambda t:t*.63)

def understory(kind):
    rng=random.Random(2411+kind)
    m=Work(["sprout","reed","curl"][kind],["覆石幼扇","潮沟银芒","孢后卷叶"][kind])
    if kind==0:
        for j in range(5):
            az=j*2.4
            p=mad((0,.15+.083*j,0),polar(az),.15)
            m.rod((.02,-.045,.012),p,.012,"adba66",LEAF,4)
            fan(m,p,az,.41+j*.13,.41+.044*j,1.75,["64a46d","9ebb59","76c283"][j%3],4,False)
    if kind==1:
        for j in range(19):
            az=j*2.39
            p=mad((0,-.035,0),polar(az),.29*rng.random())
            blade(m,p,mad(mul(polar(az),.2+rng.random()*.53),UP,1),.67+rng.random()*.7,.04+rng.random()*.032,
                  ["6da585","a0bc78","83ce98"][j%3],False,.16+rng.random()*.28)
        for j in range(3):
            d=polar(j*2.3)
            p=mad((.27,1.2-.09*j,.01),d,.37)
            m.tube([ZERO,mad(p,UP,-.25),p],[.014,.012,.009],"b0c686",LEAF,4,False,lambda t:t*.31)
            m.almond(p,mad(UP,d,.42),.055,.16,MILK,SILK,5)
    if kind==2:
        for j in range(7):
            az=j*2.39
            h=.65+rng.random()*.77
            d=polar(az)
            def curl(u,v):
                a=2.62*v+.69*v*v
                p=mad((0,-.037,0),d,h*(.4-.4*cos(a)))
                return mad(mad(p,UP,h*.72*sin(a)),polar(az+pi/2),(u-.5)*h*(.013+.27*sin(v*pi)))
            m.patch(curl,2,8,lambda u,v:mix("567752","bb984d",v),LEAF,lambda u,v:v*.34)
        for i in range(3):
            p=mad((0,.22+i*.054,0),polar(1.9*i),.32)
            m.rod((p[0],-.01,p[2]),p,.022,MILK,RICE,5)
            m.turn(p,[(-.025,0),(-.02,.11),(.01,.13),(.069,.061),(.085,0)],"e9823e",GLAZE,8)

def plumes():
    m=Work("plumes","白羽扇穗")
    rng=random.Random(874)
    for i in range(7):
        a=i*2.396
        root=mad((0,-.02,0),polar(a),.23*rng.random())
        base=add(mad((0,.76+.32*rng.random(),0),polar(a),.42*rng.random()),(.06,0,.04))
        axis=unit((.32+.23*rng.random(),1,.18*sin(a)))
        m.tube([root,mad(lerp(root,base,.51),X,-.099),base,mad(base,axis,.44)],[.025,.021,.019,.008],
               lambda t:mix("749452",GOLD,t),CANE,5)
        for j in range(9):
            k=j/9
            d=mad(axis,polar(j*2.396+i),.53*(1-k*.59))
            p=mad(mad(base,axis,.052+.364*k),d,.044)
            m.almond(p,d,.044-.016*k,.089-.017*k,mix("f0d08b","fffeeb",.35+k*.63),SILK,5,.82)
        for j in [-1,1]:
            end=mad(base,axis,.47)
            m.tube([mad(base,axis,.16),mad(end,polar(a),j*.089),mad(end,UP,.10)],[.006,.004,.0012],MILK,SILK,3,False)
        blade(m,mad(lerp(root,base,.35),X,-.078),mad(polar(a),UP,.49),.48,.094,"7fb973",False,.15,.24)

def standard():
    m=Work("standard","择风幡 · 朱白双尾")
    m.turn(ZERO,[(0,0),(0,.25),(.10,.26),(.14,.19),(.38,.16),(.41,.11),(.41,0)],SLATE,ROCK,9)
    m.tube([(0,.18,0),(0,1.7,0),(.03,3.22,.03)],[.078,.065,.048],HONEY,CANE,8)
    for y in [.43,.56,1.44,2.22,2.97,3.11]:
        m.band((0,y,.015),UP,.083,.057,BRONZE,COPPER,8)
    m.almond((.03,3.2,.03),UP,.095,.16,GOLD,COPPER,9,1)
    for i,(height,L,depth,clr) in enumerate([(2.32,2.31,.54,VERMILION),(1.97,1.79,.17,MILK)]):
        def cloth(u,v):
            return (.028+L*u-.37*(1-abs(2*v-1))*u**5,
                    height+v*depth-.17*sin(u*2.65)-.075*u+.047*sin(u*9+v),.02+.17*sin(u*6.77)*u)
        m.patch(cloth,18,6,lambda u,v:mix(clr,GOLD,.86 if v<.1 or v>.9 or u<.07 else .03),CLOTH,lambda u,v:u)
        if not i:
            for seg in range(5):
                start=cloth(.17,.49)
                end=cloth(.29+.06*cos(seg*pi/4-pi/2),.5+.32*sin(seg*pi/4-pi/2))
                m.tube([mad(start,Z,.011),mad(end,Z,.011)],.012,MILK,CLOTH,4,False,lambda t:.17+.15*t)
    for sign in [-1,1]:
        m.tube([(.04,2.4,0),(.23,2.24,.09*sign),(.37,1.75,.14*sign)],[.019,.014,.012],VERMILION,CLOTH,5)
        m.almond((.37,1.70,.14*sign),UP,.045,.078,BRONZE,COPPER,7)

def geology(var):
    rng=random.Random(239-var)
    m=Work(["scree","crag","flowstone"][var],["碎页青板","层崖风蚀柱","水蚀钟乳"][var])
    # 逐层收分并旋转侵蚀面，在石脊留宽窄不等的沉积带。
    profiles=[
        [(-.30,.77),(.01,1),(.26,.94),(.52,.78),(.58,.51),(.64,.08)],
        [(-1.45,1.5),(-.12,1.24),(.11,1.17),(.17,1),(.44,.91),(.445,.78),(.485,.96),(.67,.88),(.81,.56),(.89,.69),(1,.54),(1.04,.08)],
        [(-.37,.78),(0,.91),(.13,1.),(.23,.68),(.47,.61),(.49,.42),(.73,.31),(1.,.08),(1.025,.008)]
    ][var]
    N=8 if var==0 else 11
    a=[(i+rng.random()*.46)*tau/N for i in range(N)]
    radii=[.78+.33*rng.random() for i in range(N)]
    previous=None
    for j,(h,r) in enumerate(profiles):
        ring=[]
        for i in range(N):
            d=polar(a[i]+.11*h)
            y=h+r*.031*sin(i*5+j*.23)
            p=mad((h*.21,y,0),d,radii[i]*r)
            ring.append(p)
        if previous:
            for i,p in enumerate(ring):
                t=(i+1)%N
                q=ring[t]
                a0,b0=previous[i],previous[t]
                n=unit(cross(sub(p,a0),sub(b0,a0)))
                clr=mix("2b4147",["728074","536960","688783"][var],clamp((h+.52)*.77))
                if j==len(profiles)-1: clr=mix(clr,"859b61",.46)
                c=tint(clr,.84+.19*rng.random()+(.16 if j in (3,6,9) else 0))
                row=[m.put(v,n,c,(atan2(v[2],v[0]),v[1]),ROCK) for v in (a0,b0,q,p)]
                m.face(*row[:3]); m.face(row[0],row[2],row[3])
        previous=ring
    ids=[m.put(v,UP,"6b8767",(v[0],v[2]),ROCK) for v in previous]
    for i in range(1,N-1): m.face(ids[0],ids[i],ids[i+1])

def landscape():
    for short in (False,True):
        for far in (False,True):
            wind_tree(short,far)
    for i in range(3):
        geology(i)
        understory(i)
    plumes()
    standard()

def lantern(m,p,scale=1):
    s=scale
    def up(h):
        return mad(p,UP,h*s)
    m.rod(up(.32),up(.67),.014*s,BARK,CANE,4)
    m.turn(p,[(y*s,r*s) for y,r in [(-.34,.075),(-.27,.19),(-.19,.25),(.19,.25),(.27,.19),(.34,.075)]],
           lambda j,a:mix("f0692d","ffdc84",.62+.35*cos(8*a)),LIGHT,16)
    for j in range(8):
        d=polar(tau*j/8)
        m.tube([mad(up(y),d,r*s) for y,r in [(-.32,.10),(-.19,.253),(.19,.253),(.32,.10)]],.009*s,
               "9c482d",CANE,3,False)
    for y in [-.32,.32]:
        m.band(up(y),UP,.15*s,.084*s,BARK,WOOD,8)
    m.band(up(-.42),UP,.048*s,.16*s,GOLD,COPPER,7)
    m.tube([up(-.49),up(-.68),up(-.78)],[.025*s,.062*s,.075*s],VERMILION,CLOTH,7,False,lambda t:.18*t)

def supports(m,coords,top=4.3):
    for x,z in coords:
        p=(x,0,z)
        m.turn(p,[(0,0),(0,.37),(.14,.37),(.17,.31),(.36,.29),(.4,.238),(.4,0)],
               lambda j,a:mix("334040","8a917e",j*.13),ROCK,10)
        m.tube([(x,.30,z),(x,.58,z),(x,top-.42,z),(x,top,z)],[.213,.182,.17,.22],
               lambda t:mix(BARK,CEDAR,.18+t*.68),WOOD,10)
        for y in [.51,top-.32]:
            m.band((x,y,z),UP,.202,.085,BRONZE,COPPER,10)
        m.beam((x-.52,top-.15,z),(x+.52,top-.15,z),.31,.16,"763928")
        m.beam((x,top,z-.61),(x,top,z+.61),.32,.17,HONEY)

def hall():
    m=Work("eaves","叠扇瓦 · 四面通水磨")
    supports(m,[(a*4.2,b*3.5) for a in [-1,1] for b in [-1,1]])
    for s in [-1,1]:
        m.beam((-5,4.18,3.5*s),(5,4.18,3.5*s),.28,.34,BARK)
        m.beam((4.2*s,4.2,-4.0),(4.2*s,4.2,4.0),.27,.32,BARK)
        for t in [-1,1]:
            m.beam((4.2*s,3.20,3.5*t),(3.04*s,4.16,3.5*t),.16,.21,CEDAR)
            m.beam((4.2*s,3.39,3.5*t),(4.2*s,4.16,2.54*t),.16,.18,CEDAR)
            lantern(m,(3.44*s,3.45,3.55*t),.91)
            m.tube([(4.2*s,4.25,3.5*t),(5.1*s,4.47,4.22*t),(5.83*s,5.02,4.83*t)],
                   [.23,.171,.087],GOLD,WOOD,7)
        def roof(u,v):
            x=(u*2-1)*(4.90+1.03*v)
            y=4.44+2.55*(1-v)**1.85+.44*(u*2-1)**4*(.7+v)+.13*v
            z=s*v*4.86
            return x,y,z
        m.patch(roof,22,12,lambda u,v:mix("234046","43796c",.29+.35*v+.07*sin(37*u)),TILE,flip=-s)
        for i in range(17):
            u=i/16
            m.tube([mad(roof(u,j/7),UP,.042) for j in range(8)],.066 if i not in (0,16) else .113,
                   "548c79" if i not in (0,16) else "a28149",TILE,5)
            m.band(roof(u,1),(0,0,s),.102,.115,BRONZE,TILE,7)
        for v in [.27,.64,.96,1]:
            m.tube([mad(roof(i/16,v),UP,.014 if v==1 else -.123) for i in range(17)],
                   .084 if v<1 else .104,"b96c35" if v==1 else BARK,WOOD,6)
    ridge=[(5.29*(i/9-1),7.03+.51*(i/9-1)**4,0) for i in range(19)]
    m.tube(ridge,.186,"417168",TILE,10)
    for s in [-1,1]:
        m.tube([(4.38*s,7.31,0),(5.26*s,7.56,0),(5.53*s,8.07,0),(5.38*s,8.39,0)],
               [.16,.184,.106,.019],GOLD,COPPER,8)
        m.beam((s*4.2,4.22,0),(s*4.2,6.95,0),.216,.24,HONEY)
        for a in [-1,1]:
            m.beam((s*4.2,4.22,2.86*a),(s*4.2,6.67,0),.172,.185,CEDAR)

def awning():
    m=Work("awning","葛布篷 · 晒簟与迎客")
    supports(m,[(4.2*s,3.5*t) for s in [-1,1] for t in [-1,1]],3.95)
    for s in [-1,1]:
        m.rod((-4.72,3.86,s*3.5),(4.72,3.86,s*3.5),.118,HONEY,CANE,10)
        m.rod((4.2*s,3.91,-3.95),(4.2*s,3.91,3.95),.116,CEDAR,CANE,10)
        m.beam((s*4.2,3.8,-2.48),(s*4.2,5.74,0),.13,.13,BARK)
        m.beam((s*4.2,3.8,2.48),(s*4.2,5.74,0),.13,.13,BARK)
        lantern(m,(3.65*s,3.19,3.5*s),.85)
        for j in range(6):
            def sail(u,v):
                f=(u+j)/6
                return ((f-.5)*9.52,5.69-1.64*v-.42*sin(pi*v)-.19*sin(pi*f)-.051*sin(pi*u),4.18*v*s)
            m.patch(sail,4,7,lambda u,v:mix(["c65933","dfa85e","edd69a"][j%3],MILK,.18*v),CLOTH,
                    wind=lambda u,v:.13*v*sin(pi*u),flip=-s)
            def fringe(u,v):
                return mad(sail(u,1),UP,-v*(.29+.19*sin(pi*u)))
            m.patch(fringe,6,3,lambda u,v:mix("bf4027",GOLD,v**4),CLOTH,wind=lambda u,v:.29*v,flip=-s)
            m.tube([sail(.0,k/7) for k in range(8)],.024,MILK,CANE,4)
        m.rod((-4.84,3.58,s*4.18),(4.84,3.58,s*4.18),.052,HONEY,CANE,7)
    m.rod((-5,5.7,0),(5,5.7,0),.12,BARK,WOOD,9)

def pavilion():
    m=Work("cowl","卷瓣檐 · 听水凉亭")
    supports(m,[(s*4.2,t*3.5) for s in [-1,1] for t in [-1,1]],4.03)
    for i in range(8):
        angle=(i+.5)*tau/8
        def roof(u,v):
            a=(u-.5)*pi/4+angle
            r=.31+v*(6.19-.37*sin(pi*u))
            return mad((0,4.2+2.48*(1-v)**2+.55*v**4*(1.-.47*sin(pi*u)),0),polar(a),r)
        m.patch(roof,6,7,lambda u,v:mix("284c49","649773",v*.74+.15*(i%2)),TILE,flip=1)
        m.tube([roof(.0,k/8) for k in range(9)],.105,"cc9b52",TILE,6)
        m.tube([roof(k/6,1) for k in range(7)],.088,"905532",WOOD,6)
        if i%2==0:
            lantern(m,mad((0,3.58,0),polar(angle+pi/8),5.27),.94)
    for s in [-1,1]:
        m.beam((-4.72,4.07,s*3.51),(4.72,4.07,s*3.51),.3,.27,BARK)
        m.beam((s*4.2,4.07,-4.13),(s*4.2,4.07,4.13),.29,.27,CEDAR)
    m.turn(ZERO,[(6.52,.0),(6.56,.66),(6.83,.62),(7.03,.33),(7.16,.42),(7.37,.28),(7.84,.04),(7.89,0)],GOLD,COPPER,12)

def machinery():
    m=Work("wheel","听泉水轮 · 双箍十二斗")
    for t in [-1,1]:
        m.loop((0,0,.55*t),Z,4.08,.127,CEDAR,WOOD,32,6)
        m.loop((0,0,.56*t),Z,3.65,.081,BRONZE,COPPER,32,5)
        m.loop((0,0,.68*t),Z,.96,.10,HONEY,WOOD,18,5)
    for j in range(12):
        a=j*tau/12
        d=radial(a)
        f=radial(a+.5*pi)
        for t in [-1,1]:
            o=(0,0,t*.56)
            m.beam(mad(o,d,.46),mad(o,d,4.19),.143,.20,tint(HONEY,1-.09*(j%3)),WOOD,out=Z)
            m.band(mad(o,d,4.035),Z,.129,.25,"ad7043",COPPER,7)
        for k in range(3):
            p=mad(mul(d,3.88+.281*k),f,.07*k)
            m.beam(mad(p,Z,-.77),mad(p,Z,.77),.274,.108,CEDAR if k!=2 else "bd7940",WOOD,out=f)
        if j%2==0:
            # 迎风织片和水斗共轴，弧面绷起，留缝排水。
            def sail(u,v):
                angle=a+.061+(.42-.084*v)*u+.13*v
                return mad((0,0,.56+.19*sin(pi*u)*sin(pi*v)),radial(angle),1.17+2.25*v)
            m.patch(sail,5,5,lambda u,v:mix("dda85d","fff1c7",.58+.28*sin(pi*u)),CLOTH,wind=lambda u,v:.11*sin(pi*u)*sin(pi*v))
            for u in [0,1]:
                m.tube([sail(u,k/4) for k in range(5)],.024,"c14327",CLOTH,4)
    m.turn(ZERO,[(-1.37,0),(-1.37,.33),(-.76,.44),(-.72,.67),(.76,.68),(.84,.49),(1.,.37),(1.,0)],
           "825337",WOOD,16,Z)
    m.loop((0,0,.77),Z,.56,.07,GOLD,COPPER,16)
    m.band((0,0,.994),Z,.27,.21,BRONZE,COPPER,12)
    m=Work("yoke","轮座 · 穿榫转架与高槽")
    for side in (-1,1):
        for j in [-1,1]:
            m.beam((1.8*j,0,1.21*side),(0,5.14,1.21*side),.34,.39,BARK)
            m.band((1.8*j,.18,1.21*side),UP,.41,.36,SLATE,ROCK,8)
        m.beam((-1.19,4.8,side*1.21),(1.19,4.8,side*1.21),.41,.3,CEDAR)
        m.loop((0,5.,1.21*side),Z,.39,.098,BRONZE,COPPER,12)
    for z in [-.54,.54]:
        m.beam((-6.98,8.54,z),(-3.53,8.31,z),.14,.65,BARK)
    m.beam((-6.98,8.22,0),(-3.53,8.01,0),1.12,.128,CEDAR)
    m.beam((-6.01,0,0),(-6.01,8.22,0),.45,.47,BARK)
    m.beam((-6.01,5.79,0),(-4.19,8.07,0),.32,.32,CEDAR)
    m=Work("burr","石磨下盘 · 接粉槽")
    for x in [-.47,.47]:
        for z in [-.47,.47]:
            m.beam((x*1.27,0,z*1.27),(x,.64,z),.146,.158,BARK)
        m.beam((x,.58,-.76),(x,.58,.76),.155,.112,HONEY)
    m.turn(ZERO,[(.61,.0),(.61,.79),(.68,.83),(.81,.83),(.84,.74),(.79,.69),(.835,.61),(.88,.6),(.88,0)],
           lambda k,a:mix("53615d","ada990",.25+.5*(k/9)),ROCK,24)
    m.beam((0,.79,.72),(0,.51,1.06),.222,.072,HONEY,WOOD)
    m.turn((0,0,1.13),[(0,.17),(.061,.24),(.316,.329),(.358,.32),(.31,.28),(.075,.18),(.075,0)],"dbad68",CANE,18)
    m=Work("runner","石磨上盘 · 朱绳曲柄")
    m.turn(ZERO,[(0,.13),(0,.56),(.055,.6),(.278,.6),(.333,.53),(.333,.16),(.282,.127),(0,.13)],"929180",ROCK,24)
    for i in range(12):
        d=polar(i*pi/6)
        m.rod(mad((0,.337,0),d,.20),mad((0,.337,0),polar(i*pi/6+.29),.5),.009,"57594b",ROCK,4)
    m.loop((0,.13,0),UP,.61,.032,BRONZE,COPPER,24)
    m.rod((.41,.31,0),(.41,.72,0),.046,HONEY,CANE,7)
    m.rod((.41,.67,0),(.835,.67,0),.058,VERMILION,WOOD,7)
    m=Work("hopper","送风斗")
    for a in [-1,1]:
        m.rod((.73*a,0,-.65),(.73*a,2.31,-.65),.065,BARK)
        m.rod((.73*a,2.06,-.65),(0,2.09,0),.057,CEDAR)
    m.turn(ZERO,[(1.68,.081),(1.78,.12),(2.21,.53),(2.25,.55),(2.25,.50),(1.78,.062)],"c47d3b",CANE,12)
    m.loop((0,2.19,0),UP,.52,.043,BARK,CANE,12)
    m=Work("meal","粉斗渐满")
    m.turn(ZERO,[(0,0),(0,.214),(.057,.238),(.11,.159),(.19,.049),(.20,0)],"fdf0ca",RICE,15)

def dumpling(m,p,s=1,seed=0):
    def at(x,y,z):
        return add(p,mul((x,y,z),s))
    m.turn(p,[(y*s,r*s) for y,r in [(0,0),(.001,.119),(.027,.165),(.091,.185),(.141,.146),(.19,.081),(.2,.009),(.199,0)]],
           lambda k,a:mix("dd9246","fff3c2",clamp(k/3)+.06*sin(6*a)),RICE,24,UP,.81,lambda a,k:.055*cos(8*a+seed))
    for t in [-1,1]:
        m.almond(at(.126*t,.176,-.018),(t,.82,.21),.047*s,.083*s,"77ac60",LEAF,7,.43)
        m.almond(at(.056*t,.099,.141),Z,.014*s,.007*s,BARK,RICE,7,.89)
        m.almond(at(.096*t,.073,.114),Z,.018*s,.005*s,"e29365",RICE,7,.42)
    m.tube([at(-.018,.081,.146),at(0,.073,.151),at(.018,.081,.146)],s*.005,BARK,RICE,4)
    for j in range(5):
        m.almond(at(.069*cos(j*2.399),.19,.053*sin(j*2.399)),(1,.24,.21),.006*s,.015*s,HONEY,RICE,5)

def kitchen():
    m=Work("stove","青釉饼灶 · 三足抱薪")
    for j in range(3):
        d=polar(j*tau/3+.52)
        m.band(mul(d,.49),UP,.153,.25,SLATE,ROCK,8)
    m.turn(ZERO,[(.078,.0),(.078,.63),(.18,.72),(.72,.68),(.81,.61),(.908,.55),(.96,.59),(1.,.59),(1.,.39),(.69,.36),(.69,.0)],
           lambda k,a:mix("2f4541","518473",.23+.45*sin(a*2.)**2),GLAZE,18)
    m.loop((0,.81,0),UP,.621,.046,BRONZE,COPPER,18)
    m.almond((0,.41,.676),Z,.36,.034,"282320",ROCK,14,.71)
    for i in [-1,0,1]:
        m.rod((i*.147,.246,.54),(i*.205,.112,.98+.17*cos(i)),.074,BARK,WOOD,7)
    for j in range(3):
        h=1.0+j*.154
        m.turn(ZERO,[(h,.0),(h,.52),(h+.13,.547),(h+.15,.504),(h+.05,.489),(h+.05,0)],"cf944e",CANE,20)
        m.loop((0,h+.112,0),UP,.551,.028,"875029",CANE,20)
    m=Work("lid","盘绳竹笼盖")
    m.turn(ZERO,[(0,.0),(0,.56),(.068,.566),(.21,.35),(.23,.097),(.23,0)],"daa654",CANE,22)
    m.loop((0,.02,0),UP,.555,.032,CEDAR,WOOD,24)
    m.tube([(-.13,.207,0),(-.105,.326,0),(0,.353,0),(.105,.326,0),(.13,.207,0)],.024,BARK,CANE,6)
    m=Work("embers","灶眼飞红")
    for j in range(6):
        a=j*2.399
        m.almond((.177*sin(a),.347+.065*cos(a),.722),(sin(a)*.27,1,.08),.061,.133+.048*sin(a),"ff8738",LIGHT,6,.63)
    m=Work("banquet","扇耳饼 · 同桌一对")
    m.turn(ZERO,[(0,0),(0,.25),(.024,.32),(.095,.536),(.128,.549),(.121,.516),(.032,.281),(.031,0)],
           lambda j,a:mix("388577","99c7a5",.33+.41*cos(5*a)),GLAZE,24,UP,.73)
    m.loop((0,.015,0),UP,.229,.015,GOLD,COPPER,16)
    for t in [-1,1]:
        dumpling(m,(t*.19,.059,0),1.,.32*t)
    m=Work("table","端头长案 · 四凳两盏")
    for s in [-1,1]:
        for x in [-1.29,1.29]:
            m.beam((x,0,s*.42),(x,.786,.36*s),.15,.144,BARK)
        m.beam((-1.51,.61,.33*s),(1.51,.61,.33*s),.11,.14,CEDAR)
        for x in [-.93,.93]:
            for u in [-1,1]:
                m.beam((x+.26*u,0,1.14*s),(x+.21*u,.4,1.14*s),.115,.117,BARK)
            m.beam((x-.40,.428,1.14*s),(x+.40,.428,1.14*s),.32,.093,"b16a38")
        m.turn((s*1.18,.84,.23*s),[(0,0),(0,.072),(.126,.109),(.139,.111),(.14,.086),(.035,.063),(.035,0)],"a6cabb",GLAZE,12)
        m.band((s*1.18,.939,.23*s),UP,.084,.013,"95502c",GLAZE,12)
    for i in range(-2,3):
        m.beam((-1.72,.79,i*.238),(1.72,.79,i*.238),.235,.1,tint(CEDAR,1.14+.074*cos(i*6.7)))
    m=Work("basket","篾箩 · 提梁交编")
    m.turn(ZERO,[(0,0),(0,.28),(.08,.34),(.49,.43),(.54,.419),(.54,.389),(.069,.279),(.064,0)],"bc8146",CANE,16)
    for h in [.11,.25,.43,.52]:
        m.loop((0,h,0),UP,.327+.19*h,.026,HONEY,CANE,16,4)
    for j in range(8):
        d=polar(j*pi/4)
        m.rod(mad((0,.068,0),d,.328),mad((0,.535,0),d,.424),.017,"865031",CANE,4)
    m.tube([(.4*cos(i*pi/10),.49+.44*sin(i*pi/10),0) for i in range(11)],.035,BARK,CANE,6)

def handcraft():
    hall()
    awning()
    pavilion()
    machinery()
    kitchen()

def lore():
    m=Work("dryer","补线晒簟 · 挂钩")
    for x in [-1.29,1.29]:
        for s in [-1,1]:
            m.rod((x,0,.51*s),(x,1.97,-.06*s),.064,BARK,CANE,7)
        for y in [.86,1.74]:
            m.band((x,y,0),UP,.105,.123,VERMILION,CLOTH,7)
    for y in [.84,1.69,1.90]:
        m.rod((-1.49,y,0),(1.49,y,0),.053,HONEY,CANE,8)
    for j in range(4):
        x=-1.01+.68*j
        m.loop((x,1.71,.0),X,.13,.021,BARK,CANE,8,4)
        def cloth(u,v):
            return x+(u-.5)*.572,1.71-(.88+.14*cos(j))*v,.144+.075*sin(8*u+j+3*v)
        m.patch(cloth,6,6,lambda u,v:mix(["749b81","d89041","d5c08b","63938b"][j],MILK,.7 if v>.95 else .07),
                CLOTH,lambda u,v:v*.42,flip=-1)
    m=Work("chimes","问风竹箫 · 长短五调")
    for x in [-1.16,1.16]:
        m.turn((x,0,0),[(0,0),(0,.18),(.32,.14),(.36,.093),(.38,0)],SLATE,ROCK,7)
        m.rod((x,.27,0),(x,2.94,0),.077,BARK)
    m.rod((-1.38,2.71,0),(1.38,2.71,0),.107,CEDAR)
    for j in range(5):
        x=(j-2)*.379
        base=(x,.78+j*.162,0)
        m.rod((x,2.32,0),(x,2.74,0),.012,GOLD,CANE,4)
        m.turn(base,[(0,.096),(.02,.11),(1.34-j*.16,.121),(1.47-j*.16,.096),(1.47-j*.16,.069),(.03,.072),(0,.096)],
               lambda k,a:mix("976a36","e2b66a",.5+.37*sin(a)),CANE,10)
        for y in [base[1]+.17,2.142]:
            m.band((x,y,0),UP,.13,.045,BRONZE,COPPER,10)
        m.almond((x,base[1]+.39,.116),Z,.057,.008,"342c28",WOOD,8,.66)
        m.rod(base,mad(base,UP,-.16),.013,BARK,CANE,4)
        m.almond(mad(base,UP,-.22),UP,.053,.091,VERMILION,CLOTH,7)
    m=Work("pot","松烟陶瓮 · 扎口")
    m.turn(ZERO,[(0,0),(0,.24),(.078,.26),(.25,.38),(.51,.36),(.67,.21),(.725,.18),(.74,.22),(.81,.223),(.81,.17),(.778,.155),(.622,.16),(.56,0)],
           lambda j,a:mix("304c49","7f9880",.19+.35*(sin(7*a)**2)+.22*sin(j*.64)),GLAZE,16)
    for i in [-1,1]:
        m.loop((.319*i,.557,0),Z,.112,.025,"4a655a",GLAZE,10)
    for i in range(2):
        m.loop((0,.68+.041*i,0),UP,.212,.021,"d17f40",CANE,18)
    m=Work("spool","崖捻绳盘")
    for sign in [-1,1]:
        m.beam((sign*.48,0,0),(sign*.48,.86,0),.19,.135,BARK)
        m.beam((sign*.48,.06,-.49),(sign*.48,.06,.49),.19,.12,CEDAR)
        m.band((sign*.384,.674,0),X,.434,.065,"6d4131",WOOD,16)
    m.rod((-.61,.674,0),(.76,.674,0),.074,GOLD,CANE)
    for j in range(11):
        m.loop((-.32+j*.064,.674,0),X,.305+.016*sin(j),.034,"c9a065",CANE,14,4)
    m.tube([(.27,.71,.31),(.34,.14,.64),(.47,.033,.76),(.89,.031,.67)],.027,HONEY,CANE,5)
    m=Work("beacon","卧岸引路灯")
    m.turn(ZERO,[(0,0),(0,.20),(.14,.19),(.19,.123),(.59,.103),(.67,.186),(.69,0)],SLATE,ROCK,7)
    m.rod((0,.48,0),(0,2.34,0),.067,BARK,WOOD,8)
    m.rod((-.25,2.16,0),(.67,2.16,0),.069,HONEY,CANE,7)
    m.rod((0,1.66,0),(.33,2.16,0),.052,CEDAR)
    lantern(m,(.48,1.59,0),.885)
    m=Work("hurdle","止步帘 · 杉木与麻索")
    for x in [-5.55,5.55]:
        m.rod((x,0,0),(x,6.58,0),.201,BARK,WOOD,10)
        m.band((x,.25,0),UP,.377,.5,SLATE,ROCK,9)
        lantern(m,(x*.89,3.73,0),1.34)
    m.beam((-5.91,6.23,0),(5.91,6.23,0),.33,.294,CEDAR)
    for i in range(20):
        x=(i-9.5)*.547
        def curtain(u,v):
            return x+(u-.5)*.549,6.22-v*(5.61+.096*cos(i*.56)),.027+.063*sin(6.28*u+v*2.2)
        m.patch(curtain,4,7,lambda u,v:mix("315754","dda558",.81 if v<.11 or v>.86 else .03+.08*(i%2)),
                CLOTH,lambda u,v:.24*v,flip=-1)
    for y in [.36,.88,1.25]:
        m.tube([(11.1*(i/16-.5),y+.18*(i/8-1)**2,.205) for i in range(17)],.047,HONEY,CANE,6)
    m=Work("lantern","留客穗灯")
    lantern(m,(0,.85,0))
    m=Work("girdle","桥索结柱")
    m.tube([(0,-.04,0),(0,.16,0),(0,1.08,0),(0,1.2,0)],[.112,.133,.096,.062],CEDAR,WOOD,7)
    for y in [.19,.92,1.06]:
        m.band((0,y,0),UP,.133,.071,BRONZE,COPPER,7)
    m=Work("filament","风痕 · 飘散孢丝")
    m.almond((0,0,0),UP,.029,.047,"ffe8b1",SILK,5,.56)
    for j in range(4):
        m.tube([ZERO,mad((0,.091,0),polar(j*pi/2),.035),mad((0,.14,0),polar(j*pi/2),.069)],
               [.008,.006,.001],MILK,SILK,3,False)
    m=Work("leaf_cup","苔间凝露")
    m.turn(ZERO,[(0,0),(0,.064),(.039,.148),(.068,.139),(.08,.052),(.07,0)],"7eb9ad",WET,7)

def output():
    landscape()
    handcraft()
    lore()
    total=0
    with (STAGE/"24_parts.bin").open("wb") as dest:
        dest.write(struct.pack("<4sI",b"QF24",len(PROJECT)))
        for name,m in PROJECT.items():
            nb=name.encode("utf-8")
            assert len(m.i)%3==0 and max(m.i)<len(m.v)
            assert all(.99<dot(n,n)<1.01 for n in m.n), name
            total+=len(m.i)//3
            dest.write(struct.pack("<III",len(nb),len(m.v),len(m.i)))
            dest.write(nb)
            for array,fmt in zip((m.v,m.n,m.col,m.uv,m.extra),("<3f","<3f","<4f","<2f","<2f")):
                pack=struct.Struct(fmt).pack
                dest.write(b"".join(pack(*row) for row in array))
            dest.write(struct.pack("<%dI"%len(m.i),*m.i))
    print("母件和简化件",len(PROJECT),"三角总计",total,flush=True)

def in_blender():
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1.
    scene.name="24_青扇风林_母件"
    cloth=bpy.data.materials.new("24_染料与叶色")
    cloth.use_nodes=True
    nodes=cloth.node_tree.nodes
    bsdf=nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value=.72
    source=nodes.new("ShaderNodeVertexColor")
    source.layer_name="24_pigment"
    source.location=(-310,300)
    cloth.node_tree.links.new(source.outputs["Color"],bsdf.inputs["Base Color"])
    collection=bpy.data.collections.new("24_分件")
    scene.collection.children.link(collection)
    def blender_xyz(p):
        return p[0],-p[2],p[1]
    for index,(name,m) in enumerate(PROJECT.items()):
        data=bpy.data.meshes.new(name)
        faces=[(m.i[k],m.i[k+2],m.i[k+1]) for k in range(0,len(m.i),3)]
        data.from_pydata(list(map(blender_xyz,m.v)),[],faces)
        if data.validate(verbose=False): raise ValueError("失效网格 "+name)
        data.update()
        colors=data.color_attributes.new(name="24_pigment",type='FLOAT_COLOR',domain='POINT')
        for i,c in enumerate(m.col):
            colors.data[i].color_srgb=c
        for tag,uvs in [("24_texture",m.uv),("24_kind_wind",m.extra)]:
            uv=data.uv_layers.new(name=tag)
            uv.data.foreach_set("uv",[v for loop in data.loops for v in uvs[loop.vertex_index]])
        data.polygons.foreach_set("use_smooth",[True]*len(data.polygons))
        data.normals_split_custom_set_from_vertices(list(map(blender_xyz,m.n)))
        data.materials.append(cloth)
        obj=bpy.data.objects.new(name,data)
        obj["题名"]=m.label
        obj["本地原点"]="重置位置即可在轴心编辑。Y 向上运行，母件 Z 向上。"
        obj.location=((index%6)*16,-(index//6)*16,0)
        collection.objects.link(obj)
    scene["工房"]="24_fanwood / 米制。第二套 UV 分别为材质族与风权重。原点间隔 16 m 仅为陈列。"
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"sources"/"24_workshop.blend"),compress=True,check_existing=False)
    print("已保存可编辑母件",bpy.app.version_string,len(collection.objects))

if __name__=="__main__":
    output()
    if "--24-blend" in sys.argv:
        in_blender()
