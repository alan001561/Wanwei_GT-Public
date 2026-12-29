"""从石匠、陶匠和磨坊主的工序构造可拆母件。每件原点都在承托面。"""
from cedar_mesh import *

def leaf(m,a,b,w,mat='leaf',k=1,side=None,rise=.03):
    d=unit(sub(b,a));v=unit(cross(d,UP if abs(d[1])<.9 else Z)) if side is None else unit(side)
    mid=add(mix(a,b,.46),(0,rise,0));l=add(mid,mul(v,-w));r=add(mid,mul(v,w));e=add(mid,(0,w*.3,0))
    for edge,s in ((l,.02),(r,.98)):
        m.tri(a,edge,e,mat,k,[(.5,.01),(s,.45),(.5,.46)],UP);m.tri(e,edge,b,mat,k,[(.5,.46),(s,.45),(.5,.99)],UP)

def volute(m,x,y,z,s,side=1):
    line=[]
    for a in range(17):
        t=-pi*.8+a*pi*.145;r=s*(1-.048*a)
        line.append((x+side*cos(t)*r,y+sin(t)*r,z))
    for a,b in zip(line,line[1:]):m.beam(a,b,s*.15,'limestone',.94,5,caps=False)
    m.ellipsoid((x,y,z),(.042,.043,.03),'gold',.96,7,4)

def column(low=False):
    m=Mesh();n=12 if low else 32;q=0 if low else .032
    m.mark('01_础座')
    m.box((0,0,0),(1.16,.22,1.16),'foot',.91,q,base=True)
    m.box((0,.218,0),(1.04,.13,1.04),'chalk',1,q,base=True)
    m.lathe(ORIGIN,[(0,.34),(.48,.34),(.51,.39),(.47,.47),(.38,.49),(.38,.52),(.43,.545),(.42,.61),(.38,.64)],'limestone',1,n)
    m.mark('02_收分柱身')
    prof=[(.38,.615),(.368,1.35),(.345,2.84),(.318,4.02)]
    m.lathe(ORIGIN,prof,'chalk',1,12 if low else 64,0 if low else 16,.064)
    m.lathe(ORIGIN,[(.315,3.965),(.37,4.02),(.37,4.09),(.34,4.11),(.4,4.31),(.51,4.385),(.51,4.46)],'limestone',1,n)
    m.mark('03_桂叶柱头')
    m.box((0,4.44,0),(1.11,.18,1.11),'chalk',1,q,base=True)
    if not low:
        for i in range(12):
            a=tau*i/12;s=cos(a);t=sin(a)
            leaf(m,(s*.337,4.095,t*.337),(s*.535,4.418,t*.535),.094,'chalk',.92,(-t,0,s),.06)
            leaf(m,(s*.345,4.09,t*.345),(s*.55,4.385,t*.55),.023,'gold',.94,(-t,0,s),.078)
        for x in (-.357,.357):
            for z in (-.453,.453):volute(m,x,4.313,z,.119,1 if x>0 else -1)
        for y,r in ((.48,.404),(.653,.38),(3.963,.328),(4.082,.376)):m.ring(ORIGIN,r,y,.019,'gold',.92,24)
        for i in range(9):
            x=m.random.uniform(-.45,.42);r=m.random.uniform(.01,.06)
            m.tri((x,.22,.581),(x+r,.22,.581),(x,.215-r,.581),'slate',.78,aim=Z)
    m.pin('柱底',(0,0,0));m.pin('承梁',(0,4.62,0))
    return m

def portico(low=False):
    m=Mesh();q=0 if low else .025;c=column(low)
    for s in (-1,1):
        m.join(c,(s*2.33,0,0),part='01_左桂柱' if s<0 else '02_右桂柱')
        m.mark('03_拱脚');m.box((s*1.993,2.935,0),(.335,.177,.567),'chalk',1,q)
    m.mark('04_弧券与楔石');m.arch((0,3.026,0),1.91,.35,.565,'chalk',9 if low else 17,0,.743)
    m.mark('05_额枋')
    for y,w,h,d,b in ((4.68,5.82,.13,1.14,'foot'),(4.855,5.68,.225,1.04,'chalk'),(5.047,5.965,.168,1.29,'limestone'),(5.209,6.12,.16,1.41,'roof')):
        m.box((0,y,0),(w,h,d),b,1,q)
    if not low:
        for z in (-.527,.527):
            m.box((0,4.852,z),(5.57,.182,.02),'malachite',.84)
            for i in range(-13,14):m.box((i*.202,4.853,z*1.04),(.103,.103,.04),'gold',.9,.01,yaw=.25)
        for i in range(-12,13):
            m.beam((i*.239,5.288,-.751),(i*.239,5.288,.749),.076,'roof',m.random.uniform(.8,1.05),8)
        for s in (-1,1):
            m.beam((0,4.442,.331*s),(0,4.442,.418*s),.222,'malachite',1,18)
            m.beam((0,4.442,.425*s),(0,4.442,.48*s),.115,'gold',1,12)
    m.pin('门中',(0,0,0));m.pin('檐灯',(-1.65,3.28,.428));m.pin('挂匾',(0,4.77,.71));return m

def jug(low=False,mat='wine',height=1):
    m=Mesh();n=9 if low else 17
    m.lathe(ORIGIN,[(0,0),(.179,0),(.188,.059),(.164,.076),(.251,.226),(.282,.423),(.26,.56),(.205,.642),(.126,.695),(.105,.791),(.158,.831),(.154,.87),(.108,.87),(.085,.802),(.09,.736),(0,.689)],mat,1,n)
    if not low:
        for y,r,t in ((.078,.169,.009),(.48,.281,.011),(.518,.274,.017),(.835,.15,.016)):
            m.ring(ORIGIN,r,y,t,'linen' if y<.7 else 'gold',.93,n)
        for s in [-1,1]:
            a=(s*.117,.764,0)
            for b in [(s*.222,.775,0),(s*.286,.707,0),(s*.278,.633,0),(s*.248,.566,0)]:m.beam(a,b,.035,mat,.97,8);a=b
    return m

def oven(low=False):
    m=Mesh(3);n=12 if low else 30;q=0 if low else .034
    m.mark('01_炉墩与灰槽');m.lathe(ORIGIN,[(0,0),(1.65,0),(1.68,.13),(1.51,.255),(1.49,.781),(1.664,.838),(1.68,.97),(0,.97)],'brick',.86,n)
    m.box((0,.815,1.437),(2.07,.234,1.288),'foot',1,q)
    m.box((0,.945,1.41),(2.15,.073,1.34),'slate',.89,q*.45)
    for s in (-1,1):m.box((.77*s,.36,1.56),(.369,.72,.73),'brick',.91,q)
    m.mark('02_窑顶与烟囱');m.lathe(ORIGIN,[(1.535,.965),(1.509,1.46),(1.347,1.944),(.99,2.267),(.557,2.486),(.22,2.539),(0,2.526)],'limestone',1,n)
    m.lathe((0,2.03,-.46),[(.47,0),(.33,1.072),(.29,1.128),(.38,1.181),(.381,1.322),(.217,1.322),(.21,1.18),(0,1.101)],'roof',.89,n)
    m.mark('03_窑门与明火');m.arch((0,1.226,1.499),.634,.232,.377,'roof',7 if low else 13,0,.93)
    for s in [-1,1]:m.box((s*.74,1.1,1.497),(.214,.271,.38),'roof',.95,q)
    m.box((0,1.104,1.528),(1.274,.28,.078),'black',.75)
    m.wedge((0,1.225,1.542),0,.636,0,.5*pi,.063,'black',.89,skew=.95);m.wedge((0,1.225,1.542),0,.636,.5*pi,pi,.063,'black',.89,skew=.95)
    # 沿开口弧面填实炭膛
    for i in range(14):m.wedge((0,1.216,1.574),.001,.636,pi*i/14,pi*(i+1)/14,.026,'black',.82,skew=.95)
    for i in range(8):m.ellipsoid((-.48+i*.133,1.053,1.637),(.108,.058,.086),'light',.82+.135*(i%2),6,3,.1)
    if not low:
        for i in range(7):
            x=m.random.uniform(-.405,.405); h=m.random.uniform(.105,.289)
            m.beam((x,1.024,1.642),(x+.065,1.032+h,1.635),.064,'light',(1,.68,.33),7,.004)
        for i in range(16):
            y=.123+i//5*.161; x=(i%5)*.189-.385
            m.beam((x,y,1.21),(x-.052,y,1.97+m.random.random()*.067),.096,'bark',.9,7)
    m.pin('入炉',(0,1.025,1.91));m.pin('炉灯',(0,1.49,1.91));m.pin('烟口',(0,3.35,-.46));m.pin('持铲',(1.11,1.095,1.96));return m

def hall(low=False):
    m=Mesh(5);q=0 if low else .064;n=14 if low else 36
    m.mark('01_主殿承台与周壁')
    # 南门开净宽 4.8，侧窗避开柱位
    for s in (-1,1):
        m.box((s*4.975,2.907,7.68),(5.15,5.814,.64),'brick',1,q)
        m.box((s*7.3,1.23,0),(.68,2.46,15.97),'brick',1,q)
        m.box((s*7.3,5.213,0),(.68,1.245,15.97),'limestone',1,q)
        for z in (-6.13,-2.08,2.08,6.13):m.box((s*7.3,3.524,z),(.68,2.14,2.552),'brick',.99,q)
        for z in (-4.1,0,4.1):
            m.arch((s*7.31,3.82,z),.803,.241,.987,'chalk',7 if low else 11,pi/2,.86)
            m.box((s*7.31,2.44,z),(.951,.165,1.892),'foot',1,q)
        for z in (-4.96,4.96):m.join(column(low),(s*4.94,0,z),scale=1.25,part='02_内柱列')
        m.mark('03_下缘水裙');m.box((s*7.31,.287,0),(.86,.574,16.01),'foot',.91,q)
        m.box((s*4.989,.285,7.689),(5.166,.57,.812),'foot',.93,q)
    m.mark('04_背墙');m.box((0,2.91,-7.68),(14.55,5.82,.65),'brick',1,q);m.box((0,5.347,7.68),(5.11,1.021,.64),'limestone',1,q)
    m.join(portico(low),(0,0,8.105),scale=1.103,part='05_前厅桂门')
    m.mark('06_外檐与鼓座');m.lathe(ORIGIN,[(6.117,5.694),(7.84,5.694),(8.04,5.824),(8.23,6.188),(8.12,6.376),(6.989,6.381),(6.94,7.14),(7.07,7.18),(7.07,7.387),(6.224,7.41),(6.117,5.694)],'chalk',.98,n)
    for i in range(4):
        seg=Mesh();seg.box((0,5.964,7.61),(15.998,.449,1.093),'limestone',1,q);seg.box((0,6.287,7.67),(16.429,.212,1.272),'roof',1,q)
        # 方室鼓座的角隅填补
        seg.tri((0,5.86,7.58),(7.51,5.86,7.58),(7.51,5.86,0),'brick',.76,aim=UP)
        m.join(seg,yaw=i*pi/2)
    m.mark('07_带采光孔的陶穹顶');m.lathe(ORIGIN,[(6.946,7.351),(6.69,8.216),(5.81,9.32),(4.49,10.52),(2.835,11.298),(1.31,11.568),(1.235,11.564),(1.235,11.28),(2.765,10.965),(4.348,10.256),(5.591,9.02),(6.219,7.371)],'roof',1,n)
    m.ring(ORIGIN,1.295,11.56,.129,'gold',1,n);m.ring(ORIGIN,6.94,6.74,.13,'malachite',.96,n)
    if not low:
        for i in range(16):
            a=i*tau/16;points=[(r*cos(a),y,r*sin(a)) for r,y in [(6.94,7.34),(6.709,8.205),(5.813,9.333),(4.51,10.532),(2.856,11.319),(1.31,11.572)]]
            for v,w in zip(points,points[1:]):m.beam(v,w,.075,'gold',.785,6,caps=False)
        for s in (-1,1):
            for i in range(9):m.box((s*7.619,1.88,-7+i*1.72),(.126,.112,1.67),'malachite',.93,.017)
    m.pin('南门',(0,0,8.12));m.pin('炉位',(0,0,-3.41));m.pin('采光口',(0,11.4,0));m.pin('西窗',(-7.3,3.03,0));m.pin('东窗',(7.3,3.03,0));return m

def table(low=False):
    m=Mesh();q=0 if low else .018
    m.mark('脚架')
    for x in [-1.205,1.205]:
        for z in [-.422,.422]:
            m.lathe((x,0,z),[(0,0),(.105,0),(.105,.104),(.077,.149),(.072,.652),(.109,.704),(.101,.798)],'wood',.86,6 if low else 10)
        m.box((x,.308,0),(.115,.113,1.013),'wood',.91,q)
    m.box((0,.317,0),(2.575,.126,.117),'wood',.87,q)
    m.mark('案面');m.box((0,.762,0),(2.712,.12,1.014),'wood',.89,q)
    for z in (-.475,-.238,0,.238,.475):m.box((0,.857,z),(2.975,.083,.233),'wood',m.random.uniform(.91,1.08),q)
    m.pin('取物',(0,.899,.26));return m

def bread(low=False):
    m=Mesh(54);m.mark('花瓣饼身');n=10 if low else 23
    m.lathe(ORIGIN,[(0,0),(.162,0),(.211,.021),(.222,.06),(.183,.116),(.105,.148),(0,.147)],'bread',1,n)
    for i in range(8):
        a=i*tau/8;v=(cos(a),0,sin(a));m.ellipsoid(add(mul(v,.172),(0,.067,0)),(.073,.048,.054),'bread',.99,6,4,0,-a)
        if not low:
            leaf(m,add(mul(v,.057),(0,.149,0)),add(mul(v,.19),(0,.11,0)),.025,'flour',.9,rise=.005)
            m.ellipsoid(add(mul(v,.119),(0,.154,0)),(.009,.006,.016),'linen',1,5,3,0,-a)
    m.mark('桂子与笑纹');m.ellipsoid((0,.146,0),(.061,.017,.062),'light',.82,8,4)
    for x in [-.048,.048]:m.ellipsoid((x,.09,.203),(.012,.019,.01),'black',.77,7,4)
    m.beam((-.024,.061,.224),(0,.053,.228),.004,'black',1,5);m.beam((0,.053,.228),(.024,.061,.224),.004,'black',1,5)
    m.pin('捧起',(0,0,-.032));return m

def bowl(m,p,low=False,mat='malachite',full=True):
    n=8 if low else 18
    m.lathe(p,[(.001,.002),(.172,.002),(.191,.042),(.292,.133),(.307,.211),(.282,.22),(.268,.164),(.161,.071),(0,.073)],mat,1,n)
    if full:m.ellipsoid(add(p,(0,.195,0)),(.277,.123,.271),'flour',.99,n,5,.048)
    if not low:m.ring(p,.304,.211,.012,'gold',.92,n)

def awning(m,x,y,z,w,d,low=False,shade='cloth'):
    n=8 if low else 12
    for i in range(n):
        a=x+(i/n-.5)*w;b=a+w/n;material=shade if i%3 else 'linen';steps=2 if low else 5
        pts=lambda xx,t:(xx,y-.324*t-.221*sin(t*pi)-.031*cos((xx-x)*tau/w*n),z+(t-.5)*d)
        for j in range(steps):
            a0,a1=pts(a,j/steps),pts(a,(j+1)/steps);b0,b1=pts(b,j/steps),pts(b,(j+1)/steps)
            m.quad(a0,a1,b1,b0,material,.98,aim=UP)
        p1,p2=pts(a,1),pts(b,1);q1,q2=add(p1,(0,-.248,0)),add(p2,(0,-.248,0))
        m.quad(p1,p2,q2,q1,material,.91,aim=Z);m.tri(q1,q2,add(mix(q1,q2,.5),(0,-.122,0)),material,.99,aim=Z)

def sack(m,p,low=False):
    m.lathe(p,[(.01,0),(.315,0),(.386,.162),(.392,.43),(.315,.69),(.251,.752),(.307,.783),(.28,.852),(.218,.852),(.218,.71)],'linen',.91,8 if low else 16)
    m.ellipsoid(add(p,(0,.8,0)),(.263,.134,.283),'flour',1,9,4,.076)
    m.ring(p,.29,.734,.023,'wood',.93,10)
    if not low:
        for a in (-.65,-.34,0,.34,.65):
            m.beam(add(p,(.324*sin(a),.121,.328*cos(a))),add(p,(.396*sin(a),.342,.396*cos(a))),.009,'cloth',.98,5,caps=False)
        m.beam(add(p,(0,.879,.055)),add(p,(.23,1.228,.04)),.032,'wood',1,8)

def stall(low=False):
    m=Mesh(169);q=0 if low else .02;m.join(table(low),part='01_秤案')
    m.mark('02_帷幔与绳结')
    for x in (-1.67,1.67):
        for z in (-.884,.844):
            m.beam((x,0,z),(x,3.04 if z<0 else 2.731,z),.079,'wood',1,8)
            m.box((x,.117,z),(.284,.234,.273),'foot',1,q)
            if not low:
                for y in (2.202,2.251,2.3,2.35):m.ring((x,0,z),.083,y,.023,'linen',.93,8)
    for z,y in ((-.902,3),(.86,2.644)):m.beam((-1.879,y,z),(1.879,y,z),.072,'wood',.87,9)
    awning(m,0,3.081,0,3.992,1.95,low)
    m.mark('03_撑袋与量碗');sack(m,(-2.29,0,.177),low);sack(m,(-2.104,0,-.646),low)
    bowl(m,(0,.899,.217),low);bowl(m,(-.628,.899,-.188),low,'wine');m.join(jug(low),(.939,.899,-.057),scale=.728)
    m.mark('04_铜秤');m.beam((.492,.899,.246),(.492,1.766,.246),.044,'gold',.92,8)
    m.beam((.135,1.713,.246),(.838,1.809,.246),.031,'wood',1,7)
    for x,y in ((.149,1.713),(.809,1.8)):
        for z in (.127,.366):m.beam((x,y,.246),(x,y-.32,z),.007,'wood',1,5)
        m.lathe((x,y-.36,.246),[(0,0),(.141,.046),(.125,.057),(0,.016)],'gold',1,10)
    if not low:
        for i in range(33):
            x=m.random.uniform(-1.44,-.98);z=m.random.uniform(-.433,.49)
            m.ellipsoid((x,.919,z),(.029,.012,.014),'bread',.98,5,3,0,m.random.random()*pi)
        for z in (-.515,.515):m.box((0,.895,z),(.77,.021,.145),'cloth',1)
    m.pin('量粉',(0,1.157,.24));m.pin('收钱',(.486,1.044,.413));m.pin('客位',(0,0,1.765));return m

def theater(low=False):
    m=Mesh(88);q=0 if low else .026
    # 朝南展开的观演区，背向 -Z。中间与两翼留四条放射踏步。
    m.mark('01_舞台与乐池')
    m.lathe(ORIGIN,[(0,-.1),(7.59,-.1),(7.59,.013),(0,.013)],'limestone',.96,18 if low else 48)
    for r,b in ((3,'malachite'),(3.178,'gold'),(6.941,'foot'),(7.12,'gold')):
        m.lathe(ORIGIN,[(r,.016),(r+.084,.016)],b,.98,22 if low else 52)
    for i in range(8):
        m.mark(f'02_第{i+1}列石座')
        r=8.4+i*1.155;y=.46*(i+1);n=4 if low else 10
        for sector in range(4):
            a=pi+.125+sector*(pi-.25)/4;length=(pi-.25)/4
            m.lathe(ORIGIN,[(r,-.13),(r,y-.117),(r+.044,y),(r+1.147,y),(r+1.15,-.13)],'limestone' if i%2 else 'chalk',1-i*.01,n,arc=length-.092,start=a+.046,smooth=False)
            m.lathe(ORIGIN,[(r-.013,y-.15),(r-.013,y-.077)],'foot' if i%3 else 'malachite',.94,n,arc=length-.091,start=a+.046,smooth=False)
            if not low:
                for j in range(1,n):
                    alpha=a+.046+(length-.092)*j/n
                    m.lathe(ORIGIN,[(r+.073,y+.002),(r+1.11,y+.002)],'foot',.85,1,arc=.0016,start=alpha)
        for j in range(5):
            a=pi+.125+j*(pi-.25)/4
            for t in range(2):m.lathe(ORIGIN,[(r+t*.5775,y-.46),(r+t*.5775,y-.23+t*.23),(r+(t+1)*.5775,y-.23+t*.23)],'foot',1.03,2,arc=.091,start=a-.0455)
    m.mark('03_望台肩墙');m.lathe(ORIGIN,[(17.69,-.12),(17.69,4.49),(18.16,4.56),(18.16,-.17)],'brick',.98,24 if low else 52,arc=pi-.153,start=pi+.0765,smooth=False)
    m.lathe(ORIGIN,[(17.604,4.46),(17.604,4.66),(18.268,4.66),(18.268,4.46)],'roof',.98,28 if low else 56,arc=pi-.153,start=pi+.0765)
    for i in range(11):
        a=pi+.147+i*(pi-.294)/10; p=(17.981*cos(a),0,17.981*sin(a))
        m.box(p,(.885,4.78,.83),'foot',.92,q,yaw=pi/2-a,base=True)
        m.lathe(add(p,(0,4.776,0)),[(.29,0),(.31,.22),(.385,.43),(.391,.546),(0,.546)],'wine',.91,8)
    m.mark('04_琴架侧口');m.pin('舞心',(0,.013,0));m.pin('左侧门',(-11.5,0,1.25));m.pin('右侧门',(11.5,0,1.25));m.pin('看台顶',(0,3.68,-17.2));return m

def wheel(low=False):
    m=Mesh(41);n=12 if low else 24
    m.mark('01_轴芯');m.beam((-1.51,0,0),(1.51,0,0),.268,'wood',.94,n)
    m.beam((-1.574,0,0),(-1.462,0,0),.368,'gold',.97,n)
    for x in (-.598,.598):
        m.mark('02_辐条')
        for i in range(n):
            t=i*tau/n;u=(x,cos(t)*2.48,sin(t)*2.48);v=(x,cos(t+tau/n)*2.48,sin(t+tau/n)*2.48)
            m.beam(u,v,.139,'wood',1,6,caps=False)
            if (i%2==0 or low):m.beam((x,0,0),u,.123,'wood',.93,6,.093,caps=False)
            if not low:m.beam(add(u,(-.159,0,0)),add(u,(.159,0,0)),.066,'gold',.85,7)
    m.mark('03_水斗')
    for i in range(18):
        t=i*tau/18;C=(0,cos(t)*2.51,sin(t)*2.51);rad=(0,cos(t),sin(t));tan=(0,-sin(t),cos(t))
        def p(a,b,c):return add(C,add((a,0,0),add(mul(rad,b),mul(tan,c))))
        A=[p(a,b,c) for a in (-.806,.806) for b,c in [(-.251,-.034),(.375,.111),(.332,.262),(-.201,.091)]]
        for j in range(4):m.quad(A[j],A[j+4],A[4+(j+1)%4],A[(j+1)%4],'wood',.99)
        m.quad(*A[:4],'wood',1,aim=(-1,0,0));m.quad(*A[4:],'wood',1,aim=X)
    m.pin('转轴',(0,0,0));m.pin('斗缘',(0,-2.86,0));return m

def grinder(low=False):
    m=Mesh(932);n=12 if low else 28
    m.mark('01_石磨与接粉盘')
    m.lathe(ORIGIN,[(0,0),(1.11,0),(.941,.104),(.907,.51),(1.243,.648),(1.27,.869),(1.155,.869),(1.139,.736),(.981,.736),(.932,1.068),(0,1.068)],'foot',.93,n)
    m.lathe(ORIGIN,[(.946,1.076),(.947,1.312),(.884,1.395),(.174,1.415),(.136,1.247)],'limestone',1,n)
    m.lathe(ORIGIN,[(.98,.746),(1.113,.751),(1.138,.778)],'flour',1,n)
    m.beam((.691,1.322,0),(.691,1.887,0),.049,'wood',1,9)
    for i in range(10):
        t=i*tau/10;m.beam((.204*cos(t),1.414,.204*sin(t)),(.865*cos(t+.21),1.397,.865*sin(t+.21)),.012,'foot',.77,4,caps=False)
    m.mark('02_木斗与传动');m.lathe((0,1.44,0),[(.117,0),(.694,.815),(.703,.94),(.644,.94),(.613,.81),(.102,.066)],'wood',1,8)
    m.lathe((0,1.44,0),[(.623,.807),(.164,.815),(0,.738)],'bread',1,9)
    for x in (-1.259,1.259):
        m.box((x,1.428,-.526),(.212,2.856,.239),'wood',.98,.02)
        m.beam((x,1.426,-.502),(x*.36,2.13,0),.083,'wood',1,7)
    m.box((0,2.653,-.522),(3.192,.23,.24),'wood',.92,.017)
    m.pin('转柄',(.69,1.82,0));m.pin('接粉',(0,.833,1.12));return m

def lantern(low=False):
    m=Mesh();n=7 if low else 12
    m.lathe(ORIGIN,[(0,0),(.238,0),(.239,.1),(.184,.181),(.111,.238),(.081,.341),(.068,1.473),(.181,1.56),(.226,1.616),(0,1.626)],'wood',.96,n)
    m.lathe(ORIGIN,[(.149,1.608),(.21,1.765),(.19,2.003),(.146,2.106)],'light',1,n)
    m.lathe(ORIGIN,[(.157,2.047),(.296,2.111),(.081,2.261),(.042,2.342),(0,2.375)],'gold',.97,n)
    for i in range(4):
        a=i*pi/2;m.beam((.162*cos(a),1.61,.162*sin(a)),(.229*cos(a),2.113,.229*sin(a)),.0175,'wood',1,6)
    m.pin('灯芯',(0,1.78,0));return m

MASTER_NAMES={'portico':'桂枝门廊','hall':'环光穹殿','theater':'半月剧场','stall':'量粉市摊','oven':'桂薪烤窑','grinder':'双盘石磨','wheel':'水斗轮','bread':'桂子香饼'}
PROPS={'column':column,'portico':portico,'hall':hall,'theater':theater,'stall':stall,'oven':oven,'grinder':grinder,'wheel':wheel,'bread':bread,'jug':jug,'table':table,'lantern':lantern}

def build_kits():
    report={}
    for name,build in PROPS.items():
        for low in (False,True):
            model=build(low);key=name+('_lo' if low else '');report[key]=model.save(key,name in MASTER_NAMES)
        assert report[name]['pins']==report[name+'_lo']['pins']
        print(name,report[name]['triangles'],'→',report[name+'_lo']['triangles'])
    dump(SRC/'masters/41_母件尺寸与锚点.json',dict(units='m',axis='Y up, +Z 面向来客',transforms='translation 0, rotation 0, scale 1',models=report,names=MASTER_NAMES))
if __name__=='__main__':build_kits()
