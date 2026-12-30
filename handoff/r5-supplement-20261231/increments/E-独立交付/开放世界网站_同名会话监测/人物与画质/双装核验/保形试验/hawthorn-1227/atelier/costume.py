"""Garment blocks, draped panels, skirt folds, gloves and embroidered boots."""
from atelier import *
from portrait import suffix
from rigging import joints, leg
from filigree import haw, knot, leaf, tassel

def legs(g,winter,s):
    e,f,h=leg(winter,s)
    t=suffix(s)
    g.bone=lambda p: W('shin'+t,'thigh'+t,smooth((p.z-43)/8))
    rows=[]
    for z,r,d,dy in [(10,3.56,3.98,0),(15,3.78,4.13,0),(19,4,4.31,0),
           (23,4.51,4.85,-.5),(29,5.16,5.61,-1),(34,5.52,6.03,-1.23),
           (38,5.47,5.82,-.71),(42,5.11,5.42,-.32),(45.7,5.03,5.46,.29),
           (47.68,5.18,5.52,.38),(50.4,5.32,5.84,.1),(54.5,5.45,6.22,-.13),
           (59,6.09,6.92,-.32),(67,7.06,7.86,-.51),(77,7.36,8.1,0),(83,7,8,0)]:
        p=h.lerp(f,(z-h.z)/(f.z-h.z)) if z<47 else f.lerp(e,(z-47)/34)
        rows.append((z,r,d,p.y+dy,p.x))
    def blush(t,u,p):
        c=blend('ffe8d9','ffb29f',exp(-((p.z-46)/4.25)**2)*max(0,sin(u*tau))*.52)
        return blend(c,'c46d65',.67*smooth((p.z-(34 if winter else 48))/19))
    g.lathe(rows,blush,'skin',18)
    g.bone='foot'+t
    def toe(p,q,a):
        p.x+=s*.105*max(p.y-1,0)
        return p
    def boot(rows,c,m,n=24):
        g.lathe([(*row,h.x) for row in rows],c,m,n,warp=toe)
    boot([(0,4.01,4.32,-2.36),(.41,4.22,4.61,-2.39),(2,4.27,4.66,-2.32)],
         '641c2b' if winter else BRONZE,'silk',16)
    boot([(0,4.69,5.79,9.46),(.24,5.07,6.22,9.42),(1.42,5.17,6.54,9.21),
        (1.83,5.14,6.57,9.11)],'571727','silk')
    boot([(1.52,5.85,11.91,4.53),(1.81,6.15,12.18,4.53),
          (2.37,6.19,12.17,4.53),(2.68,6.04,12.02,4.53)],GOLD,'gold')
    boot([(2.61,5.78,11.78,4.53),(3.78,5.96,11.79,4.51),(5.29,5.9,11.57,4.4),
          (6.68,5.63,10.36,3.7),(7.52,5.44,9.56,2.35),(8.2,5.31,8.68,1.23),
          (9.61,5.2,7.21,.19),(10.84,4.86,5.81,-.891),(11.51,4.16,4.78,-.78)],
         'c02d3b','silk',32)
    if winter:
        g.gem((h.x+s*1.26,11.26,4.52),(5.03,5.13,3.34),SNOW,'silk',22,10)
    g.bone=lambda p:W('foot'+t,'shin'+t,smooth((p.z-9)/6))
    def shaft(q,u):
        a=u*tau
        r=4.66+.74*(2*q-1)**2+.45*q**3
        z=9.89+q*(12 if winter else 14.86)+q**3*(2.19-4.71*max(0,sin(a))**3)
        return V((h.x+r*cos(a),-1+q*.53+(r+.79)*sin(a),z))
    g.grid(shaft,32,8,lambda q,u,p:blend('fff8e7','facccc',.35*(1-q)) if not winter or abs(u-.25)<.065 else 'c82538','silk')
    g.line([shaft(1,i/32) for i in range(32)],1.31 if winter else .48,FUR if winter else RED,'silk',7,loop=True)
    g.line([shaft(.038,i/32) for i in range(32)],.31,'cf4443' if winter else LIGHT,'silk',5,loop=True)
    g.loop((h.x,-.71,14.4),5.27,5.97,.31,GOLD)
    knot(g,(h.x,5.28,14.38),2.41)
    haw(g,(h.x+s*5.43,.83,16.11),1.63 if winter else .96)
    if winter:
        haw(g,(h.x+s*5.67,.58,19.3),1.85)
    else:
        leaf(g,(h.x+4*s,2,19),(s*4.43,-2,6.37),1.73,col=SNOW)
    tassel(g,(h.x+5.82*s,1.58,14.71),4.76,s*1.41,.54,RED if winter else GOLD)
    g.bone='foot'+t
    for k in (-1,1):
        g.stroke([(h.x+1.53*s,16.56,3.51),(h.x+1.5*s+k*2.5,15.37,5.91),
                  (h.x+s+k*2.93,12.01,7.33),(h.x+s+k*1.73,11.79,7.91),(h.x+s,12.7,7.89)],
                  .156,GOLD,'gold',5,10)
    knot(g,(h.x+s,12.6,7.96),1.22)

def skirts(g,winter):
    g.bone=lambda p:W('skirt','hips',smooth((p.z-86)/11))
    g.lathe([(72,15.6,11.22),(78,16.23,11.42),(88,15.32,11.09),(99,12,9)],'721b2e','silk')
    # Hem height, radii, number and depth of gores, material, shoulder and hem dye.
    layers=([(43.33,35.4,30.7,17,2.21,'silk','772336','c34853'),
             (49.72,37.1,32.71,14,2.64,'silk','79273c','a9374c')] if winter else
            [(60.21,33.6,28.92,18,2.11,'silk','d79483','fff4e4'),
             (65.45,34.41,29.85,15,2.43,'syrup','a5333d','e34a43'),
             (72.06,31.86,27.8,9,1.63,'silk','a02a36','e96648')])
    for layer,(z,r,d,lobes,pleat,mat,base,hem) in enumerate(layers):
        def drape(t,u):
            a=tau*u
            gap=len(layers)-1-layer
            f=(1-t)**(1.21+gap*(.63 if not winter else .51))
            wave=a*lobes+.69*t+layer*.91
            fluting=pleat*(cos(wave)-.13*cos(2*wave))
            width=12.4+(r-12.4)*f+fluting*f-gap*t*.44
            depth=9.75+(d-9.75)*f+fluting*f-gap*t*.44
            height=z+(100.7-z)*t+f*(1.38*sin(a*3+.5)+.41*fluting+2.13*sin(a))
            return V((cos(a)*width,sin(a)*depth,height))
        def shade(t,u,p):
            v=cos(tau*u*lobes+.69*t+layer*.91)
            c=blend(hem,base,t**1.3)
            if not winter and layer:
                c=blend(c,'ff983b',.83*clamp(1-t*6))
            return tint(c,.9+.093*v+.062*v**3)
        n=lobes*9
        g.grid(drape,n,9 if layer==len(layers)-1 else 6,shade,mat)
        # Turned hem shows the underside from the rear and from below.
        def underside(t,u):
            p=drape(t*.057,u)
            return V((p.x*(1-t*.05),p.y*(1-t*.05),p.z-.14*(1-t)))
        g.grid(underside,n,1,blend(hem,base,.33),'silk',reverse=True)
        g.line([drape(0,i/n) for i in range(n)],.28 if layer else .215,
               LIGHT if layer else (RED if winter else SNOW),'gold' if layer else 'silk',5,hint=Z,loop=True)
        if layer==len(layers)-1:
            def candy(t,u):
                a=tau*u
                high=(.213 if winter else .066)*(.97+.18*sin(7*a+.36)+.09*cos(13*a))
                p=drape(t*high,u)
                p.x*=1.014
                p.y*=1.014
                p.z-=.19*(1-t)
                return p
            def syrup(t,u,p):
                c=blend('ffb13b','932033' if winter else 'e04424',sqrt(t))
                return blend(c,'ffdc8c',.24*max(0,cos(u*tau*lobes*2))**4)
            g.grid(candy,n,4 if winter else 2,syrup,'syrup')
            g.line([candy(0,i/n) for i in range(n)],.39,'ffb246','syrup',6,hint=Z,loop=True)
            if winter:
                for j in range(7):
                    p=candy(0,(j+.64)/7)
                    g.gem(p-Z*.45,(.53,.53,1.03),'ff9731','syrup',7,6)
            else:
                for j in range(9):
                    for s in (-1,1):
                        pts=[]
                        for du,dt in curve([(0,.14),(.013,.19),(.031,.22),(.037,.185),(.03,.141),(.022,.171)],14):
                            p=drape(dt,j/9+du*s+.026)
                            pts.append(V((p.x*1.009,p.y*1.009,p.z)))
                        g.line(pts,lambda t:.078+.117*sin(pi*t),LIGHT,'gold',5)

def hanging(g,winter):
    # Draped chain and separate fruit-side and knot-side weights.
    s=-1 if winter else 1
    g.bone='skirt'
    g.stroke([(-12,6.7,96),(-9,10.3,92),(-4,13.25,89.7),(2,14.3,89.1),(8,11.66,91),(13,6.91,96)],
             .237,GOLD,'gold',6,22)
    g.bone='pendant'+suffix(s)
    if winter:
        g.stroke([(-8,11,95),(-9,14.13,88),(-12,16.47,84),(-14.92,19.66,78)],.29,BRONZE,'gold')
        for x,d,z in [(-10,15.23,88),(-14.6,15.32,86.2),(-7,18.13,85.2),(-11.61,18.25,83.72),
                      (-16.33,17.28,81.63),(-10,20.64,79.14),(-14,21.22,76.5)]:
            haw(g,(x,d,z),2.59,1)
        tassel(g,(-14.6,22.73,73.77),9.62,-3,1.16)
        g.bone='pendant.L'
        g.stroke([(10,10,94),(13.51,12.43,90),(15.72,14,86)],.29,'ac1427')
        knot(g,(15.8,14.56,86.2),5.03,c='da1f2a',petals=8)
        tassel(g,(18.07,16.31,82.1),10,4,1.53)
        g.stroke([(10.7,8.11,96.81),(14.23,9.53,92),(21.3,11.21,84.76),(28.9,14,77)],.32,GOLD,'gold',7,9)
        haw(g,(21.3,11.21,84.76),1.43)
        g.gem((29.4,14.35,76.41),(1.81,.44,3.44),GOLD,'gold',12,7,axis=(1,0,-1))
    else:
        g.stroke([(6,10.71,100.4),(10,13.41,94),(15,16.41,88.5),(19.42,19.41,82)],.34,GOLD,'gold')
        for j in range(3):
            haw(g,(7.9+2.36*j,12.6+1.72*j,97.78-3.31*j),2.11)
        q=V((18.72,19.42,84.13))
        haw(g,q,4.93,2)
        for dx in (-1,0,1):
            leaf(g,q+V((-2.2,1,4.13)),(dx*3.57-1.6,.31,2.33-abs(dx)),1.18)
        tassel(g,q+V((1,1.21,-4.92)),6.95,2.52,.92,GOLD)
        g.bone='pendant.R'
        knot(g,(-12,13.24,91.83),2.87)
        tassel(g,(-13.2,14.73,89.94),7.25,-2.73,.92,GOLD)
        g.bone='skirt'
        for s in (-1,1):
            g.stroke([(s,-12.31,96.06),(s*6.24,-14.62,98.11),(s*10.4,-14.81,94.4),
                      (s*8.71,-16.8,91.19),(s*4.51,-15,92.66),(0,-13.44,95)],
                     2.18,GOLD,'gold',8,15,hint=Z,aspect=.24,twist=lambda t:t*2.2)
            g.stroke([(0,-13.4,95),(s*5.1,-19.8,85),(s*9.63,-27.8,73),(s*13.72,-30.42,63),
                      (s*17.84,-32.33,54),(s*19.73,-31.61,45.36)],
                     lambda t:2.31+.91*sin(pi*t),lambda t,u,p:blend(GOLD,LIGHT,.75*(cos(u*tau)**8+t**6)),
                     'gold',10,21,aspect=.098,twist=lambda t:.3*s*sin(t*tau))
            haw(g,(s*19.73,-31.61,45.36),.67)
        g.gem((0,-15.2,95),(2.05,1.42,2.13),GOLD,'gold')

def down(g,pts,r,loop=False):
    def fleece(t,u,p):
        return blend('edccbf','fff4df',.64+.14*cos(43*t+14*u)+.16*sin(24*u))
    path=[V(p) for p in pts]
    if loop:
        path.append(path[0])
    path=curve(path,len(path)*3)
    if loop:
        path.pop()
    rows=g.line(path,lambda t:r*(.926+.036*sin(t*tau*7)+.019*cos(t*tau*13)),
                fleece,'down',16,twist=lambda t:.6*t,loop=loop,caps=False)
    if not loop:
        for i in (0,-1):
            g.gem(path[i],(.936*r,.94*r,.929*r),fleece,'down',18,12)
    for i in range(1,len(path)-1,2):
        for j in range(4):
            start=V(path[i])
            point=g.points[rows[i][(j*4+i*3)%16]]
            vec=V((point.x,-point.y,point.z))*100-start
            axis=(path[i+1]-path[i-1]).normalized()
            side=vec.cross(axis).normalized()
            flow=axis*(1 if loop or i>len(path)/2 else -1)
            wave=sin(i*3.57+j*2.42)
            direction=(flow+vec.normalized()*(.34+.12*wave)+side*(.24*wave)).normalized()
            origin=start+vec*(.884+.034*wave)
            g.gem(origin,(r*.245,r*.172,r*(.388+.055*wave)),fleece,'down',7,5,
                  axis=direction,hint=side)

def torso(g,winter):
    g.bone=lambda p:W('chest','neck',smooth((p.z-130)/4)) if p.z<136 else W('neck','head',smooth((p.z-136)/4))
    g.lathe([(125,7.46,6.11),(130.3,5.76,5.76),(134,4.94,5.19),(139.2,4.73,5.12),(141,5.32,5.13)],
            lambda q,u,p:blend(SKIN,'df9584',smooth((p.z-133)/5)),'skin',24)
    g.bone=lambda p: W('hips','spine',smooth((p.z-92)/10)) if p.z<103 else W('spine','chest',smooth((p.z-103)/11))
    g.lathe([(91,14.3,10.81),(98,12.76,9.93),(105,12.86,9.76),(112,14.1,10.46),(122,15.6,10.19)],
            '52192b','silk',36)
    if winter:
        block=[(95,17.95,13.59,.32),(96,17.84,13.44,.29),(100,15.02,11.7,.16),(106,13.66,10.7,.36)]
    else:
        block=[(102,14.32,11.27,.42),(103,14.25,11.19,.41),(106,13.56,10.68,.33)]
        for z in (97,100.8):
            g.loop((0,0,z),13.56,10.71,.29,GOLD,k=36)
    block+=[(110,14.63,11.28,.7),(115,16.16,12.43,1.45),(119,16.87,12.11,1.31),
            (123,17.32,10.76,.64),(126,17.41,9.43,.15),(128.21,16.32,8.16,0),
            (129.5,13.4,7.6,0),(130.8,8.72,6.26,0),(131.4,5.67,5.61,0)]
    def cloth(q,u,p):
        a=u*tau
        c=blend('a01d37','df413a',.34+.54*max(0,sin(a))+.11*cos(a*17+q))
        return blend(c,'5d1426',.29*bell_fold(p.z-105,6)*abs(cos(a)))
    g.lathe(block,cloth,'silk',48)
    def surface(x,z,back=False,raise_by=.19):
        r,d,y=profile(block,z)
        return V((x,y+(d*sqrt(max(.01,1-(x/r)**2))+raise_by)*(-1 if back else 1),z))
    z,r,d,y=block[0]
    g.loop((0,y,z+.26),r,d,.43,LIGHT,k=48)
    g.loop((0,y,z+1.03),r-.32,d-.19,.14,GOLD,k=48,n=5)
    g.lathe([(129.2,7.51,6.87),(131,6.88,6.68),(134.24,6.39,6.25),(135.41,6.22,6.18)],
            'a91d32' if winter else SNOW,'silk',30)
    g.loop((0,0,135.28),6.23,6.14,.25,LIGHT if winter else RED)
    def panel(a,b,w,shade,depth=.33):
        def cut(t,u):
            return surface(a[0]+(b[0]-a[0])*t+w*(2*u-1),a[1]+(b[1]-a[1])*t,False,depth)
        g.grid(cut,5,22,shade,'silk',closed=False)
        for side in (0,1):
            g.line([cut(i/22,side) for i in range(23)],.177,GOLD,'gold',5)
    if winter:
        panel((0,130.77),(0,95.11),.76,'e0833a')
        for z in (129.81,124.3,118.81,113.34,107.76):
            for s in (-1,1):
                g.loop(surface(2.47*s,z,False,.46),.92,.69,.277,GOLD,b=Z,k=12,n=5)
            g.rod(surface(-1.74,z,False,.62),surface(1.74,z,False,.62),.31,LIGHT,'gold',7)
            g.gem(surface(0,z,False,.71),(.74,.57,.55),GOLD,'gold',9,5)
        down(g,[(11.3*cos(a),8.43*sin(a),130.2-1.33*sin(a))
                for a in [2.01+5.41*i/30 for i in range(31)]],2.96)
    else:
        panel((-4.73,131.47),(7.49,117.14),2.28,'f3d1ac')
        panel((4.73,131.47),(-7.68,117.14),2.41,'fff3e1',.69)
        for s in [-1,1]:
            g.stroke([(s*6.11,1.24,134.91),(s*5.54,4.34,134.08),(s*3.53,6.34,132.12),
                      (0,7.19,130.09)],.29,RED,'silk',6,12)
        for s in (-1,1):
            def flounce(t,u):
                return surface(s*(10.21+u*2.08+.34*sin(t*31)*u+.56*cos(pi*t)),117.24+t*11.19,
                               False,.42+.41*sin(t*31)*u+.24*u)
            g.grid(flounce,4,29,lambda t,u,p:blend('e4aa9b',SNOW,.72+.24*sin(t*31)),'silk',closed=False,reverse=s>0)
            g.line([flounce(i/29,0) for i in range(30)],.29,GOLD,'gold',5)
        g.line([surface(i*.5-13,117.11,False,.5) for i in range(53)],.29,GOLD,'gold',6)
        knot(g,surface(-5.27,111.4,False,1.26),4.61)
        for s in (-1,1):
            g.stroke([(-5.27,14.1,110),(-5.27+s,13.26,104),(-5.3+s*1.8,12,98),
                      (-6.26+s*2,14.41,93+s*1.2)],.93,LIGHT,'silk',6,11,aspect=.18)
    brocade(g,surface,winter)

def bell_fold(x,w):
    return exp(-(x/w)**2)

def brocade(g,surface,winter):
    def vine(coords,back=False,r=.16,c=LIGHT):
        pts=[surface(x,z,back,.24) for x,z in curve(coords,16)]
        g.line(pts,lambda t:.02+r*sin(pi*t)**.51,c,'gold',5)
    for s in (-1,1):
        vine([(0,104.1),(3.7*s,108.3),(8.7*s,111.42),(11.1*s,117.7),
              (8.61*s,120.6),(5.3*s,118.2),(6.62*s,116.15),(8.6*s,117.36)],True,.27)
        for j in range(3):
            vine([(0,110.8+j*3.23),(s*2.8,113.77+j*3.23),(s*1.72,116+j*3.23),(0,117.2+j*3.23)],True,.29)
        if winter:
            knot(g,surface(7.71*s,121.51,False,.71),2.89)
            tassel(g,surface(8.11*s,118.38,False,.81),6.88,s*.7,.74)
            for z in (97.71,123.1):
                vine([(s*2,z),(s*5.2,z+1.2),(s*8.7,z+3.42),(s*11.37,z+2.13),(s*10.32,z+.9),(s*9.56,z+1.46)])
                vine([(s*5.6,z+1.4),(s*4.83,z+2.7),(s*3.58,z+3.42),(s*3.96,z+2.12),(s*5.6,z+1.4)],r=.24)
            knot(g,surface(10.46*s,102.42,False,.26),1.56)
        elif s==1:
            vine([(-4,109.11),(-1,112.68),(6.54,115.56),(9,112.46),(8.31,110.51),(5,110.42),(4.5,112.74),(6,112.81)],r=.23)
            knot(g,surface(4.62,115.8,False,.36),2.37)
    knot(g,surface(0,121,True,.66),2.06,True)

def open_hand(g,s,wrist,palm,winter):
    g.bone='hand'+suffix(s)
    v=(palm-wrist).normalized()
    broad=orth(v,X)*s
    front=orth(v,D)
    c='8c2535' if winter else 'ffe0cc'
    # Dorsal arch, knuckles, phalanges, nail beds and opposed thumb.
    g.line([wrist-v*2,wrist,palm-v*3.87,palm-v*1.13,palm+v*.61],
           [2.36,2.27,3.05,3.31,2.61],c,'silk' if winter else 'skin',14,
           hint=broad,aspect=lambda t:.88-.41*t)
    for i in range(4):
        x=(i-1.5)*1.534
        p=palm+broad*x-v*(.7+.226*abs(x))
        length=[6.12,6.76,6.36,5.13][i]
        delta=(v+broad*((i-1.54)*.109)+front*(.016*i-.04)).normalized()
        points=[p-v*.46,p+delta*(.25*length),p+delta*(.54*length)+front*.11,
                p+delta*(.8*length)+front*.54,p+delta*length+front*.96]
        r=[.84,.851,.781,.689][i]
        g.line(curve(points,8),lambda t:r*(1-.26*t**2-.5*t**17),
               lambda t,u,q:blend('ffe2cf','ffac9e',.46*t),'skin',8,hint=broad)
        if winter:
            g.line(points[:2],r*1.18,c,'silk',8)
        g.gem(points[-1]-delta*.74-front*.57,(r*.53,.126,.67),'ffb9b0','skin',7,5,axis=delta,hint=broad)
    thumb=palm-v*3.81-broad*1.89
    g.stroke([thumb,thumb-broad*1.51+v*1.22+front*.51,
              thumb-broad*2.61+v*3.27+front*1.47,thumb-broad*2.82+v*4.96+front*2.04],
             lambda t:1.35-.57*t-.32*t**13,lambda t,u,p:blend(c,'ffd7c7',smooth(4*t-1.4)),'skin',9,10)

SHAFT=V((.465,-.132,.885)).normalized()
GRIP=V((21.66,30.21,111.58))

def holding(g,wrist):
    g.bone='hand.L'
    a=SHAFT
    b=orth(a,X)
    f=a.cross(b)
    p=GRIP
    # Taper from the wrist, keeping the lined palm tangent to the grip.
    g.line([wrist-a*.24,(wrist+p)*.5+b*1.64,p+b*3.21,p+b*3.15+f*1.23],
           [2.42,3.27,3.96,3.42],'81182e','silk',12,hint=a,aspect=lambda t:.7-.235*smooth(t*2.4))
    for j in range(4):
        base=p+a*((j-1.5)*1.74)
        pts=[base+b*(2.81-.19*i)+f*.62 for i in range(2)]
        pts+=[base+b*1.89+f*1.81,base+b*.23+f*2.49,base-b*1.7+f*1.67,
              base-b*2.15+f*.12,base-b*1.52-f*1.62]
        g.stroke(pts[1:],lambda t:.87-.12*t-.23*t**8,
                 lambda t,u,q:blend('ffddcb','ee9382',t*.43),'skin',8,12,hint=a)
        g.stroke(pts[:3],.98,'8b2639','silk',8,5,hint=a)
    g.stroke([wrist+a*1.07,p-b*0.04-f*2.82+a*3.46,p-f*1.93-b*1.96+a*4.12,
              p-b*2.4+f*0.22+a*4.34,p-b*2.12+f*1.43+a*4.18],
             lambda t:1.43-.68*t,lambda t,u,q:blend('841c32',SKIN,smooth(t*5-1.5)),'skin',9,12,hint=b)

def arms(g,s,winter):
    a,b,c,d=joints(winter,s)
    t=suffix(s)
    g.bone=lambda p:W('arm'+t,'forearm'+t,smooth(((p-b).dot((c-a).normalized())+6.41)/12.82))
    u=(b-a).normalized()
    v=(c-b).normalized()
    ctrl=[a-u*3.73,a,a+u*5,a.lerp(b,.5),b-u*4,b,b+v*4,b.lerp(c,.54),c-v*3,c+v*.78]
    g.line(ctrl,[3.04,4.76,4.96,4.28,3.81,3.71,3.95,3.54,2.78,2.4],
           WINE if winter else SKIN,'silk' if winter else 'skin',14,hint=D)
    if winter:
        path=curve(ctrl[:7],21)
        sleeve=g.line(path,lambda q:spline([4.59,6.63,6.18,6.55,7.81,9.18,8.95],q),
                      lambda q,y,p:blend('ac2237','e34844',.69+.21*cos(6*tau*y+.3)+.1*sin(28*q)),
                      'silk',22,hint=D,aspect=1.02,twist=lambda q:.3*q)
        g.line([a-u*3.3,a-u*1.4,a+u*2,a+u*5.22],[4.51,6.34,7.42,7.14],'cf323d','silk',20)
        across=orth(u,D)
        direction=u.cross(across)
        g.loop(a+u*5.21,7.19,7.19,.23,GOLD,a=across,b=direction)
        across=orth(v,D)
        direction=v.cross(across)
        p=b+v*4
        down(g,[p+across*(8.23*cos(i*tau/22))+direction*(8.23*sin(i*tau/22)) for i in range(22)],1.7,True)
        g.line([b+v*3,b+v*6,c-v*2,c],[4.17,4.45,3.4,3.21],
               lambda q,y,p:blend('7b1127','ed5d25',q**3),'syrup',16)
        for i in (0,1):
            g.loop(c-v*(.45+i*.88),3.4,3.4,.4,GOLD,a=across,b=direction,k=16)
        def stitch(ctrl,width,steps=10):
            path=[g.sewn(sleeve,t,u*s,.18) for t,u in curve(ctrl,steps)]
            g.line(path,lambda t:width*(.18+.88*sin(pi*t)**.6),LIGHT,'gold',5,caps=False)
        # A five-lobed blossom nested between curling stems.
        for j in range(5):
            path=[]
            for zstep in range(11):
                phase=zstep*tau/10
                vec=V((.058*(1-cos(phase)),.037*sin(phase),0))
                vec=Quaternion(Z,j*tau/5)@vec
                path.append(g.sewn(sleeve,.542+vec.x,(-.026+vec.y*.77)*s,.21))
            g.line(path,.136,LIGHT,'gold',5,caps=False)
        g.gem(g.sewn(sleeve,.542,-.026*s,.22),.48,GOLD,'gold',8,5)
        stitch([(.41,-.215),(.45,-.142),(.56,-.128),(.648,-.091),(.694,.026),(.636,.141),(.52,.162),(.494,.092),(.54,.086),(.55,.127)],.23,24)
        stitch([(.53,-.137),(.58,-.204),(.63,-.168),(.612,-.117)],.37)
        stitch([(.67,.07),(.74,.14),(.776,.102),(.737,.066),(.723,.106)],.164)
        stitch([(.414,-.068),(.38,.003),(.408,.081),(.442,.054)],.19)
        stitch([(.674,-.12),(.742,-.187),(.832,-.207),(.877,-.163),(.825,-.126),(.799,-.172)],.215)
        g.line([g.sewn(sleeve,.796+.021*sin(tau*i/9),i/54,.185) for i in range(54)],
               .17,GOLD,'gold',5,loop=True)
    else:
        g.line(curve(ctrl,27),lambda q:spline([3.22,5.13,5.85,5.51,6.34,6.75,7.36,8.25,3.46,2.6],q),
               lambda q,y,p:blend('e2b69e','fff6e7',.78+.17*cos(8*tau*y+q*3)+.097*cos(q*30)),
               'silk',22,hint=D,aspect=.93,twist=lambda q:.76*q)
        q=a+u*2.39+X*(2.72*s)+D*2.48
        haw(g,q,6.21,1)
        a1=orth(u,D)
        g.loop(q+u*3.4,5.32,5.32,.31,GOLD,a=a1,b=u.cross(a1))
        knot(g,q+u*4.31+D*4.63,2.19)
        g.line([c-v*4.21,c-v*3.94,c,c+v*.74],[5.43,5.36,3.61,3.42],RED,'syrup',16)
        for k in (-1,1):
            leaf(g,c+D*3.41,(k*4.36,-.32,5.66),1.54,D,RED)
        for length,r in [(4.16,5.46),(0,3.63)]:
            across=orth(v,D)
            g.loop(c-v*length,r,r,.24,GOLD,a=across,b=v.cross(across),k=16)
    if winter and s==1:
        holding(g,c)
    else:
        open_hand(g,s,c,d,winter)

def lance(g):
    g.bone='spear'
    u=SHAFT
    a=orth(u,X)
    b=u.cross(a)
    def at(t,x=0,y=0):
        return GRIP+u*t+a*x+b*y
    g.line([at(-119),at(-118),at(-97),at(-13),at(10),at(54)],
           [1.11,1.39,1.41,1.29,1.34,1.1],
           lambda t,y,p:blend('a76331','ffd487',.53+.36*sin(tau*y*7+t*3)),'silk',18,hint=a)
    for t in (-117.8,-108,-103,-89,-84,-66,-48,-33,-16,-8,7,10,14):
        g.loop(at(t),1.42,1.42,.239,LIGHT if t%2 else GOLD,a=a,b=b,k=13,n=5)
    for t,r in [(-111.4,2.95),(-28,1.94),(-11.39,1.91),(10.28,1.83)]:
        g.line([at(t-r*1.49),at(t),at(t+r*1.49)],[.86,r+.29,.86],GOLD,'gold',6,hint=a,flat=True)
        g.line([at(t-r*1.12,0,1.26),at(t,0,1.67),at(t+r*1.12,0,1.26)],[.29,r*.82,.29],
               lambda f,y,p:blend('97152f','ff422f',cos(y*tau)*.52+.5),'syrup',4,hint=a,flat=True)
    # Leave the upper thumb clear while retaining the top end of the wrap.
    for base,l in [(-102.7,17),(-23,8.42),(5.6,2.21)]:
        for s in (-1,1):
            g.line([at(base+l*i/34,1.52*sin(i*.53*s),1.52*cos(i*.53*s)) for i in range(35)],
                   .31,'d51f31','silk',5)
    g.stroke([at(-99),at(-98,3),at(-101,5),at(-104,6.31)],.29,RED,'silk',6,10)
    tassel(g,at(-104,6.31),11.16,3.5,1.76)
    for j in range(3):
        t=22.6+13.24*j
        q=at(t)
        haw(g,q,7.36-j*.16,2)
        g.loop(q-u*4.28,5.94-j*.23,5.94-j*.23,.31,'ff9629','syrup',a=a,b=b,k=25)
        for s in (-1,1):
            p=q+a*s*(6.38-.21*j)-u*3.87
            g.stroke([p+Z*1.87,p,p-Z*1.67],lambda t:.53-.27*t,'ff991c','syrup',6,6)
            g.gem(p-Z*1.59,(.52,.52,.76),'ff9d2b','syrup',8,6)
    # Openwork amber spearhead. Side flames return toward the center ridge.
    g.line([at(53),at(56),at(61.7),at(66),at(73),at(80.4)],
           [1.61,3.88,3.23,3.91,1.8,.19],
           lambda t,y,p:blend('dc6618','ffdf67',.41+.44*cos(4*tau*y)+.24*t),'syrup',8,hint=a,aspect=.48)
    for s in (-1,1):
        g.stroke([at(53.14,3.78*s),at(53.74,8.23*s),at(58.47,9.17*s),
                  at(62.17,6.61*s),at(65.76,5.09*s),at(67.71,6.36*s)],
                 lambda t:.87+.73*sin(pi*t)-.54*t,'ffae26','syrup',8,19)
        g.stroke([at(55,3.41*s,1.43),at(59,5.51*s,1.46),at(63,1*s,1.8),
                  at(68,3.32*s,.73),at(77,.75*s,.31),at(81.3)],
                 lambda t:.23+.48*(1-t),LIGHT,'gold',6,16)
        g.gem(at(67.71,6.36*s),.73,LIGHT,'syrup',8,6)
    g.gem(at(80.57),.93,'ffc548','syrup')

def dress(g,winter):
    for s in (-1,1):
        legs(g,winter,s)
    skirts(g,winter)
    hanging(g,winter)
    torso(g,winter)
    for s in (-1,1):
        arms(g,s,winter)
    if winter:
        lance(g)
