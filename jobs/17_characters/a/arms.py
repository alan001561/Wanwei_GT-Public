"""手掌基于把位建立局部轴。分指握、虚握和托刀使用不同的屈曲轨迹。"""
from loom import *
from joints import arm,shaft
from clothes import palette
from visage import complexion
from trims import braid,leaf
import random

def fingers(g,s):
    c=g.c
    a,e,w,p=arm(c,s)
    k=side(s)
    g.bone='hand'+k
    skin=complexion(c)
    pink=blend(skin,'ba5540',.34)
    r=pick(c,.973,.935,1.097,.949)
    def digit(path,radius,nail):
        points=curve(path,13)
        def tinting(t,u,p):
            return blend(skin,pink,.33*bell(t-.32,.09)+.32*bell(t-.63,.08)+.69*smooth((t-.72)/.28))
        g.line(points,lambda t:radius*profile([(0,.84),(.138,1),(.36,.88),(.48,.828),(.56,.867),(.71,.749),(.89,.733),(1,.45)],t)[0],
               tinting,'skin',8)
        tip=points[-1]
        g.gem(tip,radius*.58,blend(skin,pink,.6),'skin',8,6)
        v=(tip-points[-4]).normalized()
        n=orth(v,nail)
        g.gem(tip-v*radius*.47+n*radius*.654,(radius*.464,.084,radius*.661),
              blend(skin,'fff1e3',.38),'skin',8,5,axis=v,hint=n.cross(v))
    if s>0 and c!=G:
        axis=(p-w).normalized()
        wide=orth(axis,D+X*.21*s)
        palm=-s*axis.cross(wide)
        def q(x,y,z): return p+r*(x*wide+y*palm+z*axis)
        g.line([w-axis*.93,w+axis*1.36,q(0,0,-1),q(0,0,1.47),q(0,0,2.38)],
               [2.93*r,3.31*r,3.99*r,3.81*r,3.27*r],
               lambda t,u,p:blend(skin,pink,.29*t),'skin',16,hint=wide,aspect=lambda t:.68-.237*t)
        g.gem(q(1.49,.75,-1.56),(1.92*r,1.51*r,3.39*r),skin,'skin',12,8,axis=axis,hint=wide)
        for i in range(4):
            x=2.68-1.754*i
            length=[7.14,7.64,6.81,5.64][i]
            flex=1.41+.524*i
            digit([q(x,0,1.08),q(x,.16,2.52),q(x*1.06,flex*.28,1.62+length*.47),
                   q(x*1.083,flex*.67,1.49+length*.81),q(x*1.1,flex*1.28,1.36+length*.98)],r*(1.01-i*.049),-palm)
        digit([q(1.71,.51,-3.67),q(3.64,1.15,-1.56),q(4.62,1.67,.49),q(5.36,2.54,2.3),
               q(5.14,3.56,3.73)],r*1.237,wide)
        return
    axis=shaft(c)
    up=orth(axis,w-p)
    front=axis.cross(up)
    if front.y<0: front=-front
    hold=c==G and s>0
    if hold: up=-up
    def q(x,y,z): return p+r*(x*axis+y*front+z*up)
    g.line([w+(e-w).normalized(),w,q(-.49,-.35,4.6),q(0,.02,3.27),q(.34,.76,2.16)],
           [2.89*r,3.11*r,3.89*r,4.18*r,3.61*r],skin,'skin',14,hint=axis,aspect=.723)
    for i in range(4):
        x=2.88-i*1.94
        z=.32*i
        digit([q(x,.51,2.84),q(x*1.022,1.88,1.79+z*.24),q(x,2.35,-.12),
               q(x,1.51,-1.93+.47*z),q(x,-.26,-2.38+.46*z),q(x,-1.71,-1.33+z*.35)],r*(1.139-.059*i),-front)
    digit([q(1.19,-.2,4.28),q(3.41,-1.26,3.15),q(4.22,-1.78,.98),q(4.59,-1.1,-1.23),q(3.36,.35,-2.11)],
          1.33*r,axis)

def sleeve(g,s):
    c=g.c
    base,edge,trim,inner,hide,rope=palette(c)
    k=side(s)
    a,e,w,p=arm(c,s)
    up=(e-a).normalized()
    low=(w-e).normalized()
    size=pick(c,1.,.944,1.189,.969)
    def armature(q):
        z=(q-e).dot(up+low)
        return W('upper'+k,'elbow'+k,smooth((z+10)/20))
    g.bone=armature
    def wrap(start,end,profile_data,color,mat,n=24,m=12,ripple=0,skew=0,cap=True):
        vec=end-start
        axis=vec.normalized()
        i=orth(axis,D)
        j=axis.cross(i)
        def surface(t,u):
            phi=tau*u
            r=profile(profile_data,t)[0]*size
            r*=1+ripple*(.45*sin(phi*7+6*t)+.51*sin(phi*4-4*t)+.39*cos(21*t-3*phi))
            return start+vec*t+(i*cos(phi)+j*sin(phi))*r+axis*skew*(t**2)*cos(phi*2)
        g.grid(surface,n,m,color,mat,caps=cap)
        return surface
    def cuff(fn,t,r,col,m='silk',slant=0):
        g.line([fn(t+slant*sin(tau*j/32),j/32) for j in range(32)],r,col,m,6,loop=True)
    skin=complexion(c)
    wrap(a,e+up*1.86,[(0,6.65),(.41,6.21),(.67,6.57),(.86,5.47),(1,4.21)],
         lambda t,u,p:tint(skin,.8+.26*t),'skin')
    g.gem(e,4.62*size,skin,'skin',16,10)
    wrap(e-low*1.38,w+low*1.31,[(0,4.55),(.26,5.11),(.66,3.88),(1,2.94)],skin,'skin')
    if c!=G:
        length=pick(c,4,9,0,5)
        sleeve_tone=base if c==H else inner
        g.line([a-up*3.35,a,a.lerp(e,.5),a.lerp(e,.78),e,e+low*length],
               [v*size for v in [5.11,8.46,8.66,9.64,9.96,6.11]],sleeve_tone,'silk',22)
        end=e+low*length
        turn=wrap(e-low*4,end+low*1.73,[(0,9.82),(.4,10.26),(.61,9.51),(.89,7.74),(1,6.64)],
                  lambda t,u,p:tint(sleeve_tone,.95+.06*cos(6*tau*u+4*t)),'silk',30,10,.108,1.02)
        cuff(turn,.91,.41,blend(sleeve_tone,trim,.29))
        cuff(turn,.993,.19,blend(sleeve_tone,hide,.29))
    short=wrap(a-up*3,a.lerp(e,.637),[(0,6.52),(.21,9.23),(.71,10.03),(1,10.73)],
               lambda t,u,p:tint(inner if c==G else base,.98+.09*cos(u*tau*6+t*4)),
               'silk' if c!=ZG else 'leaf',28,13,.087,.89)
    cuff(short,.958,1.16,edge if c!=G else LINEN)
    cuff(short,.876,.34,trim)
    cuff(short,1,.24,trim)
    if c==H:
        def ruffle(t,u):
            q=short(.93,u)
            v=orth(up,q-a)
            return q+up*t*(3.25+.72*cos(21*u*tau))+v*(t*(1.14+.68*sin(21*u*tau)))
        g.grid(ruffle,84,4,lambda t,u,p:blend('c36621','ffcd53',.7*t+.21*cos(21*u*tau)),'silk')
        cuff(ruffle,.983,.164,trim)
    bracer=wrap(w+low*.15,e.lerp(w,.287),[(0,3.44),(.09,3.87),(.51,4.49),(.883,5.74),(1,5.42)],
                lambda t,u,p:tint(hide,1.1+.19*cos(t*26+6*u)+.12*cos(u*tau*4)),'hide',24,14,.031,.57)
    for t in (.061,.93):
        cuff(bracer,t,.52,blend(hide,rope,.36),'hide')
        cuff(bracer,t+.043,.134,trim)
    for sign in [-1,1]:
        cuff(bracer,.5,.53,rope if c in (Y,ZG) else tint(hide,1.48),'silk',sign*.25)
    for t in (.22,.75):
        p=bracer(t,0)
        if c==H:
            g.loop(p,1.67,1.76,.31,GOLD,b=Z,k=4)
            g.gem(p,(1.32,.76,1.51),'ee6b10','ember',8,5,flat=True)
        else:
            g.gem(p,.68,IVORY if c==ZG else GOLD,'glass' if c==ZG else 'gold',9,6)

def shoulder(g,s):
    c=g.c
    k=side(s)
    a,e,_,_=arm(c,s)
    g.bone=lambda p:W('shoulder'+k,'upper'+k,smooth((abs(p.x)-abs(a.x)+3.4)/14))
    body,edge,trim,inner,hide,rope=palette(c)
    rng=random.Random(719+s)
    up=V((s*.581,.053,1)).normalized()
    across=D.cross(up)
    center=a+up*4.21+X*s*1.12
    if c in (Y,G):
        width=12.96 if c==G else 9.13
        def puff(t,u):
            angle=tau*u
            b=pi*(.007+.982*t)
            q=sin(b)*cos(angle)
            w=sin(b)*sin(angle)
            h=-cos(b)*(3.98 if c==G else 3.12)-4.09*q*q-5.41*w*w
            h+=.226*cos(21*q+4*w)+.231*sin(15*w-7*q)
            return center+across*(width*q)+D*(14.64*w)+up*(h+2.82)
        def crust(t,u,p):
            x,y,z=p
            stain=cos(x*1.43+z*.93)+sin(y*1.18-z*.76)+.68*sin(z*4.13)
            col=blend('a44812','ffd064',.62+.29*stain+.25*pn(t))
            return blend(col,'fff1b8',.31*bell(t-.546,.069))
        g.grid(puff,42,24,crust,'crust',caps=True)
        g.line([puff(.515,i/42) for i in range(42)],.54,'f2ae45','crust',7,loop=True)
        for _ in range(64 if c==G else 34):
            t=rng.uniform(.527,.884)
            u=rng.random()
            p=puff(t,u)
            if c==G:
                v=across*rng.uniform(-1,1)+D
                g.gem(p,(.219,.197,.447),rng.choice(['ffedb8','ffe6a0','efd291']),'silk',6,4,axis=v,hint=up)
            else:
                r=rng.uniform(.22,.88)
                normal=(up*.83+across*cos(u*tau)+D*sin(u*tau)).normalized()
                g.gem(p+normal*.089,(r,r*.824,.122),'b66519','crust',8,5,axis=normal)
                if r>.6:
                    b=orth(normal,X)
                    g.loop(p+normal*.14,r,r*.831,.14,'ffdc76','crust',a=b,b=normal.cross(b),k=11,n=5)
    elif c==ZG:
        for j in range(3):
            leaf(g,[a+V((-8*s,-3+6*j,5)),a+V((4*s,(j-1)*6,8)),
                    a+V((11*s,(j-1)*9,5)),a+V((15*s,(j-1)*10,-1.51-2*j))],
                 7.42,edge,'88ae5b',hint=D,vein=trim,depth=.29,twist=.43*s)
    else:
        for j in range(3):
            p=a+V((s*(4+j*2.08),5.5+j,5-j*4))
            g.gem(p,(2.33,1.42,3.83),'572124','hide',10,6,axis=X+s*Z)
            g.gem(p+D*1.16,(1.73,.58,2.46),'ff941b','ember',10,6,axis=X+s*Z)

def sleeves(g):
    for s in [-1,1]:
        sleeve(g,s)
        shoulder(g,s)
        fingers(g,s)
