"""Combed cap, layered bangs, tied loops and independently weighted tails."""
from cast import *

def style(g,c):
    i=c.i
    g.bone='head'
    g.warp=c.head
    def lock(s,ctrl,r,flat=.51,turn=0,fade=.4,light=1.,k=22,n=12,hint=X,colors=None,fine=True):
        pts=curve([(s*x,d,z) for x,d,z in ctrl],k)
        dark,mid,tip=colors or (c.hair,c.mid,c.end)
        def paint(t,u,p):
            b=tau*u
            mix=.64+.25*sin(pi*t)+.094*cos(3*b+3*t)
            base=blend(dark,mid,mix)
            base=blend(base,tip,fade*smooth((t-.41)/.56))
            ridge=.24*bell(t-.411+.024*cos(b*3),.052)+.108*bell(t-.387,.141)
            return tint(blend(base,c.sheen,ridge),light*(.938+.103*cos(2*b+.51)+.039*sin(b*5+3*t)))
        def width(t):
            return max(.019,r*(.48+.66*sin(pi*t**.9)**.74)*(1-.986*t**3.2))
        g.line(pts,width,paint,'hair',n,hint=hint*s,aspect=flat,twist=lambda t:turn*t*s)
        if fine and r>1.45:
            # Fine surface filaments follow the same transported normal as the lock.
            strand=[]
            align=hint*s
            for j,p in enumerate(pts):
                a=(pts[min(j+1,k)]-pts[max(j-1,0)]).normalized()
                align=orth(a,align)
                t=j/k
                v=Quaternion(a,turn*t*s)@align
                b=a.cross(v)
                h=.27+.26*sin(4*t)
                strand.append(p+(h*v+flat*sqrt(1-h*h)*b*(-s))*width(t))
            g.line(strand,lambda t:.012+.048*sin(pi*t),lambda t,u,p:blend(mid,c.sheen,.32+.41*t),'hair',5)
    def cap(t,u):
        a=tau*u
        h=.006+t*(1.931-.638*sin(a)+.043*sin(7*a))
        return (11.39*sin(h)*cos(a),-1.01+12.66*sin(h)*sin(a),149.17+13.04*cos(h))
    g.grid(cap,96,23,lambda t,u,p:blend(c.hair,c.mid,.45+.14*cos(23*tau*u-3*t)),'hair',reverse=True)
    for s in [-1,1]:
        for j in range(9):
            angle=-.123+j*.233
            ctrl=[]
            for l in range(10):
                t=l/9
                a=angle+.25*t
                h=.085+2.385*t
                ctrl.append((11.26*sin(h)*sin(a),-1.14-12.56*sin(h)*cos(a),149.12+13.14*cos(h)))
            lock(s,ctrl,2.07,.41,.24,.22,.9+.04*(j%3),19,10,X if j<5 else D,fine=False)
        # Lateral tufts let the ears show between the temple and the back hair.
        lock(s,[(1,1,162),(6.21,5,159.62),(9.67,5.32,155.1),(10.91,4.54,150.3),(10.6,3.44,146.4),(9,4,143.6)],2.21,.65,.44,.37)
        lock(s,[(2.42,5.3,161),(7.48,7.97,155.6),(9.62,6.32,150.5),(9.22,6.08,145.1),(7.72,7.61,142.66),(6.39,8.23,143.16)],1.62,.64,.24,.75)
        if i in (0,2,3):
            for j in range(3):
                shift={0:-1.27,2:1.18,3:.07}[i]
                lock(s,[(.36,1.7,162.36),(2.19+j,7.7-j,159.5),(3.75+j*1.74,11.01-j,154.7),
                        (5.4+j*1.74,10.18-j*1.66,151-j*.54+shift*.4),(8.91+j*1.36,7.91-j*1.51,148.25-j*.26+shift*.41),
                        (10.2+j*1.1,5.72-j,150.5 if i==2 else 147.42-j*.51+shift)],
                     2.26-.16*j,.56,.29,.66 if i else .3,1+.049*j)
        else:
            for j in range(4):
                lock(s,[(.31,1.56,162.74),(1.5+j*.87,7.83-j*.27,161.6-j*.41),
                        (4+j*1.44,11.94-j*.83,157.9+j*.33),(6.39+j*1.44,11.4-j*1.66,152.5+j*.38),
                        (10.58+j,7.68-j,150.34+j*.61),(13.35+j*.36,3.8-j,151.38+j*.94),
                        (13.8+j*.29,2.7-j,153.8+j*.65)],2.1-j*.14,.62,-.54,.98 if i==4 else .49,.99+.032*j)
            lock(s,[(.12,6.9,161.98),(1.34,11.9,158.67),(2.94,12.5,154.6),(2.11,12.37,151.51),(.76,11.63,150.22)],1.22 if s==1 else .67,.59,-.62,.7)
        tails(g,c,s,lock)
    if i in (0,2,3):
        for s,j in [(-1,0),(-1,1),(1,0),(1,1)]:
            h=[147.96,0,147.3,149.2,0][i]
            sweep={0:.64,2:-1.33,3:1.56}[i]
            lock(s,[(.21,2.95,162.51),(.87+j,8.54,160),(1.26+j*1.93,11.86-j*.49,155.74),
                    (1.62+j*1.77+s*sweep*.45,12.16-j*.36,151.48+j),((1.27 if s>0 else -1.11)+j*3.31+s*sweep,11.73-j*.58,h+j*1.2+(.59 if s<0 else 0))],
                 2.19-.38*j,.54,-.24,.71 if i==3 else .38,1.08-j*.04)
        lock(-1,[(.14,7.7,161.1),(.42,12.4,157.6),(.31,13.51,153.2),(-1.6,12.96,151),(-3.56,11.81,150.4)],.67,.57,.24,.69,1.12)
    if i==3:
        lock(1,[(.07,1,161),(1.6,1.32,166.1),(4.53,.65,168.1),(7.34,.33,167.56),(8.23,.56,165.99)],.93,.65,.63,.76)
    if i==4: braid(g,c,lock)
    g.bone='head'
    g.warp=None

def braid(g,c,lock):
    path=curve([(0,-10,148),(3,-14,137),(13,-15,129),(25,-14,121),
                (35,-10,110),(40,-6,99),(39,-3,90),(33,-2,84),(29,-3,82)],114)
    g.bone=lambda p:W('head','hair.L',smooth((145-p.z)/15)) if p.z>125 else W('hair.L','wave.L',smooth((118-p.z)/18))
    for j in range(3):
        bundle=[]
        for k,p in enumerate(path):
            t=k/114
            a=(path[min(114,k+1)]-path[max(0,k-1)]).normalized()
            b=a.cross(D).normalized()
            h=9.6*pi*t+tau*j/3
            bundle.append(p+(b*3.6*sin(h)+D*1.51*sin(2*h))*(1-.69*t**4))
        def paint(t,u,p):
            col=blend(c.mid,c.end,[.13,.52,.84][j])
            return tint(col,.92+.13*cos(tau*u*3+.21)+.079*cos(19.2*pi*t+tau*j*2/3))
        g.line(bundle,lambda t:3.11*(1-.56*t**3),paint,'hair',14,hint=D,aspect=.94)
    for j in [17,43,67,91,111]:
        p=path[j]
        axis=(path[j+2]-path[j-2]).normalized()
        radius=5.41*(1-.55*(j/114)**3)
        g.loop(p,radius*.86,radius,.237,GOLD,a=orth(axis,D),b=axis.cross(D).normalized())
        g.gem(p+orth(axis,D)*radius*.91,.87,SNOW,'syrup')
    for j in range(5):
        lock(1,[path[-1],(27+j*.42,-3+j*.41,80),(25+j,-2,76),(21+j,-.6,75+j*.29)],
             1.16,.68,.72,1,1.09,15,8)
    g.bone='head'

def tails(g,c,s,lock):
    i=c.i
    g.bone='head'
    if i in (0,2,3):
        x,d,z,r={0:(13.27,-3,157.1,5.65),2:(9.29,-4,158.54,4.4),3:(13.72,-3.24,157.31,5.54)}[i]
        g.gem((s*x,d,z),(r,r*.96,r*1.03),SNOW if i!=3 else c.mid,'syrup' if i==0 else 'hair',24,16)
        if i:
            for j in range(9):
                a=j*tau/9
                path=[]
                for k in range(9):
                    t=k/8
                    b=a+1.67*t
                    path.append((x+r*.94*sin(t*pi)*cos(b),d+r*.94*sin(t*pi)*sin(b),z+r*cos(pi*t)))
                lock(s,path,r*.354,.57,.45,.72,1.04,15,9,X,('b3bbc8','fbfaf1','fff4da') if i==2 else None,False)
        for j in range(3):
            lock(s,[(x,-3,154),(x+3+j,-4,148),(x+5+j,-3,141+j*.8),
                    (x+3+j,-2,137+j*.6),(x-1+j,-1,138+j),(x-2.42,0,142.8+j)],
                 1.62,.65,.9,.85,1+j*.018,19,9)
        for j in range(2):
            lock(s,[(10,3,146),(9.83,4.1,140),(9.88+j,5.53,135),
                    (8.22+j,8.2,130-j),(7.4+j,9.1,127-j),(9.21+j,9.6,126-j),(10.71+j,8.43,127.8-j)],
                 1.58-j*.62,.64,-.74,.91,.98+j*.09)
    if i==4:
        for j in range(4):
            lock(s,[(1.26,-3,158),(4.76+j,-2.1,164),(9+j,-2.51,166+j*.12),(11.91+j,-4,162.2),
                    (11.62+j,-6,158.49),(8.53+j,-5,157.8),(6.34+j,-4,160.57)],2.03,.8,.68,.82,1+.04*j,24,10)
        lock(s,[(10.1,1.61,148),(9.3,3.37,143.3),(10.7,3.22,139.65),(12.57,3.38,136.81),(11.82,4.38,134.1),(9.75,5,132.9),(9.78,5.16,130.5)],1.02,.69,.53,1)
        for j in range(3):
            lock(s,[(10,-2,152),(11+j,-4,145),(13+j,-6,140.5),(17+j,-7,139+j),(19+j,-8,141+j),(18+j,-9,143+j)],1.9,.67,.43,.84)
    if i in (0,4): return
    if i==1:
        for j in range(4):
            lock(s,[(5,-6,160),(8+j,-9,155),(10.67+j,-9.3,147),(8+j,-11,143),(5+j,-12,144)],2.14,.62,.86,.37)
    def flow(p):
        if p.z>132: return W('head','hair'+side(s),smooth((147-p.z)/14))
        return W('hair'+side(s),'wave'+side(s),smooth((121-p.z)/18))
    g.bone=flow
    for j in range(10):
        t=j/9
        v=sin(j*2.34)
        ext=([0,43,39,45][i]+v*6)*(.49+.56*t)
        end=[0,108,89,88][i]+v*6-11*t
        depth=-16+cos(j*2.51)*5
        if i==1:
            ctrl=[(3+t*7,-9,155),(6+t*7,-13,141),(ext*.56,depth,130+5*t),
                  (ext*.86,depth-2,126+v*4),(ext,depth+3,121+v*4),
                  (ext*.86,depth+5,113+v*5),(ext*.78,depth+4,end),(ext*.91,depth+6,end-2),(ext*1.02,depth+6,end+3)]
        else:
            ctrl=[(4+t*6,-9,153),(5+t*7,-12,142),(ext*.46,depth,126+4*t),
                  (ext*.813,depth-1,113+v*5),(ext*1.064,depth+2,105+v*3),
                  (ext*1.12,depth+5,end+6),(ext*.999,depth+6,end-1),(ext*.84,depth+5,end+.06),
                  (ext*.83,depth+3,end+5)]
        lock(s,ctrl,2.72+1.1*t if j!=8 else 1.1,.65,v*1.02,.97,.92+.05*(j%4),36,12)
    for j in range(3):
        lock(s,[(9,-7,144),(14+j,-9,135),(20+j*3,-12,130),(28+j*3,-10,128+j*3),
                (31+j*3,-9,124+4*j),(30+j*3,-8,121+j*3),(26+j*3,-7,122+j*3)],.89-j*.234,.59,.7,.98,1.19)
    g.bone='head'
