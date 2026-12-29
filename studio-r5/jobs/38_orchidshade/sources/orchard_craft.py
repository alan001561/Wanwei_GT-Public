"""果铺与工艺器具。屋檐沿 +Z 敞开，过门不抬脚。采果架从 +Z 登顶。"""
from orchard_geometry import *
from orchard_botany import flower,fruit

BRASS=(1.,.86,.52)
TEAL=(.26,.62,.63)
RED=(.83,.19,.12)
CEDAR=(.88,.69,.61)
RICE=(1.,.89,.6)

def ring(g,m,p,r,thick,c=WHITE,n=24):
    pts=[add(p,polar(j*tau/n,r)) for j in range(n+1)]
    g.tube(m,pts,thick,c,4 if g.low else 7,caps=False)

def shade(g,p,scheme=RED):
    g.tube("linen",[offset(p,y=.14),offset(p,y=.61)],.011,BRASS,5)
    g.lathe("wick",p,[(.056,-.191),(.142,-.138),(.171,-.06),(.172,.05),(.13,.15),(.062,.185)],scheme,8 if g.low else 20,.05,10)
    for y in [-.19,.176]:
        g.tube("alloy",[offset(p,y=y-.025),offset(p,y=y+.025)],.085,BRASS,8)
    if not g.low:
        for j in range(8):
            a=tau*j/8
            g.tube("cedar",[add(p,polar(a,r,y)) for r,y in ((.065,-.18),(.155,-.12),(.18,0),(.149,.12),(.063,.176))],.004,CEDAR,4,caps=False)
        for j in range(9):
            g.tube("linen",[offset(p,y=-.216),add(p,polar(j*tau/9,.024,-.41-.03*sin(j)))],.005,scheme,3,caps=False)

def shop(g,k):
    c=[RED,TEAL,(.96,.59,.16),(.55,.39,.58)][k]
    roofcol=[(.92,.95,1.),(.81,1.,.83),(.89,.83,.69),(.77,.85,1.)][k]
    # 砌石裙和做旧灰缝。开间净宽 8.1 米，柱位和碰撞清单共用。
    for j in range(11):
        x=-4.23+j*.77
        g.beam("gneiss",(x, .218,-3.46),(x+.757,.218,-3.46),.39,.46,tint(WHITE,.86+.09*cos(j)),.028)
    g.beam("lime",(-4.24,1.78,-3.47),(4.24,1.78,-3.47),.219,2.74,(.94,.91,.88),.015)
    for s in (-1,1):
        x=s*4.26
        g.beam("gneiss",(x,.24,-3.44),(x,.24,3.46),.38,.51,(.91,.83,.72),.038)
        g.beam("lime",(x,.74,-3.44),(x,.74,3.46),.18,.54)
        g.beam("cedar",(x,1.04,-3.48),(x,1.04,3.45),.28,.15)
        g.beam("cedar",(x,2.86,-3.48),(x,2.86,3.45),.24,.21,CEDAR)
        for z in (-3.43,0.,3.42):
            g.lathe("gneiss",(x,0,z),[(.317,-.05),(.317,.1),(.26,.136),(.224,.29),(.215,.367),(.241,.39)],n=8)
            g.tube("cedar",[(x,.35,z),(x,3.32,z)],[.173,.138],CEDAR,7 if g.low else 12)
            for y in (.44,2.8,3.16):
                g.tube("alloy",[(x,y,z),(x,y+.053,z)],.184 if y<1 else .157,BRASS,9)
            if not g.low:
                g.beam("cedar",(x,2.39,z),(x-.68*s,3.18,z),.124,.147)
                g.beam("cedar",(x,3.14,z-.43),(x,3.14,z+.43),.19,.181)
                g.beam("cedar",(x-.51,3.29,z),(x+.51,3.29,z),.22,.143)
        for j in range(-7,8,2 if g.low else 1):
            z=j*.434
            g.beam("cedar",(x,1.08,z),(x,2.84,z),.061,.053,CEDAR,.004)
            if not g.low:
                for zz in (-1,1):
                    g.beam("cedar",(x,1.37,z),(x,1.61,z+zz*.213),.046,.045,CEDAR,.002)
                    g.beam("cedar",(x,1.85,z),(x,1.61,z+zz*.213),.046,.045,CEDAR,.002)
        g.hook("窗东" if s==1 else "窗西",(x,1.87,1.6))
        shade(g,(s*3.68,2.47,3.65),(.97,.48,.14) if k==2 else (1.,.27,.105))
        g.hook("檐灯东" if s==1 else "檐灯西",(s*3.68,2.47,3.65))
    for z in [-3.42,0.,3.42]:
        g.beam("cedar",(-4.73,3.24,z),(4.73,3.24,z),.24,.26,CEDAR)
    # 双曲瓦坡有内檐、弯瓦垄、滴水和脊头，瓦面按弧段展开。
    def tile(x,z):
        return (x,4.91-1.99*(abs(z)/4.26)**.74+.31*(abs(z)/4.26)**4+.48*(abs(x)/4.94)**5*(.4+.6*abs(z)/4.26),z)
    for s in (-1,1):
        nx=10 if g.low else 39;nz=4 if g.low else 9
        for j in range(nx):
            x=-4.94+9.88*j/nx;xx=x+9.88/nx
            for h in range(nz):
                z=s*4.26*h/nz;zz=s*4.26*(h+1)/nz
                pts=[tile(x,z),tile(x,zz),tile(xx,zz),tile(xx,z)]
                g.face("glaze",pts,tint(roofcol,.95+.042*sin(h*2+j*3)),scale=1.4,flip=s<0)
                if (j%4==0 or j==nx-1) and not g.low:
                    g.beam("cedar",offset(pts[0],y=-.097),offset(pts[1],y=-.097),.108,.129,CEDAR)
            g.tube("glaze",[offset(tile(x,s*4.26*h/nz),y=.028) for h in range(nz+1)],.056,roofcol,4 if g.low else 7)
            if not g.low:
                g.bulb("glaze",offset(tile(x,s*4.26),y=-.036,z=.012*s),(.068,.084,.057),roofcol,6,4)
        g.tube("cedar",[offset(tile(-4.94+9.88*j/nx,s*4.22),y=-.111) for j in range(nx+1)],.117,CEDAR,8)
    g.tube("glaze",[offset(tile(j*.5,0),y=.09) for j in range(-10,11)],.137,roofcol,10)
    for sign in (-1,1):
        x=sign*4.25
        g.face("cedar",[(x,3.12,-3.39),(x,3.12,3.39),(x,4.91,0)],CEDAR,flip=sign>0)
        g.tube("glaze",[(sign*4.65,5.09,0),(sign*5.03,5.36,0),(sign*5.19,5.68,0),(sign*5.03,5.77,0)],[.156,.133,.093,.027],roofcol,8)
    # 门头绣布逐片垂落，绣边与瓜蒂纹为实物。
    g.tube("cedar",[(-2.65,3.08,3.74),(2.65,3.08,3.74)],.047,WHITE,8)
    for j in range(-2,3):
        x=j*1.036
        for i in range(3 if g.low else 9):
            n=3 if g.low else 9
            def curtain(a,h):
                f=a/n
                return (x+f-.5,3.08-h*(.57+.083*sin(pi*f)+.055*cos(2*j)),3.74+.045*sin(f*8*pi+j)+h*.063)
            for h,hh,col in [(0,.87,c),(.87,.93,RICE),(.93,1,c)]:
                g.face("linen",[curtain(i,h),curtain(i,hh),curtain(i+1,hh),curtain(i+1,h)],col)
        if not g.low:
            for a in range(5):
                th=a*tau/5
                g.bulb("linen",(x+.09*cos(th),2.81+.09*sin(th),3.843),(.047,.066,.009),RICE,5,3)
    g.hook("门槛",(0,0,3.42));g.hook("柜台",(0,.86,-1.81));g.hook("屋脊",(0,5,0))

def scaffold(g):
    # 原点在平台铅垂投影，平台 Z[-1.65,1.65]，踏步至 Z=6.69。
    for side in (-1,1):
        for z in (-1.46,1.49):
            x=side*1.14
            g.lathe("gneiss",(x,0,z),[(.245,-.036),(.24,.11),(.16,.26),(.154,.31)],n=8)
            g.tube("cedar",[(x,.24,z),(x,3.52,z)],[.119,.088],n=8)
            for y in (.36,2.41,3.4):
                for f in range(1 if g.low else 4):
                    ring(g,"linen",(x,y+.026*f,z),.123,.014,RICE,8)
        g.beam("cedar",(side*1.14,.42,-1.46),(side*1.14,2.35,1.49),.11,.129,CEDAR)
        g.beam("cedar",(side*1.14,2.36,-1.64),(side*1.14,2.36,1.6),.145,.22)
        g.beam("cedar",(side*1.14,3.44,-1.46),(side*1.14,3.44,1.54),.098,.105)
        g.beam("cedar",(side*.95,2.42,1.44),(side*.95,.028,6.6),.135,.194,CEDAR)
        g.tube("cedar",[(side*.95,3.43,1.55),(side*.95,.93,6.62)],.054,n=8)
        for j in range(1,5):
            z=1.65+1.26*j;h=2.55*(1-j/4)
            g.tube("cedar",[(side*.95,h-.025,z-.1),(side*.95,h+.962,z-.1)],.053,n=7)
            ring(g,"linen",(side*.95,h+.88,z-.1),.061,.019,RICE,7)
    g.beam("cedar",(-1.14,3.44,-1.45),(1.14,3.44,-1.45),.12,.102)
    for i in range(12):
        z=-1.65+(i+.5)*3.3/12
        g.beam("cedar",(-1.27,2.5,z),(1.27,2.5,z),.265,.10,tint(WHITE,.88+.07*cos(i)),.008)
    for i in range(15):
        z=1.65+(i+.5)*5.04/15
        h=2.55*(1-(i+.5)/15)
        g.beam("cedar",(-1.018,h-.051,z),(1.018,h-.051,z),.334,.102,tint(WHITE,.96+.04*cos(i)),.009)
        if not g.low:
            for s in (-1,1):
                g.bulb("alloy",(s*.84,h,z),(.018,.009,.018),BRASS,6,3)
    for z,h in ((6.69,0.),(1.65,2.55),(-1.65,2.55)):
        g.hook("起步" if not h else "上阶" if z>0 else "台尾",(0,h,z))
    g.hook("采果位",(.47,2.55,.05))

def bench(g,h=.84,w=1.94,d=1.16):
    for x in (-w*.41,w*.41):
        for z in (-d*.36,d*.36):
            g.beam("cedar",(x,-.019,z),(x,h-.069,z),.102,.105,CEDAR)
            g.tube("alloy",[(x,.018,z),(x,.079,z)],.081,BRASS,8)
        g.beam("cedar",(x,.18,-d*.41),(x,.18,d*.41),.075,.097)
    g.beam("cedar",(-w*.43,.18,0),(w*.43,.18,0),.075,.096)
    for i in range(5):
        z=(i-2)*d/5
        g.beam("cedar",(-w*.5,h-.05,z),(w*.5,h-.05,z),d/5-.003,.1,tint(WHITE,.92+.058*sin(i)))
    g.hook("桌面",(0,h,0))

def bowl(g,p,r,mat="glaze",c=WHITE):
    g.lathe(mat,p,[(.01,0),(r*.47,0),(r*.55,r*.089),(r*.63,r*.124),(r,r*.57),(r*.986,r*.643),(r*.91,r*.616),(r*.59,r*.21),(.002,r*.189)],c,10 if g.low else 24)
    ring(g,"alloy",offset(p,y=r*.619),r*.94,.009,BRASS,14 if g.low else 24)

def wash(g):
    bench(g,.69)
    g.lathe("cedar",(0,.69,0),[(.01,0),(.386,0),(.49,.367),(.46,.367),(.362,.049),(.001,.049)],WHITE,12 if g.low else 24)
    for y,r in [(.738,.408),(.98,.478)]:ring(g,"alloy",(0,y,0),r,.021,BRASS,16)
    g.lathe("brook",(0,.999,0),[(.441,0),(.001,0)],(.97,.97,1.),24)
    if not g.low:
        for j in range(17):
            th=j*tau/17
            g.tube("cedar",[polar(th,.388,.709),polar(th,.496,1.06)],.009,CEDAR,5)
    g.tube("cedar",[(-.67,.69,-.3),(-.67,1.48,-.3),(-.25,1.4,-.24)],.066,RICE,8)
    g.tube("brook",[(-.25,1.39,-.24),(-.232,1.22,-.24),(-.234,1.,-.24)],[.035,.018,.023],n=7)
    bowl(g,(.711,.693,.179),.207)
    g.hook("洗选",(0,1.,.21))

def cut(g):
    bench(g)
    g.lathe("cedar",(0,.84,0),[(.452,0),(.48,.04),(.48,.066),(.43,.085),(.001,.085)],RICE,16)
    for j in range(0,8,2 if g.low else 1):
        g.tube("cedar",[(-.26+j*.045,.926,-.11),(-.21+j*.045,.926,.26)],.0018,CEDAR,3)
    bowl(g,(.647,.84,.088),.25)
    g.hook("执刀",(-.46,.96,-.225));g.hook("切片",(0,.925,.08))

def knife(g):
    # 原点在实木握柄内，起刀时以此点为轴。刃线比背脊薄，两面分别铆合。
    g.tube("cedar",[(-.138,0,0),(-.108,0,0),(.068,0,0),(.101,0,0)],[.024,.033,.028,.023],CEDAR,6 if g.low else 10)
    g.tube("alloy",[(.072,0,0),(.108,0,0)],[.031,.034],BRASS,8)
    for z in [-.009,.009]:
        pts=[(.091,-.012,z),(.116,.077,z),(.404,.079,z),(.481,.058,z*.68),
             (.461,.007,z*.6),(.37,-.023,z*.3),(.11,-.027,z*.28)]
        g.face("alloy",pts,(.74,.83,1.),flip=z>0)
    g.beam("alloy",(.114,.072,0),(.409,.076,0),.021,.015,(.79,.87,1.),.002)
    for x in (-.074,.016):
        g.tube("alloy",[(x,0,-.033),(x,0,.033)],.0062,BRASS,6 if g.low else 10)
    if not g.low:
        g.tube("alloy",[(.11,-.026,0),(.37,-.023,0),(.46,.007,0),(.481,.058,0)],.003,(.91,.95,.99),5)
    g.hook("掌心",ZERO)
    g.hook("刃腹",(.28,-.027,0))

def tray(g,p,r):
    g.lathe("cedar",p,[(.01,.03),(r,.03),(r,.087),(r-.024,.089),(r-.024,.048),(.004,.048)],RICE,16 if g.low else 32)
    for j in range(-9,10,3 if g.low else 1):
        x=j*r/10
        w=sqrt(r*r-x*x)
        g.beam("cedar",offset(p,x=x,y=.055,z=-w),offset(p,x=x,y=.055,z=w),.024,.012,RICE,.003)
    ring(g,"linen",offset(p,y=.087),r,.012,RICE)

def sun(g):
    bench(g,.93,2.1,1.24)
    for z in (-.47,.47):
        for x in (-.94,.94):
            g.tube("cedar",[(x,.91,z),(x,1.45,z)],.039,n=7)
        g.tube("cedar",[(-.97,1.42,z),(.97,1.42,z)],.036,n=7)
        for i in range(8):
            x=(i-3.5)*.199
            g.tube("linen",[(x,1.44,z),(x+.016,1.22,z)],.005,RICE,4)
            g.bulb("skin",(x,1.21,z),(.059,.074,.044),(.95,.51,.131),6,4,.09)
    for x in (-.44,.44):tray(g,(x,.93,0),.427)
    g.hook("蜜晒",(0,1.02,0))

def slices(g):
    for i in range(13):
        p=polar(i*2.4,.069*sqrt(i),.009+.004*cos(i))
        g.lathe("skin",p,[(.055,0),(.062,.015),(.047,.023),(.025,.021),(.001,.019)],
                [RED,(.99,.45,.105),(1.,.69,.23),(1.,.91,.54),(1.,.78,.31)],9 if g.low else 16,.045)

def hamper(g):
    g.lathe("cedar",ZERO,[(.001,.0),(.25,0),(.364,.31),(.35,.34),(.31,.29),(.217,.047),(.004,.047)],RICE,14 if g.low else 26)
    for j in range(1,11,2 if g.low else 1):
        ring(g,"linen",(0,j*.031,0),.258+j*.0105,.012,RICE,16)
    g.tube("cedar",[(.335*cos(i*pi/13),.3+.39*sin(i*pi/13),.021*sin(i)) for i in range(14)],.027,RICE,7)
    g.hook("提梁",(0,.693,0))
    for j in range(6):
        fruit(g,polar(j*tau/6,.183,.481+.038*sin(j)),j%6,1.,True)
    fruit(g,(0,.54,0),6,.91,True)

def lamp(g):
    g.lathe("gneiss",ZERO,[(.26,-.07),(.24,.14),(.18,.24),(.146,.46)],n=8)
    g.tube("cedar",[(0,.38,0),(0,2.43,0)],[.093,.064],n=8)
    g.beam("cedar",(-.21,2.34,0),(.65,2.34,0),.103,.085)
    g.beam("cedar",(0,1.93,0),(.397,2.34,0),.064,.072)
    shade(g,(.481,1.78,0),(.99,.37,.139))
    g.hook("灯芯",(.481,1.78,0))

def rock(g):
    for p,r in [((0,.5,0),(1.6,1.2,1.01)),((.81,.19,.42),(1.2,.72,1.12)),((-.83,.12,-.53),(1.35,.75,.89))]:
        g.bulb("gneiss",p,r,(.85,.91,.96),7 if g.low else 12,4 if g.low else 8,.32,(.21,1.,.09))
    if not g.low:
        for j in range(8):
            g.bulb("moss",polar(2.4*j,1.4,.158),(.32,.27,.48),(.83,.92,.77),7,4,.27)

def fern(g):
    for j in range(9 if g.low else 17):
        a=j*2.4;r=.36+.16*sin(j*2.4)
        v=polar(a,r,.19+.09*cos(j))
        g.leaf((0,-.021,0),v,.041,(.81,.99,.69),.073,3 if g.low else 6,"leaf",.41*sin(j))
    for j in range(2 if g.low else 6):
        p=polar(j*2.4,.23,.3+.09*sin(j))
        g.tube("leaf",[ZERO,p],.005,n=4,caps=False)
        flower(g,p,(3,5,1)[j%3],.66,True)

def butterfly(g):
    g.bulb("bark",ZERO,(.016,.048,.016),(.61,.52,.55),5 if g.low else 8,3 if g.low else 5,0.,Z)
    for s in (-1,1):
        g.tube("bark",[(0,0,-.041),(.027*s,.018,-.087)],.0021,n=4)
        for j in (-1,1):
            d=(s*(.104-j*.02),.043,.062*j)
            g.leaf(ZERO,d,.044,(1.,.61,.21),.005,3 if g.low else 5,"petal",.21)
            for f in (() if g.low else (.62,.79)):
                g.bulb("linen",offset(mul(d,f),y=.003),(.009,.003,.008),(.93,.91,.79),6,3)

def bee(g):
    g.bulb("bark",ZERO,(.024,.046,.025),(.78,.52,.18),5 if g.low else 8,3 if g.low else 6,0.,Z)
    for z in (-.02,.0,.02):
        g.tube("skin",[(0,0,z-.005),(0,0,z+.004)],.025 if z==0 else .022,(.96,.71,.12),5 if g.low else 8)
    for s in (-1,1):
        g.leaf((0,.012,0),(.054*s,.03,.027),.018,(.91,1.,.98),.003,3 if g.low else 5,"linen")
    g.bulb("bark",(0,.006,-.042),.019,(.48,.45,.43),5 if g.low else 8,3 if g.low else 5)

def pack(g):
    bowl(g,ZERO,.336)
    for j in range(16):
        p=polar(j*2.4,.047*sqrt(j),.131+.022*sin(j))
        g.bulb("skin",p,(.073,.039,.058),(.98,.56+.12*sin(j),.145),7,4,.13)
    g.hook("留一碟",(0,.18,0))

def pouch(g):
    # 折荷蜜脯包。布边顺荷叶筋向起褶，红绳勒住束口，提梁结在开口两侧。
    n=30 if g.low else 80
    linen=(.43,.79,.63)
    thread=(1.,.322,.16)
    def cloth(t,r,y,depth,flutter):
        w=r*(1+depth*(.64*cos(10*t+y*7)+.31*sin(15*t-y*9)+.24*cos(4*t)))
        return (w*cos(t)*1.17+.004*y,y+flutter*(.61*cos(5*t)+.37*sin(9*t)),w*sin(t)*.881)
    rows=[(.003,0,.0,0),(.067,0,.019,0),(.096,.012,.055,.002),(.103,.041,.065,.002),
          (.092,.068,.086,.004),(.063,.087,.087,.003),(.049,.096,.048,.001),
          (.044,.104,.031,.001),(.063,.121,.135,.005),(.079,.131,.177,.009)]
    if g.low:rows=[rows[j] for j in (0,1,3,4,6,7,9)]
    for i in range(1,len(rows)):
        for j in range(n):
            a=tau*j/n;b=tau*(j+1)/n
            lo=rows[i-1];hi=rows[i]
            v=[cloth(a,*lo),cloth(a,*hi),cloth(b,*hi),cloth(b,*lo)]
            colour=tint(linen,.94+.067*cos(10*a+.51)+.084*sin(4*a))
            g.face("linen",v,colour,scale=6.)
    g.tube("linen",[cloth(j*tau/n,*rows[-1]) for j in range(n+1)],.0017,RICE,4 if g.low else 7,caps=False,uvscale=8.)
    g.lathe("skin",(0,.092,0),[(.002,-.007),(.047,-.002),(.044,.016),(.002,.017)],(.69,.257,.087),12)
    for j in range(7 if g.low else 12):
        s=j*2.399963
        p=polar(s,.011*sqrt(j),.111+.009*sin(s))
        g.bulb("skin",p,(.022,.012,.021),(.99,.53+.17*cos(s),.163),7 if g.low else 12,4 if g.low else 7,.156)
        if not g.low:
            g.bulb("skin",offset(p,y=.009),(.012,.004,.013),(1.,.83,.421),8,4,.09)
    for i in range(2):
        g.tube("linen",[cloth(j*tau/n,.052-i*.002,.096+i*.005,.021,.001) for j in range(n+1)],.0034,thread,4 if g.low else 8,caps=False,uvscale=8.)
    knot=(.013,.101,.051)
    g.bulb("linen",knot,(.011,.008,.009),thread,7 if g.low else 13,5,.13)
    loops=10 if g.low else 22
    for side in (-1,1):
        points=[]
        for i in range(loops+1):
            angle=i*tau/loops
            points.append(offset(knot,x=side*.024*(1.-cos(angle)),y=.015*sin(angle)+.005*(1.-cos(angle)),z=.013*(1.-cos(angle))+.0024*sin(angle)))
        g.tube("linen",points,.0035,thread,4 if g.low else 8,caps=False,uvscale=6.)
        end=offset(knot,x=.024*side,y=-.022,z=.049)
        g.tube("linen",[knot,offset(knot,x=.031*side,y=-.006,z=.031),end],.0027,thread,4 if g.low else 8,uvscale=8.)
        g.bulb("alloy",end,(.005,.008,.004),BRASS,6,4)
        if not g.low:
            for j in range(11):
                g.tube("linen",[offset(end,y=-.005),offset(end,x=.006*cos(j*2.4),y=-.027-.003*sin(j),z=.006*sin(j*2.4))],.00097,thread,4,caps=False,uvscale=9.)
    # 腰间挂一枚桃花形铜印，提绳从印后穿过。
    def centerline(angle):
        return (0.,.105+.091*sin(angle),.045*cos(angle))
    g.tube("linen",[centerline(pi*i/loops) for i in range(loops+1)],.0039,thread,5 if g.low else 9,uvscale=7.)
    if not g.low:
        g.tube("linen",[offset(centerline(pi*i/64),x=.0035*sin(i*1.92),y=.0029*cos(i*1.92)*sin(pi*i/64),z=.0029*cos(i*1.92)*cos(pi*i/64)) for i in range(65)],
               .0012,RICE,4,uvscale=8.)
    badge=(0.,.049,.102)
    g.tube("linen",[knot,(0.,.079,.086),offset(badge,y=.015)],.0023,thread,5)
    g.bulb("alloy",badge,(.021,.021,.004),BRASS,12 if g.low else 24,6,.077)
    for j in range(5):
        th=j*tau/5+pi/2
        g.bulb("linen",offset(badge,x=.009*cos(th),y=.009*sin(th),z=.004),(.005,.008,.003),thread,6 if g.low else 10,4,.05,(cos(th),sin(th),0))
    g.bulb("alloy",offset(badge,z=.006),.0041,BRASS,7,4)
    g.hook("提梁",centerline(pi/2));g.hook("花印",badge);g.hook("落案",ZERO)

def door_wood(g):
    # 非门扇，旅途尽头的环绳撑架。
    for s in (-1,1):
        g.lathe("gneiss",(5.47*s,0,0),[(.38,-.11),(.37,.28),(.22,.44)],n=8)
        g.tube("cedar",[(s*5.47,.34,0),(s*5.47,2.54,0)],[.149,.12],n=8)
        shade(g,(s*5.47,1.96,.36),(.99,.35,.13))
    for y in (1.14,1.61):
        path=[(i*.54,y-.44*(1-(i/10)**2),0) for i in range(-10,11)]
        g.tube("linen",path,.038,RICE,6)
        for i in range(-4,5):
            x=i*1.09;v=y-.44*(1-(i/5)**2)
            g.face("linen",[(x-.13,v,0),(x,v-.28,.04),(x+.13,v,0)],RED if i%2==0 else RICE)

def table(g):bench(g);pack_at=(0,.84,0);g.hook("上菜",pack_at)

def jar(g):
    g.lathe("glaze",ZERO,[(.001,0),(.175,0),(.189,.041),(.192,.09),(.24,.18),(.292,.369),(.278,.475),(.187,.553),(.153,.589),(.155,.648),(.17,.676),(.14,.699),(.12,.677),(.119,.6),(.134,.58),(.217,.42),(.129,.202),(.001,.122)],
        (.89,.93,.81),11 if g.low else 24,.024,12)
    for h,r in ((.149,.233),(.496,.261),(.658,.163)):
        ring(g,"alloy",(0,h,0),r,.008,BRASS,14)
    for sign_x in (-1,1):
        g.tube("glaze",[(sign_x*.217,.538,0),(sign_x*.34,.523,0),(sign_x*.358,.422,0),(sign_x*.272,.377,0)],.024,n=6)
    g.hook("瓮口",(0,.69,0))

def tea(g):
    tray(g,ZERO,.38)
    for j in range(3):
        q=polar(j*2.4,.222,.067)
        bowl(g,q,.095)
        g.lathe("skin",q,[(.086,.048),(.001,.048)],(.69,.37,.07),12)
    g.lathe("glaze",(0,.068,0),[(.01,0),(.106,.0),(.169,.09),(.158,.172),(.108,.207),(.113,.239),(.031,.259),(.026,.29),(.001,.306)],n=18)
    g.tube("glaze",[(-.084,.141,0),(-.232,.201,0),(-.268,.31,0)],[.062,.039,.022],n=7)
    g.tube("cedar",[(0,.201,.141),(0,.411,.13),(0,.475,0),(0,.411,-.13),(0,.209,-.136)],.015,n=8)
    g.hook("提壶",(0,.475,0))

def letter(g):
    for j in range(3):
        g.beam("linen",(-.19,.009+j*.018,0),(.19,.009+j*.018,0),.227,.018,RICE,.003)
    for sign_z in (-1,1):
        g.tube("linen",[(-.21,.041,sign_z*.112),(.21,.041,sign_z*.112)],.018,TEAL,7)
    for j in range(5):
        x=-.1+j*.055
        g.beam("linen",(x,.056,-.068),(x,.056,.046+.018*sin(j)),.006,.001,(.28,.26,.21))
    g.bulb("skin",(.12,.062,.043),(.033,.011,.029),RED,8,3)
    g.hook("展信",(0,.061,.0))

def calendar(g):
    for side in (-1,1):
        g.beam("cedar",(side*.357,0,-.17),(side*.357,.729,0),.046,.054)
        g.beam("cedar",(side*.357,0,.17),(side*.357,.729,0),.046,.054)
    for y in (.155,.675):
        g.tube("cedar",[(-.414,y,.018),(.414,y,.018)],.033,n=8)
    g.face("linen",[(-.309,.19,.047),(.309,.19,.047),(.309,.648,.047),(-.309,.648,.047)],RICE)
    g.tube("bark",[(-.251,.206,.056),(-.072,.354,.058),(.051,.521,.057),(.248,.616,.05)],[.018,.011,.007,.003],n=5)
    for j in range(5):
        p=(-.21+j*.092,.256+j*.084,.07)
        g.bulb("petal",p,(.042,.041,.011),(.99,.54,.51),7,4)
    g.hook("翻历",(0,.42,.066))

def scale(g):
    g.lathe("alloy",ZERO,[(.19,0),(.198,.027),(.13,.077),(.054,.09),(.023,.68)],BRASS,8)
    g.beam("cedar",(-.46,.607,0),(.46,.669,0),.027,.055)
    for side in (-1,1):
        p=(.369*side,.234+.024*side,0)
        bowl(g,p,.173,"alloy",BRASS)
        for k in range(3):
            g.tube("linen",[add(p,polar(tau*k/3,.16,.109)),offset(p,y=.406)],.005,RICE,4)
        if side<0:
            g.lathe("alloy",offset(p,y=.034),[(.06,0),(.063,.03),(.025,.121),(.032,.141),(.001,.146)],TEAL,7)
        else:
            fruit(g,offset(p,y=.286),0,1.,True)
    g.hook("称果",(.369,.337,0))

def petals(g):
    for j in range(3 if g.low else 8):
        a=j*2.4
        p=polar(a,.086*sqrt(j),.018)
        g.leaf(p,polar(a+.7,.086+.012*sin(j),.002),.036,(1.,.74,.77),.006,3 if g.low else 6,"petal",.037)

def produce():
    result={}
    models=dict(wash=wash,cut=cut,sun=sun,table=table,scaffold=scaffold,lantern=lamp,hamper=hamper,
         slate=rock,herbs=fern,wing=butterfly,bee=bee,plate=pack,slices=slices,limit=door_wood,
         jar=jar,tea=tea,letter=letter,calendar=calendar,scale=scale,petals=petals,knife=knife,pouch=pouch)
    labels=["汲泉洗果桶","青砧片刀","双屉晒架","团席食案","高枝采果架","引路风灯","编篓落果",
            "青片岩与苔","沿沟花草","访花凤蝶","采蜜蜂","蜜脯留客碟","桃片","归途环绳",
            "双耳瓮","茶盘与三盏","钤印手书","折枝花历","木衡铜权","落英","木柄片刀","折荷蜜脯包"]
    for i in range(4):
        models["shop%d"%i]=lambda g,i=i:shop(g,i)
        labels.append(("绯露果铺","归燕茶房","金桂蜜铺","旧枝种馆")[i])
    for (name,func),desc in zip(models.items(),labels):
        for low in (0,1):
            g=Model(desc,seed=381,low=low)
            func(g)
            key=name+"_"+str(low)
            result[key]=g.dump(key)
    (OUT/"38_craft.json").write_text(json.dumps(result,ensure_ascii=False,indent=1),encoding="utf8")
    print("本地木作、山石和近景器物",len(models),"件，均含精细与低档")

if __name__=="__main__":produce()
