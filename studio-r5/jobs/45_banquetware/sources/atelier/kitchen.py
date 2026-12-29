"""可取用、可交互、可点亮的实物。默认正面朝向 +Z。"""
from courses import *

WOOD='82412d'
EDGE='563328'
BRASS='cc9351'
OAK='b27846'
TEAL='265556'
IRON='453935'

def tabletop(width,depth,h,low,rich=False):
    m=Mesh()
    leg=.112 if rich else .088
    x=width*.5-.142;z=depth*.5-.129
    for s in (-1,1):
        for t in (-1,1):
            p=(s*x,0,t*z)
            m.block(shift(p,y=h*.5-.036),(leg,h-.072,leg),'wood',WOOD,.006 if not low else 0)
            m.block(shift(p,y=.052),(leg+.016,.104,leg+.016),'iron',EDGE,.006 if not low else 0)
            if not low:
                m.block(shift(p,y=.108),(leg+.02,.012,leg+.02),'gold',BRASS,.002)
                m.block(shift(p,y=h-.218),(leg+.012,.028,leg+.012),'wood',OAK,.003)
                for u in (1,-1):
                    m.tube([shift(p,x=-s*.033,y=h-.282),shift(p,x=-s*.086,y=h-.186),
                            shift(p,x=-s*.199,y=h-.144)],.022,'wood',WOOD,6)
        m.block((s*x,.235,0),(.054,.066,2*z),'wood',WOOD,0)
        m.block((0,h-.135,s*z),(2*x,.116,.064),'wood',EDGE,.008 if not low else 0)
        if not low:
            m.block((0,h-.15,s*(z+.032)),(2*x-.109,.014,.009),'gold',BRASS,0)
            for k in (-1,1):
                m.tube([(k*x-k*.14,h-.115,s*(z+.033)),(k*x-k*.103,h-.087,s*(z+.033)),
                        (k*x-k*.103,h-.13,s*(z+.033))],.007,'gold',BRASS,5)
    m.block((0,.23,0),(2*x,.058,.056),'wood',EDGE)
    m.block((0,h-.057,0),(width,.059,depth),'wood',EDGE,.009 if not low else 0)
    m.block((0,h-.029,0),(width-.008,.012,depth-.008),'gold' if rich else 'wood',BRASS)
    for j in range(3):
        m.block((0,h-.011,(j-1)*(depth-.023)/3),(width-.023,.022,(depth-.026)/3),
                'wood',('bb7d50','ac6f42','a26942')[j],.0021 if not low else 0,freq=1.6)
    return m

def lamp(low):
    m=Mesh()
    # 提梁笼有节细篾、双腰、流苏，悬挂点在原点。
    n=12 if low else 24
    m.tube([(0,0,0),(0,-.133,0)],.009,'silk','b88e5e',5)
    shell=[(.041,-.582),(.115,-.539),(.169,-.461),(.177,-.338),
           (.169,-.246),(.112,-.169),(.064,-.141)]
    m.lathe(ORIGIN,shell,'paper','ff9e44',n,12,.024,repeat=3)
    for h,r in [(-.565,.089),(-.542,.122),(-.175,.116),(-.142,.084)]:
        m.hoop((0,h,0),r,.011,'wood',EDGE,n,5)
    for h in [-.603,-.151]:
        m.lathe((0,h,0),[(0,0),(.079,0),(.084,.016),(.082,.042),(0,.042)],'iron','6b4631',n)
    if not low:
        for i in range(12):
            m.tube([polar(r+.004,i*pi/6,h) for r,h in shell],.0039,'wood','91472a',5)
        for h in (-.467,-.249): m.hoop((0,h,0),.173,.004,'gold',BRASS,24,5)
    for i in range(3 if low else 9):
        m.tube([(0,-.599,0),polar(.014,i*.7,-.665),polar(.027,i*.7,-.822+.023*cos(i))],
                [.008,.009,.004],'silk','c5522c',5)
    m.socket('45_mount',ORIGIN)
    m.socket('45_flame',(0,-.347,0))
    m.socket('45_tassel',(0,-.599,0))
    return m

def kettle(low):
    m=Mesh()
    n=14 if low else 32
    m.lathe(ORIGIN,[(0,.003),(.071,0),(.083,.008),(.106,.064),(.091,.121),(.067,.151),(.069,.164),
               (.058,.163),(.055,.144),(.062,.085),(0,.034)],'celadon','4e897e',n,8,.031)
    m.lathe((0,.152,0),[(0,0),(.065,.009),(.065,.015),(.039,.022),(.014,.026),(.012,.038),
            (.019,.041),(.017,.052),(0,.054)],'celadon','467d6d',n)
    for h,r in ((.009,.082),(.16,.069),(.171,.061)):m.hoop((0,h,0),r,.0024,'gold',GOLD,n,5)
    path=[(.082,.061,0),(.119,.081,0),(.128,.138,0),(.162,.163,0)]
    m.tube(path,[.028,.02,.012,.013],'celadon','709986',6 if low else 14,caps=False)
    m.tube([path[-1],(.143,.15,0)],[.009,.008],'iron',IRON,9)
    m.tube([(-.082-.073*sin(pi*j/12),.093+.048*cos(pi*j/12),0) for j in range(13)],
           .011,'wood','965531',7 if low else 12)
    m.socket('45_handle',(-.153,.096,0));m.socket('45_pour',path[-1])
    return m

def urn(low,c='966246'):
    m=Mesh();n=12 if low else 28
    m.lathe(ORIGIN,[(0,0),(.154,0),(.156,.016),(.211,.18),(.214,.282),(.18,.373),
            (.127,.412),(.134,.447),(.147,.453),(.14,.467),(.123,.467),(.114,.425),(.164,.22),(0,.032)],'celadon',c,n)
    m.lathe((0,.45,0),[(0,0),(.14,0),(.154,.006),(.124,.039),(.032,.05),(.017,.069),(0,.069)],
            'wood','a47550',n)
    m.lathe(ORIGIN,[(.214,.224),(.216,.258),(.215,.287)],'cloud','ffe3b4',n,repeat=5)
    for h,r in ((.219,.214),(.289,.213),(.448,.14)):
        m.hoop((0,h,0),r,.006,'silk','ac8656',n,5)
    m.socket('45_lid',(0,.453,0))
    return m

def pan(low):
    m=Mesh();n=18 if low else 42
    m.lathe(ORIGIN,[(0,0),(.077,0),(.143,.023),(.21,.072),(.233,.117),(.234,.126),
                    (.225,.128),(.215,.103),(.176,.062),(.119,.028),(.067,.017),(0,.016)],
            'iron','565158',n)
    m.hoop((0,.126,0),.23,.005,'iron','968773',n,5)
    m.tube([(.197,.071,0),(.255,.114,0),(.328,.147,0)],[.024,.018,.016],'iron',IRON,9)
    m.tube([(.294,.132,0),(.329,.148,0),(.534,.238,0)],[.021,.025,.022],'wood','a3633b',10)
    m.tube([(-.22,.109,.054),(-.278,.131,.053),(-.289,.132,0),(-.278,.131,-.053),(-.22,.109,-.054)],.01,'iron','716258',6)
    m.socket('45_skillet',(.399,.176,0));m.socket('45_bottom',(0,.017,0))
    return m

def stove(low):
    m=Mesh(); n=18 if low else 40
    m.block((0,.075,0),(1.20,.15,1.019),'slate','71695d',.026)
    m.block((0,.439,0),(1.106,.592,.94),'plaster','b58865',.042)
    for j in [-1,1]:
        m.block((j*.446,.462,.457),(.166,.63,.103),'stone','755a4b',.013)
    m.block((0,.768,0),(1.22,.104,1.041),'slate','655652',.018)
    m.block((0,.425,.468),(.495,.342,.034),'iron','321f18',.015)
    for j in range(5):
        a=(j-2)*.53
        t=Mesh()
        t.block(ORIGIN,(.159,.095,.133),'clay',ramp('995235',1+.1*sin(j)),.0054 if not low else 0)
        m.put(t,(.305*sin(a),.409+.255*cos(a),.484),roll=-a)
    for side in (-1,1):
        m.block((side*.286,.358,.486),(.098,.223,.134),'clay','854534',.011)
    for j in range(6):
        m.tube([((j-2.5)*.058,.298,.554),((j-2.1)*.064,.365+.074*sin(j*.87),.485)],
               [.034,.021],'ember','f06329' if j%2 else 'b44716',7)
    for y in (.238,.58):
        m.block((0,y,.523),(.729,.043,.104),'slate','756053',.007)
    m.lathe((0,.818,0),[(0,0),(.31,0),(.303,.035),(.267,.058),(.22,.061),(.213,.047),(0,.021)],'iron',IRON,n)
    m.lathe((0,.839,0),[(0,0),(.16,0),(.208,.021),(.188,.042),(.096,.051),(0,.05)],
             'ember','e76b14',n,9,.095)
    m.hoop((0,.881,0),.206,.014,'iron','5b5049',n,6)
    m.socket('45_heat',(0,.842,0));m.socket('45_air',(0,.412,.592))
    return m

def prepare(low):
    m=tabletop(1.7,.92,.846,low)
    m.block((-.064,.875,.086),(.799,.058,.523),'wood','d69961',.017,freq=2.18)
    for s in (-1,1):
        m.block((-.064+s*.34,.876,.086),(.009,.045,.529),'wood','714132',.002)
    for j in range(3):
        m.put(kettle(low) if j==0 else vessel(1,True),(-.596+j*.332,.846,-.293),pi*.5,scale=(.75,.75,.75))
    m.put(urn(low,'68837a'),(.584,.846,-.184),scale=(.74,.61,.74))
    for j in range(3):
        m.tube([(.422+j*.094,.869,.223),(.475+j*.094,.888,.023)],
               [.022,.008],'leaf',LEAF[j],7)
        fan(m,(.42+j*.086,.861,.208),(.042,.17),.33,LEAF[j+1],low,.21)
    for j in range(16 if not low else 5):
        a=j*.391
        m.tube([(-.43+.043*j,.859,.311),(-.416+.043*j,.869,.369)],.00149,'grain','c8945d',4)
    m.socket('45_mise',(-.064,.905,.086))
    m.socket('45_knife',(.182,.906,.128))
    return m

def finish(low):
    m=tabletop(1.63,.93,.842,low,True)
    m.block((0,.843,0),(.71,.0022,.898),'silk','325952',0,freq=3)
    for s in [-1,1]:
        for j in range(2):
            q=(s*.489,.842,-.287+j*.237)
            m.put(vessel(3 if j else 7,True),q,scale=(.665,.665,.665))
            for k in range(3):
                fan(m,shift(q,y=.012),(.022,.071),.24+k*1.51,LEAF[(k+j)%5],low,.45)
        for k in range(3):
            m.tube([(s*(.551+.022*k),.85,.043),(s*(.57+.024*k),.851,.354)],
                   [.004,.0065],'wood','b8794d',6,repeat=2)
    m.socket('45_place',(0,.8442,.035))
    return m

def banquet(low):
    m=tabletop(4.84,1.43,.78,low,True)
    m.block((0,.781,0),(4.774,.0026,.474),'silk','a73e2a',0,freq=1.8)
    for z in [-.208,.208]:
        m.block((0,.783,z),(4.766,.001,.008),'gold',BRASS)
    for s in [-1,1]:
        for i in range(6):
            x=(i-2.5)*.768
            p=(x,.782,.434*s)
            m.block((x,.781,.43*s),(.604,.002,.418),'silk','355f5a',0,freq=3)
            for j in (0,1):
                m.tube([(x+.212+j*.016,.788,s*.283),(x+.212+j*.016,.796,s*.611)],
                       [.0031,.0056],'wood','e1b475',6)
            m.block((x+.221,.787,.492*s),(.062,.01,.018),'celadon','9dcfba',.002)
            m.socket('45_seat_%02d'%(i+(6 if s>0 else 0)),p)
    for x in (-1.87,0,1.87):
        m.put(kettle(low),(x,.783,0),x*.7)
    return m

def chopsticks(low):
    m=Mesh()
    # 以两筷尖的中心为原点，朝操作者右肩张开。
    for k in [-1,1]:
        m.tube([(.0049*k,0,0),(.013*k,.145,0),(.014*k,.267,0)],
               [.0022,.0041,.0048],'wood','ac6740',6 if low else 10)
        m.tube([(.0138*k,.231,0),(.014*k,.268,0)],.0052,'ink','732b23',8)
        for h in (.235,.241,.262):
            m.hoop((.014*k,h,0),.0053,.00062,'gold',GOLD,8,4)
    m.socket('45_tip',ORIGIN);m.socket('45_grip',(0,.186,0))
    return m
def cleaver(low):
    m=Mesh()
    m.block((-.023,.064,0),(.221,.107,.0052),'iron','aaa49c',.0017)
    m.block((-.023,.009,0),(.221,.012,.0031),'iron','dfd8c1',.00087)
    m.tube([(.072,.101,0),(.101,.104,0),(.236,.105,0)],[.011,.016,.014],'wood','9f5834',10)
    for x in (.096,.226):
        m.tube([(x,.104,0),(x+.011,.104,0)],.016,'gold',BRASS,9)
    m.socket('45_grip',(.166,.105,0));m.socket('45_edge',(-.02,.003,0))
    return m
def ladle(low):
    m=Mesh();n=12 if low else 28
    m.lathe(ORIGIN,[(0,0),(.031,.007),(.053,.036),(.051,.038),(.048,.036),(.023,.006),(0,.004)],
            'iron','b6a68a',n)
    m.tube([(.042,.019,0),(.104,.054,0),(.275,.196,0)],[.008,.006,.005],'iron','988563',8)
    m.tube([(.206,.141,0),(.331,.245,0)],.012,'wood','d78a4c',8)
    m.socket('45_grip',(.287,.217,0));m.socket('45_scoop',ORIGIN)
    return m
def steam(low):
    # 起始和末端逐段收细，单列可随风转向。
    m=Mesh();n=9 if low else 18
    path=[(.008*cos(j*.53),.12*j/n,.012*sin(j*.53)) for j in range(n+1)]
    m.tube(path,[.00013+.00265*sin(pi*j/n)**1.5 for j in range(n+1)],'mist','ffeacc',5,.73,caps=False)
    return m
def spark(low):
    m=Mesh()
    m.tube([(0,0,0),(.001,.007,0),(.005,.016,.002)],[.0016,.0022,.00021],'ember','ffba45',5)
    return m
def fire(low):
    m=Mesh()
    for j in range(7 if low else 13):
        p=polar(.132,j*2.4)
        m.tube([p,shift(p,x=.009,y=.044),shift(p,x=.021*cos(j),y=.085+.026*sin(j),z=.017)],
               [.038,.029,.001],'ember','ff8b32' if j%3 else 'ffc862',6)
    return m
def stool(low):
    m=Mesh()
    for j in range(4):
        a=j*pi/2+.785
        m.tube([polar(.18,a,.005),polar(.122,a,.375)],[.026,.031],'wood',WOOD,7)
    m.hoop((0,.16,0),.16,.012,'wood',OAK,16,5)
    m.lathe(ORIGIN,[(0,.371),(.186,.371),(.207,.39),(.2,.42),(.185,.427),(0,.427)],
            'wood',OAK,12 if low else 24,8,.039)
    m.socket('45_sit',(0,.427,0))
    return m

def change(i,t):
    """端点使用完全相同的拓扑，使每一口灶可在任一时间暂停、检查和回放。"""
    m=Mesh()
    if i==0:
        # 厚面团在筷上展开为九股相互盘绕的面。
        for j in range(9):
            path=[]
            for k in range(38):
                f=k/37
                u=8.4*f+.31*j
                a=(.039*cos(u),.013+.043*f,.034*sin(u))
                b=(-.142+.274*f,.012+.127*sin(pi*f)**1.77+.009*sin(u*3),.026*sin(u*1.31)+(j-4)*.0066)
                path.append(mix(a,b,t))
            m.tube(path,.0084-.0057*t,'grain','ffda85',7)
    elif i==1:
        for j in range(4):
            p=polar(.078,j*pi*.5+.26)
            profile=[(0,.001),(.024,.001),(.041,.006),(.045,.022),(.036,.044),
                     (.021,.059),(.009,.063),(.006,.059),(0,.053)]
            for k in range(3,len(profile)-1):
                r,h=profile[k]
                profile[k]=(r*t+(.041+.004*(k-2))*(1-t),.008+(h-.008)*t)
            profile[-1]=(0,.006+.047*t)
            m.lathe(p,profile,'grain','ffe7b9',44,11,.114*t)
            m.ovoid(shift(p,y=.017),(.021,.015,.021),'meat','d18052',10,6)
    elif i==2:
        for j in range(62):
            p=polar(.018*sqrt(j+1),j*2.4,.016+.007*(1+sin(.94*j)))
            v=shift(p,x=(1-t)*.016*sin(j),y=t*(.038+.124*(.5+.5*cos(j))*cos(j*.46)**2))
            if j%9:
                m.ovoid(v,(.008-.002*t,.003+.002*t,.004+.002*t),'grain','fbd275' if j%4 else '86ad4e',6,4,j+1.66*t)
            else:
                path=[plus(v,rot((.043*(k/8-.5),.019*t*sin(pi*k/8),.018*t*cos(tau*k/8)),j)) for k in range(9)]
                m.tube(path,[.009-.00065*k for k in range(9)],'skin','f6883b',6)
    elif i==3:
        for j in range(8):
            p=polar(.088,tau*j/8,.026)
            m.block(p,(.055,.046,.052),'grain','ffd884',.005,j*.785,20)
            cap=shift(p,y=.024+.126*(1-t),x=.011*(1-t))
            m.ovoid(cap,(.007+.03*t,.013-.009*t,.007+.028*t),'syrup','ce4c1e',12,6,yaw=j)
            m.tube([cap,shift(cap,x=.018*t,y=-.023*t-.004,z=.022*t),
                    shift(cap,x=.018*t,y=-.038*t-.007,z=.03*t)],[.005,.004,.0029],'syrup','ce4c1e',5)
    elif i==4:
        for j in range(3):
            p=(0,.045,(j-1)*.072)
            m.tube([shift(p,x=-.182),shift(p,x=.199)],.003,'wood','d89048',6)
            for k in range(5):
                q=Mesh()
                q.block(ORIGIN,(.052-.007*t,.052-.009*t,.053-.006*t),'sear',
                        ['ce5b32','f09e35','9faa45'][k%3],.005+.006*t,0,15)
                for h in (-1,1):
                    q.tube([(-.009*h,.024-.002*t,-.017),(-.009*h,.024-.002*t,.016)],
                           .0007+.0019*t,'sear','793725',5)
                m.put(q,shift(p,x=(k-2)*.053),pitch=.21+j*.19+t*1.47)
    elif i==5:
        for j in range(14):
            a=j*2.4
            p=polar(.032*sqrt(j+1),a,.019+.011*(1+cos(j)))
            m.ovoid(p,(.022+.012*t,.024-.014*t,.026+.012*t),'grain','ffa62e',12,7,yaw=a,
               bend=lambda q,u,h:(q[0]*(1+.1*cos(4*u)),q[1],q[2]))
        m.lathe(ORIGIN,[(0,.002),(.106,.009),(.14,.024),(.143,.027+.011*t),(0,.03+.015*t)],'broth','df8a20',22)
        for j in range(9):
            m.ovoid(polar(.1,j*2.4,.029+.019*t),(.004+.011*t,.004+.009*t,.004+.011*t),'syrup','ffd157',8,5)
    elif i==6:
        for j in range(6):
            p=mix((0,.011+.011*j,0),polar(.091,j*pi/3,.009),t)
            m.lathe(p,[(0,-.005),(.031,-.005),(.037,.003),(.036,.006),(0,.006)],
                    'grain','ffc990',30,5,.14*t)
            for k in range(5):
                m.ovoid(plus(p,polar(.019,k*pi*.4,.005)),(.003+.008*t,.002,.003),
                        'skin','eaa057',7,4,-k*pi*.4)
    elif i==7:
        for j in range(5):
            p=polar(.077,j*tau/5)
            m.ovoid(shift(p,y=.023),(.029,.028,.032),'skin','ef8e38',16,8)
            m.tube([plus(p,polar((.006+.025*t)*sin(pi*k/22),k*.9,.178*(1-t)+.054-.002*k))
                    for k in range(23)],.002+.001*t,'syrup','febf42',5)
    return m

def furnishings():
    bank=Bank('45_implements')
    designs={'lamp':lamp,'kettle':kettle,'urn':urn,'wok':pan,'hearth':stove,'board':prepare,
             'plate':finish,'table':banquet,'sticks':chopsticks,'blade':cleaver,'ladle':ladle,
             'steam':steam,'spark':spark,'flame':fire,'stool':stool}
    for name,f in designs.items():
        for low in [False,True]: bank.add('45_%s_%d'%(name,low),f(low))
    for i in range(8):
        for j in [0,1]: bank.add('45_morph_%d_%d'%(i,j),change(i,j))
        def topology(j): return [s[:3] for s in bank.index['45_morph_%d_%d'%(i,j)]['s']]
        assert topology(0)==topology(1),(i,topology(0),topology(1))
    bank.close()
