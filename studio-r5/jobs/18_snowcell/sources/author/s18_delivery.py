"""问火暖房到眠乳冷窖的一趟送乳。只生成追加的小件，不接管既有地层。

使用与 s18_core 相同的右手米制坐标。所有单件以脚底、铰链或落盘点为原点。
同一份局部坐标数据同时提供碰撞、交互、摆放和验收参照。
"""
from s18_core import *

CHART = json.loads((ART/"18_chart.json").read_text(encoding="utf-8"))
H = Frame(CHART["nodes"]["H"][0])
# 保留 D 节点的西侧两条进路。原来的中心是交汇点，窖门朝它开，后墙退至台地内缘。
D = Frame(shift(CHART["nodes"]["D"][0],x=1.35,z=-9.3))
SERVICE = dict(version=1, solids=[], pieces=[], lights=[], spots=[], items={}, parts=[])
R = random.Random(181222)

def piece(tag, mesh, where=None, group="local"):
    info = mesh.save(tag)
    SERVICE["parts"].append(info)
    if where is not None:
        SERVICE["pieces"].append([tag, point32(where), group])

def solid(frame, tag, center, size):
    SERVICE["solids"].append([point32(frame(center)), size, frame.yaw, "18_snowcell."+tag])

def site(tag, p, title, reach):
    SERVICE["spots"].append({"kind":tag,"id":"18_snowcell."+tag,"p":point32(p),
                              "name":title,"reach":reach})

def lamp(m,p,s=1.,height=.50,color="ffaf4f"):
    """八棱骨灯，收腰灯纸、两道金箍与灯穗。"""
    f=Frame(p)
    m.rod(CORD,f(0,height,0),f(0,.32*s,0),.014*s,n=5)
    m.lathe(LAMP,p,[(h*s,r*s,mat,color if mat==LAMP else PALETTE[mat])
              for h,r,mat in [(-.31,.10,CEDAR),(-.26,.14,BRONZE),(-.22,.17,INK),
              (-.16,.22,LAMP),(.13,.22,LAMP),(.24,.16,LAMP),(.26,.165,BRONZE),(.32,.085,CEDAR)]],n=10)
    for k in range(0,10,2):
        u=unit(k*PI2/10)
        m.tube(COPPER,[shift(along(p,u,r*s),y=t*s) for t,r in
                       [(-.23,.163),(-.158,.221),(.13,.221),(.24,.16)]],.008*s,n=4)
    m.rod(CLOTH,f(0,-.3*s,0),f(.025*s,-.53*s,0),.016*s,.047*s,n=7)

def soup_stove(m,p):
    f=Frame(p)
    m.lathe(INK,p,[(0,.61),(.12,.68,SLATE),(.21,.66,SLATE),(.26,.57,COPPER),
          (.6,.53,COPPER),(.65,.55,BRONZE),(.69,.49,EMBER)],n=18)
    for i in range(14):
        t=i*PI2/14
        a=along(p,unit(t),.535)
        m.rod(INK,shift(a,y=.59),shift(a,y=.89),.033,n=6)
        if i%2:
            m.lathe(FIRE,shift(along(p,unit(t),.38),y=.58),
                    [(0,.13),(.22,.11),(.4+.06*cos(i),.014)],n=7)
    m.lathe(COPPER,f(0,.78,0),[(0,.36),(.075,.51),(.19,.59),(.38,.62),(.405,.66,BRONZE),
          (.44,.64,BRONZE),(.432,.59,INK),(.381,.568,INK),(.38,.56,GLAZE,"f6be68")],n=20)
    for side in (-1,1):
        m.tube(BRONZE,[f(.56*side,1.15,-.13),f(.76*side,1.2,-.12),
                    f(.76*side,1.21,.12),f(.56*side,1.15,.13)],.025)
    for i in range(8):
        m.orb(MILK,f(.38*cos(2.5*i),1.16,.35*sin(i*2.5)),(.069,.024,.044),
              c=["ec9a48","fbdd97","9ba457"][i%3],n=7,h=3)
    m.rod(CEDAR,f(.17,1.16,-.24),f(.41,1.7,-.44),.021,n=7)
    m.orb(CEDAR,f(.16,1.17,-.24),(.103,.03,.083),n=8,h=4)

def jar(m,p,r=1.,ink="bddbd7",cap="aa3d28"):
    f=Frame(p)
    profile=[(0,.135,GLAZE),(.025,.15,INK),(.065,.16,GLAZE),(.17,.205,GLAZE),
            (.26,.199,GLAZE),(.28,.197,TILE),(.32,.188,GLAZE),(.39,.115,GLAZE),
            (.44,.095,GLAZE),(.455,.115,BRONZE),(.47,.124,CLOTH),(.50,.085,CLOTH)]
    m.lathe(GLAZE,p,[(y*r,x*r,mat,ink if mat==GLAZE else cap if mat==CLOTH else PALETTE[mat])
                      for y,x,mat in profile],n=12)
    m.tube(CORD,[f(.129*cos(pi*i/8)*r,(.46+.144*sin(pi*i/8))*r,0) for i in range(9)],
           .011*r,n=5)

def bowl(m,p,s=1.,full=False,base="fff1ca",spoon=False):
    f=Frame(p)
    profile=[(0,.082,TILE),(.031,.082,TILE),(.06,.159,GLAZE),(.126,.219,GLAZE),
            (.148,.227,TILE),(.164,.226,BRONZE),(.167,.207,GLAZE),(.09,.168,GLAZE),
            (.06,.111,GLAZE)]
    m.lathe(GLAZE,p,[(y*s,r*s,mat,base if mat==GLAZE else PALETTE[mat]) for y,r,mat in profile],n=16)
    if full:
        m.lathe(MILK,f(0,.116*s,0),[(0,.186*s),(.06*s,.201*s),(.106*s,.136*s)],n=16)
        # 一条逐圈上扬并收尖的甜酪花，碗口与旋纹之间留可读的釉边。
        coil=[]; radii=[]
        for i in range(58):
            t=i/57
            ang=t*PI2*2.66
            rad=.123*(1.-t)**.72
            coil.append(f(rad*cos(ang)*s,(.19+.117*t+.073*t**6)*s,rad*sin(ang)*s))
            radii.append((.06*(1.-t**3)+.004)*s)
        m.tube(MILK,coil,radii,n=7)
        for k in range(3):
            m.orb(CLOTH,f((.045+.028*k)*s,(.255-.011*k)*s,.072*s),(.023*s,.022*s,.023*s),
                  ["bb3c26","e69f3c","972e28"][k],n=7,h=4)
        m.orb(CLOTH,f(-.07*s,.284*s,.02*s),(.079*s,.014*s,.031*s),"609260",n=8,h=3,angle=.62)
    if spoon:
        m.rod(BRONZE,f(-.115*s,.144*s,-.053*s),f(-.32*s,.345*s,-.072*s),.014*s,n=6)
        m.orb(CEDAR,f(-.324*s,.345*s,-.072*s),(.025*s,.025*s,.025*s),n=6,h=3)

def table(m,x,z,w,d,top):
    for dx in (-1,1):
        for dz in (-1,1):
            p=(x+dx*(w/2-.13),0,z+dz*(d/2-.13))
            m.lathe(CEDAR,p,[(0,.082),(.12,.086,INK),(.16,.075,BRONZE),
                           (top-.19,.052),(top-.10,.092)],n=7)
        m.box(CEDAR,(x+dx*(w/2-.13),top-.19,z),(.10,.18,d-.12))
    for i in range(3):
        m.box(CEDAR,(x+(i-1)*w/3,top-.066,z),(w/3-.006,.132,d),
              c=["794130","a25f39","9a5432"][i],bevel=.024)

def roof(m,r,depth,rise,eave,cold=False):
    """脊线两端微翘，檐上积雪按距屋角的距离渐薄。"""
    def pt(side,u,v,offset=0):
        return (side*u*r,eave+rise*(1.-u)**1.56+.40*(abs(v)**3.1)*(.34+u*.83)+offset,v*depth)
    for side in (-1,1):
        for j in range(12):
            v0=j/6-1; v1=(j+1)/6-1
            for i in range(5):
                u0=i/5; u1=(i+1)/5
                patch=[(u0,v0),(u1,v0),(u1,v1),(u0,v1)]
                m.face(ICE2 if cold else TILE,[pt(side,u,v) for u,v in patch],expect=UP,
                       c=None if cold else ["2c586b","32657a","42798a"][j%3])
                m.face(CEDAR,[pt(side,u,v,-.16) for u,v in patch],expect=DOWN,c="633428")
                if i==4:
                    m.quad(CEDAR,pt(side,1,v0),pt(side,1,v1),pt(side,1,v1,-.16),pt(side,1,v0,-.16),
                           expect=mul(X,side))
            m.beam(BRONZE,pt(side,1,v0,-.09),pt(side,1,v1,-.09),.095,.08)
            if j%2==0:
                m.tube(CEDAR,[pt(side,i/5,v0,-.23) for i in range(6)],.102,c="703e31",n=6)
            m.tube(FROST if cold else TILE,[pt(side,i/5,v0,.012) for i in range(6)],.072,n=6)
            if cold or j%5 in (0,1):
                a=pt(side,.94,v0,.085); b=pt(side,.94,v1,.085)
                m.rod(SNOW,a,b,.136,.138,n=8)
        for sign in (-1,1):
            strip=[pt(side,i/10,sign,-.057) for i in range(11)]
            m.tube(CEDAR,strip,.165,c="944a32" if not cold else "36546b",n=7)
            m.tube(BRONZE,[shift(t,y=.111,z=.127*sign) for t in strip],.034,n=6)
            for i in range(8):
                a=pt(side,i/8,sign*.86,-.13); b=pt(side,(i+1)/8,sign*.86,-.13)
                m.quad(INK if cold else CEDAR,a,b,(b[0],eave-.32,b[2]),(a[0],eave-.32,a[2]),
                       c="345772" if cold else "723f35",expect=mul(Z,sign))
    m.tube(TILE,[(0,eave+rise+.126*abs(i/5)**3,i*depth/5) for i in range(-5,6)],.168,n=9)
    for k in (-1,1):
        m.tube(BRONZE,[(0,eave+rise+.12,k*depth),(0,eave+rise+.19,k*(depth+.22)),
                      (0,eave+rise+.52,k*(depth+.42)),(0,eave+rise+.80,k*(depth+.31))],
               [.134,.121,.083,.016],n=7)

def build_hall():
    m=Mesh(); extra=Mesh(); f=H
    for side in (-1,1):
        x=6.45*side
        for j in range(4):
            z=-4.68+3.12*j
            m.box(CEDAR,(x,.61,z),(.26,1.22,3.12),c="713b2e")
            m.box(WINDOW,(x,2.03,z),(.13,1.62,3.12),c="e99852" if j!=2 else "ffbd70")
            m.box(INK,(x,3.49,z),(.29,1.32,3.12),c="653c37")
            for k in (-1,0,1):
                m.box(CEDAR,(x,2.03,z+.78*k),(.24,1.63,.066),c="673529")
                m.box(CEDAR,(x,2.03+k*.68,z),(.22,.069,3.11),c="7e422d")
            for k in (-1,1):
                extra.beam(CEDAR,(x-side*.126,1.36,z),(x-side*.126,2.03,z+k*.78),.049)
                extra.beam(CEDAR,(x-side*.126,2.70,z),(x-side*.126,2.03,z+k*.78),.049)
        solid(f,"wall.side"+str(side),(x,2.,0),(.43,4.,12.82))
        for j in range(5):
            z=-6.24+j*3.12
            m.lathe(CEDAR,(x,0,z),[(0,.256),(.29,.25,SLATE),(.36,.221,BRONZE),(.43,.20,CEDAR),
                    (3.54,.17),(3.61,.224,BRONZE),(4.16,.23)],n=10)
        z=6.24*side
        for k in (-1,1):
            m.box(CEDAR,(4.65*k,1.94,z),(3.58,3.88,.22),"783a2b")
            solid(f,"windbreak"+str(side)+str(k),(4.65*k,1.94,z),(3.70,3.88,.43))
            for j in range(6):
                m.box(CEDAR,((3.12+.60*j)*k,1.93,z),(.53,3.85,.256),
                      c=["924f35","87432e","8c5136"][j%3])
            m.lathe(CEDAR,(k*2.88,0,z),[(0,.246),(.25,.24,SLATE),(.32,.187,BRONZE),
                    (3.49,.16),(3.54,.21,BRONZE),(4.14,.22)],n=10)
            m.beam(CEDAR,(k*2.9,2.82,z),(k*1.76,3.9,z),.183,.19)
            m.beam(BRONZE,(k*2.9,3.02,z-.12),(k*1.89,3.97,z-.12),.05,.047)
            lamp(m,(k*2.36,2.73,z+side*.48),1.17,.99)
            # 出门处的拼色门帘及穗边，通行净高在 3.05 米以上。
            for idx in range(3):
                x0=(.042+idx*.84)*k
                x1=x0+.81*k
                bottom=3.09+.075*cos(idx*2.)
                z0=z+side*.1
                m.quad(CLOTH,(x0,3.84,z0),(x1,3.84,z0),(x1,bottom,z0+.05),
                       (x0,bottom-.062,z0+.1),c="aa3927" if idx<2 else "9c3d28")
                extra.beam(BRONZE,(x0,bottom+.09,z0+.104),(x1,bottom+.14,z0+.063),.031)
                for t in (.25,.73):
                    extra.rod(CORD,(x0+.81*k*t,bottom,z0+.06),(x0+.81*k*t,bottom-.11,z0+.06),.017,n=5)
        m.box(CEDAR,(0,3.92,z),(13.28,.36,.42),"8b4934")
        m.box(BRONZE,(0,3.746,z),(13.28,.05,.44))
        solid(f,"lintel"+str(side),(0,3.86,z),(13.3,.45,.42))
    for z in (-3.12,0,3.12):
        m.beam(CEDAR,(-6.4,3.95,z),(6.4,3.95,z),.26,.315,c="744033")
    roof(m,7.4,7.32,2.56,4.14)
    solid(f,"roof",(0,5.3,0),(13.,2.1,13.))
    # 台板上的铜箍搅乳桶与盛碗位。
    table(m,-5.265,-1.20,1.48,3.66,.88)
    solid(f,"bench",(-5.265,.44,-1.20),(1.48,.88,3.66))
    m.lathe(CEDAR,(-5.36,.88,-2.34),[(0,.305),(.034,.318,INK),(.134,.355),
        (.18,.36,BRONZE),(.39,.353),(.423,.38,BRONZE),(.448,.37),(.45,.315),
        (.359,.315,TILE),(.36,.302,MILK)],n=16)
    m.rod(CEDAR,(-5.36,1.26,-2.34),(-5.23,1.87,-2.27),.037,n=8)
    for i in range(2):
        p=(-5.13,.88,-1.37+i*.8)
        m.lathe(CLOTH,p,[(0,.332),(.013,.338),(.02,.310,BRONZE),(.026,.275,CLOTH)],n=16)
    for i in range(3):
        jar(extra,(-5.71,.88,-1.43+i*.68),.81,"e7dbb7" if i==1 else "acc8c8")
    site("serve",H(-4.64,0,-1.52),"搅出两碗雪酪",2.85)
    soup_stove(m,(5.27,0,-1.12))
    solid(f,"stove",(5.27,.61,-1.12),(1.47,1.22,1.45))
    site("soup",H(4.92,0,-1.12),"喝一口热汤",2.63)
    table(m,5.,2.61,1.27,2.88,.79)
    solid(f,"tea",(5.,.395,2.61),(1.27,.79,2.88))
    for k in range(4):
        bowl(extra,(4.91,.79,1.62+k*.6),.88,spoon=k==1)
    # 搁置的送乳签、炭筐与交付后才会放下的雪酪。
    for i in range(8):
        z=2.16+i*.29
        extra.rod(CEDAR,(-5.64,.14,z),(-4.45,.14,z),.14,.13,n=8,c="704132")
        if i<7:
            extra.rod(CEDAR,(-5.68,.37,z+.15),(-4.42,.37,z+.15),.14,n=8)
    solid(f,"wood",(-5.06,.255,3.18),(1.28,.51,2.35))
    m.box(CEDAR,(-5.06,.578,3.18),(1.35,.15,2.49),c="774631",bevel=.034)
    for k in (-1,1):
        m.beam(CEDAR,(-5.08,.65,3.18+k*1.1),(-5.08,1.29,3.18+k*1.1),.097,.097)
    site("return",H(0,0,8),"保存并结束此行",2.4)
    SERVICE["items"].update({"sled":H(1.05,0,-8.65),"served":H(-5.13,.906,-1.37),
               "steam":H(5.27,1.16,-1.12),"return":H(0,0,8)})
    SERVICE["lights"] += [[H(4.33,1.85,-1.12),"ff8a37",3.0,7.2],
                           [H(-3.93,2.54,-1.43),"ffc575",2.15,6.4],
                           [H(1.67,2.51,-6.45),"ffab49",2.77,7.8],
                           [H(-1.35,2.12,6.76),"ff953e",1.95,7.6]]
    piece("hearth",m,H.p)
    piece("maker",extra,H.p,"fine")
    served=Mesh()
    bowl(served,O,1.1,True,"ffefc8",True)
    bowl(served,(0,0,.8),1.07,True,"96cdd0",True)
    piece("sherbet",served)

def build_sled():
    m=Mesh()
    for side in (-1,1):
        x=.41*side
        curve=[(x,.049,.72),(x,.045,.42),(x,.045,-.54),(x,.071,-.756),
               (x,.144,-.927),(x,.263,-1.004),(x,.369,-.99),(x,.46,-.875)]
        m.tube(BRONZE,curve,.045,n=8)
        m.tube(CEDAR,[shift(p,y=.047) for p in curve],.062,c="763c2b",n=8)
        for z in (-.49,.5):
            m.beam(CEDAR,(x,.103,z),(x,.254,z),.125,.132)
            m.box(COPPER,(x,.178,z),(.142,.05,.158))
        m.tube(CEDAR,[(x,.237,.5),(x,.376,.81),(x,.78,.973),(x,1.035,1.08)],.041,n=8)
        for idx in range(3):
            m.rod(CORD,(x,.781+.088*idx,.973+.037*idx),(x,.818+.088*idx,.99+.037*idx),.047,n=7)
    m.rod(CEDAR,(-.52,1.035,1.08),(.52,1.035,1.08),.052,n=9)
    for side in (-1,1):
        m.rod(CORD,(side*.162,1.035,1.08),(side*.45,1.035,1.08),.057,n=9)
        m.rod(CEDAR,(-.53,.251,side*.49),(.53,.251,side*.49),.065,n=8)
    for i in range(-2,3):
        m.box(CEDAR,(i*.184,.33,-.028),(.178,.083,1.39),"9b5232",bevel=.018)
    # 双壁保冷箱和冰胆，盖板、锁带和装乳瓶各自有独立原点。
    m.box(INK,(0,.401,-.092),(.91,.071,1.03),bevel=.024)
    for k in (-1,1):
        for i in range(3):
            m.box(TILE,(k*.413,.509+i*.13,-.092),(.073,.128,1.014),
                  c=["295675","407990","327087"][i])
            m.box(TILE,(0,.509+i*.13,-.092+k*.473),(.797,.128,.076),c="2e6173")
        m.box(BRONZE,(0,.835,-.092+k*.48),(.864,.06,.082))
        m.box(BRONZE,(k*.414,.835,-.092),(.085,.059,1.01))
        for s in (-1,1):
            m.box(COPPER,(k*.419,.65,-.092+s*.479),(.082,.435,.092),bevel=.016)
    m.box(FROST,(0,.532,-.092),(.749,.202,.841),bevel=.047)
    m.box(BRONZE,(0,.74,.431),(.145,.145,.031),bevel=.013)
    m.lathe(BRONZE,(.398,.811,.831),[(0,.089),(.057,.081),(.103,.058),(.123,.037)],n=9)
    m.rod(CORD,(.409,.815,.972),(.4,.939,.835),.014,n=5)
    piece("sled",m)
    lid=Mesh()
    lid.box(TILE,(0,.038,.508),(.968,.09,1.055),"397384",bevel=.035)
    for k in (-1,1):
        lid.box(CORD,(.302*k,.089,.507),(.071,.023,1.047))
        lid.box(BRONZE,(.302*k,.042,1.032),(.081,.105,.033))
    lid.box(BRONZE,(0,-.001,1.043),(.137,.15,.035),bevel=.007)
    lid.tube(CEDAR,[(-.164,.086,.537),(-.164,.162,.546),(-.13,.19,.546),
              (.13,.19,.546),(.164,.162,.546),(.164,.086,.537)],.024,n=8)
    piece("lid",lid)
    milk=Mesh()
    for k in (-1,1):
        jar(milk,(0,0,k*.205),.87,"e0f4e5","c0442c")
    piece("cargo",milk)
    seal=Mesh()
    for k in (-1,1):
        seal.tube(CLOTH,[(0,.0,0),(.114*k,.061,0),(.176*k,.014,.017),
                  (.108*k,-.023,.034),(0,0,.022),(.084*k,-.166,.061),
                  (.131*k,-.266,.027)],[.023,.023,.021,.022,.022,.026,.034],n=6,c="de502b")
    seal.orb(BRONZE,(0,0,.04),(.057,.053,.024),n=8,h=4)
    piece("seal",seal)

def build_cellar():
    m=Mesh(); extra=Mesh()
    for k in (-1,1):
        for i in range(3):
            x=5.18*k; z=-4.7+3.95*i
            m.box(ICE3,(x,1.99,z),(1.17,3.98,3.96),bevel=.237)
            m.box(ICE2,(x,1.27,z),(1.31,.23,3.97),bevel=.05)
            m.box(ICE1,(x,3.34,z),(1.29,.13,3.96))
            m.lathe(CEDAR,(4.48*k,0,z-1.65),[(0,.241),(.25,.24,BASALT),(.31,.18,BRONZE),
                       (3.98,.137),(4.07,.241,BRONZE)],n=8)
        solid(D,"icewall"+str(k),(k*5.11,2.,-.75),(1.63,4.,11.88))
        x=4.55*k
        m.lathe(ICE2,(x,0,5.08),[(0,.78),(.59,.68,ICE3),(2.4,.493), (3.57,.51,ICE1),(4.36,.81)],n=9)
        solid(D,"icejamb"+str(k),(x,2.17,5.08),(1.48,4.34,1.48))
        lamp(m,(k*3.29,2.85,5.12),1.19,1.37,"ff9b46")
    m.box(ICE3,(0,2.,-6.35),(10.58,4.2,1.12),bevel=.24)
    solid(D,"rear",(0,2.,-6.35),(10.58,4.2,1.12))
    m.beam(CEDAR,(-5.42,4.11,5.08),(5.42,4.11,5.08),.42,.42)
    roof(m,6.23,7.10,2.92,4.31,True)
    solid(D,"coldroof",(0,5.53,-.4),(11.96,2.82,12.37))
    for j in range(27):
        x=-5.5+j*.422
        y=4.48+2.89*pow(1.-abs(x)/6.24,1.56)
        extra.rod(ICE1,(x,y,7.15),(x+.032,y-R.uniform(.26,1.31),7.16),R.uniform(.048,.171),.006,n=6)
    table(m,0,-5.16,5.62,1.25,.875)
    solid(D,"well",(0,.61,-5.18),(5.62,1.22,1.27))
    m.lathe(ICE2,(0,.875,-5.16),[(0,.45),(.126,.51),(.284,.49,ICE1),(.298,.418,FROST),
            (.178,.39,ICE3),(.176,.38,MILK)],n=16)
    for k in (-1,1):
        for j in range(3):
            jar(m,((.95+.658*j)*k,.875,-5.146),1.24 if j==0 else .92,
                "c5e8e4" if j!=2 else "84acb9")
        extra.beam(CEDAR,(k*2.71,.88,-5.58),(k*2.71,3.35,-5.58),.102,.117)
    extra.beam(CEDAR,(-2.84,3.26,-5.58),(2.84,3.26,-5.58),.111,.134)
    for i in range(-3,4):
        lamp(extra,(i*.71,2.66+.16*cos(i),-5.38),.74,.59-.16*cos(i),
             "d6fbfc" if i%2 else "ffe0a4")
    site("fill",D(0,0,-4.64),"接取冰乳",3.1)
    SERVICE["lights"] += [[D(.16,2.4,-3.91),"92eeff",3.09,7.96],
                          [D(-2.99,2.5,5.01),"ffae55",2.0,6.8]]
    piece("cellar",m,D.p)
    piece("icicles",extra,D.p,"fine")

def build_waymarks():
    marker=Mesh()
    marker.lathe(CEDAR,O,[(0,.26),(.18,.27,SLATE),(.3,.17,COPPER),(.39,.116),
                    (2.31,.087),(2.42,.103,BRONZE),(2.51,.066)],n=8)
    marker.tube(CEDAR,[(0,1.88,0),(.23,2.12,0),(.36,2.26,0),(.54,2.29,0),(.79,2.22,0)],.041,n=6)
    lamp(marker,(.607,1.72,0),.81,.572)
    marker.box(CLOTH,(.006,1.15,0),(.218,.64,.214),"bc422d",bevel=.038)
    piece("route_lamp",marker)
    gate=Mesh()
    for k in (-1,1):
        gate.lathe(CEDAR,(k*5.57,0,0),[(0,.32),(.26,.31,BASALT),(.39,.21,BRONZE),
                   (2.74,.139),(2.84,.20,BRONZE)],n=9)
        lamp(gate,(k*5.57,3.14,0),1.02,.34)
    for j in (0,1):
        gate.tube(CORD,[(x*5.57/12,1.07+j*.62-.49*(1-(x/12)**2),0.) for x in range(-12,13)],.031,n=6)
    for i in range(-3,4):
        x=i*1.37;y=1.69-.49*(1-(x/5.57)**2)
        gate.quad(CLOTH,(x-.28,y,.04),(x+.28,y,.04),(x+.23,y-.38,.08),(x-.28,y-.47,.07))
        gate.beam(BRONZE,(x-.275,y-.393,.077),(x+.23,y-.307,.084),.037,.022)
    piece("rope",gate)
    marks=[]
    for route in CHART["routes"]:
        if route["key"] not in ("BC","CD","BR","RL","LD","BF","FT","TD"): continue
        pts=route["p"]
        for i in range(2,len(pts)-2,6 if route["key"] in ("BC","CD") else 9):
            v=turn(norm(xz(sub(pts[i+1],pts[i-1]))))
            for k in (-1,1):
                if route["key"] not in ("BC","CD") and k==1: continue
                p=along(pts[i],v,k*3.4)
                facing=yawof(mul(v,-k))-pi/2
                marks.append([point32(p),facing])
                solid(Frame(p),"post"+str(len(marks)),(0,1.25,0),(.42,2.5,.42))
    for k in (-1,1):
        p=H(k*2.85,0,8.)
        marks.append([p,0 if k<0 else pi])
        solid(Frame(p),"return"+str(k),(0,1.25,0),(.42,2.5,.42))
    SERVICE["lamps"]=marks

def build_arch():
    # 从暖房门洞看见的天然冰窗。中空拱圈位于通道上方，桥下确有净空。
    m=Mesh(); p=(0,-220,-4188)
    rings=[]
    for j in range(33):
        t=pi*j/32
        mid=(1.7+59*cos(t)+2.8*sin(t*4.),-6.+53*sin(t),5.7+8.*cos(t*2.0))
        w=8.8+3.*cos(2*t)+2.36*sin(5*t)
        ring=[]
        for k in range(12):
            a=PI2*k/12
            sz=w*R.uniform(.83,1.21)
            ring.append(shift(mid,sz*cos(a)*cos(t),sz*cos(a)*sin(t),sz*sin(a)*.9))
        if rings:
            prior,r0=rings[-1]
            for k in range(12):
                mat=[ICE2,ICE1,ICE2,ICE2,ICE3,ICE3,ICE2,ICE3,ICE3,ICE3,ICE2,ICE1][k]
                m.quad(mat,prior[k-1],prior[k],ring[k],ring[k-1],expect=sub(prior[k],r0),
                       shade=.78+.18*sin(j*.73+k*.4))
                if k==6 and 8<j<25 and j%3!=1:
                    a=ring[k]
                    m.rod(ICE1,a,shift(a,y=-R.uniform(1.3,6.4)),R.uniform(.48,1.38),.063,n=6)
        rings.append((ring,mid))
    # 根部止于东、西台地外侧。冰下通道方向留出完整剖面。
    for side in (-1,1):
        center=(side*59+1.7,-43,13.7)
        m.lathe(ICE3,center,[(-45,20),(-17,16,BASALT),(-11,13),(10,11,ICE2),
                      (25,9.4),(34,8.83,ICE1),(39,6.1)],n=10,scale=(1.,.58))
    # 避开支路、冷窖与主梁，形成顺岩层的三段蓝白断面。
    for k in (-1,1):
        for j,z in enumerate([187,145,105,-112,-152,-192,-232,-272,-312,-352]):
            x=k*(216+24*sin(j*1.3))
            y=R.uniform(21,80)
            m.lathe(BASALT,(x,0,z),[(-157,56),(-72,34),(-27,31,ICE3),
                (-11,33,ICE2),(-8,33.2,ICE1),(4,28,ICE2),(y*.63,34,ICE3),
                (y,38,BASALT)],n=8,scale=(1.,1.24),angle=.23*j)
    piece("blue_arch",m,p,"rock")

def main():
    build_hall()
    build_sled()
    build_cellar()
    build_waymarks()
    build_arch()
    save_json(ART/"18_service.json",SERVICE)
    for entry in SERVICE["parts"]:
        print(entry["name"],entry["tri"],"三角形",entry["bytes"],"字节")
    print(len(SERVICE["solids"]),"个实体边界",len(SERVICE["spots"]),"个固定操作点")
    print(sum(x["bytes"] for x in SERVICE["parts"]),"字节追加网格")

if __name__=="__main__":
    main()
