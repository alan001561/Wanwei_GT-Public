from halls37 import *

def paver(g,x,z,w,d,y,m,v,rng):
    b=rng.uniform(.019,.056)
    uvx,uvz=rng.random(),rng.random()
    r=octagon(w-.016,d-.017,b)
    rim=[(x+a,y-.024,z+t) for a,t in r]
    core=[(x+a*(1-.024/w),y,z+t*(1-.026/d)) for a,t in r]
    uv=[(uvx+a*.674,uvz+t*.762) for a,t in r]
    g.face(core,m,v,uv,out=Y)
    for j in range(8):
        k=(j+1)%8
        g.face((rim[j],core[j],core[k],rim[k]),m,v*(.747+.149*sin(j)),out=Y)
    if rng.random()<.13:
        j=rng.randrange(4)*2
        p=core[j]
        q=lerp(lerp(p,core[j-3],.27),core[j-5],.102)
        t=lerp(p,q,.496)
        t=ax(t,Z,.037)
        # 天然裂纹不悬空，分叉在砖面止住。
        for a,b in ((p,t),(t,q)):
            g.face([move_y(a,.0014),move_y(ax(a,X,.009),.0014),move_y(ax(b,X,.009),.0014),move_y(b,.0014)],SLATE,.39,out=Y)

def paving(P):
    # 8 米模数铺装多套错缝，轴线有磨带，两旁实砌水槽。
    for i in range(5):
        rng=random.Random(992814+i)
        gs=[Geo(j) for j in range(3)]
        for g in gs:
            g.face(qr(-4,4,-4,4,-.026),SLATE,.52 if g.lod<2 else .97)
            if g.lod==2: continue
            n=12+(i%3) if not g.lod else 8
            for j in range(n):
                z=-4+(j+.5)*8/n
                k=6+i%2 if not g.lod else 5
                cuts=[-4]+[-4+8*s/k+(.263 if j%2 else -.263)+rng.uniform(-.114,.114) for s in range(1,k)]+[4]
                for a,b in zip(cuts,cuts[1:]):
                    v=rng.uniform(.878,1.16)
                    if g.lod:
                        g.face(qr(a+.012,b-.012,z-4/n+.009,z+4/n-.009),SLATE,v)
                    else: paver(g,(a+b)/2,z,b-a,8/n,0,SLATE,v,rng)
        P.shape_index['paving'+str(i)]=[g.save('paving'+str(i)) for g in gs]
    # 按楼下平台的转折掐边，中央每块砖有连续地坪。
    for j in range(16):
        z=16-j*8
        a,b=(-5,5)
        if j==0: a,b=-3,4
        if j==1: a,b=-4,5
        if j==15: a,b=-5,4
        P.walk(qr(a*8,b*8,z-4,z+4,0),'slate')
        for i in range(a,b):
            x=i*8+4
            P.put('paving'+str((j*7+i*i+3*i+j*i)%5),(x,0,z),pi*((j+i)%2))
    for x in (-4,4,12,-12):
        for j in range(3):
            z=-112-8*j
            P.put('paving'+str(j+2),(x,0,z),0)
            P.walk(qr(x-4,x+4,z-4,z+4,0),'slate')
    # 围边计有向缺口，街口预留与山路等宽。
    perimeter=[(-24,20),(-4,20),(4,20),(32,20),(32,12),(40,12),(40,-64),(40,-72),(40,-100),
               (32,-100),(32,-108),(16,-108),(16,-132),(-16,-132),(-16,-108),(-40,-108),
               (-40,-72),(-40,-64),(-40,4),(-32,4),(-32,12),(-24,12)]
    rock=Geo(1)
    for j,((x,z),(u,v)) in enumerate(zip(perimeter,perimeter[1:]+perimeter[:1])):
        a,b=(x,0,z),(u,0,v)
        if j not in (1,6,16): P.rails(a,b)
        length0=length(sub(b,a))
        n=max(1,round(length0/4.08))
        for s in range(n):
            p,q=lerp(a,b,s/n),lerp(a,b,(s+1)/n)
            rock.beam(move_y(p,-.261),move_y(q,-.261),.552,.469,SLATE,.031)
            rock.beam(move_y(p,-.752),move_y(q,-.752),.317,.461,ROCK,.024)
            rock.beam(move_y(p,-.821),move_y(p,-11.39),.455,.566,EBONY,.044)
            rock.beam(move_y(p,-1.613),move_y(q,-6.251),.336,.406,RED,.022)
            rock.face([move_y(p,-.215),move_y(q,-.215),move_y(q,-292),move_y(p,-292)],ROCK,.84)
            u0=lerp(p,q,.55)
            P.put('rock'+str(s%2),move_y(u0,-4.9-P.rng.uniform(0,2.112)),.47*s,(2.846,4.126,3.318),5)
    P.handmade('retaining',[rock],kind=3)
    # 底层室内用沿开间错向的木地板，在门槛前收边。
    for j,(_,x,z,w,d,_) in enumerate(HOUSES):
        gs=[Geo(i) for i in range(3)]
        deck(P,gs,-w/2+.126,w/2-.126,-d/2+.126,d/2-.126,.009,CEDAR if j%3!=1 else NAN,False)
        P.handmade('mat'+str(j),gs,(x,0,z))
    walks=[(0,20,0,-19),(0,-31,0,-43),(0,-61,0,-77),(0,-95,0,-132),
           (-40,-68,40,-68),(-38,-37,38,-37),(-32,-17,31,-17)]
    for i,(x,z,u,v) in enumerate(walks):
        P.street.append([x,z,u,v])
        p=(x,0,z)
        a=along(p,(u,0,v))
        total=hypot(x-u,z-v)
        gs=[Geo(j) for j in range(3)]
        for sign in (-1,1):
            for g in gs:
                c=sign*(3.486 if i<4 else 2.35)
                for t in (-1,1):
                    g.beam((0,-.021,c+.181*t),(total,-.021,c+.181*t),.155,.107,SLATE,.019,1.33)
                g.beam((0,-.037,c),(total,-.037,c),.219,.086,TILE,.007,.734)
                if g.lod==2: continue
                n=int(total/.212)
                for j in range(n):
                    xx=total*(j+.5)/n
                    g.beam((xx,.019,c-.147),(xx,.019,c+.147),.065,.036,EBONY,.008)
                for h in range(round(total/1.56)):
                    xx=h*1.56
                    g.beam((xx,.004,c-sign*.421),(xx+1.525,.004,c-sign*.421),.114,.021,EARTH,.007,.89)
        P.handmade('gutter'+str(i),gs,p,a)

def entrance(P):
    gs=[Geo(j) for j in range(3)]
    z=-5.734
    for a in (-1,1):
        p=(3.713*a,0,z)
        P.put('plinth4',p)
        P.put('post4',move_y(p,.42),0,(1.15,1.283,1.15))
        P.put('cluster4',move_y(p,3.864),0,(1.24,1.11,1.326))
        P.block(move_y(p,2.33),(.694,4.66,.694),0,'arch')
        P.block(move_y(p,.208),(.934,.416,.934),0,'base')
        P.lamp((a*2.643,2.757,z+.301),1.29,True)
        P.put('flag',(a*4.448,4.033,z+.25),0,(.864,1.497,.864),1)
        for g in gs:
            g.beam((3.708*a,3.353,0),(2.356*a,4.266,0),.211,.184,RED,.019)
            g.tube((2.643*a,3.639,.301),(2.643*a,4.338,.301),.027,BRASS,5)
            g.beam((2.643*a,4.323,.058),(2.643*a,4.323,.419),.111,.104,EBONY,.009)
            g.beam((1.098*a,3.724,.326),(1.098*a,3.724,.698),.119,.117,EBONY,.011)
            g.beam((4.448*a,3.994,.253),(4.448*a,4.482,.01),.071,.078,RED,.009)
        P.family_lamp(gs,(1.098*a,2.681,.618),3.71,(0,0,z))
    for g in gs:
        g.beam((-5.113,4.346,0),(5.113,4.346,0),.51,.429,RED,.026)
        g.beam((-5.21,4.514,0),(5.21,4.514,0),.561,.079,BRASS,.019)
        g.timber((0,4.075,.343),(3.416,.877,.245),EBONY,.031)
        for s in (-1,1):
            g.timber((0,4.075+s*.36,.471),(3.31,.056,.034),BRASS,.008)
            flower(g,(s*1.384,4.075,.468),.187,BRASS,4)
        pitched(g,8.3,.931,0,4.73)
    P.handmade('entry',gs,(0,0,z))
    P.overhead(qr(-4.27,4.27,z-.5855,z+.5855,4.544))
    P.overhead(qr(-1.708,1.708,z+.22,z+.466,3.6365))
    P.signs.append(['百 榫 悬 廊',[0,4.097,z+.48],0,.0104])
    for s in (-1,1):
        for n in range(15):
            t=2*(n+.5)/15-1
            P.put('pan0',(5.42*t,4.824+.76*abs(t)**5,z+s*1.7755),0 if s>0 else pi,(10.84/10.8,1,1),6)
    # 送回后可在石圈边看见家匣，环内保持净空。
    g=Geo(0)
    g.lathe(O,[(-.089,1.527),(.009,1.526),(.025,1.485)],SLATE,40,1.137)
    for r in (.431,1.181,1.358): g.arc((0,.031,0),X,Z,r,.014,BRASS,n=48,seg=4)
    for t in ring(8):
        s=ry(X,t)
        v=ry(Z,t)
        p=(0,.03,0)
        g.face([ax(p,s,.48),ax(ax(p,s,.76),v,.17),ax(p,s,1.068),ax(ax(p,s,.76),v,-.17)],BRASS,out=Y)
    P.handmade('return',[g],(0,0,7.5))
    P.fixture('seat',(-2.628,0,7.75),(.756,.911,.563))
    P.road_lamp((2.92,0,7.5),pi,1,True)
    # 正反两面木牌接到灯柱，让回廊归来与入口回望都能看清。
    g=Geo(0)
    g.timber((0,0,0),(.918,.423,.195),EBONY,.021)
    for s in (-1,1):
        g.timber((0,s*.171,0),(.877,.026,.209),BRASS,.005)
        for x in (-.395,.395): g.tube((x,0,0),(x,0,s*.111),.022,BRASS,7)
        P.signs.append(['归 程',[2.92,1.623,7.5+s*.112],0 if s>0 else pi,.0054])
    P.handmade('stone_title',[g],(2.92,1.623,7.5),kind=1)
    # 墙脚簇生的细蕨、缺石、零落的瓦片，不挤占门洞。
    for j,(_,x,z,w,d,_) in enumerate(HOUSES):
        for sign in (-1,1):
            t=sign*(w*.5-.992)
            c=(x+t,0,z+d/2+.543)
            P.put('rock2',c,j,(.539,.314,.487),2)
            for k in range(4):
                at=(x+t+sign*(k*.38-.582),0,c[2]+.204*sin(j+k))
                sc=.668+P.rng.random()*.587
                P.put('fern'+str((j+k)%2),at,k*1.563,(sc,sc,sc),2)
            for k in range(3):
                c1=(x+sign*(w/2+.372),0,z+(.1+.193*k)*d-d*.5)
                P.put('fern0',c1,j*.748,(.764,.912,.864),2)
    for j in range(4):
        for a in (-1,1):
            p=(a*3.892,0,-1.698-j*.783)
            if p[2]>-3.54: continue
            P.put('fern1',p,.73*j,(1.2,1.31,1.2),2)
    for a in (-1,1):
        for z0 in (-15.561,-33.647,-40.333,-64.108,-72.374,-97.11):
            P.road_lamp((a*3.917,0,z0),pi if a>0 else 0,1.06,True)

def gallery(P):
    gs=[Geo(i) for i in range(3)]
    h=8.4
    # 通廊与归廊各自有桥下穿行净空。折角外侧连续，内侧留人行口。
    for p in [(-2.417,2.417,-77,-61),(-2,2,-103,-95),(-36,-2,-103,-99),
              (-36,-32,-99,-25)]:
        deck(P,gs,*p,h)
    for a in (-1,1):
        x=a*2.327
        P.rails((x,h,-61),(x,h,-77))
        for k in range(5):
            z=-61.28-k*3.86
            P.put('plinth3',(x,h,z),0,(.71,.71,.71))
            P.put('post3',(x,h+.2982,z),0,(.73,.868,.73))
            P.put('cluster3',(x,h+2.792,z),pi/2*a,(.823,.874,.895))
            P.block((x,h+.149,z),(.682,.298,.682),0,'base')
            P.block((x,h+1.73,z),(.391,2.903,.391),0,'column')
            if k in (1,3):
                P.lamp((a*1.817,h+2.374,z),.91,True)
            if k in (1,4):
                P.block((x,h*.5,z),(.592,h,.592),0,'column')
                for g in gs:
                    g.beam((x,0,z),(x,h-.105,z),.54,.54,RED,.041)
                    g.beam((x,h-2.716,z),(x,h-.302,z+3.426),.334,.346,CEDAR,.019)
                    if k!=4: g.beam((x,h-2.716,z),(x,h-.302,z-2.481),.334,.346,CEDAR,.019)
            for g in gs:
                if a==1:
                    g.beam((-2.877,h+3.222,z),(2.877,h+3.222,z),.229,.244,RED,.015)
                    g.beam((0,h+3.31,z),(0,h+4.197,z),.173,.178,CEDAR,.012)
                g.beam((x,h+3.31,z),(0,h+4.17,z),.154,.184,NAN,.012)
                if k in (1,3):g.tube((a*1.817,h+2.979,z),(a*1.817,h+3.127,z),.018,BRASS,5)
        for k in range(4):
            P.family_lamp(gs,(a*1.708,h+2.414,-63.21-3.86*k),h+3.256)
        for g in gs:
            g.beam((a*1.708,h+3.253,-76.72),(a*1.708,h+3.253,-61.28),.156,.157,EBONY,.012)
            g.beam((x,h+3.316,-77),(x,h+3.316,-61),.326,.262,EBONY,.016)
            g.beam((x,h+3.424,-77),(x,h+3.424,-61),.211,.342,RED,.011)
            g.beam((x,h-.312,-77),(x,h-.312,-61),.343,.32,RED,.026)
            def roof(x0,z0): return (a*x0,h+4.219-.482*x0+.083*x0*x0,z0)
            for j in range(7):
                u=j*.46
                v=(j+1)*.46
                arc=[roof(u,-77),roof(v,-77),roof(v,-61),roof(u,-61)]
                g.face(arc,TILE,out=Y)
                if g.lod==0:P.overhead(arc)
            if g.lod<2:
                for j in range(41):
                    z=-61-j*.4
                    for k in range(4):
                        g.tube(roof(k*.81,z),roof((k+1)*.81,z),.054,TILE,5,1.27,cap=False)
            if a==1: g.tube(roof(0,-77),roof(0,-61),.184,TILE,8)
    for a,b in [((2,-95),(2,-103)),((2,-103),(-36,-103)),((-36,-103),(-36,-25)),
                ((-2,-95),(-2,-99)),((-2,-99),(-32,-99)),((-32,-99),(-32,-25))]:
        P.rails((a[0],h,a[1]),(b[0],h,b[1]))
    stair(P,gs,O,-34,-7,-25,4,8.4,48,False)
    # 长廊每隔两榀交叉撑，避开横街。
    for k,z in enumerate((-101,-92,-83,-74,-62,-52,-42,-32,-25)):
        for a in (-1,1):
            x=-34+a*1.67
            P.block((x,4.18,z),(.513,8.36,.523),0,'column')
            P.put('plinth6',(x,0,z))
            for g in gs:
                g.beam((x,.348,z),(x,h-.186,z),.452,.458,RED,.026)
                if z<-25: g.beam((x,h-3.826,z),(x,h-.277,z+3.882),.269,.277,CEDAR,.021)
                if z>-101: g.beam((x,h-3.826,z),(x,h-.277,z-3.882),.269,.277,CEDAR,.021)
        if k%2==0: P.road_lamp((-35.643,h,z),0,.922,True)
    for x in (-24,-14,-4):
        for u in (-102.63,-99.39):
            P.put('plinth4',(x,0,u))
            P.block((x,4.184,u),(.592,8.368,.592),0,'column')
            for g in gs:
                g.beam((x,.32,u),(x,8.246,u),.504,.499,RED,.025)
                for s in (-1,1): g.beam((x,5.623,u),(x+s*3.442,8.128,u),.26,.307,CEDAR,.026)
    for g in gs:
        for x in (-35.661,-32.34): g.beam((x,8.146,-103),(x,8.146,-25),.439,.299,EBONY)
        for z in (-102.645,-99.356): g.beam((-36,8.14,z),(2,8.14,z),.441,.314,EBONY)
    P.handmade('gallery',gs,(0,0,0),kind=3)
    # 为远、中、近距离取样约定眼点与目标。实拍由主控单独调度。
    P.views=[
        ['入口正向',[0,1.5,0],[-.78,1.51,-10.54]],
        ['墙脚',[-4.01,1.5,-2.13],[-7.432,.391,-4.65]],
        ['木样',[-1.68,1.5,-8.832],[-2.24,1.016,-10.313]],
        ['透格投影',[-5.534,1.5,-21.916],[-3.331,1.603,-19.014]],
        ['门槛回身',[.817,1.5,-19.476],[.1,1.767,-10.419]],
        ['梯井转角',[5.852,5.7,-57.726],[2.19,7.63,-49.856]],
        ['高桥',[0,9.9,-62.131],[0,10.2,-77.601]],
        ['入席',[-1.721,9.9,-84.125],[-2.681,9.387,-86.61]],
        ['望脊',[-34,9.9,-67],[3.561,6.73,-68]],
        ['天轮',[-1.1,9.9,-100.014],[0,40.517,-153]],
        ['桥下',[11.413,1.5,-68],[0,4.97,-68]]]
