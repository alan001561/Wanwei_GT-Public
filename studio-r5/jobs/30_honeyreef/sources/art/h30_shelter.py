"""糖坊一带的建筑构件与生活物证，榫口和门槛以行走地坪为基准。"""
from h30_craft import *

def lantern(m,c,size=1.):
    r=.207*size
    m.lathe(c,[(t*r,u*r) for t,u in [(-1.76,.37),(-1.44,.74),(-.44,1.02),(.46,1.02),(1.38,.76),(1.59,.42)]],lambda u,v:tint(0xf58525,0xffe294,sin(v*pi)),LIGHT,9)
    for d in (-1,1):
        m.lathe(add(c,(0,d*r*1.52,0)),[(-.17*r,.67*r),(.07*r,.80*r),(.24*r,.51*r)],COPPER,BRASS,9)
    for j in range(6):
        m.stem([add(c,polar(tau*j/6,r*w,r*y)) for w,y in ((.68,-1.52),(1.05,-.47),(1.05,.47),(.68,1.52))],r*.045,CEDAR,WOOD,4,False)
    m.stem([add(c,(0,-r*1.64,0)),add(c,(0,-r*2.61,0))],[r*.135,r*.23],0xc04b2e,FABRIC,6)

def post(m,x,z,h=4.18,r=.21):
    m.lathe((x,0,z),[(0,r*1.58),(.13,r*1.64),(.19,r*1.4),(.34,r*1.29),(.39,r*1.39)],0x526160,STONE,8,hard=True)
    m.lathe((x,0,z),[(.34,r*1.08),(.48,r),(.59,r*.95),(h-.44,r*.85),(h-.28,r*1.04),(h,r*1.22)],CEDAR,WOOD,10)
    for t in (.46,.591,h-.425,h-.301):
        m.lathe((x,t,z),[(-.035,r*1.081),(.038,r*1.091)],COPPER,BRASS,10,caps=False)

def structure(lib):
    m=Surface("hall","穿堂框架 · 双向门洞与透气格扇")
    for s in (-1,1):
        for z in (-4.,0,4.):
            post(m,5.25*s,z)
            m.timber((5.25*s,4.,z-1.011),(5.25*s,4.,z+1.011),.288,.257,OLD)
        for z in (-4.,4.):
            post(m,2.04*s,z)
            for y in (.37,2.95,3.43):
                m.timber((2.04*s,y,z),(5.25*s,y,z),.18,.24,TEAK)
            m.timber((2.23*s,1.654,z),(5.219*s,1.654,z),.107,2.48,0xe5b975,CLAY)
            for k in range(5):
                m.timber((s*(2.42+k*.612),.41,z+.073),(s*(2.42+k*.612),2.976,z+.073),.068,.062,CEDAR)
            for d in (-1,1):
                m.stem([(2.04*s,3.09,z),(2.24*s,3.493,z+.39*d),(2.04*s,4.01,z+1.24*d)],[.112,.138,.113],TEAK,WOOD,6,hard=True)
        for z in (-1.999,1.999):
            x=5.25*s
            m.timber((x,.615,z-2),(x,.615,z+2),.207,1.23,0xa66c45)
            for y in (1.281,3.049,3.711):
                m.timber((x,y,z-2),(x,y,z+2),.224,.166,OLD)
            for j in range(-4,5):
                m.timber((x,1.25,z+j*.392),(x,3.066,z+j*.392),.064,.074,TEAK)
            for y in (1.66,2.627):
                m.timber((x,y,z-2),(x,y,z+2),.067,.056,EDGE)
            for j in range(-1,2):
                m.ring((x+s*.064,2.149,z+1.179*j),.433,.041,COPPER,BRASS,6,X,4)
        m.timber((-6.,3.924,4.*s),(6.,3.924,4.*s),.348,.44,OLD)
        m.timber((-6.14,3.761,4.*s+.17),(6.14,3.761,4.*s+.17),.077,.084,EDGE)
        m.timber((-2.1,3.41,4.*s),(2.1,3.41,4.*s),.303,.208,CEDAR)
        for j in range(-4,5):
            m.stem([(j*1.245,3.947,s*5.42),(j*1.245,4.39,s*2.71),(j*1.245,6.038,0)],.106,TEAK,WOOD,6)
    for x in (-4.8,0,4.8):
        m.timber((x,3.95,-4.33),(x,3.95,4.33),.242,.285,CEDAR)
        m.timber((x,3.94,0),(x,6.04,0),.19,.167,TEAK)
    lib.store(m)
    for i,(color,band) in enumerate(((0x235558,0xe87736),(0x564945,0x379187),(0x478276,0xe9a035),(0x35596a,0xd45637),(0x347275,0xe3c68a),(0x994435,0x47a890))):
        m=Surface(f"roof{i}",["檐灶烟囱","人字修箱棚","种室花脊","候时重檐","引水瓦沟","糖行锦幡"][i])
        ridge=[2.25,1.63,2.02,2.83,1.91,2.38][i]
        def roofpt(u,v,sign,y=0):
            x=u*(6.4-.62*v)
            h=4.05+ridge*(v**1.92)+(.69+.15*(i%2))*abs(u)**4*(1-v*.74)+y
            return (x,h,(1-v)*5.58*sign)
        for sign in (-1,1):
            rows=[[roofpt(k/12,j/9,sign) for k in range(-12,13)] for j in range(10)]
            m.grid(rows,lambda u,v:scale(color,1+.16*v+.09*sin(32*u)),GLAZE,flip=sign<0)
            for k in range(-12,13):
                path=[roofpt(k/12,j/9,sign,.032) for j in range(10)]
                m.stem(path,.068 if abs(k)<12 else .146,scale(color,1.31) if abs(k)<12 else EDGE,GLAZE,6,False)
            for j in range(8):
                path=[roofpt(k/12,j/8,sign,.024) for k in range(-12,13)]
                m.stem(path,.03 if j else .122,scale(color,1.22) if j else EDGE,GLAZE,5,False)
            for k in (-1,1):
                m.grid([[roofpt(k,j/9,sign,-.03) for j in range(10)],[(k*(6.4-.62*j/9),4.014,(1-j/9)*5.58*sign) for j in range(10)]],0x9d5838,WOOD,flip=sign*k<0)
                if sign==1:
                    lantern(m,(k*1.826,3.02,4.45),.94)
                    m.stem([(k*1.826,3.323,4.45),(k*1.826,4.,4.45)],.016,OLD,WOOD,5)
                    for j in range(3):
                        x=k*(3.1+.59*j)
                        rows=[[(x+t*.53,3.68-jj*(.345+.039*j)+(.108*cos(t*6) if jj==4 else 0.),4.242+.045*sin(t*10+jj)+jj*.048) for t in (0,.25,.5,.75,1)] for jj in range(5)]
                        m.grid(rows,lambda u,v:tint(band,EDGE,.76 if v==1 else .09*sin(5*u)),FABRIC,flip=True,fx=lambda u,v:v*.93)
        y=4.05+ridge
        m.stem([(t,y+.13+.028*t*t*.55,0) for t in (-6.2,-5.9,-5.6,-3.,0,3.,5.6,5.9,6.2)],[.105,.157,.196,.215,.204,.215,.196,.157,.105],color,GLAZE,8)
        for sign in (-1,1):
            m.stem([(sign*x,y+dy,0) for x,dy in ((4.3,.19),(5.43,.29),(5.98,.55),(6.22,.958),(6.14,1.191))],[.146,.177,.195,.126,.039],EDGE,BRASS,8)
        if i==0:
            m.lathe((3.69,4.99,-1.018),[(0,.49),(2.27,.361),(2.31,.473),(2.58,.45),(2.601,.339)],0x9c6547,CLAY,8,hard=True,caps=False)
        if i==3:
            m.lathe((0,y-.077,0),[(0,1.463),(.954,1.422),(1.1,1.488)],CEDAR,WOOD,8,hard=True)
            m.lathe((0,y+.852,0),[(0,2.16),(.18,2.197),(.461,1.371),(1.004,.735),(1.895,.147)],color,GLAZE,8,hard=True)
            m.oval((0,y+2.92,0),(.224,.329,.224),EDGE,BRASS)
        lib.store(m)

def rack(m,w=1.26,h=.822):
    for x in (-1,1):
        for z in (-.317,.317):
            m.timber((x*(w/2-.142),0,z),(x*(w/2-.143),h-.021,z),.096,.09,OLD)
    for y in (.203,h-.048):
        m.timber((-w/2,y,0),(w/2,y,0),.784,.096,TEAK)
    m.timber((-w/2,h-.047,.382),(w/2,h-.047,.382),.034,.029,EDGE)

def stories(lib):
    m=Surface("honeycomb","缺角的巢脾模具")
    rack(m)
    for x in (-.472,.472): m.timber((x,.822,0),(x,1.605,0),.067,.09,CEDAR)
    for y in (.868,1.572): m.timber((-.54,y,0),(.54,y,0),.091,.074,EDGE)
    for k in range(-3,4):
        for j in range(-2,3):
            if k+j>=4: continue
            honeycell(m,(k*.108+.054*(j%2),1.21+j*.094,.033),.062,(k+j)%3,0xf5c75f)
    lib.store(m)
    m=Surface("braid","过桥用的三股背带")
    rack(m)
    for j in range(7):
        m.ring((-.14,.856+j*.043,0),.289-.008*j,.025,scale(EDGE,1-.06*(j%2)),FABRIC,21)
    for k in range(2):
        m.stem([(.11,.916+.033*k,.051),(.21,.882,.24),(.346,.875,.422),(.387,.654,.489),(.27+.03*k,.397,.525)],.018,TEAK,FABRIC,6)
    lib.store(m)
    m=Surface("measures","包铜口的三只量斗")
    rack(m)
    for j in range(3):
        p=((j-1)*.383,.822,.086*(j%2))
        r=.116+.03*j
        m.lathe(p,[(0,r*.71),(r*1.441,r),(r*1.52,r*.981),(r*1.49,r*.902),(r*.21,r*.64)],TEAK,WOOD,8)
        m.ring(add(p,(0,r*1.47,0)),r,.012,COPPER,BRASS,8)
        m.stem([add(p,(0,r,-r*.84)),add(p,(-.02,r*1.44,-r-.19))],.031,OLD,WOOD,6)
    lib.store(m)
    m=Surface("lantern","修补过的旧灯")
    m.lathe(O,[(0,.28),(.058,.316),(.109,.209),(.735,.117),(.822,.344)],0x60413a,STONE,9,hard=True)
    lantern(m,(0,1.233,0),1.22)
    m.stem([(-.211,1.27,.147),(-.072,1.29,.254),(-.053,1.241,.266),(.164,1.183,.186)],.026,0xf5b739,WAX,5)
    lib.store(m)
    m=Surface("ladle","试糖勺和护手的布条")
    rack(m)
    bowl(m,(-.29,.824,.032),.256,0xfcd688,True)
    m.stem([(-.266,.951,.002),(.413,1.127,-.162),(.494,1.13,-.176)],[.031,.035,.052],CEDAR,WOOD,9)
    for k in range(3):
        m.ring((.318+.046*k,1.1+.011*k,-.137-.012*k),.039,.017,0xad4229,FABRIC,9,norm((1,.22,-.2)))
    vessel(m,(.355,.822,.156),.112,.225,JADE)
    lib.store(m)
    m=Surface("ribbon","候花穗带")
    rack(m)
    m.stem([(0,.822,-.172),(0,1.978,-.172),(.123,2.041,-.172)],.048,TEAK,WOOD)
    m.timber((-.56,1.91,-.17),(.56,1.91,-.17),.072,.093,OLD)
    for k in range(4):
        x=.266*(k-1.5)
        y=1.46-.094*k
        c=[0xffb643,0x59ada0,0xd76033,0xe6d8bf][k]
        m.stem([(x,1.94,-.17),(x,y,-.071),(x-.041,y-.184,-.027)],[.02,.033,.079],c,FABRIC,6)
        m.ring((x,y,-.047),.067,.024,c,FABRIC,9,Z)
    lib.store(m)
    m=Surface("wheel","侧置提水轮和替换的新齿")
    for k in (-1,1):
        m.timber((k*.52,0,.13),(0,.908,.125),.127,.114,TEAK)
    m.stem([(0,.911,-.44),(0,.911,.414)],.092,OLD,WOOD)
    lib.store(m)
    m=Surface("rotor","水轮的轮叶")
    for z in (-.115,.115): m.ring((0,0,z),.662,.048,CEDAR,WOOD,23,Z,6)
    for k in range(12):
        a=k*pi/6
        p=(.79*cos(a),.79*sin(a),0)
        m.timber(O,p,.061,.069,TEAK,vec=Z)
        m.timber(mul(p,.78),p,.102,.319,MILK if k==0 else CEDAR,vec=Z)
    lib.store(m)
    m=Surface("basket","双格藤篮")
    m.lathe(O,[(0,.28),(.42,.397),(.51,.384),(.521,.36),(.064,.25)],CEDAR,WOOD,18,stretch=(1.38,1))
    for j in range(9):
        m.ring((0,.042+.052*j,0),min(.395,.304+.012*j),.019,EDGE,WOOD,19,U,5,1.38)
    m.stem([(x*.531,sin((x+1)*pi/2)*.47+.479,0) for x in (-1,-.93,-.61,-.28,.0,.28,.61,.93,1)],.035,TEAK,WOOD)
    bowl(m,(-.192,.237,0),.221,JADE)
    lib.store(m)
    m=Surface("chime","落蜡编钟")
    for x in (-.55,.55): post(m,x,0,2.29,.105)
    m.timber((-.783,2.213,0),(.783,2.213,0),.098,.149,TEAK)
    for j in range(4):
        p=((j-1.5)*.261,1.606-.11*j,0)
        m.stem([p,(p[0],2.24,0)],.016,TEAK,WOOD,5)
        m.lathe(p,[(-.12,.124),(0,.099),(.14,.083),(.193,.041)],HONEY,WAX,9)
        m.oval(add(p,(0,-.136,0)),(.036,.064,.036),0xfab843,LIGHT,6,4)
    lib.store(m)
    m=Surface("pages","夹在灯座内的花笺")
    rack(m)
    lantern(m,(-.278,1.201,0))
    for j in range(3):
        m.timber((.041,.839+j*.021,.051*j),(.458,.841+j*.021,.13-.04*j),.254,.019,MILK,FABRIC)
    m.lathe((.252,.893,.041),[(0,.071),(.024,.079),(.032,.064)],0xcc4931,WAX,8)
    lib.store(m)
    m=Surface("bell","四时钟 · 击音盘与吊梁")
    for x in (-1.012,1.012): post(m,x,0,2.93,.12)
    m.timber((-1.242,2.923,0),(1.242,2.923,0),.206,.234,TEAK)
    m.ring((0,2.563,0),.259,.06,EDGE,BRASS,14,Z)
    m.lathe(O,[(.745,.67),(.82,.728),(1.01,.589),(1.741,.544),(2.068,.471),(2.22,.323),(2.26,.18)],lambda u,v:tint(0x225c57,COPPER,.64*v),BRASS,18,caps=False)
    for y,r in ((.86,.695),(1.04,.59),(1.783,.548),(2.054,.481)): m.ring((0,y,0),r,.024,EDGE,BRASS)
    for k in range(10):
        a=k*tau/10
        m.ring(polar(a,.57,1.431),.149,.019,COPPER,BRASS,6,polar(a))
    m.stem([(0,1.95,0),(0,.51,0)],.073,OLD,WOOD)
    m.oval((0,.721,0),(.159,.17,.159),EDGE,BRASS,10,5)
    lib.store(m)

def make(lib):
    structure(lib)
    stories(lib)
