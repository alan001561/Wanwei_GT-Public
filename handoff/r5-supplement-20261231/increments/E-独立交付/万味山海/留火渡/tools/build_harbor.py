"""为留火渡烘出可复用的木作、八座船灶与九份菜。单位米，+Z 是摊前。"""
from pathlib import Path
from math import sin, cos, tau, pi, sqrt, exp, atan2
from array import array
import json, struct, random, collections
import numpy as np

OUT=Path(__file__).resolve().parents[1]/'jobs/01_assembly/project/voyage/liuhuo/market.glb'
ROOT=OUT.parent
recipes=json.loads((ROOT/'tales.json').read_text(encoding='utf8'))['cooks']
rng=random.Random(108)
X,Y,Z=(1.,0.,0.),(0.,1.,0.),(0.,0.,1.)
add=lambda p,q: (p[0]+q[0],p[1]+q[1],p[2]+q[2])
sub=lambda p,q: (p[0]-q[0],p[1]-q[1],p[2]-q[2])
scale=lambda p,k: (p[0]*k,p[1]*k,p[2]*k)
cross=lambda a,b: (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(v):return scale(v,1/max(1e-10,sqrt(sum(a*a for a in v))))
def pig(h,light=1.):
    if isinstance(h,str):h=tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))
    return tuple(min(1.,max(0.,v*light)) for v in h)
def shift(c,delta):return pig(c,rng.uniform(1-delta,1+delta))
WOOD='91533a'; WINE='913b27'; DEEP='482526'; EDGE='d7a961'; INK='24383b'; PEARL='fff0d0'; CELADON='59958b'; GOLD='d8a34e'; DARK='172e35';COAL='4f3930'
MATS={'Wood':(.67,.01),'Roof':(.48,.16),'Brass':(.39,.54),'Silk':(.77,.01),'Ceramic':(.27,.02),'Food':(.71,0.),'Paper':(.64,0.),'Coal':(.63,.06),'Water':(.18,.08)}
# 每个部件只有少数材质与一次性顶点色，木纹按世界米制叠加。
parts=collections.defaultdict(dict);name=''
def component(n):
    global name
    name=n

def surface(m):
    if m not in parts[name]:parts[name][m]=[[],[],[],[]]
    return parts[name][m]

def quad(a,b,c,d,h,m='Wood',flip=False):
    p,n,t,i=surface(m);k=len(p)
    if flip:b,d=d,b
    p.extend([a,b,c,d]);n.extend([norm(cross(sub(b,a),sub(d,a)))]*4);t.extend([pig(h)]*4)
    i.extend((k,k+1,k+2,k,k+2,k+3))

def cub(base,dims,h,m='Wood',a=0.,axes=None):
    v=axes or ((cos(a),0,-sin(a)),Y,(sin(a),0,cos(a)))
    for j in range(3):
        b,c=(j+1)%3,(j+2)%3;vx=scale(v[b],dims[b]/2);vy=scale(v[c],dims[c]/2)
        for s in (-1,1):
            mid=add(base,scale(v[j],dims[j]*s/2))
            col=pig(h,(1. if j==1 and s==1 else .81 if j!=1 else .49))
            quad(sub(sub(mid,vx),vy),add(sub(mid,vy),vx),add(add(mid,vx),vy),add(sub(mid,vx),vy),col,m,s<0)

def beam(a,b,w,h,m='Wood',aspect=1.):
    v=norm(sub(b,a));u=norm(cross(Y if abs(v[1])<.99 else Z,v));l=cross(v,u)
    cub(scale(add(a,b),.5),(w,w*aspect,sqrt(sum(x*x for x in sub(a,b)))),h,m,axes=(u,l,v))

def ring(rows,m='Ceramic',caps=True):
    p,n,t,i=surface(m);first=len(p);k=len(rows[0][0]);end=len(rows)-1
    for j,(pts,c) in enumerate(rows):
        for q in range(k):
            a=first+j*k+q;b=first+j*k+(q+1)%k
            p.append(pts[q]);t.append(pig(c if not callable(c) else c(q/k)))
            u=sub(pts[(q+1)%k],pts[(q-1)%k]);v=sub(rows[min(end,j+1)][0][q],rows[max(0,j-1)][0][q]);n.append(norm(cross(u,v)))
            if j!=end:i.extend([a,b,b+k,a,b+k,a+k])
    if caps:
        for j,s in [(0,-1),(end,1)]:
            pts,c=rows[j];ix=len(p);p.extend(pts);n.extend([scale(norm(cross(sub(pts[1],pts[0]),sub(pts[-1],pts[0]))),s)]*k);t.extend([pig(c if not callable(c) else c(0))]*k)
            for o in range(1,k-1):i.extend([ix,ix+o,ix+o+1] if s>0 else [ix,ix+o+1,ix+o])

def lathe(o,profile,h,m='Ceramic',k=20,ratio=1,axis=Y,ripple=None):
    v=norm(axis);u=norm(cross(v,Z if abs(v[2])<.96 else X));w=cross(v,u);rows=[]
    for j,(y,r,*color) in enumerate(profile):
        mid=add(o,scale(v,y));pts=[]
        for l in range(k):
            a=tau*l/k;f=r if not ripple else r*ripple(a,j)
            pts.append(add(mid,add(scale(u,f*cos(a)),scale(w,f*ratio*sin(a)))))
        rows.append((pts,color[0] if color else h))
    ring(rows,m)

def tube(a,b,r,h,m='Brass',k=9,r2=None):
    v=sub(b,a);lathe(a,[(0,r),(sqrt(sum(z*z for z in v)),r2 if r2 is not None else r)],h,m,k,axis=v)

def egg(o,r,h,m='Food',k=12,f=7):
    x,y,z=r if isinstance(r,tuple) else (r,r,r)
    lathe(o,[(y*sin(pi*j/f-pi/2),x*max(.009,cos(pi*j/f-pi/2)),pig(h,.65+.42*j/f)) for j in range(f+1)],h,m,k,z/x)

def path(pts,r,h,m='Brass',k=7):
    rows=[]
    for j,p in enumerate(pts):
        v=norm(sub(pts[min(j+1,len(pts)-1)],pts[max(0,j-1)]));u=norm(cross(v,Z if abs(v[2])<.96 else X)) if not j else norm(cross(w,v));w=cross(v,u)
        rows.append(([add(p,add(scale(u,r*cos(tau*l/k)),scale(w,r*sin(tau*l/k)))) for l in range(k)],h))
    ring(rows,m)

def pot(p,r=.21,h='3e6a66',lid=True):
    lathe(p,[(0,r*.63),(.1*r,.75*r),(.52*r,1.01*r),(1.13*r,r),(1.48*r,.768*r),(1.57*r,.72*r),(1.61*r,.79*r),(1.71*r,.798*r),(1.74*r,.69*r,'d5cf9d'),(1.42*r,.64*r,'221412')],h,'Ceramic',20)
    if lid:
        lathe(p,[(r*1.72,r*.81),(r*1.8,r*.88),(r*2,r*.51),(r*2.04,r*.21),(r*2.22,r*.16),(r*2.26,r*.21)],'9c5633','Wood')

def steamer(p,r,layers):
    x,y,z=p
    for j in range(layers):
        lathe((x,y+.133*j,z),[(0,.97*r),(.015,r,'9a5231'),(.039,r,'fada8b'),(.103,r,'dca85e'),(.116,r,'a4582a'),(.13,r,'f2cb7c'),(.135,r*.94,'8b4c2f')],'d69848','Wood',24)
    y+=.133*layers
    for i in range(-6,7):
        dx=i*r/7;w=sqrt(r*r-dx*dx)
        cub((x+dx,y,z),(r/7-.001,.02,w*1.89),shift('cd9756',.18))
    lathe((x,y,z),[(-.011,r),(.027,r),(.029,r*.94,'facd7a'),(.02,r*.93)],'bc7b37','Wood',24)
    path([(x-.096,y+.016,z),(x-.078,y+.064,z),(x+.07,y+.064,z),(x+.096,y+.016,z)],.013,'73412d','Wood')

def dish(i):
    component('Food%d'%i)
    soup=i in (0,5,6,8)
    h=.15 if soup else .052
    lathe((0,0,0),[(0,.109),(.012,.12),(.021,.12),(.031,.146),(h*.83,.213),(h,.222),(h+.007,.214,'b3975c'),(h+.003,.207,'f7f3e2'),(h*.77,.195,'fff3d9'),(.033,.106,'cddccc')],('205565','a44731','598a88')[i%3],'Ceramic',36)
    lathe((0,h*.766,0),[(-.003,.193),(0,.194)],('f5c365','c5a378','987f62','982818','ca5c2d','dcc791','995134','6f3823','ffc054')[i],'Water' if soup or i==3 else 'Food',32)
    if i in (0,4):
        for j in range(13 if i==0 else 10):
            a=j*2.09;ori=(.074*cos(a),h*.78+j*.003,.071*sin(a));r=.061+.024*sin(j+.6)
            pts=[add(ori,(r*cos(a+tau*t/18),.011*cos(3*t+j),r*sin(a+tau*t/18))) for t in range(20)]
            if i==0:path(pts,.0052,'fff5d4','Food',6)
            else:
                p=ori
                for t in range(7):
                    b=add(ori,((t-3)*.026,.012+.011*sin(t-3),.023*sin(t*1.33+j)))
                    if t:beam(p,b,.038*sin(t*pi/7),'ffdeb1','Food',.24)
                    p=b
    if i==1:
        for j in range(3):
            a=tau*j/3;ori=(.091*cos(a),h,.091*sin(a))
            lathe(ori,[(0,.043),(.02,.067),(.053,.073),(.075,.061),(.093,.032),(.102,.016),(.098,.009,'c5956e')], 'ffefd4','Food',54,ripple=lambda a,j:1+max(0,j-1)*.026*sin(16*a+j*.33))
    if i in (2,3):
        for j in range(3):
            for k in range(3):
                c='fff4cd' if i==2 else shift('ffad53',.23)
                cub(((j-1)*.082,h+.017+abs(cos(k+j))*.014,(k-1)*.086),(.074,.064,.068),c,'Food',sin(k*4+j)*.21)
        if i==2:
            for t in range(8):
                a=tau*t/8;egg((cos(a)*.049,.12,sin(a)*.049),(.015,.01,.014),'e1bd7a','Food',7,4)
    if i==5:
        for k in range(6):
            a=k*tau/6;egg((cos(a)*.115,.124+.004*sin(k),sin(a)*.115),.049,'fff8da')
        egg((0,.123,0),.05,'fff9dd')
    if i==6:
        for k in range(3):
            a=tau*k/3;o=(.098*cos(a),.124+.017*k,.094*sin(a))
            lathe(o,[(0,.074),(.022,.075),(.029,.069)],'fcc393','Food',26)
            for j in range(8):
                a=tau*j/8;egg(add(o,(.048*cos(a),.029,.048*sin(a))),(.011,.001,.011),'81391f','Food',8,4)
        for k in range(3):cub((.022*k,.139,-.02),(.06,.064,.05),'a45e38','Food',k*.7)
    if i==7:
        lathe((0,.041,0),[(0,.138),(.014,.151,'b35324'),(.083,.151),(.099,.145,'faaf41'),(.107,.131,'cb6622')],'d78032','Food',80,ripple=lambda a,j:1+.03*sin(a*16))
        for j in range(8):
            a=j*tau/8
            path([(.082*cos(a)+.031*cos(a+t*tau/14),.151,.082*sin(a)+.031*sin(a+t*tau/14)) for t in range(15)],.007,'ffb853','Food',6)
        egg((0,.148,0),(.032,.012,.032),'ffbf52')
    if i==8:
        egg((.009,.124,0),(.102,.021,.051),'fff0d5')
        egg((-.11,.125,0),(.047,.016,.061),'ffdfb0','Food',5,3)
        egg((.069,.143,.012),.009,'31272b')
    if i not in [1,2,7]:
        for k in range(22):
            a=k*2.41;r=.17*sqrt((k+1)/24)
            y=[.147,0,0,.111,.096,.16,.166,0,.131][i]
            cub((cos(a)*r,y,sin(a)*r),(.011,.008,.022),['388447','7c9c2d','b94822'][k%3],'Food',a)

def lantern(base,r,off=False):
    component(base)
    lathe((0,0,0),[(r*y,r*w) for y,w in [(-1.41,.56),(-1.32,.74),(-1.18,.88),(-.72,1),(0,1.083),(.72,1),(1.18,.88),(1.32,.74),(1.41,.56)]],'bc7050' if off else 'ff9e42','Paper',20)
    for y in [-1.46,1.46]:
        lathe((0,r*y,0),[(-.109*r,.719*r),(.082*r,.722*r),(.102*r,.694*r,'f2bc62')],'653626','Brass',18)
    for k in range(8):
        a=k*tau/8
        path([(r*w*cos(a),r*y,r*w*sin(a)) for y,w in [(-1.37,.68),(-1.19,.88),(-.75,1.01),(0,1.087),(.75,1.01),(1.19,.88),(1.37,.68)]],.009,'8c3922','Wood',4)
    lathe((0,0,0),[(-2.45*r,.16*r),(-1.95*r,.085*r),(-1.89*r,.135*r,'f8c768'),(-1.68*r,.076*r),(-1.52*r,.093*r)],'a3251a','Silk',10)

def deck():
    component('Pierveneer')
    # 中脊纵铺，船边横铺；每段独立错缝、铜钉、包角。
    for s in [-1,1]:
        for j in range(13):
            x=-24+j*4
            cub((x,-.52,6.3*s),(3.93,.94,5.92),'543129')
            cub((x,-.48,9.22*s),(3.97,.16,.19),'c16730')
            cub((x,-.84,9.21*s),(3.97,.077,.16),'b3854d')
            for zz in [3.62,8.93]:
                tube((x,-1.96,s*zz),(x,-.01,s*zz),.174,'533325','Wood',9)
        for j in range(95):
            x=-26.32+j*.56
            cub((x,-.074,s*6.115),(.556,.145,6.33),shift('a67550',.24))
            for d in [3.15,8.94]:
                tube((x,-.004,d*s),(x,.006,d*s),.032,'714729','Brass',6)
        for z in [2.9,9.22]:
            cub((0,-.063,z*s),(53.32,.164,.128),'714332')
        for j in range(16):
            x=-26.08+j*3.47
            cub((x,.502,s*8.98),(.19,1.03,.19),'713222')
            cub((x,1.02,s*8.98),(.216,.044,.216),'c69852','Brass')
        for y in (.285,.87): cub((0,y,s*8.98),(52.5,.122,.105),'8f4831')
        for zz in range(-4,5):
            cub((s*26.24,.49,2.193*zz),(.22,1.047,.22),'6b362c')
            cub((s*26.24,1.031,2.193*zz),(.248,.063,.248),EDGE,'Brass')
        for y in (.27,.9):cub((s*26.24,y,0),(.13,.118,17.98),'96442e')
        cub((s*26.22,-.31,0),(.6,.59,18.52),'462e21')
    for j in range(14):
        z=(j-6.5)*.41
        for k in range(10):
            x=(k-4.5)*5.322
            cub((x,-.073,z),(5.313,.146,.406),shift('aa7850',.26))
    for x in range(-24,25,4):
        cub((x,-.27,0),(.28,.34,18.64),'582d25')
    for s in (-1,1):
        for z in [-2.62,2.62]:
            for n in range(5):
                x=s*(n*4.8+2.2)
                cub((x,.005,z),(4.47,.01,.022),EDGE,'Brass')
                cub((x+s*2.37,.012,z),(.112,.018,.112),EDGE,'Brass',pi/4)
    for x in (-23.6,-14.76,-5.,4.85,15.01,24.5):
        for s in [-1,1]:
            z=9.309*s
            lathe((x,-1.06,z),[(0,.163),(1.44,.163),(1.479,.169),(1.51,.152)],'543b2f','Wood',10)
            for j in range(5):
                tube((x,.117+.037*j,z),(x,.154+.037*j,z),.191,'b2814a','Silk',12)
    for s in [-1,1]:
        cub((-25.8,1.39,s*5.24),(.15,2.83,.14),'773425')
        cub((-25.8,2.486,s*2.98),(.146,.149,4.69),'7d3526')
        cub((-25.52,2.4,s*1.66),(.224,.462,2.12),'22454b')
        for y in [2.184,2.61]:cub((-25.41,y,s*1.66),(.035,.027,2.146),EDGE,'Brass')
    cub((-25.8,2.75,0),(.192,.159,11.26),'9d5231')
    for j in range(14):
        z=(j-6.5)*.718
        tube((-25.8,.85,z),(-25.8,2.75,z),.018,'db8d45','Wood',6)
    # 两侧把舢板的翘首和收束的弦材接回竖桩。
    for x in [13.25,3.45,-6.35,-16.15]:
        for s in [-1,1]:
            for j in range(14):
                def rim(k,h):
                    t=k/14*2-1
                    return (x+4.76*t,h+.51*abs(t)**4,s*(9.20+.72*(1-t*t)))
                for y,c in [(-1.22,'372e26'),(-.66,'752e21'),(-.32,'73472d')]:
                    h=.56 if y<-.9 else .34
                    quad(rim(j,y),rim(j+1,y),rim(j+1,y+h),rim(j,y+h),c,flip=s<0)
                beam(rim(j,.01),rim(j+1,.01),.093,'d29a48','Brass')

def gate():
    component('Gate')
    for s in [-1,1]:
        for x in [-.55,.55]:
            z=s*2.84
            tube((x,0,z),(x,4.31,z),.128,'943524','Wood',14)
            lathe((x,.0,z),[(0,.288),(.108,.291),(.267,.214),(.342,.181),(.408,.167)],'456062','Roof',14)
            for y in [.49,3.18,3.92]:tube((x,y,z),(x,y+.12,z),.142,EDGE,'Brass')
            beam((x,2.842,z),(x,3.79,z-s*.93),.145,'673521')
        for y,r in [(3.94,1.62),(4.14,2.),(4.31,2.54)]:
            cub((0,y,2.84*s),(r,.189,.27),'9a4029')
    for x in (-.55,.55):
        cub((x,3.79,0),(.235,.27,7.62),'773827')
        cub((x,4.18,0),(.229,.18,8.01),EDGE)
        cub((x,4.35,0),(.22,.174,8.31),'763825')
        cub((x,3.898,0),(.31,.797,2.972),'25494a')
        for y in (3.51,4.267):cub((x,y,0),(.333,.049,3.051),EDGE,'Brass')
        for z in (-1.479,1.479):cub((x,3.87,z),(.337,.739,.044),EDGE,'Brass')
    def wing(x,z):return (x,5.62-1.011*abs(x)**.623+.47*(abs(z)/4.47)**4+.13*abs(x)*(abs(z)/4.47)**3,z)
    for s in (-1,1):
        for j in range(-21,21):
            z=j*.209
            for k in range(6):
                u=1.34*k/6*s;v=1.34*(k+1)/6*s
                quad(wing(u,z),wing(u,z+.21),wing(v,z+.21),wing(v,z),shift('305156',.13),'Roof',s<0)
            path([wing(1.34*k/6*s,z) for k in range(7)],.062,'386368','Roof',7)
            tube(wing(1.31*s,z),wing(1.396*s,z),.089,'bd8e51','Brass',9)
        path([wing(1.31*s,j*.209) for j in range(-21,22)],.106,'32575a','Roof',9)
        for x in [-.55,.55]:
            tube((x,3.731,1.953*s),(x,3.22,1.953*s),.018,'66381e','Wood')
    path([add(wing(0,j*.213),(0,.02,0)) for j in range(-21,22)],.114,'23484c','Roof',10)
    for s in [-1,1]:
        path([(0,5.81,s*3.7),(0,5.97,s*4.28),(0,6.32,s*4.67),(0,6.61,s*4.74)],.101,EDGE,'Brass',9)

def stall(i):
    component('Store%d'%i)
    h=recipes[i]['color'];rice='eadbb8'
    # 对话时窗台在屏幕下沿，器具全部避开脸部。
    for s in [-1,1]:
        for z in [-1.32,1.31]:
            cub((s*2.241,1.384,z),(.133,2.76,.133),'723528')
            for y in (.23,2.15,2.55):cub((s*2.241,y,z),(.144,.087,.144),EDGE,'Brass')
            beam((s*2.241,2.071,z),(s*1.812,2.552,z),.095,'6f3321')
        for y in (.37,.79):cub((s*2.24,y,-.18),(.095,.121,2.37),WOOD)
        for y in (.88,1.74,2.51):cub((0,y,-1.315),(4.515,.111,.136),'6d3528')
    for k in range(11):
        x=(k-5)*.398
        cub((x,1.249,-1.39),(.393,2.46,.074),shift('875039',.24))
        if k%2==0:
            cub((x,1.372,-1.296),(.295,1.84,.038),h,'Silk')
            cub((x,1.172,-1.257),(.175,.175,.024),EDGE,'Brass',axes=((.707,.707,0),(-.707,.707,0),Z))
    for s in [-1,1]:
        cub((s*2.24,2.98,-1.33),(.134,.91,.134),'663422')
        beam((s*2.28,3.48,-1.82),(s*2.28,2.82,1.73),.097,'764324')
        beam((s*2.24,2.21,-1.31),(s*2.24,3.08,-.388),.09,'5a2921')
    cub((0,3.244,-1.261),(4.82,.194,.134),h)
    cub((0,2.934,-1.401),(4.53,.652,.071),h,'Silk')
    for j in range(14):
        z=-1.257; x=(j-6.5)*.307
        cub((x,2.928,z),(.044,.684,.085),'8e5031')
    for z in (-1.39,1.47):
        cub((0,2.631,z),(5.09,.139,.18),WOOD)
    # 起伏布棚、拼色垂檐与包边。
    def awn(u,t):return (u*2.618,3.04+.56*cos(t*pi/2)-.21*t-.047*sin(6*tau*u)-.22*(1-u*u),-1.92+3.71*t)
    for k in range(48):
        a=k/24-1;b=(k+1)/24-1
        c=rice if k%12 in (0,11) else h
        for j in range(5):quad(awn(a,j/5),awn(a,(j+1)/5),awn(b,(j+1)/5),awn(b,j/5),c,'Silk')
        da=.311+.08*sin(pi*(k%8)/8);db=.311+.08*sin(pi*((k+1)%8)/8)
        qa=awn(a,1);qb=awn(b,1)
        end1=add(qa,(0,-da,.042));end2=add(qb,(0,-db,.042))
        quad(end1,end2,qb,qa,c,'Silk');beam(end1,end2,.021,EDGE,'Brass')
    # 铜压边木案与立面帘。
    for s in [-1,1]:
        for z in (.721,1.267):cub((s*2.031,.447,z),(.117,.887,.106),'452523')
    for j in range(4):
        cub((0,.778+j*.016,1.004), (4.53,.031,.789),('5c3726','bb7044','673829','bd885b')[j])
    for j in range(8):
        x=(j-3.5)*.548
        cub((x,.442,1.318),(.539,.639,.034),pig(h,.68+.27*cos(j)),'Silk')
        cub((x,.219,1.341),(.532,.015,.006),EDGE,'Brass')
    for j in (-1,1):
        cub((j*1.731,.473,1.357),(.223,.223,.023),'ddac5d','Brass',axes=((.707,.707,0),(-.707,.707,0),Z))
    # 手书横匾。
    cub((0,2.578,1.867),(1.87,.493,.102),'20343b')
    for y in (2.356,2.797):cub((0,y,1.93),(1.902,.022,.027),EDGE,'Brass')
    for s in (-1,1):
        cub((s*.902,2.585,1.93),(.021,.479,.026),EDGE,'Brass')
        tube((s*1.752,2.58,1.376),(s*1.752,2.081,1.376),.015,'5a2e1e','Wood')
    # 各船的灶具。右手边留空给出餐，左手边让蒸汽引路。
    x=-1.436;y=.852;z=1.046
    if i in (0,3,4,5,6,8):
        lathe((x,y,z),[(0,.236),(.034,.274),(.19,.221),(.228,.27),(.26,.26)],'47352e','Coal',24)
        for k in range(6):
            a=tau*k/6
            egg((x+.238*sin(a),y+.127,z+.238*cos(a)),(.037,.055,.037),'f37625','Paper',7,4)
        if i==6:pot((x,y+.26,z),.29,'403435')
        else:
            lathe((x,y+.253,z),[(0,.125),(.079,.239),(.203,.324),(.228,.331,'d1a069'),(.24,.315),(.195,.303),(.123,.22)],'354247','Coal',28)
            lathe((x,y+.449,z),[(0,.297),(.004,.299)],['eba345','c38231','dcab46','b6381e','d49142','478480','8c3121','ec9d46','eaac5f'][i],'Water',22)
            for s in (-1,1):path([(x+s*.265,y+.42,z-.084),(x+s*.396,y+.484,z-.073),(x+s*.391,y+.471,z+.072),(x+s*.28,y+.424,z+.084)],.019,'956646')
            for k in range(19):
                a=tau*k/19
                r=.22*abs(cos(k*6.72));pos=(x+cos(a)*r,y+.451,z+sin(a)*r)
                if i==3:cub(pos,(.07,.056,.072),shift('e58c49',.29),'Food',a)
                elif i==5:egg(pos,.039,'fff2dc','Food',8,5)
                else:cub(pos,(.021,.014,.052),('68b841','fff6d8','a5321f')[k%3],'Food',a)
    elif i==1:steamer((x,y,z),.322,5);steamer((x+.584,y,z),.21,2)
    else:
        for j in range(5):
            cub((x,y+.067+j*.116,z),(.681,.108,.533),shift('b3773e',.3),'Wood',.11*j)
            cub((x,y+.068+j*.116,z+.284),(.243,.031,.068),EDGE,'Brass')
        lathe((x,y+.628,z),[(0,.176),(.031,.2),(.037,.196),(.04,.119)],'efcf82','Wood',8)
    for j in range(3):
        k=(i+j)%3
        pot((.929+.473*j,y,.992),[.169,.193,.14][k],['598586','6a3928','ac4c2e'][k],k!=2)
        if k==2:
            for a in range(6):
                tube((.929+.473*j+.021*(a-2),y+.18,.997),(.929+.473*j+.056*(a-2),y+.584+.025*cos(a),1.039),.011,'dfa455','Wood',7)
    cub((.106,y+.021,1.051),(1.16,.04,.524),'4b3023')
    for j in range(2):
        beam((.509+.032*j,y+.046,.823),(.433+.031*j,y+.046,1.235),.013,'e3ad60','Wood')
    for s in (-1,1):
        x=s*1.514
        for j in (0,1):pot((x+.385*j,.012,-.874),.304 if not j else .201, '527c7c' if s==-1 else '643c2d')
        cub((s*1.24,1.49,-1.052),(1.582,.081,.38),'9d6032')
        for j in range(4):
            pot((s*(.69+j*.352),1.54,-1.041),.103+.028*(j%3),['a84f31','a78f76','306563','d6b065'][j])
    if i in (3,8):
        for j in range(5):
            tube((1.26+.17*j,3.33,-.62),(1.26+.17*j,1.77,-.62),.012,'deb075','Silk',6)
            for k in range(9):
                x=1.26+.17*j+.056*sin(k*3.32);z=-.62+.03*cos(j);y=2.56-.078*k-.16*abs(sin(j))
                path([(x,y,z),(x+.07*cos(j),y-.08,z+.021),(x+.08*cos(j),y-.137,z+.043)],.032,shift('cb3018',.23),'Food',6)
                tube((x,y,z),(x-.021,y+.04,z),.016,'687234','Food',6)

def tables():
    component('Banquet')
    for j in range(5):
        cub(((j-2)*.319,.802,0),(.318,.089,5.538),shift('a15f36',.28))
    for s in (-1,1):
        for t in (-1,1):
            cub((s*.656,.402,t*2.464),(.135,.805,.135),'642e1f')
            cub((s*.658,.183,t*2.464),(.144,.082,.144),EDGE,'Brass')
        cub((s*.7,.706,0),(.124,.14,5.26),'612428')
        cub((s*1.284,.45,0),(.445,.11,4.956),'9c5b30')
        for k in [-2,0,2]:
            cub((s*1.284,.209,k),(.31,.422,.146),'73452a')
    cub((0,.855,0),(.336,.012,5.539),'b43823','Silk')
    for s in [-1,1]:
        for j in range(8):
            z=(j-3.5)*.664
            if j%2==0:pot((0,.861,z),.116, '688874')
            lathe((s*.614,.851,z),[(0,.042),(.055,.068),(.064,.061,'e2bb7f'),(.05,.054)],'245367','Ceramic',15)
            for k in range(2):
                tube((s*.42,.857,z+.218+.028*k),(s*.75,.862,z+.25+.028*k),.009,'f4bc81','Wood',6)

def flags():
    component('String')
    path([(0,3.39+.94*((j-20)/20)**2,8.46*(j-20)/20) for j in range(41)],.018,'543927','Wood',6)
    for k in [-1,1]:
        tube((0,0,8.46*k),(0,4.61,8.46*k),.092,'813a22','Wood',11)
        egg((0,4.632,8.46*k),.118,EDGE,'Brass')
    for s in (-1,1):
        for q in range(4):
            z=(1.1+q*1.42)*s;y=3.39+.94*(z/8.46)**2
            tube((0,y,z),(0,y-.24,z),.013,'4f341e','Wood',5)


def ferry():
    # 小渡。原点在甲板面，正 Z 为船首，舱窗面向两舷。
    component('Ferry')
    def edge(k,x,y):
        t=k/32*2-1
        w=2.41*(1-.26*abs(t)**3-.49*abs(t)**7)
        return (w*x,y+.44*max(0.,(abs(t)-.72)/.28)**2,6.85*t)
    for k in range(32):
        def line(a,b,x,y,c,width,m='Wood'):
            beam(edge(a,x,y),edge(b,x,y),width,c,m)
        quad(edge(k,-1,0),edge(k+1,-1,0),edge(k+1,1,0),edge(k,1,0),shift('b47b42',.12))
        beam(edge(k,-1,.003),edge(k,1,.003),.012,'462b25')
        for s in [-1,1]:
            for a,b,x,y,c in [(1,1,0,-.19,'752e2a'),(1,.96,-.19,-.48,'823f2b'),(.96,.79,-.48,-1.07,'432829'),(.79,.48,-1.07,-1.39,'232832')]:
                quad(edge(k,s*a,x),edge(k+1,s*a,x),edge(k+1,s*b,y),edge(k,s*b,y),shift(c,.08),flip=s<0)
            line(k,k+1,s,.09,'7c3322',.147)
            line(k,k+1,s,.181,'e6b55f',.065,'Brass')
            line(k,k+1,s,-.32,'d4a360',.047)
            if k%4==0:beam(edge(k,s,.06),edge(k,s,.52),.095,WOOD)
            line(k,k+1,s,.49,'8b3a21',.072)
    for k in (0,32):
        quad(edge(k,-1,0),edge(k,1,0),edge(k,.75,-1.18),edge(k,-.75,-1.18),'6c3827',flip=k==32)
        beam(edge(k,-1,.131),edge(k,1,.131),.167,'b77837')
    for z in [-5.04,-2.45,3.84]:
        for s in [-1,1]:
            tube((1.94*s,0,z),(1.94*s,2.6,z),.076,'902f23','Wood',12)
            for y in [.11,.57,2.24]:
                tube((1.94*s,y,z),(1.94*s,y+.11,z),.089,EDGE,'Brass',12)
            beam((s*1.94,1.76,z),(s*1.25,2.41,z),.086,'923721')
        cub((0,2.45,z),(4.52,.147,.142),'783928')
        cub((0,2.53,z),(4.61,.038,.182),GOLD,'Brass')
    for s in [-1,1]:
        cub((s*1.94,2.414,-.521),(.123,.127,9.27),WOOD)
        cub((s*1.94,.413,-3.74),(.128,.825,2.611),'643229')
        cub((s*1.94,.839,-3.74),(.173,.067,2.677),'da9a51')
        cub((s*1.94,2.165,-3.74),(.118,.064,2.660),EDGE)
        for k in range(11):
            cub((s*1.94,2.291,-4.94+k*.237),(.086,.239,.047),'9d5131')
        for k in range(5):
            z=-4.806+k*.465
            cub((s*2.01,.462,z),(.046,.256,.251),'ae6339')
            cub((s*2.037,.466,z),(.022,.181,.181),EDGE,'Brass')
        cub((s*1.94,2.293,.697),(.03,.265,6.03),'b43228','Silk')
        cub((s*1.94,2.171,.697),(.038,.025,6.02),'ecc970','Silk')
    # 篷顶弧形竹肋，压边绳跨过麻布，窗棂边留一张红色船票。
    for j in range(20):
        def roof(k,z):
            x=(k/10-1)*2.281
            return (x,3.225-.136*x*x,z)
        for z0,z1,c in [(-5.42,-5.25,'cb7831'),(-5.25,4.11,'275e64'),(4.11,4.31,'c1713d')]:
            quad(roof(j,z0),roof(j,z1),roof(j+1,z1),roof(j+1,z0),shift(c,.056),'Roof')
        for z in [-5.42,-5.03,-3.788,-2.45,-.838,.72,2.32,3.84,4.31]:
            beam(roof(j,z),roof(j+1,z),.063,'efbc72' if z in [-5.42,4.31] else '985432')
    for i in range(11):
        cub(((i-5)*.342,1.106,-5.061),(.338,2.23,.084),shift('584133',.25))
    cub((0,1.528,-5.),(3.725,.097,.072),'c38955')
    cub((2.031,1.385,-2.45),(.027,.549,.186),'c93c29','Silk')
    cub((2.046,1.386,-2.45),(.009,.482,.134),'f4b765','Silk')
    cub((2.055,1.386,-2.45),(.011,.462,.114),'c84028','Silk')
    for j in (1.,-1.):
        tube((j*1.623,.0,4.68),(j*1.623,.895,4.68),.119,'572e26','Wood',14)
        for k in range(4):tube((j*1.623,.454+k*.056,4.68),(j*1.623,.503+k*.056,4.68),.152,'c99658','Silk',16)
        tube((j*1.621,2.45,3.84),(j*1.621,2.17,3.84),.015,'dc9c41','Silk',6)
        for q in range(3):pot((j*(1.16-q*.44),.012,4.49),.182,['8d3827','448076','653327'][q])
    for k in range(2):
        cub((0,.253,5.27+k*.51),(2.57-.27*k,.421,.48),shift('713226',.15))
        cub((0,.48,5.27+k*.51),(2.63-.27*k,.067,.48),EDGE)
    component('FerryBenches')
    for s in [-1,1]:
        cub((s*1.27,.435,.617),(.461,.098,5.33),'b67132')
        for j in (-1,0,1):cub((s*1.27,.221,.61+2.337*j),(.331,.432,.193),'863528')
        cub((s*1.27,.508,.64),(.419,.043,4.87),'974230','Silk')


def street_tables():
    component('Tray')
    for x in [-.324,.324]:
        for z in [-.19,.19]:
            cub((x,.397,z),(.067,.793,.067),'633925')
            cub((x,.121,z),(.072,.057,.072),EDGE,'Brass')
    cub((0,.78,0),(.885,.132,.566),'703222')
    cub((0,.862,0),(.954,.055,.642),'b97639')
    for z in [-.294,.294]:cub((0,.9,z),(.92,.054,.023),EDGE,'Brass')
    cub((.295,.892,0),(.132,.01,.56),'255455','Silk')
    for x in [.275,.317]:tube((x,.913,-.189),(x+.014,.913,.208),.008,EDGE,'Wood',6)
    component('Sideboard')
    for x in (-2.19,0.,2.19):
        for z in [-.241,.241]:
            cub((x,.45,z),(.122,.898,.121),'713424')
            cub((x,.15,z),(.129,.075,.131),EDGE,'Brass')
    for z in [-.276,.276]:
        cub((0,.737,z),(4.84,.196,.065),'642624')
        cub((0,.752,z),(4.842,.018,.069),EDGE,'Brass')
    cub((0,.865,0),(4.785,.071,.782),'99572e')
    for k in range(7):
        x=(k-3)*.655
        cub((x,.91,0),(.556,.019,.583),['316565','a14a2d'][k%2],'Silk')
        cub((x,.928,.256),(.506,.012,.014),EDGE,'Silk')
        for z in [-.391,.391]:cub((x,.717,z),(.486,.175,.036),'20464d')

def street_food(i):
    component('Taste%d'%i)
    soup=i in (8,10)
    h=.143 if soup else .044
    # 每人一只带釉小碟。
    lathe((0,0,0),[(0,.09),(.015,.102),(.018,.142),(h*.92,.22),(h+.01,.214,'e4a854'),(h+.013,.208,'fff4d9'),(h-.006,.192,'ffefcc'),(.023,.127,'f7e2bd')],['385876','2e756f','a6442e'][i%3],'Ceramic',26)
    if soup:lathe((0,.096,0),[(0,.181),(.006,.186)],'e9ce9d' if i==8 else 'ecb762','Water',28)
    if i==0:
        for k in range(3):
            for s in [-1,1]:
                a=pi*.083*k
                x=.012+.078*(k-1)+.023*s
                path([(x+.032*sin(a+j*.51),.073+k*.01+.014*sin(.27*j),-.183+j*.019) for j in range(20)],.029,['efab46','cb721e','f1ac47'][k],'Food',9)
                for m in range(18):
                    z=-.164+m*.019
                    egg((x+.026*sin(a+m*.51),.1+k*.01+.016*sin(.27*m),z),(.015,.006,.009),shift('e49536',.33),'Food',6,3)
    elif i==1:
        for k in range(2):
            x=(k-.5)*.157
            egg((x,.109,0),(.081,.081,.165),'95412e')
            for j in range(10):egg((x+.015*sin(j),.177-.002*(j-4.5)**2,.022*(j-4.5)),(.037,.028,.034),'ed8f2e' if j%3 else 'ffc745','Food',8,4)
    elif i==2:
        for k in range(2):
            y=.028+.061*k
            lathe((0,y,0),[(0,.166),(.023,.181,'b86523'),(.053,.168,'fcdc93'),(.063,.135),(.066,.11,'dc984a')],'ffca77','Food',32)
            for j in range(39):
                a=2.399*j;r=.15*sqrt((j+1)/40)
                egg((r*cos(a),y+.065,r*sin(a)),(.013,.005,.008),shift('b26429',.46),'Food',6,3)
    elif i==3:
        for j in [-1,1]:
            x=j*.084
            a=(x-.094,.048,.094);b=(x+.092,.049,.102);c=(x,.051,-.138);d=(x-.031,.24,.02)
            for p,q,r,hue in [(a,b,d,'3f7340'),(b,c,d,'4c692d'),(c,a,d,'769642'),(a,b,c,'314e32')]:
                for n in range(6):
                    def sl(u,v,t):return add(scale(u,1-t),scale(v,t))
                    t=n/6.;k=(n+1)/6.
                    quad(sl(p,r,t),sl(q,r,t),sl(q,r,k),sl(p,r,k),shift(hue,.23),'Silk')
            path([(x-.085,.065,.051),(x-.063,.128,.061),(x+.038,.138,.066),(x+.057,.079,-.067),(x,.048,-.133)],.007,'efc666','Silk')
            path([(x,.045,.106),(x-.014,.181,.064),(x-.031,.243,.019),(x-.018,.143,-.075),(x,.043,-.131)],.008,'d6a152','Silk')
    elif i in [4,5,7]:
        for k in range(3):
            a=tau*k/3;mid=(.094*cos(a),.036,.094*sin(a))
            if i==4:
                lathe(mid,[(0,.078),(.054,.078),(.066,.072)],'c7cc74','Food',28,ripple=lambda a,j:1+.069*sin(a*12))
                for m in range(6):
                    v=tau*m/6
                    egg(add(mid,(.035*cos(v),.066,.035*sin(v))),(.017,.005,.017),'e6e192','Food',7,3)
                egg(add(mid,(0,.071,0)),.011,'797b3a')
            elif i==5:
                for m in range(5):
                    v=tau*m/5
                    o=add(mid,(.044*cos(v),.031,.044*sin(v)))
                    egg(o,(.041,.033,.041),'faaf98','Food',9,5)
                    egg(add(o,(0,.028,0)),(.022,.009,.022),'f5c5ad','Food',6,3)
                egg(add(mid,(0,.065,0)),.021,'ffa537')
            else:
                cub(add(mid,(0,.04,0)),(.131,.073,.129),'ffeeac','Food',a)
                cub(add(mid,(0,.04,0)),(.133,.012,.131),'bb8041','Food',a)
                for q in range(18):
                    cub(add(mid,(rng.uniform(-.045,.045),.08,rng.uniform(-.045,.045))),(.014,.005,.016),shift('ff921e',.4),'Food',q)
    elif i==6:
        for j in range(5):
            x=.066*(j-2)
            cub((x,.074,0),(.057,.076,.213),shift('eca545',.28),'Food')
            for q in range(8):egg((x+rng.uniform(-.021,.021),.114,.025*(q-3.5)),.006,'ffe792','Food',5,3)
        for k in range(3):
            path([(-.16+j*.017,.119,.026*sin(j*.71)+.063*(k-1)) for j in range(20)],.008,'753019','Food',6)
    elif i==8:
        for j in range(6):
            a=tau*j/6;egg((.117*cos(a),.121,.117*sin(a)),.053,'fff7ea')
        egg((0,.123,0),.061,'fff5dd');egg((0,.177,0),(.038,.012,.038),'332223')
    elif i==9:
        for k in range(6):
            a=tau*k/6;center=(.122*cos(a),.071,.122*sin(a))
            egg(center,(.052,.039,.068),shift('972d21',.28),'Food',11,5)
            for j in range(3):egg(add(center,(.011*sin(j),.037,.023*(j-1))),(.026,.016,.017),'d49651','Food',7,4)
    elif i==10:
        for k in range(6):
            a=tau*k/6;center=(.093*cos(a),.111,.093*sin(a))
            cub(center,(.079,.083,.073),shift('ffe9ae',.17),'Food',a)
            egg((.127*sin(a+.39),.149,.135*cos(a+.39)),(.01,.006,.021),'dc4931','Food',7,4)
        egg((0,.132,0),(.043,.03,.047),'c37528')
    elif i in (11,13):
        for j in [-1,1]:
            x=.064*j
            tube((x,.077,-.179),(x,.083,.237),.006,'c07932','Wood',7)
            for k in range(3):
                z=-.115+.104*k
                egg((x,.086,z),.055,('bd271a' if i==13 else ['f6e6cb','adc956','678338'][k]),'Food' if i==11 else 'Ceramic',13,8)
                if i==13:
                    egg((x+.013,.134,z+.007),.011,'f8b575','Ceramic',6,4)
                    egg((x+.028,.125,z+.012),.006,'ffe1c2','Ceramic',5,3)
    elif i==12:
        for k in range(4):
            a=tau*k/4;mid=(.095*cos(a),.036+.023*k,.095*sin(a))
            lathe(mid,[(0,.09),(.036,.094),(.039,.089,'eda073')],'b25836','Food',21)
            for j in range(8):
                p=tau*j/8;o=add(mid,(.06*cos(p),.04,.06*sin(p)))
                egg(o,(.014,.003,.014),'ffddb1','Food',7,4)
                if j%3==0:egg(add(o,(.023,.003,0)),.007,'ffb516','Food',6,3)

def cook_props():
    # 支线演出都取自同一组计量单位，食器底面为零。未拿起的器物也会留在摊上。
    for name,base,rim,inside,r,h in [('RiceChina','7ca797','f1d07e','ebe7d1',.168,.121),('BlueRim','f9eac7','296181','e9e3c8',.164,.11),('TeaCup','28343e','bc7952','472319',.108,.06)]:
        component(name)
        lathe((0,0,0),[(0,.42*r),(.012,.47*r),(.019,.41*r),(.47*h,.79*r),(.82*h,.967*r),(h-.006,r,rim),(h,r*.982,rim),(h,r*.94,rim),(.68*h,.82*r,inside),(.3*h,.49*r,inside)],base,'Ceramic',44)
        if name=='RiceChina':
            for j in range(22):
                a=2.399*j;r=.049+.027*sin(4.8*j);p=(.062*cos(a),.095+.002*j,.053*sin(a))
                path([add(p,(r*cos(a+tau*t/23),.012*sin(.77*t+j),r*sin(a+tau*t/23))) for t in range(24)],.0052,('fff6dd','fffff1','f4e7c8')[j%3],'Food',7)
        if name=='TeaCup':
            lathe((0,.051,0),[(0,.089),(.002,.091)],'481d13','Water',32)
            for j in range(4):
                a=tau*j/4;egg((.049*cos(a),.054,.051*sin(a)),(.011,.002,.004),'dda767','Food',9,5)
    component('RiceBridge')
    # 用色带挑出汤面，蒸汽只从小灶升起。
    lathe((0,0,0),[(0,.095),(.008,.104),(.024,.105),(.044,.134),(.129,.192),(.144,.194,'e2b968'),(.15,.187,'e9c486'),(.142,.182,'fff8df'),(.044,.119,'fff6df'),(.04,.081,'ecd6a4')],'205764','Ceramic',48)
    lathe((0,.118,0),[(0,.166),(.004,.168)],'efa23c','Water',46)
    for j in range(19):
        a=tau*j/19;r=.13+.018*sin(j*2.45)
        cub((cos(a)*r,.127,sin(a)*r),(.026,.012,.047),['619142','fff4cc','ba4730','4b9843'][j%4],'Food',a)
    component('ServingNoodles')
    for j in range(14):
        a=j*2.41;r=.061+.014*cos(j*2.43)
        path([(.052*cos(a)+r*cos(a+tau*t/23),.119+.0021*j+.011*sin(.88*t+j),.061*sin(a)+r*sin(a+tau*t/23)) for t in range(25)],.00483,'fff6d9','Food',7)
    component('CrossedPair')
    for s in [-1,1]:
        a=(.021*s,.014,-.195);b=(.011*s,.031,.161)
        tube(a,b,.0075,'c67539','Wood',10,.0046)
        tube(a,add(a,scale(sub(b,a),.24)),.0081,'a22723','Silk',9)
        for i in (.075,.094,.18):tube(add(a,scale(sub(b,a),i)),add(a,scale(sub(b,a),i+.014)),.00845,'ecbd62','Brass',9)
    tube((-.046,.007,.108),(.046,.007,.108),.014,'4f908b','Ceramic',14)
    component('Boiler')
    lathe((0,0,0),[(0,.14),(.04,.168),(.085,.207),(.154,.227),(.168,.231,'bf8b5a'),(.177,.216,'fac383'),(.121,.204),(.069,.176)],'2c353b','Coal',48)
    lathe((0,.137,0),[(0,.207),(.006,.208)],'df983c','Water',48)
    for a in [-1.,1.]:path([(a*.201,.123,-.054),(a*.265,.141,-.076),(a*.288,.158,.052),(a*.213,.127,.05)],.017,'a56a3e','Wood',12)
    for i in range(11):
        a=i*2.49;x,z=.126*cos(a),.094*sin(a)
        for j in range(6):
            beam((x+(j-3)*.021,.141+.013*sin(j*.66),z+.009*sin(j)),(x+(j-2)*.021,.141+.013*sin((j+1)*.66),z+.009*sin(j+1)),.033*sin(pi*(j+.5)/6),'f8d699','Food',.13)
    component('Leaf')
    # 柳叶状面片，薄边，厚脊。放入水中时按实际的飞行进度收起。
    for j in range(14):
        def pt(k,l):
            u=k/14;return ((u-.5)*.184,.011*sin(u*pi)+.013*cos(.57*k)+.005*(1-abs(l)),l*.026*pow(max(0.,sin(pi*u)),.68)+.008*sin(tau*u))
        for l in [-1,0]:
            quad(pt(j,l),pt(j,l+1),pt(j+1,l+1),pt(j+1,l),'ffefbd','Silk')
    component('Pearl');egg((0,0,0),(.036,.037,.036),'fff7dc','Food',23,13)
    component('Bubble');egg((0,0,0),(.009,.012,.009),'fff6ca','Water',9,6)
    component('Ringlet');path([(.096*cos(tau*i/36),0,.096*sin(tau*i/36)) for i in range(37)],.0039,'ffedbd','Water',6)
    component('Pepper')
    for j in range(14):
        a=j*2.42;r=.086*sqrt(j/14);egg((r*cos(a),-.047*sin(j),r*sin(a)),.0075 if j%2 else .0052,('842810','b22f11','632b12')[j%3],'Food',8,5)
    for title,petals in [('ButterStamp',4),('MoonStamp',8)]:
        component(title);n=4 if petals==4 else 36
        lathe((0,0,0),[(0,.149),(.012,.159),(.064,.159,'874325'),(.071,.156,'dfa256'),(.072,.139,'efb45e'),(.066,.133,'813d20'),(.021,.13,'532a1b')],'904929','Wood',n)
        for k in range(petals):
            a=tau*k/petals
            path([((.071+.046*cos(tau*t/19))*cos(a)-.018*sin(tau*t/19)*sin(a),.96*.025,(.071+.046*cos(tau*t/19))*sin(a)+.018*sin(tau*t/19)*cos(a)) for t in range(20)],.0058,'db9853','Wood',6)
        egg((0,.025,0),(.023,.008,.023),'cc864d','Wood',11,7)
        if petals==4:egg((.129,.064,0),(.024,.017,.019),'3795aa','Ceramic',10,6)
        else:
            beam((-.1,.034,0),(-.33,.032,0),.061,'804429','Wood',.81)
            tube((-.301,.061,0),(-.301,.064,0),.015,'eeb659','Brass',15)
    component('ClayJar');pot((0,0,0),.183,'3c312b')
    component('PotCrust')
    for j in range(52):
        a=.22+pi*.915*j/51;r=.084+.021*sin(j*1.873);p=(r*cos(a),.018+.004*cos(j*2.7),r*sin(a))
        egg(p,(.024,.012,.015),['eeb255','c97a2d','f9d180','efa049'][j%4],'Food',8,5)

def courier():
    # 一条用细竹和绢扎成的信鲤。鱼鳞、鳍缘、邮封都有单独的几何轮廓。
    MATS['CarpSilk']=(.68,.06)
    def fin(points,depth,tone,trim=EDGE):
        pts=[(a,b,depth+.062*sin(a*2.4+b*3.14)) for a,b in points]
        mid=scale(tuple(map(sum,zip(*pts))),1/len(pts));mid=add(mid,(0,0,.131))
        for j in range(len(pts)):
            a=pts[j-1];b=pts[j];q=scale(add(a,b),.5)
            center=add(scale(add(q,mid),.5),(0,0,.043))
            quad(a,q,center,mid,tone,'Silk');quad(q,b,mid,center,tone,'Silk')
            tube(a,b,.035,trim,'Brass',8)
            if j%2==0:tube(mid,b,.018,'fcc476','Brass')
    component('CarpLetter')
    # 身体从尾柄至鱼唇，朝向船上的观察者。
    lathe((0,0,0),[(-1.58,.172),(-1.43,.308),(-1.18,.462),(-.63,.811),(-.024,.932),(.48,.967),(.88,.891),(1.23,.704),(1.48,.447),(1.64,.178)],'fae4cd','CarpSilk',32,.533,X)
    for s in [-1,1]:
        for j in range(6):
            a=-1.11+j*.331
            rad=[.497,.719,.85,.91,.949,.959][j]
            for k in range(-2,3):
                arr=[]
                for h in range(9):
                    t=pi*h/8;angle=(k*1.97+cos(t))*pi/13
                    arr.append((a-.143*sin(t),sin(angle)*rad,s*(.541*rad*cos(angle)+.042)))
                path(arr,.016,'ffcd72','Brass',6)
        egg((1.014,.281,.423*s),(.241,.243,.079),'fff2ca','Ceramic',22,11)
        egg((1.066,.284,.502*s),(.148,.151,.051),'1c3134','Coal',20,10)
        egg((1.112,.344,.554*s),.052,'ffffda','Paper',10,6)
        path([(.663+.215*cos(k*pi/14),.784*cos(k*pi/14),s*(.215+.354*sin(k*pi/14))) for k in range(15)],.038,'f9c678','Brass',8)
        fin([(-.041,.027),(-.35,-.573),(-.881,-.78),(-1.21,-.637),(-.873,-.378),(-.421,.168)],s*.528,'dc642c')
        path([(1.561,-.156,.162*s),(1.964,-.22,.217*s),(2.16,-.46,.359*s),(2.41,-.38,.32*s)],.027,'f5cc72','Brass')
    fin([(-1.051,.467),(-.707,.957),(-.025,1.297),(.457,1.343),(.26,.823)],-.062,'cf542a')
    fin([(-.811,-.413),(-.62,-.982),(-.031,-1.15),(-.09,-.796)],-.051,'e07b2f')
    egg((1.602,-.039,0),(.124,.198,.214),'e5a344','Brass',18,9)
    for a in [-.664,.556]:tube((a,-.54,.026),(0,-1.423,.026),.022,'ffc06c','Silk')
    cub((0,-1.65,.05),(1.27,.746,.09),'fff4cd','Paper')
    for s in [-1.,1.]:
        beam((s*.626,-1.304,.106),(0,-1.756,.106),.044,'ad4331','Wood')
        beam((s*.629,-2.,.106),(s*.179,-1.681,.106),.031,'bc753d','Wood')
    egg((0,-1.713,.151),(.147,.14,.074),'bf3621','Ceramic',17,9)
    egg((0,-1.713,.219),(.068,.062,.033),'ffcd71','Brass',12,7)
    component('CarpTail')
    for s in [-1.,1.]:
        fin([(0,.201*s),(-.434,.573*s),(-1.122,1.053*s),(-1.49,1.177*s),(-1.179,.446*s),(-1.26,.02*s),(-.69,.063*s),(-.21,.02*s)],0,'cc4e2d')
        for j in range(3):
            a=tau*j/3;path([(-.48-.69*k/12,s*(.318+.159*j+.36*k/12),.11+.032*cos(k*.33+a)) for k in range(13)],.014,'fec763','Brass',6)
        path([(-1.453-.164*k,s*(1.16+.188*sin(k*.69)),.1*cos(.61*k)) for k in range(10)],.024,'ffca73','Silk',7)
        egg((-2.961,s*1.157,0),.086,'f39f42','Paper')

if __name__=='__main__':
    deck();gate();flags();tables();lantern('Lamp',.208);lantern('Bead',.127)
    for i in range(9):dish(i);stall(i)
    ferry()
    street_tables()
    for i in range(14):street_food(i)
    cook_props();courier()
    # glTF 顶点颜色按线性空间写，法线在曲面上连续，木作按棱分开。
    b=bytearray();g={'asset':{'version':'2.0','generator':'Liuhuo / kitchen boats'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'materials':[],'buffers':[],'bufferViews':[],'accessors':[]}
    for title,(rough,metal) in MATS.items():
        m={'name':title,'doubleSided':title in ('Silk','Roof','Wood'),'pbrMetallicRoughness':{'roughnessFactor':rough,'metallicFactor':metal}}
        g['materials'].append(m)
    def acc(values,form):
        n=np.asarray(values,dtype='<u4' if form=='SCALAR' else '<f4')
        assert np.isfinite(n).all()
        v={'buffer':0,'byteOffset':len(b),'byteLength':n.nbytes,'target':34963 if form=='SCALAR' else 34962}
        a={'bufferView':len(g['bufferViews']),'componentType':5125 if form=='SCALAR' else 5126,'count':len(n),'type':form}
        if form=='VEC3':a.update(min=n.min(0).tolist(),max=n.max(0).tolist())
        b.extend(n.tobytes());g['bufferViews'].append(v);g['accessors'].append(a);return len(g['accessors'])-1
    triangles=0
    for title,groups in parts.items():
        mesh={'name':title,'primitives':[]}
        for mat,(p,n,c,i) in groups.items():
            triangles+=len(i)//3
            mesh['primitives'].append({'attributes':{'POSITION':acc(p,'VEC3'),'NORMAL':acc(n,'VEC3'),'COLOR_0':acc(c,'VEC3')},'material':list(MATS).index(mat),'indices':acc(i,'SCALAR')})
        g['scenes'][0]['nodes'].append(len(g['nodes']));g['nodes'].append({'mesh':len(g['meshes']),'name':title});g['meshes'].append(mesh)
    g['buffers'].append({'byteLength':len(b)})
    j=json.dumps(g,separators=(',',':')).encode('utf-8');j+=b' '*(-len(j)%4)
    OUT.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(b),len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x004E4942)+b)
    print('MARKET',len(parts),'pieces',triangles,'triangles',OUT.stat().st_size,'bytes')
