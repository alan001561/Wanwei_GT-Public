"""四位角色各有发际线、分缝、发梢与缀饰。发丝沿扫掠截面分明暗。"""
from loom import *
from visage import headmap
from trims import braid,tassel,leaf,tuber,parcel,wheat

def coiffure(g):
    c=g.c
    g.transform=headmap(c)
    g.bone='head'
    dark,mid,light,end=pick(c,
        ('68270b','b05a17','f3a53e','ffd674'),('4a1716','92350e','df782d','321623'),
        ('24171b','593320','ac6941','d19053'),('0e0f19','22232f','53515c','409075'))
    def cap(t,u):
        a=tau*u
        b=.009+t*(1.944-.622*cos(a)-.135*cos(2*a))
        return (10.6*sin(a)*sin(b),-1.08+12.75*cos(a)*sin(b),12.55+12.68*cos(b))
    g.grid(cap,54,18,lambda t,u,p:blend(dark,mid,.32+.17*cos(tau*21*u+t*3)),'hair')
    def lock(ctrl,r,s=1,tip=0,k=14,flat=.55,hint=X,turn=0,gain=1,n=12,streak=False):
        path=curve([(x*s,y,z) for x,y,z in ctrl],k)
        def radius(t):
            return r*max(.008,(.45+.72*pn(t**.76,.83))*(1-.985*t**3))
        def pigment(t,u,p):
            x=tau*u
            stripe=.15*cos(3*x+.81*t)+.083*cos(5*x-1.3*t)
            b=blend(dark,mid,.52+.44*pn(t,.81)+stripe)
            a=.15+.34*pn(t)+.25*bell(t-.42,.067)+stripe
            b=blend(b,light,a)
            b=blend(b,end,tip*smooth((t-.48)/.441))
            return tint(b,gain*(.91+.09*cos(4*x)))
        g.line(path,radius,pigment,'hair',n,hint=hint,twist=lambda t:t*s*turn,aspect=flat)
        if streak:
            edge=[]
            a=hint
            for i,p in enumerate(path):
                t=i/k
                tangent=(path[min(k,i+1)]-path[max(i-1,0)]).normalized()
                a=orth(tangent,a)
                b=Quaternion(tangent,t*s*turn)@a
                v=tangent.cross(b)
                if i==0: sign=1 if v.y>0 else -1
                edge.append(p+radius(t)*(b*.28+sign*v*(flat*.965)))
            g.line(edge,lambda t:.007+.039*r*pn(t)**2,lambda t,u,p:blend(tint(light,1.14),end,tip*smooth((t-.39)/.56)),'hair',4)
    # Nape fans, sweeping crowns and temples.
    for i in range(13):
        a=(i-6)*.257
        lift=pick(c,3.9,1.97,2.5,.68)
        path=[]
        for j in range(6):
            t=j/5
            b=.25+t*(2.14-.49*abs(a)/1.6+.098*sin(i*4))
            phi=a-.41+.39*t
            r=sin(b)*(1+.14*t**3)
            path.append((10.89*sin(phi)*r,-1.02-12.88*cos(phi)*r,12.65+12.61*cos(b)))
        x,y,z=path[-1]
        path.append((x*1.16+1.15,y-1.63*cos(a),z-(2.7 if c==ZG else 1.76)+lift*sin(.54+i*2.1)))
        lock(path,2.52,tip=.52 if c==H and i%3==1 else .09,flat=.55,hint=V((cos(a),sin(a),0)),turn=.3)
    for s in (-1,1):
        lock([(4.5,4,22),(9,5.11,17),(9.83,4.97,12.01),(9.55,5.12,8.9),(8.48,6.1,6.4)],
             1.92,s,tip=.36 if c==ZG else 0,turn=.7,streak=True)
        lock([(6,7,21),(9.07,6.6,16.42),(9.14,6.66,12.38),(8.01,7.95,9.29),(8.54,7.11,8.06)],
             1.43,s,turn=.3,gain=.93)
        for i in range(4):
            endx=pick(c,14.65,14.51,13.54,12.9)+sin(i*2.51+s)
            endz=pick(c,15.61,13.54,12.78,12.1)+i*2.25+cos(i*5.21+s)
            lock([(.73*s+1.1,2.22-i,24.48), (4.9,5.16-i,23.02+.31*i),
                  (8.23,6.02-i*1.61,19.65+i*1.11),(10.18,5.45-i*2.1,15.81+i*1.62),
                  (endx-1.72,4.12-i*2.26,endz-1.89),(endx,1.3-i*1.9,endz)],
                 2.55,s,tip=pick(c,.31,.89 if (s==-1 or i==2) else .14,.08,.75 if i==0 else .11),
                 k=17,turn=.7+i*.29,hint=V((.5*s,1,.4)),streak=i==1)
        shift=pick(c,-.46,2.4,-.63,-1.56)*s
        for j in range(3):
            z0=pick(c,13.21,11.01,11.24,11.69)
            ctrl=[(shift,-1.37+j,24.69), (shift+1.27+j*.4,5.77,23.64),
                  (shift*.81+2.97+j*1.02,9.34-j*.31,21.11-j*.36),
                  (4.32+j*1.96,10.31-j*.57,17.83-j*.29),
                  (6.29+j*2.16,9.65-j,14.83+.31*j),
                  (7.91+j*2.74,7.87-j*1.39,z0+1.81*j)]
            if c==ZG and j==2:
                ctrl.append((15.41,4.55,18.63))
            lock(ctrl,2.54-j*.17,s,tip=pick(c,.29,.12 if j<2 else .8,0,.98 if j>0 else .28),
                 k=18,turn=-.73,gain=1+.06*j,streak=True)
    if c==Y:
        for i in range(6):
            x=3.76*(i-2.51)
            z=25.44+4.87*bell(x,6)+sin(i*2.05)
            lock([(0,5,19.8),(x*.44,6-i*.42,23.19),(x*.84-.54,5.77-i*.73,z-3.4),
                  (x+1.13,4.14-i*.961,z-1.42),(x+1.93-i*.17,2.16-i,z+.9)],
                 2.76,turn=.53,flat=.84,tip=.82,streak=i%2==0)
        lock([(1,1,25.42),(.39,8,23.08),(-1.66,11.67,19.42),(-2.11,12,15.13),(.85,11.35,10.91)],3.1,tip=.68,turn=.31,k=19,streak=True)
        lock([(.23,5,24.33),(3.18,10,20.89),(6.77,10,17.52),(11.98,7.41,16.3)],2.34,tip=.7,streak=True)
        for s in (-1,1):
            braid(g,[(2.21*s,8.82,22.9),(7.6*s,9.47,20.86),(11.85*s,6.29,16.89),(12.44*s,.94,12.42),(10.55*s,-6.62,10.44),(8.53*s,-10.28,9.46)],
                  .91,['df9b43','ffdf89','a85d22'],5,2,hint=Z)
            g.bone=lambda p:W('head','braid'+side(s),smooth((abs(p.x)-9.9)/5))
            ctrl=[(8.24*s,-4,9.23),(11.13*s,-4.7,4.37),(15.77*s,-3.84,1.43),(20.58*s,-2.3,1.94),(23.73*s,-1,4.4)]
            braid(g,ctrl,lambda t:1.87-.66*t,['d47a24','ffbd59','a04b14'],3.82,2,hint=Z)
            tassel(g,ctrl[-1],(s,.1,.91),5.94,2.47,'f8b858')
            g.bone='head'
    elif c==H:
        lock([(2.77,-.81,24.55),(3.37,6.54,23.39),(3.81,10.61,18.67),(2.66,12.07,13.83),(-.72,11.67,9.44)],
             3.46,turn=.31,k=23,flat=.475,streak=True)
        lock([(3.6,5,23.63),(1,10.07,19.3),(-3.48,11.54,15.52),(-6.56,9.53,12.81),(-7.81,8.14,10.53)],
             2.04,turn=.56,k=18,streak=True)
        lock([(2.21,6.04,23.25),(1.01,11,19.32),(1.15,12.55,15.34),(3.11,12.05,11.55)],1.16,turn=-.52,gain=1.12)
        lock([(2.6,3.11,23.72),(4.38,3.55,27.61),(3.69,4.69,29.53),(.33,6,30.78),(-1.89,6.36,30.66)],
             1.26,turn=.84,streak=True)
        lock([(1,3,24),(5.1,5.1,25.47),(7.11,5.43,25.14),(8.67,5.04,26.11)],.64)
        tuber(g,(10.02,7.2,18.63),3.36,up=Z+.48*X)
        g.loop((9.91,7.05,18.32),2.83,4.24,.24,GOLD,a=X-.48*Z,b=Z+.48*X)
        for i in (0,1):
            p=V((10.49+1.19*i,7.58,15.63))
            q=p-Z*(3.15-1.33*i)
            g.rod(p,q,.093,GOLD,'gold',6)
            g.gem(q,(.37,.36,.62),'fa721b','ember')
    elif c==G:
        for s in [-1,1]:
            lock([(-.3*s,3.34,24.39),(-.08,9.23,21.43),(1.68,12.07,18.69),
                  (2.33,11.63,15.62),(1.78,11.13,13.26),(2.33+.58*s,10.91,10.78+.64*s)],
                 1.98,s,k=19,turn=.44,streak=True)
            lock([(2.91,7.4,22.04),(5.54,10.3,18.66),(6.84,10.07,14.11),(9.76,7.97,10.91)],1.61,s,turn=-.74)
        for j in range(10):
            a=j*tau/10
            ctrl=[]
            for k in range(7):
                t=k/6
                d=4.27*pn(t,.69)+.61
                ctrl.append((-3.41-2.94*t+d*cos(a+t*2.71),-6.91-2*t+d*sin(a+t*2.71),22.51+t*10.19))
            lock(ctrl,1.98,hint=V((sin(a),-cos(a),0)),turn=1.43)
        for j in range(3):
            g.loop((-3.44,-6.53,23.5+j*.64),3.63,3.42,.47,'8e4521' if j!=1 else GOLD,'hide')
        g.rod((-12,-7,22.15),(5,-6,26.27),[.3,.19],GOLD,'gold')
        for i in [-1,0,1]:
            wheat(g,(-7.65,6.04,14.07),(-20.1+2*abs(i),4.17+i,17.16+i*5.24),.76)
    else:
        lock([(-1.26,4.71,23.93),(-2.04,10.24,20),(.42,12.09,16.45),(1.17,11.88,12.59),(-.46,10.85,9.18)],
             2.44,turn=.55,tip=.37,k=18,streak=True)
        lock([(-1.04,5.02,23.66),(-4.2,10.44,19.4),(-6.49,10.2,15.32),(-10.73,7.66,11.76),(-13,5.16,12.53)],
             1.88,turn=-.44,tip=.91,streak=True)
        lock([(-2.1,7.48,20.74),(-7.7,8.93,17.44),(-11,6.93,13.48),(-11.87,5.47,8.38),(-10.47,4.25,6.57)],
             .77,turn=.66,tip=1)
        g.bone=lambda p:W('head','ponytail',smooth((-p.y-10.64)/6.94)) if p.z>164 else W('ponytail','tail_tip',smooth((164-p.z)/15))
        for i in range(12):
            a=i*tau/12
            x,d=cos(a),sin(a)
            ctrl=[(.63+x*2.66,-7+d*2,22.78),(4+x*3,-11+d*3,29.51+x*1.86),
                  (9+x*3.3,-18+d*4.5,30.48+x*2.31),(16+x*5,-23+d*4.97,21.95+x*4),
                  (23+x*6.65,-24+d*6,9.36+d*4),(35+x*6.75,-27+d*6,1+d*5.18+x*6.36),
                  (44+x*7,-25+d*5,-9+d*5.44+x*6.41),(45+x*6.76,-22+d*3,-20+d*5.7+x*7.11),
                  (36+x*7.3,-19,-26.17+8.51*x+d*5.74)]
            if i%4==0:
                ctrl=ctrl[:6]+[(44+x*8,-25+d*4.5,1+8*x),(49+x*6,-23,7+6*x)]
            lock(ctrl,3.31 if i%4 else 1.21,tip=1 if i in (1,4,7,10) else .25,turn=1.5+3*x,k=29,flat=.69,streak=i%3==1)
        g.bone='head'
        for j in range(3):
            g.loop((1.53,-7.93,24.37+j*.66),4.75,4.26,.57,('2a5535','b19359','51864b')[j],'silk')
        for s in [-1,1]:
            leaf(g,[(.47,-4,24),(s*4.71,-4,28.47),(s*6.2,-5,31.74+s*1.98)],2.08,'244829','9cbd51',twist=s*.73)
            p=(s*11.6,-7,19.65+1.62*s)
            g.stroke([(0,-6,25),(s*6,-6,24),p],.26,'b39358','silk')
            g.gem(p,.83,IVORY,'glass')
            tassel(g,p,(.34*s,.0,-1),4.31,1.32,IVORY)
        parcel(g,(.39,1.6,26.3),4.32)
    g.transform=None
