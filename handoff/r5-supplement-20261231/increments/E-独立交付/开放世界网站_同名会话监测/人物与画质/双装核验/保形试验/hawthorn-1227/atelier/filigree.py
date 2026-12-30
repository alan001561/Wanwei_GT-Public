"""Orchard motifs, knots and pulled sugar."""
from atelier import *

def haw(g,p,r,detail=0):
    p=V(p)
    def glaze(t,u,q):
        red=blend('731434','da2d3a',.27+.72*sin(pi*t)**2)
        red=blend(red,'ffb043',smooth((.335-t)/.33))
        red=blend(red,'ff9585',.35*bell_curve(t-.8,.132))
        return tint(red,.944+.054*cos(3*tau*u+4*t))
    n,k=[(12,8),(20,12),(34,22)][detail]
    g.gem(p,(r,r,r*1.016),glaze,'syrup',n,k)
    unit=V((-.416,.721,.552)).normalized()
    g.gem(p+unit*r,(.116*r,.046*r,.011*r),'ffd99d','syrup',15,7,axis=unit)
    if detail:
        unit=V((-.636,.72,.284)).normalized()
        g.gem(p+unit*r,(.023*r,.019*r,.009*r),'fff4dd','spark',9,5,axis=unit)
        for i in range(5):
            x=cos(i*tau/5)*r*.131
            y=sin(i*tau/5)*r*.131
            g.gem(p+V((x,y,r*.99)),(.09*r,.066*r,.06*r),'68212b','ink',6,4)
        g.rod(p+Z*(.97*r),p+V((.081*r,0,1.14*r)),.046*r,'79502a','silk',6)
    if detail==2:
        for h in (0,1,2):
            def glimmer(t):
                a=2.61-.44*h+.22*t
                b=.12+.43*h+.25*t
                return p+V((cos(a)*cos(b),sin(a)*cos(b),sin(b)))*r*1.005
            g.line([glimmer(i/7) for i in range(8)],lambda t:r*(.002+.013*sin(t*pi)),
                   'ffb6a1','syrup',4,caps=False)
        for j in range(17):
            a=j*2.4
            z=sin(j*14.61)*.51
            v=V((cos(a)*sqrt(1-z*z),sin(a)*sqrt(1-z*z),z))
            g.gem(p+v*r,(.018*r,.014*r,.01*r),'ffba89','silk',5,3,axis=v)

def bell_curve(t,width):
    return exp(-(t/width)**2)

def leaf(g,p,direction,width,normal=D,col=GOLD):
    p,v=V(p),V(direction)
    n=orth(v.normalized(),normal)
    a=n.cross(v).normalized()
    def fn(t,u):
        f=sin(pi*t)**.82
        return p+v*t+a*((2*u-1)*width*(f+.008))+n*(width*(.48-abs(u-.5))*.72*f)
    g.grid(fn,4,7,lambda t,u,q:blend(col,LIGHT,(1-abs(2*u-1))*.97),'gold',closed=False)
    g.rod(p,p+v,.051*width,LIGHT,'gold',5)

def tassel(g,p,length,lean=0,width=1.,c='e63135'):
    p=V(p)
    g.gem(p,.82*width,GOLD,'gold',9,6)
    g.gem(p-Z*width,(width*.64,width*.64,width*.46),BRONZE,'gold',8,5)
    for i in range(7):
        v=V((cos(i*tau/7),sin(i*tau/7),0))*width
        g.line([p-Z*width+v*.21,p-Z*width*1.86+v*.41,
                p-Z*length*.61+X*lean*.32+v*.74,
                p-Z*length+X*lean+v*1.4+Z*(.174*sin(i*1.8))],
               [.18*width,.27*width,.47*width,.69*width],tint(c,.8+.04*i),'silk',5,hint=v)

def knot(g,p,size,back=False,c=GOLD,petals=5):
    p=V(p)
    n=-D if back else D
    for j in range(petals):
        a=j*tau/petals
        x=X*cos(a)+Z*sin(a)
        z=Z*cos(a)-X*sin(a)
        pts=[p+(x*(sin(i*tau/12)*.228)+z*(.48+.38*cos(i*tau/12))+n*(.075*sin(i*tau/6)))*size for i in range(12)]
        g.line(pts,size*.078,c,'gold' if c==GOLD else 'silk',5,hint=n,loop=True)
    g.gem(p+n*size*.04,(.24*size,.18*size,.24*size),LIGHT,'gold',10,6)
    g.gem(p+n*size*.19,size*.139,'b71124','syrup',9,5)

def pins(g,winter):
    g.bone='head'
    for s in (-1,1):
        anchor=V((s*(11.2 if winter else 14.6),5.21,153.7 if winter else 151.18))
        axis=V(((.41 if winter else -.38)*s,-.21,.9)).normalized()
        r=1.78 if winter else 1.62
        g.rod(anchor-axis*(3.9 if winter else 5.23), anchor+axis*(r*7.72),.285,GOLD,'gold',9)
        for i in range(4):
            haw(g,anchor+axis*(i*r*1.91),r*(1.06-.031*i))
        if winter:
            for x,z in [(6.8,3.61),(6.01,1.12),(2.71,8),(4.89,6.69)]:
                leaf(g,anchor-D*.9, (x*s,-.4,z),1.37)
            q=anchor-axis*3.16
            g.stroke([q,q+V((s*1.26,0,-1.74)),q+V((s*4.4,-.28,-3.3))],.181,RED,'silk',6,7)
            q+=V((s*4.4,-.28,-3.3))
            g.gem(q,.72,LIGHT,'gold',8,5)
            g.line([q-Z*.71,q-Z*3.14,q-Z*4.21],[.21,1.43,.1],'e73133','syrup',8,flat=True)
        else:
            g.rod(anchor-axis*1.83-D*2.3,anchor+V((8*s,-3,-5)),.21,GOLD,'gold',7)
            q=V((s*10.51,2.81,140.8))
            g.rod((s*10.21,1,141.96),q-Z*1.4,.136,GOLD,'gold',7)
            haw(g,q-Z*1.86,1.48)
            g.line([q-Z*3.18,q-Z*3.69,q-Z*5.33],[.22,.37,.65],GOLD,'gold',8)
            q=V((s*14.71,-9.6,150.61))
            knot(g,q,3.63,True)
            for j in (-1,1):
                g.stroke([q,q+V((j*1.51,-.91,-4)),q+V((s*2+j*3,-2,-12)),q+V((s*5+j*5,-4,-19+j*3))],
                         lambda t:.56-.28*t,GOLD,'gold',6,12,aspect=.31)
