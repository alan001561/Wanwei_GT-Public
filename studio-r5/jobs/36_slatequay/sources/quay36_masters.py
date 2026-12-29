"""原尺寸母件。以底座中心为原点，朝向 +Z，除挂点外没有场景位置。
模型命名不依赖 Godot 的全局类或其他区域。
"""
from quay36_geometry import *

BUILDERS = {}
def register(name,family,title,fn,*args):
    assert name not in BUILDERS
    BUILDERS[name]=(family,title,fn,args)
def make(name,low=False):
    family,title,fn,args=BUILDERS[name]
    m=Mesh36(low,36420+sum((i+1)*ord(c) for i,c in enumerate(name)))
    m.info={"family":family,"title":title,"id":KEY+name}
    fn(m,*args)
    return m

def stair(m,i):
    widths=[.98,1.48,1.18,1.98,1.48,1.18,1.83,.88,1.08,1.38]
    depths=[.49,.49,.49,.49,.54,.54,.49,.44,.44,.49]
    w,d=widths[i],depths[i]
    h=.16
    mt=[0,1,4,0,2,5,2,4,0,1][i]
    m.slab((0,h*.5,0),(w,h,d),mt,.018+.002*(i%3),rough=.0045,chips=i in (1,2,5,6))
    if i in (0,4,8):
        for k in range(1 if m.low else (i//4+1)):
            m.slab((0,h-.003,d*.5-.052-.031*k),(w-.122,.007,.011),6,.002)
    elif i in (3,6,9):
        for s in [-1,1]:
            x=w*.29*s
            m.slab((x,h-.006,.027),(.064,.014,.20),11,.004)
            if not m.low:
                for z in (-.041,.095): m.lathe((x,h+.001,z),[(0,.012),(.004,.009)],25,8)
    elif i in (1,5):
        m.slab((-.20*w,.062,d*.5-.003),(.23,.082,.009),3,.003,shade=.73)
    if not m.low and i in (2,7):
        for j in range(9):
            m.slab((w*.3+.012*j,.11,.5*d-.002),(.006,.04,.006),6,.002,shade=.6)
    m.mark("上皮",(0,h,0))
    m.mark("阶鼻",(0,h,d/2))

def gutter(m,i):
    w=[1.0,1.25,.84,1.4,.88,1.18,1.38,.68][i]
    d=[.43,.36,.5,.4,.49,.55,.46,.58][i]
    mt=[1,0,1,4,5,0,2,3][i]
    m.slab((0,.047,0),(w,.094,d),mt,.011,rough=.003)
    for s in (-1,1):
        if i==4 and s==1:
            for x in [-w*.31,w*.31]:
                m.slab((x,.143,s*(d*.5-.046)),(w*.37,.109,.092),mt,.012)
        else:
            m.slab((0,.143,s*(d*.5-.046)),(w-.004,.109,.092),mt,.012)
    if i in [1,3,6]:
        n=[0,7,0,9,0,0,6][i]
        for j in range(n):
            m.slab(((j+.5)*w/n-w*.5,.16,0),(w/n*.38,.049,d-.17),11 if i==3 else 0,.009)
    elif i==2 or i==7:
        for j in range(2+i%2):
            m.slab((w*(.24-.24*j),.108,0),(.052,.062,d-.18),4,.008)
    elif i==5:
        for j in (-1,1):m.slab((j*.3,.118,.01),(.07,.059,d*.58),3,.01,.32*j)
    m.mark("溢流",(w*.5,.097,0))
    m.mark("沟心",(0,.095,0))

def stepping(m,i):
    a=[.41,.51,.36,.54,.64,.48,.39,.62][i]
    b=[.35,.42,.38,.47,.34,.49,.36,.46][i]
    h=[.17,.23,.31,.20,.19,.21,.20,.27][i]
    mt=[1,0,4,2,5,3,1,0][i]
    n=6 if m.low else 9+i%4
    rr=[]
    shape=[]
    for j in range(n):
        a0=(j+.12)*TAU/n
        r=m.r.uniform(.84,1.06)
        shape.append((a*r*cos(a0),b*r*sin(a0)))
    for t,k in [(0,.91),(.15,1),(.83,.97),(1,.835)] if not m.low else [(0,1),(1,.89)]:
        ring=[(x*k,t*h,z*k) for x,z in shape]
        if rr:m.join(rr[-1],ring,mt,.56+.24*t)
        rr.append(ring)
    m.face(rr[0],mt,.63,mul(U,-1))
    m.face(rr[-1],mt,.94,U)
    if i in [2,5,7] and not m.low:
        for j in [-1,1]:
            m.slab((j*.09,h-.002,.04),(a*.28,.006,.024),3,.002,.62*j)
    m.mark("落脚",(0,h,0))
def kerb(m,i):
    w=[1.18,1.36,1.5,1.0,.73,1.52,1.12,.85][i]
    h=[.23,.31,.26,.28,.24,.36,.29,.32][i]
    d=[.2,.23,.24,.2,.25,.21,.24,.28][i]
    mt=[1,0,5,1,2,4,3,0][i]
    m.slab((0,h*.42,0),(w,.84*h,d),mt,.019,rough=.004,chips=(i%3==1))
    if i==4 or i==7:
        m.slab((w*.5-d*.5,h*.42,.32),(d,h*.84,.66-d),mt,.021,rough=.003)
    if i%2:
        m.slab((0,h*.91,0),(w*.96,h*.18,d*1.06),mt,.014)
    else:
        for s in (-1,1): m.slab((s*(w*.5-.058),h*.9,0),(.104,.2*h,d*.8),mt,.01)
    if i in [3,6]:
        for j in range(2):
            m.rod((-.19,h*.39+.04*j,d/2),(.19,h*.39+.04*j,d/2),.009,3,6)
    m.mark("路肩端",(w*.5,h*.84,0))

def bridge(m,i):
    mt=[1,0,4,0,5,2,3,1,0,4,3,0][i]
    if i in [0,1,2]: # 拱券分段
        rr,thick,ang,dep=[(5.2,.51,.131,.96),(4.7,.64,.143,1.06),(4.7,.87,.135,1.18)][i]
        n=2 if m.low else 6
        def band(t):
            a=(t-.5)*ang
            return [(r*sin(a),r*cos(a)-rr*cos(ang/2),z) for r,z in [(rr,-dep/2),(rr,dep/2),(rr+thick,dep/2),(rr+thick,-dep/2)]]
        loop=band(0)
        m.face(loop,mt,.77,mul(X,-1))
        for j in range(n):
            nxt=band((j+1)/n)
            for s,normal in enumerate([(0,-1,0),Z,U,mul(Z,-1)]):
                k=(s+1)%4
                m.face([loop[s],nxt[s],nxt[k],loop[k]],mt,.79+.03*s,normal)
            loop=nxt
        m.face(loop,mt,.78,X)
        if i==2:
            m.slab((0,.49,dep*.5),(.38,.48,.09),3,.038)
            m.rod((0,.49,dep*.5+.04),(0,.49,dep*.5+.112),.132,11,12)
        m.mark("券心",(0,0,0))
    elif i in [3,4,5,11]:
        k=.90+.035*(i%4)
        m.slab((0,.095,0),(.52,.19,.52),mt,.038,rough=.005)
        m.slab((0,.19+.38*k,0),(.294,.76*k,.294),mt,.026,rough=.002)
        m.slab((0,.21+.76*k,0),(.38,.115,.38),mt,.026)
        top=.26+.76*k
        if i==3:
            m.lathe((0,top,0),[(0,.138),(.055,.163),(.15,.115),(.216,.036)],1,12)
        elif i==4:
            m.slab((0,top+.076,0),(.278,.155,.278),mt,.034,pi/4)
        elif i==5:
            m.rod((0,top+.126,-.057),(0,top+.126,.057),.157,11,16)
            m.rod((0,top+.126,.057),(0,top+.126,.074),.071,25,10)
        else:
            m.lathe((0,top,0),[(0,.115),(.18,.128),(.195,.172),(.25,.161)],11,12)
        m.mark("栏榫",(.15,.792,0))
        m.mark("灯座",(0,top+.25,0))
    elif i in [6,7,8]:
        w=[1.76,2.12,1.44][i-6]
        m.slab((0,.102,0),(w,.204,.217),mt,.023)
        m.slab((0,.75,0),(w,.146,.226),mt,.023,rough=.002)
        n=3+i%3
        for j in range(n):
            x=w*((j+.5)/n-.5)
            if i==7:
                for s in [-1,1]:
                    m.timber((x-.16*s,.196,0),(x+.16*s,.697,0),.082,.085,mt)
            else:
                m.lathe((x,.18,0),[(0,.075),(.084,.09),(.27,.061),(.39,.091),(.53,.08)],mt,8)
        m.mark("榫头",(w/2,.75,0))
    else:
        m.slab((0,.17,0),(1.28,.34,.43),mt,.039,rough=.004)
        m.slab((0,.40,0),(1.48,.19,.57),mt,.021)
        if i==9:
            for j in range(5):m.slab((j*.236-.472,.235,.222),(.14,.14,.062),1,.018,pi/6)
        else:
            m.slab((0,.577,0),(1.32,.23,.46),mt,.032)
            m.rod((0,.572,.223),(0,.572,.305),.091,11,12)
        m.mark("托梁",(0,.5,0))

for stem,group,fn,names in [
    ("stair","石阶",stair,"单水线 崩鼻补灰 窑青錾纹 双锔长阶 双水线 浸水补棱 折角铜锔 素錾窄阶 三水线 苔口锔阶"),
    ("gutter","排水沟",gutter,"暗河明渠 七齿石箅 拦砂坎 九齿铜箅 侧溢口 鱼骨分水 六齿砂箅 三坎跌水"),
    ("ford","汀步",stepping,"鱼脊 鹅掌 乱箭 半叶 斜渡 燕尾 窄帆 长舟"),
    ("kerb","路沿",kerb,"榫口 扁帽 崖青 回波 转角 脊帽 粉线 回角"),
    ("bridge","桥构",bridge,"弯券 受力券 锁石 蕾头柱 菱头柱 铜鼓柱 玉壶栏 交杵栏 灰瓶栏 叠涩 滴水托 灯础柱")
]:
    for j,title in enumerate(names.split()):register(stem+"_%02d"%(j+1),group,title,fn,j)

def sprout(m,base,h,r,tilt=0,peeled=False):
    x,y,z=base
    n=7 if m.low else 11
    def point(a,t,s=1):
        radius=r*max(.016,(1-t**1.48)**.89)*s
        return (x+tilt*t*t+radius*cos(a),y+t*h,z+radius*sin(a))
    tiers=[0,.16,.52,.78,.96,.995]
    rings=[[point(i*TAU/n,t) for i in range(n)] for t in tiers]
    for k in range(len(rings)-1):
        m.join(rings[k],rings[k+1],22 if peeled or k==0 else [9,16,8,16,22][k],.89)
    m.face(rings[0],22,.8,mul(U,-1))
    m.face(rings[-1],22,.9,U)
    if not m.low:
        for k in range(3 if peeled else 10):
            a=k*2.4; t=.13+k*.066
            p=point(a,t,1.034); q=point(a,t+.15,1.142)
            tip=point(a,min(.998,t+.248),1.44)
            for j in (-1,1):
                edge=point(a+.962*j,t+.05,1.126)
                m.face([p,q,edge],22 if peeled else (8 if k<4 else 16),.82)
                m.face([q,tip,edge],22 if peeled else (9 if k<5 else 16),.94)
    for j in range(2 if not peeled else 0):
        m.leaf(point(j*3,.75,1.2),point(j*3,.91,1.54),add(point(j*3,.99),(.024*(-1)**j,.04,0)),.011,16)

def creel(m,filled):
    # 连续上下交替的篾条，不能只靠格纹贴图表现。
    m.lathe((0,0,0),[(0,.192),(.035,.208),(.308,.263),(.337,.259),(.337,.246),(.054,.191),(.054,.005)],8,24,closed=False)
    m.lathe((0,0,0),[(0,.191),(.053,.191)],9,22)
    if not m.low:
        for i in range(22):
            a=TAU*i/22
            m.rod(radial(.207,.019,a),radial(.273,.33,a),.0065,8 if i%3 else 9,5)
        for j in range(13):
            y=.046+j*.021
            strips=[]
            for dy in (-.009,.009):
                strips.append([radial(.208+y*.197+dy*.201+.0075*cos(i*pi/2+j*pi),y+dy,TAU*i/44) for i in range(44)])
            m.join(*strips,9,.77+.065*(j%3),seed=j*.1)
    for k in [0,1]:
        m.hoop((0,.332-k*.015,0),.263,.011,9 if k==1 else 8)
        m.hoop((0,.017+k*.016,0),.207,.009,8)
    for s in [-1,1]:
        m.cord([(.242*s,.23,-.10),(.263*s,.354,-.10),(.257*s,.436,-.069),(.252*s,.456,0),(.257*s,.436,.069),(.263*s,.354,.10),(.242*s,.23,.10)],.013,9)
    if filled:
        for i in range(8 if not m.low else 5):
            a=i*TAU/(8 if not m.low else 5)
            sprout(m,radial(.153,.136,a),.327+m.r.uniform(0,.138),.061,.045*cos(a))
        for j in range(3):
            sprout(m,radial(.056,.154,j*TAU/3),.465-j*.039,.065,-.01*j)
        for j in range(5 if not m.low else 2):
            a=TAU*j/5+.7
            m.leaf(radial(.12,.274,a),radial(.223,.414,a),radial(.342,.308,a+.16),.039,15)
    m.mark("提手左",(-.252,.452,0)); m.mark("提手右",(.252,.452,0))
    m.mark("背负",(0,.16,-.265))
    m.mark("笋尖",(0,.608,0))
def steamer(m,lid):
    if lid:
        # 笼盖有单独凹入的内腔，最下圈坐在笼沿，上屉笋尖不穿盖。
        m.lathe((0,0,0),[(.117,.005),(.109,.169),(.082,.308),(.058,.379),(0,.386),
                          (0,.412),(.034,.424),(.081,.416),(.113,.333),(.148,.12),(.146,.005)],9,32,closed=False)
        if not m.low:
            for i in range(1,10):
                r=.397-i*.036
                m.hoop((0,.093+(.397-r)*.178,0),r,.006,8 if i%3 else 9,26)
        m.hoop((0,.052,0),.421,.011,8)
        m.cord([(-.095,.137,0),(-.076,.206,0),(-.056,.218,0),(.052,.218,0),(.076,.206,0),(.095,.137,0)],.018,8)
        # 左耳与轴销单独建模。开盖绕左耳旋转，不会离屉悬空。
        m.rod((-.412,.037,-.059),(-.412,.037,.059),.025,11,14)
        m.mark("转轴",(-.412,.037,0))
        m.mark("提钮",(0,.219,0))
    else:
        for j in range(2):
            y=j*.184
            m.lathe((0,y,0),[(0,.393),(.026,.418),(.164,.419),(.184,.406),(.184,.383),(.032,.383)],9,32,closed=False)
            for h in [.017,.165]:m.hoop((0,y+h,0),.415,.011,8,28)
            if not m.low:
                for i in range(8):
                    a=TAU*i/8+.25*j
                    m.rod(radial(.404,y+.061,a),radial(.427,y+.061,a),.01,11,7)
        for i in range(-5,6):
            x=i*.066
            m.slab((x,.274,0),(.061,.021,sqrt(.379**2-x*x)*2),9,.003)
        for j in range(5):
            sprout(m,radial(.221,.286,j*TAU/5),.107,.074,.018,True)
        for s in (-1,1):
            m.timber((-.404,.27,.076*s),(-.412,.406,.076*s),.032,.033,11)
            m.rod((-.412,.406,.059*s),(-.412,.406,.092*s),.029,11,12)
            m.rod((-.412,.406,.092*s),(-.412,.406,.099*s),.014,25,10)
        m.rod((-.412,.406,-.083),(-.412,.406,.083),.012,25,10)
        m.mark("转轴",(-.412,.406,0))
        m.mark("笼盖",(0,.369,0))
        m.mark("出汽",(0,.414,0))
        m.mark("灶口",(0,0,0))
def bowl(m,full):
    m.lathe((0,0,0),[(0,.063),(.014,.068),(.023,.063),(.036,.099),(.072,.141),(.114,.158),(.121,.156),(.123,.149),(.070,.131),(.029,.051)],12,30)
    m.hoop((0,.108,0),.155,.003,13)
    if full:
        m.lathe((0,.076,0),[(0,.11),(.014,.131),(.024,.118)],22,18)
        for j in range(4):
            sprout(m,radial(.066,.092,j*pi/2),.068+j*.007,.035,.027,True)
        for j in range(3):
            m.leaf((0,.128,0),radial(.074,.154,j*2+.2),radial(.119,.131,j*2+.2),.014,15,.004)
        for z in [.035,.052]:m.rod((-.14,.133,z),(.215,.133,z),.004,7,7,tip=.006)
    m.mark("捧碗",(0,.061,0))
def table(m):
    for x in [-.665,.665]:
        for z in [-.325,.325]:
            m.timber((x,.024,z),(x*.928,.739,z*.87),.094,.102,7)
            m.slab((x,.032,z),(.115,.064,.121),0,.009)
        m.timber((x*.973,.24,-.34),(x*.973,.24,.34),.071,.067,8)
    for z in [-.29,.29]:m.timber((-.696,.619,z),(.696,.619,z),.085,.143,7)
    m.timber((-.69,.242,0),(.69,.242,0),.059,.062,8)
    for j in range(4):
        m.slab((0,.739,(j-1.5)*.23),(1.72,.085,.225),8,.01,shade=.78+.042*j,rough=.0015)
    for x in [-.747,.747]:m.slab((x,.69,0),(.072,.08,.91),7,.009)
    m.mark("桌面",(0,.7815,0))
def kiln(m):
    m.lathe((0,0,0),[(0,.678),(.123,.682),(.203,.592),(.676,.52),(.72,.635),(.819,.616)],2,18)
    m.hoop((0,.797,0),.60,.031,11)
    m.lathe((0,.817,0),[(0,.552),(.067,.527),(.115,.396)],0,22)
    m.slab((0,.325,.544),(.514,.36,.186),6,.047)
    for k in range(4):
        x=(k-1.5)*.098
        m.rod((x,.232,.622),(x*.88,.198,.83),.048,28,8)
        m.rod((x,.29,.645),(x+.026,.339+.058*sin(k),.649),.029,14,7,tip=.008)
    m.mark("蒸口",(0,.932,0))
for name,title,fn,args in [
    ("creel","满筐春笋",creel,(True,)),("creel_empty","空篓还埠",creel,(False,)),
    ("steamer","双屉蒸笼",steamer,(False,)),("lid","缠篾盖",steamer,(True,)),
    ("bowl","笋羹碗",bowl,(True,)),("empty_bowl","素釉空碗",bowl,(False,)),
    ("kiln","炭口蒸灶",kiln,()),("table","榫接长案",table,())
]: register(name,"食物与拿取",title,fn,*args)

def roof(m,width,depth,base,rise,mat=30):
    # 悬山顶，边缘反翘，凹曲瓦垄，两坡在屋脊交汇。
    a,b=width/2,depth/2
    nx=8 if m.low else 18
    nz=3 if m.low else 6
    def slope(t,u,s):
        return (t*a,base+rise*(1-u)**1.42+.327*abs(t)**5*u*u,s*u*b)
    for s in (-1,1):
        for i in range(nx):
            t=-1+2*i/nx
            pts=[slope(t,j/nz,s) for j in range(nz+1)]
            nxt=[slope(t+2/nx,j/nz,s) for j in range(nz+1)]
            for j in range(nz):
                vs=[pts[j],pts[j+1],nxt[j+1],nxt[j]]
                m.face(vs,mat,.73+.12*m.r.random(),U,seed=m.r.random())
                if not m.low:
                    m.face([move(p,U,-.106) for p in vs],7,.65,mul(U,-1))
            m.timber(move(pts[-1],U,-.088),move(nxt[-1],U,-.088),.125,.149,7)
            if not m.low:
                m.cord([move(p,U,.026) for p in pts],.048,mat,6)
                m.rod(pts[-1],move(pts[-1],Z,.114*s),.074,mat,8)
                if not i%2:
                    for j in range(nz):m.timber(move(pts[j],U,-.155),move(pts[j+1],U,-.155),.1,.13,8)
        for e in [-1,1]:
            m.cord([move(slope(e,j/nz,s),U,.04) for j in range(nz+1)],.09,mat)
    m.timber((-a,base+rise,0),(a,base+rise,0),.195,.26,mat)
    for s in [-1,1]:
        m.cord([(s*(a-.62),base+rise+.10,0),(s*(a-.12),base+rise+.125,0),(s*a,base+rise+.206,0),(s*(a+.109),base+rise+.415,0)],.09,mat,8)
def shutter(m):
    # 可拆卸的冰裂纹木窗，窗洞保留层次。
    for s in [-1,1]:
        m.slab((s*.614,.788,0),(.075,1.58,.113),7,.008)
        m.slab((0,.788+s*.755,0),(1.3,.071,.126),7,.008)
    if not m.low:
        for i in range(4):
            for j in range(5):
                x=(i-1.5)*.286
                y=.788+(j-2)*.281
                for k in [-1,1]:
                    m.timber((x-.141,y,.004),(x,y+.138*k,.004),.025,.031,8)
                    m.timber((x+.141,y,.004),(x,y+.138*k,.004),.025,.031,8)
    for i in [-1,0,1]:
        m.timber((i*.287,0,0),(i*.287,1.575,0),.031,.047,7)
    m.mark("窗栓",(.58,.765,.068))
def shop(m,style):
    plaster=[3,2,1][style]
    frame=[7,10,7][style]
    # 门内净宽 3.52，三面围护。地面由分层行走面接到门槛。
    for s in [-1,1]:
        x=3.392*s
        m.slab((x,1.94,0),(.202,3.88,6.96),plaster,.021,shade=.78)
        m.slab((x,.227,0),(.292,.45,6.97),0,.023)
        for k in [-1,0,1]:
            m.slab((x,2.0,k*3.368),(.29,4.0,.29),frame,.018)
        m.slab((x,3.726,0),(.323,.381,7.12),7,.024)
        # 山墙外缘与承梁
        m.face([(s*3.46,3.73,-3.4),(s*3.46,3.73,3.4),(s*3.46,5.86,0)],plaster,.67,mul(X,s))
        for k in [-1,1]:m.timber((3.5*s,3.83,3.46*k),(3.5*s,5.852,0),.166,.177,7)
        m.timber((s*3.5,3.798,0),(s*3.5,5.76,0),.166,.143,7)
        xc=s*2.568
        for y,h,material in [(.479,.956,plaster),(2.95,.81,frame)]:
            m.slab((xc,y,3.374),(1.65,h,.201),material,.019,shade=.73)
        m.slab((xc,1.732,3.316),(1.65,1.6,.058),13 if style==1 else 20,.009,shade=.78)
        win=Mesh36(m.low)
        shutter(win)
        m.bake(win,(xc,.947,3.447))
        m.slab((xc,.14,3.424),(1.693,.28,.248),1,.022)
        m.slab((xc,.918,3.463),(1.73,.104,.36),7,.009)
        for k in [1.862,3.33]:
            m.slab((s*k,.139,3.323),(.378,.278,.388),0,.045)
            m.rod((s*k,.234,3.323),(s*k,3.835,3.323),.134,frame,10)
            m.hoop((s*k,.343,3.323),.133,.018,11,12)
            m.slab((s*k,3.627,3.355),(.363,.163,.576),7,.025)
            m.slab((s*k,3.76,3.425),(.447,.129,.873),8,.024)
            m.timber((s*k,3.033,3.365),(s*k,3.826,4.105),.106,.11,7)
    m.slab((0,1.944,-3.388),(6.793,3.888,.214),plaster,.018,shade=.74)
    m.slab((0,.193,-3.367),(6.8,.386,.346),0,.027)
    for z in [-3.346,3.338]:
        m.slab((0,3.55,z),(7.245,.63,.26),frame,.018)
        m.slab((0,3.203,z),(7.292,.091,.324),8,.011)
    for j in range(-2,3):
        m.timber((j*1.524,3.727,-3.91),(j*1.524,3.727,3.944),.14,.154,7)
    if not m.low:
        for i in range(9):
            x=-3.09+i*.77
            m.slab((x,.232,-3.199),(.754,.426,.173),[0,1,4][i%3],.022,rough=.004)
        for j in range(7):
            x=-2.58+j*.86
            m.slab((x,2.30,-3.254),(.047,2.82,.083),7,.005)
    roof(m,8.453,8.73,4.12,1.875,[30,4,0][style])
    m.mark("门心",(0,0,3.5))
    m.mark("门楣",(0,3.166,3.578))
    m.mark("纸灯左",(-1.85,3.71,4.047))
    m.mark("纸灯右",(1.85,3.71,4.047))
    m.mark("窗心",(2.56,1.74,3.41))
    m.mark("陈设",(0,0,-1.85))
def gallery(m):
    # 五米长的廊节。立柱落在通行净宽以外，坡地另加垫础。
    for s in [-1,1]:
        m.slab((s*2.677,.201,0),(.448,.402,.445),0,.043)
        m.rod((s*2.677,.36,0),(s*2.677,3.915,0),.148,7,10)
        for k in [-1,1]:m.timber((s*2.68,3.152,0),(s*2.68,3.871,k*1.115),.11,.13,8)
        m.timber((s*2.68,3.881,-2.5),(s*2.68,3.881,2.5),.237,.222,7)
    m.timber((-2.928,3.85,0),(2.928,3.85,0),.217,.282,7)
    r=Mesh36(m.low)
    roof(r,5.04,6.39,4.132,1.222,30)
    m.bake(r,(0,0,0),pi/2)
    m.mark("廊柱",(2.677,0,0))
def lamp(m):
    m.lathe((0,.21,0),[(0,.107),(.055,.181),(.18,.233),(.403,.249),(.612,.222),(.707,.165),(.749,.103)],14,20)
    for j in range(6 if m.low else 12):
        a=j*TAU/(6 if m.low else 12)
        m.cord([radial(r,h,a) for r,h in [(.12,.222),(.233,.395),(.251,.611),(.224,.818),(.123,.946)]],.006,24,4)
    for h in [.216,.964]:
        m.lathe((0,h-.033,0),[(0,.148),(.031,.153),(.064,.134)],7,12)
        m.hoop((0,h,0),.15,.007,25,16)
    m.cord([(-.101,.972,0),(0,1.174,0),(.101,.972,0)],.013,7)
    m.lathe((0,0,0),[(0,.044),(.119,.026),(.15,.04),(.182,.022),(.215,.017)],24,9)
    m.mark("提梁",(0,1.174,0))
    m.mark("灯芯",(0,.589,0))
def lamp_post(m):
    m.lathe((0,0,0),[(0,.29),(.081,.306),(.169,.229),(.461,.181),(.493,.227),(.535,.215)],0,10)
    m.rod((0,.49,0),(0,3.175,0),.113,7,10,tip=.078)
    m.timber((0,2.96,-.317),(0,2.96,1.231),.113,.155,8)
    m.timber((0,2.445,0),(0,2.96,.592),.094,.098,7)
    for y in [.607,2.85,3.08]:m.hoop((0,y,0),.108 if y<1 else .081,.018,11,12)
    obj=Mesh36(m.low)
    lamp(obj)
    m.bake(obj,(0,1.779,.919))
    m.mark("灯芯",(0,2.368,.919))
def wisps(m,style):
    n=[12,17,14,21][style]
    for i in range(n//2 if m.low else n):
        a=m.r.random()*TAU
        h=m.r.uniform(.09,.285)*(1+style*.42)
        r=m.r.uniform(.025,.123)
        p=radial(r*.42,0,a)
        q=radial(r*.73,h*.7,a)
        t=radial(r+h*.23,h,a+.314)
        m.leaf(p,q,t,.018+.005*style,[15,16,17,29][(i+style)%4])
        if style==3 and i%4==0:
            m.rod(p,t,.009,16,5)
            m.rod(t,move(t,U,.108),.024,2,7,tip=.013)
def crock(m,style):
    mt=[2,23,4][style]
    h=.584+style*.059
    m.lathe((0,0,0),[(0,.181),(.045,.19),(.153,.253),(.314,.302),(h-.141,.262),(h-.083,.166),(h-.038,.149),(h-.026,.195),(h,.197),(h,.148),(h*.7,.16)],mt,24)
    m.hoop((0,h-.036,0),.188,.013,11)
    m.hoop((0,.225,0),.286,.008,3)
    if not m.low:
        for s in [-1,1]:
            m.cord([(.167*s,h-.071,0),(.295*s,h-.072,0),(.317*s,h-.124,0),(.272*s,h-.234,0)],.024,mt)
    m.mark("罐口",(0,h,0))

for title,name,fn,args in [
    ("冰纹槛窗","lattice",shutter,()),("粉墙茶屋","teahouse",shop,(0,)),
    ("赤梁灶间","kitchen",shop,(1,)),("青砖船栈","store",shop,(2,)),("滴水廊","gallery",gallery,()),
    ("蜜蜡灯","lantern",lamp,()),("渡头挑灯","guide_light",lamp_post,())
]: register(name,"门窗与灯廊",title,fn,*args)
for j,t in enumerate(["石缝草","阴苔卷叶","石菖蒲","褐穗水烛"]):register("grass%d"%j,"岸生",t,wisps,j)
for j,t in enumerate(["粗陶","青釉","窑黑"]):register("jar%d"%j,"食物与拿取",t+"储罐",crock,j)

def skiff(m):
    """带拱篷的缆舟。原点为龙骨最下端。"""
    n=10 if m.low else 18
    def p(i,h,s):
        t=i/n*2-1
        w=(.64+.31*h)*(1-.957*t*t)
        return (s*w,.741*h+.585*abs(t)**3,4.41*t)
    for j in range(n):
        m.face([p(j,0,-1),p(j,0,1),p(j+1,0,1),p(j+1,0,-1)],7,.65,mul(U,-1))
        for s in [-1,1]:
            for h in range(3):
                m.face([p(j,h/3,s),p(j+1,h/3,s),p(j+1,(h+1)/3,s),p(j,(h+1)/3,s)],7 if h%2 else 8,.62+h*.115,mul(X,s))
            m.timber(p(j,1,s),p(j+1,1,s),.078,.082,7)
            if not m.low:m.timber(p(j,.51,s),p(j+1,.51,s),.046,.063,10)
        if 0<j<n-1:
            m.timber(p(j,.48,-1),p(j,.48,1),.088,.224,8,.73+j%4*.044)
    for j,z in enumerate([-2.111,-1.342,-.577,.185,.946]):
        rr=[(.926*cos(k*pi/12),.687+1.393*sin(k*pi/12),z) for k in range(13)]
        m.cord(rr,.035,9 if j%2 else 8)
        if j:
            for k in range(12):
                m.face([prev[k],prev[k+1],rr[k+1],rr[k]],13 if j!=3 else 20,.83,sub(rr[k],(0,.673,z)))
        prev=rr
    for z in [-3.162,2.208,3.326]:
        w=(1-.046*z*z)*1.627
        m.slab((0,.784,z),(w,.079,.284),8,.015)
    m.rod((-.475,.747,1.706),(-1.131,1.027,4.36),.044,8,9)
    m.timber((-1.131,1.027,4.36),(-1.288,1.083,5.05),.21,.05,7)
    m.mark("缆眼",(0,1.16,4.213))
    m.mark("吃水",(0,.414,0))
def wheel(m):
    # 双圈榫接木轮，绕 Z 轴在轴心挂点转动。直径 21.6 米。
    n=24 if m.low else 36
    def p(i,r,z):return (cos(TAU*i/n)*r,sin(TAU*i/n)*r,z)
    for s in [-1,1]:
        for j in range(n):
            for r in [9.422,10.297]:
                m.timber(p(j,r,s*.813),p(j+1,r,s*.813),.227,.246,7)
            if j%3==0:
                m.timber(p(j,.51,s*.633),p(j+.3,10.224,s*.813),.223,.194,8)
                m.timber(p(j,5.63,s*.755),p(j+3,8.93,s*.824),.121,.163,7)
            if not m.low:m.rod(p(j,9.501,s*.827),p(j,9.501,s*.991),.077,11,8)
    for j in range(n):
        m.timber(p(j,9.9,-1.058),p(j,9.9,1.058),.17,1.19,8)
        if not m.low or j%2==0:
            m.rod(p(j+.24,10.501,-.946),p(j+.24,10.501,.946),.254,9,9)
            for s in [-1,1]:m.rod(p(j+.24,10.501,s*.673),p(j+.24,10.501,s*.756),.268,7,9)
    m.rod((0,0,-2.393),(0,0,2.393),.663,7,16)
    for s in [-1,1]:
        m.rod((0,0,s*2.264),(0,0,s*2.453),.81,11,16)
        m.rod((0,0,s*2.423),(0,0,s*2.671),.314,25,12)
    m.mark("轴心",(0,0,0))
def bollard(m):
    m.slab((0,.096,0),(.742,.192,.69),1,.039,rough=.009)
    m.lathe((0,.17,0),[(0,.244),(.148,.176),(.463,.139),(.509,.202),(.614,.211),(.662,.153)],0,11)
    for j in range(4 if not m.low else 2):
        m.hoop((0,.381+j*.047,0),.179,.026,8,16)
    m.mark("系缆",(0,.428,0))
def rock(m,index):
    # 片岩顺层错移，四种结构面。有阴影底边，不以噪声高度图封顶。
    n=7 if m.low else 12+index
    edge=[m.r.uniform(.79,1.1) for j in range(n)]
    levels=[(0,.86),(.29,1),(.8,.876),(1,.59)] if m.low else [(0,.893),(.088,1),(.292,.966),(.324,1.02),(.592,.941),(.744,.923),(.79,.978),(.912,.82),(1,.64)]
    r0=m.r.uniform(-.38,.32)
    for i,(t,k) in enumerate(levels):
        rad=[]
        for j in range(n):
            a=j*TAU/n+r0+.088*t
            r=k*edge[j]*m.r.uniform(.91,1.06)
            x,z=r*cos(a),r*sin(a)
            rad.append((x+t*r0,(t+.074*x*t+.032*z*t)*2,z*.863+t*.071))
        if i>0:
            for j in range(n):
                s=(j+1)%n
                material=19 if i in [3,6] and not m.low and j%4 else (18 if index!=3 else 19)
                m.face([old[j],rad[j],rad[s]],material,.54+.22*t+.125*m.r.random())
                m.face([old[j],rad[s],old[s]],material,.49+.24*t+.115*m.r.random())
        else:
            for j in range(n):m.face([(0,0,0),rad[j],rad[(j+1)%n]],18,.49,mul(U,-1))
        old=rad
    for j in range(n):m.face([old[j],old[(j+1)%n],(r0,2.14,0)],18,.884,U)
def willow(m):
    # 水口偏向光源生长的曲干与垂枝，采用实体窄叶。
    trunk=[(0,0,0),(-.115,.6,.093),(.318,1.4,.121),(.365,2.14,-.128),(.877,2.94,.102),(1.11,3.756,.139)]
    for i in range(5):
        m.rod(trunk[i],trunk[i+1],.222-.028*i,7,8,tip=.227-(i+1)*.028)
    for j in range(6 if m.low else 10):
        a=j*2.39
        root=trunk[2+j%3]
        q=add(root,radial(.941,.731,a))
        t=add(q,radial(.834+m.r.random()*.679,.313+m.r.random(),a+.33))
        m.rod(root,q,.08,7,7,tip=.064)
        m.rod(q,t,.064,7,7,tip=.022)
        for k in range(2 if m.low else 5):
            s=add(t,radial(m.r.uniform(.27,.95),.107+.183*m.r.random(),k*2.412))
            m.rod(t,s,.017,8,6,tip=.009)
            l=m.r.uniform(.75,2.334)
            def branch(u): return add(s,(.275*u+.167*sin(u*3),-l*u,.073*sin(u*6)))
            for i in range(1 if m.low else 6):
                u=i/(1 if m.low else 6)
                p=branch(u)
                b=branch(u+(1 if m.low else 1/6))
                m.rod(p,b,.007,15,4)
                for sg in (-1,1):
                    m.leaf(p,add(mix(p,b,.4),(.092*sg,.031,.018)),add(b,(.042*sg,-.094,.047)),.081 if m.low else .035,15 if i%2 else 16,.013)
def bundles(m,style):
    if style==0:
        for i in range(6 if not m.low else 3):
            m.hoop((0,.029+i*.043,0),.336-.009*i,.024,8,20)
        m.cord([(.341,.038,0),(.416,.025,.25),(.528,.032,.4),(.619,.033,.405),(.683,.026,.317),(.672,.026,.21),(.471,.033,.123)],.024,9)
    elif style==1:
        for j in range(11 if not m.low else 6):
            a=TAU*j/(11 if not m.low else 6)
            m.rod(radial(.103,0,a),radial(.094,.85+.19*m.r.random(),a+.326),.035,9,7)
        for y in [.226,.63]:m.hoop((0,y,0),.139,.019,7)
    elif style==2:
        m.lathe((0,0,0),[(0,.24),(.079,.304),(.38,.334),(.509,.283),(.587,.104),(.632,.071),(.718,.132)],20,12,scale=(1,.74))
        m.hoop((0,.644,0),.089,.021,7)
    elif style==3:
        for j in range(4):
            m.slab((0,.033+j*.063,0),(.68,.058,.379),13 if j%2 else 20,.016,j*.041)
        for x in (-.188,.188):m.slab((x,.139,0),(.062,.276,.462),9,.009)
    elif style==4:
        m.slab((0,.034,0),(.826,.068,.468),8,.021)
        m.rod((.23,.106,0),(.5,.138,0),.031,7)
        m.slab((.117,.104,.009),(.265,.059,.153),11,.005)
        for x in [-.272,-.185,-.101]:sprout(m,(x,.067,.03),.124,.052,.026,True)
    else:
        for s in [-1,1]:
            m.slab((.332*s,.333,0),(.088,.666,.148),7,.011)
        m.slab((0,.571,0),(.917,.414,.087),8,.022)
        for k in range(5):
            x=-.297+.15*k
            m.slab((x,.571,.048),(.085,.245,.012),20 if k%2 else 10,.002)

for title,name,fn in [("乌篷缆舟","skiff",skiff),("三十六斗水车","wheel",wheel),("旧绳石桩","bollard",bollard),("垂水柳","willow",willow)]:
    register(name,"水岸",title,fn)
for i,t in enumerate(["层岩","反倾岩","窄盖岩","褐铁岩"]):register("rock%d"%i,"水岸",t,rock,i)
for i,t in enumerate(["旧缆盘","筏竹束","米袋","封账簿","笋案刀","木筹板"]):register("bundle%d"%i,"近景叙事",t,bundles,i)

from quay36_craft import register_craft
register_craft(register)

def catalog():
    bank=Archive36("kit")
    records={}
    for key in BUILDERS:
        obj=make(key)
        lod=make(key,True)
        n=len(obj.f)//3; l=len(lod.f)//3
        assert n>=l and l>0,(key,n,l)
        bank.write(key,obj)
        bank.write(key+"~",lod)
        b=obj.bounds()
        records[key]={**obj.info,"bounds_m":b,"size_m":[round(b[1][j]-b[0][j],5) for j in range(3)],
                      "triangles":[n,l],"normalized":[0,0,0,0,0,0,1,1,1],
                      "materials":sorted({MATS[round(v*255)][0] for v in obj.c[::4]}),"hooks":obj.hooks}
    bank.close()
    json_write(DATA/"36_catalog.json",records,2)
    print("独立原件",len(records),"原模与低模三角",sum(i["triangles"][0] for i in records.values()),sum(i["triangles"][1] for i in records.values()))
if __name__=="__main__": catalog()
