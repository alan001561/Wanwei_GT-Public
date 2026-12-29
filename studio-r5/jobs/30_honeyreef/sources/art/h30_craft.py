"""蜂场、糖坊与分食器。器物原点为落座面中点，正面统一朝南。"""
from h30_mesh import *
from random import Random

CEDAR=0x9e4b2e
OLD=0x593027
TEAK=0xbf7643
EDGE=0xe8ac5d
COPPER=0xc88948
JADE=0x278282
OIL=0x193e47
HONEY=0xffa52b
MILK=0xffe6a6

def honeycell(m,p,r,lid,tone):
    """六壁蜡格先弯折格缘再收进口中。"""
    rings=[]
    for d,q in ((-.024,.98),(.011,.99),(.018,.835),(.008 if lid else -.017,.792)):
        rings.append([add(p,(sin(i*pi/3)*r*q,cos(i*pi/3)*r*q,d)) for i in range(7)])
    m.grid(rings,lambda u,v:tint(0x995027,0xffce64,sin(v*pi)**.5),WAX,hard=True,flip=True)
    for i in range(6):
        m.tri(rings[-1][i],rings[-1][i+1],add(p,(0,.004,.019 if lid else -.018)),tone, WAX if lid else GLAZE,Z)

def hive(lib):
    m=Surface("dock","抬箱台 · 斜撑与榫帽")
    for x in (-.52,.52):
        for z in (-.34,.34):
            m.lathe((x,0,z),[(0,.102),(.046,.107),(.07,.081),(.302,.071)],OLD,WOOD,8,hard=True)
        m.timber((x,.105,-.34),(x,.27,.34),.044,.065,TEAK)
    for j in range(5):
        z=(j-2)*.202
        m.timber((-.718,.313,z),(.718,.313,z),.199,.083,scale(TEAK,1+.09*sin(j*4)))
    for x in (-.603,.603):
        m.timber((x,.361,-.43),(x,.361,.43),.073,.049,EDGE)
    lib.store(m)
    m=Surface("hive","桐木活框巢箱 · 两重披水与铜扣")
    for s in (-1,1):
        for z in (-.356,.356):
            m.timber((s*.49,0,z),(s*.49,.857,z),.114,.11,OLD)
        for j in range(5):
            h=.083+.161*j
            m.timber((s*.485,h,-.4),(s*.485,h,.395),.104,.16,scale(CEDAR,1+j*.054))
            if j in (1,4):
                m.timber((s*.544,h,-.403),(s*.544,h,.41),.024,.049,COPPER,BRASS)
        m.stem([(s*.52,.59,-.182),(s*.619,.56,-.163),(s*.638,.535,0),(s*.619,.56,.163),(s*.52,.59,.182)],.021,0x543327,BRASS,7)
    for j in range(5):
        m.timber((-.546,j*.16+.08,-.354),(.546,j*.16+.08,-.354),.075,.161,scale(TEAK,.94+.04*j))
    m.timber((-.46,.425,.326),(.46,.425,.326),.068,.613,0x381c16)
    for y,h in ((.056,.112),(.187,.089),(.735,.174)):
        m.timber((-.54,y,.378),(.54,y,.378),.098,h,TEAK)
    for s in (-1,1):
        m.timber((s*.39,.123,.385),(s*.51,.123,.385),.091,.048,OLD)
        m.timber((s*.427,.226,.384),(s*.427,.687,.384),.077,.046,EDGE)
        m.stem([(s*.411,.737,.418),(s*.411,.737,.452)],.032,COPPER,BRASS,8)
    m.timber((-.49,.075,.498),(.49,.075,.498),.195,.037,EDGE)
    for k in range(2):
        for s in (-1,1):
            for j in range(5):
                x=s*(j+.48)*.122
                y=.973-abs(x)*.201+k*.076
                m.timber((x,y,-.502),(x,y,.506),.14,.073,scale((OLD,JADE)[k],.9+.035*j))
        m.timber((-.654,.857+k*.076,.476),(.654,.857+k*.076,.476),.045,.041,EDGE if k else OLD)
    m.stem([(0,1.068,-.56),(0,1.074,.54),(0,1.112,.58)],[.054,.054,.034],COPPER,BRASS,8)
    m.ring((0,.742,.434),.058,.011,0xf8cb71,BRASS,6,Z,5)
    lib.store(m)
    for state in range(3):
        m=Surface(f"comb{state}",["空蜡房","未封花蜜","乳金封盖"][state])
        for row in range(-2,3):
            for k in range(-3,4):
                x=.106*(k+(row%2)*.5)
                if abs(x)>.347: continue
                lid=state==2 and (k*37+row*11)%11 not in (0,2)
                c=0x63331e if state==0 else (scale(0xffe5a3,1-.04*((row+2*k)%3)) if lid else 0xe58318)
                honeycell(m,(x,.436+row*.091,.397),.0608,lid,c)
        lib.store(m)
    m=Surface("bed","围土花畦 · 编藤压条与滴灌陶嘴")
    m.lathe(O,[(.005,.905),(.14,.936),(.214,.875)],0x543327,STONE,20,stretch=(1,.78))
    for j in range(19):
        a=j*tau/19
        p=had(polar(a,.94), (1,1,.78))
        m.lathe(p,[(0,.053),(.25,.05),(.29+.035*sin(4*a),.038)],scale(TEAK,.78+.24*sin(3*a)),WOOD,6,angle=a)
    for j in range(4):
        path=[had(polar(k*tau/76,.944+.029*sin(k*pi/2+j*pi),.04+.057*j), (1,1,.78)) for k in range(77)]
        m.stem(path,.034,scale(EDGE,.82+.06*j),WOOD,5,False)
    for k in range(9):
        m.oval((sin(42*k)*.686,.189,cos(k*17)*.362),(.14,.05,.09),0x714533,STONE,6,3)
    m.lathe((.735,0,.28),[(.155,.076),(.228,.081),(.285,.045),(.32,.055)],JADE,GLAZE,9)
    lib.store(m)

def bowl(m,c,r,tone=JADE,fill=False):
    m.lathe(c,[(0,.53*r),(.14*r,.53*r),(.34*r,.8*r),(.68*r,r),(.731*r,.964*r),(.634*r,.911*r),(.29*r,.624*r)],lambda u,v:tint(tone,MILK,min(.89,max(0,(v-.57)*2.5))),GLAZE,14)
    m.ring(add(c,(0,.7*r,0)),r*.99,r*.036,EDGE,BRASS,14)
    if fill: m.lathe(c,[(r*.34,r*.655),(r*.55,r*.875)],HONEY,GLAZE,12,caps=True)

def vessel(m,c,r,h,color,open_top=False):
    m.lathe(c,[(0,.62*r),(.09*h,.73*r),(.56*h,r),(.76*h,.92*r),(.88*h,.45*r),(.94*h,.44*r),(.95*h,.54*r),(h,.5*r)],lambda u,v:tint(color,OIL,.31+.21*sin(11*v)),GLAZE,13,caps=not open_top)
    for j in range(2):
        m.ring(add(c,(0,h*(.54+j*.06),0)),r*.996,r*.041,0xecd79f,CLAY,13)
    if not open_top:
        m.lathe(add(c,(0,h,0)),[(0,.472*r),(.139*r,.618*r),(.25*r,.421*r)],TEAK,WOOD,10)
    for s in (-1,1):
        m.stem([add(c,(s*x*r,y*h,0)) for x,y in ((.81,.48),(1.14,.58),(1.16,.74),(.58,.858))],.067*r,color,GLAZE,6)

def kitchen(lib):
    m=Surface("stove","花蜜小灶 · 抹泥砖炉、铜釜与支锅石")
    m.lathe(O,[(0,.797),(.059,.827),(.119,.791),(.657,.697),(.705,.742),(.824,.701),(.835,.657)],0x76524a,CLAY,16,hard=True)
    for i in range(11):
        a=(i-5)*.433
        p1=(.361*sin(a*.61),.126+.392*cos(a*.61),.76)
        p2=(.464*sin(a*.61),.126+.482*cos(a*.61),.765)
        m.timber(p1,p2,.114,.14,scale(0xab6746,1-.06*(i%3)),CLAY,vec=Z)
    for k in range(10):
        a=k*pi/10
        m.tri((0,.128,.799),(.357*cos(a),.128+.388*sin(a),.797),(.357*cos(a+pi/10),.128+.388*sin(a+pi/10),.797),0x331b1c,STONE,Z)
    for x in (-.205,0,.201):
        m.stem([(x,.169,.763),(x*1.21,.118,1.025)],[.073,.069],OLD,WOOD,7)
        m.oval((x,.236,.825),(.068,.083,.05),0xff8424,LIGHT,7,4)
    m.lathe(O,[(.69,.432),(.806,.573),(.921,.643),(1.011,.661),(1.047,.698),(1.073,.675),(1.014,.62),(.866,.54)],lambda u,v:tint(0x73362a,0xed9a51,sin(v*pi)),BRASS,22)
    m.ring((0,1.049,0),.688,.029,EDGE,BRASS,22)
    for s in (-1,1):
        m.stem([(s*.608,.96,-.164),(s*.806,1.013,-.165),(s*.864,1.058,0),(s*.806,1.013,.165),(s*.608,.96,.164)],.041,OLD,BRASS)
    m.lathe(O,[(.86,.48),(.967,.595)],0xea8b24,GLAZE,24)
    for j in range(4):
        m.stem([polar(.43*j+t*.091,.40+.066*sin(.33*t+j),.973) for t in range(11)],.009,0xffc949,WAX,5,False)
    m.stem([(-.321,.937,-.134),(-.637,1.42,-.312),(-.737,1.49,-.33)],[.043,.031,.054],TEAK,WOOD,8)
    lib.store(m)
    m=Surface("table","共食长案 · 穿枨与织锦")
    for s in (-1,1):
        for z in (-.424,.424):
            m.timber((s*1.081,0,z),(s*.989,.778,z*.88),.114,.115,OLD,taper=1.23)
        m.timber((s*1.037,.32,-.447),(s*1.037,.32,.447),.126,.094,CEDAR)
    m.timber((-1.19,.357,0),(1.19,.357,0),.11,.141,CEDAR)
    for d in range(5):
        z=.222*(d-2)
        m.timber((-1.389,.78,z),(1.389,.78,z),.221,.101,scale(TEAK,.88+.045*d))
    for k in range(3):
        rows=[]
        for y,z in ((.52,-.583),(.842,-.566),(.845,-.484),(.845,.484),(.842,.566),(.498,.593)):
            xs=((-0.41,.41),(-.377,-.345),(.345,.377))[k]
            rows.append([(x,y+.004*k+.007*sin(48*x),z+.008*sin(21*x)) for x in [xs[0]+i*(xs[1]-xs[0])/12 for i in range(13)]])
        m.grid(rows,0x2d7574 if k==0 else 0xeeca79,FABRIC,flip=True)
    for x in (-1.03,1.03):
        bowl(m,(x,.831,.122),.178,0xe89762 if x<0 else JADE)
        for j in range(2): m.stem([(x-.193,.849,-.153+j*.04),(x+.192,.856,-.128+j*.04)],[.006,.011],OLD,WOOD,5)
    vessel(m,(.731,.835,-.187),.119,.224,JADE)
    lib.store(m)
    m=Surface("sweets","分食盘 · 糯米粉、蜜心与糖纸叶脉")
    m.lathe(O,[(.005,.23),(.044,.339),(.079,.387),(.084,.363),(.061,.339),(.043,.319)],0xffe4aa,GLAZE,20)
    m.ring((0,.083,0),.378,.009,JADE,GLAZE,19)
    for j in range(7):
        c=polar(tau*j/6,.201 if j<6 else 0,.044 if j<6 else .118)
        m.petal(c,j*.91,.16,.063,.038,.012,0x66a040,LEAF,.81,5)
        m.lathe(add(c,(0,.018,0)),[(0,.061),(.012,.077),(.048,.081),(.071,.063),(.078,.042)],lambda u,v:tint(0xe36921 if j%3 else 0xf29529,0xffdf79,v),GLAZE,8,j*.78)
        for k in range(3): m.oval(add(c,polar(k*2.1,.024,.098)),(.011,.004,.007),MILK,WAX,5,3)
    lib.store(m)
    m=Surface("offering","独给食兽的桂花糕与凉水")
    bowl(m,(.17,0,0),.183,JADE,True)
    for j in range(3):
        m.lathe((-.154+.053*sin(2.2*j),.059*j,0),[(0,.102),(.027,.123),(.061,.095)],scale(0xe8b55e,1+.037*j),WAX,8)
    lib.store(m)
    m=Surface("jars","陶瓮 · 两小一大")
    for p,r,h,c in ((O,.21,.45,JADE),((.452,0,.122),.261,.643,0xc56432),((.16,0,.38),.132,.29,0xd8a563)):
        vessel(m,p,r,h,c)
    lib.store(m)
