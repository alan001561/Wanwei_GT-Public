"""Crown, sculpted locks and food-specific hair ornaments."""
from ornaments import *

def mane(g):
    g.bone='head'
    dark,mid,lit,tip=g.choose(
        ('253c33','627f4d','bbcc87','fff4df'),
        ('8b394f','e9879b','ffbaab','fff0cf'),
        ('390f14','76291c','b95421','ffd87d'),
        ('99653d','f6e4cb','fffff3','f2ae36'))
    def cap(t,u):
        a=tau*u
        theta=.008+t*(1.867-.568*sin(a)-.098*max(0,sin(a))+.02*cos(a*13))
        return (11.36*sin(theta)*cos(a),-1.21+12.64*sin(theta)*sin(a),149.04+13.15*cos(theta))
    g.grid(cap,66,20,lambda t,u,p:blend(dark,mid,.39+.15*cos(tau*u*22+t*4)),'hair',reverse=True)
    def lock(s,ctrl,r,flat=.55,turn=0,fade=.68,shine=1,k=20,hint=X,n=12):
        path=curve([(x*s,y,z) for x,y,z in ctrl],k)
        def shade(t,u,p):
            band=.55+.45*sin(pi*t)**.68
            col=blend(dark,mid,band)
            col=blend(col,lit,.19+.2*sin(pi*t)+.119*cos(tau*u*3.0+2*t))
            col=blend(col,tip,fade*smooth((t-g.choose(.26,.22,.39,.32))/.56))
            sheen=.19*bell(t-.398,.065)+.078*bell(t-.35,.143)
            return tint(blend(col,'fff6df',sheen*shine),(.93+.074*sin(u*tau*4+.98*t)+.041*cos(u*tau*2-1.1))*shine**.34)
        def rad(t):
            return max(.018,r*(.43+.71*sin(pi*t**.83)**.69)*(1-.94*t**3))
        g.line(path,rad,shade,'hair',n,hint=hint,aspect=flat,twist=lambda t:s*t*turn)
    # Layers on the back of the skull end at the nape.
    for i in range(15):
        angle=pi*(.985+(i+.21)/14.38)
        ctrl=[]
        for j in range(8):
            t=j/7
            a=angle+(.12+.027*cos(i))*sin(t*pi)
            theta=.085+2.39*t+.083*t*cos(i)
            ctrl.append((11.49*sin(theta)*cos(a),-1.28+12.89*sin(theta)*sin(a),149.12+13.38*cos(theta)))
        lock(1,ctrl,1.84+.22*cos(i),.48,.11,.19 if g.id!=3 else .65,.91+.05*sin(i),17,
             V((-sin(angle),cos(angle),0)),10)
    fringe(g,lock)
    if g.id==2: ponytail(g,lock,dark)
    elif g.id==3: crown(g,lock,mid)
    else: twin(g,lock,mid)
    pins(g)

def fringe(g,lock):
    part=g.choose(-1.08,.58,2.6,-2.86)
    for s in (-1,1):
        lift=g.choose(.07,.33,-.53,1.08)*s
        if g.id==2: lift+=1.24
        for i in range(4):
            x=i*.83
            lock(s,[(part*s,1,162.08), (3.31+x,5.6-i*.9,160.9-i*.15),
                    (7.6+x*.79,8.7-i*1.23,157.72-i*.39),(9.5+x*.55,7.52-i*1.38,152.85),
                    (10.1+x*.43,6.57-i*1.34,147.53),(9.5+x*.41,6.68-i*1.29,144.12),
                    (7.05+x*.68,8.01-i*1.39,142.23+lift+i*.35)],
                 1.82,.59,-s*.52,.95 if i<2 else .46,1.07-i*.035,19,V((.66*s,.75,0)),10)
        for i in range(3):
            e=i*1.48
            lock(s,[(part*s,.79,162.33),(2.22+e,6.93-i*.94,160.56),
                   (4.9+e,10.1-i*1.14,156.77),(6.47+e,10.16-i*1.36,153.73-i*.63),
                   (8.23+e,8.89-i*1.65,150.98+lift-i*.89),
                   (10.21+e,7.12-i*1.21,150.6+lift-i*.82),
                   (11.39+e,6.62-i*1.06,151.21+lift-i*.69)],
                 2.23-i*.17,.62,.48,.92,1.06-.055*i,22)
        lock(s,[(part*s,1.89,162.36),(4,7.93,159.53),(7.08,10.76,154),(9,9.71,150.12+lift),
                (11.08,8.16,149.46+lift),(13.93,6.9,151.31+lift)],.32,.68,.5,.97,1.3)
    direction=g.choose(1,-1,1,1)
    for i in range(3):
        h=(i-1)*1.58
        tip=g.choose(2.69,2.28,4.16,1.71)+h
        z=g.choose(148.11,148.65,150.34,147.94)+abs(h)*.54
        lock(direction,[(part*direction,2.86,162.4),(h*.46-.39,7.74,160),
              (h*.82-.43,11.14,156.72),(h,12.21,153.1),
              (tip-1.31,12.04-.19*h,150.06+abs(h)*.59),(tip,11.41-.21*h,z)],
              2.39-i*.18,.46,-.4,.92 if g.id!=2 else .37,1.11-i*.09,21)
    lock(-direction,[(0,4.2,162),(.81,8.93,159.49),(1.42,11.94,157.64),(1.15,13.29,154.5),(-.23,13.34,152.6),
           (-2.65,12.74,151.76),(-4.4,11.89,152.1)],g.choose(.34,1.33,.41,.55),.44,.33,.94,1.36)

def coil(g,lock,s,x,y,z,r,c,petal=False):
    g.gem((s*x,y,z),(r,r*.99,r*1.02),c,'hair',22,15)
    for i in range(9):
        path=[]
        for j in range(9):
            t=j/8
            a=tau*i/9+1.94*t
            f=sin(t*pi)
            path.append((x+r*(f*cos(a)+.27*cos(t*pi)),y+r*f*sin(a),z+r*(1.068*cos(t*pi)+.06*sin(a))))
        lock(s,path,r*(.47 if petal else .394),.62,.73,.84 if petal else .33,.91+.1*cos(i),17,
             V((cos(a-1.4)*s,sin(a-1.4),.4)),10)
    if petal:
        for j in range(5):
            a=j*tau/5
            v=V((cos(a)*s,.11,sin(a))).normalized()
            p=V((x*s,y+r*.54,z))+v*.83*r
            g.gem(p,(r*.52,r*.49,r*.71),lambda t,u,p:blend('ec8285','ffedc6',t*t),
                  'cake',12,9,axis=v,hint=v.cross(D))

def twin(g,lock,c):
    for s in (-1,1):
        coil(g,lock,s,11.67,-3.71,157.51+.38*s+1.21*g.id,5.31 if not g.id else 5.98,c,g.id==1)
        g.bone=lambda p:W('head','tail'+side(s),smooth((149.3-p.z)/10))
        for i in range(4):
            lock(s,[(11.92,-3,155),(13.19+i*.4,-4,149.33),(17.36+i*.74,-3,144.42),
                 (17.17+i*.86,-2,140.39-i*.58),(14.42+i*.76,-1.77,140.21-i*.56),
                 (12.73+i*.17,-1,143.13),(12.67,0,146.32)],1.24,.65,1.11,.86,1+.09*cos(i),20)
        if not g.id:
            falling(g,s,lock,False)
        else:
            lock(s,[(10.21,1,144),(9.42,4.1,140),(10.43,5.76,137.19),
                (9.12,6.11,136.22),(7.92,6.71,135.19),(7.39,7.48,135.47)],.89,.47,.91,.98)
        g.bone='head'

def falling(g,s,lock,long):
    def weights(p):
        if p.z>132: return W('head','tail'+side(s),smooth((146-p.z)/11))
        return W('tail'+side(s),'curl'+side(s),smooth((132-p.z)/13))
    g.bone=weights
    for i in range(6 if long else 3):
        j=i-2
        d=-9.7+.78*j
        x=(33 if long else 25)+2.03*i+2*s
        y=(98 if long else 111)+i*1.76-3*s
        lock(s,[(8,-5,151),(9+j,-7,139),(13+j,d,131),(23+j*2,d-3,124),
             (x-3,d-4,119),(x,d-3,y+4),(x-2,d-1,y),(x-8,d,y-1),(x-11,d,y+4)],
             3 if long else 2.25,.58,1.48,.96,.95+.04*i,31)
    if long or s==1:
        lock(s,[(9,0,146),(9.7,3.51,139.41),(9.61,7.01,133),(7.64,10.82,126.36),
             (8.34,13.2,119.31),(11.72,13.85,116),(13.29,13.31,117.17)],1.69,.49,.54,.95,1.06,22)
    g.bone='head'

def crown(g,lock,c):
    coil(g,lock,1,.46,-5.32,161.04,6.69,c)
    for s in (-1,1):
        for j in range(3):
            coil(g,lock,s,7.14+j*2.55,-4.33,161.9-j**1.44*2.09,3.15,c)
        for i in range(2):
            lock(s,[(11,-2.4,156),(14.2+i,-3,150.89),(15.21+i,-3.22,146),
                (12.53,-2,144.54-i),(10,-1.7,146)],1.96,.71,.52,.98)
        falling(g,s,lock,True)

def ponytail(g,lock,c):
    g.gem((2,-8,160.32),(5.11,4.96,4.81),c,'hair',20,14)
    for i in range(15):
        j=i-7
        s=1 if j>=0 else -1
        def weights(p):
            if p.z>132: return W('head','tail'+side(s),smooth((157-p.z)/16))
            return W('tail'+side(s),'curl'+side(s),smooth((132-p.z)/17))
        g.bone=weights
        y=-20+4.31*sin(i*2.47)
        z=85+3*cos(i*2.1)+.37*j*j
        x=37+2*j
        lock(1,[(1,-7,160),(5+.31*j,-10,165+.41*j),(11+.7*j,-15,166+.31*j),
               (19+j,y+2,158+j*.36),(22+j*1.22,y,143),(26+j*1.32,y-5,132),
               (39+j*1.37,y-8,124+.36*j),(47+j*.99,y-5,115+.29*j),
               (46+j,y-5,105+.41*j),(x,y-2,z+6),(x-3,y,z),
               (x+2,y+1,z-2),(x+6,y+2,z+1),(x+4,y+2,z+6)],
             3.75 if i%4 else 1.29,.67,.42*j,.96,.89+.16*(i%3),47,X,12)
        if i in (2,6,12):
            lock(1,[(1,-7,162),(8,-11,168),(13+j,-13,166),(19+j,-14,161),
                    (25+j,-15,161.8),(26+j,-15,164.2)],.81,.57,.33,.97,1.17)
    g.bone='head'
    bow(g,(1,-2,161.7),7.71,'9b3522')
    flower(g,(1,-.47,162.45),2.88,GOLD,count=6)

def pins(g):
    g.bone='head'
    for s in (-1,1):
        c=V((12.35*s,4.14,155.14))
        n=V((.31*s,1,.11)).normalized()
        if g.id==0:
            stamp(g,c,1.94,n,X+.66*s*Z)
            for i in range(6):
                g.gem(c+V(((1.47+.52*i)*s,-.53,-1.02-i*1.02)),(.61,.59,.73),g.glaze,'syrup',10,6)
            drop(g,c+V((4.61*s,-.54,-8.13)),.67,g.glaze)
        elif g.id==1:
            for i in (-1,1):
                leaf(g,c,(s*4.87,-.46,i*3.71),1.77,LIGHT,n)
            flower(g,c+D*.83,3.76,n=n)
            flower(g,c+V((2.7*s,.4,-3.66)),2.01,'ffdcce',n,5)
            g.gem(c+V((3.41*s,-.22,-5.91)),1.12,'751938','syrup')
        elif g.id==2:
            if s>0:
                c=V((12.07,7.44,157.52))
                for i in range(2):
                    a=V((.78,0,-.63))
                    tile(g,c+a*(4.23*i)-X*3+D*2,a,a.cross(n),n,2.53-i*.58,1.88-i*.39,1.55,CREAM,'cake',.59)
                tassel(g,c+V((2.42,-1.7,-6.2)),5.86,3.11,1.01,'9b351f')
                g.rod(c,c+V((2.42,-1.7,-6.2)),.17,GOLD,'gold')
        else:
            for i in (-1,1):
                v=V((s*(7+i),-1,4.32+i*3.24))
                g.rod(c,v+c,.115,GOLD,'gold',6)
                for k in range(3):
                    p=c+v*(1-k*.17)
                    b=p+V((.71*s,0,(-1)**k*1.49))
                    g.rod(p,b,.072,GOLD,'gold',5)
                    g.gem(b,(.41,.41,.74),g.trim,'gold',7,5,axis=b-p)
            for i in range(7):
                p=c+V((s*2.22*cos(i*2.4),.59+.48*sin(i),2.39*sin(i*2.4)))
                flower(g,p,1.49+.17*cos(i),n=n,turn=i*.77,full=False)
        ear=V((s*11.3,2.14,141.42))
        g.gem(ear,.51,GOLD,'gold',9,6)
        g.rod(ear,ear-Z*4.7,.095,LIGHT,'gold',6)
        if g.id==0:
            g.gem(ear-Z*2.1,1.29,'ffcb61','syrup')
            g.gem(ear-Z*4.13,.62,g.glaze,'syrup',8,6)
            drop(g,ear-Z*6.06,.63,g.glaze)
        elif g.id==2:
            drop(g,ear-Z*1.89,1.08,g.glaze)
            tassel(g,ear-Z*3.61,3.31,s*1.71,.77,g.main)
        else:
            flower(g,ear-Z*1.81,1.71,g.pale if g.id==3 else 'ff9a9a',n,5)
            drop(g,ear-Z*5.12,.6,LIGHT)
