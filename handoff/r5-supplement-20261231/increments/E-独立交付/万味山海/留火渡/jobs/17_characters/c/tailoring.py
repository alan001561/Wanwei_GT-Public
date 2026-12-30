"""Cross collars, brocade underbust bands and variable-cut radial cloth panels."""
from embroidery import *

BODY=[(78,16.73,10.64,-.56),(83,17.31,10.97,-.56),(88,16.44,10.23,-.34),
      (93,13.65,9.24,0),(98,12.29,8.77,0),(103,12.53,9.33,.15),
      (108,13.64,10.21,.46),(112,14.92,11.49,.93),(116,15.78,11.89,1.06),
      (119,15.89,11.07,.73),(123,15.68,9.76,.28),(126.7,16.73,8.32,0),
      (129,15.42,7.16,-.21),(131,9.61,5.71,-.39),(132.43,5.48,4.86,-.4),
      (134.9,4.53,4.61,-.28),(139,4.65,4.76,-.04),(142,5.13,5.03,.09)]

def body(g,c):
    i=c.i
    g.bone=torso
    def point(a,h,extra=0):
        r,d,off=profile(BODY,h)
        x=(r*c.waist+extra)*sin(a)
        front=cos(a)
        fold=bell(abs(x)-6.4,4.84)*bell(h-115.49,5.4)*max(0,front)
        return V((x,(d+extra)*front+off+fold*(.63 if i in (0,3) else 1.42),h))
    def surface(t,u): return point(u*tau,79+t*63)
    g.grid(surface,64,48,lambda t,u,p:blend('ffc8b8','ffe1cc',.75-.59*bell(p.z-136,3)),'skin',reverse=True)
    if i in (2,4):
        for s in [-1,1]:
            g.gem((12.68*s,-.18,126.24),(6.84,6.46,4.74),'ffdac6','skin',24,14)
    def torso_cloth(a,t):
        top=(132.42 if i in (0,1,3) else 120.16+1.91*abs(sin(a*2)))
        return point(a,81+(top-81)*t,.61+.19*sin(12*a+4*t))
    def dye(t,u,p):
        a=u*tau
        col=c.main if i in (1,3) else c.pale
        if i in (1,3) and cos(a)>0 and p.z>112:
            col=blend(col,c.pale,smooth((.72-(abs(p.x)/12)+(p.z-124)*.039)*3.1))
        k=.972+.038*cos(12*a+4*t)+.032*sin(21*a-3*t)-.143*bell(p.z-108,2.4)
        return tint(col,k)
    g.grid(lambda t,u:torso_cloth(u*tau,t),96,32,dye,'silk',reverse=True)
    def piping(fn,r,col,mat='gold',n=48):
        g.line([fn(j/n) for j in range(n+1)],r,col,mat,7)
    if i!=4:
        def collar(a,t):
            return point(a,129.62+t*(5.79-2.84*max(0,cos(a))**13),.96+.36*t)
        g.grid(lambda t,u:collar(tau*u,t),48,7,c.main if i in (1,3) else c.pale,'silk',reverse=True)
        piping(lambda t:collar(t*tau,1),.268,c.trim if i!=0 else c.dark)
        for s in [-1,1]:
            def lapel(f,u):
                a=s*(.94-1.72*f+.19*u) if i!=2 else s*(.076+1.14*f+.32*u)
                length=(31 if s==1 else 16.75) if i!=2 else 11.1
                if s<0 and i!=2: a=s*(.94-.956*f+.19*u)
                return point(a,131.32-f*length,1.34+.27*s)
            g.grid(lapel,7,24,c.dark if i==0 else c.pale if i==2 else c.main,'silk',closed=False,reverse=s<0)
            piping(lambda t:lapel(t,0),.237,c.trim if i!=3 else c.accent)
            piping(lambda t:lapel(t,1),.147,c.trim)
        for j in range(2 if i==3 else 1):
            p=point(-.05-.16*j,128.39-3.7*j,1.43)
            for s in [-1,1]:
                g.loop(p+X*s*1.22,1.22,.514,.182,c.trim,a=X,b=Z,k=14)
            g.gem(p,.538,LIGHT,'gold')
    if i in (2,4):
        for s in [-1,1]:
            piping(lambda t:point(t*s*1.64,120.11+1.93*abs(sin(t*1.64*2)),.931),.154,c.trim)
            piping(lambda t:point((.08+.93*t)*s,108+t*13,.962),.119,c.trim)
            if i==4:
                def stole(f,u):
                    a=s*(.76+.57*u+.516*f)
                    return point(a,131-f*38,1.51+u*1.62)+Z*1.32*(1-f)
                g.grid(stole,14,24,lambda t,u,p:blend(c.main,'ffd4c4',u*.69),'silk',closed=False,reverse=s<0)
                piping(lambda t:stole(t,0),.162,c.pale)
                for j in range(4): flower(g,stole(.23+j*.16,.33),1.33,c.pale,GOLD)
        if i==4:
            chain(g,[(-7,4,131),(-4,7,127.7),(0,9.5,126.22),(4,7,127.7),(7,4,131)],GOLD,13,.36)
            flower(g,(0,9.7,126.08),1.53)
            drop(g,(0,10.57,123.94),.642,SNOW)
    if i==0:
        for s in [-1,1]:
            p=point(s*.795,121,1.51)
            chain(g,[p,point(s*.53,119.61,1.48),point(0,117.46,1.78)],c.dark,8,.36)
            for j in range(4):
                g.gem(point(s*(.794+j*.087),120.51+2.12*j,1.41),1.38-.13*j,c.dark if j%2==0 else SNOW,'syrup')
            drop(g,p-Z*3.23,.863)
    if i==1:
        for s in [-1,1]:
            piping(lambda f:point(s*(1.044+.26*f),127.61-22.22*f,1.69),.879,c.dark,'leather')
    belt=(c.dark,c.dark,'cca675',c.dark,c.dark)[i]
    bottom=[94,93,96,93,99][i]
    top=[103,105,105,99,108][i]
    def sash(t,u):
        a=tau*u
        h=bottom+t*(top-bottom)+1.38*cos(2*a)+.54*sin(3*a)
        return point(a,h,1.93+.42*sin(t*pi))
    g.grid(sash,84,11,lambda t,u,p:blend(tint(belt,.63),belt,.4+.61*sin(pi*t)),'leather' if i==1 else 'silk',reverse=True)
    for j in [0,.11,.89,1]:
        piping(lambda u:sash(j,u),.211 if j in (0,1) else .087,c.trim,n=84)
    for j in range(14):
        p=sash(.5,j/14)
        a=tau*j/14
        flower(g,p,1.18,c.trim,LIGHT,4,normal=X*sin(a)+D*cos(a))
    return sash

def skirt(g,c,bottom,radius,colors,fold=14,amp=.09,arc=(-pi,pi),start=97,
          top=14.1,drop=0,mat='silk',trim=GOLD,phase=0,extra=0,sharp=0):
    """Angle, front cutaway, tucks and ridges share the same embroidery surface."""
    def cut(t,u):
        if callable(arc): lo,hi=arc(t)
        else: lo,hi=arc
        a=lo+(hi-lo)*u
        q=a+phase
        drift=.102*sin(q*3+t*2)*t
        wave=sin(q*fold+drift*4)+.322*sin(q*fold*2+.51)
        rear=(1-cos(a))*.5
        end=bottom(a) if callable(bottom) else bottom
        h=end-drop*rear+.97*sin(a*fold+1.2)+.59*sin(a*3)
        r=top+(radius-top)*t**(1.04+sharp)+extra*sin(t*pi)
        r*=1+amp*wave*t**.991
        return V((r*sin(a),r*(.731+.074*t)*cos(a)-.53-t**3*rear*drop*.144,
                  start+(h-start)*t))
    def fabric(t,u,p):
        col=colors(t,u,p) if callable(colors) else ramp(colors,t)
        k=.948+.038*cos(p.x*.73+t*9)+.014*sin(p.y*7+p.x*5)*sin(p.z*3)
        return tint(col,k)
    closed=not callable(arc) and arc==(-pi,pi)
    n=max(48,int(fold*10 if closed else fold*7))
    g.grid(cut,n,27,fabric,mat,closed=closed)
    for j,w in ((1,.196),(.967,.086)):
        g.line([cut(j,k/n) for k in range(n+int(not closed))],w,trim,'gold' if trim!=SNOW else 'silk',6,loop=closed)
    if not closed:
        for j in [0,1]: g.line([cut(k/32,j) for k in range(33)],.174,trim,'gold',6)
    return cut

def motifs(g,cut,amount,col,kind):
    for j in range(amount):
        u=(j+.5)/amount
        v=.843+.031*cos(j*2.217)
        p=cut(v,u)
        n=V((p.x,p.y,7)).normalized()
        if kind in (0,4):
            flower(g,p+n*.18,1.72 if kind==0 else 1.25,col,LIGHT,5 if kind==0 else 4,normal=n)
        if kind in (0,1,2):
            g.line([cut(v-.195*k/22,u+(.19*sin(k/5)+.011*k)/amount)+n*.12 for k in range(23)],
                   lambda t:.053+.081*(1-t),col,'gold',5)
        if kind in (0,1,4):
            g.line([cut(v+.052+.04*cos(k*tau/24)*(.2+k/18),u+.161*sin(k*tau/24)*(.2+k/18)/amount)+n*.136 for k in range(26)],.091,col,'gold',5)
        if kind==2:
            for sign in [-1,1]:
                g.line([cut(v-.09*k/10,u+sign*.24*(k/10)/amount)+n*.12 for k in range(11)],.086,col,'gold',5)
            g.gem(p+n*.39,(.55,.61,.89),SNOW,'syrup',7,5,flat=True)

def dress(g,c):
    sash=body(g,c)
    g.bone=lambda p:W('hips','hem',smooth((97-p.z)/18))
    i=c.i
    if i==0:
        skirt(g,c,30,36.8,['622f27','6f3324','a65224','f5b954'],12,.062,drop=5,mat='syrup',phase=.12,top=13.3,sharp=.52)
        skirt(g,c,lambda a:42+4*cos(a+.89),36.3,['2c1c27','35242e','251f2a'],18,.071,drop=7,trim='9c7354',top=13.8,extra=1.86)
        def border(t,u,p):
            return ramp(('cfae97',c.pale,'ffeeda','efe1ca',c.dark),t**2.63)
        panel=skirt(g,c,lambda a:54+7*sin(a*2+.77)+2*sin(a),37.6,border,10,.051,
                    arc=lambda t:(-.39-.68*t,2*pi-.39-.97*t),top=14.87,drop=10,extra=4.26)
        motifs(g,panel,13,c.trim,0)
        for s in [-1,1]:
            g.stroke([(s*9,6,96),(s*18,9,84),(s*29,9,66),(s*40,4,57),(s*46,-4,55)],
                     lambda t:1.73-1.34*t,c.dark,'silk',8,27,hint=Z,aspect=.18,twist=lambda f:s*f*1.73)
            drop(g,(s*46,-4,53.1),1.04)
        bow(g,(10.2,9.81,96),5.23,c.dark,c.pale,-.25)
        g.gem((0,12.21,99.27),(2.38,.75,2.46),GOLD,'gold',18,11)
        flower(g,(0,13.01,99.27),1.55,LIGHT)
    elif i==1:
        skirt(g,c,lambda a:38+6*abs(sin(3*a)),42,[c.dark,'801727',c.main,'751825'],8,.07,
              arc=lambda t:(.74+.59*t,tau-.74-.59*t),top=14.2,drop=6,extra=1.45)
        skirt(g,c,71.5,30,['9e6345','e1b891','ffebce'],13,.104,drop=4,phase=.19,extra=1.03)
        for j in range(8):
            a=j*pi/4
            panel=skirt(g,c,lambda u:76.7-7.62*(1-abs(sin((u-a)*4)))**2,32.89,
                        ['601729','91202b','b23138','8c1b29'],3,.031,
                        arc=lambda f:(a-.426+f*.068,a+.426-f*.068),top=15.04,drop=2,extra=2.28,phase=j)
            motifs(g,panel,2,c.trim,1)
        for s in [-1,1]:
            g.line([sash(.22+.52*j/20,s*(j/20-.5)*.48)+D*.33 for j in range(21)],
                   1.13,'652c27','leather',8,hint=Z,aspect=.34)
    elif i==2:
        skirt(g,c,lambda a:4.35+26*max(0,cos(a))**6,38.4,[c.pale,'fff5e9','fff0d8','f2c67b'],
              12,.063,arc=lambda f:(.07*f,-.07*f+tau),drop=1.09,sharp=.63,phase=.37,mat='syrup')
        skirt(g,c,lambda a:6.33+39*max(0,cos(a+.36))**7,43.2,[c.pale,c.pale,'fff2df','f5dbac'],
              12,.061,arc=lambda f:(-.41+.93*f**2,tau-.41-.34*f**2),top=14.55,drop=2,sharp=.7,mat='veil')
        for k in range(3):
            r=45.4-k*6
            def length(a): return 15.8+18*k+18*max(0,cos(a))**3-5*cos(a*6)
            panel=skirt(g,c,length,r,[c.dark,c.main,'a9d3d1','f9efd4'],10,.072,
                        arc=lambda f:(.21+f*f*(.77+.093*k),tau-.21-f*f*(.77+.093*k)),
                        top=14.91+k*.26,drop=7,trim=SNOW,extra=2.6,phase=k*.16,mat='veil' if k!=2 else 'silk')
            motifs(g,panel,11,LIGHT,2)
        for s in [-1,1]:
            g.stroke([(s*12,-5,98),(s*26,-10,80),(s*38,-11,61),(s*47,-6,51),(s*48,-4,42)],
                     lambda f:.11+5.4*sin(pi*f)**.75,lambda t,u,p:blend(c.main,'ffe8bb',t),'veil',10,28,
                     hint=X,aspect=.084,twist=lambda f:1.81*f*s)
    elif i==3:
        for j in range(2):
            skirt(g,c,52+j*11,36-j*1.2,['9b4d24','b45b22','de842b','ffcd68'],12,.096,
                  arc=lambda f:(.66+f*.43,tau-.66-f*.43),drop=12,phase=j*.19,mat='syrup',extra=1+j*1.88,top=13,sharp=.27)
        skirt(g,c,70.48,30.64,['ac3e55','df7080','ffacac'],16,.096,drop=3,trim='ffc4af',phase=.252,sharp=.24)
        def stripes(t,u,p):
            return c.pale if sin(tau*(u-.028)*6)>.48 else blend(c.dark,c.main,smooth(t*1.62))
        cut=skirt(g,c,76.36,33.81,stripes,12,.111,top=14.91,drop=4,trim=SNOW,extra=2.36)
        for j in range(12):
            g.line([cut(.886+.028*cos(k*pi/12),j/12+k/288) for k in range(25)],.105,SNOW,'silk',5)
        g.line([sash(.18,k/72)+Z*.23 for k in range(72)],.793,c.pale,'silk',9,loop=True)
        bow(g,(0,13,101.2),5.11,c.pale,GOLD)
        drop(g,(0,14.4,93.12),1.74,'d67412')
    else:
        skirt(g,c,31,34,['ffecdb','f4cb9d','c56a22','ec963c'],13,.11,top=13.86,drop=7,phase=.21,mat='syrup')
        def honey(t,u,p):
            k=t+.044*sin(33*u+.54)+.023*sin(56*u)
            return ramp((c.pale,c.pale,'fff2df','ffeacf','f8daba','cb641c','f09331'),clamp(k)**1.7)
        panel=skirt(g,c,lambda a:34+10*max(0,cos(a))**7,36.21,honey,15,.061,
                    start=101,top=14.47,drop=6,mat='syrup',extra=1.98)
        motifs(g,panel,17,LIGHT,4)
        for s in [-1,1]:
            def flap(f):
                angle=.95+.21*f
                return (angle,pi+.1) if s>0 else (-pi-.1,-angle)
            panel=skirt(g,c,lambda a:39-11*cos(3*a),44.6,[c.main,'ffb9ad','ffd5bb'],8,.061,
                        arc=flap,start=101,top=15.02,drop=5,extra=3,mat='veil',trim=c.main)
            for j in range(9):
                v=.49+.102*(j%4)
                u=.043+j*.11
                for factor in (.63,1):
                    g.line([panel(v+.048*factor*cos(k*tau/24),u+.029*factor*sin(k*tau/24)) for k in range(24)],
                           .116,c.main,'silk',5,loop=True)
        bow(g,(6.4,12.14,103.6),4.92,c.main,GOLD,-.21)
        flower(g,(6.4,13.62,103.6),2.04,GOLD)
        for j in range(3): flower(g,(-7+j*2.11,11.31+j*.53,104.76-j*.34),1.51,GOLD)
    for s in [-1,1]:
        g.bone='tassel'+side(s)
        start=sash(.04,s*.091).z
        pts=[(s*8,10.81,start),(s*13.8,12.12,start-6),(s*18.6,11.9,start-10.3),
             (s*23.7,8.95,start-11.16),(s*20.8,1.24,start-6)]
        chain(g,pts,SNOW if i in (0,2,4) else GOLD,16,.461)
        p=V(pts[1])
        if i==0:
            chain(g,[p,p+V((s*.9,1.8,-3)),p+V((s*2,3.1,-7))],SNOW,4,.82)
            tassel(g,p+V((s*2,3.1,-7)),1.72,SNOW)
        if i==1: tassel(g,p+V((s*.9,1.8,-3)),1.36,c.trim)
        if i==2:
            chain(g,[(s*4.42,12,start),(s*11.6,15,start-11),(s*22.8,10,start-16),(s*20.8,2,start-8)],SNOW,24,.385)
            drop(g,(s*11.6,15,start-13.6),.973,'8ac4c9')
        if i==3:
            a=V((s*6.34,12.91,94.67))
            b=V((s*18,23.88,78.3))
            g.stroke([a,(s*9.86,18.11,89.76),(s*13,21.71,83.84),b],.213,GOLD,'gold',6,16)
            for j,col in enumerate((c.pale,c.main,c.accent) if s>0 else ('c77b23',c.main,'d18b21')):
                g.gem((s*(9.86+j*2.46),18.97+j*1.84,89.74-3.76*j),2.19 if s>0 or j==1 else 1.54,col,'syrup',14,10)
            tassel(g,b,1.55,c.main)
        if i==4:
            q=V((s*12.61,17.67,73))
            chain(g,[(s*8,11.32,101),(s*10.71,14.49,87),q],SNOW,14,.442)
            flower(g,(s*10.7,14.9,87),1.84,GOLD)
            drop(g,q-Z*2,1.02)
