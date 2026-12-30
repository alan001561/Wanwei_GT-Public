"""布面以局部横截面成形，条拼长裤、靴、交襟、短袄、护裙和背披各自分层。"""
from loom import *
from joints import leg,spine
from trims import braid,tassel,leaf

def palette(c):
    # Outer silk | shadow lining | piping | inner layer | hide | rope
    return pick(c,('f1a428','a54716','ffd376','fff2d8','633321','efb851'),
        ('b65a2a','54222a','fca338','772e1b','492324','dc8741'),
        ('d59340','713414','ffe29d','f6dfb9','572d20','cd9147'),
        ('518250','204338','dec582','fff9df','42302c','86a754'))

def boots(g,s):
    c=g.c
    body,edge,trim,inner,hide,rope=palette(c)
    _,knee,foot=leg(c,s)
    k=side(s)
    g.bone='foot'+k
    thick=pick(c,1,.914,1.133,.932)
    x,y=foot.x,foot.y
    def shoe(t,u):
        a=u*tau
        w,l,off=profile([(0,5.07,12.04,4.86),(.135,5.47,12.48,4.86),(.259,5.41,12.58,4.86),
                         (.43,5.33,12.11,4.88),(.533,5.16,11.61,4.81),(.636,4.93,9.94,3.31),
                         (.78,4.58,7.56,1.47),(1,4.66,5.91,0)],t)
        d=off+l*cos(a)
        dx=w*sin(a)*(1+.15*cos(a))*(1+.21*cos(a)**4)
        z=12*t+smooth((d-11)/6.5)*1.41+(1-smooth(t*3))*bell(d-2,2.36)*.87
        return V((x+thick*dx+s*.187*d,y+d,z))
    def dye(t,u,p):
        if t<.182: return '24191a'
        col=blend(hide,'a96738',.32+.12*cos(6*u*tau))
        if p.y-y>10.4: col=blend(col,trim,.76 if c==G else .2)
        return tint(col,1-.27*bell(t-.26,.1))
    g.grid(shoe,32,17,dye,'hide',caps=True,reverse=True)
    def band(t,width,col):
        g.line([shoe(t,j/32) for j in range(32)],width,col,'hide',5,loop=True)
    band(.176,.28,'342021')
    band(.214,.093,rope)
    for a in [0,.185,.815]:
        g.line([shoe(.223+.76*i/13,a) for i in range(14)],.118,blend(rope,hide,.57),'hide',5)
    g.line([shoe(.357+.439*pn(i/21),-.231+.462*i/21) for i in range(22)],.219,blend(rope,hide,.26),'hide',6)
    g.bone='calf'+k
    top=pick(c,25,42,32,33)
    def shank(z,a,lift=0):
        t=(z-9)/(top-9)
        w=(4.63+2.16*t+.71*bell(t-.81,.24)+.39*cos(5*pi*t))*thick
        pos=(foot+(knee-foot)*clamp((z-10)/39))
        return V((pos.x+(w+lift)*sin(a),pos.y+(w*1.1+lift)*cos(a),z))
    g.grid(lambda t,u:shank(8+t*(top-8),u*tau),24,14,
           lambda t,u,p:tint(hide,1.05+.14*cos(tau*(2*u+.19))+.12*sin(4*pi*t)),'hide',caps=True,reverse=True)
    for t0 in [top-4.51,12.69]:
        dark=blend(hide,'170c11',.39)
        g.grid(lambda t,u:shank(t0+3.05*t+.78*sin(tau*u),u*tau,.681),24,4,
               lambda t,u,p:blend(dark,hide,.94*pn(t)),'hide',reverse=True)
        g.line([shank(t0+2.92+.78*sin(tau*i/32),tau*i/32,.696) for i in range(32)],.12,rope,'silk',5,loop=True)
        if c in (G,H):
            p=shank(t0+1.53,s*.48,1.04)
            g.loop(p,1.46,1.81,.35,GOLD,a=X-D*s*.48,b=Z,k=12)
            g.rod(p-X,p+X,.17,GOLD,'gold')
    if c!=H:
        for sign in (-1,1):
            g.line([shank(10+(top-11)*i/39,sign*(i/39*2.87*pi-.54),.63) for i in range(40)],
                   .59 if c!=G else .83,rope if c==ZG else tint(hide,1.41),'silk',7,aspect=.63)
    if c in (Y,ZG):
        line=[shank(top-1.55+.43*sin(a*2),a,1.04) for a in [tau*i/18 for i in range(19)]]
        braid(g,line,.95,[rope,tint(rope,.78)],10,1,hint=Z)
    if c==G:
        for j in range(36):
            a=tau*j/36
            p=shank(top-2.35,a,.26)
            g.rod(p,shank(top-6.3+1.49*sin(51*j),a,2.3),[.71,.43],tint(rope,.87+.14*(j%3)),'silk',5)
        p=shank(top,.32*s,-.58)
        g.gem(p,(5.49,2.31,7.14),lambda t,u,p:blend('963f1a','fac261',t),'crust',16,12,axis=Z+X*s*.36)
    if c==Y:
        g.grid(lambda t,u:shank(top-1+5.4*t+sin(tau*u),tau*u,.63),26,5,
               lambda t,u,p:blend('9f4e1a','ffca63',pn(t)),'silk',reverse=True)
        for sign in (-1,1):
            g.line([shank(top+1.71+sign*2.12*sin(a),a,1.02) for a in [tau*i/30 for i in range(30)]],
                   .66,trim,'silk',7,loop=True)

def trouser(g,s):
    c=g.c
    body,edge,trim,inner,hide,rope=palette(c)
    k=side(s)
    hip,knee,foot=leg(c,s)
    low=pick(c,26.3,39.3,29.7,30.8)
    def pants(t,u):
        z=low+(94-low)*t
        a=tau*u
        cent=foot.lerp(knee,(z-10)/39) if z<49 else knee.lerp(hip,smooth((z-49)/37))
        r=profile([(0,6.27),(.064,7.4),(.151,11.27),(.259,12.22),(.41,11.78),(.637,10.91),(.84,10.65),(1,9.27)],t)[0]
        r*=pick(c,1,.854,1.08,.964)
        l=1+.058*sin(7*a+t*6)+.041*cos(9*a-4*t)+.072*cos(29*t+2.7*cos(3*a))*bell(t-.26,.23)
        return V((cent.x+r*l*sin(a),cent.y+(r*.94+t)*l*cos(a),z+(.72+.65*bell(t-.2,.17))*sin(4*a+t*6)))
    def dye(t,u,p):
        a=u*tau
        col=pick(c,'fff0cf','4d3028','eed6ad','f5ead4')
        return tint(col,.945+.047*sin(7*a+t*6)+.079*cos(29*t+2.7*cos(3*a))*bell(t-.26,.23)-.29*smooth((t-.64)/.28))
    g.bone=lambda p:W('calf'+k,'thigh'+k,smooth((p.z-41)/16)) if p.z<70 else W('thigh'+k,'pelvis',smooth((p.z-76)/15))
    g.grid(pants,36,27,dye,'silk',caps=True,reverse=True)
    if c in (Y,ZG):
        for i in range(2 if c==Y else 1):
            def patch(t,u):
                a=s*((.124 if c==Y else .211)+i*.311+.087*(t-.42)+(.16 if c==Y else .125)*(2*u-1))
                p=pants(t,a)
                return p+V((sin(a*tau),cos(a*tau),0))*(.43+.33*pn(u))
            g.grid(patch,16,27,lambda t,u,p:tint(blend(edge,body,.43+.57*pn(u,.55)),.96+.063*cos(26*t+u*6)),
                   'silk' if c==Y else 'leaf',closed=False,reverse=s==1)
            for u in (0,1,.53):
                g.line([patch(j/27,u) for j in range(28)],.122 if u!=.53 else .083,trim,'silk',5)
    else:
        for u in (.237,.262):
            g.line([pants(i/27,s*u) for i in range(28)],.152,blend(hide,inner,.65),'silk',5)
    if c==H:
        def harness(t,u):
            a=tau*u
            p=pants(.38+.055*t+.061*s*sin(a),u)
            return p+V((sin(a),cos(a),0))*.62
        g.grid(harness,36,4,hide,'hide',reverse=True)
        g.loop(harness(.5,.052),1.41,1.98,.24,GOLD,b=Z,k=12)

def torso(c,z,a,offset=0):
    w,d,y=profile([(84,17.14,11.52,-.47),(90,16.87,11.57,-.25),(97,14.13,9.82,0),
                   (103,13.26,9.39,0),(108,14.41,10.33,0),(117,16.28,11.48,.13),
                   (126,19.56,12.53,.76),(132,20.81,11.73,.37),(136,20.36,10.47,.12),
                   (139,17.8,9.15,0),(142.4,10.64,7.94,-.08),(144.41,6.57,6.84,-.19)],z)
    bulk=pick(c,1,.94,1.131,.948)
    cloth=(.27*sin(a*9+z*.156)+.38*sin(11*a-z*.25))*bell(z-109,12.5)
    return V(((w*bulk+offset+cloth)*sin(a),y+(d*bulk+offset+cloth)*cos(a),z))

def welt(g,fn,t0,t1,u0,u1,r,col,mat='silk',steps=23):
    g.line([fn(lerp(t0,t1,i/steps),lerp(u0,u1,i/steps)) for i in range(steps+1)],r,col,mat,6)

def bodice(g):
    from visage import complexion
    c=g.c
    body,edge,trim,inner,hide,rope=palette(c)
    bulk=pick(c,1.,.96,1.154,.978)
    g.bone=lambda p:W('chest','neck',smooth((p.z-140)/6.6)) if p.z<147 else W('neck','head',smooth((p.z-147)/6.2))
    g.lathe([(h,w*bulk,d*bulk,y) for h,w,d,y in [(137,10,8.96,0),(141,7,7,0),(145,5.56,6,0),
            (149,5.46,5.96,0),(152.51,5.81,6.52,-.13),(156.43,6.01,6.93,-.39)]],
            lambda t,u,p:tint(complexion(c),.73+.23*sin(pi*t)),'skin',28)
    g.bone=spine
    def base(t,u): return torso(c,85+59*t,tau*u)
    g.grid(base,52,32,lambda t,u,p:tint(pick(c,inner,body,inner,body),.94+.061*sin(7*u*tau+5*t)-.22*bell(t-.32,.08)),
           'silk',caps=True,reverse=True)
    def collar(t,u):
        a=u*tau
        r=bulk*(7.41-.49*t)
        return V((r*sin(a),r*cos(a),140+t*7.81-(3.21+2*t)*max(0,cos(a))**4))
    g.grid(collar,40,7,inner,'silk',reverse=True)
    welt(g,collar,1,1,0,1,.29,trim)
    welt(g,collar,.86,.86,0,1,.13,edge)
    for s in (-1,1):
        def lapel(t,u):
            z=143.93-t*(21 if s==-1 else 39)
            a=s*lerp(1.12,-.19 if s<0 else -.83,t**.79)
            a+=s*(u-.5)*(.84-.39*t)
            return torso(c,z,a,.92+(.42 if s>0 else 0)+.29*pn(u))
        g.grid(lapel,9,28,lambda t,u,p:blend(edge if c!=G else body,inner,.91*smooth((.94-u)*8)),
               'silk',closed=False,reverse=s<0)
        for u in (0,.19,.948,1):
            welt(g,lapel,0,1,u,u,.229 if u in (0,1) else .105,trim if u else IVORY)
    if c==G:
        def corslet(t,u):
            a=(u-.5)*tau
            return torso(c,100+t*(23.22+4.6*max(cos(a),0)),a,1.3)
        g.grid(corslet,48,14,lambda t,u,p:blend('853b18','dd8b37',.48+.41*t+.08*sin(12*tau*u)),'hide',reverse=True)
        for u in (.35,.431,.569,.65):
            welt(g,corslet,0,1,u,u,.29,trim)
        for s in [-1,1]:
            def plate(t,u):
                a=s*(-.453+.91*t+u*(1.61-.41*t))
                z=114.71+16.47*t+3.46*pn(u)-1.33*u
                return torso(c,z,a,2.08+2.14*pn(t)*pn(u)+(.68 if s>0 else 0))
            g.grid(plate,23,16,lambda t,u,p:blend('b96323','ffcd71',.42+.38*pn(u)+.18*sin(p.x*1.3+p.z)),'crust',closed=False,reverse=s>0)
            for v in (0,1):
                welt(g,plate,0,1,v,v,.48,trim)
                welt(g,plate,v,v,0,1,.48,trim)
            for j in range(12):
                g.gem(plate(.056,.06+.075*j),.205,GOLD,'gold',7,4)
            def strap(t,u):
                return torso(c,128+t*14.21,s*(.68+.35*t+.32*u),3.31)
            g.grid(strap,6,11,hide,'hide',closed=False,reverse=s>0)
            for u in (.1,.91): welt(g,strap,0,1,u,u,.11,rope)
            g.loop(strap(.411,.5),2.6,2.83,.42,GOLD,a=X-D*s*.84,b=Z,k=12)
    if c in (Y,H,ZG):
        for s in (-1,1):
            def coat(t,u):
                a0=pick(c,.654,.024,.6,.315)+.22*t+.29*t**5
                if c==H: a0+=.42*(.41-t)
                a=s*lerp(a0,pi,u)
                low=pick(c,108.4,96,101,99)+2.91*cos(2*a-1)
                return torso(c,lerp(low,142.34,t),a,1.71+.34*sin(a*7+4*t)+.27*pn(t))
            g.grid(coat,30,22,lambda t,u,p:blend(edge,body,.67+.26*pn(t)+.075*cos(13*u)),
                   'leaf' if c==ZG else 'silk',closed=False,reverse=s>0)
            for t in (0,.057):
                welt(g,coat,t,t,0,1,.53 if not t else .156,edge if not t else trim)
            for u in (0,.029,.091):
                welt(g,coat,0,1,u,u,.547 if not u else .179,edge if not u else trim)
            for j in range(6):
                p=coat(.14+.096*j,.059)
                g.gem(p,(.26,.183,.42),trim,'silk',6,4,axis=Z+X*.42*s)
            if c==Y:
                p=coat(.637,.056)
                g.loop(p,1.56,2.09,.42,GOLD,a=X-D*.65*s,b=Z)
                g.stroke([p+Z*3.56,p+D+Z*1.86,p+D,p-X*s],.44,GOLD,'gold')
    if c in (H,ZG):
        def cowl(t,u):
            a=tau*u
            z=138.1+7.61*t-7.77*max(0,cos(a))**4
            return torso(c,z,a,1.8+.88*pn(t))
        g.grid(cowl,44,12,lambda t,u,p:blend(edge,body,pn(t)*.64),'silk',reverse=True)
        for j in (0,.19,.89,1): welt(g,cowl,j,j,0,1,.33 if j==0 else .164,trim,steps=44)
        if c==H:
            for i in range(29):
                f=i/29
                p=cowl(.89,f)
                q=V((sin(tau*f),cos(tau*f),.37))
                g.stroke([p-Z*3,p+q,p+2.72*q+Z*(1.76+sin(i))],
                         lambda t:.041+1.76*pn(t,.76),lambda t,u,p:blend('bd5e1e','ffde68',t),
                         'silk',7,6,hint=V((cos(f*tau),-sin(f*tau),0)),aspect=.43)
        p=cowl(.26,.044)+D*.87
        g.loop(p,2.11,2.84,.41,GOLD,b=Z)
        g.gem(p,(1.97,1.21,2.56),'ee5e0e' if c==H else 'baf4bd','ember' if c==H else 'jade',12,9,flat=True)

def sash(g):
    c=g.c
    body,edge,trim,inner,hide,rope=palette(c)
    g.bone=spine
    b=pick(c,1,.973,1.115,.957)
    def waist(t,u,layer=0):
        a=tau*u
        w=16.26+1.18*cos(pi*t)+layer+.45*cos(11*t+sin(2*a))
        return V((w*b*sin(a),(w*.724+.74)*b*cos(a),92.24+12.87*t+1.12*sin(a+.4)))
    g.grid(waist,44,16,lambda t,u,p:blend(tint(hide,.67),hide,pn(t*.82)),'hide',caps=True,reverse=True)
    for i in (0,1):
        def band(t,u):
            return waist(.16+.33*i+t*.32+(.189 if i else -.187)*sin(tau*u-.18),u,1+i*.39)
        base=pick(c,'865035','784024',LINEN,'534037') if i else pick(c,hide,hide,'c1a075',edge)
        g.grid(band,48,5,lambda t,u,p:tint(base,.86+.19*pn(t)),'hide' if c!=G else 'silk',reverse=True)
        for j in (.09,.93): welt(g,band,j,j,0,1,.126,blend(rope,base,.46),steps=48)
    if c!=H:
        for h in (.41,.56):
            braid(g,[waist(h+.044*cos(tau*i/24),i/24,2.24) for i in range(25)],.814,
                  [rope,blend(rope,LIGHT,.41)],19,1,hint=Z)
        p=waist(.47,.038,3.11)
        for s in (-1,1):
            g.stroke([p,p+X*2.17*s+Z*2.12,p+X*3.61*s-D*.23,p+X*2.17*s-Z*1.82,p],
                     .531,GOLD if c==Y else rope,'gold' if c==Y else 'silk')
            g.stroke([p,p+X*s*1.26-Z*4.31+D,p+X*s*3.22-Z*(7.31+s)+D*1.86],.38,rope,'silk')
        g.gem(p,(1.32,.98,1.34),trim,'gold')
    else:
        for j in (0,1):
            p=waist(.29+.31*j,-.061+j*.126,2.31)
            g.loop(p,2.62,1.97,.38,GOLD,a=X+D*(.29-.64*j),b=Z+X*(.21-.42*j),k=12)
            g.rod(p-X*2,p+X,.194,GOLD,'gold')
            for n in range(5):
                g.gem(waist(.34+.28*j,.13+n*.06,1.87),.45,BRONZE,'gold',8,5)

def tails(g):
    c=g.c
    body,edge,trim,inner,hide,rope=palette(c)
    g.bone=lambda p:W('pelvis','hem',smooth((98-p.z)/16))
    # Outer panels fan around the thighs. The lining extends below the outer hem.
    def make_panel(s,left,right,length,motif,col,mat,shift=0):
        def panel(t,u):
            phi=lerp(left,right,u)
            a=s*(phi+.127*t*t*sin(phi*2.37)+.141*t)
            low=length
            if motif=='leaf': low*=.62+.41*u+.16*pn(u)
            if motif=='flame': low+=2.1*sin(16*u+phi)+2.21*cos(8*u)+4.7*pn(u*3,.69)+4.21*sin(5*phi)
            if motif=='armor': low+=1.97*pn(u,.55)+.24*cos(34*u)
            if motif=='sun': low*=.86+.14*pn(u)
            z=96.6-t*low
            wave=(.96*sin(6*phi+t*2)+.49*cos(11*phi-t*3))*t
            r=16.18+pick(c,13.8,22.8,13.6,14.2)*t**.87+wave+shift
            d=11.8+pick(c,6.63,10.52,8.12,7.13)*t**.85+wave+shift
            return V((r*sin(a),d*cos(a)-t*t*(5.31 if c==H else 1.41),z))
        def pigment(t,u,p):
            v=blend(edge,col,.65+.33*pn(u,.69))
            if motif=='flame':
                f=t+.051*sin(17*u+t*2)+.029*sin(41*u)+.027*cos(73*u)
                v=blend(v,'3d1922',smooth((f-.69)/.22))
                v=blend(v,'ff7a09',smooth((f-.874)/.126))
                v=blend(v,'ffe455',smooth((f-.983)/.096))
            if motif=='leaf': v=blend(v,'96b951',.33*t+.16*cos(39*u+4*t))
            return tint(v,.94+.09*cos(11*u+t*4))
        count=52 if motif=='flame' else 18
        g.grid(panel,count,17,pigment,mat,closed=False,reverse=s<0)
        for u in (0,1):
            welt(g,panel,0,1,u,u,.363,trim if motif!='sun' else edge)
            welt(g,panel,.03,.944,.032 if u==0 else .968,.032 if u==0 else .968,.117,trim)
        welt(g,panel,1,1,0,1,.354,trim,'ember' if motif=='flame' else 'silk',steps=count)
        if motif=='flame':
            for i in range(6):
                p=panel(1,(i+.39)/6)
                q=p-Z*(2.21+4.2*abs(cos(i*17.27)))
                g.line([p,p.lerp(q,.69),q],[.75,.22,.47],'ff9116','ember',7)
                g.gem(q,(.62,.62,1.03),'ffaf1b','ember',8,6)
        if motif=='leaf':
            welt(g,panel,.043,1,.291,.823,.153,trim,'silk')
            for i in range(7):
                h=.13+.096*i
                welt(g,panel,h,h+.23,.291+h*.53,.947,.069,'b1c56e','leaf',steps=8)
                welt(g,panel,h,h+.18,.291+h*.53,.058,.069,'b1c56e','leaf',steps=8)
        if motif in ('armor','sun'):
            for i in range(7):
                p=panel(.921,.101+.133*i)
                g.gem(p,.287,GOLD,'gold',6,4)
            welt(g,panel,.858,.858,0,1,.14,trim)
            for i in range(7):
                u=.04+i*.14
                welt(g,panel,.789,.86,u,u+.06,.129,trim,steps=3)
                welt(g,panel,.86,.789,u+.06,u+.12,.129,trim,steps=3)
        return panel
    for s in [-1,1]:
        if c==Y:
            make_panel(s,.348,pi,29,'sun',body,'silk')
            make_panel(s,.75,2.54,21,'sun',hide,'hide',1.4)
        if c==H:
            make_panel(s,.043,pi,41,'flame','ffac30','silk',-.57)
            make_panel(s,.23,pi,35,'flame',body,'silk',1.64)
        if c==G:
            for j,col in enumerate([hide,body,hide,'be802d']):
                make_panel(s,.291+j*.716,.986+j*.716,24+2*cos(j*2),'armor',col,'hide' if j%2==0 else 'silk',.28)
        if c==ZG:
            for j in range(4):
                make_panel(s,.087+j*.749,1.12+j*.749,[39,55,44,49][j],'leaf',[body,'72984a','346344',body][j],'leaf',1.1-j*.61)
            leaf(g,[(s*15,0,94),(s*24,-6,81),(s*36,-18,79),(s*42,-21,68),(s*47,-18,65)],
                 4.05,'315736','89b568',hint=Z,twist=1.44*s)
    if c==G:
        make_panel(1,-.419,.315,27,'armor','eda84d','silk',2.15)

def cape(g):
    c=g.c
    if c not in (H,G): return
    g.bone=lambda p:W('chest','mantle',smooth((138-p.z)/24))
    def cloth(t,u):
        h=2*u-1
        if c==G:
            w=20.11+39.82*t**.81
            x=h*w+1.71*sin(3*t)
            z=141-7*h*h-t*(65+12*h**4+5.67*sin(4*h)+1.2*sin(19*h)+2.24*sin(37*h))
            y=-12.2+9*h*h-(24-13*h*h)*t
        else:
            x=(17.81+14.2*t)*h-37.5*t**1.95
            z=143-5.82*h*h-t*(53+10.8*h*h+6*sin(4*h)+2.2*cos(26*h))+6.44*t*t
            y=-11+8*h*h-32*t
        return V((x,y+(1.45+2.61*t)*sin(h*11+t*4)+.87*cos(h*18-t*4),z))
    def tone(t,u,p):
        base=blend('7b4021','e4aa5d',.6+.19*cos(u*24+t*4)) if c==G else blend('441d24','844021',.3+.29*cos(24*u+4*t))
        if c==H: base=blend(base,'ff9514',smooth((t-.87+.06*sin(u*26))/.13))
        return tint(base,1-.27*smooth((.31-t)/.31))
    g.grid(cloth,64,26,tone,'silk',closed=False)
    for u in (0,1): welt(g,cloth,0,1,u,u,.52,'b57232')
    welt(g,cloth,1,1,0,1,.446,GOLD,'ember' if c==H else 'silk',steps=64)
    welt(g,cloth,.926,.926,0,1,.181,GOLD,steps=64)
    if c==G:
        for i in range(93):
            p=cloth(1,i/93)
            g.rod(p,p+V((.77*sin(21*i),.24,-1.04-3.21*abs(cos(33*i)))),[.34,.063],'dbaf71','silk',5)

def outfit(g):
    for s in (-1,1):
        boots(g,s)
        trouser(g,s)
    bodice(g)
    cape(g)
    tails(g)
    sash(g)
