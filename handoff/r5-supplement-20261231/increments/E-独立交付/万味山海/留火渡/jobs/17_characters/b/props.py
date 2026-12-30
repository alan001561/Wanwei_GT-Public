"""糕模、酥瓣刀、舂杵、蒸笼铲和背部食印。"""
from ornaments import *
from rig import shaft

def rice(g,p,r,n=D,a=X):
    b=a.cross(n)
    tile(g,p,a,b,n,r,.88*r,.601*r,'ffdb9c','cake',.59)
    p+=n*.542*r
    def sauce(t,u):
        x,y=square(tau*u,.59)
        v=.058+.94*t
        drip=(.33+.54*cos(tau*u*6+1.13)**6+.08*sin(4*tau*u))
        return p+r*((a*x+b*y*.88)*v+n*(.135-.077*t**2-.37*t**11*drip))
    g.grid(sauce,52,9,lambda t,u,q:blend('7a190e','c34113',t**3),'syrup',reverse=True)
    g.line([sauce(1,i/52) for i in range(52)],.043*r,'a02c11','syrup',7,hint=n,loop=True)
    g.gem(p+n*r*.127,r*.102,g.glaze,'syrup',9,6)
    for i in range(37):
        v=i*2.4
        q=p+r*((a*cos(v)+b*sin(v))*(.066*sqrt(i))+n*(.16+.032*cos(i*2.37)))
        g.gem(q,r*(.034+.019*sin(i*1.41)),g.trim,'cake',5,4)

def sponge(g,p,a,b,n,r):
    for off,h,c in [(-.35,.18,'fff2d7'),(.01,.32,'ffd683'),(.34,.091,'da803b'),(.42,.098,'fff6e6')]:
        tile(g,p+n*r*off,a,b,n,r,.67*r,r*h,c,power=.21)
    flower(g,p+n*.53*r,.36*r,'ffc635',n=n,count=4)
    for j in range(3):
        q=p+(.42*cos(j*2.4)*a+.31*sin(j*2.4)*b+.53*n)*r
        flower(g,q,r*.137,'ffbc26',n=n,count=4,full=False)

def badge(g):
    g.bone='chest'
    p=V((0,-12.07,115.73))
    n=-D
    g.loop(p+D*.66,8.29,8.29,.36,g.trim,a=X,b=Z,k=40)
    g.gem(p+D*.73,(8.19,.96,8.19),g.dark,'silk',34,16)
    for s in (-1,1):
        leaf(g,p+D*1.11+X*7*s,V((s*4.61,1.46,5.53)),1.68,g.trim,n)
    if g.id==0:
        stamp(g,p,5.26,n,X+Z,True)
    elif g.id==1:
        flower(g,p,7.6,'f69d98',n,5)
        g.gem(p+n*1.69,1.61,'8d1833','syrup')
    elif g.id==2:
        rice(g,p,5.63,n)
    else:
        for i in range(2):
            q=p+Z*(5.72*i-2.93)
            tile(g,q,X,Z,n,5.39,2.8,1.78,'f5cb83')
            tile(g,q+Z*1.85,X,Z,n,5.36,.54,1.86,'fff5d9')
        flower(g,p+n*2.21,2.77,n=n,count=4)

def staff(g):
    g.bone='staff'
    p,a,b=shaft(g)
    n=(D*.86+b*.51).normalized()
    y=a.cross(n)
    def at(t,d=0,h=0):
        return p+a*t+D*d+b*h
    length=g.choose((-58,49),(-45,43),(-56,46),(-58,48))
    def wood(t,u,q):
        v=.44+.19*sin(23*u*tau+t*3)+.16*sin(8*u*tau+t*5)+.16*sin(17*u*tau-t*6)
        c=g.choose(blend('70422b','be8755',v),blend('7e2941','ee7981',v),blend('87411d','ebb467',v),
                   blend('eabc76','fff1cb',v))
        return blend(c,CREAM,.26*bell(t-.5,.31))
    g.line([at(length[0]+(length[1]-length[0])*i/24) for i in range(25)],1.397,wood,'wood',28,hint=D)
    def ring(t,r,color=GOLD):
        g.loop(at(t),r,r,.21,color,'gold',a=b,b=D,k=18,n=6)
    def wrap(lo,hi,c):
        g.rod(at(lo),at(hi),1.56,c,'silk',20)
        count=round((hi-lo)*4)
        g.line([at(lo+(hi-lo)*j/count,1.56*cos(j*.91),1.56*sin(j*.91)) for j in range(count+1)],.146,
               tint(c,1.31),'silk',6,hint=a)
        ring(lo,1.62)
        ring(hi,1.62,LIGHT)
    for s in (-1,1):
        end=length[int(s>0)]
        ring(end-4.3*s,1.44)
        g.line([at(end-s*4),at(end-s*1.9),at(end-s*.6),at(end+s*.15),at(end+s*1.61)],
               [1.44,1.83,2.41,2.52,1.64],g.trim,'gold',16)
        ring(end,2.58,LIGHT)
    if g.id==0:
        wrap(-51,-23,g.dark)
        wrap(36,44,g.dark)
        stamp(g,at(-66),9.77,n,a,True)
        q=at(58)
        tile(g,q,a,y,n,11.44,6.29,1.44,'c2b36a',power=.27)
        tile(g,q+n*1.29,a,y,n,10.43,5.21,.39,'958d4e',power=.26)
        pts=[]
        for j in range(48):
            x,z=square(tau*j/48,.28)
            pts.append(q+a*x*10.86+y*z*5.76+n*2.21)
        g.line(pts,.76,'e9dd90','cake',9,hint=n,loop=True,aspect=.82)
        for j in range(5):
            pos=q+a*(j*2.18-4.74)+y*(2*sin(j*2.23))+n*2.31
            g.gem(pos,(1.11,.84,1.67),g.glaze,'syrup',11,7,axis=y*cos(j)+a*sin(j))
    if g.id==1:
        wrap(-39,-28,g.dark)
        wrap(31,38,g.dark)
        g.line([at(-44),at(-51),at(-57),at(-67),at(-73)],
               [2.87,7.56,7.1,3.11,.068],lambda t,u,p:blend('ffebcb','da7532',abs(cos(tau*u))**6+t**5),
               'cake',16,hint=b,aspect=.24)
        for s in (-1,1):
            leaf(g,at(-42),-a*11+b*s*13,3.66,'fff4eb',D)
            leaf(g,at(-42),a*5+b*s*9.57,2.49,'d16b41',D)
            g.stroke([at(-47,1,5*s),at(-55,1.11,7*s),at(-64,.67,4.39*s),at(-73,0,0)],
                   lambda t:.38-.31*t,GOLD,'gold',6,13)
        flower(g,at(-51,1.49),10.07,'ffb079',D,5,.24)
        flower(g,at(-51,2.38),8.87,'f5878b',D,5,.24)
        g.gem(at(-51,4.63),1.94,'771f35','syrup',14,9)
        g.line([at(44),at(47),at(50.34)],[.72,2.16,.08],GOLD,'gold',6,flat=True)
        g.stroke([at(42),at(48,0,-3),at(56,0,-4)],.31,g.main,'silk')
        g.gem(at(56,0,-4),1.39,g.dark,'syrup')
    if g.id==2:
        wrap(-49,-43,'52221a')
        wrap(36,43,'52221a')
        # 棒槌是带木质压底的横柱；糯米团、焦糖和豆粉分层，不共用手柄材质。
        tip=at(-57)
        g.rod(tip-b*10.7,tip+b*9.95,3.57,'804021','wood',22)
        g.rod(tip-b*10.9,tip-b*8.98,5.76,'b47641','wood',22)
        for z in [-10.4,-9.54,8.81]:
            g.loop(tip+b*z,5.78 if z<0 else 3.63,5.78 if z<0 else 3.63,.19,GOLD,a=a,b=D)
        rice(g,tip,7.45,n,a)
        # 铲头的金包边、突榫铆钉和沿下缘凝出的糖丝。
        plate=at(56.5)
        tile(g,plate,a,y,n,14.8,6.86,1.4,'e59a47','gold',.22,36)
        tile(g,plate+n*.6,a,y,n,14.19,6.33,1.04,'a65a29','wood',.24,36)
        tile(g,plate-a*10.2+n*1.68,a,y,n,4.42,1.49,.83,'77301a','wood')
        g.gem(plate-a*8.81+n*2.52,.49,GOLD,'gold')
        for j in range(11):
            offset=-5.0+j*.99
            trace=[plate+a*x+y*(offset+.088*sin(x*.73+j))+n*1.69 for x in range(-10,12)]
            g.line(trace,.047,'ce8a50','wood',4,hint=n)
        for j in range(3):
            end=plate+a*(10.6-j*4.47)-y*5.96
            drip=end-Z*(3.65+1.15*j)+D*.74
            g.stroke([end+y*3+n*1.86,end+n*1.66,end-y*.6+n*.4,drip],
                     lambda t:.62-.46*t,'ad3912','syrup',8,16)
            g.gem(drip,(.45,.52,.88),'e76a22','syrup',12,8)
        for t in [-45,40]:
            cord=at(t,1.78,-1.4)
            g.stroke([cord,cord-Z*2.4+D,cord-Z*4.91],.26,g.dark,'silk')
            tassel(g,cord-Z*5.0,6.61,1.12,1.24,g.main)
    if g.id==3:
        for s,offset in [(-1,-58),(1,53)]:
            wrap(*sorted((offset-s*16,offset-s*9)),'b27d44')
            tray=at(offset)
            tile(g,tray,a,y,n,9.91,6.87,.67,'e2a44d','gold',.26,36)
            tile(g,tray+n*.54,a,y,n,9.34,6.27,.4,'eace96','wood',.26,36)
            sponge(g,tray+n*5.06,a,y,n,8.62)
            for h in [-1,1]:
                base=tray-a*s*8.86+y*h*2.3+n*1.37
                leaf(g,base,-a*s*5.87+y*h*1.98,1.37,g.trim,n)
                flower(g,base,2.56,'ffdf7e',n,count=4)
            base=tray+a*s*8.6
            along=a*s
            length_tip=15.32 if s>0 else 6.18
            for turn in [0,pi/2]:
                side=y*cos(turn)+n*sin(turn)
                g.line([base,base+along*3.41,base+along*length_tip],
                       [1.23,2.96,.054],LIGHT if turn else GOLD,'gold',4,hint=side,aspect=.33,flat=True)
            for j in range(5):
                shaft_p=tray-a*s*(9.8+j*1.41)+D*1.42
                leaf(g,shaft_p,-a*s*2.37+b*(1.12 if j%2 else -1.12),.77,g.trim,D)
