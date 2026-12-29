"""B 组面部曲面。局部采用 D 组 portrait 快照的下颌截面与沿眼睑裁切虹膜的算法。"""
from atelier import *
import expressions

CONTOUR=[
 (136.2,.3,.55,7.05),(136.55,1.76,2.9,5.42),(137.2,3.12,4.74,4.01),
 (138.25,4.96,6.25,3.0),(139.4,6.35,7.81,1.81),(140.6,7.67,9.21,.6),
 (141.75,8.54,10.15,-.13),(142.85,9.02,10.62,-.48),(143.6,9.37,10.9,-.68),
 (144.25,9.58,11.14,-.83),(145.4,9.86,11.37,-.99),(146.7,10.07,11.53,-1.06),
 (148.2,10.32,11.62,-1.06),(149.5,10.46,11.71,-1.0),(151.2,10.44,11.62,-1.01),
 (153.6,10,11.16,-1.12),(156,8.8,9.74,-1.34),(158,6.85,7.88,-1.35),
 (159.8,4.1,5.32,-1.41),(160.6,1.5,1.9,-1.32),(160.75,.32,.5,-1.32)]

def face(g):
    g.bone='head'
    jaw,cheek,bridge,chin,gaze=g.choose(
        (.97,1.00,.94,-.08,-.04),(1.02,1.009,.96,.12,.02),
        (1.05,1.028,.88,.31,.1),(.93,.973,1.09,-.46,-.15))
    rows=[(z+chin*smooth((142-z)/6),r*(jaw+(cheek-jaw)*smooth((z-138)/5)
           +(1-cheek)*smooth((z-147)/4)),d,y) for z,r,d,y in CONTOUR]
    def sculpt(x,z):
        h=abs(x)
        return (bridge*1.17*bell(h,.86)*bell(z-142.53,.67)
                +.75*bridge*bell(h,1.01)*bell(z-143.37,1.86)
                +.21*bell(h-.94,.45)*bell(z-142.21,.4)
                +.33*bell(h,1.89)*bell(z-140.38,.81)
                +.25*bell(h,1.36)*bell(z-138.57,.51)
                +.53*cheek*bell(h-5.22,2.58)*bell(z-143.19,1.79)
                -.48*bell(h-4.27,2.46)*bell(z-146.18,1.78)
                +.21*bell(h-4.42,3.)*bell(z-148.8,1.2))
    def depth(x,z):
        rx,rd,d=profile(rows,z)
        return d+rd*sqrt(max(0,1-(x/rx)**2))+sculpt(x,z)
    def tone(t,u,p):
        x,d,z=p
        x=abs(x)
        c=blend('ecab90',g.choose('ffebdc','ffe8dd','ffe1c9','ffeadd'),smooth((d+4)/12))
        c=blend(c,'ff969d',g.choose(.36,.42,.41,.29)*bell(x-5.35,2.86)*bell(z-143.49,1.63))
        c=blend(c,'ffac9c',.32*bell(x,1.25)*bell(z-142.54,.94))
        c=blend(c,g.choose('bf7460','d0596b','b85141','ba674c'),.52*bell(x-4.6,3)*bell(z-147.66,1.14))
        c=blend(c,'ff8a83',.47*bell(x,2.1)*bell(z-140.04,.81))
        return blend(c,'b0624d',.56*smooth((z-148.6)/5))
    def displacement(p,t,a):
        p.y+=sculpt(p.x,p.z)*smooth(3*sin(a))
        return p
    lines=[]
    for i,(a,b) in enumerate(zip(rows,rows[1:])):
        n=4 if i<13 else 1
        lines.extend(tuple(x+(y-x)*j/n for x,y in zip(a,b)) for j in range(n))
    g.lathe(lines+[rows[-1]],tone,'skin',116,warp=displacement)
    for s in (-1,1):
        g.gem((s*9.82,.05,143.65),(1.57,1.18,2.64),'ffc0a6','skin',16,10)
        g.gem((s*10.32,1.02,143.72),(.86,.39,1.49),'d76c63','skin')
        g.loop((s*10.28,1.12,143.86),.91,1.84,.27,'ffceb2','skin',b=Z,k=21)
        g.stroke([(10.42*s,1.53,144.7),(9.93*s,1.51,144.1),(10.38*s,1.53,143.14)],
                 lambda t:.1+.11*sin(pi*t),'ffae97','skin',5,8)
        g.gem((s*.49,depth(.49,142.08)+.04,142.08),(.12,.068,.052),'cd796c','ink',9,5)
        eye(g,s,depth,gaze)
    g.gem((-.16,depth(.16,142.84)+.03,142.84),(.21,.075,.094),'ffe9d7','spark',9,6)
    mouth(g,depth)

def eye(g,s,depth,gaze):
    mid,half,low,high,slant,radius=g.choose(
        (4.48,2.83,1.39,1.95,.12,.613),(4.5,2.99,1.31,1.86,.41,.558),
        (4.43,2.91,1.43,2,.23,.585),(4.41,2.98,1.13,1.67,.34,.525))
    bottom,top,flash,edge,brow=g.choose(
       ('bcdc4f','326437','fcff9c','203524','5e5030'),
       ('ff7793','9f245b','ffc599','47102a','a54653'),
       ('ffb341','8a3517','ffec84','421b18','682823'),
       ('ffd14f','9f5720','fff2ab','442324','936141'))
    center=146.29+gaze
    def limits(a):
        f=max(0,1-a*a)
        h=145.87+a*slant+gaze
        return h-low*f**.71,h+high*f**.68
    close=expressions.closing(mid,half,limits,depth,s)
    g.bone=close('white')
    def point(a,z,lift=0):
        x=s*(mid+a*half)
        bulge=max(0,1-a*a-((z-center)/2.42)**2)
        return V((x,depth(x,z)+.098+.82*bulge+lift,z))
    def white(t,u):
        a=(2*u-1)*.999
        lo,hi=limits(a)
        return point(a,lo+t*(hi-lo))
    g.grid(white,30,11,lambda t,u,p:blend('fff9ed','c68189',.87*smooth((t-.63)/.4)+.42*abs(2*u-1)**4),
           'ink',closed=False,reverse=s>0)
    cx=-.073+g.choose(-.025,.015,.027,-.021)*s
    rh=radius*half*1.16
    def iris(t,u):
        a=cx+(2*u-1)*radius
        w=sqrt(max(.0002,1-(2*u-1)**2))*rh
        lo,hi=limits(a)
        lo=max(center-w,lo+.017)
        hi=min(center+w,hi-.018)
        return point(a,lo+t*(hi-lo),.052)
    def color(t,u,p):
        x,z=2*u-1,(p.z-center)/rh
        a=atan2(z,x)
        r=sqrt(x*x+z*z)
        c=blend(bottom,top,(z+.7)*.88)
        c=blend(c,flash,bell(r-.675,.148)*clamp(-z*1.6))
        c=tint(c,1+(.11*sin(a*22)+.083*sin(a*38))*bell(r-.71,.23))
        return blend(c,edge,smooth((r-.8)*5.6)+smooth((z-.18)*1.7))
    g.bone=close('iris')
    g.grid(iris,35,26,color,'ink',closed=False,reverse=s>0)
    def spot(dx,dz,rx,rz,y,c,m='spark'):
        def disk(t,u):
            f=.012+t*.988
            a=cx+(dx+cos(tau*u)*rx*f)/half
            return point(a,center+dz+sin(tau*u)*rz*f,y)
        g.grid(disk,16,3,c,m,reverse=s<0)
    spot(0,.14,.39*half*radius,rh*.49,.107,edge,'ink')
    spot(0,-.37,.31,.34,.145,blend(edge,top,.58),'ink')
    spot(-s*.61,.69,.32,.343,.21,'ffffff')
    spot(s*.86,-.67,.149,.184,.18,'fffbea')
    spot(-s*.22,.95,.098,.114,.21,'fffafd')
    spot(-s*.89,-.71,.073,.08,.19,flash)
    for upper in (True,False):
        g.bone=close('upper' if upper else 'lower')
        pts=[]
        for i in range(33):
            a=(i/16-1)*.999
            pts.append(point(a,limits(a)[int(upper)],.117))
        rad=(lambda t:.045+.19*sin(pi*t)**.67+.119*t) if upper else (lambda t:.024+.04*t+.062*t**5)
        g.line(pts,rad,'35131c' if upper else '994d49','ink',8,hint=Z,aspect=.69)
    g.bone=close('upper')
    for j,(a,l) in enumerate(((.66,.65),(.82,.83),(.937,.93),(.99,1.12))):
        p=point(a,limits(a)[1],.149)
        g.stroke([p-X*s*.23,p+V((s*.4,-.14,.13)),p+V((s*l,-.51,.92-j*.133+slant*.2))],
                 lambda t:.016+.185*(1-t),'32101c','ink',7,7)
    g.bone='head'
    def mark(coords,r,c):
        g.line([V((x*s,depth(x,z)+.084,z)) for x,z in curve(coords,20)],
               lambda t:.014+r*sin(pi*t)**.61,c,'ink',6,hint=Z,aspect=.54)
    mark([(1.96,147.02+gaze),(3.59,146.53+high),(5.39,146.61+high),(7.28,147.41+slant)],.049,'ad544a')
    b=g.choose(.46,-.06,-.23,.12)
    mark([(1.72,149.26+b),(3.41,149.91+b*.56),(5.22,150.24),(6.39,149.93),(7.92,149.11-b)],
         g.choose(.16,.18,.215,.17),brow)
    if g.id!=3:
        for j in range(3):
            x=5.51+j*.43
            mark([(x,143.2+j*.064),(x+.24,143.65+j*.064)],.032,'f8897d')
    elif s==1:
        g.gem((6.9,depth(6.9,143.53)+.053,143.53),(.095,.063,.087),'79372c','ink',9,6)

def mouth(g,depth):
    width,opening,smile,y=g.choose((1.44,.079,.062,140.17),(1.94,.61,.43,140.26),
        (2.14,1.87,.29,140.56),(1.71,.14,.265,140.03))
    def lip(x,t,d=.12):
        f=max(.0001,1-x*x)
        top=y+smile*x*x+.048*bell(abs(x)-.38,.28)+x*(.093 if g.id==1 else .02)
        z=top-opening*f**.82*(1-t)
        h=x*width
        return V((h,depth(h,z)+d+.076*sin(pi*t),z))
    def mouth(edge=None):
        return expressions.lips(width,lambda x:lip(x,1).z,lambda x:lip(x,0).z,edge=edge)
    g.bone=mouth()
    for lo,hi,c in [(0,1,'803546'),(.046,.56,'fa9390'),(.78,.99,'fff8f0')]:
        if hi==1 or opening>.3:
            g.grid(lambda t,u:lip((2*u-1)*(.999 if hi==1 else .82),lo+t*(hi-lo),.109 if hi==1 else .17),
                   24,5,c,'ink',closed=False,reverse=True)
    for upper in (0,1):
        g.bone=mouth(upper)
        g.line([lip(.999*(i/13-1),upper,.2 if upper else .174) for i in range(27)],
               lambda t:.025+(.078 if upper else .133)*sin(pi*t)**.63,
               '982f37' if upper else 'fa867c','skin',8,hint=Z,aspect=.84)
    g.bone=mouth(0)
    g.gem(lip(-.18,0,.29)-Z*.034,(.31,.045,.046),'ffdac3','spark',9,5)
    g.bone='head'
