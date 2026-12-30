"""Relief embroidery, knotted silk, pearl strings and pendants."""
from cast import *

def flower(g,p,r,col=GOLD,center=LIGHT,count=4,normal=D,phase=.66):
    p=V(p)
    n=V(normal).normalized()
    x=orth(n,X)
    y=x.cross(n)
    for j in range(count):
        a=tau*j/count+phase
        h=x*cos(a)+y*sin(a)
        g.gem(p+h*(.526*r)+n*r*.096,(r*.324,r*.146,r*.484),
              lambda t,u,q:blend(tint(col,.73),col,smooth(t*1.45)),
              'gold' if col in (GOLD,LIGHT) else 'silk',8,5,axis=h+n*.145,hint=n.cross(h))
    g.gem(p+n*r*.273,r*.229,center,'syrup',9,6)

def bow(g,p,r,col,jewel=LIGHT,tilt=0):
    p=V(p)
    for s in [-1,1]:
        def at(x,z,d):
            return p+r*V((s*x*cos(tilt)-z*sin(tilt),d,z*cos(tilt)+s*x*sin(tilt)))
        g.stroke([at(.02,0,0),at(.57,.43,.04),at(.88,.46,.1),at(.96,.1,.17),at(.83,-.23,.14),at(.41,-.13,.01),at(0,0,0)],
                 lambda t:r*(.083+.113*sin(t*pi)),lambda t,u,q:blend(tint(col,.72),col,sin(pi*t)),
                 'silk',8,18,hint=Z,aspect=.53)
        g.stroke([at(.03,0,-.03),at(.17,-.52,.04),at(.48,-1,.08),at(.62,-1.42+.16*s,.15)],
                 lambda t:r*(.12+.075*t),col,'silk',7,9,hint=X,aspect=.27,twist=lambda t:.53*t*s)
    g.gem(p+D*.19*r,(r*.23,r*.19,r*.25),jewel,'syrup')

def drop(g,p,r,col='ed9130',mat='syrup'):
    p=V(p)
    g.line([p+Z*r*z for z in (-1.62,-1.48,-1.19,-.73,-.31,.39,1.04,1.48)],
           [r*x for x in (.12,.52,.86,1,.94,.6,.25,.13)],
           lambda t,u,q:ramp((LIGHT,col,tint(col,.62),col),t),mat,12)
    g.gem(p+Z*r*1.39,r*.326,GOLD,'gold',8,6)
    g.gem(p+r*V((-.34,.873,-.57)),(r*.135,r*.083,r*.28),SNOW,'spark',7,5)

def chain(g,ctrl,col=GOLD,n=8,r=.39,thread=.095):
    path=curve(ctrl,n*2)
    g.line(path,thread,GOLD,'gold',5)
    for j in range(1,n+1):
        g.gem(path[j*2],r if j%2 else r*.74,col if j%2 else LIGHT,'syrup',7,5)

def tassel(g,p,r,col):
    p=V(p)
    g.gem(p,r*.42,GOLD,'gold',9,6)
    for j in range(9):
        direction=X*cos(j*tau/9)+D*sin(j*tau/9)
        g.line([p+direction*r*.16,p+direction*r*.38-Z*r*1.57,
                p+direction*r*.74-Z*r*(3.21+.21*sin(5*j))],
               [r*.106,r*.21,r*.29],tint(col,.86+.14*(j%2)),'silk',6)
    g.loop(p-Z*r*.48,r*.42,r*.42,r*.125,GOLD,k=12)
