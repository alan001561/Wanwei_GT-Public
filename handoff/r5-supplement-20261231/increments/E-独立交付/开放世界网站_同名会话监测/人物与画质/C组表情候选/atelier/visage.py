"""Facial contour loft, painted blush, relief eyes, brows and lip modelling."""
from cast import *
import facial_c

def face(g,c):
    i=c.i
    g.bone='head'
    g.warp=c.head
    adult=[.2,1,.91,0,.7][i]
    jaw=[1.01,.94,.93,1.05,.96][i]
    # z, cheek width, depth radius, front plane
    sections=[(136,.24,.46,7.36),(136.28,1.47,2,7.94),(137.4,3.96,4.9,8.8),
              (139.6,6.87,7.9,9.53),(142.2,8.94,10.1,10.22),(145.25,9.83,11.39,10.39),
              (148.2,10.28,11.87,10.72),(151.5,10.32,11.66,10.74),(155,9.39,10.6,9.44),
              (158,6.92,7.68,6.71),(160.3,2.89,3.25,1.92),(160.72,.36,.46,-.83)]
    cuts=[]
    for k in range(len(sections)-1):
        for j in range(6):
            z,x,r,d=[spline(col,(k+j/6)/(len(sections)-1)) for col in zip(*sections)]
            cuts.append((z,x*(1+(jaw-1)*bell(z-140,4)),r,d-r))
    cuts.append((160.72,.36,.46,-1.29))
    def relief(x,z):
        h=abs(x)
        return ((.84+.62*adult)*bell(h,.91)*bell(z-142.48,.68)
                +(.62+.32*adult)*bell(h,.88)*bell(z-143.96,2.1)
                +.24*bell(h-1,.5)*bell(z-142.16,.46)
                +.35*bell(h,2.03)*bell(z-140.07,.86)
                +.22*bell(h,1.55)*bell(z-138.32,.61)
                +(.71-.21*adult)*bell(h-5.2,2.74)*bell(z-143,1.95)
                -.54*bell(h-4.1,2.45)*bell(z-146.27,1.82)
                +.23*bell(h-4,3.15)*bell(z-148.9,1.3))
    def depth(x,z):
        r,d,o=profile(cuts,z)
        return o+d*sqrt(max(0,1-(x/r)**2))+relief(x,z)
    def blush(t,u,p):
        x,y,z=abs(p.x),p.y,p.z
        base=blend('efac96',('ffebdc','ffdbbf','fff1e7','ffead7','ffe4d5')[i],smooth((y+5)/13))
        base=blend(base,'ff908d',.6*bell(x-5.93,2.37)*bell(z-143.49,1.4))
        base=blend(base,'ee827c',.5*bell(x,.92)*bell(z-142.53,.68))
        base=blend(base,'b1595b',(.4+.18*adult)*bell(x-4.8,2.43)*bell(z-147.76,1.03))
        base=blend(base,'ef8177',.49*bell(x,2.09)*bell(z-140.21,.83))
        return blend(base,'b45e51',.53*smooth((z-148)/6))
    g.lathe(cuts,blush,'skin',108,warp=lambda p,t,a:p+D*relief(p.x,p.z)*smooth(sin(a)*4))
    for s in (-1,1):
        g.gem((s*9.73,.06,143.83),(1.61,.93,2.63),'ffb9a5','skin',16,12)
        g.gem((s*10.26,.74,143.81),(.82,.44,1.64),'cf705f','skin')
        g.loop((s*10.22,.91,143.91),.85,1.8,.24,'ffcfb1','skin',b=Z,k=18)
        g.gem((s*.64,depth(.64,142.04)+.04,142.04),(.14,.083,.063),'c7796b','ink',8,5)
        eye(g,c,s,depth)
    g.gem((-.14,depth(-.14,142.7)+.05,142.7),(.19,.07,.106),'fff4db','spark',9,6)
    mouth(g,c,depth)

def eye(g,c,s,depth):
    i=c.i
    r=[2.93,2.94,2.93,3.03,2.92][i]
    height=[1.02,.694,.79,1.14,.88][i]
    rise=[.21,.57,.23,.04,.38][i]
    wid=[.586,.445,.493,.631,.525][i]
    low,high,edge=[
        ('a49288','322a3b','211e2a'),('f57c32','731823','380f1a'),
        ('78ede0','316383','1d3448'),('ffc253','843622','32121b'),
        ('ffe277','ba5724','4c191e')][i]
    def lids(a):
        m=146.01+rise*a
        f=max(.0001,1-a*a)**.69*height
        return m-1.38*f,m+1.88*f
    def point(a,z,d=0):
        x=s*(4.39+a*r)
        y=depth(x,z)+.093+.88*max(0,1-a*a-((z-146.21)/2.6)**2)
        return V((x,y+d,z))
    def almond(t,u):
        a=(u*2-1)*.999
        l,h=lids(a)
        return point(a,l+t*(h-l))
    close=facial_c.closing(4.39,r,lids,depth,s)
    g.bone=close('white')
    g.grid(almond,32,13,lambda t,u,p:blend('fffaf3','c38384',.7*smooth((t-.57)/.43)+.41*(2*u-1)**4),
           'ink',closed=False,reverse=s>0)
    off=-.078
    center=146.27
    rr=r*wid*1.143
    def iris(t,u):
        a=off+(u*2-1)*wid
        l,h=lids(a)
        w=rr*sqrt(max(.0001,1-(2*u-1)**2))
        l,h=max(l+.014,center-w),min(h-.01,center+w)
        return point(a,l+t*(h-l),.065)
    def pigment(t,u,p):
        x,z=2*u-1,(p.z-center)/rr
        dist=sqrt(x*x+z*z)
        col=blend(low,high,smooth((z+.81)/1.2))
        col=blend(col,LIGHT,.47*bell(dist-.71,.126)*clamp(-z*1.7))
        col=tint(col,1+.12*sin(atan2(z,x)*26)*bell(dist-.67,.22))
        return blend(col,edge,smooth((dist-.794)*5.1)+.92*smooth((z-.12)*2.2))
    g.bone=close('iris')
    g.grid(iris,32,24,pigment,'ink',closed=False,reverse=s>0)
    def glint(x,z,rx,rz,lift,col='fffaf2',m='spark'):
        def ring(t,u):
            a=off+wid*(x+rx*(.012+.988*t)*cos(tau*u))
            return point(a,center+rr*(z+rz*(.012+.988*t)*sin(tau*u)),lift)
        g.grid(ring,18,4,col,m,reverse=s<0)
    glint(0,.01,.382,.506,.13,'21101f' if i!=2 else '113047','ink')
    glint(0,-.32,.211,.137,.16,blend(low,edge,.55),'ink')
    glint(-s*.395,.281,.198,.163,.205)
    glint(s*.506,-.36,.111,.098,.2)
    glint(-s*.115,.46,.081,.066,.2)
    glint(-s*.607,-.365,.046,.041,.2)
    for j in [0,1]:
        g.bone=close('upper' if j else 'lower')
        arc=[point(a,lids(a)[j],.146) for a in [(.999*(x/18-1)) for x in range(37)]]
        g.line(arc,(lambda t:.034+.192*sin(pi*t)**.71+.134*t) if j else (lambda t:.012+.065*t+.053*t**5),
               '34171f' if j else '90403a','ink',8,hint=Z,aspect=.69)
    g.bone=close('upper')
    for j,a in enumerate([.653,.826,.959,.996]):
        p=point(a,lids(a)[1],.174)
        g.stroke([p-X*s*.21,p+V((s*.46,-.18,.14)),p+V((s*(.65+j*.183),-.71,.88-j*.108))],
                 lambda t:.018+.19*(1-t),'2f121c','ink',7,6,hint=Z,aspect=.71)
    g.bone=close('lower')
    for a in (.69,.83):
        p=point(a,lids(a)[0],.09)
        g.rod(p,p+V((s*.32,-.21,-.25)),[.066,.012],'65282b','ink',6)
    g.bone='head'
    def stroke(coords,rad,col):
        pts=curve([(x*s,0,z) for x,z in coords],20)
        g.line([(p.x,depth(p.x,p.z)+.115,p.z) for p in pts],lambda t:.014+rad*sin(pi*t)**.65,col,'ink',7,hint=Z,aspect=.52)
    stroke([(1.87,146.9),(3.7,146.54+1.89*height),(5.57,146.69+1.79*height),(7.27,147.02+rise)],.048,'b96860')
    tilt=[-.14,.35,-.33,-.43,-.5][i]
    stroke([(1.75,149.33-tilt),(3.39,149.88-tilt*.61),(5.19,150.24),(6.39,150.08),(7.94,149.08+tilt*.41)],.184,blend(c.hair,c.mid,.16))
    for j in range(3):
        x=5.47+j*.44
        stroke([(x,143.04+j*.06),(x+.31,143.61+j*.06)],.031,'ef9384')

def mouth(g,c,depth):
    i=c.i
    width=[1.7,2.03,1.85,1.84,1.96][i]
    smile=[.42,.105,.124,.35,.39][i]
    thick=[.16,.34,.261,.18,.25][i]
    opening=[.07,.125,.084,1.28,.086][i]
    def lip(x,t):
        f=max(.0001,1-x*x)**.8
        z=140.14+smile*x*x+.073*bell(abs(x)-.34,.22)+(.104*x if i==1 else 0)
        if t<0: z+=t*thick*f*1.41-opening*f
        elif t<=1: z-=(1-t)*opening*f
        else: z+=(t-1)*thick*f*(.78+.32*bell(abs(x)-.38,.29))
        h=x*width
        return V((h,depth(h,z)+.09+.18*f*(1 if 0<=t<=1 else abs(sin(t*2.64))+.28),z))
    def lips(edge=None):
        return facial_c.lips(width,lambda x:lip(x,1).z,lambda x:lip(x,0).z,edge=edge)
    g.bone=lips()
    for a,b,col in [(-1,0,'f8877e' if i!=1 else 'd44a50'),(0,1,'67202b'),(1,2,'ce605e' if i!=1 else 'a02f3e')]:
        g.grid(lambda t,u:lip((2*u-1)*.999,a+(b-a)*t),28,5,col,'skin',closed=False,reverse=True)
    if i==3:
        for a,b,col in [(.065,.46,'ff918e'),(.765,.981,'fff6ef')]:
            g.grid(lambda t,u:lip((2*u-1)*.834,a+(b-a)*t)+D*.053,21,4,col,'ink',closed=False,reverse=True)
    g.bone=lips(1)
    g.line([lip((x/14-1)*.999,1)+D*.062 for x in range(29)],lambda t:.016+.047*sin(pi*t),'892e38','ink',7)
    g.bone=lips(0)
    g.gem(lip(-.16,-.42)+D*.058,(.32,.041,.053),'ffe2cf','spark',10,5)
    g.bone='head'
