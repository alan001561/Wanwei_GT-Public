"""巨大潮汐穹窿、雪钟和盐河。奇观由悬拱、沉积台阶、矿柱和铜铃实物组成。"""
from stone26 import *
from delta26 import bedrock,bloom,crystal
from arcade26 import gong,lantern,drape

def waterfall(o,origin,width,height,seed):
    r=rnd(seed)
    n=21
    rows=[]
    for j in range(17):
        t=j/16
        row=[]
        for i in range(n):
            u=i/(n-1)
            x=width*(u-.5)
            row.append(tr(origin,x*(1+.36*t)+.68*sin(3*t+u*1.73),-height*t,.87*sin(u*11.6)+.29*sin(i*2.1)+4.93*sqrt(t)))
        rows.append(row)
    o.net(DRIP,rows,lambda j,i:mix('4891ae','c5eee3',.33+.21*cos(i*3.17)+.23*j/16))
    for i in range(0,n,3):
        o.tube(FOAM,[tr(row[i],0,0,.031) for row in rows],.047+.055*r.random(),'a2d9d4',5)
    for i in range(8):
        a=tr(origin,r.uniform(-.27,.27)*width,-height+.091+r.random()*.16,5.72+r.random()*1.1)
        o.ring(FOAM,a,r.uniform(.31,.78)*width,.036+r.random()*.063,'87cbd4',26,4,.371+r.random()*.37,-.28,pi+.27)

def vault(art):
    o=art.make('26_river_cellar')
    r=rnd(18081)
    depth=-15.26
    center=(0,0,-43.)
    # 整块河面下穿过栈桥。水缘深浅随岩台位置、入水口改变。
    n=104
    rim=[]
    for i in range(n):
        a=i*TAU/n
        x,z=cos(a),sin(a)
        dist=1.+.08*cos(a*4+.54)+.069*sin(7*a)
        rim.append((203*x*dist,depth,-43+241*z*dist))
    rows=[]
    for j in range(10):
        t=j/9.
        rows.append([lerp((0,depth,-43),p,t) for p in rim])
    o.net(WATER,rows,lambda j,i:mix('204578','143259',abs(j-5)/6.),True,up=True)
    # 穹顶轮廓沿三条河口抬升，低处实开洞口。跨口不横置墙板。
    ns=147
    walls=[]
    base=[]
    for i in range(ns):
        a=i*TAU/ns
        x,z=cos(a),sin(a)
        f=1.+.063*cos(4*a+.54)+.033*sin(7*a)+.015*sin(19*a)
        u,v=163*x*f,-43+184*z*f
        gap=0
        if v < -150:
            gap=max(gap,clamp(1.-abs(u+5.)/66.))
        if u > 105:
            gap=max(gap,clamp(1.-abs(v+21.)/69.))
        if v>67:
            gap=max(gap,clamp(1.-abs(u+17.)/59.))
        base.append((x,z,f,gap))
    profile=[(1.22,-34),(1.044,-12),(1.026,-7),(.995,-5),(.98,-3),(1.,.4),(.974,2.),(1.036,6.3),
        (1.027,11.),(.987,12.1),(.945,14.2),(.968,16.),(.998,24.),(.94,27.),(.915,31.),(.956,33.),(.931,36.),
        (.848,41.),(.849,47.),(.811,51.),(.7,54.),(.546,60.),(.47,66.),(.36,67.),(.29,73.),(.18,78.),(.081,79.),(.0,84.)]
    for j,(radius,height) in enumerate(profile):
        row=[]
        for i,(x,z,f,gap) in enumerate(base):
            a=TAU*i/ns
            r0=radius*f*(1+.022*sin(16*a+j*.47)+.014*cos(i*1.81+j*.99))
            y=height+(1.7+.028*height)*sin(7*a+j*.23)+.79*sin(19*a)+.67*cos(i*2.4)
            if gap>0:
                y=max(y,-25.+56.*(1.-(1.-gap)**3)) if height<30 else y+3.8*gap
                r0+=gap*.27*max(0.,1.-height/51.)
            row.append((163*x*r0,y,-43+184*z*r0))
        walls.append(row)
    palette=['172946','223859','315876','466c83','548092','253e59','4e667b','344d6b','385470','5d7588','557080','354965','344863','354f72',
        '5f8398','2f496a','3d5e81','2f4661','2c435f','364866','223b57','2c4868','3e5f83','2e4767','3d6681','45778b','79adb5','c1dbcf']
    o.net(CLIFF,walls,lambda j,i:tint(palette[j],.91+.13*sin(i*.33+j*.61)),True)
    for j in [4,10,14,19]:
        row=walls[j]
        o.net(HALITE,[row,[tr(p,0,.483) for p in row]],'7c9cae',True)
    # 多簇倒生盐笋，按洞顶裂隙而非平面网格布置。
    for i in range(80):
        j=r.randrange(17,25)
        k=r.randrange(ns)
        a=tr(walls[j][k],0,.565)
        dy=-r.uniform(4.88,15.9)
        crystal(o,a,r.uniform(.74,2.6),dy,(r.uniform(-2.,1.),r.uniform(-1.,2.)),i,'5e859a',5,CLIFF)
        crystal(o,tr(a,.5,0,1.2),.74,.86*dy,(1.4,-1.4),i*.4,'83a5aa',5,HALITE)
    # 浅滩盐角与远端带凿痕的取水台。
    for idx,(x,z,h,size) in enumerate([(-74,-74,12.,13.),(-71,-173,27.,23.),(52,-170,13.,11.),
        (-113,-34,37.,19.),(107,43,19.,28.),(50,80,13.,18.),(-64,99,28.,24.),(127,-136,35.,31.),
        (85,-72,13.,18.),(-151,-93,36.,24.),(35,-88,8.,11.),(-28,-70,6.,9.)]):
        p=(x,depth-5,z)
        bedrock(o,p,(size,h+5.7,size*.71),411+idx,CLIFF,'54758b',15,9)
        for k in range(4):
            q=tr(p,r.uniform(-.48,.48)*size,h+3.1,r.uniform(-.34,.34)*size)
            bloom(o,q,r.uniform(.3,.7)*size,711+idx*8+k,4)
        for h0 in [1.,1.16]:
            o.ring(FOAM,(x,depth+.092,z),size*h0,.066,'66adbc',30,5,.83,-.4,4.26,.27)
    art.place(o,end=533)

def bells(art):
    o=art.make('26_bell_moon')
    # 主拱：错动的盐层围绕一处巨大天生孔洞。河灯、盐钟、盐瀑形成三档尺度。
    arches=[]
    r=rnd(2631)
    center=(-17,-14.81,-148.3)
    m=57
    for i in range(m):
        t=pi*i/(m-1)
        a,b=cos(t),sin(t)
        radius=55.8+4.98*cos(t*4.2)+1.26*sin(9*t)+.73*sin(22*t)
        center_z=6.5*sin(t*2.37)-4.8*cos(t*3.7)
        breadth=10.+4.8*cos(t*4.)+1.46*sin(7*t)
        profile=[(-.746,-.3),(-.53,-.824),(.042,-1.),(.96,-.616),(1.041,-.218),(.77,.019),
               (.99,.18),(.893,.416),(.68,.49),(.733,.671),(.52,.918),(.192,.93),(.133,.773),
               (-.244,.887),(-.42,.659),(-.45,.538),(-.616,.55),(-.699,.31),(-.69,.14),(-.889,.027)]
        row=[]
        for j,(dr,dz) in enumerate(profile):
            q=radius+breadth*dr+.94*sin(t*19+j*.17)
            row.append(tr(center,a*q,b*q*1.13-5.2*a+2.73*sin(t*3),center_z+dz*breadth*1.2+cos(31*t+j)))
        arches.append(row)
    palette=['43627b','496684','475c79','62849a','86a0a9','abc8c4','709097','608095','8cabb6','c5dcd9',
        '87a9b3','638393','9ebfca','7595a8','add0d3','93b8c1','69879d','7fa7ad','9ec6cd','496882']
    o.net(CLIFF,arches,lambda j,i:tint(palette[i],.92+.19*sin(j*.52+i*.116)),True,flip=True)
    for k in [9,14,18]:
        path=[tr(row[k],0,0,.317) for row in arches]
        o.tube(HALITE,path,.32 if k==9 else .235,'c3e4df',6,flat=.461)
    for i in range(3,m-3):
        p=arches[i][17 if i%2 else 15]
        if p[1]<12.: continue
        for j in range(2):
            crystal(o,tr(p,r.uniform(-.7,.7),.65,r.uniform(-.7,.7)),r.uniform(.48,1.9),-r.uniform(1.84,7.66),(-.93,.49),i*.73,'b5d4d4' if j else '8aaab4',5)
    # 铜制镇潮铃悬在洞眼，七组小铃与缆穗顺势垂下。
    bell=(-20.,25.,-138.5)
    for i in [-1,1]:
        o.tube(BRASS,[tr(bell,i*1.2,4.5),tr(bell,i*2.38,9.),tr(bell,i*6.1,19.),tr(bell,i*9.,27.)],.242,'8c5539',9)
        for j in range(5):
            k=j/4.
            p=lerp(tr(bell,i*2.38,9.),tr(bell,i*6.1,19.),k)
            o.ring(BRASS,p,.317,.078,'edb454',11,5)
    gong(o,bell,7.84)
    for i in [-3,-2,-1,1,2,3]:
        p=tr(bell,i*8.25,1.91*abs(i)+.544,2.66*sin(i))
        o.tube(LACE,[tr(p,0,.81),tr(p,.3,17.76),tr(p,.81,26.5)],.076,'c18649',6)
        gong(o,p,1.32+.12*(i%2))
    # 左侧自然漫出的盐瀑。水口平台压在同一层岩体上。
    bedrock(o,(-71,-21.,-177),(28,43.,23.),431,CLIFF,'5c8097',17,11)
    waterfall(o,(-69,21.,-155.),17.4,36.26,962)
    waterfall(o,(52,6.,-185.),9.2,21.26,947)
    for i in range(3):
        q=(-26+i*4.6,-15.21,-138.5)
        o.ring(FOAM,q,4.54+i*2.81,.087,'648ea3',27,5,.55,.18,5.24)
    # 吊索的横向垂度由自身重量决定，幡绳在拱下保持净高。
    for k in [-1,1]:
        line=[(-18.+k*(4.26+j*2.8),16.42-.42*j+.049*j*j,-141.-3.47*cos(j*.34)) for j in range(19)]
        o.tube(LACE,line,.082,'b68243',6)
        for j in range(1,18,2):
            drape(o,tr(line[j],-.69),1.41,2.17+.81*sin(j), 'c55530' if j%4==1 else 'e3a056',False)
    art.place(o,end=510)

def build(art):
    vault(art)
    bells(art)
    art.layout['views']=[
        ['入口接卤',[-1.1,2.28,2.3],[-8.22,1.02,-.06]],
        ['高桥回望',[1.7,2.46,-43.9],[-15.,19.2,-142.]],
        ['钟下靛河',[-15.8,-10.26,-112.],[-17.9,20.,-139.]],
        ['燕尾湿线',[-5.9,1.23,-6.32],[-7.9,-.28,-11.13]],
        ['听火檐下',[10.19,1.46,-12.34],[11.,.87,-15.7]],
        ['路口一碗',[-8.31,1.53,11.2],[-7.41,.973,13.118]],
        ['窄檐转角',[39.81,1.71,-15.62],[37.53,1.06,-18.11]],
        ['桥上脚下',[2.412,2.54,-109.69],[0,1.07,-111.7]],
        ['桥下脚下',[3.989,-10.63,-112.13],[0.,-11.91,-112.]],
        ['盐钟远眺',[1.46,2.091,29.6],[-20.,24.6,-138.5]]
    ]
