"""开扇、折莲、压糕三个互动母件和花池配套。"""
from form44 import *

def front_ring(g,o,r,w,m,ratio=1,n=None):
    g.torus(o,r,w,m,tilt(pi*.5),n,ratio)
def inlay(g,o,r,m,n=6,a=0):
    x,y,z=o
    for i in range(n):
        t=tau*i/n+a
        g.sphere((x+r*.5*cos(t),y+r*.5*sin(t),z),(r*.47,r*.17,r*.066),m,roll(t),g.n(10,7,5),g.n(6,4,3))
    g.sphere(o,(r*.2,r*.2,r*.124),GOLD)

@model('44_casement','冰梅支摘长窗','花窗换景与入室，左下合页原点，右扇以旋转装配')
def casement(g):
    w=2.6; h=2.7; x=w/2; y=1.55
    g.pin('上枢',(0,2.48,0),Y);g.pin('下枢',(0,.22,0),Y)
    g.pin('窗扣',(w-.13,1.16,.103));g.pin('观景',(x,y,0))
    g.group('榫接外框')
    for a in (.07,w-.07):
        g.box((a,h*.5,0),(.14,h,.123),VERM,.012)
    for a in (.075,.47,h-.075):
        g.box((x,a,0),(w-.28,.15,.125),OAK,.01)
    g.box((x,.269,0),(w-.285,.246,.062),WENGE,.008)
    g.group('双面回纹裙板')
    if g.fine:
        for sign in (-1,1):
            z=sign*.039
            for a in (.174,.363):
                g.box((x,a,z),(w-.37,.013,.012),GOLD)
            for i in range(9):
                a=.265+i*.2575
                for p,q in [((a,.265,z),(a+.13,.339,z)),((a,.265,z),(a+.13,.198,z)),((a+.13,.198,z),(a+.254,.265,z)),((a+.13,.339,z),(a+.254,.265,z))]:
                    g.beam(p,q,.016,.019,TEA)
    g.group('攒接内棂')
    for a in (.188,w-.188):
        g.box((a,y,0),(.045,2.019,.079),TEA,.005)
    for a in (.59,2.508):
        g.box((x,a,0),(w-.39,.052,.078),TEA,.004)
    # 菱格只抵到圆环外侧，圆窗内没有遮挡背景的板。
    r=.735
    def rail(a,b,m=OAK,w=.043):
        g.beam((a[0],a[1],0),(b[0],b[1],0),.062,w,m,.004,Z)
    for v in (-1,1):
        for u in (-1,1):
            a,b=x+.91*u,y+.918*v
            rail((x+u*.52,y+v*.52),(a,b))
            rail((a,b),(x+.91*u,y))
            if g.fine:
                rail((a,b),(x,y+.918*v))
                rail((x+.74*u,y+.70*v),(x+.74*u,y+.918*v),TEA,.032)
                rail((x+.74*u,y+.70*v),(x+.91*u,y+.7*v),TEA,.032)
                rail((x+.27*u,y+.68*v),(x+.27*u,y+.918*v))
                rail((x+.69*u,y+.26*v),(x+.91*u,y+.26*v))
                rail((x+.91*u,y+.36*v),(x+1.09*u,y+.54*v))
            if g.hi:
                for t in (.1,.52,.82):
                    rail((x+.91*u,y+t*v),(x+1.09*u,y+t*v),VERM,.027)
        rail((x+r*v,y),(x+1.089*v,y))
        rail((x,y+r*v),(x,y+.957*v))
    g.group('抱月圆棂')
    front_ring(g,(x,y,0),r,.046,VERM,n=g.n(64,36,18))
    if g.fine:
        front_ring(g,(x,y,0),r-.078,.017,TEA,n=g.n(56,32,16))
        for sign in (-1,1):
            front_ring(g,(x,y,.043*sign),r,.006,GOLD,n=g.n(56,32,16))
        for i in range(12):
            t=tau*i/12
            g.rod((x+(r-.04)*cos(t),y+(r-.04)*sin(t),0),(x+(r-.075)*cos(t),y+(r-.075)*sin(t),0),.012,GOLD)
        g.group('斜枝梅钿')
        branch=[(-.60,-.245),(-.412,-.27),(-.24,-.123),(-.131,.092),(-.021,.173),(.155,.16)]
        g.cord([(x+a,y+b,0) for a,b in branch],[.031,.027,.021,.018,.013,.008],OAK)
        g.cord([(x-.235,y-.123,0),(x-.26,y+.097,0),(x-.407,y+.206,0)],[.016,.011,.006],OAK)
        for a,b,s in ((-.408,.21,.095),(-.133,.08,.112),(.135,.16,.072)):
            inlay(g,(x+a,y+b,0),s,PEARL,5,a*3)
    g.group('窗扣与套筒')
    for a in (.22,2.48):
        g.lathe((0,a,0),[(-.084,.041),(-.069,.046),(.069,.046),(.084,.041)],BRONZE,g.n(14,8,6))
        if g.hi:
            for d in (-.06,.06):g.torus((0,a+d,0),.047,.006,GOLD,n=14)
    for sign in (-1,1):
        g.box((w-.14,1.16,sign*.073),(.101,.21,.026),BRONZE,.012)
        if g.fine:
            front_ring(g,(w-.142,1.13,sign*.11),.065,.01,GOLD,1.3)
            g.sphere((w-.14,1.208,sign*.094),(.021,.021,.029),GOLD)
    g.hull((w*.5,h*.5,0),(w,h,.135))

@model('44_pod','朝露莲房','池边采莲，整枝原点落在泥面，手可及的莲子挂点')
def pod(g):
    g.group('弯曲花梗')
    base=[(0,0,0),(-.05,.38,-.018),(-.056,.705,.04),(.013,.945,.028),(.035,1.12,0)]
    g.cord(base,[.024,.022,.021,.019,.025],JADE,g.n(14,9,5))
    A=combine(tilt(.46),roll(-.17));o=base[-1]
    g.group('倒锥莲房')
    g.lathe(o,[(0,.023),(.026,.059),(.101,.129),(.133,.148),(.146,.141),(.152,.097),(.154,.015)],GREEN,g.n(36,22,10),A,True,lambda t,j:1+.019*sin(9*t))
    g.pin('采莲',place(o,(0,.178,0),A),A[1])
    g.group('剥取莲子')
    for j in range(g.n(15,9,4)):
        a=j*2.399963;r=.112*sqrt(j/14)
        c=place(o,(r*cos(a),.153-.008*(r/.112)**2,r*sin(a)),A)
        if g.hi:
            g.torus(c,.019,.004,tint(JADE,.68),A,12,1,5)
        g.sphere(c,(.015,.021,.015),SEED,A,g.n(10,7,5),g.n(6,4,3))
    g.group('退瓣与花丝')
    for j in range(g.n(19,10,5)):
        t=j*2.4
        d=(cos(t),0,sin(t))
        p=place(o,mul(d,.036),A)
        if j%3==0:
            g.leaf(p,tr(add(mul(d,.135+.019*sin(j*3)),mul(Y,-.055)),A),.029,PETAL,.04,.32)
        elif g.fine:
            q=place(o,add(mul(d,.116),mul(Y,.041+.018*cos(j))),A)
            g.rod(p,q,.0026,YOLK,n=5);g.sphere(q,.006,GOLD,n=6,bands=4)

def fluted(t,j):
    return 1+.082*cos(8*t)+.014*cos(16*t)
@model('44_cake','八瓣镜花糕','制成与自由摆席的实物，原点为碟足接触面')
def cake(g):
    g.group('影青盏托')
    n=g.n(56,32,16)
    g.lathe(O,[(0,.088),(.009,.089),(.016,.119),(.035,.171),(.048,.192),(.053,.191),(.05,.181),(.033,.141),(.026,.103),(.026,.006)],CEL,n,ripple=lambda t,j:1+(.04 if 2<j<8 else .0)*cos(8*t))
    if g.fine:
        for r,y in ((.087,.006),(.129,.034)):
            g.torus((0,y,0),r,.0022,GOLD,n=n,section=5)
        g.lathe(O,[(.047,.1925),(.05,.1934),(.053,.1922)],GOLD,n, caps=False,ripple=lambda t,j:1+.04*cos(8*t))
    g.group('八瓣米糕')
    g.lathe(O,[(.0261,.09),(.029,.103),(.04,.108),(.087,.105),(.094,.103),(.103,.097),(.106,.091),(.107,.012)],CAKE,g.n(64,32,16),ripple=fluted)
    if g.fine:
        g.lathe(O,[(.052,.108),(.058,.1078),(.061,.1072)],FILL,n,caps=False,ripple=fluted)
    g.group('莲心花印')
    for i in range(8):
        t=i*tau/8;x,z=.055*cos(t),.055*sin(t)
        g.sphere((x,.106,z),(.037,.006,.016),YOLK,turn(-t),g.n(16,9,5),g.n(8,4,3))
        if g.hi:
            g.sphere((x,.11,z),(.028,.005,.009),CAKE,turn(-t),10,5)
            g.rod((x*.63,.114,z*.63),(x*1.29,.114,z*1.29),.0017,PETAL,n=5)
    g.sphere((0,.11,0),(.021,.013,.021),FILL)
    if g.hi:
        for i in range(5):
            t=i*2.4
            g.sphere((.014*cos(t),.12,.014*sin(t)),(.006,.003,.003),SEED,turn(t))
    g.pin('捧碟',(0,.019,0),Y)
    g.pin('点心',(0,.122,0),Y)
    g.hull((0,.057,0),(.381,.114,.381))

@model('44_lily','承露荷叶','放射叶脉、开缺与蓄水叶面')
def lily(g):
    g.group('倾斜叶面')
    n=g.n(46,24,11);q=g.n(7,4,2)
    def at(t,r):
        R=.561*r*(1+.044*sin(5*t)+.026*sin(9*t+.72))
        return (R*cos(t),.016+.157*r**1.55+.039*r*sin(4*t)+.018*r*r*cos(13*t)+.073*r*cos(t),R*sin(t)*.9)
    rows=[[at(.08+(tau-.23)*i/n,.007+.993*j/q) for i in range(n+1)] for j in range(q+1)]
    g.grid(rows,JADE,(1.6,.54),True,shade=lambda s,t:.72+.35*t+.07*sin(38*s))
    if g.fine:
        g.group('主叶脉')
        for i in range(g.n(14,7,0)):
            t=.086+(tau-.246)*i/(g.n(14,7,0)-1)
            g.cord([add(at(t,k/q),mul(Y,.002)) for k in range(q+1)],[.007-.005*j/q for j in range(q+1)],MINT,4)
    if g.hi:
        for t,r,w in ((.85,.3,.024),(1.07,.35,.008),(2.3,.65,.015)):
            g.sphere(add(at(t,r),mul(Y,w*.32)),(w,w*.7,w),PEARL)
    g.pin('叶柄',at(0,0),Y)

@model('44_lotus','晓露红莲','梁下水面花丛与盆景')
def lotus(g):
    g.group('节梗')
    g.cord([O,(.026,.18,.017),(-.012,.33,.016),(0,.49,0)],.013,JADE)
    for j,(r,h,w,count,c) in enumerate([(.238,.097,.073,10,ROSE),(.201,.178,.071,8,(7,'ffadab')),(.147,.22,.058,7,PETAL),(.093,.235,.045,6,(7,'fff0cc'))]):
        if j>g.n(3,2,1):break
        g.group('卷瓣'+str(j))
        n=count if g.fine else count-3
        for i in range(n):
            a=i*tau/n+j*.347
            g.leaf((.018*cos(a),.485+j*.012,.018*sin(a)),(r*cos(a),h+.026*sin(i*13+j),r*sin(a)),w,c,.026,.58,sin(i*.73)*.175)
    g.sphere((0,.582,0),(.065,.085,.065),YOLK)
    if g.hi:
        for i in range(22):
            a=i*2.4
            p=(.05*cos(a),.529,.05*sin(a));q=(p[0]*1.72,.65+.021*sin(i),p[2]*1.72)
            g.rod(p,q,.003,SEED,n=4);g.sphere(q,.007,YOLK,n=6,bands=4)
    g.pin('花心',(0,.665,0),Y)

@model('44_bowl','缸荷石座','临池采莲台，层叠圈足与矮口盆')
def bowl(g):
    n=g.n(56,28,14)
    g.group('青石八角托')
    g.lathe(O,[(0,.655),(.045,.67),(.092,.59),(.176,.56),(.209,.631),(.239,.631)],ASH,8)
    g.group('釉下莲纹水缸')
    g.lathe((0,.239,0),[(0,.422),(.055,.457),(.126,.61),(.274,.746),(.363,.76),(.415,.75),(.442,.79),(.475,.788),(.477,.739),(.441,.728),(.318,.694),(.188,.604),(.062,.373)],BLUE,n)
    g.lathe(O,[(.651,.728),(.67,.732)],(6,'468c83'),n)
    if g.fine:
        for y,r in ((.295,.459),(.575,.768),(.635,.756),(.701,.791)):
            g.torus((0,y,0),r,.008,GOLD,n=n)
        for i in range(g.n(24,12,6)):
            a=tau*i/g.n(24,12,6)
            p=(.61*cos(a),.359,.61*sin(a))
            q=(.762*cos(a),.546,.762*sin(a))
            g.leaf(p,sub(q,p),.065,CEL,-.025,.33)
    g.pin('水面',(0,.67,0),Y);g.pin('莲房',(0,.192,.1),Y)
    g.hull((0,.354,0),(1.49,.708,1.49))
