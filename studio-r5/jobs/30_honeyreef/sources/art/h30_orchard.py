"""植被、护巢食兽和授粉蜂。无人体、无独立角色。"""
from h30_mesh import *
from random import Random

BLOOMS=(
    ("金盏葵",0xffb82e,0xffe39b,0x46794a,11,.51,.128),
    ("青瓷兰",0x6adfc2,0xecffe2,0x3d8b74,5,.73,.134),
    ("朱铃藤",0xe85b42,0xffb647,0x77974a,6,.84,.070),
    ("雪绒蔷",0xffefcd,0xfffcf2,0x51875e,7,.58,.118),
    ("暮月堇",0x937ad8,0xe5b5f4,0x467370,5,.45,.115),
    ("暖绡荷",0xfc9576,0xffdab1,0x438679,8,.68,.159),
)

def flower(i,coarse=False):
    label,base,edge,green,count,H,R=BLOOMS[i]
    m=Surface(f"bloom{i}"+("_far" if coarse else ""),label+(" · 岸边疏花" if coarse else " · 近观"))
    rng=Random(3300+i)
    lean=.15 if i==2 else -.062+.022*i
    stalk=[(lean*t**2,H*t,.042*sin(pi*t*1.47)) for t in (0,.24,.51,.78,1)]
    m.stem(stalk,[.014,.012,.011,.009,.007],green,LEAF,5,False)
    for j in range(3 if coarse else 7):
        a=j*2.4+i
        p=stalk[min(3,j//2)]
        L=(.23-.017*j)*(.9+rng.random()*.27)
        m.petal(p,a,L,L*(.19 if i in (1,2) else .33),.087+.02*j,.055,scale(green,.86+rng.random()*.38),LEAF,.65,2 if coarse else 5,.46)
        if not coarse and j<3:
            m.stem([p,add(p,polar(a,L*.5,.09+.01*j)),add(p,polar(a,L,.087+.02*j))],[.005,.0035,.001],tint(green,0xcad369,.45),LEAF,4,False)
    if i==2:
        for j in range(3 if coarse else 5):
            a=j*2.4
            org=mix(stalk[2],stalk[4],(j+2)/6.)
            bell=add(org,polar(a,.087,.016))
            m.stem([org,add(org,polar(a,.06,.05)),bell],.006,green,LEAF,4,False)
            m.lathe(bell,[(-.115,.059),(-.094,.044),(-.045,.056),(-.018,.042),(.005,.008)],lambda u,v:tint(edge,base,min(1,v*1.9)),PETAL,6 if coarse else 10,caps=False,fx=.46)
            if not coarse:
                for k in range(4):
                    m.stem([add(bell,(0,-.07,0)),add(bell,polar(k*pi/2,.022,-.143))],[.003,.006],edge,WAX,4)
        return m
    org=stalk[-1]
    depth=1 if coarse else (1,1,0,3,1,2)[i]
    for layer in range(depth):
        for j in range(count):
            a=tau*j/count+layer*.43
            r=R*(1-.2*layer)*rng.uniform(.88,1.12)
            w=r*(.28,.42,.42,.57,.72,.4)[i]
            rise=(.008,.055,0,.067,.025,.094)[i]+layer*.012+.018*sin(3*a)
            bow=(.025,-.018,0,.006,.028,-.027)[i]
            if i==1 and j==0: rise=-.055
            m.petal(org,a,r,w,rise,bow,tint(base,edge,rng.uniform(.08,.34)+layer*.18),PETAL,.83+layer*.20,2 if coarse else 5,.41,-.02 if i==4 else .01)
    m.oval(add(org,(0,.018,0)),(R*.36,R*.24,R*.36),0xe8932c if i!=0 else 0x84431a,WAX,6 if coarse else 10,3 if coarse else 5)
    if not coarse:
        for j in range(10 if i==0 else 6):
            a=tau*j/(10 if i==0 else 6)
            p=add(org,polar(a,.032,.022))
            m.stem([p,add(org,polar(a,.042,.067 if i else .047))],[.0026,.0065],0xffd365,LIGHT,4)
    return m

def grasses(kind):
    m=Surface(f"fern{kind}",["带露的凤尾蕨","溪畔青芒","层礁伞菌","垂壁蜡藤"][kind])
    rng=Random(791+kind)
    if kind==0:
        for j in range(5):
            a=j*2.4
            path=[polar(a,.57*v,.21*v+.22*sin(v*2.64)) for v in (0,.22,.42,.62,.82,1)]
            m.stem(path,[.013,.012,.01,.008,.006,.002],0x658853,LEAF,4,False)
            for k,p in enumerate(path[1:]):
                for sign in (-1,1):
                    m.petal(p,a+sign*(1.22-.11*k),.18-.025*k,.044-.004*k,.063,.024,scale(0x479569,.81+k*.076),LEAF,.9,2,.8)
    elif kind==1:
        for j in range(19):
            a=rng.random()*tau
            m.petal(polar(a,rng.random()*.11),a,rng.uniform(.12,.33),rng.uniform(.018,.039),rng.uniform(.22,.67),.09,scale(0x769749,rng.uniform(.6,1.4)),LEAF,.55,3,1.3)
    elif kind==2:
        for j in range(6):
            p=polar(j*2.4,.115*sqrt(j))
            h=.08+rng.random()*.29
            m.stem([p,add(p,(-.013,h*.61,.012)),add(p,(.012,h,0))],[.035,.027,.023],0xf2d098,CLAY,6)
            m.lathe(add(p,(.012,h,0)),[(-h*.08,h*.15),(-.01,h*.46),(.014,h*.49),(h*.21,h*.30),(h*.26,h*.045)],lambda u,v:tint(0xffe799,0xfa8244,v),WAX,9)
    else:
        for j in range(4):
            n=6+j*3
            path=[(.18*j+.11*sin(k*.62+j),-k*.21,.096*sin(k*.54)) for k in range(n)]
            m.stem(path,.012,0x617443,LEAF,4,False)
            for k,p in enumerate(path):
                m.petal(p,k*2.34,.18,.086,-.15,.04,scale(0x41936c,.71+.5*k/n),LEAF,.56,3,.41)
                if k%4==2:
                    m.oval(add(p,(.041,-.13,.012)),(.044,.078,.044),0xffb153,LIGHT,6,3)
    return m

def wildlife(lib):
    # 授粉蜂的翼脉振动由材质的逐顶点权重驱动，近摄时仍保留腹带和挎粉。
    m=Surface("bee","带两囊花粉的工蜂")
    m.oval((0,0,.015),(.026,.027,.052),lambda u,v:0x573021 if v<.3 else 0xeea62b,FUR,8,5)
    for z,r in ((.016,.027),(.041,.0246)):
        m.ring((0,0,z),r,.0055,0x593223,FUR,10,Z,4)
    m.oval((0,.005,-.036),(.025,.022,.022),0x492b23,FUR,7,4)
    for sign in (-1,1):
        m.oval((.023*sign,-.016,.019),(.011,.011,.014),0xffbe23,WAX,5,3)
        m.petal((0,.014,-.007),sign*1.22,.073,.025,.025,.016,0xfff1bf,PETAL,.98,3,2.5)
    lib.store(m)
    # 护巢食兽是穴居果食小兽。以背甲、卷尾和鼻部轮廓辨认，禁止近脸镜头。
    m=Surface("warden","卷尾蜜獾 · 护巢时背甲立起")
    m.oval((0,.49,-.1),(.445,.429,.655),lambda u,v:tint(0x6a3926,0xc16a33,v),FUR,18,10)
    for j in range(5):
        z=-.64+j*.212
        width=.326+.13*sin(pi*(j+.4)/5)
        for k in (-1,0,1):
            m.oval((width*.604*k,.785-.137*abs(k)-.056*abs(j-2),z),(width*(.49 if k else .51),.108,.205),tint(0x763a25,0xda7b34,.11*j+.15*abs(k)),WAX,10,5,.29*k,-.33)
    for sign in (-1,1):
        for z in (-.47,.26):
            m.oval((sign*.266,.142,z),(.145,.142,.194),0x47291e,FUR,9,5)
            for k in range(3):
                m.oval((sign*.266+(k-1)*.06,.073,z+.148),(.026,.035,.058),0xe0ba83,CLAY,6,3)
    m.stem([(0,.44,-.66),(-.18,.41,-.97),(-.344,.62,-1.08),(-.332,.82,-1),(-.192,.84,-.93),(-.138,.765,-.93)],[.13,.2,.172,.134,.094,.047],lambda u,v:tint(0x764329,0xffcb79,v*v),FUR,10)
    lib.store(m)
    m=Surface("nose","蜜獾 · 侧耳和闻花动作部")
    m.oval(O,(.362,.32,.30),0x914832,FUR,18,10)
    for sign in (-1,1):
        m.oval((sign*.261,.216,0),(.13,.155,.082),0x4f302c,FUR,10,6)
        m.oval((sign*.264,.222,.05),(.083,.088,.057),0xe98566,FUR,9,5)
        m.oval((sign*.16,-.027,.196),(.173,.165,.119),0xffcf8e,FUR,12,7)
        m.oval((sign*.156,.019,.304),(.032,.044,.023),0x342022,GLAZE,8,4)
        m.oval((sign*.15,.036,.322),(.008,.009,.006),0xffecbf,LIGHT,6,3)
        m.stem([(sign*.32,.06,.12),(sign*.22,.108,.237),(sign*.09,.095,.279)],[.028,.048,.026],0xffcf83,FUR,7)
    m.oval((0,-.109,.248),(.155,.117,.134),0xffe1ac,FUR,11,6)
    m.oval((0,-.058,.375),(.077,.045,.04),0x452421,GLAZE,9,5)
    lib.store(m)

def make(lib):
    for i in range(6):
        lib.store(flower(i))
        lib.store(flower(i,True))
    for i in range(4): lib.store(grasses(i))
    wildlife(lib)
