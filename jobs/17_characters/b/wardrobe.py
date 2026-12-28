"""B 组衣装。人体放样、袖口与握持同用 rig 中的关节坐标。"""
from ornaments import *
from rig import leg,joints,fingers,shaft

def boots(g,s):
    hip,knee,ankle=leg(g,s)
    suffix=side(s)
    g.bone=lambda p:W('shin'+suffix,'thigh'+suffix,smooth((p.z-43)/8))
    def axis(z):
        return ankle.lerp(knee,(z-9.7)/(47.41-9.7)) if z<47.41 else knee.lerp(hip,(z-47.41)/(81-47.41))
    profiles=[(10,3.36,3.83,0),(17,3.73,4.21,.12),(21,4.23,4.69,-.2),(26,4.89,5.36,-.94),
        (31,5.52,6.09,-1.19),(35,5.58,6.12,-1.1),(39,5.21,5.43,-.69),(43,4.98,5.29,.07),
        (46.4,5.16,5.51,.39),(48,5.23,5.61,.41),(51,5.26,5.88,.14),(54,5.48,6.27,-.24),
        (59,6.19,6.96,-.29),(63,6.59,7.57,-.42),(69,7.07,8.14,-.48),(78,7.71,8.47,0),(84,7.38,8.13,0)]
    def skin(t,u,p):
        c=blend('ffe6d4','ffa895',.46*bell(p.z-46,4.83)*max(0,sin(u*tau)))
        return blend(c,'c3786b',.65*smooth((p.z-g.choose(33,54,56,29))/17))
    cloth=g.id==2
    def stocking(t,u,p):
        c=blend('741e1a','ae4831',.52+.36*sin(u*tau))
        return blend(c,'62202a',smooth((p.z-52)/4))
    def section(rows,col,expand=0):
        g.lathe([(z,x+expand,d+expand,axis(z).y+y,axis(z).x) for z,x,d,y in rows],col,
                'silk' if expand else 'skin',22)
    section(profiles,skin)
    if cloth:
        section(profiles[:13],stocking,.117)
        p=axis(59)-D*.29
        for z in (-.31,.28):
            g.loop(p+Z*z,6.38,7.12,.21,GOLD)
        for d in (-1,1):
            g.stroke([p+D*7.2-Z*2.22,p+D*6.64+X*2.73*d-Z*.15,
                      p+D*5+X*4.76*d,p+D*2+X*6.19*d-Z*1],.236,g.trim,'gold')
        q=p+V((s*5.41,4.51,-2.1))
        tile(g,q,X,Z,D,1.67,1.46,1.22,g.pale,power=.61)
        drop(g,q+V((s*.93,0,-3.34)),.78,g.glaze)
    if g.id==1 and s==1:
        p=axis(35)-D
        g.loop(p,5.82,6.39,.47,g.main,'silk',k=28)
        for i in (-1,1):
            pts=[]
            for j in range(31):
                z=19+j*.532
                a=i*tau*(j/30-.38)+.87
                x,y,d=profile(profiles,z)
                pts.append(axis(z)+V(((x+.17)*cos(a),d+(y+.17)*sin(a),0)))
            g.line(pts,.54,g.main,'silk',7,hint=Z,aspect=.47)
        bow(g,p+V((5.3,3.16,0)),2.43,g.main)
    g.bone='foot'+suffix
    def boot(rows,c,m='silk'):
        def warp(p,t,a):
            p.x+=s*.125*max(0,p.y-ankle.y)
            return p
        g.lathe([(z,x,y,d+ankle.y,ankle.x) for z,x,y,d in rows],c,m,26,warp=warp)
    leather=g.choose('68793e','be435c','853824','b78455')
    boot([(0,3.32,3.43,-1.89),(.5,3.73,3.93,-1.93),(4.46,4.59,4.83,-1.81)],g.dark)
    boot([(0,4.63,5.86,10.82),(.53,5.12,6.44,10.62),(2.31,5.48,7.24,10.11)],g.dark)
    boot([(1.84,5.29,11.88,5.34),(2.13,5.59,12.19,5.34),(2.61,5.63,12.22,5.34)],g.trim,'gold')
    boot([(2.44,5.62,12.14,5.34),(3.83,5.76,12.04,5.35),(5.21,5.65,11.81,5.29),
          (6.41,5.37,11.05,4.91),(7.41,5.16,9.68,3.69),(8.31,4.86,8.62,2.61),
          (9.93,4.68,7.22,1.21),(11.83,4.5,5.76,.28),(13.53,4.49,5.21,.19)],
          lambda t,u,p:blend(leather,g.pale,.34*smooth((p.z-4)/7)))
    shaftcolor='8c3522' if cloth else g.pale
    def cuff(t,u):
        a=tau*u
        z=10+t*g.choose(13.61,10.6,11,15.2)+t**3*(2.18-5.24*max(0,sin(a))**4)
        r=4.57+.34*(2*t-1)**2+1.53*t**3
        return axis(z)+V((r*cos(a),(r+.95)*sin(a)+.25,0))
    g.bone=lambda p:W('foot'+suffix,'shin'+suffix,smooth((p.z-10)/5))
    g.grid(cuff,36,9,lambda t,u,p:blend(shaftcolor,leather,.83*(1-t)**2+.43*abs(cos(u*tau))**4),'silk')
    for height,r in ((1,.276),(.929,.111)):
        g.line([cuff(height,i/36) for i in range(36)],r,g.trim,'gold',6,hint=Z,loop=True)
    for k in (-1,1):
        g.line([cuff(i/16,.25+k*.115*(1-i/16)) for i in range(17)],.17,GOLD,'gold',6)
    p=cuff(.67,.25)+D*.38
    bow(g,p,2.68,g.dark if g.id==0 else g.main)
    g.gem(p+D*.49,.62,g.trim,'gold',9,6)
    g.bone='foot'+suffix
    q=ankle+V((1.39*s,12.57,-2.31))
    n=V((0,.64,.77))
    if g.id==0: stamp(g,q,1.84,n,X+Z*.93)
    elif cloth:
        for i in (-1,1):
            g.stroke([q+D*4.61-Z*3.61,q+D*3.93-Z*1.96+X*i*2.31,q+X*i*3.32-Z*.79,
                  q-D*2.29+X*i*1.42,q-D*1.21],.17,GOLD,'gold',5)
        g.gem(q-D*3+Z*.63,1.47,g.trim,'cake',13,8)
    else:
        flower(g,q,2.63 if g.id==1 else 1.57,n=n)
        if g.id==3: flower(g,p-X*2.61+Z*2,1.12,full=False)
    drop(g,ankle+V((s*5.29,1.33,4.51)),.83,g.glaze)

def bodice(g):
    g.bone=lambda p:W('chest','neck',smooth((p.z-129)/6)) if p.z<135 else W('neck','head',smooth((p.z-135)/5))
    g.lathe([(126,7.33,6.28),(131.36,5.23,5.72),(134,4.72,4.92),(139.64,4.65,5.04),(141,5.28,5.22)],
          lambda t,u,p:blend(SKIN,'d68d7b',smooth((p.z-133)/5)),'skin',28)
    g.bone=lambda p:W('hips','spine',smooth((p.z-93)/10)) if p.z<103 else W('spine','chest',smooth((p.z-103)/11))
    contours=[(91,14.88,11.56,0),(95,13.52,10.69,0),(101,12.31,9.98,.18),(105,12.52,10.18,.44),
        (109,13.67,10.88,.98),(112.5,14.88,11.86,1.37),(116.5,15.65,12.28,1.54),(119,16.16,11.88,1.29),
        (122,16.52,10.77,.93),(126.12,16.95,9.27,.19),(128.4,16.11,8.21,.04),(129.65,13.63,7.34,0),
        (130.51,10.02,6.41,0),(131.44,5.6,5.54,0)]
    bare=g.id in (0,1)
    if bare:
        g.lathe(contours[7:],SKIN,'skin',48)
    base=g.choose('fff5d9','fff2e4','ad3320','fff2dc')
    def fabric(t,u,p):
        c=blend(tint(base,.71),base,.53+.44*sin(tau*u)+.056*sin(14*tau*u+t))
        return blend(c,g.dark,.29*bell(p.z-105.11,3.71))
    g.lathe(contours[:9] if bare else contours,fabric,'silk',56)
    def top(x,z,h=.19,back=False):
        w,r,d=profile(contours,z)
        return V((x,d+(r*sqrt(max(.01,1-(x/w)**2))+h)*(-1 if back else 1),z))
    def collar(t,u):
        a=tau*u
        r=6.85-t*.88
        return V((r*cos(a),(r-.03)*sin(a),129.51+t*(5.67-2.19*max(0,sin(a))**7)))
    g.grid(collar,42,7,g.dark if g.id==2 else base,'silk')
    g.line([collar(1,j/42) for j in range(42)],.23,g.trim,'gold',6,loop=True)
    def ribbon(points,width,col,h):
        ctr=curve(points,26)
        def band(t,u):
            x,z=ctr[round(t*26)]
            x+=(2*u-1)*width
            return top(x,z,h+.19*sin(pi*u))
        g.grid(band,5,26,col,'silk',closed=False)
        for k in (0,1):
            g.line([band(j/26,k) for j in range(27)],.152,g.trim,'gold',6)
    if bare:
        for s in (-1,1):
            ribbon([(s*5.17,131.21),(s*6.63,127.6),(s*10.41,123.99),(s*14.53,120.21)],1.29,base,.47)
        g.loop((0,.93,122),16.54,10.76,.24,g.trim)
        bow(g,top(0,129.11,.78),3.45,g.dark if g.id==0 else g.main)
    if g.id==0:
        for s in (-1,1):
            ribbon([(s*13.67,121.86),(s*7.76,119.14),(s*.51,113.14),(-s*4.88,105.73)],
                   2.19,'aecb73' if s==1 else 'fbf2cf',.62+.22*s)
    if g.id==1:
        for s in (-1,1):
            for j in range(3):
                a=V((s*(.08+.24*j),-.14,.99)).normalized()
                p=top(s*(2.64+j*3.35),116.33-j*.7,.49)
                g.gem(p,(3.11,1.73,8.49),
                   lambda t,u,p:blend('fff2d9',blend('ef8b83','d97632',smooth((t-.83)/.14)),t*t),'cake',18,14,axis=a)
                g.stroke([p-a*3+D*1.44,p+D*1.74,p+a*5.27+D*1.35],.139,'e3936b','cake',5)
    if g.id==2:
        ribbon([(0,131.18),(-3.88,125.91),(-6,117),(-6.88,109.1),(-11.59,103.54)],.48,GOLD,.4)
        for z,x in ((130,0),(123.61,-4.83),(117,-6),(110.61,-6.53)):
            q=top(x,z,.82)
            for s in (-1,1): g.loop(q+X*s*1.57,.95,.63,.26,g.trim,b=Z,k=13,n=5)
            g.rod(q-X*1.08,q+X*1.08,.24,LIGHT,'gold',7)
    if g.id==3:
        ribbon([(0,131.14),(-3.87,126.81),(-12.91,119.51)],.54,g.trim,.56)
        for s in (-1,1):
            ribbon([(s*11.08,129.83),(s*10.24,123.81),(s*8.75,115.34),(s*5.81,105)],1.05,'dba35c',.46)
            for j in range(3):
                flower(g,top(s*(10.53+j*1.69),126.13-j*1.47,.91),1.34,turn=j,full=False)
        for j in range(5):
            flower(g,top(5.42-j*2.17,122.51-j*1.32,.65),1.23 if j!=2 else 1.69,turn=j,full=False)
    for s in (-1,1):
        for back in (False,True):
            if bare and not back: continue
            for level in (106.65,108.04):
                g.line([top(s*x,z,.25,back) for x,z in curve([(.11,level),(3.51,level+2.31),
                    (7.41,level+1.96),(10.91,level+4.42),(9.3,level+5.86),(8.49,level+4.66),(9.46,level+4.6)],23)],
                    lambda t:.032+.12*sin(pi*t),g.trim,'gold',5)
    belt(g)

def belt(g):
    c=g.choose('1a4a42','67253c','672016','926449')
    g.lathe([(95.4,14.46,11.84),(96.5,14.57,11.87),(99,13.87,11.2),
             (103,13.32,11.02),(105.24,13.68,11.47)],lambda t,u,p:tint(c,.95+.09*cos(tau*u*9)),'silk',48)
    for j in range(3):
        g.loop((0,0,95.65+j*4.62),14.51-.48*j,11.88-.25*j,.22 if j!=1 else .41,
              g.trim if j!=1 else tint(c,1.43),'gold' if j!=1 else 'silk',k=48)
    p=V((g.choose(-1.4,0,6.24,0),12.51,100.45))
    bow(g,p,5.77,g.choose(g.dark,g.main,GOLD,'af875c'))
    if g.id>0: flower(g,p+D*1.45,3.41 if g.id!=3 else 2.58,n=D,turn=.46)
    else: stamp(g,p+D*1.33,1.42,D,X+Z)
    if g.id==3:
        for i in range(6):
            q=p+V((cos(i*1.05)*3.62,1,sin(i*1.05)*2.45))
            leaf(g,q,(q-p)*1.36,1.56,'b1a875')
            flower(g,q+D*.9,1.87,n=D,turn=i*1.18)
    if g.id==2:
        for j in range(2):
            g.line([V(((14.51+.26*cos(i*.9))*cos(i*tau/80),(12.42+.24*cos(i*.9))*sin(i*tau/80),
                     98.21+1.52*j+1.08*sin(i*tau/40)+.29*sin(i*.9))) for i in range(80)],
                   .58,'9b3822','silk',7,loop=True)
    for s in (-1,1):
        g.bone='pendant'+side(s)
        x=g.choose(12,8,12,5.21)
        path=curve([(p.x,13.9,99.7),(s*x*.59,14.2,96.67),(s*x,16.43,91.21),
                   (s*(x+1.4),20.64,85.65),(s*(x+3.61),23.61,82.56+s)],21)
        g.line(path,lambda t:.27+.06*sin(t*54),c if g.id==2 else GOLD,'silk',7)
        for j in (4,9,15,20): g.gem(path[j],.57,LIGHT,'gold',8,5)
        q=path[-1]
        if g.id==0:
            for j in (6,8,10,12,14,16): g.gem(path[j],1.09,g.glaze,'syrup',9,6)
            stamp(g,q,2.08,D,X+.31*Z*s)
            g.rod(q-Z*2,q-Z*5,.21,GOLD,'gold',6)
            drop(g,q-Z*5.63,1.37,'f7cc5d')
        elif g.id==1:
            flower(g,path[9]+D,2.1,n=D)
            g.gem(q,.92,'811537','syrup',10,6)
            tassel(g,q-Z*.92,6.12,s*2.17,1.23,'af344c')
        elif g.id==2:
            tile(g,path[10]+D*1.27,X,Z,D,2.88,3.06,2.36,'ffdc98',power=.67)
            tassel(g,q,6.31,s*2.32,1.23,'9e2f18')
        else:
            flower(g,path[17],1.81,'fff4dc',count=5)
            tassel(g,q,6.81,s*1.34,.79,g.trim)
        g.bone='skirt'
        if g.id in (1,3,0):
            r=g.choose(2.43,4.54,1,3.79)
            x0=g.choose(39.41,58.1,30,51.63)
            z0=g.choose(43,82,40,61)
            strip=curve([(s*4.8,-13,99.41),(s*16.2,-19,99+s*2.3),
                   (.65*x0*s,-25,99+g.choose(-9,6,1,2)),(x0*s,-28,z0+14-s*8),
                   ((x0+4.8)*s,-17,z0-6*s),((x0+1.9)*s,-9,z0-8.74-s*4)],33)
            g.line(strip,lambda t:r*(.89+.19*sin(t*11))*(1-.95*t**9),
                lambda t,u,p:blend(g.choose('376e49','ef879c',g.dark,'ffe5b2'),g.pale,.58*sin(pi*t)+.33*cos(tau*u)**8),
                'silk',12,hint=Z,aspect=.087,twist=lambda t:s*(.18+2.81*t))
        if g.id==1:
            g.stroke([(0,-13,99),(s*11,-17,108),(s*18,-19,107),(s*18,-18,100),(s*11,-18,98),
                     (0,-14.2,99)],4.52,'ee91a7','silk',12,22,aspect=.21,twist=lambda t:1.31*t,hint=Z)

def hold(g,s):
    suffix=side(s)
    g.bone='hand'+suffix
    _,_,w,p,v=joints(g,s)
    a=shaft(g)[1]*s
    g.line([w-D*.91,w,w.lerp(p,.43)+v*.73,p-D*2.31+v*1.78,p-D*1.94+v*2.09,p-D*.72+v*2.43],
           [2.27,2.36,3.16,3.69,3.74,3.18],SKIN,'skin',18,hint=a,aspect=lambda t:.89-t*.54)
    g.gem(p-D*2.61+v*.65,(3.14,1.42,1.62),SKIN,'skin',15,9,axis=v,hint=a)
    for j,(name,ctrl) in enumerate(fingers(g,s)):
        path=curve(ctrl,15)
        r=[.859,.872,.829,.761,1.073][j]
        def pigment(t,u,q):
            c=blend('ffe3ce','ffad9f',.36*t+.16*sin(pi*t*3)**4)
            return blend(c,'d38072',.19*(bell(t-.33,.05)+bell(t-.66,.05)))
        def joint(t):
            b=[name+str(i+1)+suffix for i in range(3)]
            if t<.16: return W('hand'+suffix,b[0],smooth(t/.16))
            if t<.5: return W(b[0],b[1],smooth((t-.23)/.19))
            return W(b[1],b[2],smooth((t-.56)/.19))
        start=len(g.points)
        g.line(path,lambda t:r*(1.02+.057*sin(3*t*pi)**4-.21*t*t-.42*t**17),
              pigment,'skin',10,hint=a)
        for k in range(16):
            g.bindings[start+k*10:start+(k+1)*10]=[joint(k/15)]*10
        direction=(path[-1]-path[-4]).normalized()
        out=orth(direction,-v)
        q=path[-3]+out*r*.78
        g.gem(q,(.57*r,.119,.66*r),'ffc6b8','skin',9,6,w=joint(1),axis=direction,hint=direction.cross(out))
        g.gem(q+out*.107,(r*.18,.042,r*.33),'ffece0','skin',7,4,w=joint(1),axis=direction,hint=direction.cross(out))

def arms(g,s):
    suffix=side(s)
    shoulder,elbow,wrist,palm,_=joints(g,s)
    u=(elbow-shoulder).normalized()
    v=(wrist-elbow).normalized()
    def bind(p):
        if (p-shoulder).length<7.5:
            return W('chest','arm'+suffix,smooth(((p-shoulder).dot(u)+3.46)/7.12))
        return W('arm'+suffix,'forearm'+suffix,smooth(((p-elbow).dot((wrist-shoulder).normalized())+4.21)/9))
    g.bone=bind
    ctrl=[shoulder-u*3.59,shoulder,shoulder+u*4.16,shoulder.lerp(elbow,.51),elbow-u*4,elbow,elbow+v*4,
          elbow.lerp(wrist,.56),wrist-v*3,wrist+v*.72]
    g.line(curve(ctrl,29),lambda t:spline([3.3,5.44,5.64,4.76,4.22,3.78,3.91,3.53,2.84,2.32],t),
         lambda t,w,p:blend(SKIN,'ffb49c',.31*bell(t-.55,.15)),'skin',19,hint=X)
    def ring(p,axis,r,b,c,m='gold'):
        ax=orth(axis,X)
        g.loop(p,r,r,b,c,m,a=ax,b=axis.cross(ax),k=22,n=6)
    if g.id<2:
        ring(shoulder+u*9.74,u,5.47,.49,g.main,'silk')
        ring(shoulder+u*11.31,u,5.43,.22,g.trim)
        g.line([shoulder+u*10.81,shoulder+u*13.47,elbow-u*4,elbow],
               [5.36,6.11,6.27,5.89],g.pale,'silk',24)
        q=shoulder+u*13.1+D*5.38+X*s*2.27
        for i in (-1,1):
            leaf(g,q,(s*6.47,0,i*6.84),2.11,g.pale,D,'silk')
        if g.id==1:
            flower(g,q+D*1.07,3.39)
            for k in (-1,1): g.gem(q+V((k*2.63,.94,.53)),1.21,'681b36','syrup')
        else:
            stamp(g,q+D*1.12,1.65,D,X+Z*.73)
            for k in (-1,1): g.gem(q+X*k*2.21,1.29,g.glaze,'syrup')
    else:
        g.line(curve(ctrl[:6],18),lambda t:spline([4.19,6.33,6.81,7.03,7.69,6.28],t),
             lambda t,w,p:blend(g.pale if g.id==3 else 'a53222','fff6e0' if g.id==3 else '6c1919',.27+.23*cos(6*w*tau)),'silk',26)
        ring(shoulder+u*16.47,u,7.43,.29,g.trim)
        q=shoulder+u*9.01+D*6.72
        if g.id==3: flower(g,q,2.14,full=False)
        else: bow(g,q,2.66,g.trim)
    if g.id==2:
        g.line(curve([elbow-u*6.1,elbow,elbow+v*6,wrist-v*4.23,wrist],21),
               lambda t:spline([7.46,9.07,9.76,5.21,3.63],t),
               lambda t,w,p:blend('8b2718','bf4324',.51+.31*sin(7*tau*w+t*4)+.17*sin(19*t)),'silk',32,hint=X)
        g.line([wrist-v*6.1,wrist-v*5.6,wrist-v*1.22,wrist],[5.11,5.33,4.59,4.02],g.pale,'cake',22)
        for j,r in ((5.83,5.22),(.91,4.44)): ring(wrist-v*j,v,r,.68,g.glaze,'syrup')
    else:
        sleeve(g,s,elbow,wrist,v)
        g.bone='forearm'+suffix
        ring(wrist-v*1.18,v,3.01,.17,g.trim)
        a=orth(v,X)
        for j in range(14):
            q=wrist-v*1.19+(a*cos(j*tau/14)+v.cross(a)*sin(j*tau/14))*3.03
            g.gem(q,.49,g.trim if j%2 else g.main,'syrup',8,5)
    hold(g,s)

def sleeve(g,s,elbow,wrist,v):
    # The vented sleeve opens around the arm, with a longer outside edge.
    ax=orth(v,Z)
    ay=v.cross(ax)
    def cut(t,u):
        a=tau*u
        hanging=(.5-.5*cos(a))**1.37
        length=g.choose(18.51,23.41,9.31,28.16)
        along=elbow.lerp(wrist,t*.69)
        r=5.69+t*(2.44+1.06*cos(6*a+t*1.36))
        return (along+(ax*cos(a)+ay*sin(a))*r+V((s*.64,-.58,-1))*hanging*t**1.47*length
                +X*s*2.11*t*sin(a*3+.23))
    def dye(t,u,p):
        c=blend(g.pale,g.main,.11+.073*cos(6*tau*u+t))
        return blend(c,g.choose('b8d987','fa959e',g.main,'f2d392'),.61*smooth((t-.81)/.18))
    g.grid(cut,48,14,dye,'silk')
    for t,r in ((1,.34),(.942,.156),(.81,.11)):
        g.line([cut(t,i/52) for i in range(52)],r,g.trim if t>.92 else g.main,'gold',6,hint=X,loop=True)
    for i in range(5):
        u=.22+i*.132
        p=cut(.883,u)
        n=(p-elbow.lerp(wrist,.6)).normalized()
        if g.id==0:
            leaf(g,p,(s*1.89,-.3,1.91),.72,'91b76b',n)
        else:
            flower(g,p,1.36,g.main,n=n,full=False)

def dress(g):
    import drapery
    from props import badge
    for s in (-1,1):
        boots(g,s)
    drapery.skirts(g)
    bodice(g)
    for s in (-1,1):
        arms(g,s)
    badge(g)
