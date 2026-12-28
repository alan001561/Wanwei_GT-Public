"""Sculpted face, inset eyes, eyelid piping, hair and pins."""
from atelier import *

# Horizontal contours from chin to crown. The changing center produces a real jaw.
FACE=[
    (136.2,.32,.52,7.1),(136.55,1.8,2.85,5.32),(137.2,3.15,4.74,4.03),
    (138.25,4.98,6.24,3.0),(139.4,6.38,7.82,1.8),(140.6,7.68,9.23,.55),
    (141.75,8.54,10.15,-.13),(142.85,9.02,10.62,-.48),(143.6,9.37,10.9,-.68),
    (144.25,9.58,11.14,-.83),(145.4,9.86,11.37,-.99),(146.7,10.07,11.53,-1.06),
    (148.2,10.32,11.62,-1.06),(149.5,10.46,11.71,-1.0),(151.2,10.44,11.62,-1.01),
    (153.6,10,11.16,-1.12),(156,8.8,9.74,-1.34),(158,6.85,7.88,-1.35),
    (159.8,4.1,5.32,-1.41),(160.6,1.5,1.9,-1.32),(160.75,.32,.5,-1.32)]

def bell(x,w):
    return exp(-(x/w)**2)

def sculpt(x,z):
    h=abs(x)
    return (1.11*bell(h,.92)*bell(z-142.53,.7)
            +.76*bell(h,1.03)*bell(z-143.33,1.85)
            +.21*bell(h-1,.52)*bell(z-142.21,.43)
            +.32*bell(h,1.85)*bell(z-140.47,.79)
            +.28*bell(h,1.25)*bell(z-139,.48)
            +.53*bell(h-5.3,2.6)*bell(z-143.23,1.76)
            -.47*bell(h-4.25,2.45)*bell(z-146.25,1.7)
            +.2*bell(h-4.4,2.98)*bell(z-148.8,1.1))

def skin_d(x,z):
    rx,rd,d=profile(FACE,z)
    return d+rd*sqrt(max(0,1-(x/rx)**2))+sculpt(x,z)

def skin_tone(t,u,p):
    x,d,z=p
    x=abs(x)
    c=blend('ffcfc0','ffebdd',smooth((d+1)/9))
    c=blend(c,'ff9997',.57*bell(x-5.9,2.53)*bell(z-143.47,1.53))
    c=blend(c,'fc9893',.5*bell(x,1.07)*bell(z-142.52,.71))
    c=blend(c,'cd756f',.43*bell(x-4.76,2.8)*bell(z-147.55,.97))
    c=blend(c,'ff9080',.5*bell(x,1.99)*bell(z-139.86,.9))
    return blend(c,'b8624b',.45*smooth((z-148)/5))

def face(g,winter):
    g.bone='head'
    lines=[]
    for i in range(len(FACE)-1):
        a,b=FACE[i:i+2]
        for j in range(3 if i<13 else 1):
            lines.append(tuple(x+(y-x)*j/3 for x,y in zip(a,b)))
    lines.append(FACE[-1])
    def warp(p,t,a):
        # Spend 50 segments on the face, 16 on the hair-covered back.
        a=a*66/100 if a<=pi*100/66 else pi+(a-pi*100/66)*66/32
        z,rx,rd,d=lines[round(t*(len(lines)-1))]
        p.x=rx*cos(a)
        p.y=d+rd*sin(a)
        p.y+=sculpt(p.x,p.z)*smooth(3*sin(a))
        return p
    g.lathe(lines,skin_tone,'skin',66,warp=warp)
    for s in (-1,1):
        g.gem((s*9.81,0,143.62),(1.6,1.04,2.67),'ffbaa0','skin',14,10)
        g.gem((s*10.25,.77,143.72),(.87,.5,1.58),'d86a58','skin')
        g.loop((s*10.16,.88,143.86),.92,1.89,.28,'ffc5a8','skin',b=Z,k=16)
        g.gem((s*.51,skin_d(.51,142.05),142.05),(.119,.065,.064),'ce7b69','ink',8,5)
        eye(g,s,winter)
    g.gem((-.18,skin_d(.18,142.84)+.05,142.84),(.23,.09,.12),'ffe5d4','spark',8,6)
    mouth(g,winter)

def eye(g,s,winter):
    # Curved almond-shaped sclera, iris clipped by the upper and lower lids.
    # Three weighted translations span the depth/height plane. The upper line
    # retains its thickness while the colored eye layers retract under the lid.
    def closing(lid):
        def bind(p):
            x,d,z=p
            a=(abs(x)-4.43)/2.98
            arch=145.62+.42*a+.21*(1-a*a)
            if lid:
                border=lids(min(1,max(-1,a)))[int(lid=='upper')]
                target=arch+(z-border)*(.86 if lid=='upper' else .44)
                depth=skin_d(x,target)+(.174 if lid=='upper' else .069)
            else:
                # Retract the iris under the skin without flattening the pupil.
                lo,hi=lids(max(-1,min(1,a)))
                cut=abs(z-arch)/max(.15,(hi-arch if z>=arch else arch-lo))
                offset=min(.98,max(.032,(d-skin_d(x,z)+.033)/max(.09,1-cut)/5.3))
                return {'head':1-offset,'lidMask':offset}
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
        h=145.85+a*.27
        return h-1.36*f**.66, h+1.91*f**.68
    def point(a,z,lift=0):
        x=s*(4.43+a*2.98)
        bulge=max(0,1-a*a-((z-146.1)/2.35)**2)
        return V((x,skin_d(x,z)+.091+.92*bulge+lift,z))
    def white(t,u):
        a=(u*2-1)*.999
        lo,hi=lids(a)
        return point(a,lo+t*(hi-lo))
    g.grid(white,22,8,lambda t,u,p:blend('fff6ea','cf8791',.85*smooth((t-.61)/.4)+.48*abs(2*u-1)**4),
           'ink',closed=False,reverse=s>0)
    cx=-.067
    def iris(t,u):
        a=cx+(u*2-1)*.585
        w=sqrt(max(.001,1-((a-cx)/.586)**2))*2.02
        lo,hi=lids(a)
        lo=max(146.36-w,lo+.018)
        hi=min(146.36+w,hi-.006)
        return point(a,lo+t*(hi-lo),.068)
    def iriscolor(t,u,p):
        x,z=(u*2-1),(p.z-146.36)/1.94
        r=sqrt(x*x+z*z)
        c=blend('ffba41' if winter else 'ff7543','63182b' if winter else '891228',(z+.75)*.73)
        c=blend(c,'ffe694' if winter else 'ffb570',bell(r-.69,.14)*clamp(-z*1.5))
        c=tint(c,1+.07*sin(atan2(z,x)*20)*bell(r-.7,.24))
        return blend(c,'400f22',smooth((r-.81)*6)+smooth((z-.21)*1.8))
    g.grid(iris,22,17,iriscolor,'ink',closed=False,reverse=s>0)
    def spot(dx,dz,r,c,m='spark'):
        def disk(t,u):
            a=cx+dx/2.98+cos(tau*u)*r[0]*(.01+t*.99)/2.98
            return point(a,146.36+dz+sin(tau*u)*r[1]*(.01+t*.99),r[2])
        g.grid(disk,14 if r[0]>.26 else 9,2,c,m,reverse=s<0)
    spot(0,.09,(.616,.97,.135),'370f20','ink')
    spot(0,-.46,(.32,.33,.162),'7c2c28','ink')
    spot(-s*.63,.72,(.342,.342,.21),'ffffff')
    spot(s*.85,-.8,(.164,.19,.2),'fffede')
    spot(-s*.24,1.04,(.12,.119,.228),'ffffff')
    spot(-s*.95,-.68,(.081,.095,.201),'ffde9c')
    for upper in (True,False):
        g.bone=closing('upper' if upper else 'lower')
        pts=[]
        for i in range(29):
            a=(i/14-1)*.999
            pts.append(point(a,lids(a)[int(upper)],.131))
        rad=(lambda t:.046+.207*sin(pi*t)**.6+.12*t) if upper else (lambda t:.024+.05*t+.06*t**5)
        g.line(pts,rad,'36101b' if upper else '7c2b2c','ink',8,hint=Z,aspect=.6)
    g.bone=closing('upper')
    for j,(a,length) in enumerate(((.7,.79),(.88,.89),(.98,1.06))):
        p=point(a,lids(a)[1],.15)
        g.stroke([p-X*s*.27,p+V((s*.51,-.15,.13)),p+V((s*length,-.48,.82-j*.118))],
                 lambda t:.025+.211*(1-t),'2d101b','ink',6,6)
    g.bone='head'
    def mark(coords,r,c):
        g.stroke([(x*s,skin_d(x,z)+.095,z) for x,z in coords],lambda t:.014+r*sin(pi*t)**.56,c,'ink',6,15,hint=Z,aspect=.56)
    mark([(1.92,147.12),(3.48,148.29),(5.31,148.46),(7.42,147.41)],.062,'a94c43')
    mark([(1.76,149.23),(3.17,149.99),(4.58,150.22),(6.25,149.97),(7.81,149.04)],.197,'54212a' if winter else '3a1a1c')
    for j in range(3):
        x=5.58+j*.42
        mark([(x,143.16+j*.05),(x+.28,143.69+j*.05)],.039,'f18573')

def mouth(g,winter):
    def lip(x,t,depth=.12):
        f=1-x*x
        top=140.29+.22*x*x+.037*bell(abs(x)-.36,.25)
        bottom=top-(1.04 if winter else 1.45)*f**.84
        z=bottom+t*(top-bottom)
        h=x*(1.78 if winter else 2.05)
        return V((h,skin_d(h,z)+depth+.12*sin(pi*t),z))
    for lo,hi,c in [(0,1,'7d3343'),(.06,.52,'fa9590'),(.71,.98,'fff8f0')]:
        g.grid(lambda t,u:lip((2*u-1)*(.999 if hi==1 else .83),lo+t*(hi-lo),.108 if hi==1 else .155),
               18,3,c,'ink',closed=False,reverse=True)
    for upper in [0,1]:
        g.line([lip(.999*(i/10-1),upper,.181) for i in range(21)],
               lambda t:.028+(.075 if upper else .119)*sin(pi*t)**.6,
               'a74648' if upper else 'f88680','skin',7)
    g.gem(lip(-.18,0,.305),(.35,.06,.068),'ffd0b7','spark',9,5)

def suffix(s):
    return '.L' if s>0 else '.R'

def mane(g,winter):
    g.bone='head'
    dark,lit,tip=('482237','965364','f76c58') if winter else ('342735','6d5050','e7593f')
    def lock(s,ctrl,r,aspect=.48,turn=0,fade=0,k=15,shine=True,bright=1.,n=9,hint=None):
        pts=curve([(x*s,y,z) for x,y,z in ctrl],k)
        def shade(t,u,p):
            band=.54+.29*sin(pi*t)+.16*cos(tau*u*3+3*t)
            col=blend(dark,lit,band)
            col=blend(col,tip,fade*smooth((t-.394)/.493))
            glint=.195*bell(t-.435,.046)+.08*bell(t-.42,.097) if shine else 0
            return tint(blend(col,'ffc5a2',glint),bright*(.91+.105*sin(u*tau*3+.4)))
        def width(t):
            return max(.025,r*(.4+.72*sin(pi*t**.83)**.73)*(1-.945*t**3))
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
    lock(1,[(-.24,2.49,162.54),(.49,8.07,159.61),(.29,11.63,155.57),(.6,12.29,152.12),(1.97,11.68,149.32),(3.31,10.63,148.61)],2.68,.45,-.45,0,21,True,1.09,14)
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
