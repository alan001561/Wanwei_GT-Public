"""果架、酒器和桥上工艺。由 17_build.py 显式装入，共用 17_forms 的米制算子。"""
from math import pi, sin, cos, tau
from random import Random


def spiral(m,base,r,h,times,wire,col=RATTAN,kind=CORK,n=18):
    path=[add(base,polar(tau*times*i/n, r*(1+.025*sin(i)),h*i/n)) for i in range(n+1)]
    m.tube(path,wire,col,kind,n=5)


def vine_kit():
    """朝向 +Z 的采摘面。安装时绕 Y 转向过桥人。"""
    rng=Random(711)
    m=Form('trellis')
    for i in (-1,1):
        foot=(i*.94,0,-.13)
        mid=(i*.99,1.26,-.17)
        tip=(i*.85,2.47,-.12)
        m.tube(sample_curve([foot,mid,tip],5),[.102-j*.0025 for j in range(11)],ASH,BARK,n=10,rib=.09)
        m.lathe(foot,[(0,.16),(.045,.16),(.06,.142),(.2,.124),(.23,.135),(.247,.133)],BRASS,COPPER,n=10)
        m.beam((i*.94,1.56,-.145),(i*.58,2.21,-.14),.105,.12,OAK)
        spiral(m,add(mid,(0,.73,0)),.118,.22,3.5,.018,n=33)
        m.tube([(i*.96,.55,-.16),(i*1.06,1.01,-.13),(i*.86,1.99,-.11),(i*.75,2.36,-.09),(i*.48,2.46,.03)], [.039,.056,.038,.029,.008],ROOT,BARK)
    m.tube(sample_curve([(-1.26,2.27,-.14),(-.41,2.20,-.13),(.37,2.26,-.12),(1.22,2.31,-.13)],5),.077,ROOT,BARK,n=10,rib=.12)
    m.tube([(-.88,2.29,-.06),(-.51,2.31,-.03),(-.18,2.16,.04),(0,2.02,.105)], [.055,.04,.037,.024],SAGE,LEAF)
    # 剪下后留在梗部的白芽与断口
    m.drop((0,2.008,.105),(.023,.011,.023),BONE,CORK,7,3)
    for i in range(19):
        x=-1.12+i*.126
        o=(x,2.33+.05*sin(6*x),-.04)
        tip=add(o,(rng.uniform(-.41,.4),rng.uniform(-.36,.19)-(.15 if abs(x)>.56 else -.08),rng.uniform(.16,.49)))
        m.leaf(o,tip,(1,.04,.1),rng.uniform(.115,.245),rng.choice([SAGE,'49735c','608c57','69895b','476956']),vein=i%4==0)
    for i in (-1,1):
        curl=[(i*(.63+.099*(1-j/26)*cos(j*.51)),2.24-.011*j,.07+.1*(1-j/26)*sin(j*.51)) for j in range(26)]
        m.tube(curl,.009,'94ad65',LEAF,n=4)
    yield m
    for grade,colors in enumerate((('97ae47','b6c963','83a649','c1cb67'),('d98c75','b06084','d29a68','984f86'),('5c3975','784277','453568','93518d'))):
        m=Form('bunch_'+str(grade))
        # 由肩到尾逐圈缩小，互相咬合但保留梗间的空隙。
        m.tube([(0,2.017,.105),(-.04,1.89,.19),(.01,1.59,.22),(.035,1.26,.21)],[.026,.023,.016,.009],SAGE,LEAF,n=7)
        for level,count in enumerate((6,8,7,6,4,3,1)):
            theta=.68*level
            r=(.143,.21,.181,.149,.109,.068,0.)[level]
            for i in range(count):
                a=i*tau/count+theta
                o=add((.036*sin(level*.88),1.838-.123*level,.195),polar(a,r,-.026*sin(2*a+level)))
                size=(.085+.004*grade)*rng.uniform(.92,1.11)
                c=colors[(level+2*i+rng.randrange(3))%4]
                m.drop(o,(size,size*(1.14-.05*grade),size),c,BERRY,11,7,.045,.004)
                if i%2==0:
                    p=add(o,(.014,-size*1.088,.007))
                    m.drop(p,(.007,.003,.007),DARK,CORK,5,3)
        m.leaf((0,1.93,.13),(-.42,1.71,.38),(0,1,.06),.195,MINT,.32,vein=True)
        m.leaf((.02,1.91,.15),(.37,1.83,.36),(.01,1,0),.143,SAGE,.33,vein=True)
        yield m
        mark=Form('knot_'+str(grade))
        # 凭结数也能辨别青、转色、全熟。
        mark.tube([(.815,2.18,.025),(.73,1.85,.058),(.8,1.27,.051)],.015,PALE,CORK,n=5)
        for i in range(grade+1):
            pos=(.75+i*.014,1.78-.163*i,.061)
            mark.drop(pos,(.082,.061,.058),GOLD,COPPER,n=9,q=5)
            mark.hoop(pos,.077,.014,LEMON,INLAY,n=10,oval=.73)
        yield mark


def jar(m,o,s=1.,col=CERAMIC,lid=True,detail=True):
    prof=[(0,.001),(0,.28),(.052,.304),(.096,.285),(.14,.31),(.32,.394),(.53,.436),(.68,.427),(.79,.355),(.88,.21),(.915,.199),(.947,.225),(.99,.227),(1,.191),(.93,.166),(.83,.19),(.625,.30),(.23,.19),(.21,.002)]
    m.lathe(o,[(y*s,r*s) for y,r in prof],col,GLAZE,20 if detail else 11,.015,9)
    for y,r,w in ((.07,.299,.018),(.752,.385,.012),(.786,.359,.02),(.964,.224,.012)):
        m.hoop(add(o,(0,s*y,0)),s*r,s*w,BONE if y<.8 else BRASS,INLAY,18 if detail else 11,q=4)
    if detail:
        for i in range(9):
            a=i*tau/9
            path=[add(o,polar(a+v*.23,.432*s,(.575+.068*cos(v*pi))*s)) for v in (-1,-.5,0,.5,1)]
            m.tube(path,.009*s,GOLD,INLAY,n=4,cap=False)
        for sign in (-1,1):
            m.tube([add(o,(sign*x*s,y*s,0)) for x,y in ((.295,.81),(.408,.85),(.48,.79),(.459,.721),(.4,.69))],s*.028,col,GLAZE,n=7)
    if lid:
        m.lathe(add(o,(0,.991*s,0)),[(0,.274*s),(.034*s,.27*s),(.066*s,.192*s),(.081*s,.037*s),(.088*s,0)],OXIDE,CORK,n=14,flute=.045,petals=7)
        m.hoop(add(o,(0,.985*s,0)),s*.255,.023*s,RATTAN,CORK,n=14)


def cup(m,o,scale=1.,c=BONE):
    m.lathe(o,[(y*scale,r*scale) for y,r in ((0,0),(0,.088),(.026,.091),(.039,.08),(.07,.131),(.134,.16),(.19,.177),(.199,.16),(.15,.145),(.09,.11),(.06,0))],c,GLAZE,16)
    m.hoop(add(o,(0,.196*scale,0)),.168*scale,.008*scale,BRASS,COPPER,16,4)
    m.hoop(add(o,(0,.121*scale,0)),.154*scale,.008*scale,TEAL,INLAY,16,4)


def banquet():
    m=Form('feast')
    for a in (-1,1):
        for b in (-1,1):
            p=(a*1.4,0,b*.52)
            m.lathe(p,[(0,.16),(.055,.155),(.109,.137),(.15,.097),(.55,.086),(.63,.148),(.69,.145),(.75,.12)],ASH,WOOD,10,flute=.11)
            m.hoop(add(p,(0,.59,0)),.127,.021,BRASS,COPPER,n=10)
        m.beam((a*1.42,.235,-.523),(a*1.42,.235,.523),.09,.1,DARK)
    for i in range(5):
        m.beam((-1.86,.775,i*.315-.63),(1.86,.775,i*.315-.63),.316,.125,shade(OAK,.86+.04*i),WOOD,.016)
    for side in (-1,1):
        m.beam((-1.78,.66,side*.703),(1.78,.66,side*.703),.075,.158,ASH)
        m.tube([(-1.72,.665,.748*side),(1.72,.665,.748*side)],.014,BRASS,COPPER,6)
    for i in range(5):
        x=i*.584-1.168
        m.lathe((x,.838,.20),[(0,.18),(.018,.218),(.035,.224),(.028,.182),(.022,0)],DARK,GLAZE,16)
        cup(m,(x,.861,.20),1.,BONE if i%2 else CERAMIC)
    for i in (-1,1):
        jar(m,(1.5*i,.84,-.272),.545,OXIDE if i==1 else CERAMIC)
    for j in range(3):
        m.leaf((.06,.859,-.362),(.67*cos(2*j),.885,-.377+.28*sin(2*j)),(.05,.03,1),.125,SAGE)
    yield m
    for i in range(5):
        m=Form('sip_'+str(i))
        x=i*.584-1.168
        m.lathe((x,1.019,.20),[(0,.149),(.004,.139),(.004,.001)],WINE,NECTAR,18)
        m.drop((x-.052,1.026,.219),(.04,.007,.017),PALE,INLAY,6,4)
        m.leaf((x+.025,1.025,.23),(x+.094,1.032,.156),(.08,0,.06),.025,SAGE)
        yield m
    m=Form('toast')
    for i in (-1,1):
        m.tube([(i*1.73,.84,-.53),(i*1.72,2.4,-.57)],.032,ROOT,BARK,n=7)
    path=[(i*.173,2.12+.28*(i*.1)**2,-.57) for i in range(-10,11)]
    m.tube(path,.012,BRASS,CORK,n=5)
    for j in range(-4,5):
        x=j*.363
        y=2.12+.28*(x/1.73)**2
        m.leaf((x,y,-.57),(x+.04,y-.31,-.518),(1,.08,.03),.115,PALE if j%2 else 'df7559',.04,CLOTH)
    yield m


def press_kit():
    m=Form('press')
    for i in (-1,1):
        m.beam((i*.97,.155,-.702),(i*.97,.155,.718),.34,.31,DARK,WOOD,.034)
        m.beam((i*.97,.221,0),(i*.97,2.883,0),.234,.287,ASH,WOOD,.033)
        for y in (.47,2.28,2.62):
            m.lathe((i*.97,y,0),[(0,.203),(.085,.203),(.098,.189)],BRASS,COPPER,8,phase=pi/8)
        m.beam((i*.973,2.078,0),(i*.494,2.63,0),.151,.145,ASH)
    m.beam((-1.17,.415,0),(1.17,.415,0),1.39,.206,OAK,WOOD,.039)
    m.beam((-1.29,2.692,0),(1.29,2.692,0),.332,.315,OAK,WOOD,.044)
    m.lathe((0,0,0),[(.518,0),(.518,.774),(.603,.805),(.666,.79),(.651,.732),(.629,0)],CERAMIC,GLAZE,30,flute=.013)
    for i in range(22):
        a=tau*i/22
        m.beam(polar(a,.626,.63),polar(a,.708,1.316),.177,.062,shade(PINE,.87+.135*sin(4*a)),WOOD,.011,a)
    for y,r in ((.703,.672),(.76,.68),(1.218,.731),(1.262,.74)):
        m.hoop((0,y,0),r,.025,BRASS,COPPER,28,5)
    m.lathe((0,2.43,0),[(0,.193),(.051,.203),(.095,.175),(.41,.172),(.45,.198),(.485,.198)],BRASS,COPPER,16,.044)
    # 出汁坡槽与承汁碗
    for side in (-1,1):
        m.beam((side*.094,.605,.7),(side*.094,.526,1.037),.035,.105,BRASS,COPPER,.01)
    m.beam((0,.57,.703),(0,.49,1.037),.184,.044,BRASS,COPPER)
    cup(m,(0,0,1.10),1.8,BONE)
    yield m
    m=Form('piston')
    m.lathe((0,0,0),[(0,0),(0,.601),(.047,.641),(.15,.64),(.177,.569),(.18,.002)],OAK,WOOD,24)
    m.hoop((0,.1,0),.639,.017,BRASS,COPPER,22)
    m.lathe((0,.174,0),[(0,.22),(.059,.184),(.105,.092),(2.357,.089),(2.437,.136),(2.53,.124),(2.547,.001)],DARK,WOOD,12)
    spiral(m,(0,.331,0),.099,2.106,14,.017,BRASS,COPPER,n=144)
    m.beam((-.85,2.572,0),(.85,2.572,0),.114,.114,OAK,WOOD,.022)
    for sign in (-1,1): m.drop((sign*.836,2.572,0),(.114,.093,.091),BRASS,COPPER)
    yield m
    m=Form('must')
    for i in range(17):
        p=polar(i*2.4,.51*sqrt(i/17),1.262+.04*sin(i*3))
        m.drop(p,(.119,.117,.122),('793e7e','ae5379','bf776b')[i%3],BERRY,n=8,q=5)
    yield m
    m=Form('pour')
    m.tube([(0,0,0),(0,-.043,.03),(0,-.124,.051),(0,-.193,.061)],[.052,.036,.026,.043],WINE,NECTAR,n=8)
    yield m
    m=Form('bowl_juice')
    m.lathe((0,.292,1.098),[(0,.261),(.006,.24),(.009,.001)],WINE,NECTAR,n=18)
    yield m
    m=Form('vat')
    jar(m,(0,0,0),1.48,CERAMIC,lid=False)
    m.hoop((0,.24,0),.468,.039,BRASS,COPPER,23)
    for i in range(6):
        a=i*tau/6
        m.tube([polar(a,r,h) for h,r in ((.26,.46),(.566,.636),(.9,.648),(1.111,.585),(1.293,.353))],.019,RATTAN,CORK,5)
    yield m
    m=Form('mud')
    m.lathe((0,0,0),[(-.09,.238),(-.05,.341),(-.022,.392),(.033,.396),(.074,.308),(.082,.18),(.081,.0)],'c76442',CORK,26,.06,7)
    m.hoop((0,.012,0),.388,.022,PALE,CORK,25)
    # 泥面掌印和不规则细裂
    for i in range(5):
        a=tau*i/5+.4*cos(2*i)
        m.tube([polar(a+.12*sin(j*2),.102+.046*j,.089-.0026*j) for j in range(6)],.005,ASH,BARK,4,cap=False)
    m.drop((0,.097,0),(.124,.031,.111),SEAL,CORK,n=15,q=5)
    m.hoop((0,.124,0),.072,.007,BRASS,INLAY,13,5)
    yield m
    m=Form('stain')
    m.lathe((0,.012,0),[(0,.509),(.001,.37),(.001,.12),(0,.001)],'693955',NECTAR,18,flute=.17,oval=.59)
    yield m
    m=Form('foam')
    for i in range(9):
        m.drop(polar(2.4*i,.119+.118*sin(i*7),.033*i),(.024,.035,.024),LEMON,WICK,6,4)
    yield m


def bridge_kit():
    for variant in range(4):
        m=Form('plank_'+str(variant))
        m.beam((-3.18,-.114,0),(3.18,-.114,0),.798,.228,shade(OAK,.83+.095*variant),WOOD,.016)
        for side in (-1,1):
            for z in (-.235,.235):
                m.lathe((side*2.778,0,z),[(0,.053),(.013,.051),(.019,.032),(.019,0)],BRASS,COPPER,n=8)
            x=side*2.344
            m.quad((x-.036,.002,-.391),(x+.036,.002,-.391),(x+.036,.002,.391),(x-.036,.002,.391),RATTAN,INLAY,UP)
            if variant in (0,3):
                m.quad((x-.151,.003,0),(x,.003,-.172),(x+.151,.003,0),(x,.003,.172),BRASS,INLAY,UP)
            for h in range(2):
                m.tube([(side*3.042,-.028,h*.29-.132),(side*3.09,-.15,h*.29-.132),(side*3.049,-.251,h*.29-.132)],.033,RATTAN,CORK,n=5)
        yield m
    m=Form('post')
    m.tube([(0,0,0),(.03,.6,.014),(.01,1.19,0)],[.098,.068,.08],ROOT,BARK,n=9,rib=.05)
    spiral(m,(.01,.83,0),.092,.163,3,.018,n=27)
    m.drop((.01,1.17,0),(.091,.125,.091),GOLD,GLASS,n=9,q=5)
    yield m
    m=Form('rope')
    for level in (.48,.975,-.24):
        m.tube([(0,level,.012),(0,level-.035,-.4),(0,level,-.812)],.043 if level>0 else .096,RATTAN if level>0 else ROOT,CORK if level>0 else BARK,n=7,rib=.077)
    yield m
    m=Form('thread')
    m.tube([(0,0,0),(0,.5,0),(0,1.,0)],[.013,.023,.004],PALE,WICK,5)
    yield m
    m=Form('journey_end')
    for x in (-5.52,-2.2,2.2,5.52):
        p=(x,0,0)
        m.lathe(p,[(0,.24),(.11,.241),(.2,.134),(1.21,.107),(1.38,.185),(1.445,.09)],ASH,BARK,n=12,flute=.083)
        m.drop((x,1.477,0),(.114,.163,.114),SUN,GLASS,n=9,q=6)
        spiral(m,(x,.888,0),.141,.203,3,.025,n=27)
    for a,b in [(-6,-5.52),(-5.52,-2.2),(-2.2,2.2),(2.2,5.52),(5.52,6)]:
        for y in (.53,1.1):
            path=[(a+(b-a)*i/12,y-.031*(b-a)*sin(pi*i/12),0) for i in range(13)]
            m.tube(path,.051,RATTAN,CORK,n=7)
    for j in range(9):
        x=(j-4)*.398
        m.leaf((x,.992,0),(x+.09,.551,.07),X,.163,PALE if j%3 else SEAL,.064,CLOTH)
    yield m


def orchard_objects():
    yield from vine_kit()
    yield from banquet()
    yield from press_kit()
    yield from bridge_kit()
