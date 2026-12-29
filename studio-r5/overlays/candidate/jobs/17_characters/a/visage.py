"""眉骨、下颌、颧部与鼻梁都在连续头部曲面上。五官按脸型重新投射。"""
from loom import *
import expressions
import random

def complexion(c):
    return pick(c,'ffd0a7','ffd7b7','c58862','f5ccb1')

def headmap(c):
    w=pick(c,.985,1.032,1.057,.971)
    h=pick(c,1.,1.019,1.052,1.007)
    return lambda p: V((p[0]*w,p[1],150+h*p[2]))

def sculpt(g):
    c=g.c
    g.bone='head'
    g.transform=headmap(c)
    skin=complexion(c)
    dark=pick(c,'c77055','d37355','92442e','b56053')
    jaw=pick(c,.14,-.17,1.04,.24)
    # z, half-width, depth of front and back silhouettes. Chin flattens on the warrior.
    rows=[
        (0,.43,7.41,6.78),(.31,1.55+jaw,8.18,3.7),(.83,2.81+1.35*jaw,8.72,1.15),
        (1.67,4.25+1.31*jaw,8.93,-2.72),(2.8,5.95+1.22*jaw,9.22,-5.85),
        (4.34,7.42+.89*jaw,9.56,-8.48),(5.59,8.33+.4*jaw,9.85,-10.25),
        (7.03,9.02+.12*jaw,10.02,-11.44),(8.71,9.51,10.15,-12.04),
        (10.15,9.61,10.19,-12.51),(11.84,9.66,10.25,-12.62),(13.65,9.57,10.19,-12.43),
        (15.84,9.32,9.74,-12.01),(18.21,8.67,8.75,-11.19),(20.25,7.44,7.26,-9.91),
        (22.33,5.28,4.91,-7.59),(23.51,2.74,2.04,-4.6),(23.95,.25,-.98,-1.56)]
    nose=pick(c,.94,.88,1.28,1.066)
    def relief(x,z):
        a=abs(x)
        return (nose*(1.17*bell(x,1.05)*bell(z-6.56,.988)
                +1.06*bell(x,1.08)*bell(z-7.66,2.56)
                +.42*bell(a-1.03,.59)*bell(z-6.21,.53))
                +.24*bell(x,1.1)*bell(z-6.15,.49)
                +.57*bell(x,2.72)*bell(z-3.94,1.16)
                +.44*bell(x,1.93+jaw)*bell(z-1.63,.76)
                -.17*bell(x,1.63)*bell(z-2.54,.36)
                +.55*bell(a-5.55,2.5)*bell(z-7.46,1.65)
                -.5*bell(a-4.15,2.31)*bell(z-9.95,1.53)
                +(.23+.28*jaw)*bell(a-3.77,3.11)*bell(z-11.76,.77))
    def front(x,z):
        r,f,b=profile(rows,z)
        return (f+b)*.5+(f-b)*.5*sqrt(max(0,1-(x/r)**2))+relief(x,z)
    def surface(t,u):
        # Concentrate angular samples around the nose to keep the tip rounded.
        a=tau*(u-.5)
        a-=.535*sin(a)
        z=spline([r[0] for r in rows],t)
        r,f,b=profile(rows,z)
        x=r*sin(a)
        return (x,(f+b)*.5+(f-b)*.5*cos(a)+relief(x,z)*smooth(cos(a)*3),z)
    def paint_face(t,u,p):
        x,d,z=p
        x=abs(x)
        col=blend(dark,skin,.38+.62*smooth((d+1)/9))
        col=blend(col,'fff5de',(.056 if c==G else .12)*bell(x,6)*bell(z-8,7))
        col=blend(col,dark,.44*bell(x-4.06,2.76)*bell(z-10.96,1.22))
        col=blend(col,'ec795d' if c!=G else 'a03b27',
                  (.24 if c in (G,ZG) else .42)*bell(x-5.75,2.26)*bell(z-7.28,1.37)+.44*bell(x,1.29)*bell(z-6.42,.83))
        col=blend(col,'d46654' if c!=G else '8a4338',.37*bell(x,2.53)*bell(z-3.58,.67))
        if c==G:
            col=blend(col,'412529',.72*smooth((1.68+.47*x-z)/1.66)*smooth((d+4)/4))
        return blend(col,dark,.59*smooth((z-12.3)/5))
    g.grid(surface,96,57,paint_face,'skin',caps=True,reverse=True)
    for s in [-1,1]:
        g.gem((s*9.45,.18,7.8),(1.77,1.05,2.65),blend(skin,dark,.17),'skin',16,11,axis=Z+X*.31*s)
        g.gem((s*9.91,.99,8.13),(.95,.36,1.56),dark,'skin',14,9,axis=Z+X*.31*s)
        ear=[(9.28,1,8.99),(10.15,1.15,9.92),(11,1.07,9.41),(10.77,1.1,7.76),(9.55,1.14,6.05),(9.13,1.09,6.48)]
        g.stroke([(s*x,d,z) for x,d,z in ear],lambda t:.15+.15*pn(t),skin,'skin',7,18)
        g.stroke([(s*9.51,1.37,7.11),(s*9.87,1.37,8.29),(s*10.51,1.32,8.73)],lambda t:.06+.17*pn(t),blend(skin,dark,.29),'skin',7,9)
        x=s*.84*nose
        g.gem((x,front(x,6.03)+.036,6.03),(.205,.049,.093),blend(dark,'632631',.52),'ink',10,6,axis=Z-X*s*.23)
        eye(g,s,front,skin,dark)
    g.gem((-.19,front(-.19,6.84)+.037,6.84),(.205,.077,.095),blend(skin,'fffadd',.68),'skin',9,6)
    expression(g,front,skin,dark)
    g.transform=None

def eye(g,s,F,skin,dark):
    c=g.c
    half=pick(c,2.63,2.86,2.41,2.67)
    height=pick(c,1.42,1.52,.90,1.02)
    slope=pick(c,.17,.29,.35,.46)
    center=pick(c,4.04,4.18,4.03,4.13)
    ink=pick(c,'441c16','391319','251314','1f1822')
    iris_light=pick(c,'ffbd44','ffbd27','d69254','89c595')
    iris_mid=pick(c,'9d4813','d74612','723827','30544d')
    def lids(a):
        m=9.76+slope*a
        h=height*max(.0001,1-a*a)**.71
        return m-.77*h,m+h*(1.11+.1*a)
    width,_,vertical=headmap(c)((1,0,1))
    close=expressions.closing(center,half,lids,F,s,width,vertical-150,150.)
    g.bone=close('white')
    def xy(a,z,extra=0):
        x=s*(center+half*a)
        v=max(0,1-a*a-((z-9.92)/(height*1.76))**2)
        return V((x,F(x,z)+.068+.476*v+extra,z))
    def white(t,u):
        a=(2*u-1)*.999
        return xy(a,lerp(*lids(a),t))
    g.grid(white,28,10,lambda t,u,p:blend('fff6e9','bd807a',.66*smooth((t-.51)/.52)+.5*abs(u*2-1)**4),'ink',closed=False,reverse=s>0)
    rx,rz=height*1.034,height*1.19
    x0,z0=-.079,9.76+.21*height
    def iris(t,u):
        a=x0+(2*u-1)*rx/half
        delta=rz*sqrt(max(.001,1-(2*u-1)**2))
        low,high=lids(a)
        return xy(a,lerp(max(low,z0-delta),min(high,z0+delta),t),.069)
    def color(t,u,p):
        x,z=2*u-1,(p.z-z0)/rz
        r=sqrt(x*x+z*z)
        base=blend(iris_mid,iris_light,smooth(-z*1.19))
        base=tint(base,1+.14*sin(29*atan2(x,z))*bell(r-.67,.19))
        base=blend(base,'fff4a2',clamp(-z*.67)*bell(r-.62,.095))
        return blend(base,ink,smooth((r-.78)/.19)+smooth((z+.1)/.72)+smooth((.49-r)/.17))
    g.bone=close('iris')
    g.grid(iris,31,23,color,'ink',closed=False,reverse=s>0)
    def mark(x,z,a,b,col,mat='spark',lift=.18):
        p=xy(x0+rx*x/half,z0+rz*z,lift)
        g.gem(p,(a*rx,.085,b*rz),col,mat,12,7,axis=Z,hint=X-D*s*.38)
    mark(0,.018,.327,.49,ink,'ink',.14)
    mark(-.41*s,.285,.195,.16,'fff8e8')
    mark(.51*s,-.385,.083,.074,'fff6c9')
    mark(-.19*s,.453,.067,.053,'fff4da')
    mark(-.43*s,-.465,.093,.053,iris_light,'ink')
    for j in [0,1]:
        def fall(p):
            a=max(-1,min(1,(abs(p.x)/width-center)/half))
            dist=abs((p.z-150)/(vertical-150)-lids(a)[j])
            return 1-smooth(dist/(.22+.6*pn((a+1)/2)))
        g.bone=close('upper' if j else 'lower',fall)
        def fold(t,u):
            a=(2*u-1)*.9999
            base=xy(a,lids(a)[j],.034)
            end=base.z+(1 if j else -1)*(.22+.60*pn(u))
            return base.lerp(V((base.x,F(base.x,end)-.054,end)),t)
        g.grid(fold,32,4,lambda t,u,p:blend(dark,skin,.29+.71*t if j else .72+.28*t),
               'skin',closed=False,reverse=(j==1)==(s>0))
        g.bone=close('upper' if j else 'lower')
        line=[xy(a,lids(a)[j],.108) for a in [(i/16-1)*.999 for i in range(33)]]
        g.line(line,lambda t:.025+(.155*pn(t,.6)+.111*t if j else .029+.051*t),ink if j else blend(ink,dark,.59),'ink',7,hint=Z,aspect=.56)
    for a,L in [(.76,.87),(.94,.62)]:
        p=xy(a,lids(a)[1],.098)
        g.stroke([p-X*s*.27,p+V((s*.56,-.22,.13)),p+V((s*L,-.6,.6))],lambda t:.017+.18*(1-t),ink,'ink',6,6)
    g.bone='head'
    def stroke(arr,r,col):
        path=curve([(x*s,0,z) for x,z in arr],19)
        g.line([(x,F(x,z)+.1,z) for x,_,z in path],r,col,'ink',8,hint=Z,aspect=.49)
    stroke([(center+half*a,lids(a)[1]+.39) for a in (-.81,-.49,0,.5,.88)],lambda t:.01+.053*pn(t),dark)
    brow=pick(c,[(1.47,12.52),(3.17,13.16),(4.97,13.35),(6.53,12.84),(7.78,12.25)],
              [(1.43,12.3),(3.86,12.97),(5.83,13.13),(7.68,12.62)],
              [(1.19,11.25),(2.69,11.5),(4.68,12.07),(6.43,12.65),(7.42,12.6)],
              [(1.32,11.44),(3.72,12.02),(6,12.82),(7.92,12.91)])
    stroke(brow,lambda t:.024+pick(c,.65,.379,.617,.42)*min(1,.48+t*5)*max(.012,1-t**1.61)**.6,
           pick(c,'743515','823519','371817','221c25'))

def expression(g,F,skin,dark):
    c=g.c
    width=pick(c,3.13,2.53,2.69,2.28)
    def mouth(t,u,off=.14):
        a=2*u-1
        z=pick(c,4.07,3.92,3.82,3.83)+pick(c,.65,.27,-.079,.091)*a*a
        z+=pick(c,.07,-.15,.085,.125)*a+.056*bell(abs(a)-.39,.27)
        z-=pick(c,1.53,.57,.052,.07)*max(.001,1-a*a)**.86*(1-t)
        x=a*width
        return V((x,F(x,z)+off+.071*pn(t),z))
    sx,_,h=headmap(c)((1,0,1))
    def lip(edge=None):
        return expressions.lips(width,lambda x:mouth(1,(x+1)/2).z,lambda x:mouth(0,(x+1)/2).z,sx,h-150,150,edge)
    g.bone=lip()
    g.grid(mouth,28,6,'5f1d23','ink',closed=False,reverse=True)
    if c in (Y,H):
        g.grid(lambda t,u:mouth(.62+t*.34 if c==Y else .24+.68*t,.062+u*.876,.208),
               24,3,'fff8ea','ink',closed=False,reverse=True)
        if c==Y:
            g.grid(lambda t,u:mouth(.07+.34*t,.16+u*.68,.21),19,3,'ee7772','ink',closed=False,reverse=True)
    for j in (0,1):
        g.bone=lip(j)
        g.line([mouth(j,i/28,.218) for i in range(29)],lambda t:.041+(.068 if j else .103)*pn(t,.58),
               ('5b2321' if c!=G else '471d19') if j else blend(dark,skin,.22),'ink',7,hint=Z)
    g.bone=lip(0)
    g.gem(mouth(0,.415,.26)-Z*.164,(.46,.046,.071),blend(skin,'fffde5',.57),'skin',9,5)
    g.bone='head'
    rng=random.Random(152)
    for s in [-1,1]:
        if c in (Y,H):
            for j in range(9 if c==Y else 4):
                x=s*rng.uniform(4.46,6.96)
                z=rng.uniform(6.78,7.93)
                r=rng.uniform(.04,.092)
                g.gem((x,F(x,z)+.03,z),(r,.04,r*.81),blend(skin,dark,.71),'skin',7,4)
        if c==G:
            for _ in range(144):
                x=rng.uniform(.08,8.32)
                z=.37+.54*x-.91*bell(x-4.65,2.5)+rng.uniform(-.79,1.23)
                if x>profile(rows_for_beard,z)[0]-.32: continue
                x*=s
                p=V((x,F(x,z)+.043,z))
                q=p+V((-.11*s,.031,-rng.uniform(.165,.37)))
                q.y=F(q.x,q.z)+.07
                g.rod(p,q,[.065,.012],blend('341b17','71412d',rng.random()),'hair',4)

rows_for_beard=[(0,.31),(.4,2.68),(1,4.26),(2,5.86),(3.4,7.42),(5.6,8.67)]
