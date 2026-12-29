"""六灶二十四味，按上菜、入口、冷却状态保留各自独立的载体、主材、夹取层与点睛。"""
from kiln import *
from porcelain import *

# 菜、器、手艺、近景看点、冷却时留语
MENU=[
 ('金葱清汤面',0,0,'我把一弯月亮藏在面汤里。','葱香散了，碗底的兰花还在。'),
 ('椒油宽带面',1,0,'宽带子要趁热捞，红油只追最后一圈。','等你回来，我已经拌好了。'),
 ('苔青小馄饨',2,1,'裙边一漂起来，我就熟了。','慢些吃，留住皮里的清汤。'),
 ('糖醋藕花',3,6,'九个小窗，漏进一滴酸梅雨。','我和井水一起凉过了。'),
 ('水晶月牙饺',4,1,'这一褶，刚好替虾尾留个座。','凉了也别掀开我的小窗。'),
 ('菊心灌汤包',4,1,'别捏我的顶，先开一扇小窗。','收褶时漏掉的那一朵在碗底。'),
 ('碧水清蒸鳞',5,1,'姜丝替我把山泉梳了一遍。','风把葱丝吹弯了。'),
 ('桂雨松糕',7,1,'筛过三遍的米，接一场桂雨。','掌心还能把我捂软。'),
 ('玉粒虾仁饭',6,2,'我裹着蛋衣，翻过三回锅沿。','把最甜的虾留到最后。'),
 ('双笋炒青',7,2,'春笋和我先在一口锅里见面了。','叶脉里还留着春水。'),
 ('赤砂豆腐',6,3,'轻轻推，我会自己滑进椒汁里。','底下的花椒还醒着。'),
 ('栗子山鸡',2,3,'栗衣裂开时，山风就进来了。','栗子吸饱了汤汁。'),
 ('枣蜜炙鸭',5,4,'亮边是火吻过的地方。','我把焦香收在皮下。'),
 ('盐衣溪鱼',8,4,'先敲碎一线盐衣，再听溪水。','烤盐会告诉你河的来处。'),
 ('小火三秋串',8,4,'我在一支竹签上走过三个秋天。','辣椒挨着果子也甜了。'),
 ('星裂山菌',3,4,'我的小星星是炭火刻出来的。','山里没有两顶一样的伞。'),
 ('莲根煨骨',9,5,'我从泥里来，带回一盅清甜。','莲根的丝连着下一席。'),
 ('橘虾海味钵',2,5,'一小片橘皮替我守住了潮声。','退潮时见一面吧。'),
 ('南瓜金露',9,5,'盛我的，是一整个秋天。','入夜后我像一盏小灯。'),
 ('酱烧方肉',6,3,'等酱汁挂住四角再来夹我。','我把最后一口热留给了瓷盂。'),
 ('莓雪酪',10,7,'山上的雪到了舌尖就化了。','雪化了，还有一口莓汁。'),
 ('花信团子',11,6,'四面八方，揉成这一团春天。','回甘比花期长些。'),
 ('清茗梨盏',10,5,'茶烟升起来，梨花就开了。','慢慢喝，我比茶先醒。'),
 ('琥珀柑片',11,7,'请从金边最薄的地方咬。','糖壳里封着一小轮太阳。')]
MOVES=['抻面入汤','收褶蒸透','颠锅裹香','收汁亮芡','转签炙烤','煨化滚汤','压花切片','淋糖凝露']
LEAF=['478542','87ba43','519348','2d7541','b0cb58']
IVORY='f6dfaa'
def fan(m,p,size,yaw,color,low=False,curve=.28,skin='leaf'):
    """一片有主脉、内折和翘边的叶或薄片。"""
    w,h=size; n=5 if low else 10
    rows=[]
    for j in range(n+1):
        t=j/n
        wd=w*(.045+.955*sin(pi*t)**.76)*(.76+.24*t)
        row=[]
        for s in (-1,-.32,0,.32,1) if not low else (-1,0,1):
            row.append(plus(p,rot((s*wd+.043*h*sin(t*tau),curve*h*(t**2+.18*sin(pi*t))+
               abs(s)*wd*.22+.097*wd*sin(13*t+2*s),h*t),yaw)))
        rows.append(row)
    m.grid(rows,skin,color,flip=True)
    if not low:
        path=[shift(row[2],y=.00028) for row in rows]
        m.tube(path,[.00066-.00053*j/n for j in range(n+1)],skin,ramp(color,1.21),4,caps=False)
def curls(m,rng,p,w,n,low):
    for j in range(n):
        a=rng.random()*tau
        l=w*rng.uniform(.6,1.2)
        path=[plus(p,rot((l*(t/10-.5),.001+.005*(.5+.5*sin(t*.66+a)),.006*cos(.65*t+a)+.0012*j),a)) for t in range(11)]
        m.tube(path,rng.uniform(.0006,.00125),'leaf',rng.choice(LEAF+['f7dba3']),4 if low else 6,.57)
def ringlet(m,p,a,low,color='64ad41',r=.0042):
    t=Mesh()
    t.lathe(ORIGIN,[(r-.00105,-.0015),(r,-.0015),(r,.001),(r*.94,.00142),
             (r-.0011,.0011),(r-.00115,-.0015)],'leaf',color,7 if low else 14,ratio=.78)
    if not low:
        t.hoop((0,.00132,0),r-.00055,.00045,'leaf','bdda6f',12,4,.78)
    m.put(t,p,a,pitch=.24*sin(a),roll=.37*cos(a*.7))
def roast_slice(m,p,a,low,duck=False):
    # 同一切面上的瘦肉丝、脂层与焦糖壳。
    t=Mesh()
    n=14 if low else 28
    wid=.029 if duck else .024
    l=.47 if duck else .89
    t.lathe(ORIGIN,[(0,-.004),(.92*wid,-.004),(wid,-.0025),(wid,.003),
             (.88*wid,.0048),(0,.0048)],'meat','d98259' if duck else 'd69472',n,5,.043,l)
    t.lathe(ORIGIN,[(wid-.001,-.004),(wid+.0006,-.002),(wid+.0009,.0018),
             (wid,.0035),(wid-.002,.0047)],'sear','9c3b1d' if duck else 'b55b32',n,5,.043,l)
    for i in range(1 if low else 3):
        path=[(wid*.73*cos(pi*j/10),.005+.0003*i,wid*l*(.46*sin(pi*j/10)-.57+.26*i)) for j in range(11)]
        t.tube(path,.0009 if duck else .0011,'grain','ffd3a0',5,1.2)
    m.put(t,p,a,pitch=-.19,roll=.13)
def shrimp(m,p,a,low=False):
    t=Mesh()
    # 三节虾身相互搭接，背线、腹肉和尾扇分开。
    for i in range(6):
        path=[polar(.014,-.49+i*.59+j*.22,.004+.003*sin(i*.64)) for j in range(5)]
        r=.0086-.0008*i
        t.tube(path,[r*.72,r,r*.94,r*.87,r*.63],'skin','ff7841' if i%2 else 'f89153',6 if low else 10)
        if not low:
            t.tube([shift(q,y=r*.84) for q in path[:3]],.00074,'meat','ffdab5',5)
    for j in (-1,0,1):
        fan(t,(-.013,.003,-.005),(.005,.015),pi+j*.69,'df4b21',low,.21,'skin')
    m.put(t,p,a)
def dumpling(m,p,a,low,bun=False):
    t=Mesh()
    n=22 if low else 55
    if bun:
        profile=[(0,0),(.019,0),(.025,.004),(.031,.016),(.030,.026),(.025,.034),
                 (.015,.041),(.011,.046),(.008,.048),(.0065,.044),(.004,.038),(0,.038)]
        def pinch(q,b,j):
            f=1+.105*sin(11*b+j*.49)*max(0,min(1,(j-2)/4))
            return (q[0]*f,q[1]+.0021*sin(b*11+j*.36)*max(0,min(1,(j-4)/3)),q[2]*f)
        t.lathe(ORIGIN,profile,'grain','ffedc9',n,deform=pinch)
        t.ovoid((0,.039,0),(.004,.001,.004),'meat','bc7049',8,4)
    else:
        t.ovoid(ORIGIN,(.030,.018,.014),'grain','f9dab1',10 if low else 20,6 if low else 11,
                bend=lambda q,b,h:(q[0],q[1]+.017,q[2]+.008*(q[0]/.03)**2))
        rows=[]
        for j in range(4):
            row=[]
            for i in range(n+1):
                x=(i/n-.5)*.072
                z=.011*(x/.035)**2+.0026*sin(18*pi*i/n+.32*j)
                row.append((x,.002+(.027+.0048*j)*sin(pi*i/n)**.82,z-.003+.0014*j))
            rows.append(row)
        t.grid(rows,'grain','ffeacb')
        t.tube(rows[-1],.0014,'grain','f9d498',5)
    m.put(t,p,a)
def lotus(m,p,a,low):
    # 藕孔的内壁和上下缘都用环形条带缝合，孔中能看到汤或碟。
    t=Mesh()
    n=9
    k=8 if low else 16
    h=.0036
    for j in range(n):
        b=tau*j/n
        center=polar(.017,b)
        inner=[];edge=[]
        for i in range(k+1):
            q=tau*i/k
            inner.append(plus(center,rot((.0061*cos(q),0,.00337*sin(q)),-b)))
            x,z=cos(q),sin(q)
            # 藕瓣边界为一扇环区。
            u=.5+.5*x/max(abs(x),abs(z))
            v=z/max(abs(x),abs(z))
            edge.append(polar(.0045+.025*u,b+v*pi/n))
        t.grid([[shift(v,y=h) for v in inner],[shift(v,y=h) for v in edge]],'grain','ffe4bb',wrap=True)
        t.grid([[shift(v,y=-h) for v in inner],[shift(v,y=-h) for v in edge]],'grain','edc49e',wrap=True,flip=True)
        t.grid([[shift(v,y=-h) for v in inner],[shift(v,y=h) for v in inner]],'grain','cf9c76',wrap=True)
    t.lathe(ORIGIN,[(.0295,-h),(.0296,0),(.0295,h)],'skin','d5a375',n*3)
    t.lathe(ORIGIN,[(.0045,-h),(.0045,h)],'grain','c49470',n*2,inward=True)
    m.put(t,p,a,pitch=.105,roll=.105)
def orange(m,p,a,low):
    t=Mesh()
    t.lathe(ORIGIN,[(0,-.0022),(.031,-.0022),(.033,0),(.032,.003),(.029,.0036),(0,.0036)],
            'skin','ffab31',18 if low else 36)
    t.hoop((0,.0036,0),.029,.0013,'grain','ffdd83',24 if low else 44,5)
    for j in range(9):
        s=tau*j/9
        path=[polar(.002,s),polar(.013,s+.03),polar(.029,s)]
        t.tube([shift(q,y=.0038) for q in path],.00069,'grain','ffe4a8',4)
        if not low:
            t.ovoid(shift(polar(.018,s+.23),y=.00395),(.009,.00052,.003),'syrup','ff8521',10,5,-s-.23)
    m.put(t,p,a,pitch=.14)
def fish(m,ed,p,low,grilled):
    t=Mesh()
    def bod(q,a,u):
        k=(q[0]/.119)
        return (q[0],q[1]*(.93+.24*k)+.032,q[2]*(1+.49*k)+.013*k*k)
    t.ovoid(ORIGIN,(.119,.031,.051),'sear' if grilled else 'meat','bf753c' if grilled else 'e2c9a1',
            24 if low else 44,11 if low else 20,bend=bod)
    for side in (-1,1):
        fan(t,(-.099,.025,.011),(.024,.068),-pi/2+.55*side,'ac5837' if grilled else '98956d',low,.05,'sear')
        fan(t,(.043,.042,.021*side),(.013,.053),-pi/2+.71*side,'b3804e',low,.12,'skin')
    t.ovoid((.080,.056,.002),(.007,.0025,.007),'grain','ffe1ac',12,6)
    t.ovoid((.080,.058,.002),(.004,.0022,.004),'syrup','2d2118',10,5)
    for i in range(5):
        q=Mesh()
        x=-.057+i*.023
        path=[(x-.012*u/8,.032+.029*sqrt(max(.015,1-(x/.124)**2-((u/8-.5)*1.48)**2)),(u/8-.5)*.074) for u in range(9)]
        q.tube(path,.0019,'sear','8b4324' if grilled else 'f5eee0',5)
        if i in (1,2):
            q.ovoid((x-.005,.056,0),(.012,.008,.023),'meat','f4dcac',12,7)
            ed.put(q,p)
        else: t.put(q)
    m.put(t,p)

class Dish:
    def __init__(self,i,low):
        self.i=i;self.low=low
        self.rng=random.Random(450171+i*7)
        self.plate=MENU[i][1]
        self.spec=FORMS[self.plate]
        self.b=self.spec[2]+(.00225 if self.plate==4 else 0)
        self.h=self.spec[3]
        self.layers={k:Mesh() for k in ['heart','bite','liquid','oil','crown']}
        self.food,self.bite,self.broth,self.oil,self.top=self.layers.values()
        self.tip=None
        self.wet=None
    def soup(self,hue,fill=.76,oil='faba39',opaque=False):
        _,r,b,h,ratio,k,petals,wave,*_=self.spec
        water=b+(h-b)*fill
        self.wet=water
        def rr(t):
            s=(t*(h-b)/(h-b-.0009))**(1/1.65)
            k1=sin(s*pi*.595) if self.plate in (2,4,9) else 1-(1-s)**1.66
            return r*(k+(1-k)*k1)-.0051
        lip=rr(fill)
        # 从底心、内壁到微弯月面闭合。一整层透光体，贴壁边缘翘起。
        profile=[(0,b+.00024),(.444*r,b+.00024)]
        for j in range(1,8):
            t=fill*(j/7)**1.7
            profile.append((rr(t),b+t*(h-b)+.00019))
        profile.extend([(lip+.00019,water+.0011),(lip-.001,water+.001),
                        (lip-.0021,water+.00026),(lip-.005,water),(.55*lip,water),(0,water+.00008)])
        self.broth.lathe(ORIGIN,profile,'syrup' if opaque else 'broth',hue,24 if self.low else 72,petals,wave,ratio)
        self.oil.hoop((0,water+.00038,0),lip-.0022,.00038,'syrup',ramp(hue,1.17),
                      24 if self.low else 72,4,ratio,petals,wave)
        g=self.rng
        for j in range(12 if self.low else 46):
            a=g.random()*tau
            p=polar(lip*g.uniform(.51,.925),a,water+.00015)
            p=(p[0],p[1],p[2]*ratio)
            d=g.uniform(.00074,.0039)
            self.oil.ovoid(p,(d,.00024+.11*d,d*g.uniform(.64,1.08)),'syrup',g.choice([oil,ramp(oil,.83),'ffde78']),6 if self.low else 9,4,yaw=a)
        return water
    def greens(self,p,size=.034,n=4):
        for j in range(n):
            fan(self.top,p,(size*.29,size),.45+j*tau/n,LEAF[(self.i+j)%5],self.low,.28+.09*j)
    def scallion(self,y,r=.064,n=17):
        g=self.rng
        for j in range(n if not self.low else max(5,n//2)):
            a=g.random()*tau
            p=polar(g.uniform(.21,.97)*r,a,y+.0009*(j%4))
            ringlet(self.top,p,a,self.low,g.choice(LEAF))
    def noodles(self,hot):
        w=self.soup('cc451d' if hot else 'e9af51',.753,'c62d0f' if hot else 'edac2d')
        g=self.rng
        # 先盘一底浸在汤里的面，再将一束面股从汤面下翻到叉尖。
        body=self.food
        count=7 if hot else 16
        steps=23 if self.low else 54
        for j in range(count):
            a=tau*j/count
            pts=[]
            for k in range(steps+1):
                t=k/steps
                u=t*tau*(1.22+.08*cos(a*2))+a
                r=.036+.012*sin(3*u+1.27*a)+.006*cos(6*u)+.017*(j%3)/2
                pts.append((cos(u)*r-.008,w-.023+.015*t+.006*sin(5*u+a),sin(u)*r*.96+.004*cos(3*a+u)))
            body.tube(pts,.0048 if hot else g.uniform(.00156,.00237),'grain',g.choice(['ffda83','f6c968','ffe5a3']),
                      5 if self.low else 8,.29 if hot else .92,repeat=7)
        for j in range(4 if hot else 9):
            z=(j-(1.5 if hot else 4))*(.0094 if hot else .0044)+.015
            pts=[]
            for k in range(steps+1):
                t=k/steps
                x=-.077+.126*t
                y=w-.009+.019*sin(pi*t)+.0045*sin(13*t+.33*j)+.002*sin(j*2.2)
                pts.append((x,y,z+.012*sin(t*7+j*.11)))
            layer=self.bite if j in ((1,2) if hot else (3,4,5,6)) else self.food
            lift=.006 if layer is self.bite else 0
            layer.tube([shift(q,y=lift) for q in pts],.00498 if hot else g.uniform(.00185,.00247),
                       'grain','ffc163' if hot else g.choice(['ffdd8a','ffe0a0','f8ce71']),
                       5 if self.low else 9,.34 if hot else 1,3,hint=(0,0,1))
        for j in range(2):
            roast_slice(self.food,(.034+j*.024,w+.004+j*.003,-.027+.009*j),-.28,self.low)
        for j in range(3):
            fan(self.food,(-.021,w-.002,-.018),(.014,.052),pi+.47*j,'578132' if j==2 else LEAF[j],self.low,.23+.06*j)
        if not hot:
            # 半枚溏心蛋。蛋白水平切面、下弧与蛋黄圆顶分离。
            p=(.049,w+.013,.037)
            self.food.lathe(p,[(0,-.022),(.015,-.019),(.021,-.009),(.0225,-.001),(.022,0),(0,0)],
                            'grain','fff4d2',16 if self.low else 36,ratio=1.20)
            self.food.ovoid(shift(p,y=.0001),(.0137,.0038,.0149),'syrup','ff9319',13 if self.low else 26,7)
            self.top.hoop(shift(p,y=.00041),.01371,.00072,'grain','ffc229',18,4,1.06)
        else:
            for j in range(7):
                a=j*2.4
                self.top.tube([shift(polar(.052+.002*k,a+.04*k,w+.005+.008*cos(k*.71)),x=.004) for k in range(6)],
                              [.0029,.0032,.0031,.0026,.0018,.00042],'skin','c7290e',6)
        self.scallion(w+.011,.055,21)
        self.tip=(-.012,w+.017,.011)
    def make(self):
        i=self.i;b=self.b;l=self.low;g=self.rng
        core=self.food; top=self.top; bite=self.bite
        if i<=1:
            self.noodles(i==1)
        elif i in (2,4,5):
            w=self.soup('ddbb65') if i==2 else 0
            for j in range(6):
                a=j*pi*.4
                p=polar(.065 if j!=5 else 0,a,b if not w else w-.023)
                dumpling(bite if j==5 else core,p,-a-.16,l,i==5)
                if j==5: self.tip=shift(p,y=.039 if i==5 else .03)
            if w: self.scallion(w+.002,.084)
            else:
                for j in range(4):
                    fan(top,polar(.095,j*pi*.5,b+.00096),(.012,.031),-j*pi*.5-.88,'70933a',l,.1)
                curls(top,g,(.023,b+.021,-.034),.026,5,l)
        elif i in (3,16):
            w=self.soup('e4b367') if i==16 else b+.018
            if i==16:
                for j in range(5):
                    p=polar(.053,j*tau/5,w-.01)
                    core.block(p,(.038,.031,.027),'meat','d8976b',.008,j*.5,26)
                    core.tube([shift(p,x=-.024,y=.004),shift(p,x=.023,y=.003)],.006,'grain','ecd6ae',8)
            for j in range(7):
                a=tau*j/6
                p=polar((.049 if i==16 else .059) if j<6 else .004,a,w-.006+.002*j)
                lotus(bite if j==6 else core,p,a,l)
                if j==6: self.tip=shift(p,x=.009)
            self.greens((-.033,w+.005,-.034),.027)
            for j in range(7):
                top.ovoid(polar(.031,tau*j/7,w+.014),(.003,.0021,.006),'skin','d93122',9,5,j)
        elif i in (6,13):
            fish(core,bite,(0,b,0),l,i==13)
            self.tip=(-.014,b+.062,-.003)
            if i==6:
                curls(top,g,(.04,b+.067,.001),.069,10,l)
                self.broth.ovoid((0,b+.001,0),(.135,.002,.053),'syrup','b06423',24,6)
                self.wet=b+.002
            else:
                orange(core,(-.035,b+.014,.049),-.4,l)
                for j in range(8 if l else 29):
                    a=g.uniform(-.062,.062)
                    top.block((a,b+.059-a*a*1.3,g.uniform(-.017,.017)),(.0021,.0013,.0023),'grain','fff3d8',0,a*3,140)
        elif i==7:
            for j in range(6):
                p=((j%3-1)*.052,b+.016,(j//3-.5)*.047)
                part=bite if j==4 else core
                part.block(p,(.048,.032,.044),'grain','ffe7aa',.0031,0,30)
                part.block(shift(p,y=.014),(.0475,.008,.0435),'toast','ffdaa0',.0029,0,26)
                for k in range(4 if l else 12):
                    part.ovoid(shift(p,x=g.uniform(-.018,.018),y=.019,z=g.uniform(-.014,.014)),(.0026,.001,.0017),'skin','f49723',6,4,k)
                if j==4: self.tip=shift(p,y=.017)
            self.greens((-.06,b+.006,.062),.022)
        elif i==8:
            p=(0,b+.005,0)
            core.ovoid(p,(.088,.054,.085),'grain','ebc06c',18 if l else 31,10,
                       bend=lambda q,a,f:(q[0],max(-.0046,q[1]),q[2]))
            for j in range(67 if l else 278):
                a=j*2.39996
                r=sqrt(g.random())
                q=polar(.088*r,a,b+.003+.053*sqrt(1-r*r))
                core.ovoid(q,(.0047,.0024,.0026),'grain',g.choice(['ffdf94','f7cb5f','fff0b5','f5e4a2']),5 if l else 7,4,a)
                if j%9==0:
                    core.block(shift(q,y=.003),(.006,.0065,.006),'skin','dc5524' if j%2 else '649038',.0012 if not l else 0,j,85)
            for j in range(4):
                q=polar(.049 if j!=3 else 0,j*tau/3,b+.05 if j!=3 else b+.063)
                shrimp(core if j!=3 else bite,q,j*1.65,l)
                if j==3: self.tip=shift(q,x=.012,y=.008)
            self.scallion(b+.054,.053,10)
        elif i==9:
            for j in range(16):
                a=tau*j/16
                p=polar(.071,a,b+.001+j*.00115)
                fan(core,p,(g.uniform(.012,.029),g.uniform(.063,.103)),pi*1.41-a,LEAF[j%5],l,.28)
            for j in range(8):
                p=polar(.039 if j<7 else .01,2.41*j,b+.031+.0022*j)
                t=Mesh()
                t.lathe(ORIGIN,[(0,0),(.013,0),(.014,.005),(.009,.028),(.003,.051),(0,.054)],
                        'grain','ffe4a0',9 if l else 18,ratio=.74)
                for h in (.007,.014,.026):t.hoop((0,h,0),.014-h*.21,.00084,'grain','e4b968',12,4,.74)
                (bite if j==7 else core).put(t,p,j*2.41,pitch=1.32)
                if j==7:self.tip=plus(p,rot((0,.007,.026),j*2.41))
        elif i in (10,11,19):
            w=self.soup(['bf3310','a9461c','8f371b'][(10,11,19).index(i)],.52,'ef5a17',True)
            size=.031 if i!=19 else .044
            n=13 if i!=19 else 8
            for j in range(n):
                a=j*2.399
                r=.024*sqrt(j+1) if j<n-1 else 0
                p=polar(r,a,w+.001+.005*cos(j)+(.018 if j==n-1 else 0))
                part=bite if j==n-1 else core
                if i==11 and j%3==0:
                    part.ovoid(p,(.018,.016,.017),'syrup','b85b1a',9 if l else 16,7,
                         bend=lambda q,u,t:(q[0]*(1.3-.67*t),q[1],q[2]*(1.3-.67*t)))
                    part.hoop(shift(p,y=-.009),.014,.0029,'toast','ecad55',12,5)
                else:
                    part.block(p,(size,size*.84,size*.97),'grain' if i==10 else 'sear',
                               'ffce83' if i==10 else 'af4724',.0034 if i==10 else .007,a,29)
                    if i==19:
                        part.block(shift(p,y=.011),(size+.0005,.009,size*.97+.0006),'meat','f4c182',.0032,a,19)
                        part.block(shift(p,y=.018),(size,.011,size*.97),'syrup','96301a',.004,a,28)
                if j==n-1:self.tip=shift(p,y=.013)
            self.scallion(w+.022,.071,14)
            self.greens((-.036,w+.023,-.029),.039,3)
        elif i==12:
            for j in range(11):
                p=((j-5)*.020,b+.013+.0035*cos(j*1.7),.003*sin(j))
                t=Mesh()
                roast_slice(t,ORIGIN,0,l,True)
                (bite if j==9 else core).put(t,p,1.27,pitch=.19,roll=-.51)
                if j==9:self.tip=shift(p,y=.005)
            for sign in (-1,1):
                self.greens((sign*.082,b+.006,-.039),.025)
            curls(top,g,(0,b+.031,0),.048,7,l)
        elif i==14:
            for j in range(3):
                z=.042*(j-1)
                core.tube([(-.155,b+.019,z),(.126,b+.019,z),(.15,b+.019,z)],
                          [.0022,.00189,.0001],'wood','e0b075',6,repeat=7)
                for k in range(7):
                    p=((k-3)*.032,b+.021,z)
                    part=bite if j==1 and k==6 else core
                    if k%3==0:
                        part.block(p,(.031,.034,.028),'sear','d0692a',.007,.15*cos(j+k),38)
                    elif k%3==1:
                        part.ovoid(p,(.015,.017,.016),'skin','c93219',10 if l else 16,7)
                        part.hoop(shift(p,y=.016),.003,.0015,'leaf','6c9436',9,4)
                    else:
                        for s in range(3):
                            q=shift(p,x=(s-1)*.0066)
                            part.block(q,(.0067,.035,.03),'skin','86a438' if s!=1 else 'ecb230',.00181,0,53)
                    if part is bite:self.tip=shift(p,y=.013)
            self.greens((.109,b+.024,-.016),.026)
        elif i==15:
            for j in range(7):
                p=polar(.064 if j<6 else 0,j*pi/3,b)
                part=bite if j==6 else core
                part.lathe(p,[(0,0),(.009,0),(.0098,.004),(.006,.013),(.012,.021),(.024,.022),(0,.023)],
                           'grain','f1d6a6',10 if l else 22)
                part.lathe(p,[(0,.022),(.025,.019),(.028,.022),(.027,.029),(.021,.038),(.012,.043),(0,.044)],
                           'sear',ramp('ad5829',.89+.10*cos(j)),13 if l else 26,5,.031)
                for k in range(5):
                    part.tube([plus(p,polar(.004*t,j+tau*k/5,.0445-.00032*t*t)) for t in range(6)],
                              [.0021,.0027,.0025,.002,.0012,.0002],'grain','f1ce92',5)
                if j==6: self.tip=shift(p,y=.039)
            self.greens((-.034,b+.022,.016),.03)
        elif i==17:
            w=self.soup('d5692c',.71)
            for j in range(7):
                p=polar(.066 if j<6 else .002,j*pi/3,w-.004 if j<6 else w+.001)
                shrimp(core if j<6 else bite,p,pi*.42-j*pi/3,l)
                if j==6:self.tip=shift(p,y=.01,z=-.012)
            orange(core,(-.03,w,.036),.2,l)
            self.greens((-.035,w+.002,-.021),.029)
        elif i==18:
            w=self.soup('ffa324',.78,'ffd363',True)
            for j in range(5):
                p=polar(.051 if j!=4 else 0,j*pi*.5,w-.003)
                t=Mesh()
                t.lathe(ORIGIN,[(0,-.014),(.022,-.013),(.026,.003),(.023,.017),(0,.019)],
                        'grain','ff8c1d',16 if l else 32,8,.114,.82)
                t.lathe(ORIGIN,[(.022,-.013),(.026,.003),(.025,.01)],
                        'leaf','598037',16 if l else 32,8,.117,.82)
                (core if j!=4 else bite).put(t,p,j*pi*.5)
                if j==4:self.tip=shift(p,y=.017)
            self.greens((-.017,w+.003,-.026),.024)
            for j in range(9):
                top.ovoid(polar(.074,j*tau/9,w+.0011),(.006,.0015,.0028),'grain','fff3c1',7,4,j)
        elif i==20:
            self.soup('f8caa2',.61,'f3aec2',True)
            # 不规则积雪与浆果切面的方向由同一条母线给出。
            p=(0,b+.028,0)
            core.lathe(p,[(0,-.019),(.047,-.009),(.068,.008),(.056,.032),(.032,.054),(.016,.062),(0,.066)],
                       'grain','fff1dc',18 if l else 48,7,.068,
                       deform=lambda q,a,j:shift(q,y=.003*sin(6*a+j*.63)*min(1,q[0]**2/.00025)))
            for j in range(7):
                q=polar(.046 if j<6 else 0,j*pi/3,b+.067 if j<6 else b+.092)
                part=bite if j==6 else core
                part.ovoid(q,(.012,.016,.013),'skin','c6273d' if j%2 else 'e8483f',10 if l else 16,9,
                     bend=lambda p,u,t:(p[0]*(.48+.76*t),p[1],p[2]*(.5+.73*t)))
                for k in range(3): fan(part,shift(q,y=.015),(.004,.009),k*tau/3,'749541',l,-.38)
                for k in range(4 if l else 9):
                    part.ovoid(plus(q,polar(.0105,k*tau/9,.002)),(.00065,.0012,.00072),'grain','ffbf62',5,4)
                if j==6:self.tip=q
            for j in range(5):
                a=1.26*j
                top.tube([polar(.015+.0039*k,a+.053*k,b+.091-.002*k-.000123*k*k) for k in range(15)],
                         .0019,'syrup','ca3548',5,.61)
        elif i==21:
            for j in range(7):
                p=polar(.067 if j<6 else 0,j*pi/3,b)
                part=bite if j==6 else core
                c=('ffd5cb','ffeeae','ade08c')[j%3]
                part.lathe(p,[(0,0),(.017,0),(.026,.005),(.028,.012),(.026,.023),(.016,.031),(.009,.032),(0,.027)],
                           'grain',c,15 if l else 40,5,.134)
                for k in range(5):
                    a=k*tau/5
                    part.ovoid(plus(p,polar(.009,a,.030)),(.009,.0025,.0045),'grain','ffe9c6',8,5,-a)
                part.ovoid(shift(p,y=.032),(.006,.003,.006),'skin','efa339',9,5)
                if j==6:self.tip=shift(p,y=.029)
            self.greens((.028,b+.005,.038),.033)
        elif i==22:
            w=self.soup('b0a751',.76,'e5b14d')
            core.lathe((0,w-.005,0),[(0,-.023),(.031,-.018),(.041,.002),(.034,.027),(.021,.045),
                       (.017,.056),(.008,.061),(0,.059)],'skin','f5d687',20 if l else 38,5,.045)
            core.tube([(0,w+.052,0),(.004,w+.067,.002),(.011,w+.076,.003)],
                      [.0031,.0026,.0017],'wood','866038',6)
            fan(top,(.004,w+.059,0),(.014,.048),1.96,'628749',l,.36)
            for j in range(4):
                p=polar(.058,j*pi*.5,w+.004)
                (core if j!=1 else bite).ovoid(p,(.024,.011,.011),'grain','ffe9b5',12,8,pi*.5-j*pi*.5)
                if j==1:self.tip=shift(p,y=.009)
            self.greens((-.043,w+.002,-.031),.022)
        elif i==23:
            for j in range(8):
                a=j*2.4
                p=polar(.065 if j<7 else .003,a,b+.009+.002*j)
                orange(core if j<7 else bite,p,a,l)
                if j==7:self.tip=shift(p,y=.003,x=.012)
            for j in range(5):
                top.tube([polar(.055+.014*sin(k*.66+j),.69*j+.072*k,b+.027+.003*cos(k*.69)) for k in range(13)],
                         .0013,'syrup','f9cc60',5)
            self.greens((.019,b+.021,-.032),.023)
        assert self.tip is not None and core.parts and bite.parts
        self.bite.socket('45_tips',self.tip)
        self.food.socket('45_rise',(0,self.wet if self.wet else self.h+.019,0))
        return {k:m for k,m in self.layers.items() if m.parts}
