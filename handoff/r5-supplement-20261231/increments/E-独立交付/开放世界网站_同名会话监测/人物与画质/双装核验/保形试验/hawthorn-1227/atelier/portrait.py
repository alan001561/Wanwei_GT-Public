"""Sculpted face, inset eyes, eyelid piping, hair and pins."""
from atelier import *

# Horizontal contours from chin to crown. The changing center produces a real jaw.
FACE=[
    (135.85,.27,.49,7.04),(136.24,1.57,2.79,5.46),(137.2,3.42,4.7,4.41),
    (138.25,4.98,6.24,3.29),(139.4,6.27,7.82,1.94),(140.6,7.31,9.23,.62),
    (141.75,8.21,10.15,-.21),(142.85,8.91,10.62,-.55),(143.6,9.29,10.9,-.74),
    (144.25,9.58,11.14,-.83),(145.4,9.86,11.37,-.99),(146.7,10.07,11.53,-1.06),
    (148.2,10.32,11.62,-1.06),(149.5,10.46,11.71,-1.0),(151.2,10.44,11.62,-1.01),
    (153.6,10,11.16,-1.12),(156,8.8,9.74,-1.34),(158,6.85,7.88,-1.35),
    (159.8,4.1,5.32,-1.41),(160.6,1.5,1.9,-1.32),(160.75,.32,.5,-1.32)]

# One continuous profile shared by skin, eyelids, lip paint and brow strokes.
_guides=list(map(V, FACE))
FACE=[tuple(spline(_guides,i/80)) for i in range(81)]

def bell(x,w):
    return exp(-(x/w)**2)

def sculpt(x,z):
    h=abs(x)
    return (.68*bell(h,.96)*bell(z-142.53,.74)
            +.54*bell(h,1.21)*bell(z-143.54,2.27)
            +.105*bell(h-.84,.61)*bell(z-142.17,.54)
            +.19*bell(h,2.17)*bell(z-140.22,1.13)
            +.09*bell(h,1.34)*bell(z-139.14,.54)
            +.32*bell(h-5.12,3.09)*bell(z-143.21,2.31)
            -.31*bell(h-4.06,2.42)*bell(z-146.18,1.63)
            +.134*bell(h-4.4,3.23)*bell(z-148.8,1.45))

def skin_d(x,z):
    rx,rd,d=profile(FACE,z)
    return d+rd*sqrt(max(0,1-(x/rx)**2))+sculpt(x,z)

def skin_tone(t,u,p):
    x,d,z=p
    x=abs(x)
    c=blend('f2b7a9','ffe4d3',smooth((d+1)/8.4))
    c=blend(c,'f49587',.33*bell(x-5.53,2.86)*bell(z-143.46,1.45))
    c=blend(c,'f69782',.31*bell(x,1.17)*bell(z-142.38,.81))
    c=blend(c,'c67167',.28*bell(x-4.54,2.88)*bell(z-147.37,.94))
    c=blend(c,'e89183',.29*bell(x,1.96)*bell(z-139.92,.86))
    return blend(c,'c77863',.36*smooth((z-148)/5))

def face(g,winter):
    g.bone='head'
    lines=FACE[:57]+FACE[58::2]
    def warp(p,t,a):
        # Bias samples towards the nose and the plane of the eyes.
        k=a*96/tau
        a=pi*k/76 if k<=76 else pi+(k-76)*pi/20
        if k<=76:
            a+=.154*sin(2*a)
        z,rx,rd,d=lines[round(t*(len(lines)-1))]
        p.x=rx*cos(a)
        p.y=d+rd*sin(a)
        p.y+=sculpt(p.x,p.z)*smooth(3*sin(a))
        return p
    g.lathe(lines,skin_tone,'skin',96,warp=warp)
    for s in (-1,1):
        g.gem((s*9.81,0,143.62),(1.6,1.04,2.67),'ffbaa0','skin',14,10)
        g.gem((s*10.25,.77,143.72),(.87,.5,1.58),'d86a58','skin')
        g.loop((s*10.16,.88,143.86),.92,1.89,.28,'ffc5a8','skin',b=Z,k=16)
        g.gem((s*.49,skin_d(.49,142.08),142.08),(.095,.032,.041),'ce8978','ink',9,5)
        eye(g,s,winter)
    mouth(g,winter)

def eye(g,s,winter):
    # Curved almond-shaped sclera, iris clipped by the upper and lower lids.
    # Three weighted translations span the depth/height plane. The upper line
    # retains its thickness while the colored eye layers retract under the lid.
    center,half=4.13,2.59
    def closing(lid, pigment=False):
        def bind(p):
            x,d,z=p
            a=(abs(x)-center)/half
            arch=145.56+.31*a+.056*a*a
            if lid:
                border=lids(min(1,max(-1,a)))[int(lid=='upper')]
                target=arch+(z-border)*(.86 if lid=='upper' else .44)
                depth=skin_d(x,target)+(.126 if lid=='upper' else .071)
            else:
                # Retract the iris under the skin without flattening the pupil.
                lo,hi=lids(max(-1,min(1,a)))
                cut=abs(z-arch)/max(.15,(hi-arch if z>=arch else arch-lo))
                offset=min(.98,max(.032,(d-skin_d(x,z)+.033)/max(.09,1-cut)/5.3))
                return {('iris'+suffix(s) if pigment else 'head'):1-offset,'lidMask':offset}
            dz=(target-z)/6
            dy=depth-d
            both=max(abs(dz),dy/1.7)
            sink=(both*1.7-dy)/4
            weights={'lidRise':(both+dz)*.5,'lidFall':(both-dz)*.5,
                     'lidDepth':sink,'head':1-both-sink}
            assert min(weights.values())>-.0001, (p,weights)
            return {k:v for k,v in weights.items() if v>1.e-8}
        return bind
    g.bone=closing(None)
    def lids(a):
        f=max(0,1-a*a)
        h=145.81+a*.285
        return h-1.015*f**.73, h+1.39*f**.68
    def point(a,z,lift=0):
        x=s*(center+a*half)
        bulge=max(0,1-a*a-((z-146.01)/1.91)**2)
        return V((x,skin_d(x,z)+.074+.398*bulge+lift,z))
    def white(t,u):
        a=(u*2-1)*.999
        lo,hi=lids(a)
        return point(a,lo+t*(hi-lo))
    g.grid(white,32,13,lambda t,u,p:blend('fff4e9','b88890',.64*smooth((t-.55)/.45)+.34*abs(2*u-1)**4),
           'ink',closed=False,reverse=s>0)
    g.bone=closing(None,True)
    cx=-.075
    def iris(t,u):
        a=cx+(u*2-1)*.518
        w=sqrt(max(.001,1-((a-cx)/.519)**2))*1.46
        lo,hi=lids(a)
        lo=max(146.125-w,lo+.027)
        hi=min(146.125+w,hi-.008)
        return point(a,lo+t*(hi-lo),.089)
    def iriscolor(t,u,p):
        x,z=(u*2-1),(p.z-146.125)/1.46
        r=sqrt(x*x+z*z)
        c=blend('e48a32','502034',smooth((z+.67)*.94))
        c=blend(c,'ffc565',bell(r-.68,.195)*clamp(-z*1.27))
        c=tint(c,1+.043*sin(atan2(z,x)*19)*bell(r-.7,.24))
        return blend(c,'381528',smooth((r-.83)*6)+smooth((z-.185)*1.94))
    g.grid(iris,34,23,iriscolor,'ink',closed=False,reverse=s>0)
    def spot(dx,dz,r,c,m='spark'):
        def disk(t,u):
            a=cx+dx/half+cos(tau*u)*r[0]*(.01+t*.99)/half
            return point(a,146.125+dz+sin(tau*u)*r[1]*(.01+t*.99),r[2])
        g.grid(disk,14 if r[0]>.26 else 9,2,c,m,reverse=s<0)
    spot(0,.05,(.428,.664,.144),'341829','ink')
    spot(0,-.405,(.256,.184,.173),'793427','ink')
    spot(-s*.52,.445,(.185,.216,.204),'fff8e4','lacquer')
    for upper in (True,False):
        g.bone=closing('upper' if upper else 'lower')
        pts=[]
        for i in range(29):
            a=(i/14-1)*.999
            pts.append(point(a,lids(a)[int(upper)],.131))
        rad=(lambda t:.028+.136*sin(pi*t)**.67+.087*t) if upper else (lambda t:.014+.023*t+.037*t**5)
        g.line(pts,rad,'391725' if upper else '995048','ink',8,hint=Z,aspect=.53)
    g.bone=closing('upper')
    for j,(a,length) in enumerate(((.77,.48),(.925,.64),(.988,.72))):
        p=point(a,lids(a)[1],.15)
        g.stroke([p-X*s*.19,p+V((s*.33,-.14,.125)),p+V((s*length,-.37,.58-j*.089))],
                 lambda t:.011+.137*(1-t),'361825','ink',6,7)
    g.bone='head'
    def mark(coords,r,c):
        g.stroke([(x*s,skin_d(x,z)+.095,z) for x,z in coords],lambda t:.014+r*sin(pi*t)**.56,c,'ink',6,15,hint=Z,aspect=.56)
    mark([(2.25,147.09),(3.55,147.58),(5.17,147.65),(6.65,147.06)],.035,'bf7064')
    mark([(1.98,148.66),(3.25,149.08),(4.62,149.34),(6.08,149.21),(7.11,148.68)],.155,'562634')

def mouth(g,winter):
    # Lips meet in a single line at rest. Only the inside stretches when
    # lipDown moves; the corners stay welded visually to the cheeks.
    half=1.78
    def arch(x):
        return 140.05+.166*x*x+.031*x+.034*bell(abs(x)-.28,.205)
    def lip(x,t,depth=.092):
        z=arch(x)-.115*(1-x*x)**.8*(1-t)
        h=x*half
        return V((h,skin_d(h,z)+depth,z))
    def weight(edge=None):
        def bind(p):
            x=clamp((p.x/half+1)/2)*2-1
            f=max(0,1-x*x)**.74
            up=edge if edge is not None else clamp(1+(p.z-arch(x))/max(.001,.115*(1-x*x)**.8))
            return {'lipUp':up*f,'lipDown':(1-up)*f,'head':1.-f}
        return bind
    g.grid(lambda t,u:lip(1.998*u-.999,t),30,6,
           lambda t,u,p:blend('ad5b59','6b2932',smooth(t+.1)),'ink',weight(),closed=False,reverse=True)
    for upper in [0,1]:
        g.bone=weight(upper)
        g.line([lip(.999*(i/16-1),upper,.131) for i in range(33)],
               lambda t:.009+(.049 if upper else .065)*sin(pi*t)**.76,
               '994747' if upper else 'ed9381','skin',8,hint=Z,aspect=.63)
    g.bone='head'

def suffix(s):
    return '.L' if s>0 else '.R'

def mane(g,winter):
    g.bone='head'
    dark,lit,tip=('341f33','794052','c34242') if winter else ('352436','744351','b54d42')
    def lock(s,ctrl,r,aspect=.48,turn=0,fade=0,k=15,shine=True,bright=1.,n=9,hint=None):
        front=ctrl[0][1]>1 and max(q[1] for q in ctrl)>8.3 and ctrl[-1][2]>140
        if front and r>1.05:
            k=max(k,27)
            n=max(n,15)
            aspect*=.80
        pts=curve([(x*s,y,z) for x,y,z in ctrl],k)
        def shade(t,u,p):
            band=.43+.31*sin(pi*t)+.124*cos(tau*u*2+2*t)
            col=blend(dark,lit,band)
            col=blend(col,tip,fade*smooth((t-.394)/.493))
            peak=.44+.046*cos(tau*u-.5)+.017*sin(5*tau*u+1)
            glint=.126*bell(t-peak,.069)+.054*bell(t-peak,.139) if shine else 0
            return tint(blend(col,'ffc69e',glint),bright*(.94+.063*sin(u*tau*2+.4)))
        def width(t):
            return max(.015,r*(.38+.73*sin(pi*t**.83)**.71)*(1-.986*t**(2.86 if front else 3.15)))
        g.line(pts,width,shade,'hair',n,hint=X*s if hint is None else hint,aspect=aspect,twist=lambda t:s*t*turn)
        return pts
    def cap(t,u):
        a=tau*u
        angle=(.014+t*(1.927-.634*sin(a)))
        return (11.47*sin(angle)*cos(a),-1.25+12.69*sin(angle)*sin(a),149.05+13.13*cos(angle))
    g.grid(cap,36,14,lambda t,u,p:blend(dark,lit,.33+.16*cos(20*tau*u+2*t)),'hair',caps=False,reverse=True)
    for s in (-1,1):
        # Combed rear sections follow the skull and converge under each tie.
        for i in range(7):
            z=140.55+3.16*i
            ctrl=[]
            for j in range(6):
                theta=(j/5)*1.34-.09
                v=(z-149.1)/13.42*(1-.68*(j/5)**2)+.43*(j/5)**2
                rr=sqrt(1-v*v)
                ctrl.append((11.51*sin(theta)*rr,-1.24-12.61*cos(theta)*rr,149.1+13.04*v))
            lock(s,ctrl,2.47,.26,.17,0,10,False,1-.036*(i%3),7,hint=Z)
        lock(s,[(1,0,161.7),(6.5,4.1,159.8),(10.5,3.9,154.5),(11.2,2.7,147.3),(10.1,1.6,141.5),(8,2.1,139.7)],2.36,.61,1.5,.47)
        lock(s,[(1.2,2.3,161.7),(6,7.2,158.6),(9,7.21,152.5),(9.59,6.61,146.6),(8.51,7.56,143.43),(6.78,8.71,142.55)],2.23,.65,-.3,.46,20)
        lock(s,[(3.4,6.7,160),(8.1,7.6,154.2),(10,6.18,147.5),(11.53,5.09,145.6),(13.27,4.2,146.34)],1.81,.61,-.49,.28)
        lock(s,[(5.4,7.31,158.1),(8.4,8.32,152.1),(9.35,7.21,146.21),(7.88,7.88,143.03),(6.9,8.59,143.17)],.56,.66,-.1,.45,18,False,1.19,7)
        lock(s,[(10.14,2.2,149),(9.97,3.61,142.54),(8.74,4.45,139.46),(7.34,4.14,138.25)],1.29,.63,-.7,.86)
        for i in range(3):
            sx=1.3+i*1.58
            lock(s,[(0,-1,162.21),(.51+sx,3.3,161.65-i*.39),
                    (sx+2.43,8.41-i*.5,157.89-i*.38),
                    (sx+3.18,10.55-i*.96,153.45),
                    (sx+4.21,9.94-i*1.16,150.4-i*.93),
                    (sx+5.44+i*.74,8.21-i*1.76,149.48-i*.85)],
                 1.95-i*.12,.63,.28,0,19,True,.98+i*.036,11)
    # Asymmetric fringe and a single cowlick above the parting.
    lock(-1,[(.2,2.6,162.46),(.92,8.2,159.81),(2.16,11,155.7),(3.51,11.86,152.67),(6.71,10.01,150.7),(9.6,8.22,151.31)],2.13,.54,.15,0,21,True,1.05)
    lock(1,[(-.24,2.49,162.54),(.49,8.07,159.61),(.29,11.63,155.57),(.6,12.29,152.12),(1.79,11.58,149.98),(2.85,10.87,148.97)],2.47,.45,-.45,0,21,True,1.09,14)
    lock(1,[(-.5,4.52,162),(.49,9.5,158.68),(2.11,11.98,155.5),(3.54,12.07,151.89),(2.84,11.3,149.6)],1.46,.55,.18,0,18)
    lock(-1,[(.4,5.55,161.64),(1.37,10.89,157.45),(1.63,13.18,153.22),(.98,13.06,150.38),(-.64,11.95,149.25)],.55,.62,.11,0,18)
    lock(1,[(0,3.8,161.42),(.7,4.71,164.49),(2.91,4.29,166.66),(5.2,2.89,166.88),(6.61,1.77,165.41)],.67,.51,1.1,0,16)
    for s in (-1,1):
        bunches(g,winter,s,lock,dark,lit)

def bunches(g,winter,s,lock,dark,lit):
    g.bone='head'
    zc=154.9 if winter else 156.2
    center=V((14.61*s,-3.9,zc))
    g.gem(center,(6.78,6.7,7.63),dark,'hair',14,10)
    for j in range(8):
        a=tau*j/8
        ctrl=[]
        for i in range(7):
            f=i/6
            b=a-.83+f*1.89
            ctrl.append((14.63+6.22*sin(pi*f)*cos(b),-4+6.42*sin(pi*f)*sin(b),zc+7.3*cos(pi*f)))
        lock(s,ctrl,2.86,.57,1.,0,13,True,1-.04*(j%3),8)
    for j in range(3):
        lock(s,[(12,-1,156-j),(15,-.1,161.72-j),(20.8+j*.86,-2,160.72-j),
                (22.9+j*.23,-3,154.49-j*2),(20.8+j*.43,-3,149-j),(15.4,-4,148.2-j*.25)],
             .19+j*.062,.63,.54,0,18,False,1.33,5)
    if winter:
        # Independent locks diverge, curl back and cross in depth.
        for i,(off,dr,end,z,turn) in enumerate([
            (-3.8,-3,25,94,.68),(-1.8,-2.63,27,83,-.51),(0,1,25,87,.74),
            (2.51,1.9,33,91,-.62),(4,-1.41,34,81,.63),(6.38,.25,38,97,-.88),
            (.8,4.16,28,99,.28),(-2.33,-4.8,32,80,.92)]):
            g.bone=lambda p:W('head','tail'+suffix(s),smooth((147-p.z)/7)) if p.z>136 else W('tail'+suffix(s),'curl'+suffix(s),smooth((123-p.z)/16))
            r=44+off*1.34
            lock(s,[(15.5+off*.26,-4+dr*.4,149.3),(16.71+off*.31,-6+dr*.46,141.32),
                    (22.61+off*.63,-13.87+dr,130),(34+off,-18.72+dr*1.23,119+off*.4),
                    (r-2.86,-17.32+dr*1.28,116.8+(z-101)*.61),(r,-13.21+dr*1.27,z+10.3),
                    (r-(r-end)*.284,-10+dr,z+3.21),(end+(r-end)*.34,-6+dr,z),(end,-4+dr,z+4.52)],
                 3.82 if i<5 else 1.56,.54,turn,1,32,True,1.104-.032*(i%3),10)
        for off in (-1,1):
            g.stroke([(16*s,-1,145),((25+off)*s,-10,128),((37+off*6)*s,-14,117),
                      ((46+off*6)*s,-12,107),((46+off*7)*s,-8,98),((37+off*8)*s,-5,92)],
                     lambda t:.08+.42*(1-t),lambda t,u,p:blend('c72f3a','ff8a64',t),'silk',6,25)
        g.bone='head'
        for z in (145.23,145.93,146.81):
            g.loop((s*16.12,-5.13,z),4.3,3.79,.52,GOLD if z!=145.93 else BRONZE)
    else:
        g.bone=lambda p:W('head','tail'+suffix(s),smooth((148-p.z)/9)) if p.z>135 else W('tail'+suffix(s),'curl'+suffix(s),smooth((135-p.z)/9))
        for i in range(3):
            lock(s,[(14,-4,151),(16.3+i,-6.8,145),(20.12+i,-5.8,140),
                    (19+i,-4.3,136+i),(14.5+i,-3.2,136.2+i),(12.65+i*1.26,-4,141.2+i)],
                 1.73,.58,1.1,.93,24)
            lock(s,[(14.32,-7,150),(13.8+i,-9.54,141),(13.32+i,-11.5,133),
                    (14.7+i*1.6,-13.5,126),(19+i,-14,121+i*2),(18+i*2,-12,117+i*3)],
                 1.92,.62,.6,.97,19,True,.93+i*.06)
        g.bone='head'
        lock(s,[(10.2,1.1,144),(9.6,2.32,139),(9.85,4.1,134),(8.8,6.47,130.5),(6.83,7.13,129.77),(5.56,8.48,130.6)],1.33,.51,.33,.95,19)
