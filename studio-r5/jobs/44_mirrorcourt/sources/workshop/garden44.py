"""临水植被、叠山与沿途地标。种子固定，手设树干和枝架，按距离收束枝叶。"""
from table44 import *

def rock(g,o,rx,ry,rz,seed,c=ROCK,k=0):
    rng=random.Random(seed)
    n=g.n(18,11,7);q=g.n(10,6,4)
    rings=[]
    a=rng.uniform(0,5)
    for j in range(q+1):
        t=j/q
        ring=[]
        for i in range(n+1):
            f=i*tau/n
            r=(.86+.19*cos((t-.4)*pi*1.56))*(1+.13*sin(3*f+a)+.044*sin(f*7+t*4)+.087*sin(2*f-2*t))
            r*=1-.477*t**8 if k!=2 else 1-.32*t**4
            u=r*cos(f)+.121*t+.062*sin(4*t+a); v=r*sin(f)+.077*sin(t*6)
            y=t+(.034*sin(3*f+t*3)+.069*cos(f+a)+.028*sin(5*f+t*7))*min(1,t*6)
            if k==1:u+=.161*sin(t*7)
            ring.append(add(o,(u*rx,y*ry,v*rz)))
        rings.append(ring)
    g.grid(rings,c,(tau*rx,ry),shade=lambda s,t:.62+.39*t+.055*sin(18.7*t))
    g.fan(rings[-1][:-1],MOSS if k==2 else tint(c,.97),Y)
    g.fan(rings[0][:-1],c,mul(Y,-1))
    if g.hi and k!=2:
        for j in (2,5,8):
            g.cord(rings[j],.008*min(ry,5),tint(c,.74),4)

@model('44_stone','玲珑皱石','湖石成组，岩桥间留小孔，苔座贴地')
def stone(g):
    g.group('皱石与穿孔')
    rock(g,(-.426,0,.02),.423,2.273,.456,70,LIME,1)
    rock(g,(.427,0,-.056),.286,1.832,.397,43,ROCK,1)
    rock(g,(-.043,1.423,-.015),.711,.531,.42,56,LIME)
    rock(g,(.241,0,.197),.458,.634,.516,411,ASH,2)
    rock(g,(.697,0,.19),.439,.258,.325,100,ROCK,2)
    if g.fine:
        for j in range(g.n(19,8,4)):
            a=j*2.4; r=.22+.14*sin(j)
            g.leaf((.188+r*cos(a),.519,.202+r*sin(a)),(.194*cos(a),.095,.194*sin(a)),.038,MINT,.052,.24)
    g.hull((.011,1.039,0),(1.592,2.078,.821))
    g.pin('小孔',(.11,.931,0))

@model('44_crag','潮蚀叠峰','峒道与水岸过渡主岩体，深浅岩脉及湿顶')
def crag(g):
    g.group('主层')
    rock(g,(-1.213,0,.311),3.107,8.129,2.697,33,ROCK,1)
    rock(g,(1.648,0,.23),2.406,5.703,2.708,419,LIME)
    g.group('冲蚀次层')
    rock(g,(.547,0,1.935),2.23,2.249,1.387,49,ASH,2)
    if g.fine:
        for j in range(g.n(7,4,2)):
            rock(g,(j*.926-3.086,0,2.366),.544+.104*sin(j),.502+.387*cos(j),.731,370+j,ROCK,2)
    g.pin('岩足',(0,0,0),Y)

@model('44_shore','雨后石衣','沿岸细碎冲刷石和蔓草，落在路缘外')
def shore(g):
    rng=random.Random(44119)
    g.group('沉积石带')
    for i in range(g.n(13,7,4)):
        u=rng.random();r=.106+.187*rng.random()
        o=(rng.uniform(-.97,.97),0,rng.uniform(-.22,.22))
        rock(g,o,r,r*(.39+u),r*.71,80+i,ASH if i%2 else STONE,2)
    g.group('缝生蒲草')
    for i in range(g.n(36,18,6)):
        t=rng.uniform(0,tau);s=rng.uniform(.147,.4)
        g.leaf((rng.uniform(-1,1),0,rng.uniform(-.23,.25)),(s*cos(t),s*.944,s*sin(t)),.032,GREEN if i%2 else MINT,.053,.44)
    g.pin('岸边',O,Z)

@model('44_reed','秋蒲水草','水边蒲穗，内外叶高差和卷尖')
def reed(g):
    rng=random.Random(44)
    for j in range(g.n(32,17,7)):
        a=tau*j*.3819;o=(.242*cos(a),0,.218*sin(a))
        h=rng.uniform(.441,1.328);r=rng.uniform(.11,.437)
        g.leaf(o,(r*cos(a),h,r*sin(a)),.044,JADE if j%3==0 else GREEN,.128,.57,spin=sin(a)*.64)
        if j%5==0:
            p=add(o,(r*.35*cos(a),h+.123,r*.35*sin(a)))
            g.rod(o,p,.012,MINT,.009,n=5)
            g.rod(p,add(p,(.046,.262,.02)),.026,(8,'ae7243'),.02,n=g.n(10,6,4))
    g.pin('水线',(0,.092,0),Y)

@model('44_bamboo','风篁一丛','错高竹节、三出竹叶，墙旁漏景')
def bamboo(g):
    rng=random.Random(4435)
    for i in range(g.n(7,5,4)):
        a=2.39996*i
        o=(.37*cos(a),0,.36*sin(a));h=rng.uniform(3.555,6.471)
        d=(.781*cos(a),h,.781*sin(a))
        g.group('竹竿')
        g.rod(o,add(o,d),.073,JADE,.033,n=g.n(10,7,4))
        g.group('竹节和出梢')
        for k in range(1,11):
            t=k/11
            p=add(o,mul(d,t))
            if g.hi or (g.fine and k%2==0):
                g.rod(p,add(p,mul(norm(d),.033)),.084-.036*t,MINT,n=8)
            if k<5 or (not g.hi and k%2==0):continue
            b=k*2.39996+a
            tip=add(p,(.592*cos(b),.345,.592*sin(b)))
            g.rod(p,tip,.018,GREEN,.006,n=4)
            for j in range(g.n(6,4,3)):
                c=b+sin(j*2.4)*.915
                g.leaf(mix(p,tip,.387+.102*j),(.44*cos(c),.082*cos(j*6)-.109,.44*sin(c)),.052,GREEN if (i+j)%2 else MINT,.102,.23,cos(c)*.5)
    g.hull((0,1.6,0),(.88,3.2,.859))
    g.pin('竹影',(0,2.39,0))

def blossom_spread(g,p,s,bloom):
    # 不使用十字片。每个花簇在分枝末端成五出杯形。
    k=g.n(5,4,3)
    for i in range(k):
        a=i*tau/k
        g.leaf(p,(s*cos(a),s*(.36+.26*cos(2*a)),s*sin(a)),s*.41,bloom,.014,.33)
    if g.hi:g.sphere(add(p,mul(Y,s*.4)),s*.19,YOLK,n=6,bands=4)
@model('44_plum','卧枝照水梅','老干横生，曲枝贴水，花簇附于嫩枝')
def plum(g):
    g.group('蟠根')
    for i in range(8):
        a=i*2.4
        g.cord([(.012,.419,0),(.413*cos(a),.101,.351*sin(a)),(.935*cos(a),.031,.82*sin(a))],[.195,.126,.031],BARK)
    spine=[(0,.019,0),(-.103,.69,-.019),(.299,1.539,.125),(.891,1.903,.175),(1.337,2.611,.074),(1.492,3.458,.222),(1.262,4.236,.186)]
    g.group('斜干')
    g.cord(spine,[.38,.273,.213,.181,.128,.081,.031],BARK,g.n(16,10,6))
    for i in range(g.n(12,10,7)):
        a=i*2.4;r=1.13+.92*(i%4)/3
        root=spine[2+i%5]
        end=add(root,(r*cos(a),.83+.261*sin(a),r*sin(a)))
        q=add(mix(root,end,.56),(-.111,.347,-.156))
        g.cord([root,q,end],[.104,.067,.019],BARK)
        g.group('密蕊')
        for j in range(g.n(4,3,2)):
            b=a+sin(j*2.4)*1.68
            p=mix(q,end,.134+j*.225)
            e=add(p,(.641*cos(b),.405+.279*cos(j),.641*sin(b)))
            g.rod(p,e,.022,BARK,.006,n=g.n(7,5,4))
            for k in range(g.n(3,2,1)):
                u=mix(p,e,1-.251*k)
                blossom_spread(g,u,g.n(.111,.151,.24),ROSE if (k+i)%3 else PETAL)
            if g.fine:
                g.leaf(e,(.261*cos(b),.17,.261*sin(b)),.081,GREEN,.019,.27)
    g.hull((0,.786,0),(.66,1.572,.595))
    g.pin('花影',(.911,2.517,.553))

@model('44_willow','桥头垂柳','沿水向下生长的柳丝与附生窄叶')
def willow(g):
    g.cord([(0,.026,0),(.107,.708,.024),(-.194,1.882,.318),(-.415,3.461,.192),(-.271,4.67,-.673),(.536,5.23,-.86)],[.41,.305,.251,.207,.134,.059],BARK)
    for i in range(g.n(12,9,6)):
        a=i*2.4;p=(-.415,3.461,.192)
        q=add(p,(1.496*cos(a),1.94+.774*sin(a*3),1.496*sin(a)))
        r=add(q,(.81*cos(a),-.235,.81*sin(a)))
        g.cord([p,mix(p,q,.55),q,r],[.164,.112,.055,.026],BARK)
        for j in range(g.n(4,3,2)):
            t=a+.223*j
            o=mix(q,r,.28+j*.22)
            strand=[]
            for k in range(7):
                x=k/6
                edge=(.28+.09*j)*sin(pi*x)+.31*x
                strand.append(add(o,(cos(t)*edge,-x*(2.393+.51*sin(i+j)),sin(t)*edge+.166*x)))
            g.cord(strand,.012,GREEN,4)
            for k in range(1,7):
                b=t+sin(k*2.41)
                g.leaf(strand[k],(.276*cos(b),-.364,.276*sin(b)),g.n(.047,.083,.117),MINT if k%3 else JADE,.021,.3)
    g.hull((0,1.134,0),(.626,2.268,.646))
    g.pin('柳梢',(0,3.644,0))

@model('44_crown','天井悬月','地海岩井中上下相扣的巨型玉轮，远处为返园方位标')
def crown(g):
    # 实体玉轮可透视山壁，金属包边围绕空洞，不使用贴景。
    g.group('悬链与扣环')
    for s in (-1,1):
        g.rod((s*12.6,14.37,0),(s*15.246,36,0),.274,BRONZE,n=g.n(12,8,5))
        front_ring(g,(s*12.6,14.37,0),1.29,.337,GOLD)
        for k in range(g.n(7,4,2)):
            p=mix((s*12.6,14.37,0),(s*15.246,36,0),(k+.7)/g.n(7,4,2))
            g.sphere(p,(.54,.76,.54),PATINA,n=g.n(12,8,5),bands=g.n(7,5,4))
    g.group('中空玉轮')
    for r,d,m in ((18.36,1.216,CEL),(19.761,.282,GOLD),(16.924,.223,GOLD),(15.026,.137,GLOW)):
        front_ring(g,(0,0,0),r,d,m,n=g.n(122,76,40))
    g.group('轮内水滴')
    g.rod((0,18,0),(0,-.472,0),.109,GOLD)
    g.lathe((0,-.711,0),[(-4.1,.26),(-3.245,2.191),(-1.712,2.951),(0,2.684),(1.236,1.795),(4.716,.086)],GLOW,g.n(42,22,10),ripple=fluted)
    for i in range(16):
        a=i*pi/8
        g.rod((15.01*cos(a),15.01*sin(a),0),(18*cos(a),18*sin(a),0),.119,PATINA,n=g.n(8,6,4))
        g.sphere((18.37*cos(a),18.37*sin(a),.986),(1.054,.553,.604),GOLD,roll(a),n=g.n(14,8,5),bands=g.n(7,5,4))
        if g.fine:
            g.cord([((20+2.65*sin(pi*t))*cos(a+t*.3927),(20+2.65*sin(pi*t))*sin(a+t*.3927),0) for t in (k/12 for k in range(13))],.149,PATINA)
    g.pin('月心',O);g.pin('井顶',(0,36,0),Y)

@model('44_skiff','剥莲乌篷舫','池畔系舟，有舱板、肋骨、篷席、水线和短桨')
def boat(g):
    g.group('翘首船身')
    n=g.n(24,14,7)
    def at(t,r,y):
        x=t*2-1
        return (r*(1-.84*abs(x)**2.4),y+.434*abs(x)**3,2.735*x)
    rails=[(.028,0),(.497,.166),(.716,.448),(.784,.623),(.731,.635),(.662,.459),(.441,.231)]
    for s in (-1,1):
        hull=[[at(i/n,s*r,y) for i in range(n+1)] for r,y in rails]
        g.grid(hull,OAK,(5.51,1.63),s>0)
        g.cord(hull[3],.049,TEA)
        if g.fine:g.cord(hull[2],.019,GOLD)
    g.grid([[at(i/n,s*.658,.447) for i in range(n+1)] for s in (-1,1)],TEA,(5.47,1.316),True)
    g.group('暖篷')
    for z in (-1.406,-.514,.388):
        g.cord([(.69*cos(t),.587+1.3*sin(t),z) for t in (pi*i/12 for i in range(13))],.043,OAK)
    rows=[[(.692*cos(t),.616+1.303*sin(t),z) for t in (pi*i/n for i in range(n+1))] for z in (-1.432,-.46,.417)]
    g.grid(rows,(5,'b08955'),(3.46,1.849))
    if g.fine:
        for i in range(g.n(16,7,4)):
            z=1.041+.185*i%1.11
            g.box((0,.51+.434*(z/2.735)**3,z),((1-.84*(z/2.735)**2.4)*1.281,.041,.125),TEA,.005)
        g.rod((-.389,.717,.645),(.864,.611,2.072),.029,TEA)
        g.beam((.864,.611,2.072),(1.258,.365,2.691),.241,.053,TEA,.02)
    g.pin('水线',(0,.271,0),Y);g.pin('系缆',(0,1.05,2.711))

@model('44_stop','收渡绳幡','边口独立终点的可拆横绳、结饰和双告示')
def stop(g):
    for x in (-5.337,-2.759,2.759,5.337):
        g.lathe((x,0,0),[(0,.331),(.121,.361),(.312,.167),(.427,.156)],STONE,8)
        g.rod((x,.379,0),(x,1.889,0),.099,VERM,n=g.n(16,9,6))
        g.sphere((x,1.968,0),(.149,.187,.149),GOLD)
    for x,a in ((-5.337,-2.759),(-2.759,2.759),(2.759,5.337)):
        n=g.n(24,12,6)
        p=[(x+(a-x)*j/n,1.414-.397*sin(pi*j/n),0) for j in range(n+1)]
        g.cord(p,.042,TEA)
        if g.fine:
            for j in range(1,6):
                u=j/6;pt=(x+(a-x)*u,1.4-.397*sin(pi*u),0)
                g.box(add(pt,(0,-.197,0)),(.136,.394,.026),SILK if j%2 else CYAN,.008)
                g.torus(pt,.048,.009,GOLD,roll(.5*pi),n=10,section=4)
    g.pin('归程',(0,1.376,.19))
    g.hull((0,1.494,0),(12,2.988,.319))

@model('44_mark','落英青砖','临池脚下有雕边与铜印的踏步，磨圆边口')
def mark(g):
    g.group('磨脚石')
    g.box((0,.053,0),(1.186,.106,.577),STONE,.023)
    g.group('双线海棠')
    if g.fine:
        for s in (-1,1):
            g.box((s*.524,.106,0),(.011,.002,.459),DARK)
            g.box((0,.106,s*.229),(1.054,.002,.011),DARK)
        for i in range(4):
            a=i*pi*.5
            g.torus((.072*cos(a),.106,.072*sin(a)),.092,.004,BRONZE,n=g.n(22,12,8),section=4)
    g.lathe((0,.106,0),[(0,.043),(.004,.04)],GOLD,g.n(18,10,6))
    g.pin('地面',(0,.106,0),Y)

@model('44_windbell','滴翠风铎','枝下悬铃和题诗小笺')
def windbell(g):
    g.rod(O,(0,-.291,0),.006,VERM,n=5)
    g.lathe(O,[(-.587,.161),(-.546,.133),(-.368,.113),(-.295,.055),(-.277,.025)],PATINA,g.n(24,14,7),caps=False)
    g.rod((0,-.427,0),(0,-.84,0),.006,GOLD,n=5)
    g.sphere((0,-.615,0),.044,GOLD)
    if g.fine:
        g.torus((0,-.577,0),.157,.011,BRONZE)
        g.torus((0,-.392,0),.12,.007,GOLD)
    n=g.n(11,6,3)
    g.grid([[(-.073+i*.146,-.839-.421*t,-.08*t+.042*sin(pi*t)) for i in range(2)] for t in (j/n for j in range(n+1))],PAPER,(.146,.421))
    g.pin('挂绳',O,Y)

if __name__=='__main__':
    write_catalog()
