"""迎席器物。原点均在接触面。供席长轴沿 X，宾客坐北、南两边。"""
from ww35_mesh import *

def star(m,p,r,c=GOLD,yaw=0.,h=.003):
    for j in range(4):
        a=j*pi/2+yaw
        q=[p,polar(p,a-.52,r*.60,h),polar(p,a-.22,r,h*.81),polar(p,a+.22,r,h*.81),polar(p,a+.52,r*.60,h)]
        m.face(q,c,Y)
    m.sphere(add(p,(0,h,0)),r*.14,h,r*.14,tint(c,.73),6,3)

def ring_mark(m,p,r,yaw=0.):
    m.torus(p,r,r*.013,GOLD,32,4)
    m.torus(p,r*.93,r*.009,GOLD,32,4)
    for j in range(8):
        a=j*pi/4+yaw
        q=polar(p,a,.61*r)
        path=curve([q,polar(p,a-.69,r*.86),polar(p,a-.56,r*1.11),polar(p,a-.2,r*.69)],7)
        m.sweep(path,r*.012,GOLD,4,False)
    star(m,p,.51*r,GOLD,yaw)

def bowl(m,p,r,c=CREAM,detail=True):
    m.lathe(p,[(r*.46,0),(r*.48,r*.10),(r*.72,r*.21),(r*.95,r*.49),(r,.72*r),(r*.93,.72*r),(r*.89,.52*r),(r*.64,.27*r),(r*.2,.19*r)],c,22)
    m.torus(add(p,(0,.71*r,0)),r*.973,r*.035,GOLD,22,5)
    if detail:
        m.torus(add(p,(0,.58*r,0)),r*.972,r*.025,JASPER,22,4)
        for i in range(10):
            a=tau*i/10
            m.sphere(polar(p,a,.885*r,.42*r),r*.042,.09*r,.035*r,JADE,5,3,a)

def place_setting(m,x,z,sign):
    m.lathe((x,.83,z),[(.22,0),(.246,.005),(.246,.012)],JASPER,28,.85)
    m.torus((x,.844,z),.229,.0055,GOLD,24,4,.85)
    bowl(m,(x,.843,z),.147)
    for d in (-1,1):
        x0=x+sign*.30+d*.011
        m.sweep([(x0,.852,z+sign*.145),(x0,.869,z-sign*.183)],[.005,.0081],PINE,7)
        m.sweep([(x0,.868,z-sign*.152),(x0,.869,z-sign*.172)],.0085,GOLD,7)
    m.sphere((x+sign*.299,.843,z-sign*.032),.064,.013,.022,CREAM,10,5)
    u=(x-sign*.34,.831,z-sign*.062)
    m.lathe(u,[(.038,0),(.044,.011),(.064,.115),(.057,.115),(.047,.084)],JADE,16)
    m.lathe(u,[(.056,.089),(.056,.091)],BRONZE,16)

def feast_table():
    m=Mesh('35_inlaid_table')
    for x in (-1.38,1.38):
        for z in (-.517,.517):
            p=(x,0,z)
            m.lathe(p,[(.094,0),(.095,.037),(.077,.052),(.056,.192),(.065,.452),(.113,.602),(.084,.741)],PINE,12)
            for h,r in [(.04,.087),(.51,.092),(.578,.116)]:m.torus((x,h,z),r,.011,GOLD,12,5)
            for s in (X,Z):
                a=mul(s,-1 if (x if s==X else z)>0 else 1)
                pts=curve([add(p,(0,.35,0)),offset(add(p,(0,.60,0)),a,.058),
                           offset(add(p,(0,.57,0)),a,.276),offset(add(p,(0,.71,0)),a,.392)],8)
                m.sweep(pts,[.038+.006*sin(i) for i in range(9)],LACQUER,8)
        m.beam((x,.226,-.512),(x,.226,.512),.077,.09,PINE)
    for z in (-.524,.524):
        m.beam((-1.57,.66,z),(1.57,.66,z),.093,.142,LACQUER)
        m.beam((-1.45,.598,z),(1.45,.598,z),.113,.015,GOLD)
    # 圆角拼漆面，分层压边与窄金水线。
    for width,y0,y1,c in [(1.768,.724,.76,BLACK),(1.775,.76,.773,GOLD),(1.76,.773,.83,WOOD)]:
        pts=[]
        for i in range(40):
            a=tau*i/40
            u=sin(a);v=cos(a)
            pts.append((width*abs(u)**.255*(1 if u>0 else -1),y1,width*.475*abs(v)**.30*(1 if v>0 else -1)))
        m.face(pts,c,Y)
        for j,q in enumerate(pts):
            b=pts[j-1]
            m.quad(q,b,add(b,(0,y0-y1,0)),add(q,(0,y0-y1,0)),c,(q[0]*.35,0,q[2]))
    for x in (-.813,.813):
        for sign in (-1,1):place_setting(m,x,.516*sign,sign)
    # 长幡越过桌的两个短端，绣金回纹与流苏。
    path=[(-1.794,.428),(-1.784,.769),(-1.765,.824),(-1.71,.838),(0,.838),(1.715,.838),(1.766,.827),(1.789,.774),(1.80,.407)]
    for k in range(13):
        z=(k-6)*.043
        m.strip([((x,y+.004*sin(54*z),z),(x,y+.004*sin(54*(z+.043)),z+.043)) for x,y in path],
                GOLD if k in (1,11) else SILK,Y)
        if k%2==0:
            for d in (-1,1):
                x,y=path[0 if d<0 else -1]
                m.sweep([(x,y,z),(x+.002*d,y-.058,z+.008)],.0037,GOLD,4,False)
    for x in (-1.38,1.38):ring_mark(m,(x,.848,.017),.18)
    return m

def stool():
    m=Mesh('35_brocade_stool')
    for i in range(4):
        t=i*pi/2+pi/4
        a=radial(t,.256);b=radial(t,.199,.4)
        m.beam(a,b,.063,.059,PINE,top_scale=1.44)
        m.sweep([lerp(a,b,.035),lerp(a,b,.112)],.046,BRONZE,8)
    m.torus((0,.166,0),.234,.026,LACQUER,20)
    m.lathe(ORIGIN,[(.239,.350),(.301,.372),(.317,.424),(.298,.442)],LACQUER,24)
    m.lathe(ORIGIN,[(.263,.438),(.28,.461),(.247,.503),(.032,.516)],INDIGO,24,rip=.027)
    m.torus((0,.464,0),.277,.0079,GOLD)
    star(m,(0,.517,0),.13,GOLD,.32)
    return m

def tray():
    m=Mesh('35_carry_basket')
    m.lathe(ORIGIN,[(.22,0),(.268,.022),(.283,.089),(.26,.096),(.249,.048)],WOOD,24)
    for i in range(3):m.torus((0,.036+.023*i,0),.278,.0085,ROPE,24,5)
    for s in (-1,1):
        path=curve([(-.25,.05,s*.07),(-.38,.45,s*.04),(.38,.45,s*.04),(.25,.05,s*.07)],16)
        m.sweep(path,.012,ROPE,6)
    bowl(m,(0,.05,0),.167,JASPER,False)
    m.lathe((0,.15,0),[(.175,0),(.15,.048),(.036,.081),(.028,.103)],CREAM,24,rip=.025)
    m.torus((0,.163,0),.17,.007,GOLD)
    return m

def dish(menu,i):
    m=Mesh('35_course_%d%d'%(menu,i))
    pal=[(CREAM,JASPER,HONEY),(JADE,CREAM,LEAF),(BLACK,LACQUER,BRONZE)]
    c,edge,garnish=pal[menu]
    rng=Random(973+menu*3+i)
    if i==1:
        bowl(m,ORIGIN,.257,c)
        m.lathe(ORIGIN,[(.223,.13),(.232,.154)],[finish('ffdf95',8),finish('93ca97',8),finish('b85f32',8)][menu],28)
        for j in range(7):
            a=j*2.39
            p=polar((0,.155,0),a,.052*sqrt(j))
            if menu==1:
                m.sphere(p,.048,.016,.028,CREAM,10,4,a)
                m.sphere(add(p,(0,.015,0)),.009,.003,.007,BRONZE,6,3)
            else:m.sphere(p,.043,.035,.043,[RICE,TEA,finish('ffe096',8)][menu],10,5)
            star(m,add(p,(0,.034,0)),.015,PETAL,a,.0016)
        for j in range(13):
            p=polar((0,.159,0),j*1.732,.15*sqrt(rng.random())+.027)
            m.sphere(p,.023,.005,.008,LEAF,6,3,j*1.732)
    else:
        m.lathe(ORIGIN,[(.157,0),(.16,.014),(.256,.036),(.28,.055),(.274,.066),(.21,.04),(.09,.027)],c,32,rip=.032)
        m.torus((0,.059,0),.277,.005,GOLD,32,5)
        m.torus((0,.042,0),.211,.004,edge,32,4)
        for j in range(7):
            a=tau*j/7
            p=polar((0,.044,0),a,.162)
            m.sphere(p,.037,.011,.085,LEAF,8,3,a)
        if i==0:
            for j in range(4):
                a=pi*.5*j+.32
                p=radial(a,.116,.048)
                if menu==0:
                    m.lathe(p,[(.072,0),(.076,.021),(.076,.082),(.068,.094)],RICE,24,rip=.081)
                    m.lathe(p,[(.077,.035),(.077,.045)],HONEY,20,rip=.067)
                    star(m,add(p,(0,.096,0)),.043,PETAL,a+.2)
                elif menu==1:
                    m.sphere(add(p,(0,.058,0)),.072,.066,.087,TEA,16,8,a)
                    m.torus(add(p,(0,.066,0)),.071,.004,ROPE,14,4,1.2,a)
                    star(m,add(p,(0,.124,0)),.028,RICE,a)
                else:
                    m.lathe(p,[(.067,0),(.079,.052),(.066,.080),(.021,.088)],finish('c36c2e',8),20,rip=.037)
                    for k in range(6):
                        m.sphere(polar(p,k*1.047,.04,.084),.007,.003,.014,RICE,6,3,k*1.047)
        else:
            for j in range(3):
                a=.52+j*1.047
                m.sweep([radial(a,-.224,.08),radial(a,.223,.092)],.005,ROPE,6)
                for k in [-1,1]:
                    p=radial(a,k*.126,.093+(.044 if j==1 else 0))
                    h=[RICE,finish('b4d766',8),finish('f19634',8)][menu]
                    m.sphere(p,.049,.051,.067,h,12,6,a)
                    if menu==2:m.torus(p,.054,.005,GOLD,12,4,1.21,a)
                    for b in range(4):
                        q=polar(p,b*1.57,.02,.046)
                        m.sphere(q,.008,.0031,.004,garnish,5,3,b*.84)
    return m

def stove():
    m=Mesh('35_moon_stove')
    rng=Random(744)
    m.lathe(ORIGIN,[(.74,0),(.776,.08),(.64,.16),(.55,.54),(.66,.622),(.61,.702)],BASALT,30,rip=.023)
    for j in range(12):
        a=tau*j/12
        if j==0:continue
        b=radial(a,.57,.186);c=radial(a,.534,.534)
        m.beam(b,c,.267,.134,tint(SLATE,rng.uniform(.76,1.18)),.13,radial(a))
    for h,r in [(.153,.644),(.548,.603),(.635,.648)]:m.torus((0,h,0),r,.023,BRONZE,28,6)
    for s in (-1,1):
        m.sweep([(.11*s,.187,.74),(.038*s,.306,.572)],.055,BARK,9,True,.08)
    for j in range(9):
        p=(rng.uniform(-.116,.116),.248,.624+rng.random()*.036)
        m.sweep([p,add(p,(.01,.08,0)),add(p,(.03,rng.uniform(.13,.265),-.03))],[.03,.044,.002],GLOW,6)
    m.lathe(ORIGIN,[(.33,.58),(.486,.67),(.61,.862),(.626,1.02),(.604,1.042),(.574,1.017),(.568,.939),(.479,.751),(.31,.622)],BLACK,40)
    for h,r in [(.78,.574),(.937,.619),(1.025,.616)]:m.torus((0,h,0),r,.016,BRONZE,36,6)
    for d in (-1,1):
        pts=curve([(.55*d,.914,-.19),(1.01*d,1.15,-.241),(1.01*d,1.15,.241),(.55*d,.914,.19)],12)
        m.sweep(pts,.046,BRONZE,8)
        m.sweep(pts[4:9],.054,ROPE,8)
    m.lathe(ORIGIN,[(.557,.912),(.568,.961)],finish('fab649',8),40)
    for i in range(24):
        a=i*2.4;p=radial(a,sqrt(rng.random())*.49,.96)
        if i%3==0:m.sphere(p,.052,.049,.051,RICE,10,5)
        elif i%3==1:m.sphere(p,.073,.012,.023,LEAF,8,3,a)
        else:star(m,p,.041,PETAL,a)
    m.sweep([(.1,.824,.19),(.49,1.368,.35)],.022,WOOD,10)
    m.sphere((.494,1.37,.35),.036,.038,.035,BRONZE)
    return m

def rice_hopper(flower=False):
    m=Mesh('35_blossom_trug' if flower else '35_woven_rice')
    rng=Random(44)
    h=.58 if flower else .79
    m.lathe(ORIGIN,[(.34,0),(.373,.046),(.439,h-.04),(.437,h),(.403,h),(.391,h-.267)],WOOD,24)
    for j in range(24):
        a=tau*j/24
        pts=[radial(a,.361+.079*i/8+.005*(-1)**(j+i),h*i/8) for i in range(9)]
        m.sweep(pts,.012,ROPE,4)
    for j in range(13):
        t=j/12
        m.torus((0,h*t+.013,0),.368+t*.072,.014 if j%4==0 else .006,ROPE if j%4 else PINE,32,5)
    m.lathe(ORIGIN,[(.411,h-.056),(.41,h-.031),(.233,h+.046),(.11,h+.072)],PETAL if flower else RICE,24)
    for j in range(155 if not flower else 65):
        a=j*2.39;r=.402*sqrt(rng.random())
        p=radial(a,r,h+.113-r*.34+rng.uniform(-.005,.006))
        if flower:star(m,p,rng.uniform(.026,.055),tint(PETAL,rng.uniform(.81,1.13)),a,.013)
        else:m.sphere(p,.0094,.009,.023,tint(RICE,rng.uniform(.88,1.1)),6,3,a*1.4)
    if not flower:
        m.sweep([(-.08,h,.034),(.426,h+.34,.216)],.029,WOOD,8)
        m.lathe((-.15,h+.086,.018),[(.096,-.055),(.139,.056),(.122,.062),(.108,-.019)],WOOD,18,1.36,1.1)
    else:
        m.sweep(curve([(-.412,h,0),(-.393,h+.77,.06),(.421,h+.77,.06),(.414,h,0)],15),.027,ROPE,8)
    return m

def paper_lamp(kind=0):
    m=Mesh(('35_marrow_lamp','35_ribbed_lamp','35_tall_lamp')[kind])
    r=[.316,.214,.264][kind]; h=[.62,.755,.95][kind]
    sides=[24,12,8][kind]
    profiles=[(.62,0),(.86,.12),(1,.38),(1,.62),(.86,.88),(.62,1)] if kind==0 else [(.76,0),(1,.085),(1,.915),(.76,1)]
    m.lathe(ORIGIN,[(r*k,h*y) for k,y in profiles],custom(PAPER,kind*.5),sides,rip=.018)
    for y in (0,h):
        m.lathe((0,y,0),[(r*.69,-.034),(r*.76,0),(r*.69,.031)],PINE,sides)
        m.torus((0,y,0),r*.746,.008,GOLD,sides,4)
    for j in range(8):
        a=tau*j/8
        m.sweep([radial(a,r*k+.005,y*h) for k,y in profiles],.007,BRONZE,4)
    m.sweep([(0,h,0),(0,h+.18,0)],.011,ROPE,5)
    m.lathe((0,-.034,0),[(.058,-.226),(.028,-.142),(.018,-.075),(.036,-.045),(.016,0)],SILK,10,rip=.19)
    m.sphere((0,-.081,0),.036,.036,.036,GOLD,8,4)
    return m

def paper_note():
    m=Mesh('35_guest_letter')
    for s in (-1,1):
        x=.266*s
        m.beam((x,0,.085),(x,1.29,-.05),.054,.053,WOOD)
        m.beam((x,0,-.25),(x,.869,-.007),.049,.051,WOOD)
    for y in (.38,1.06):
        m.sweep([(-.39,y,.073),(.39,y,.073)],.031,BRONZE,8)
    m.quad((-.338,.383,.071),(.338,.383,.071),(.338,1.06,.055),(-.338,1.06,.055),RAMIE,Z)
    for j in range(5):
        x=.184-.077*j
        for k in range(5-j%3):
            m.sweep([(x,.931-k*.075,.084),(x+.01,.9-k*.075,.084)],.009,PINE,4,False)
    m.sphere((-.19,.54,.082),.049,.047,.009,LACQUER,10,4)
    return m

def all_models():
    yield from [feast_table(),stool(),tray(),stove(),rice_hopper(),rice_hopper(True),paper_note()]
    for i in range(3):
        yield paper_lamp(i)
        for j in range(3):yield dish(i,j)
