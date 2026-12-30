"""Curled petals, relief stamps, knotwork, rice sweets and pendants in local frames."""
from atelier import *

def leaf(g,p,v,w,c=GOLD,n=D,material='gold'):
    p,v=V(p),V(v)
    n=orth(v.normalized(),n)
    a=v.cross(n).normalized()
    def blade(t,u):
        f=.012+sin(pi*t)**.79
        return p+v*t+(a*(2*u-1)+n*(.41-.68*abs(u-.5)))*w*f
    g.grid(blade,4,7,lambda t,u,b:blend(c,LIGHT,.64*(1-abs(u*2-1))),material,closed=False)
    g.line([blade(i/7,.5) for i in range(8)],.051*w,LIGHT,material,5)

def flower(g,p,r,c=None,n=D,count=None,turn=0,full=True):
    p=V(p)
    n=V(n).normalized()
    a=orth(n,Z if abs(n.z)<.9 else X)
    b=n.cross(a)
    count=count or g.choose(8,5,6,4)
    c=c or g.choose('ffec9d','ff92a0','ffc06b','ffbf2f')
    for j in range(count):
        angle=turn+tau*j/count
        v=a*cos(angle)+b*sin(angle)
        h=n.cross(v)
        def petal(t,u):
            x=sin(tau*u)
            w=cos(tau*u)
            f=.014+sin(pi*t)**.61
            tip=t**5*(1-.09*bell(w,.25)) if count==5 else t**5
            return p+r*(v*(.095+.63*t+.265*tip)+h*(w*f*(1.45/count+.03))
                        +n*(.135*f*x+.09*w*w*f+.184*t*t+.016*j*t))
        def pigment(t,u,q):
            col=blend(tint(c,.68),c,smooth(t*2.1))
            return blend(col,'fff4cd',.6*smooth((t-.49)/.56)+.18*abs(cos(tau*u)))
        g.grid(petal,10 if full else 6,8 if full else 4,pigment,'silk' if full else 'gold',caps=True)
        if full and count<=5:
            st=p+n*r*.14
            end=p+n*r*.36+v*r*.26
            g.rod(st,end,r*.024,LIGHT,'gold',5)
            g.gem(end,r*.057,GOLD,'gold',6,4)
    g.gem(p+n*.17*r,(r*.202,r*.202,r*.139),GOLD,'gold',10,6,axis=n)

def bow(g,p,r,c,n=D):
    p=V(p)
    for s in (-1,1):
        ctrl=[(0,0,0),(.51,.08,.34),(.94,.08,.28),(1.03,0,-.046),
              (.86,-.09,-.36),(.58,-.16,-.31),(.15,-.1,-.016)]
        g.stroke([p+(X*s*x+n*d+Z*z)*r for x,d,z in ctrl],lambda t:r*(.091+.055*sin(pi*t)),c,
                 'silk',9,18,hint=Z,aspect=.64,twist=lambda t:s*t*2.45)
    g.gem(p+n*.055*r,(.22*r,.17*r,.28*r),tint(c,1.17),'silk',12,7)

def tassel(g,p,length,lean,w,c):
    p=V(p)
    g.gem(p,w*.68,GOLD,'gold',9,6)
    for i in range(10):
        v=(X*cos(i*tau/10)+D*sin(i*tau/10))*w
        g.line([p+v*.11,p-Z*w*.96+v*.31,
                p-Z*length*.62+X*lean*.36+v*.59,
                p-Z*length+X*lean+v*1.21+Z*(.128*sin(i*1.8))],
               [.12*w,.204*w,.31*w,.397*w],tint(c,.82+.027*i),'silk',5,hint=v)
    g.loop(p-Z*w*.79,.45*w,.45*w,.145*w,LIGHT,k=12,n=5)

def square(a,power=.34):
    def sign(v):
        return (1 if v>0 else -1)*abs(v)**power
    return sign(cos(a)),sign(sin(a))

def tile(g,p,a,b,n,rx,ry,h,col,m='cake',power=.31,detail=24):
    # a and b span the local top, h is the half thickness.
    p=V(p)
    k=1 if a.cross(b).dot(n)>0 else -1
    slices=[(-1,.845),(-.93,.937),(-.71,.989),(0,1),(.68,.99),(.92,.953),(1,.876),(1.007,.4)]
    def shape(t,u):
        z,r=slices[round(t*7)]
        x,y=square(tau*u,power)
        return p+(a*(rx*x)+b*(ry*y*k))*r+n*z*h
    g.grid(shape,detail,7,lambda t,u,q:tint(col,.83+.17*smooth(t*1.7)+.029*sin(u*44)),m,caps=True)

def stamp(g,p,r,n=D,a=X,detail=False):
    n=V(n).normalized()
    a=orth(n,a)
    b=n.cross(a)
    tile(g,p,a,b,n,r,r,.42*r,'c2ac55','cake')
    p=V(p)+n*.31*r
    tile(g,p,a,b,n,.98*r,.98*r,.27*r,'ffe795')
    p+=n*.282*r
    def rim(u):
        x,y=square(u*tau,.29)
        return p+(a*x+b*y)*(.81*r)
    g.line([rim(i/32) for i in range(32)],.046*r,'fff3b9','cake',6,loop=True)
    for j in range(8):
        v=a*cos(tau*j/8)+b*sin(tau*j/8)
        g.gem(p+v*(.391*r),(.117*r,.079*r,.29*r),'fff2b0','cake',10 if detail else 6,7 if detail else 4,axis=v,hint=n.cross(v))
        if detail:
            g.stroke([p+v*(.21*r)+n*(.066*r),p+v*(.39*r)+n*(.075*r),p+v*(.57*r)+n*(.067*r)],
                     lambda t:r*.017*(.05+sin(pi*t)),'ceb45b','cake',5,5)
    g.gem(p+n*.043*r,.118*r,'ffef9f','cake',10,6)

def drop(g,p,r,c):
    p=V(p)
    g.line([p+Z*2*r,p+Z*.78*r,p-Z*.12*r,p-Z*.63*r,p-Z*.92*r,p-Z*r],
           [r*.116,r*.61,r,r*.81,r*.49,.068*r],lambda t,u,q:blend(c,LIGHT,.34*t*t),'syrup',10)
    g.gem(p+V((-.36,.91,.07))*r,(.095*r,.058*r,.175*r),'fff1ce','spark',6,4)
