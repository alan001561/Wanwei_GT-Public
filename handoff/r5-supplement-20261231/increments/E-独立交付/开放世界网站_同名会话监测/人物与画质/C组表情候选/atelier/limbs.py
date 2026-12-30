"""Boot lasts, articulated sleeves, individual fingers and two kinds of grip."""
from embroidery import *

def lower(g,c):
    i=c.i
    for s in (-1,1):
        t=side(s)
        hip,knee,ankle=leg(c,s)
        def center(z):
            return ankle.lerp(knee,clamp((z-9)/37)) if z<46 else knee.lerp(hip,clamp((z-46)/34))
        def bind(p):
            if p.z<23: return W('foot'+t,'shin'+t,smooth((p.z-8)/6))
            return W('shin'+t,'thigh'+t,smooth((p.z-42)/9))
        g.bone=bind
        rows=[(7,3.73,4.1),(11,3.42,3.86),(16,3.18,3.81),(23,4.23,4.56),
              (31,5.3,5.63),(36,5.52,5.81),(42,4.96,5.46),(46,5.23,5.79),
              (49,5.61,5.86),(55,6.31,6.83),(60,6.92,7.65),(69,7.41,8.31),(80,7.89,8.72)]
        def limb(y,rr,dd): return y,rr,dd,center(y).y,center(y).x
        g.lathe([limb(*row) for row in rows],lambda t,u,p:blend('ffd8c6','d28a79',smooth((p.z-45)/20)),'skin',24)
        if i in (1,3):
            boot=c.dark if i==1 else c.pale
            def rim(t,u):
                a=u*tau
                z=56.7+t*.81+2.14*abs(cos(a))
                p=center(z)
                return V((p.x+7.11*cos(a),p.y+7.75*sin(a),z))
            g.lathe([limb(y,a+.38,b+.41) for y,a,b in rows[:10]]+[limb(57,6.96,7.68)],
                    lambda t,u,p:blend(tint(boot,.79),boot,.4+.48*sin(tau*u)),'leather' if i==1 else 'silk',28)
            g.grid(rim,40,3,c.main,'silk')
            for j in (0,1):
                g.line([rim(j,k/48) for k in range(48)],.19,c.trim if i==1 else c.accent,'silk',6,loop=True)
            bow(g,rim(.09,.25)+D*.23,2.48 if i==1 else 1.34,c.main if i==1 else c.accent,c.trim)
        g.bone='foot'+t
        def shoe(p):
            x,y,z=p
            a=s*.123
            return V((ankle.x+x*cos(a)+y*sin(a),ankle.y+y*cos(a)-x*sin(a),z))
        g.warp=shoe
        toe=(GOLD,'894b31',c.pale,'d48b45',c.main)[i]
        uppercol=(c.pale,c.dark,c.pale,c.main,'da8383')[i]
        g.lathe([(0,4.2,10.57,4.96),(.36,4.52,10.71,5),(.99,4.54,10.81,5),(1.5,4.47,10.74,5)],
                '482b2c' if i!=2 else 'af7846','leather',32)
        g.loop((0,5,1.55),4.46,10.68,.146,c.trim,k=34)
        g.lathe([(1.49,4.44,10.62,5),(3.24,4.48,10.56,4.96),(4.28,4.29,10.08,4.53),
                 (5.41,4.09,8.43,3.24),(6.67,3.92,6.64,1.92),(8.27,3.86,5.02,.64),
                 (10.1,3.79,4.26),(12.29,3.86,4.25)],
                lambda t,u,p:blend(uppercol,toe,smooth((p.y-7.52)/1.36)),'leather',36)
        top=(18.2,33.1,16.5,16.2,18.11)[i]
        def gaiter(t,u):
            a=tau*u
            h=top+(2.51*abs(cos(a)) if i!=1 else 1.2*cos(a))
            z=9.5+t*(h-9.5)
            flare=(2.77 if i==1 else 1.17)*t**1.65
            return V(((3.91+flare)*cos(a),(4.47+flare)*sin(a)+center(z).y-ankle.y,z))
        g.bone=lambda p:bind(shoe(p))
        g.grid(gaiter,34,9,lambda t,u,p:blend(uppercol,('f3dfca','63352a','afd7d2','fcf4da','ffccba')[i],t*.9),'leather')
        for j in [0,1]:
            g.line([gaiter(j,l/36) for l in range(36)],.21,c.trim,'gold',7,loop=True)
        if i==1:
            for j in range(8):
                for b in [-1,1]:
                    p=gaiter(j/8,.25+.056*b)
                    q=gaiter((j+1)/8,.25-.056*b)
                    g.gem(p+D*.26,.32,GOLD,'gold',8,5)
                    g.stroke([p+D*.28,(p+q)/2+D*.81,q+D*.26],.178,'a2222b','silk',6,4)
            bow(g,gaiter(.94,.25)+D*.41,2.31,c.main)
            flower(g,(0,4.8,9.42),1.34,GOLD)
        elif i in (0,3):
            bow(g,(0,5.37,13.58),3.23,c.dark if i==0 else SNOW,c.pale if i==0 else 'cc692b')
            for j in (-1,1):
                g.gem((3.68*j,3.4,13.63),1.07,c.dark if i==0 and j<0 else SNOW,'syrup')
            drop(g,(0,6.12,9.17),.81) if i==0 else g.gem((0,6.12,9.17),1.08,SNOW,'silk')
        else:
            flower(g,(0,5.17,12.76),2.23,GOLD if i==4 else SNOW)
            flower(g,(0,11.27,5.48),1.43,c.trim,normal=D+Z)
            chain(g,[(-4.6,0,14.8),(-3,4.3,13.8),(0,5.3,12.7),(3,4.3,13.8),(4.6,0,14.8)],SNOW,12,.28)
            drop(g,(s*4.8,1,12.6),.65,'97ced3' if i==2 else GOLD)
        g.warp=None

def digit(g,path,r):
    pts=curve(path,12)
    def size(t):
        return r*(1-.322*t+.067*bell(t-.42,.09)+.04*bell(t-.74,.11))
    g.line(pts,size,lambda t,u,p:blend('ffd4bf','f79488',.518*t**2),'skin',9,aspect=.93)
    g.gem(pts[-1],r*.675,'ffb4a0','skin',9,6)

def fingers(g,c,s,w,h):
    g.bone='hand'+side(s)
    f=(h-w).normalized()
    if s==c.grip:
        x=c.axis
        y=orth(x,D)
        if (w-h).dot(y)>0: y=-y
        z=x.cross(y)
        if (w-h).dot(z)>0: z=-z
        def at(a,b,d): return h+x*a+y*b+z*d
        p=at(0,-2.03,-.48)
        g.line([w-f*1.46,w,p-f*1.48,p,p+f*1.69],
               [2.34,2.42,3.26,3.61,3.29],SKIN,'skin',16,hint=x,aspect=.561)
        g.gem(p,(3.53,1.59,3.47),SKIN,'skin',18,10,axis=z,hint=x)
        for j in range(4):
            a=(-2.49+1.625*j)
            a*=1 if c.axis.z>.5 else -1
            gap=(1.82,2.02,1.89,1.69)[j]
            digit(g,[at(a*.88,-2.21,1.04),at(a,-1.06,2.17),at(a,.69,2.15),
                     at(a+.09,gap,.84),at(a+.19,gap,-.75-j*.224)],(.753,.822,.834,.81)[j])
        sign=1 if (w-h).dot(x)<0 else -1
        digit(g,[at(sign*1.1,-2.03,-1.88),at(sign*2.97,-1.17,-2.38),
                 at(sign*3.74,.64,-1.79),at(sign*3.29,1.92,-.99),at(sign*2.38,2.23,-.39)],1.02)
    else:
        x=orth(f,X*s+Z*.35)
        y=x.cross(f)
        if y.y<0: y=-y
        def at(a,b,d): return h+x*a+y*b+f*d
        g.line([w-f*2,w,w+f*2.1,h-f*2,h,h+f*.79,h+f*1.84],[2.2,2.39,3.11,3.5,3.39,3.18,2.61],
               SKIN,'skin',18,hint=x,aspect=.495)
        for j in range(4):
            a=-2.39+j*1.58
            l=[6.84,7.31,6.64,5.28][j]
            bend=[.59,.73,1.42,1.86][j]
            digit(g,[at(a*.94,0,0),at(a*1.08,.11,l*.31),at(a*1.22,-.21,l*.62),
                     at(a*1.31,-bend*.67,l*.84),at(a*1.39,-bend,l)],.816-j*.032)
        digit(g,[at(-1.84,0,-4),at(-3.36,-.35,-2.68),at(-4.44,-1,-.86),
                 at(-5.13,-1.78,1.13),at(-5.22,-2.21,2.19)],1.09)

def upper(g,c):
    i=c.i
    for s in (-1,1):
        a,b,w,h=joints(c,s)
        t=side(s)
        ax=(w-a).normalized()
        def weights(p):
            f=(p-b).dot(ax)
            if f<0 and (p-a).dot(ax)<4:
                return W('shoulder'+t,'arm'+t,smooth(((p-a).dot(ax)+3)/7))
            if f<8: return W('arm'+t,'forearm'+t,smooth((f+5)/11))
            return W('forearm'+t,'hand'+t,smooth(((p-w).dot((w-b).normalized())+3)/5))
        g.bone=weights
        path=curve([a+(a-b)*.09,a,a.lerp(b,.46),b,b.lerp(w,.46),w],30)
        g.line(path,lambda f:spline([4.23,5.58,4.62,3.79,3.61,2.37],f),
               lambda f,u,p:blend('eeab99','ffdeca',.35+.49*cos(tau*u)),'skin',22,hint=D)
        g.gem(a,(5.77,5.72,5.31),'ffd9c5' if i in (2,4) else c.main,'skin' if i in (2,4) else 'silk',20,14)
        def sleeve(start,end,rr,col,edge,fold=.07,trail=0,mat='silk'):
            def surf(f,u):
                v=start+f*(end-start)
                center=spline(path,v)
                basis=(spline(path,v+.014)-spline(path,v-.014)).normalized()
                front=orth(basis,D)
                outside=basis.cross(front)*s
                up=cos(u*tau)
                right=sin(u*tau)
                r=spline(rr,f)*(1+fold*sin(u*tau*8+2*f)*(.35+.67*f))
                low=max(0,-right)**2
                if trail: low=max(0,-up*.67+right*.75)**2
                return center+(front*up+outside*right)*r+V((s*.28,-.29,-1))*low*(f**2)*trail
            def tinting(f,u,p):
                base=col(f,u,p) if callable(col) else col
                return tint(base,.95+.067*sin(u*tau*8+2*f)+.049*cos(tau*u))
            g.grid(surf,48,19,tinting,mat,reverse=s<0)
            for f,r,clr in [(1,.283,edge),(.923,.106,c.trim)]:
                g.line([surf(f,j/64) for j in range(64)],r,clr,'gold' if i!=3 else 'silk',7,loop=True)
            return surf
        g.bone=weights
        if i==0:
            panel=sleeve(.102,.885,[5.6,7.11,7.44,8.8,10.3,9.83,4.65],c.pale,GOLD,.11)
            sleeve(.87,.943,[4.39,4.3,5],c.main,GOLD,.04)
            sleeve(.1,.435,[6.34,7.76,8.64,8.35],c.main,c.trim,.067)
        elif i==1:
            panel=sleeve(.13,.716,[5.59,7.4,6.97,7.83,4.47],c.pale,GOLD,.086)
            sleeve(.06,.466,[5.36,7.6,7.97,9.09],c.main,c.trim,.044)
            panel=sleeve(.665,.986,[5.55,4.36,3.78,3.4,4.23],c.dark,c.trim,.017,0,'leather')
            for j in range(2):
                g.line([panel(.08+.84*k/16,j*.12-.06+.17*k/16) for k in range(17)],.18,GOLD,'gold')
        elif i==2:
            panel=sleeve(.38,.78,[5.31,5.99,7.72,10.6],lambda f,u,p:blend(c.main,c.pale,f),SNOW,.081,14,'veil')
            for j in range(2):
                panel=sleeve(.35+j*.119,.51+j*.123,[5.73,7.3,9.43],c.main if j else c.pale,SNOW,.102,6+j*2)
        elif i==3:
            sleeve(.67,.961,[4.76,4.05,3.21,3.81],c.dark,c.trim,.024)
            panel=sleeve(.07,.873,[4.62,7.11,7.07,8.38,9.44,10.3],c.main,SNOW,.045,2)
            g.line([panel(1,j/60) for j in range(60)],1.06,SNOW,'silk',10,loop=True)
        else:
            panel=sleeve(.071,.887,[5.53,6.81,7.96,8.62,9.18,8.7],c.main,'ffdac6',.086,36)
            sleeve(.115,.419,[5.6,7.41,9.41],c.main,c.pale,.108,6)
            sleeve(.526,.929,[8.66,9.3,9.7],'ffd7c7',c.pale,.082,43,'veil')
            for k in range(7):
                g.line([panel(.82+.065*cos(j*tau/20),.217+k*.075+.031*sin(j*tau/20)) for j in range(20)],
                       .13,'d17c83','silk',6,loop=True)
        for j in range(2 if i!=1 else 1):
            p=panel(.68-j*.21,.047+j*.139)
            flower(g,p,1.77 if i!=1 else 1.18,GOLD if i in (1,4) else c.pale,c.accent,5)
        if i in (0,3,4):
            g.line([panel(.749+.044*sin(k*.69),k/65-.17) for k in range(40)],.157,c.trim if i!=3 else SNOW,'silk',6)
        g.bone='forearm'+t
        d=(w-b).normalized()
        wrist=w-d*1.81
        front=orth(d,D)
        across=d.cross(front)
        g.loop(wrist,3.11,3.12,.23,GOLD,a=front,b=across,k=22)
        for j in range(12):
            a0=tau*j/12
            g.gem(wrist+(front*cos(a0)+across*sin(a0))*3.23,.784 if i!=2 else .518,
                  (c.dark if i==0 else c.main) if j%3==0 else SNOW,'syrup',9,6)
        if i==4: flower(g,wrist+front*3.92,1.31,GOLD)
        if i==0: bow(g,wrist+front*3.12,1.76,c.dark)
        fingers(g,c,s,w,h)
