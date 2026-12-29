"""折檐、榫接柱与可穿行建筑。尺寸与通行剖面同源。"""
from hero44 import *
def post(g,x,z,h,r=.156,col=VERM):
    foot=(x,0,z)
    n=g.n(16,10,6)
    g.group('覆盆柱础')
    g.lathe(foot,[(0,r*1.57),(.058,r*1.63),(.091,r*1.51),(.125,r*1.32),(.2,r*1.26),(.231,r*1.4),(.27,r*1.37)],ASH,8)
    g.group('朱漆圆柱')
    g.rod((x,.263,z),(x,h,z),r*1.04,col,r*.94,n)
    if g.fine:
        for a in (.289,h-.31,h-.19):g.rod((x,a,z),(x,a+.033,z),r*1.087,BRONZE,n=n)
        for i,(a,b,c) in enumerate([(.38,.15,.4),(.77,.107,.246),(.292,.126,.69)]):
            g.box((x,h-.177+.125*i,z),(a,b,c),OAK if i!=1 else TEA,.012)
    if g.hi:
        for j in (-1,1):
            g.beam((x,h-.41,z+.132*j),(x,h+.024,z+.67*j),r*.65,.125,VERM,.007)
            g.beam((x+.132*j,h-.41,z),(x+.67*j,h+.024,z),r*.65,.125,VERM,.007)

def roof(g,cx,y,cz,rx,rz,h,rise=.46,hip=.28,col=TILE):
    # 连续曲面，角冲起翘。正脊与垂脊相交，瓦垄顺排水方向走。
    def at(u,t,s):
        a=abs(u)
        return (cx+rx*u*(1-hip*(1-t)), y+h*(1-t)**1.47+rise*a**4*(.18+.82*t*t),cz+rz*t*s)
    nx=g.n(22,12,6);ny=g.n(8,5,3)
    for s in (-1,1):
        g.group('举折瓦坡')
        grid=[[at(2*i/nx-1,j/ny,s) for i in range(nx+1)] for j in range(ny+1)]
        g.grid(grid,col,(2*rx,rz),s<0,shade=lambda a,b:.8+.17*b+.055*sin(75*a))
        g.group('檐口封板')
        lip=grid[-1]; bottom=[sub(a,(0,.19,0)) for a in lip]
        g.grid([lip,bottom],OAK,(2*rx,.19),s<0)
        g.cord(lip,.064,RIDGE,g.n(8,6,4))
        if g.fine:
            g.cord(bottom,.032,TEA,5)
            # 瓦垄与滴水端
            tiles=max(8,int(rx*(g.n(6.35,2.98,1))))
            g.group('筒瓦与莲纹滴水')
            for i in range(tiles+1):
                u=i/tiles*2-1
                path=[at(u,j/ny,s) for j in range(ny+1)]
                g.cord(path,.044,RIDGE,6 if g.hi else 4)
                if g.hi:
                    e=add(path[-1],(0,-.052,.045*s))
                    g.rod(e,add(e,(0,0,.055*s)),.064,TILE,n=9)
                    g.rod(add(e,(0,0,.053*s)),add(e,(0,0,.06*s)),.032,PATINA,n=8)
        # 内衬独立面、防止仰视露空，外侧山花三角封檐。
        g.group('檐下望板')
        shadow=[[sub(a,(0,.19,0)) for a in row] for row in grid]
        g.grid(shadow,WENGE,(2*rx,rz),s>0)
        for i in (0,-1):
            slant=[row[i] for row in grid]
            g.cord(slant,.123,RIDGE,g.n(10,7,4))
            g.grid([slant,[sub(v,(0,.19,0)) for v in slant]],OAK,(rz,.19))
            side=1 if i==-1 else -1
            g.grid([slant,[(cx+side*rx*.75,y-.095,cz+rz*j/ny*s*.77) for j in range(ny+1)]],WENGE,(rz,h))
            if g.fine:
                u=at(side,1,s)
                g.cord([u,add(u,(side*.188,.12,s*.12)),add(u,(side*.326,.31,s*.13)),add(u,(side*.339,.475,s*.1))],[.128,.098,.059,.011],PATINA)
                g.sphere(add(u,(side*.22,.214,s*.136)),.062,GOLD,n=8,bands=5)
    g.group('正脊与鱼尾')
    ridge=[at(2*i/nx-1,0,1) for i in range(nx+1)]
    g.cord(ridge,.161,RIDGE,g.n(12,8,5))
    for s in (-1,1):
        p=ridge[0 if s<0 else -1]
        g.cord([p,add(p,(s*.22,.082,0)),add(p,(s*.37,.27,0)),add(p,(s*.351,.5,0))],[.182,.15,.114,.036],TILE)
        if g.hi:g.torus(add(p,(s*.26,.22,0)),.143,.025,GOLD,tilt(pi*.5))

def wall(g,x,z,width,h=3.45,side=False,solid=True):
    A=turn(pi/2) if side else XYZ
    def band(y,d,w,m,b=.006):
        g.box((x,y,z),(width,d,w),m,b,A)
    g.group('勒脚与石灰抹面')
    band(.119,.238,.475,ASH)
    band(.328,.18,.4,STONE)
    band(h*.5+.2,h-.4,.29,PLASTER)
    if g.fine:
        band(.423,.058,.441,MILK)
        band(h-.094,.162,.348,OAK)
        if g.hi:
            for k in range(int(width/.71)):
                a=k*.716-width*.5+.4
                if a>width*.5-.06:continue
                for s in (-1,1):
                    g.box(place((x,.311,z),(a,0,s*.201),A),(.009,.166,.006),DARK,0,A)
    if solid:
        g.hull((x,h*.5,z),(width,h,.475),pi/2 if side else 0)

@model('44_hall','藕香穿堂','八园公用厅身，前后穿堂与左右落地长窗，瓦顶独立')
def hall(g):
    for s in (-1,1):
        wall(g,6*s,0,8,3.6,True)
        if s>0:
            wall(g,3.89*s,-4,4.26,3.6)
        else:
            wall(g,-5.424,-4,1.193,3.6)
            wall(g,-3.282,-4,2.838,.594)
            g.box((-3.282,.642,-4),(2.845,.096,.522),MILK,.012)
            g.box((-3.282,2.632,-4),(2.845,.251,.274),VERM,.016)
            for u in (-4.493,-2.093):
                g.box((u,1.613,-4),(.066,1.836,.072),TEA,.005)
            g.pin('屏后景',(-3.28,1.473,-4),mul(Z,-1))
        wall(g,5.43*s,4,1.14,3.6)
        for a in (-4,4):
            for k in (1.85,4.745):
                post(g,k*s,a,3.63,.108 if k<2 else .115)
                g.hull((k*s,1.77,a),(.257,3.54,.313))
        g.pin('窗枢'+str(s),(4.62*s,.024,4),Y)
        g.pin('窗内'+str(s),(3.31*s,1.5,2.35))
        g.pin('窗外'+str(s),(3.31*s,1.5,5.76),mul(Z,-1))
    g.group('隔扇亮子')
    for s in (-1,1):
        g.box((0,2.88,s*4),(12.49,.246,.272),OAK,.015)
        g.box((0,3.48,s*4),(12.58,.275,.308),VERM,.018)
        g.box((0,3.182,s*4),(12.07,.361,.128),WENGE)
        if g.fine:
            g.box((0,2.815,s*4.155),(11.92,.023,.014),GOLD)
            for k in range(-16,17):
                x=k*.358
                g.beam((x-.128,3.033,s*4.101),(x+.128,3.319,s*4.101),.041,.042,TEA)
                g.beam((x+.128,3.033,s*4.101),(x-.128,3.319,s*4.101),.041,.042,TEA)
        g.box((0,.012,s*4),(3.448,.024,.378),TEA,.008)
        if s>0:
            for k in (-1,1):g.box((3.32*k,.012,4),(2.62,.024,.269),ASH,.007)
    g.group('井字梁架')
    for k in (-4.73,-1.85,1.85,4.73):
        g.box((k,3.66,0),(.205,.244,9.104),OAK,.014)
        if g.hi:
            for j in (-1,1):
                g.box((k,3.69,j*4.562),(.173,.167,.06),BRONZE,.011)
    g.box((0,3.816,0),(12.36,.12,8.47),TEA)
    for c in (-1,1):
        g.pin('灯檐'+str(c),(c*1.872,3.414,4.56),mul(Y,-1))
    g.pin('正门',(0,0,4));g.pin('后扉',(0,0,-4),mul(Z,-1))
    g.pin('合屋面',(0,3.981,0),Y)

@model('44_roof','翘角歇山顶','穿堂屋顶，吻兽与瓦当近距可辨')
def narrow_roof(g):
    roof(g,0,0,0,7.184,5.417,2.284,.68,.29)
    g.pin('合梁',O,Y)
    g.pin('脊饰',(0,2.45,0),Y)

@model('44_walk','美人靠游廊','沿局部 Z 轴接续的半开坐廊，净宽三米六')
def walk(g):
    for x in (-2.07,2.07):
        for z in (-2.864,2.864):
            post(g,x,z,3.37,.119)
            g.hull((x,1.7,z),(.369,3.4,.369))
        g.box((x,3.365,0),(.219,.219,6.12),OAK,.014)
    g.group('凭栏短榻')
    g.box((-2.046,.487,0),(.575,.103,5.465),TEA,.018)
    g.box((-2.318,.933,0),(.102,.078,5.452),OAK,.019)
    for k in range(-3,4):
        z=k*.79
        g.beam((-2.11,.498,z),(-2.32,.933,z),.069,.082,VERM,.006)
        if k%2==0:g.box((-2.087,.228,z),(.32,.456,.132),OAK,.008)
    g.hull((-2.046,.483,0),(.575,.966,5.465))
    for z in (-2.86,2.86):g.box((0,3.489,z),(4.75,.16,.21),TEA,.02)
    roof(g,0,3.63,0,2.94,3.048,1.18,.197,.096)
    g.pin('接廊前',(0,0,3.05));g.pin('接廊后',(0,0,-3.05),mul(Z,-1))

@model('44_pavilion','听荷六柱水榭','临池三面可通行的独立水榭')
def pavilion(g):
    for s in (-1,1):
        for k in (-1,0,1):
            x=3.47*s;z=2.91*k
            post(g,x,z,3.95,.189)
            g.hull((x,1.95,z),(.58,3.9,.58))
        g.box((s*3.47,3.985,0),(.267,.256,6.78),VERM,.023)
        g.box((0,4.012,s*2.91),(7.87,.32,.211),OAK,.021)
        if g.fine:
            for j in (-1,1):
                for k in range(3):
                    x=3.37*s;z=2.912*j
                    g.beam((x,3.12+k*.158,z),(x-.825*s,3.903+k*.058,z),.092,.078,TEA,.007)
    g.box((0,4.16,0),(7.067,.132,.201),OAK,.009)
    roof(g,0,4.19,0,4.66,3.84,2.02,.627,.64)
    g.lathe((0,6.31,0),[(0,.18),(.16,.254),(.27,.104),(.492,.074),(.738,.019)],BRONZE)
    g.pin('悬灯',(0,4.13,0),mul(Y,-1))
    g.pin('听荷',(0,1.5,2.31))

@model('44_moon','嵌石月洞门','月形透空的园门，石额、灰墙与落地压脚')
def moon(g):
    r=2.27; c=1.504; h=4.228; half=4.46
    # 内弧截于地坪，拱脚净宽 3.4 米。沿水平方向切分灰墙。
    for sign in (-1,1):
        g.group('石券门洞')
        y0=-c/r
        a=atan2(y0,sqrt(1-y0*y0))
        q=g.n(32,18,9)
        arc=[(sign*r*cos(t),c+r*sin(t),0) for t in (a+(pi/2-a)*k/q for k in range(q+1))]
        for face in (-1,1):
            inner=[add(p,(0,0,face*.194)) for p in arc]
            edge=[(half*sign,p[1],face*.194) for p in arc]
            g.grid([inner,edge],PLASTER,(h,half),face*sign<0)
            g.cord(inner,.124,ASH,g.n(10,7,5))
            if g.fine:
                g.cord([(x*1.073,c+(y-c)*1.073,z+.014*face) for x,y,z in inner],.021,MILK)
                g.box((sign*(half+r)*.5,.152,.227*face),(half-r,.304,.147),ASH,.015)
        g.grid([[add(p,(0,0,s*.194)) for p in arc] for s in (-1,1)],STONE,(6,.4))
        g.hull((sign*(half+1.57)*.5,h*.5,0),(half-1.57,h,.574))
        g.box((half*sign,h*.5,0),(.21,h,.56),MILK,.01)
    g.group('山墙瓦帽')
    g.box((0,(r+c+h)*.5,0),(2*half,h-c-r,.388),PLASTER)
    g.box((0,h,0),(2*half+.27,.182,.632),OAK,.019)
    roof(g,0,h+.15,0,4.818,.669,.367,.188,.081)
    g.pin('门心',O)

@model('44_wall','海棠漏景粉垣','中留花漏的矮粉墙，青瓦压顶')
def garden_wall(g):
    wall(g,-2.074,0,1.852,2.797,False,False)
    wall(g,2.074,0,1.852,2.797,False,False)
    wall(g,0,0,2.297,.908,False,False)
    g.box((0,2.533,0),(2.302,.528,.29),PLASTER)
    g.group('海棠什锦窗')
    for k in (-1,1):
        g.box((0,1.59+k*.683,0),(2.38,.121,.393),STONE,.01)
        g.box((1.12*k,1.59,0),(.116,1.313,.39),STONE,.01)
        for j in (-1,1):
            arc=[]
            for i in range(g.n(14,9,5)+1):
                a=i*pi*.5/g.n(14,9,5)
                arc.append((k*(.58*cos(a)+.341),1.59+j*(.408*sin(a)+.133),0))
            g.cord(arc,.043,ASH)
            if g.fine:
                g.beam((k*.784,1.59+.405*j,0),(k*1.077,1.59+.63*j,0),.055,.068,STONE)
                g.box((k*.34,1.59+.58*j,0),(.07,.118,.08),DARK)
                g.box((k*.99,1.59+.131*j,0),(.167,.06,.078),DARK)
        g.box((.923*k,1.59,0),(.085,.27,.086),ASH)
        g.box((0,1.59+k*.541,0),(.694,.083,.081),ASH)
    g.group('压墙脊瓦')
    g.box((0,2.826,0),(6,.162,.578),TILE,.019)
    g.box((0,2.962,0),(6,.132,.271),RIDGE,.013)
    if g.fine:
        for i in range(g.n(30,15,6)):
            x=-2.902+6*i/g.n(30,15,6)
            for s in (-1,1):
                g.rod((x,2.989,0),(x,2.852,s*.369),.051,TILE,n=g.n(8,5,4))
    g.hull((0,1.48,0),(6,2.96,.474))
    g.pin('漏景',(0,1.59,0))

@model('44_rail','折桥花栏','两米栏段，透雕云肩和莲柱')
def rail(g):
    g.group('栏枋')
    g.box((0,.085,0),(2,.17,.229),STONE,.018)
    g.box((0,.814,0),(2,.112,.158),MILK,.016)
    g.box((0,.726,0),(2,.071,.125),ASH,.01)
    g.group('镂空勾栏')
    for i in (-1,1):
        g.box((i*.708,.431,0),(.093,.54,.109),MILK,.01)
        if g.fine:
            a=i*.432;b=i*.61
            g.box((a,.571,0),(.057,.237,.068),STONE)
            g.box(((a+b)*.5,.448,0),(.239,.053,.064),STONE)
            g.box((b,.319,0),(.057,.273,.064),STONE)
            g.beam((i*.186,.314,0),(a,.17,0),.044,.049,MILK)
            g.beam((i*.186,.562,0),(a,.702,0),.044,.049,MILK)
    front_ring(g,(0,.436,0),.215,.043,MILK,n=g.n(28,16,8))
    g.group('莲瓣望柱')
    g.lathe((-.901,0,0),[(0,.134),(.177,.135),(.231,.102),(.791,.101),(.856,.145),(.909,.146),(.954,.098),(1.015,.095)],STONE,8)
    g.lathe((-.901,1.013,0),[(0,.085),(.054,.13),(.112,.107),(.189,.029)],MILK,g.n(24,12,6),ripple=fluted)
    if g.hi:g.torus((-.901,.946,0),.112,.011,BRONZE)
    g.pin('下节',(1,0,0),X)
    g.hull((0,.464,0),(2,.928,.224))

@model('44_pier','分水石墩','石桥梁下迎水楔，泥脚至盖梁 4.35 米')
def pier(g):
    g.group('迎流墩身')
    g.lathe(O,[(0,1.86),(.267,1.832),(.451,1.588),(3.726,1.523),(3.99,1.527)],ASH,8,ratio=.442)
    for i in range(g.n(9,4,1)):
        y=.35+(3.7/g.n(9,4,1))*i
        g.lathe((0,y,0),[(0,1.647-y*.026),(.043,1.647-y*.026)],STONE,8,ratio=.454)
    g.group('叠涩托梁')
    for i,w in enumerate((3.458,3.735,3.99)):
        g.box((0,3.88+i*.188,0),(w,.188,1.59+.224*i),STONE,.019)
    if g.fine:
        for j in (-1,1):
            for i in (-1,1):
                g.beam((1.14*i,3.039,.29*j),(i*1.53,4.146,1.4*j),.215,.229,ASH,.022)
    g.pin('合梁',(0,4.35,0),Y)
    g.hull((0,2.038,0),(3.1,4.076,1.376))

@model('44_lantern','菱纱缨灯','廊檐挂灯，挂钩为原点，双层缨穗')
def lantern(g):
    g.pin('挂钩',O,Y)
    g.group('弯钩与顶花')
    front_ring(g,(0,-.069,0),.064,.012,BRONZE)
    g.rod((0,-.12,0),(0,-.248,0),.018,GOLD)
    g.group('绢纱灯罩')
    profile=[(-1.013,.142),(-.943,.237),(-.79,.314),(-.642,.345),(-.476,.329),(-.331,.248),(-.25,.151)]
    g.lathe(O,profile,GLOW,g.n(30,16,8))
    for y in (-1.034,-.232):
        g.lathe((0,y,0),[(-.037,.156),(0,.202),(.037,.17)],OAK,g.n(18,12,6))
        if g.fine:g.torus((0,y,0),.195,.012,GOLD)
    if g.fine:
        g.group('竹篾')
        for i in range(g.n(14,8,4)):
            a=tau*i/g.n(14,8,4)
            g.cord([((r+.003)*cos(a),y,(r+.003)*sin(a)) for y,r in profile],.008,VERM,4)
        for y,r in ((-.949,.238),(-.324,.245),(-.797,.316),(-.479,.333)):
            g.torus((0,y,0),r,.006,BRONZE,n=g.n(32,14,6),section=4)
    g.group('流苏')
    g.rod((0,-1.069,0),(0,-1.186,0),.009,GOLD)
    g.sphere((0,-1.17,0),.046,PATINA)
    g.lathe((0,-1.181,0),[(-.294,.072),(-.121,.045),(0,.027)],RED,g.n(16,9,5))
    if g.hi:
        for i in range(8):
            t=i*tau/8
            g.rod((0,-1.182,0),(.079*cos(t),-1.493+.023*cos(5*t),.079*sin(t)),.004,YOLK,n=4)

@model('44_beacon','夹道石灯','路肩高脚石灯，带龛和莲瓣刹')
def beacon(g):
    g.group('灯座')
    g.lathe(O,[(0,.416),(.109,.433),(.224,.308),(.276,.257),(.366,.168),(1.093,.136),(1.177,.257),(1.208,.318),(1.293,.337)],STONE,8)
    g.group('透光龛')
    g.lathe(O,[(1.312,.245),(1.876,.239)],GLOW,6)
    for i in range(6):
        a=tau*i/6
        g.rod((.242*cos(a),1.27,.242*sin(a)),(.249*cos(a),1.89,.249*sin(a)),.032,ASH,n=g.n(8,5,4))
    if g.fine:
        for y in (1.343,1.744,1.855):g.torus((0,y,0),.248,.016,BRONZE,n=6)
        for y,r in ((.256,.267),(.36,.179),(1.103,.169)):g.torus((0,y,0),r,.018,MILK,n=8)
    g.group('石笠')
    g.lathe(O,[(1.863,.27),(1.921,.513),(1.99,.51),(2.021,.384),(2.142,.176),(2.182,.116)],ASH,6)
    g.lathe(O,[(2.154,.104),(2.231,.135),(2.296,.122),(2.432,.016)],PATINA,g.n(24,12,7),ripple=fluted)
    g.hull((0,1.09,0),(.672,2.18,.672))
    g.pin('灯心',(0,1.6,0),Y)
