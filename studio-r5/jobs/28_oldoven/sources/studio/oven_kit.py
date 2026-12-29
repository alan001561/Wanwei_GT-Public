"""四米开间，层高 3.2 米。梁、柱、门扇、窗棂和踏步按实际位置成型。"""
from oven_form import *
from oven_food import flatbread

TITLES=['麦梁木台','页岩石基','干砌石墙','穿斗板壁','锻带木门','菱花格窗','窑砖拱门','绞绳栏','杉木撑柱','石墩柱','系梁','穿榫楼板','直跑楼梯','折返楼梯','单坡赭瓦棚','束麦人字顶','铜脊筒瓦顶','接雨天沟','陶膛面包窑','揉面长案','醒面架','手摇石磨','束口麦囤','榫卯条凳','折饼食桌','谷灯','迎客踏步','晒麦篱']

def tiles(x0,x1,y0,y1,z,d,course=.34,stone=True,base=GRANITE):
    rows=max(1,round((y1-y0)/course))
    h=(y1-y0)/rows
    for i in range(rows):
        x=x0
        while x<x1-.002:
            w=(R.uniform(.55,1.05) if stone else R.uniform(.36,.6))*(.63 if i%2==0 and x==x0 else 1.0)
            if x+w>x1-.25:w=x1-x
            mat=tint(base,R.uniform(.82,1.11))
            block((x+w*.5,y0+h*(i+.5),z+R.uniform(-.005,.005)),(w-.008,h-.008,d-R.uniform(0,.016)),mat,.029 if stone else .015)
            x+=w

def deck(stone=False,upper=False):
    if stone:
        for i in range(5):
            x=-1.999
            while x<1.98:
                w=R.uniform(.66,1.22)
                if x+w>1.69:w=1.999-x
                block((x+w/2,-.107,(i-2)*.8),(w-.006,.214,.794),tint(GRANITE,R.uniform(.8,1.1)),.026)
                x+=w
        return
    for i in range(14):
        z=-2+(i+.5)*4/14
        block((0,-.052,z),(3.994,.104,4/14-.004),tint(BOARD if upper else OAK,R.uniform(.84,1.08)),.006)
        for x in (-1.78,1.78):
            tube((x,-.012,z),(x,.001,z),.016,METAL,steps=6)
    for i in range(4):
        x=-1.8+i*1.2
        block((x,-.151,0),(.165,.105,3.987),BEAM,.009)
    for z in (-1.92,1.92):
        block((0,-.156,z),(3.987,.102,.141),CEDAR,.009)
        for x in (-1.8,1.8):
            block((x,-.151,z),(.213,.141,.156),BRONZE,.005)

def doorway(arch=False):
    if arch:
        for s in (-1,1):
            tiles(min(s*.995,s*2),max(s*.995,s*2),0,2,-1.85,.295,.27,False,TILE)
        center=(0,1.98,-1.85)
        for i in range(13):
            arch_segment(center,.986,1.219,i*pi/13+.007,(i+1)*pi/13-.007,.323 if i!=6 else .385,TERRA if i%2 else KILN)
        for side in (-1,1):
            for i in range(6):
                hh=i*.201
                mid=sqrt(max(0,1.20**2-(hh+.1)**2))
                block((side*(2+mid)*.5,2+hh+.1,-1.853),(2-mid,.192,.263),tint(TILE,R.uniform(.78,1.03)),.011)
    else:
        for s in (-1,1):
            tiles(min(s*.99,s*2),max(s*.99,s*2),0,2.55,-1.85,.275,.42,True)
            block((s*1.093,1.285,-1.842),(.216,2.57,.316),BEAM)
            for h in (.22,2.33):block((s*1.09,h,-1.842),(.236,.103,.343),BRONZE,.008)
        block((0,2.635,-1.848),(4,.183,.311),CEDAR)
        block((0,2.96,-1.853),(3.993,.465,.237),KILN)
        for i in range(3):
            block(((i-1)*.338,2.96,-1.718),(.208,.208,.056),GOLD,.009,basis=((.7071,.7071,0),(-.7071,.7071,0),Z))

def leaf():
    for i in range(8):
        block(((i+.5)*.245,1.255,0),(.241,2.46,.098),tint(OAK,R.uniform(.77,1.08)),.014)
    for h in (.28,1.93,2.265):
        block((.98,h,.062),(1.971,.128,.053),BEAM,.014)
        for x in (.11,.43,1.52,1.86):rivet((x,h,.095),.025)
    for k in (-1,1):
        block((1.645,1.26,k*.062),(.224,.346,.045),BRONZE,.021)
        tube((1.645,1.325,k*.06),(1.645,1.325,k*.141),.044,GOLD,steps=10)
        hoop((1.645,1.25,k*.149),.092,.017,GOLD,Z,14)
    for h in (.26,2.21):
        tube((.017,h-.154,0),(.017,h+.154,0),.082,METAL,steps=8)

def window():
    tiles(-2,2,0,.939,-1.85,.286,.31)
    for s in (-1,1):
        block((1.61*s,1.942,-1.848),(.78,2.006,.251),KILN)
        block((1.22*s,1.93,-1.854),(.122,1.901,.287),BEAM)
    for y in (1,2.85):
        block((0,y,-1.85),(2.696,.129,.392),CEDAR)
    for i in range(-2,3):
        x=i*.452
        block((x,1.913,-1.85),(.065,1.78,.079),BEAM,.004)
        for h in (1.41,2.215):
            for side in (-1,1):
                beam((x-.207,h,-1.848),(x,h+.333*side,-1.848),.034,.058,BOARD,.004)
                beam((x,h+.333*side,-1.848),(x+.207,h,-1.848),.034,.058,BOARD,.004)
    block((0,3.06,-1.85),(4,.278,.31),BEAM)

def stair(fold=False):
    # 落脚面直接对应行走采样，每级 20 厘米。
    for k in range(16):
        if fold:
            x=-.88 if k<8 else .88
            z=1.80-(k+.5)*.35 if k<8 else -1+(k-7.5)*.35
            depth=.35
        else:
            x=0
            z=2-(k+.5)*.25
            depth=.25
        block((x,(k+1)*.2-.064,z),(1.60,.128,depth+.005),tint(OAK,R.uniform(.92,1.14)),.009)
        block((x,k*.2+.049,z+(.131 if fold else .09)*(-1 if fold and k>=8 else 1)),(1.58,.101,.058),BEAM,.006)
        for side in (-1,1):
            block((x+.689*side,k*.2+.194,z),(.061,.015,.098),BRONZE,.003)
    if fold:
        block((0,1.517,-1.5),(3.36,.166,.999),CEDAR)
        for x in (-1.52,1.52):block((x,.73,-1.84),(.148,1.46,.152),BEAM)
        block((.88,3.136,1.9),(1.6,.128,.2),OAK,.008)
    else:
        block((0,-.087,2.247),(1.653,.174,.494),OAK,.011)
        for x in (-.699,.699):block((x,-.157,2.211),(.14,.132,.435),BEAM,.009)
    for x,y,z0,z1,h in ((-.88,0,1.8,-1,1.6),(.88,1.6,-1,1.8,1.6)) if fold else ((0,0,2,-2,3.2),):
        for side in (-1,1):
            xx=x+.704*side
            beam((xx,y-.002,z0),(xx,y+h-.156,z1),.164,.15,CEDAR)
            for f in (0,.5,1):
                z=z0*(1-f)+z1*f
                block((xx,y+h*f+.411,z),(.091,.935,.09),BEAM,.006)
                block((xx,y+h*f+.877,z),(.103,.083,.102),GOLD,.006)
            beam((xx,y+.914,z0),(xx,y+h+.914,z1),.083,.102,OAK,.01)

def roof(kind,wide=False):
    if kind==14:
        for side in (-1,1):
            x=1.846*side
            block((x,1.43,1.854),(.154,2.86,.162),BEAM)
            beam((x,2.26,1.854),(x,2.981,1.177),.122,.122,BOARD)
            block((x,.163,1.854),(.215,.326,.21),GRANITE)
        block((0,2.826,1.854),(3.995,.142,.143),CEDAR)
        for x in (-1.876,-.89,0,.89,1.876):
            beam((x,3.228,-2.193),(x,2.865,2.29),.143,.136,CEDAR)
        beam((0,3.315,-2.241),(0,2.957,2.277),.101,4.356,BEAM)
        for i in range(21):
            x=(i-10)*.207
            tube((x,3.414,-2.247),(x,3.054,2.28),.107,tint(TILE,R.uniform(.88,1.21)),.113,steps=8)
            tube((x,3.068,2.261),(x,3.063,2.322),.062,TERRA,.064,steps=8)
        return
    w=2.303
    top=4.55 if kind==15 else 4.278
    zmax=2.344
    for z in (-1.843,0,1.843):
        block((0,3.183,z),(4.195,.19,.167),CEDAR)
        for side in (-1,1):
            beam((w*side,3.021,z),(0,top,z),.159,.157,BEAM)
            beam((w*.46*side,3.242,z),(0,top-.35,z),.102,.119,OAK)
        block((0,(3.24+top)*.5,z),(.134,top-3.24,.17),CEDAR)
    for side in (-1,1):
        beam((0,top+.05,0),(w*side,3.05,0),.163,zmax*2,BEAM)
        if kind==15:
            for i in range(34):
                z=(i-16.5)*.138
                tube((0,top+.171,z),(w*side,3.143+R.uniform(-.047,.047),z),.108,tint(DRY,R.uniform(.85,1.08)),.14,6)
            for f in (.18,.53,.83):
                block((w*f*side,top*(1-f)+3.05*f+.29,0),(.09,.093,zmax*2),OAK,.004)
        else:
            for i in range(25):
                z=(i-12)*.188
                tube((0,top+.161,z),(side*w,3.16,z),.105,tint(TILE,R.uniform(.89,1.23)),.114,7)
                tube((side*w,3.16,z),(side*(w+.04),3.14,z),.066,TERRA,steps=7)
    tube((0,top+.239,-2.417),(0,top+.239,2.449),.167,JADE if kind==16 else CEDAR,steps=10)
    for s in (-1,1):
        ellipse((0,top+.252,2.4*s),(.179,.204,.18),GOLD,9,4)

def oven():
    # 暗色炉腹向外开口，拱心石向前挑出。火床和火舌由独立网格控制。
    for i in range(3):
        for j in range(9):
            a=(j+.5+.5*(i%2))*TAU/9
            if i<2 and abs(a-pi*.5)<.433:continue
            block((.616*cos(a),.112+i*.223,.616*sin(a)),(.45,.221,.269),tint(GRANITE,R.uniform(.83,1.1)),.026,pi*.5-a)
    tube((0,.632,0),(0,.834,0),.784,BEAM,.819,22)
    tube((0,.74,0),(0,.859,0),.811,KILN,.793,22)
    hoop((0,.797,0),.811,.027,BRONZE,steps=24)
    spin(O,[(.739,.816),(.76,.99),(.729,1.199),(.602,1.429),(.42,1.583),(.188,1.657),(.005,1.67)],
        [TILE,KILN,KILN,tint(KILN,1.06),TERRA,TERRA],24,(2.235,TAU+.91),rough=.013)
    spin(O,[(.55,1.43),(.441,1.588),(.19,1.66),(.001,1.67)],TERRA,10,(.902,2.24))
    for side in (-1,1):
        block((side*.445,.971,.58),(.177,.279,.323),TILE)
        block((side*.422,1.318,.432),(.135,.384,.231),KILN)
    for j in range(9):
        arch_segment((0,1.081,.63),.354,.536,j*pi/9+.006,(j+1)*pi/9-.006,.339 if j!=4 else .394,tint(TERRA,R.uniform(.79,1.12)))
    block((0,.932,.297),(.953,.554,.12),ASH,.034)
    spin((0,1.08,.352),[(.001,0),(.37,.007)],ASH,14,(0,pi),Z)
    block((0,.861,.59),(.987,.074,.65),tint(SHALE,.8),.03)
    block((0,.752,.767),(1.24,.156,.31),GRANITE,.045)
    for i in range(3):
        tube((-.34+i*.211,.132,.184),(-.225+i*.223,.12,.682),.078,OAK,steps=7)
    spin((-.23,0,-.305),[(.213,1.346),(.185,1.802),(.205,1.829),(.197,1.917),(.157,1.963),(.153,2.197),(.211,2.23),(.201,2.317),(.129,2.328),(.127,2.095)],
        [TILE,BRONZE,KILN,BRONZE,KILN,KILN,TERRA,TILE,ASH],12)
    for f in (0,1,2):
        a=f*.58-.58
        for side in (-1,1):
            block((side*.693*cos(a),1.26,.685*sin(a)),(.029,.078,.073),MILK,.005,-a)
    for i in range(7):
        angle=pi*(i+.5)/7
        rivet((.445*cos(angle),1.082+.445*sin(angle),.812),.018,GOLD)

def millbase():
    for x in (-.442,.442):
        for z in (-.375,.375):
            beam((x,0,z),(x*.83,.555,z*.83),.134,.141,CEDAR)
    block((0,.552,0),(1.19,.159,.99),BEAM)
    tube((0,.587,0),(0,.842,0),.503,GRANITE,.529,18)
    hoop((0,.78,0),.526,.023,METAL,steps=18)
    spin(O,[(.461,.835),(.587,.778),(.621,.793),(.631,.824)],LIME,24)
    tube((0,.79,0),(0,1.134,0),.05,BEAM,steps=10)
    block((0,.74,.557),(.206,.091,.245),GRANITE,.018)
    bowl((0,.005,.594),1.08,COPPER)

def kit(i):
    start('k%02d'%i,TITLES[i],'建筑件')
    if i<=1:deck(i==1)
    elif i==2:
        tiles(-2,2,0,2.93,-1.85,.283,.383)
        block((0,3.065,-1.85),(4,.267,.289),BEAM)
        block((0,.145,-1.85),(4,.29,.301),SHALE)
    elif i==3:
        for j in range(12):
            block(((j-5.5)*.333,1.60,-1.852),(.326,3.2,.182),tint(CEDAR,R.uniform(.85,1.1)),.012)
        for x in (-1.903,0,1.903):block((x,1.60,-1.85),(.181,3.2,.248),BEAM)
        for h in (.24,1.651,2.983):block((0,h,-1.85),(4,.123,.29),OAK)
        beam((-1.852,.329,-1.746),(-.113,1.555,-1.746),.108,.093,BOARD)
        beam((.113,1.555,-1.746),(1.85,.329,-1.746),.108,.093,BOARD)
    elif i in (4,6):doorway(i==6)
    elif i==5:window()
    elif i==7:
        for x in (-1.868,0,1.868):
            block((x,.551,-1.852),(.133,1.102,.164),BEAM)
            block((x,1.067,-1.852),(.177,.083,.186),BRONZE)
        for h in (.548,.973):
            curve([(x*.234-1.87,h-.118*abs(sin(x*pi/8)),-1.85) for x in range(17)],.033,DRY)
        for j in range(14):
            x=(j-6.5)*.263
            tube((x,.462,-1.853),(x,.917,-1.853),.014,CEDAR,steps=5)
    elif i in (8,9):
        if i==8:
            block((0,1.494,0),(.222,2.988,.222),BEAM)
            for h in (.362,2.778):block((0,h,0),(.243,.115,.245),BRONZE,.009)
            for x,z in ((-.439,0),(0,.439)):
                beam((0,2.412,0),(x,2.94,z),.113,.11,OAK,.014)
        else:
            for j in range(6):
                block((0,.249+.497*j,0),(.312,.493,.309),tint(GRANITE,R.uniform(.85,1.06)),.027)
        block((0,.139,0),(.326,.278,.326),SHALE)
        block((0,2.938,0),(.322,.119,.321),OAK if i==8 else LIME)
    elif i==10:
        block((0,2.995,-1.85),(4,.192,.229),CEDAR)
        for x in (-1.83,1.83):
            block((x,2.988,-1.85),(.122,.216,.248),BRONZE,.007);rivet((x,3,-1.712))
    elif i==11:deck(upper=True)
    elif i in (12,13):stair(i==13)
    elif i in (14,15,16):roof(i)
    elif i==17:
        # 竹槽、中空接头与导流链
        spin((0,2.962,2.324),[(.136,-2.14),(.136,2.14),(.111,2.14),(.111,-2.14)],COPPER,9,(pi*.5,1.5*pi),X)
        for j in range(14):
            hoop((1.833,2.789-j*.18,2.324),.102,.013,GOLD,X if j%2 else Z,9,4)
    elif i==18:oven()
    elif i==19:table(O,1.47,.84,.891)
    elif i==20:
        for x in (-.614,.614):
            for z in (-.336,.336):block((x,.852,z),(.096,1.704,.096),BEAM)
        for h in (.119,.618,1.12,1.621):
            block((0,h,0),(1.387,.091,.813),BOARD,.017)
            if h<1.5:
                for x in (-.336,.336):bowl((x,h+.046,0),1.007,TERRA if x<0 else JADE,h<.8)
        cloth_panel((-.7,1.681,.417),(.7,1.681,.417),.324,TEAL)
    elif i==21:millbase()
    elif i==22:
        for j in range(14):
            a=TAU*j/14
            block((.492*cos(a),.637,.492*sin(a)),(.221,1.274,.106),tint(OAK,R.uniform(.81,1.1)),.008,pi*.5-a)
        for h in (.131,.684,1.147):hoop((0,h,0),.551,.026,METAL,steps=14,cuts=5)
        ellipse((0,1.219,0),(.473,.206,.473),DRY,18,6)
        for k in range(39):
            r=R.uniform(0,.413);p=ringpoint(r,k*2.398,1.219+.206*sqrt(1-(r/.473)**2))
            ellipse(p,(.032,.019,.017),HAY,5,3,k*.86)
    elif i==23:table(O,1.476,.464,.479,True)
    elif i==24:
        table(O,1.584,.91,.792)
        flatbread((-.232,.81,.097),1.02)
        pot((.503,.809,-.088),.84,COPPER)
        bowl((.163,.804,-.235),.667,MILK)
    elif i==25:
        tube((0,.01,0),(0,2.223,0),.069,BEAM,.057,8)
        tube((0,0,0),(0,.29,0),.204,GRANITE,.169,8)
        beam((-.15,2.196,0),(.435,2.196,0),.089,.084,OAK)
        tube((.312,2.192,0),(.312,1.948,0),.014,BEAM,steps=6)
        spin((.312,1.594,0),[(.071,.014),(.162,.088),(.183,.28),(.113,.396),(.044,.42)],[BRONZE,LAMP,LAMP,BRONZE],10)
        for i in range(5):
            a=TAU*i/5
            tube(add((.312,1.702,0),ringpoint(.178,a)),add((.312,1.969,0),ringpoint(.124,a)),.012,BEAM,steps=5)
        tube((.312,1.61,0),(.312,1.395,0),.019,RUST,.034,6)
    elif i==26:
        for j in range(3):
            block((0,-.18*(j+1)-.083,2.181+j*.364),(2.021,.166,.359),tint(GRANITE,1-.049*j),.023)
        for x in (-.854,.854):beam((x,-.22,1.898),(x,-.696,3.03),.134,.153,BEAM)
    else:
        for x in (-1.804,0,1.804):
            tube((x,0,-1.85),(x,1.826,-1.85),.078,BEAM,.059,8)
        for h in (.61,1.642):tube((-1.955,h,-1.857),(1.955,h,-1.857),.059,BOARD,steps=9)
        for j in range(10):
            x=(j-4.5)*.336
            for k in range(6):
                tube((x+(k-2.5)*.042,.794+R.uniform(-.111,.142),-1.762),(x,1.681,-1.792),.025,tint(DRY,R.uniform(.8,1.19)),.011,4)
            hoop((x,1.456,-1.786),.064,.016,RUST,steps=8,cuts=4)
    end()

def create_kit():
    for i in range(28):kit(i)
    start('door','铁环门扇 · 左枢','机关')
    leaf();end()
    start('grind','放射磨沟与摇柄','机关')
    tube((0,.847,0),(0,1.049,0),.475,GRANITE,.465,24)
    hoop((0,.891,0),.475,.021,BRONZE,steps=24)
    for i in range(18):
        a=i*TAU/18
        tube(ringpoint(.126,a,1.052),ringpoint(.441,a+.192,1.052),.008,SHALE,steps=4)
    tube((0,1.031,0),(0,1.091,0),.112,SHALE,steps=12)
    tube((.338,1.033,0),(.338,1.387,0),.042,OAK,steps=8)
    tube((.338,1.261,0),(.338,1.373,0),.061,BEAM,steps=10)
    end()
    start('embers','榆柴炭床','机关')
    for x in (-.228,-.057,.129,.219):
        tube((x,.932,.358),(x+.073,.95,.738),.046,ASH,.067,7)
        for k in range(3):
            ellipse((x+.014*k,.993,.432+.104*k),(.051,.033,.05),GLOW,6,3)
    end()
    start('flame','窑膛内焰','机关')
    for k in range(7):
        x=(k-3)*.071
        h=R.uniform(.19,.34)
        for j in (0,1):
            c=(x,0,.023*j)
            s=1-j*.41
            p=[add(c,(s*i,s*y,.034*sin(i*41))) for i,y in ((-.062,0),(-.066,.33*h),(-.025,.52*h),(-.042,h),(.009,.69*h),(.049,.56*h),(.059,.16*h),(.046,0))]
            for i in range(7):face([p[i],p[i+1],add(c,(0,h*s*.32,0))],LAMP if j else (LIGHT,'ff6520'),Z)
    end()
