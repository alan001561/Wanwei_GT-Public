"""持物与背章。长柄沿局部 Z；勺孔和铲槽是内外边界间的真实通孔。"""
from loom import *
from joints import arm,shaft
from trims import braid,tassel,wheat,leaf,tuber,parcel,frame
from clothes import palette
import random

def ferrule(g,z,r=1.91,w=1.81,col=GOLD):
    g.lathe([(z+t*w,r*a,r*a) for t,a in [(-.52,.85),(-.39,1),(.36,1),(.52,.85)]],
            lambda t,u,p:blend(BRONZE,col,.61+.29*pn(t)),'gold',16)
    g.loop((0,0,z+w*.23),r,r,.133,LIGHT,'gold',k=16,n=5)

def fire(g,p,r,up=Z,front=D):
    orig=frame(g,p,r,up,front)
    def drop(t,u):
        w=profile([(0,.03),(.07,.35),(.26,.52),(.47,.473),(.68,.31),(1,.017)],t)[0]
        return (w*cos(tau*u)+.13*t*t,w*.71*sin(tau*u),1.44*t-.6)
    g.grid(drop,17,10,lambda t,u,p:blend('fff055','ac1609',t),'ember',caps=True)
    g.gem((-.171,.305,-.079),(.076,.044,.132),'fff2c3','spark',7,5)
    g.transform=orig

def skimmer(g):
    # Circular cells cut out a curved perforated brass bowl. Shared samples match across rings.
    def bowl(r,a):
        return V((r*cos(a),.034*r*r-4.31,135.61+r*sin(a)))
    g.lathe([(-59,2.16,2.18),(-56,2.54,2.54),(-45,1.62,1.61),(-5,1.32,1.32),
             (7,1.33,1.31),(85,1.95,1.95),(120,1.91,1.91),(124,4.28,3.28)],
            'a75624','hide',18)
    for lo,hi,w in [(-62,-9,1.87),(9,113,2.14)]:
        for j in range(2):
            def twist(t,u):
                a=(hi-lo)*t*.236+j*pi
                b=tau*u
                d=w*(.94+.174*cos(b*4+t*19)+.061*sin(t*51))*min(1,.42+12*pn(t))
                return V((w*.59*cos(a)+d*cos(b),w*.59*sin(a)+d*sin(b),lerp(lo,hi,t)))
            g.grid(twist,13,61,lambda t,u,p:blend('af4d0c','ffbf40',.6+.32*cos(u*tau+4*t)+.071*sin(89*t)),
                   'crust',caps=True)
    for j in [-54,-10,9,114,117,121]: ferrule(g,j,3.13 if j!=121 else 3.56)
    g.rod((0,0,117),(0,1.28,123),[2.62,4.11],GOLD,'gold',18)
    g.line([bowl(13.66,i*tau/56) for i in range(56)],.61,'ffd481','gold',8,loop=True)
    g.line([bowl(13.01,i*tau/56) for i in range(56)],.19,LIGHT,'gold',6,loop=True)
    g.grid(lambda t,u:bowl(.11+2.23*t,u*tau),24,4,'df954b','gold',caps=False)
    for j,count in enumerate([8,12,18,23,29]):
        ri=2.34+j*2.264
        ro=ri+2.264
        for i in range(count):
            theta=i*tau/count
            inner=[]
            outer=[]
            for k in range(16):
                a=k*tau/16
                f=.698 if j<4 else .512
                h=cos(a)
                v=sin(a)
                w=max(abs(h),abs(v))
                inner.append(bowl(ri+1.132+h*f,theta+v*f/(ri+1.132)))
                outer.append(bowl(ri+1.132+h/w*1.132,theta+v/w*pi/count))
            rows=[[g.vertex(p,col) for p in pts] for pts,col in [(outer,'f5ba6e'),(inner,'ffcf83'),([p-D*.31 for p in inner],'a95824')]]
            g.join(rows,'gold')
    g.gem(bowl(.01,0),.66,GOLD,'gold',10,6)

def kitchen(g):
    steel='725051'
    g.rod((0,0,-44),(0,0,67),[1.74,1.62],'5e3021','hide',16)
    for lo,hi in [(-38,-25),(32,46),(52,65)]:
        for s in [-1,1]:
            g.line([(1.67*cos(i*.44*s),1.67*sin(i*.44*s),lerp(lo,hi,i/21)) for i in range(22)],.24,'b7773b','gold',5)
        for z in (lo,hi): ferrule(g,z,2.17,1.49)
    for z in (-42,64,68):
        ferrule(g,z,2.35,3.41)
        fire(g,(0,2.07,z),2.01)
    # Rounded rails leave three through slots in a shoulder-flared spatula.
    for j in [-3,-1,1,3]:
        a=j/3
        g.line([(a*2,0,-43),(a*5.71,0,-49),(a*6.51,0,-61),(a*7.34,.16,-67)],
               [1.36,1.39,1.48,1.71],lambda t,u,p:blend(steel,'ce873f',t*.73),'gold',8,aspect=.48)
    g.line([(0,0,-42),(0,0,-45),(0,0,-49)], [2.57,4.98,7.04],steel,'gold',12,aspect=.152)
    g.line([(0,0,-65),(0,.18,-67),(0,.41,-69.14)],[8.87,9.02,9.41],
           lambda t,u,p:blend('986148',GOLD,t),'gold',12,aspect=.103)
    for s in [-1,1]:
        g.gem((s*6.14,.73,-66.64),.62,GOLD,'gold',10,5)
        g.stroke([(0,0,65),(s*2,1,72),(s*7.66,1,78),(s*7.8,.44,88),(s*6.6,.36,93.3)],
                 lambda t:1.51+.56*pn(t*2),steel,'gold',8,17,aspect=.679)
        for j in range(5):
            z=80+2.27*j
            g.rod((s*7.81,.16,z),(s*6.41,.35,z+1.32),[1.26,.33],BRONZE,'gold',6)
        g.gem((s*2,2.04,72),1.52,BRONZE,'gold',10,6)
        g.gem((s*2,3.28,72),.83,LIGHT,'gold',10,6)
    g.loop((0,2.58,68.31),2.71,3.11,.5,GOLD,b=Z)
    fire(g,(0,2.65,67.91),4.41)
    tuber(g,(0,.76,94.5),9.64,up=Z-X*.095)

def blade(g):
    c=g.c
    bread=c==G
    g.rod((0,0,-22),(0,0,15),[1.88,1.53],'703b21' if bread else '715235','hide',16)
    for s in (-1,1):
        g.line([(1.78*cos(i*.61*s),1.78*sin(i*.61*s),-19+.42*i) for i in range(70)],
               .26,'ad7740' if bread else 'b89963','silk',5)
    for z in (-21,-18,10,12): ferrule(g,z,2.33)
    if bread:
        g.rod((0,0,12),(0,0,14),5.16,BRONZE,'gold',20)
        ferrule(g,13.14,5.37,1.5)
    else:
        for s in (-1,1):
            for j in [-1,1]:
                leaf(g,[(0,0,13),(s*4.6,j*1.61,14),(s*7.7,j*2.13,17),(s*9.12,j*1.72,24.6)],
                     3.71,'174436','9cb943',twist=s*.67)
                leaf(g,[(0,.11,12),(s*5.04,j*1.16,11.08),(s*7.71,j*1.54,7.97)],2.31,'265136','87ae4a')
        for j in range(3): ferrule(g,11.9+1.02*j,4.54,.84,'b09962')
        leaf(g,[(0,0,-18),(0,.5,-23),(1.13,0,-29)],3.61,'173e2e','8ba74c')
        q=V((8.87,1,-24))
        g.stroke([(0,0,-21),(3,1,-22),q],.29,'b3915c','silk')
        g.gem(q,1.03,IVORY,'glass')
        tassel(g,q,(1,0,-.44),8.51,2.27,'3f7a4f')
    def cross(t):
        if bread:
            return profile([(0,0,2.91),(.13,.21,5.23),(.256,.25,5.08),(.37,.42,1.88),(.44,.52,1.83),
                            (.58,-.61,4.43),(.69,-2.32,4.69),(.791,-1.37,7.19),(.898,-4.25,6.11),(1,-14,.08)],t)
        return (-11.41*t**3,profile([(0,4.88),(.19,6.07),(.68,5.26),(.83,4.33),(.951,2.7),(1,.046)],t)[0])
    def surf(t,u):
        x,w=cross(t)
        a=tau*u
        y=(2.34 if bread else 1.29)*min(1,w*.3)
        return V((x+w*cos(a),y*sin(a),13+t*(101 if bread else 98)))
    def tone(t,u,p):
        x=cos(u*tau)
        if x>.72: return 'ffebc9' if bread else 'baffc1'
        if bread:
            spots=cos(p.z*1.41+p.x*.37)+.69*sin(p.x*1.67-p.z*.44)
            return blend('a64d18','ffcc76',.67+.312*spots)
        return blend('153c2c','75ae5e',.46+.21*x+.21*sin(x*13+5*t))
    g.grid(surf,24,68,tone,'crust' if bread else 'leaf',caps=True)
    for s in (-1,1):
        g.line([surf(i/68,.25*s) for i in range(69)],lambda t:.173*(1-t)+.047,GOLD,'gold',5)
        if not bread:
            for j in range(12):
                for sign in [-1,1]:
                    g.line([surf(.043+.064*j+.166*i/10,s*(.25+.12*sign*i/10)) for i in range(11)],
                           .082,'93b869','leaf',4)
        else:
            rng=random.Random(91)
            for j in range(67):
                t=rng.uniform(.068,.93)
                if .292<t<.511: continue
                g.gem(surf(t,s*rng.uniform(.164,.361)),(.207,.17,.386),'ffedb3','silk',6,4,axis=Z+X*rng.uniform(-1,1))
    g.line([surf(i/68,0) for i in range(69)],.168,LIGHT if bread else 'cfffc5','gold' if bread else 'jade',6)

def emblem(g):
    c=g.c
    g.bone='mantle' if c in (H,G) else 'chest'
    if c==Y:
        # True three-dimensional trefoil strapped to the rear of the cropped jacket.
        g.gem((0,-13.43,125),(12.1,3.89,12.41),'914522','hide',24,12)
        g.loop((0,-15.58,125),11.13,11.13,.73,GOLD,b=Z)
        for j in [-1,1]:
            def knot(a):
                r=3.46+.52*j
                return V(((6.47+r*cos(a*3))*sin(2*a),-19.92+2.36*sin(3*a)+j*.83,125+(6.47+r*cos(a*3))*cos(2*a)))
            g.line([knot(tau*i/81) for i in range(81)],1.54,'eda03b' if j==1 else 'ffcb66','crust',10,loop=True)
    if c==H:
        orig=frame(g,(-15.21,-35.3,111.74),1,Z+D*.52,-D)
        g.gem((0,0,0),(12.2,3.36,13.31),'542029','hide',24,12)
        g.loop((0,1.37,0),11.66,12.42,.48,GOLD,b=Z)
        for s in [-1,1]:
            g.stroke([(0,3,-9),(s*8,3,-4),(s*8.19,3,3),(s*4,3,5),(0,3,11)],
                     lambda t:.25+1.04*pn(t),GOLD,'gold',7,17)
        tuber(g,(0,3.36,-.3),6.14,up=Z+.32*X)
        g.transform=orig
    if c==G:
        orig=frame(g,(0,-24.26,123.93),1,Z+D*.31,-D)
        def shield(t,u):
            a=tau*u
            q=sin(pi*t)*27.26*(1+.012*cos(a*19))
            return V((q*cos(a),-6.14*cos(pi*t)+.41*sin(a*13)*sin(t*pi),q*sin(a)))
        g.grid(shield,66,24,lambda t,u,p:blend('b56423','ffce7c',.66+.16*sin(33*t+3*u)+.17*cos(11*tau*u)),
               'crust',caps=True)
        for r,d,t in [(24.42,2.48,2.79),(20.57,4.46,.65),(19.1,4.77,.57)]:
            g.loop((0,d,0),r,r,t,'f7b950' if t>.61 else '98421b','crust',b=Z,k=64,n=10)
        for s in (-1,1):
            wheat(g,(s*1.5,6,-12.6),(s*12.2,6,10.43),1.49,lateral=X)
            for j in range(2):
                g.stroke([(0,6.36,-13.41+4*j),(s*7.77,6.41,-9.76+3.42*j),(s*14.53,5.21,-8.21+3*j)],
                         lambda t:.2+1.03*pn(t),BRONZE,'crust')
                g.stroke([(0,6.66,-4.61+j*6.61),(s*4.02,6.83,1.41+j*6.61),(0,6.41,7.46+j*6.61)],
                         lambda t:.21+1.17*pn(t),'aa4f16','crust')
        rng=random.Random(19)
        for i in range(96):
            a=rng.uniform(0,tau)
            r=rng.uniform(22.91,25.61)
            g.gem((r*sin(a),5.17,r*cos(a)),(.27,.19,.61),IVORY,'silk',6,4,axis=X*sin(i)+Z*cos(i))
        g.transform=orig
    if c==ZG:
        parcel(g,(0,-14.26,125),10.64,front=-D)
        for s in (-1,1):
            g.stroke([(s*15.6,-7,137),(s*12,-12.71,132),(s*10.73,-13.62,117),(0,-15,111)],.377,GOLD,'silk')
            g.gem((s*12,-12.71,132),.96,IVORY,'glass')

def complete(g):
    c=g.c
    g.bone='utensil'
    orig=frame(g,arm(c,-1)[-1],1,shaft(c))
    {Y:skimmer,H:kitchen,G:blade,ZG:blade}[c](g)
    g.transform=orig
    emblem(g)
    for s in (-1,1):
        g.bone='charm'+side(s)
        p=V((s*12.81,10.71,97.48))
        q=p+V((4.8*s,3.41,-9.53))
        g.stroke([p,p+V((1.1*s,1.74,-5.12)),q],.477,'db9748','silk',7)
        g.loop(q,1.37,1.45,.367,GOLD,b=Z)
        if c==Y:
            g.loop(q-Z*3.05+D,3.14,3.22,1.05,'ffb642','crust',b=Z)
            for j in (-1,1):
                tassel(g,q+X*(s*(4+j*3.17))-Z*(5+j*2.63),(.47*s,.12,-1),14.61+2*s,3.9 if s==1 else 2.29,'eeb75e')
            g.stroke([q,q+X*s*6,q+X*s*7-Z*8],.67,BRONZE,'silk')
        if c==H:
            if s<0: tuber(g,q+Z*2,4.27,up=Z-X*.45)
            fire(g,q-Z*6,4.03)
            g.lathe([(q.z-13,2.29,2.29,q.y,q.x),(q.z-12.21,2.63,2.63,q.y,q.x),(q.z-10,1.33,1.33,q.y,q.x),(q.z-8,.53,.53,q.y,q.x)],GOLD,'gold',14)
            g.gem(q-Z*13.11,.81,BRONZE,'gold')
        if c==G:
            g.gem(q,(3.88,1.62,3.88),'f3b054','crust',14,9)
            g.loop(q+D,3.05,3.04,.187,BRONZE,b=Z)
            wheat(g,q-Z,(q.x+s*8.34,q.y+3,q.z-18.31),.87,X)
            wheat(g,q-Z,(q.x+s*4,q.y+3,q.z-13.7),.79,X)
        if c==ZG:
            g.gem(q,1.17,IVORY,'glass')
            tassel(g,q-Z,(.15*s,.14,-1),9.31,2.18,'aec378' if s<0 else IVORY)
            if s>0:
                parcel(g,(19.91,6.61,89.51),5.52,up=Z+X*.31)
                leaf(g,[(19,7,92),(22,6,96),(23,5,99)],2.23,'4c7736','8ba253')
