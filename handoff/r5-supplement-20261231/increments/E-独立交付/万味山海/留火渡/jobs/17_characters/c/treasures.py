"""Five culinary insignia, hairstyles, garment jewellery and hand-held implements."""
from embroidery import *

def pearl(g,p,r,col=SNOW):
    p=V(p)
    g.gem(p,r,lambda t,u,q:blend(tint(col,.74),col,smooth(t*1.69)),'syrup',18,12)
    g.gem(p+r*V((-.33,.826,.449)),r*.121,SNOW,'spark',8,5)

def sesame(g,p,r):
    p=V(p)
    pearl(g,p,r)
    g.gem(p+D*r*.847-Z*.16*r,(r*.512,r*.206,r*.499),'281923','syrup',16,12)
    g.stroke([p+D*r-Z*.24*r,p+D*r*1.08+X*r*.21-Z*r*.66,p+D*r+X*r*.06-Z*r*.89,
              p+D*r*.95-X*r*.58-Z*r],lambda f:r*(.26-.19*f),'361b20','syrup',9,13)
    g.gem(p+D*r*1.061-X*.19*r+Z*.083*r,r*.073,'aa7867','spark',8,5)

def pear(g,p,r,n=D):
    p=V(p)
    n=V(n).normalized()
    x=orth(n,X if n.y>=0 else -X)
    z=x.cross(n)
    def pt(u,v,b=0): return p+(x*u+z*v+n*b)*r
    def rim(a):
        return .775*sin(a)*(1-.37*cos(a)),cos(a)*1.14
    for b in [-.14,.14]:
        def cut(t,u):
            h,y=rim(u*tau)
            return pt(h*(.005+t*.995),y*(.005+t*.995),b)
        g.grid(cut,42,6,lambda t,u,q:blend('ffe3a4','fffade',smooth(t*2.32)),'silk',reverse=b<0)
        g.line([pt(*rim(j*tau/42),b) for j in range(42)],r*.052,'c5ab44','gold',6,loop=True)
    g.grid(lambda t,u:pt(*rim(tau*u),.14-t*.28),42,2,'cfbd50','syrup')
    for s in [-1,1]:
        g.gem(pt(.149*s,-.104,.16),(.065*r,.038*r,.167*r),'905020','leather',8,6,axis=z-x*s*.41,hint=x)
    g.stroke([pt(0,.92,.17),pt(.032,1.19,.17),pt(.181,1.42,.17)],.064*r,'8a5226','leather',7,8)
    g.gem(pt(-.213,1.18,.17),(.142*r,.042*r,.34*r),'98b492','silk',10,7,axis=x+z*.36,hint=z)

def walnut(g,p,r,n=D):
    p=V(p)
    n=V(n).normalized()
    x=orth(n,X)
    z=x.cross(n)
    def pt(a,b,h): return p+r*(x*a+n*b+z*h)
    g.gem(p,(r*.841,r*.57,r*1.01),'502222','leather',20,14,axis=z,hint=x)
    for s in [-1,1]:
        def half(t,u):
            h=(t-.5)*2
            w=(.025+.975*sin(t*pi)**.667)
            a=u*tau
            uneven=.028*sin(7*a+t*18)*sin(t*37+a*4)+.031*cos(a*10-t*13)+.043*sin(a*5)
            return pt(s*(.084+w*(.471+.468*cos(a)+uneven)),.583*w*(sin(a)+uneven),h*1.092)
        g.grid(half,34,25,lambda t,u,q:blend('7c341f','dc8c45',.61+.23*cos(u*tau*9+t*11)+.16*sin(52*t+u*28)),
               'leather',reverse=s<0,caps=True)
        for j in range(3):
            g.line([half(.075+.843*k/24,.133+j*.099+.019*sin(k*.81)) for k in range(25)],
                   r*.019,'803d21','leather',5)
        g.line([pt(.087*s,.12+.53*sin(k*pi/20)**.76,1.068*(k/10-1)) for k in range(21)],r*.038,GOLD,'gold',6)

def date(g,p,r,axis=Z):
    p=V(p)
    n=V(axis).normalized()
    x=orth(n,X)
    y=n.cross(x)
    def skin(t,u):
        a=tau*u
        k=r*(.04+.96*sin(t*pi)**.57)*(1+.045*sin(13*a+sin(t*11))+.032*cos(a*6-t*9))
        return p+(x*cos(a)+y*sin(a))*k+n*(t-.5)*r*3.02
    g.grid(skin,24,14,lambda t,u,q:blend('6a121f','c43123',.44+.31*sin(u*33+3*t)+.182*sin(t*13)),
           'syrup',caps=True)
    g.gem(p+n*r*1.51,r*.232,GOLD,'gold')

def crystal(g,p,r,col=SNOW,axis=Z):
    p=V(p)
    n=V(axis).normalized()
    g.line([p+n*r*h for h in (-1.09,-.27,.54,1.24)],[.018*r,.754*r,.691*r,.033*r],
           lambda t,u,q:ramp(('89bdcc' if col==SNOW else 'c57426',col,blend(col,SNOW,.37),SNOW),t),
           'syrup',6,flat=True,twist=lambda t:t*.26)

def holes(g,surf,count,lo,hi,col,mat,wall,thickness,ratio=.31):
    """Bridge an elliptical opening to each four-sided sector, leaving the hole empty."""
    for j in range(count):
        def ring(t,u,depth):
            a=tau*u+pi/4
            x,y=cos(a),sin(a)
            bound=.5/max(abs(x),abs(y))
            h=.5+y*((1-t)*ratio+t*bound)
            theta=tau*(j+.5+x*((1-t)*ratio+t*bound))/count
            return surf(theta,lo+(hi-lo)*h,depth)
        for depth in (0,-thickness):
            g.grid(lambda t,u:ring(t,u,depth),24,3,col,mat,reverse=depth<0)
        g.grid(lambda t,u:ring(0,u,-t*thickness),24,1,wall,mat)
    for h in (lo,hi):
        g.grid(lambda t,u:surf(tau*u,h,-thickness*t),count*12,1,wall,mat,reverse=h==hi)

def lotus(g,p,r,n=D):
    p=V(p)
    n=V(n).normalized()
    x=orth(n,X)
    z=x.cross(n)
    def surface(a,h,b):
        return p+r*((x*sin(a)+z*cos(a))*h+n*(.135+b))
    holes(g,surface,8,.212,1,'ffdea8','silk','ab6a36',.27,.321)
    for size in (.214,.997):
        g.loop(p+n*.136*r,size*r,size*r,r*.031,GOLD,a=x,b=z,k=42)
    g.loop(p-n*.136*r,r,r,r*.034,'d5934a',a=x,b=z,k=42)

def spoon(g,c,p,v,r,perforated=False):
    v=V(v).normalized()
    x=orth(v,v.cross(D))
    n=x.cross(v).normalized()
    def bowl(a,h,d):
        return p+r*(x*sin(a)*h*(1+.11*cos(a))+v*cos(a)*h*1.37+n*(.552*h*h+d-.37))
    lining='b77534' if c.i==4 else 'cb9967' if c.i==0 else 'fee8c5'
    lim=.631 if perforated else 1
    for b in [0,-.078]:
        g.grid(lambda t,u:bowl(tau*u,.004+(.996*t)*lim,b),72,9,
               lambda t,u,q:blend(lining,LIGHT,.68*t),'gold',reverse=b<0)
    if perforated:
        holes(g,bowl,18,.628,1,lining,'gold','844623',.078,.255)
    g.line([bowl(tau*k/72,1,-.029) for k in range(72)],r*.058,c.trim,'gold',9,loop=True)
    if c.i==0:
        sesame(g,p+n*r*.24,r*.652)
        g.stroke([p+x*r*.71,p+x*r*.46-v*r*.66,p-v*r*.93,p-x*r*.52-v*r*.71],
                 lambda t:r*(.027+.069*sin(pi*t)),'b8601e','syrup',9,15)
    if c.i==2:
        for j in range(9):
            a=j*2.41
            q=p+r*(v*cos(a)*.689+x*sin(a)*.397+n*.24)
            crystal(g,q,r*(.26+.078*sin(3*j)),SNOW if j%3 else 'ffc36f',v+x*.5*sin(a))
        crystal(g,p+n*r*.32,r*.49,SNOW,v+x*.36)
        g.stroke([p-v*r,p-x*r*.77,p-x*r*1.17+v*r,p-x*r*.62+v*r*2.22],
                 lambda t:.032+r*.156*sin(pi*t),lambda t,u,q:blend('82b9ca',SNOW,t),'syrup',7,16,hint=x,aspect=.44,flat=True)
    if c.i==4:
        flower(g,p-n*.24*r,.41*r,LIGHT,GOLD,4,n)
        g.stroke([p-v*r*1.41,p+x*r*.91-v*r*.53,p+x*r*1.32+v*r*.65,p+x*r*.58+v*r*1.85],
                 lambda t:.025+r*.111*sin(pi*t)**.7,LIGHT,'gold',6,24,hint=x,aspect=.31,flat=True)

def weapon(g,c):
    g.bone='staff'
    i=c.i
    v=c.axis
    x=orth(v,v.cross(D))
    n=x.cross(v)
    def at(h,a=0,d=0): return c.hand+v*h+x*a+n*d
    def band(h,r=1.64,w=.31,col=GOLD):
        g.loop(at(h),r,r,w,col,a=x,b=n,k=18)
    low=[-32,-34,-51,-89,-98][i]
    high=[92,26,34,12,14][i]
    wood=['6d412d','5c2823','fff2d8','c98c4c','daaa6a'][i]
    g.rod(at(low),at(high),1.38,lambda t,u,p:blend(wood,LIGHT,.18+.145*sin(u*31+7*t)),
          'leather' if i in (0,1) else 'syrup',18,hint=x)
    for a in (low+1,-7,7,high-1):
        band(a)
        band(a+.83,1.47,.156,BRONZE)
    if i==0:
        g.rod(at(13),at(72),1.44,GOLD,'gold',16)
        for h in (14,16,71,75,81,86,88): band(h)
        g.gem(at(83),(2.32,2.32,3.16),GOLD,'gold',16,10,axis=v)
        g.loop(at(-35),2.08,3.24,.834,GOLD,a=x,b=v)
        pearl(g,at(-35),1.55,'c07727')
        spoon(g,c,at(102),v,9.51,True)
        knot=at(93,-6.3)
        chain(g,[at(86),knot-Z*2,at(104,-9)],c.dark,13,.47)
        bow(g,knot,3.31,c.dark)
        for s in [-1,1]:
            tassel(g,knot+X*1.71*s-Z*(4+s),1.72,SNOW)
        drop(g,knot+X*3.22-Z*6,1.31)
    elif i==1:
        for j in range(12): band(-31+1.93*j,1.4,.214,'482226')
        g.gem(at(low),(4.16,2.38,4.03),GOLD,'gold',18,12,axis=v,hint=x)
        pearl(g,at(low,0,2.21),1.77,BRONZE)
        for s in [-1,1]:
            blade=[at(-34,s*1.93),at(-39,s*4.37),at(-48,s*5.21),at(-58,s*4.59),at(-67,s*2.69)]
            g.stroke(blade,lambda t:.035+(1-t**2.45)*1.97,GOLD,'gold',8,27,hint=x,aspect=.47,flat=True)
            g.stroke([p+n*.64 for p in blade],lambda t:.027+1.36*sin(pi*t),c.main,'syrup',8,21,hint=x,aspect=.45)
            for j in range(9):
                g.rod(at(-42-j*1.52,s*3.52),at(-43-j*1.52,s*2.44),[.63,.028],LIGHT,'gold',5)
        g.loop(at(34),9.3,9.3,.283,GOLD,a=x,b=v,k=42)
        date(g,at(34,4.03),3.5,v+x*.18)
        walnut(g,at(34,-2.52,1.06),5.35,n)
        chain(g,[at(11),at(15)-Z*9,at(23)],GOLD,9,.41)
        date(g,at(21)-Z*7,1.71)
    elif i==2:
        for s,length,r in [(1,44,8.66),(-1,59,5.76)]:
            spoon(g,c,at(length*s),s*v,r)
            for k in range(3): band(s*(length-r*1.38-k*.82),1.78)
            for j in (-1,1):
                g.stroke([at(s*(length-r*2.46)),at(s*(length-r*1.76),j*2.61),
                          at(s*(length-r*1.12),j*1.86),at(s*(length-r*.94),j*4)],
                         lambda t:.074+.73*sin(pi*t),GOLD,'gold',8,15)
        for sign in (-1,1):
            g.line([at(9+22*k/32,sign*1.43*sin(k*.23),sign*1.43*cos(k*.23)) for k in range(33)],.17,GOLD,'gold')
        drop(g,at(40,-8)-Z*3.91,1.22,'a9e1df')
        chain(g,[at(38,-5),at(40,-8)-Z*2],SNOW,5,.34)
    elif i==3:
        g.rod(at(12),at(58),[1.18,.124],GOLD,'gold')
        for h,r,col in [(19,6.73,'ed8797'),(31.4,6.13,SNOW),(41.72,4.62,'c5d77d'),(51.1,5.36,'91aa2a')]:
            pearl(g,at(h),r,col)
        g.rod(at(-89),at(-82),[2.76,1.38],'b2621d','syrup')
        pearl(g,at(-92),3.75,'dc7b17')
        drop(g,at(51)+V((-4,1,-6)),1.21)
        pearl(g,at(9)+V((-3,0,-3)),1.84,GOLD)
        chain(g,[at(10),at(9)+V((-3,0,-1.47))],GOLD,4,.27)
    else:
        for j in range(6):
            h=-13-15.54*j
            g.rod(at(h),at(h+2.31),[1.73,1.56],'bf7a3d','leather',16)
            band(h+.31)
        spoon(g,c,at(24.72),v,8.89)
        lotus(g,at(11,.03,1.69),3.38)
        lotus(g,at(-9,0,1.48),2.68)
        lotus(g,at(-104),6.31)
        g.rod(at(-110),at(-120),[2.01,.028],GOLD,'gold',10)
        flower(g,at(8,2.6,2),2.12)
        tassel(g,at(12,4.11)-Z*1.21,1.36,c.main)

def pins(g,c):
    g.bone='head'
    g.warp=c.head
    i=c.i
    for s in (-1,1):
        p=V((s*12.9,2.43,154.31))
        ear=V((s*10.54,1.06,141.91))
        if i==0:
            bow(g,p-Z*2.11,3.16,c.dark,SNOW,s*.26)
            for j in range(5):
                pearl(g,p+V((s*(j-2)*1.51,.16,.31*(j-2)**2)),1.53 if j%2 else 1.17,SNOW if j%2==0 else c.dark)
            for j in [0,1]:
                g.stroke([p,p+V((s*(2+j*2),0,-4)),p+V((s*(4+j*3),-2,-9)),
                          p+V((s*(6+j*3),-2,-16)),p+V((s*(8+j*3),-1,-19+j*3))],
                         lambda t:.62+.31*sin(t*pi),c.dark,'silk',8,17,hint=X,aspect=.19,twist=lambda t:t*1.2)
            chain(g,[p,p+V((0,1,-5)),p+V((s*.41,1,-9))],GOLD,7,.31)
            drop(g,p+V((s*.41,1,-10)),.72)
        if i==1:
            p=V((s*11.74,-1.63,156.4))
            for j in range(3):
                date(g,p+V((s*1.27*j,0,-1.51*j)),1.28,V((s*.91,.21,-.35-j*.31)))
            tassel(g,p+V((s*4.1,0,-4)),.92,c.trim)
            date(g,ear-Z*2.19+D*.73,1.24)
            pearl(g,ear-Z*4.46+D*.75,.61)
            drop(g,ear-Z*5.58+D*.73,.42,GOLD)
        elif i==2:
            p=V((s*10.69,7.22,156.12))
            pear(g,p,3.61,(s*.26,1,0))
            for j in range(3):
                crystal(g,p+V((s*(2.48+.73*j),-1,-1.56*j)),1.91,'d3f7ec',X*s+Z*(.83-j*.59))
            chain(g,[p-Z*2,p+V((s*2.7,.8,-8)),p+V((s*3.3,0,-13.6))],SNOW,9,.334)
            crystal(g,p+V((s*3.3,0,-14.4)),.71)
            drop(g,ear-Z*2,.91,'ccedeb')
            chain(g,[ear-Z*3,ear-Z*5.86],SNOW,4,.226)
        elif i==3:
            flower(g,p+Z*2.42,2.53,c.accent,SNOW,5)
            for j,col in enumerate((c.accent,SNOW,c.main)):
                pearl(g,p+V((s*(j+1.1),-.36,-2.27*j)),1.49,col)
            g.rod(p-Z*2.3,p+V((s*7,-1,-5.36)),.137,GOLD,'gold')
            pearl(g,p+V((s*7,-1,-5.36)),1.06,'e1781d')
            pearl(g,ear-Z*1.47,.963,c.accent)
            if s>0: flower(g,(8.34,7.87,153.44),1.24,c.pale,GOLD,4)
        elif i==4:
            p=V((s*8.42,6.13,161.35))
            pearl(g,p,1.91)
            g.rod(p,p+V((s*6,-.47,-1.72)),.145,GOLD,'gold')
            pearl(g,p+V((s*6,-.47,-1.72)),.57,GOLD)
            chain(g,[p,p+V((s*3,-.16,-5)),p+V((s*6,-.47,-1.72))],GOLD,11,.21)
            for j in range(5):
                q=V((s*(2.17+j*2.19),7.24-.16*j,163.2-.39*j*j))
                flower(g,q,1.04 if j%2 else 1.33,GOLD)
            flower(g,ear,1.21,GOLD)
            drop(g,ear-Z*2.39,.684,SNOW)
    if i==1:
        walnut(g,(1.71,-5,165.5),6.18)
        for s in [-1,1]:
            g.stroke([(0,-5,159.37),(s*5,-4,160.4),(s*8.66,-4,164.03)],
                     lambda t:.07+1.34*sin(t*pi),GOLD,'gold',8,11)
    g.warp=None

def heraldry(g,c):
    g.bone='hips'
    p=V((0,[-15.13,-15.54,-15.97,-20.63,-16.42][c.i],96))
    g.rod((0,-9,98),p+D*.96,2.43,c.dark,'leather')
    g.loop(p+D*.31,6.97,6.97,.48,c.dark,a=X,b=Z,k=42)
    if c.i!=4:
        g.gem(p+D*.81,(7.61,1.71,7.59),c.dark,'leather',32,11)
    else:
        g.gem(p+D*1.63,(7.61,1.31,7.59),c.dark,'leather',32,11)
    g.loop(p,8.21,8.21,.376,c.trim,a=X,b=Z,k=52)
    g.loop(p,7.54,7.54,.129,LIGHT,a=X,b=Z,k=46)
    for s in [-1,1]:
        chain(g,[(s*12,-5,99),(s*10,p.y*.85,95),p+X*7.73*s],c.pale,9,.462)
    if c.i==0:
        for x,z in [(-3,1),(0,3),(3,1)]: pearl(g,p+X*x+Z*z,2.19)
        g.lathe([(90.9,3.04,1.64,p.y),(91.63,3.41,1.96,p.y),(93.2,5.11,2.81,p.y),
                 (96,6.52,3.41,p.y)],c.dark,'leather',24)
        for h,r in [(96,6.53),(94.93,6.11),(90.99,3.12)]: g.loop((0,p.y,h),r,r*.54,.206,LIGHT)
    elif c.i==1:
        date(g,p+X*3.66,2.73,Z+X*.26)
        walnut(g,p-X*2.11-D*.41,4.56,-D)
    elif c.i==2: pear(g,p-D*.51,5.73,-D)
    elif c.i==3:
        g.rod(p-X*4.2+Z*6.48,p+X*4.8-Z*7.42,.39,GOLD,'gold')
        for j,col in enumerate((c.main,SNOW,c.accent)):
            pearl(g,p+(X*2.17-Z*3.46)*(j-1)-D,2.21,col)
    else: lotus(g,p,6.96,-D)

def details(g,c):
    pins(g,c)
    weapon(g,c)
    heraldry(g,c)
    i=c.i
    g.bone=torso
    if i==0:
        g.bone='hem'
        sesame(g,(7.45,27.4,64.76),4.93)
        g.stroke([(-3,27,63),(4,30,60),(12,28,60.7),(19,23,67)],.58,'b77335','syrup',8,14)
    if i==1:
        for s in [-1,1]:
            g.bone='arm'+side(s)
            p=V((s*18.21,4.15,125.5))
            g.gem(p,(8.3,3.5,8.8),GOLD,'gold',22,12)
            walnut(g,p+D*2.44,7.1,V((s*.34,1,.16)))
            for j in range(6):
                pearl(g,p+V((s*(j-2.5)*1.67,3.57,6.82-.49*(j-2.5)**2)),.425)
            g.bone='tassel'+side(s)
            date(g,(s*13.66,12.63,92),1.73)
            date(g,(s*16.19,14.22,87),1.52)
        g.bone='spine'
        walnut(g,(0,12.67,100),2.94)
        g.bone='hem'
        walnut(g,(18.6,13.7,89),4.81)
    if i==2:
        pear(g,(0,13.44,103),3.18)
        for j in range(9):
            crystal(g,((j-4)*1.28,12.57,99.44+.19*(j-4)**2),1.22,SNOW,Z+X*(j-4)*.21)
        for s in [-1,1]:
            g.bone='arm'+side(s)
            pear(g,(s*23,6.52,117.7),1.84)
    # Attached ribbons represent steam, syrup strands, frosting and drifting blossoms.
    g.bone='staff'
    location=[102,34,44,51,24.72][i]
    p=c.hand+c.axis*location
    for j in [0,1]:
        s=(-1 if i in (3,4) else 1)*(1 if j==0 else -1)
        def trail(t):
            return p+V((s*(4.51+3.09*sin(7*t+j)),.91+2.14*cos(t*6+j),6.55+12*t-j*4))
        if i in (0,1,2,4):
            g.line([trail(k/22) for k in range(23)],lambda t:.027+.87*sin(t*pi)**1.6,
                   SNOW,'mist',7,hint=X,aspect=.39,twist=lambda t:t*3.42)
        for k in range(3):
            q=trail(.12+k*.313)
            if i==1: crystal(g,q,.61,'d9934c',X*s+Z*.63)
            if i==2: crystal(g,q,.53)
            if i==4: flower(g,q,.78,GOLD)
            if i==3:
                for m in range(6):
                    g.gem(q+V((cos(m*2.44),.2*m,sin(m*2.44)))*.94,.101+.043*(m%3),c.main,'silk',6,4)
    if i==3:
        g.stroke([p-X*4,p-X*10-Z*6,p-X*10-Z*18,p-X*5-Z*24,p+X*2-Z*29],
                 lambda t:.033+.123*sin(t*pi),c.pale,'silk',6,26)
