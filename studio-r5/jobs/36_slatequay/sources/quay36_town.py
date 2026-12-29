"""从水埠取笋至分食、带回。沿河扇形踏步与转接廊下的短环。"""
from quay36_place import *

def moonfront(w):
    # 西侧河心绕着半月埠流动。径向石券按实际半径排缝，保持可退回的连续踏面。
    base=(-7,-3.2,-24.5)
    n=34
    hooks=[]
    def band(a,k,y):
        return add(base,(-cos(a)*k*.554,y,sin(a)*k))
    # 直边接入后街北段，外沿投向水上。
    for i in range(n):
        a,b=[-.5*pi+pi*j/n for j in [i,i+1]]
        p0=(-7,-3.2,-24.5+sin(a)*5.5)
        p1=(-7,-3.2,-24.5+sin(b)*5.5)
        # 内侧起始边界略退，最端点保留非退化面。
        ring0=[p0,p1]
        for j in range(6):
            y=-.16*j
            r=6.75+1.05*j
            e,f=band(a,r,y),band(b,r,y)
            q=[(p[0],-3.2+y,p[2]) for p in ring0]
            m=w.mesh(e)
            # 边缘处用窄直腰保证两条直边都能闭合。
            quad=[q[0],q[1],f,e]
            w.floor(quad,[1,0,1,4,5,1][j],"扇埠",True,2)
            m.face([e,f,move(f,U,-.167),move(e,U,-.167)],0,.68,(-1,0,sin(a)))
            m.face([move(e,U,.002),move(f,U,.002),move(f,U,-.018),move(e,U,-.018)],3,.85)
            if j==5:
                m.face([e,f,move(f,U,-1.832),move(e,U,-1.832)],1,.622)
                if i in (5,13,22,30):
                    q=mix(e,f,.5);q=move(q,X,.207)
                    w.put("bollard",q,0,.89,1)
                    hooks.append(move(q,U,.428*.89))
                    w.box(move(q,U,.36),(.658,.75,.641),0,"系舟")
                if i%3==1:w.put("grass3",move(e,U,-.719),R.random()*TAU,1.6,1)
            ring0=[e,f]
    # 桨、绳索与吃水都有明确的接触高度。
    for boat,r in [((-16.045,-4.93,-25.47),.051),((-15.583,-4.93,-35.971),-.48)]:
        eye=add(boat,yaw((0,1.16,4.213),r))
        post=min(hooks,key=lambda p:length(sub(p,eye)))
        w.skiff(boat,r,1,post)
    # 水轮榫座伸入水下，支柱在轮圈之外。
    p=(-17.91,5.873,-49.434)
    w.special["wheel"]=p
    for s in [-1,1]:
        m=w.mesh(p,"far")
        for j in [-1,1]:
            m.timber(add(p,(j*2.711,-11.844,s*2.124)),add(p,(j*.252,.285,s*2.124)),.384,.433,7)
        m.timber(add(p,(-2.166,-.148,s*2.174)),add(p,(2.166,-.148,s*2.174)),.391,.526,8)
    w.sources.append(["wheel",p,"三十六斗水车"])
    w.sources.append(["river",[-11,-4.1,-27],"纤绳拍水"])

def stonebridge(w):
    pts=[(65+i*.5,3.2+1.8*sin(pi*i/60)**2,-24) for i in range(61)]
    w.ribbon("arch",pts,7.56,1,"桥上",1,False)
    w.link("听轮石桥","rise","landing","桥上",pts)
    # 券底以真实椭圆截面留出纤道与船道。券顶和行走面是两层。
    def under(x):
        t=min(1.,abs(x-80)/11.7)
        return 3.943-8.031*(1-sqrt(1-t*t))
    def at(x):
        return 3.2+1.8*sin(pi*(x-65)/30)**2
    for j in range(80):
        x=65+j*.375
        u=x+.375
        aa=(x,under(x),-27.78); ab=(u,under(u),-27.78)
        ba=(x,under(x),-20.22); bb=(u,under(u),-20.22)
        m=w.mesh(aa,"arch")
        m.face([aa,ab,bb,ba],1,.583,mul(U,-1),flag=3)
        w.wall([aa,ab,bb,ba])
        for k,s in enumerate([-1,1]):
            p,q=(aa,ab) if k==0 else (ba,bb)
            normal=mul(Z,s)
            m.face([p,q,(u,at(u),q[2]),(x,at(x),p[2])],0,.756,normal,flag=3)
            if 68.32<x<91.7:
                l=move(p,Z,s*.044)
                r=move(q,Z,s*.044)
                m.face([l,r,move(r,U,.51),move(l,U,.51)],1 if j%3 else 3,.882,normal,seed=R.random())
                m.timber(move(l,U,.036),move(r,U,.036),.096,.094,1)
    for s in [-1,1]:
        for j in range(16):
            x=65+2*j; z=-24+s*3.616
            p=(x,at(x),z)
            key=[4,5,6,4][j%4] if j not in (0,8,15) else 12
            w.put("bridge_%02d"%key,p,0,1,2)
            if j==15 and s<0:
                w.lamp((95.564,3.2,-28.581),pi/2,.83)
            elif j==15 and s>0:
                # 桥南出栏处要能带着速度回身下阶，灯脚退到回程阶东侧。
                w.lamp((97.872,3.2,-20.048),pi,.83)
            elif j in (0,8,15):w.lamp(move(p,X,.346),pi if s>0 else 0,.83)
            if j<15:
                rail=[7,8,9][j%3]
                h=(at(x)+at(x+2))*.5
                w.put("bridge_%02d"%rail,(x+1,h,z),0,(1.73/[1.76,2.12,1.44][rail-7],1,1),2,slope_x=(at(x+2)-at(x))*.5)
                w.box((x+1,h+.472,z),(2.03,.932,.394),0,"桥栏")
    for j in range(2):
        x=67.016+j*25.976
        for k in range(7):
            w.put("bridge_%02d"%(10+k%2),(x,-3.932+1.013*k,-24),0,(2.16,1.47,12.87),2)
        w.box((x,-.574,-24),(2.945,6.639,7.586),0,"桥墩",True)
    # 券侧的缘石，三种券件共用榫宽。
    for j in range(21):
        x=72.5+.75*j
        for z in (-27.816,-20.184):
            w.put("bridge_%02d"%(3 if j==10 else 1+j%2),(x,under(x)+.074,z),0,(1.07,.71,.196),2)
    w.note("bridge",xyz(81,-24,4.98),"顶券上的铜月","石匠最后推入的那块拱券，嵌了一枚半月铜钉。水车每转一轮，它便借一回灯火。")
    # 锁券落在拱顶，铜片随桥背坡面起伏。珠母只嵌两粒在月缺处，供逆向寻路。
    m=w.mesh((80,5,-24))
    def cap(x,z,h):
        return (80+x,at(80+x)+h,-24+z)
    for j in range(28):
        a,b=TAU*j/28,TAU*(j+1)/28
        edge=[cap(r*cos(t),r*sin(t),.005) for r,t in ((.356,a),(.356,b),(.314,b),(.314,a))]
        m.face(edge,11,.927,U)
        m.face([cap(0,0,.004),edge[2],edge[3]],4,.847,U)
    def crescent(a,inside):
        return cap(.223*cos(a),(.113 if inside else .238)*sin(a)+.021,.008)
    for j in range(18):
        t,u=pi*j/18,pi*(j+1)/18
        q=[crescent(t,False),crescent(u,False),crescent(u,True),crescent(t,True)]
        if j==0:q=q[:3]
        if j==17:q=[q[0],q[1],q[3]]
        m.face(q,25,.944,U)
    for s in (-1,1):
        m.lathe(cap(.184*s,-.091,.002),[(0,.036),(.006,.036),(.011,.027)],11,12)
        m.lathe(cap(.184*s,-.091,.012),[(0,.022),(.004,.019),(.006,.011)],27,12,.786)
    w.note("rope",xyz(80,-24,-3.2),"擦白的绳槽","桥上踩不到这道白痕。涨水时拖舟的人把纤绳搭在这里，粗糙的石棱已磨成圆弧。")
    w.put("bundle0",(78.241,-3.2,-23),0,.87,1)
    w.put("bollard",(78.168,-3.2,-24.162),0,.74,1)
    w.sources.append(["river",[82.55,-3.489,-24],"桥下暗河"])

def covered(w):
    # 先求平面弧长，再赋均匀的木廊比降。
    path=rounded([xyz(30,-29),xyz(30,-45),xyz(60,-45),xyz(60,-29)],1.48,6.72)
    pp=Spine(path)
    ps=[(p[0],-3.2+6.4*(v/pp.total),p[2]) for p,v in zip(path,pp.arc)]
    w.ribbon("gallery",ps,5.76,8,"木廊",4)
    pivot=len(ps)//2
    w.dot("rainhall",ps[pivot])
    w.link("听雨西廊","split","rainhall","木廊",ps[:pivot+1])
    w.link("听雨东廊","rainhall","rise","木廊",ps[pivot:])
    walk=w.paths["gallery"]
    count=ceil(walk.total/4.861)
    gap=walk.total/count
    for j in range(count):
        t=gap*(j+.5)
        p,d,side,grade=walk.frame(t)
        w.put("gallery",p,phi(d),(1,1,gap/5+.08),2,grade)
        for s in (-1,1):
            q=move(p,side,s*2.677)
            w.box(move(q,U,1.9),(.392,3.8,.39),phi(d),"廊柱")
            if j%3==1 and s==1:
                w.put("lantern",move(move(q,side,-.451),U,2.51),phi(d),.91,1)
                w.light_points.append(roundp(move(move(q,side,-.451),U,3.055)))
                hook=move(move(q,side,-.451),U,2.51+1.174*.91)
                w.mesh(hook).rod(move(hook,U,-.016),move(hook,U,.309),.019,11,8)
                w.mesh(hook).hoop(move(hook,U,.031),.036,.008,25,12)
            if j:
                prev,_,oldside,_=walk.frame(t-gap)
                a=move(q,U,.886); b=move(move(prev,oldside,s*2.677),U,.886)
                w.mesh(q).timber(a,b,.087,.119,7)
                w.mesh(q).timber(move(a,U,-.649),move(b,U,-.649),.081,.127,7)
            w.mesh(q).timber(move(q,U,-5.79),q,.334,.363,7)
        w.box(move(p,U,4.164),(6.022,.347,gap+.244),phi(d),"廊顶")
    a,d,s,_=walk.frame(.54*walk.total)
    w.note("rain",a,"雨记","廊柱上的短绳打了九个结。每一结，都记着篓筐在雨里躲过的一次涨水。")
    w.put("bundle0",move(a,s,1.84),phi(d),.66,1)

def oldstreet(w):
    w.plaza("home",-10,10,-8,8,0,0)
    w.dot("back",(-6,0,2))
    w.link("收笋桌","home","back","街坪")
    w.spots["home"]=(-6,0,2)
    w.table((-7.641,0,2),pi/2)
    w.special["home_meal"]=(-7.641,.7815,2)
    w.put("jar1",(-7.655,.004,3.324),0,.926,1)
    w.put("bundle2",(-8.305,.003,2.92),0,.683,1)
    w.lamp((-8.665,0,1.055),pi/2,.975)
    w.plaza("quay",-7,7,-30,-19,-3.2,1)
    ps=w.steps("first",(0,0,-8),(0,-3.2,-19),7.22,20)
    w.link("初落二十阶","home","quay","石阶",ps)
    w.spots["take"]=(-1.86,-3.2,-24.5)
    w.table(w.spots["take"],pi/2)
    w.special["basket"]=(-1.86,-2.4185,-24.5)
    w.put("creel_empty",(-3.023,-3.198,-25.394),.336,1,1)
    w.put("bundle1",(-3.15,-3.2,-25.89),-.421,.861,1)
    w.lamp((-2.984,-3.198,-23.174),1.436)
    w.lamp((5.513,-3.199,-28.629),pi,.83)
    w.note("old_creel",(-3.183,-3.2,-25.52),"篓底的双结","新篓只系一道结。篾匠留下两道，表示这篓春笋已经留给了夜里的船班。")
    w.note("tide",(-10.381,-3.534,-24.411),"石下三线","浅色的两条线是涨落留下的盐花。最深的一条，是小船每年春天擦过这里的痕迹。")
    moonfront(w)
    w.plaza("alley",7,25,-27,-21,-3.2,4)
    w.plaza("split",25,35,-29,-19,-3.2,0)
    w.plaza("rise",55,65,-29,-19,3.2,3)
    w.plaza("landing",95,111,-29,-19,3.2,1)
    w.link("船巷西","quay","alley","巷",[(7,-3.2,-24)])
    w.link("船巷东","alley","split","巷")
    stair=w.steps("rise",(35,-3.2,-24),(55,3.2,-24),6.0,40)
    w.link("四十阶","split","rise","石阶",stair)
    w.note("brace",(41.47,-1.12,-24),"铜锔子","这里曾碎过一整排阶鼻。茶铺把修壶剩下的锔钉送出来，雨一停，踏过去还能听见清亮的回声。")
    covered(w)
    stonebridge(w)
    # 纤道从水埠绕北沿落在石桥下，朝南循另一列台阶回到前庭。
    line=rounded([(0,-3.2,-30),(0,-3.2,-53),(9,-3.2,-64),(38,-3.2,-67),(70,-3.2,-61),(80,-3.2,-54),(80,-3.2,-49)],2.8,10.9)
    w.ribbon("tow_bend",line,5.5,5,"纤道")
    w.dot("tow",line[-1])
    w.link("回水湾","quay","tow","纤道",line)
    for j in range(14):
        p,d,side,sl=w.paths["tow_bend"].frame(5.5+8.72*j)
        q=move(p,side,2.43)
        if j%3:w.put("bollard",q,phi(d),.71,1)
        else:w.lamp(q,phi(mul(side,-1)),.867)
        w.put("grass3",move(move(p,side,-2.748),U,-.208),phi(d),1.468,1)
    ps=[(80,-3.2,z) for z in [-49,-36,-24,-12,4]]
    w.ribbon("under",ps,5.5,1,"桥下")
    w.dot("under",ps[2])
    w.link("拱下纤痕","tow","under","桥下",ps[:3])
    w.plaza("pier",75,85,19,29,0,1)
    w.steps("back_stair",ps[-1],(80,0,16),5.5,20)
    w.ribbon("back_lip",[(80,0,16),(80,0,19)],5.5,1,"巷")
    w.link("纤道回升","under","pier","石阶",ps[2:]+[(80,0,16)])
    w.plaza("garden",91,101,19,29,0,5)
    w.steps("return",(96,3.2,-19),(96,0,1),5.83,20)
    w.ribbon("return_alley",[(96,0,1),(96,0,19)],5.83,0,"巷")
    w.link("饭后踏阶","landing","garden","石阶",[(96,3.2,-24),(96,3.2,-19),(96,0,1)])
    w.plaza("",85,91,21,27,0,8,True,True,"木廊")
    w.link("木排","garden","pier","木廊")
    ps=rounded([(10,0,0),(37,0,0),(51,0,5),(58,0,20),(66,0,24),(75,0,24)],1.85,6.168)
    w.ribbon("homeward",ps,6.54,2,"巷")
    w.link("粉墙归巷","pier","home","巷",ps[::-1])
    for j in range(7):
        p,d,side,_=w.paths["homeward"].frame(j*10.463+2.241)
        s=-1 if j%2 else 1
        w.lamp(move(p,side,s*3.013),phi(mul(side,-s)),.92)
        if j in (1,4,6):w.put("willow",move(move(p,side,s*3.061),U,-.04),phi(side),1.01,2)
    rooms=[
        ("salt","盐花茶屋",(12.687,-3.2,-17.5),pi,"teahouse",2,"alley","盐包的耳朵","盐袋口捏成一对小耳，船家摸一摸就能在黑暗里分辨粗细。茶碗里只消撒一点。"),
        ("account","分船账栈",(21.024,-3.2,-17.5),pi,"store",3,"alley","分账旧簿","旧簿的末页只记碗数。每个划桨的人收工时都能在这里领一份热饭。"),
        ("reed","篾匠铺",(30,-3.2,-15.5),pi,"store",1,"split","竹篾听雨","廊顶漏水那一夜，匠人拆开自家的竹帘，把最后一扎篾条送去了桥头。"),
        ("lamp","续灯间",(60,3.2,-15.5),pi,"teahouse",5,"rise","朝北的一面","木筹朝北，是这班船还没有回来。铺里的人会把桥头的灯继续留着。"),
        ("steam","竹汽蒸房",(103,3.2,-32.5),0,"kitchen",4,"landing","笼壁上的刻度","第一道浅痕蒸嫩笋，第二道留给老笋。最上面一圈，是师傅替徒弟扶稳竹盖的手印。"),
        ("share","停桨饭堂",(106,3.2,-15.5),pi,"teahouse",2,"landing","不收的空碗","靠船的一席常年摆着空碗。迟到的人不必开口，坐下就能吃。"),
        ("oar","理缆坊",(0,0,11.5),pi,"store",0,"home","缆上新麻","拧进旧绳里的新麻是今晨拆的。多出来的一截留给装了热碗的提篮。")
    ]
    for uid,title,p,r,style,fu,parent,nm,text in rooms:
        w.room(uid,title,p,r,style,fu)
        door=add(p,yaw((0,0,3.5),r))
        n=w.nodes[parent]
        w.link(title,parent,uid,"屋内",[(door[0],p[1],n[2]),door])
        w.note("h_"+uid,add(p,yaw((1.941,0,.223),r)),nm,text)
    w.note("mill",(0,-3.2,-49),"三十六声","舀斗漾上来的水先过磨房，才沿石槽流进小灶。数到第三十六声，值夜的人便换一班。")
    w.note("herb",(64.51,0,23.538),"长在归路的香草","灶间把洗过笋的水往这里泼。第二年，返程的人已经能顺手摘到一把香草。")
    # 近处的物件可供单独检查，未用其他区资源。
    for j in range(8):
        w.put("gutter_%02d"%(j+1),(8.514+2.021*j,-3.382,-26.735),0,(1.1,1,1),1)
        w.put("kerb_%02d"%(j+1),(8.416+2.031*j,-3.369,-21.097),pi,1,1)
        w.put("ford_%02d"%(j+1),(-5.546,-.18-.16*j,-8.292-.552*j),pi/2,1,1)
    for j in range(28):
        x=7.273+.615*j
        w.put("grass%d"%(j%3),(x,-3.202,-26.887+R.random()*.228),R.random()*TAU,R.uniform(.394,.812),0)
    for d in (-1,1):
        for j in range(7):
            w.put("kerb_%02d"%(1+(j%6)),(d*9.801,-.154,-6.573+2.051*j),pi/2,1,1)
    w.lamp((-4.678,.002,-6.818),.753,.936)
    w.lamp((4.811,.002,-6.721),-.84,1.084)
    for x in (-5.66,5.83):
        w.put("willow",(x,.002,-6.367),.591*x,1.19 if x<0 else .886,2)
    w.put("lattice",(-3.191,.011,7.731),pi,.667,1)
