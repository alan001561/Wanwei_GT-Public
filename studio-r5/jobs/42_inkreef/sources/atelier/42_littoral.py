"""潮池图谱。八种软体动物空壳、八种海蚀礁石、八种礁扇，另有海莴苣。"""
from math import sin,cos,pi,sqrt,exp
from random import Random
from importlib import import_module
g = import_module('42_curves')
T,at,blend,V=g.T,g.at,g.blend,g.V


def valve(b, k):
    # 铰合部从后侧展宽，内外壳相接成带厚度的扇缘。
    w,l,h,ribs,arc,color,lip=[
        (.164,.266,.048,17,1.15,'f5ccbc','b74b51'),
        (.102,.342,.051,7,.74,'90c2cf','413b66'),
        (.195,.231,.081,24,1.35,'ffebcc','b87a51'),
        (.135,.245,.063,11,.91,'b3dbc0','4b808e')][k]
    def f(u,v,i,j):
        a=(u-.5)*2*arc
        t=.5-.5*cos(T*v)
        rib=cos((u+.07*t*k)*T*ribs)
        edge=1+.028*rib+.06*sin(3*a+k*2)+.028*sin(5*a+t*2.)
        width=(.045+t**(.77+.1*k))*(1+.11*cos(2*a)*t)
        x=sin(a)/sin(arc)*w*width+(.01*k)*t*t
        z=l*(.51-t*(.22+.78*cos(a))*edge)
        y=h*(.5+.58*sin(pi*t)*(cos(a*.95)**2)+.4*t+.081*t*rib+.035*sin(t*55))
        y+=h*.21*sin(T*v)
        return x,y,z
    def tint(u,v,i,j):
        t=.5-.5*cos(T*v)
        return blend(color,lip,min(.87,t*t*.56+(.5+.5*cos(T*ribs*u))*.23+(.11 if v>.5 else 0)))
    b.grid('nacre',b.n(ribs*5,.47,19),b.n(34,.42,11),f,tint)
    b.egg('nacre',(0,.028,.122),(w*.33,.032,l*.122),color)
    if k in (0,2):
        for a in [-1,1]:
            b.plank('nacre',(a*.055,.022,.108),(.076,.022,.049),lip,a*-.26,.008)
    if k==2: b.egg('nacre',(.013,.086,-.012),(.038,)*3,'fff3db',20)
    b.point('pickup',(0,h*1.6,0))


def whorl(b, k):
    # 对数螺线按种类改变轴升率、口部偏心、棘突和尾管。
    r,turns,axis,ratio,grow,spines,base,edge=[
      (.108,2.8,.028,.65,2.86,0,'ffefd3','c37452'),
      (.073,4.5,.32,.67,2.23,9,'ffd7ae','a55646'),
      (.124,2.3,.085,.76,3.62,12,'e6e5e0','538695'),
      (.105,3.2,.165,.6,2.94,5,'f9c9a1','ae4442')][k]
    def spiral(t,s,offset=0.):
        a=T*turns*(t-1)-.74
        u=T*s
        d=r*exp(grow*(t-1))
        ridge=1+.038*cos(a*15)+.025*sin(9*u+a)
        if spines: ridge+=.31*max(0,cos(a*spines))**7*max(0,cos(u-.5))**4
        thick=d*(ratio*(1+.15*max(0,(t-.95)*20))*ridge+offset)
        x,z=(d+thick*cos(u))*cos(a),(d+thick*cos(u))*sin(a)
        y=axis*(1-t)+thick*sin(u)
        if k==0: return x,z,-y
        if k==1: return at((y,-x,z),.26,(-.12,0,0))
        return x,y,z
    def tint(u,v,i,j):
        d=sin(v*turns*T*(10 if k==0 else 16)+sin(u*T*2)*.8)
        return blend(base,edge,min(.95,max(0,d*2.)*.59+u*.22))
    seg=b.n(26+spines, .42, 10)
    b.grid('nacre',seg,b.n(int(36*turns),.48),lambda u,v,i,j:spiral(v,u),tint,True)
    b.grid('nacre',seg,4,lambda u,v,i,j:spiral(1-.044*v,u,-.21*v),lambda u,v,i,j:blend(base,'532938',v))
    p=[spiral(1.,i/seg) for i in range(seg+1)]
    b.tube('nacre',p,.0065,base,7,cap=False)
    if k in (2,3):
        for j in range(spines):
            t=.98-j/(turns*spines)
            a=V(spiral(t,.075))
            d=V(spiral(t,.075,.69))-a
            b.tube('nacre',[a-d*.25,a+d*.36,a+d],(.017,.013,.0008),base,8)
    b.point('pickup',(0,.105,0))


def rocks(b,k):
    rng=Random(42011+k)
    scale=[(.71,.36,.5),(.42,.78,.36),(.48,.33,.4),(.85,.41,.49),(.6,.57,.34),(.54,.42,.38),(.45,.56,.52),(.61,.37,.46)][k]
    hue=['d9e6e1','ada09d','779caf','afbebd','b8aaa4','b4c6c3','d3b59e','84b1bd'][k]
    if k==2 or k==6:
        # 海蚀眼为真实环孔。
        def fn(u,v,i,j):
            a,c=T*u,T*v
            q=(.51+.26*cos(c))*(1+.11*sin(a*5)+.1*sin(a*2+c))
            return (q*cos(a)*1.08,q*sin(a)*(.81+k*.039),.24*sin(c)*(1+.22*cos(a*4)))
        b.grid('rock',b.n(39),b.n(18),fn,hue)
    if k!=2:
        count=[1,4,0,5,3,1,2,3][k]
        for j in range(count):
            q=.57**j if k not in (1,3,7) else 1-.17*j
            def form(x,y,z,a,c):
                t=cos(c)**2
                rough=1+t*(.081*cos(5*a+c*2)+.061*sin(a*7-c*3)+.048*sin(9*a+8*c+k))
                return (x*rough+y*.147,max(-.12,y*rough)+.048*x-.047*z,z*(rough+.054*sin(c*17)))
            p=(j*.12, j*.098 if k in (3,7) else -.16*j, sin(j*4.)*.22)
            if k==6: p=(.21*j,-.44,.087*j)
            b.egg('rock',p,(scale[0]*q,scale[1]*q*(.53 if k in (3,7) else 1.),scale[2]*q),hue,23,.22*j,form)
    if k in (1,4,7):
        for j in range(4+k%3):
            a=T*j/6
            h=scale[1]*rng.uniform(.95,1.47)
            b.tube('nacre' if k==7 else 'reef',[(.16*cos(a),0,.14*sin(a)),(.21*cos(a),h*.8,.25*sin(a)),(.24*cos(a),h,.26*sin(a))],
                   [.084,.061,.002],['81e8e1','f8bd86','658aac'][j%3],6)
    if k in (0,2,5,6):
        for j in range(4 if b.low else 10):
            a=rng.random()*T
            r=rng.uniform(.031,.092)
            pos=(cos(a)*.41,scale[1]*(.66 if k!=2 else -.7),sin(a)*.224)
            b.lathe('nacre',pos,[(r,0),(r*.66,r*.82),(r*.32,r*.89),(r*.26,.001)],'b7b79b',9)
    b.point('survey',(0,scale[1],0))


def plumose(b,k):
    rng=Random(42220+k)
    low=b.low
    h=[1.33,1.56,1.,1.65,1.19,1.5,1.02,1.58][k]
    wide=[.85,.45,1.13,.55,.9,.63,1.13,.82][k]
    base=['125781','22518f','2c787e','405f94','1b667c','40668e','605389','267393'][k]
    tip=['73ecfa','c2c1ff','79f8cd','aadbef','f8be76','77ebff','edadc9','b6f9ee'][k]
    b.egg('rock',(0,.06,0),(.21,.13,.157),'7d9ca7',12)
    if k in (2,5):
        # 真实薄褶和骨针，低档减褶保留张角。
        count=5 if k==2 else 7
        for j in range(count):
            yaw=j*T/count
            def fn(u,v,i,l):
                a=(u-.5)*1.47
                z=(.09+v*.45)*(1+.21*sin(a*12+j))
                d=wide*(sin(a)*v+.41*v)
                y=h*v*(.62+.28*sin(yaw+1)+.081*sin(a*8+j))+ .19
                return at((d,y,z*.34),yaw)
            b.grid('reef',b.n(21),b.n(12),fn,lambda u,v,i,l:blend(base,tip,v**2))
            pts=[fn(jj/14,1,0,0) for jj in range(15)]
            b.tube('reef',pts,.011,tip,5,cap=False)
    elif k in (1,6):
        for j in range(10 if k==6 else 7):
            a=j*2.39
            d=.18+wide*.71*rng.random()
            hh=h*(1-.31*d)*rng.uniform(.61,1.17)
            pts=[(cos(a)*d*t**.7,.1+t*hh,sin(a)*d*t**.69+sin(5*t+a)*.08) for t in [0,.19,.48,.8,1.]]
            r=.047 if k==1 else .107
            b.tube('reef',pts,(r*.68,r,r*.83,r*.79,r*.59),lambda u,v,i,l:blend(base,tip,v*.88),11)
            b.hoop('reef',pts[-1],r*.64,.012,tip,11)
            if not low:
                for s in (1,2,3):
                    x,y,z=pts[s]
                    b.tube('reef',[pts[s],(x+.12*cos(s+a),y+.15,z+.09*sin(s+a))],[r*.59,.006],tip,6)
    else:
        # 向上趋光的分枝，沿相邻枝交织骨梁。低档减少次级分枝。
        m=[11,0,0,7,9,0,0,13][k]
        branches=[]
        for j in range(m):
            a=(j/(m-1)-.5)*2.
            pts=[]
            for s in range(9):
                v=s/8
                x=wide*(a*(v**.78)+.047*sin(j*4+v*8)*v)
                y=.106+h*v*(1.-abs(a)**2*.32+.082*sin(j*4.)+.058*sin(4*v+j))
                z=sin(v*6+k+a)*v*.145+.138*x*x+.047*sin(j)*v
                pts.append((x,y,z))
            branches.append(pts)
            trace=pts[::2] if low else pts
            b.tube('reef',trace,[.047*(1-jj/(len(trace)-1))+.007 for jj in range(len(trace))],lambda u,v,i,l:blend(base,tip,v**1.5),7,cap=False)
            for s in (range(3,9,3) if low else range(3,9)):
                x,y,z=pts[s]
                d=(-1 if (s+j)%2 else 1)
                end=(x+d*wide*.127,y+.126+.073*sin(j+s),z+.052*cos(j+s))
                b.tube('reef',[(x,y,z),(x+d*.071,y+.052,z-.023),end],(.016,.013,.002),blend(base,tip,s/9),5,cap=False)
                if not low and (s+j)%2==0: b.egg('reef',end,(.022,.034,.017),tip,7)
            if j and k!=3:
                for s in (range(3,8,3) if low else range(2,8,2)):
                    u=V(branches[j-1][s])
                    v=V(pts[s+1])
                    b.tube('reef',[u,(u+v)*.5+V((.01,.02,.036)),v],(.008,.013,.009),blend(base,tip,.58),5,cap=False)
    b.point('root',(0,0,0))
    b.point('current',(0,h*.82,0))


def kelp(b):
    rng=Random(4216)
    b.egg('rock',(0,.03,0),(.15,.08,.125),'8b9381',11)
    for j in range(7 if b.low else 13):
        a=j*2.4
        h=rng.uniform(.37,1.06)
        pts=[]
        widths=[]
        for s in range(9):
            t=s/8
            w=(.22+.19*cos(j*5))*t**.72
            pts.append((w*cos(a)+.07*sin(t*8)*t,h*t,w*sin(a)+.051*sin(t*11+a)*t))
            widths.append(.015+.136*sin(pi*t)**.6)
        b.ribbon('leaf',pts,widths,lambda u,v,i,l:blend('487c70','f7ef9e',v),a+.41)
    b.point('cut',(0,.24,0))


def catalogue():
    out=[]
    for k,name in enumerate('绯纹栉扇 靛青长蚝 月斑珠贝 青棱花蛤 乳纹盘螺 霞锥长螺 鹿角骨螺 红冠风螺'.split()):
        out.append(('shell%d'%k,name,'拾贝',lambda b,k=k:valve(b,k) if k<4 else whorl(b,k-4)))
    for k,name in enumerate('附藤壶石 盐晶柱 潮穿环石 千层页岩 青锥伴礁 磨潮卵 花窗蚀眼 云母阶'.split()):
        out.append(('stone%d'%k,name,'蚀礁',lambda b,k=k:rocks(b,k)))
    for k,name in enumerate('靛蓝羽扇 银穗指礁 孔雀裙扇 深蓝柳扇 蜜梢脉扇 浪褶海耳 胭脂管礁 冰灯网扇'.split()):
        out.append(('fan%d'%k,name,'水生',lambda b,k=k:plumose(b,k)))
    return out+[('kelp','裙叶海莴苣','采藻',kelp)]
