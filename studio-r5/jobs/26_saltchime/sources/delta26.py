"""燕尾池一带的岩盐台地。池岸按制盐工序反推，池底、退卤线和水面共用剖面。"""
from stone26 import *

def crystal(o,p,width,h,drift=(0,0),yaw=0,color='c5e6e5',n=5,mat=HALITE):
    rings=[]
    for y,r,dx in [(0,.77,0),(.18,.98,0),(.78,1.,0),(.91,.78,.05),(1.,.18,.18)]:
        rings.append([tr(p, drift[0]*y+width*(r*cos(yaw+TAU*i/n)+dx), h*y,drift[1]*y+width*r*sin(yaw+TAU*i/n)) for i in range(n)])
    for i in range(n):
        k=(i+1)%n
        o.net(mat,[[v[i],v[k]] for v in rings],lambda j,t: tint(color,[.45,.67,.91,1.06,1.15][j]*(.94+.1*sin(i*7))))
    o.face(mat,rings[-1],tint(color,1.08),up=True)

def bloom(o,p,scale,seed,stems=7):
    r=rnd(seed)
    for i in range(stems):
        a=i*2.4+.2
        d=scale*r.uniform(.1,.5)*(i>0)
        h=scale*r.uniform(.42,.92)*(1 if i else 1.28)
        crystal(o,tr(p,d*cos(a),-.08*scale,d*sin(a)),h*r.uniform(.13,.28),h,(d*.74*cos(a),d*.74*sin(a)),a,r.choice(['a3d7db','afd9e5','e2efea','ffd9b9']),4)

def bedrock(o,p,size,seed,mat=CLIFF,tone='48536a',n=11,layers=6,solid=False):
    r=rnd(seed)
    a,h,b=size
    yaw=r.random()
    phases=[(1.+r.uniform(-.16,.16),i*TAU/n+r.uniform(-.16,.16)) for i in range(n)]
    rows=[]
    palette=[]
    for j in range(layers+1):
        t=j/layers
        rad=(1.07-.17*t)*(.69 if j==layers else 1.)*r.uniform(.83,1.09)
        palette.append(tint(tone,(.54+.56*t)*(.86+.2*r.random())))
        row=[]
        for f,w in phases:
            u=rad*f
            row.append(tr(p,a*(u*cos(w+yaw)+.16*t),h*(t+.036*sin(2*w+yaw)+.03*cos(5*w)),b*u*sin(w+yaw)))
        rows.append(row)
    o.net(mat,rows,lambda j,i:palette[j],True,flip=True)
    o.face(mat,rows[-1],tint(tone,1.14),up=True)
    if solid:
        # 与不规则岩块相同的水平轮廓，保留顶端内收。
        for arow,brow in zip(rows,rows[1:]):
            for k in range(n):
                l=(k+1)%n
                o.walls.extend([(arow[k],brow[k],brow[l]),(arow[k],brow[l],arow[l])])
        o.circles.append([*p,min(a,b),h])

def flower_set(art):
    for i in range(4):
        o=art.make('26_bloom_%d'%i)
        bloom(o,(0,0,0),1.,970+i,6+i)

def box_ring(x0,z0,x1,z1,n=12):
    return [lerp(a,b,j/n) for a,b in [((x1,0,z0),(x1,0,z1)),((x1,0,z1),(x0,0,z1)),((x0,0,z1),(x0,0,z0)),((x0,0,z0),(x1,0,z0))] for j in range(n)]

def pond(art,o,index,cx,cz):
    p=(cx,0,cz)
    box=box_ring(-6,-6,6,6)
    edge=[]
    for x,_,z in box:
        t=atan2(z,x)
        # 燕尾、半月、琴叶、荷包、云阶、雁翅、石榴、折扇、螺眼。
        a,b=cos(t),sin(t)
        dx=dz=0
        if index==0:
            r=1+.12*cos(3*t+.3)-.13*sin(2*t)+.055*cos(5*t)
            dx=.34*b*b
        elif index==1:
            r=1+.04*sin(5*t)
            dz=2.*a*a-.86
            b*=.78
        elif index==2:
            r=.94+.22*cos(2*t)-.044*sin(7*t)
            dz=.48*sin(3*t)
        elif index==3:
            r=1+.17*b-.1*cos(2*t)
            dx=-.57*a*b
        elif index==4:
            r=.94+.11*cos(4*t)-.04*sin(9*t)+.054*sin(t)
            dx=.21*cos(4*t)
        elif index==5:
            r=1+.18*sin(3*t)-.09*cos(2*t)
            dz=.75*a
        elif index==6:
            r=1+.13*cos(5*t)+.022*cos(10*t)
            dz=-.14*a*a
        elif index==7:
            r=1+.18*sin(t)+.04*cos(9*t)
            dx=.88*b*a
        else:
            r=1+.16*sin(2*t+.4)+.13*cos(3*t)+.02*cos(7*t)
            dx=.38*sin(2*t)
        edge.append((4.18*a*r+dx,0,3.78*b*r+dz))
    def ring(q,y):
        return [(v[0]*q,y,v[2]*q) for v in edge]
    # 入口处的坡脚向内放宽。底面边半径 0.49，最大卤位 -0.013。
    shape=[box,ring(1.093,0),ring(1.04,.015),ring(1.,.02),ring(.964,.007),ring(.927,-.013),ring(.49,-.37),ring(.32,-.37)]
    shades=['9aaeb4','b2bfc1','dedacd','e0e5d6','a2b5af','82a6aa','7c9b9f','9eb0ac']
    o.net(FROST,[[add(p,v) for v in each] for each in shape],lambda j,k:tint(shades[j],.98+.036*sin(k*2.39)),True,up=True,collision=1)
    o.net(FROST,[[add(p,v) for v in shape[-1]],[tr(p,0,-.37)]*len(edge)],'b1c1ba',True,up=True,collision=1)
    liquid=art.make('26_leach_%d'%index)
    liquid.net(WELL,[ring(.999,0),ring(.91,0),ring(.49,0),ring(0,0)],lambda j,i:['9edace','3c989e','277789','205479'][j],True,up=True)
    art.place(liquid,p,key='brine%d'%index,end=170)
    line=art.make('26_highwater_%d'%index)
    # 退水后的双线，一条浅盐，一条仍湿的深色晕。
    for z0,z1,c in [(-.042,-.019,'3a7281'),(-.016,.001,'d3e2d9')]:
        line.net(WET,[ring(1+z0,z0*.357/.437),ring(1+z1,z1*.357/.437)],c,True,up=True)
    art.place(line,p,key='mark%d'%index,end=100)
    crystals=art.make('26_rime_%d'%index)
    r=rnd(124+index)
    for i in range(20):
        point=mul(r.choice(edge),r.uniform(.055,.455))
        bloom(crystals,point,r.uniform(.09,.34),1943+index*23+i,3+i%4)
    art.place(crystals,tr(p,0,-.37),key='rime%d'%index,end=86)
    close=art.make('26_pondlip_%d'%index)
    for i in range(0,len(edge),3):
        a,b=mul(edge[i],1.023),mul(edge[(i+1)%len(edge)],1.024)
        close.tube(ETCH,[tr(a,0,.019),tr(lerp(a,b,.5),0,.018),tr(b,0,.018)],.012,'8fa29d',4)
    for i in range(5):
        a=mul(edge[(3+i*11)%len(edge)],1.061)
        bloom(close,tr(a,0,.006),r.uniform(.07,.18),index*25+i,4)
    # 开池时拆出的木闸以绳系住，收放时绕堰侧翻。
    a=mul(max(edge,key=lambda u:u[2]-.45*abs(u[0])),1.065)
    # 低档仍保留承托闸板的立柱和横担。可拆层只含盐花、刻线和铜箍。
    sill=add(p,a)
    for x in [-.34,.34]:
        o.column(tr(sill,x,.004),.047,.52,'794434',n=8,solid=False)
        close.ring(BRASS,tr(a,x,.45),.053,.012,'e7b765',10,4)
    for i in range(index+1):
        close.board(BRASS,tr(a,-.26+i*.065,.31,.109),(.024,.082,.02),'f5d682',rim=.005)
    o.board(WOOD,tr(sill,0,.27,.048),(.64,.17,.09),'75402d')
    art.place(close,p,end=65,trim=1)
    art.place('26_sluice',add(p,a),key='sluice%d'%index,end=105)
    art.layout['pools'].append({'i':index,'p':p,'edge':[[v[0],v[2]] for v in edge],'stop':tr(p,a[0],0,a[2]+.8)})
    art.layout['sites'].append({'kind':'pool','i':index,'p':add(p,a),'reach':2.9,'name':['燕尾','半月','琴叶','荷包','云阶','雁翅','石榴','折扇','螺眼'][index]+'池'})

def plateau(art):
    o=art.make('26_delta')
    sluice=art.make('26_sluice')
    sluice.board(WOOD,(0,0,0),(.89,.26,.11),'984d34')
    for x in [-.29,.29]:
        sluice.board(BRASS,(x,0,0),(.051,.26,.128),'d0a05c')
    bx=[-60,-50,-43,-37,-25,-13,-1,8,16,24,34,42,50,58]
    bz=[-56,-49,-41,-29,-17,-5,2,9,17,25,36,46]
    for j,(z0,z1) in enumerate(zip(bz,bz[1:])):
        for i,(x0,x1) in enumerate(zip(bx,bx[1:])):
            if i in [3,4,5] and j in [2,3,4]:
                ix=(4-j)*3+5-i
                continue
            rows=[[(x,0,z) for x in [x0,x1]] for z in [z0,z1]]
            o.net(FROST,rows,lambda u,v:tint('afbec0',.94+.056*sin((i+v)*2.17+(j+u)*1.36)),up=True,collision=1)
    for k in range(9):
        pond(art,o,k,-7-(k%3)*12,-11-(k//3)*12)
    # 开口以外凿成不齐的河崖。边缘石唇也是真实可踩面。
    boundary=[]
    for a,b,skip in [((-60,0,-56),(58,0,-56),0),((58,0,-56),(58,0,46),-8),((58,0,46),(-60,0,46),0),((-60,0,46),(-60,0,-56),1)]:
        count=ceil(length(sub(b,a))/2.2)
        side=unit(cross(UP,sub(b,a)))
        for i in range(count):
            p=lerp(a,b,i/count)
            w=p[0] if a[2]==b[2] else p[2]
            d=clamp((abs(w-skip)-8)/6)*clamp(min(i,count-i)/4)
            boundary.append((p,side,d))
    ring1=[t[0] for t in boundary]
    ring2=[add(a,mul(v,d*(3+sin(i*.43)+1.32*cos(i*.81)))) for i,(a,v,d) in enumerate(boundary)]
    o.net(FROST,[ring1,ring2],lambda j,i:['a5b6b6','cedad7'][j],True,collision=1,up=True)
    ledge=[ring2]
    for j,y in enumerate([-.3,-.49,-1.,-2.4,-5,-5.9,-9,-13,-17,-24]):
        ledge.append([tr(add(p,mul(boundary[i][1],(j*.33+sin(i*.4+j*.76)*1.85)*boundary[i][2])),0,y*(1+.06*sin(i*.5+j))) for i,p in enumerate(ring2)])
    o.net(CLIFF,ledge,lambda j,i:['cddad8','879bad','b6caca','748799','65798b','3f5b7d','668598','3a5677','435774','26466c','1b2c4e'][j],True,collision=2)
    for i,p in enumerate(ring2):
        if boundary[i][2]>.85 and i%3==0:
            art.place('26_bloom_%d'%(i%4),p,i*.6,.36+.49*(.5+.5*sin(i*2.03)),120,trim=1)
    art.place(o,end=460)

def spring(art):
    o=art.make('26_mother_seam')
    r=rnd(260)
    for i in range(8):
        a=(-2.1-i*1.62,-.17,-1.51+sin(i*.78)*.74)
        bedrock(o,a,(r.uniform(1.26,2.12),r.uniform(2.8,5.6),r.uniform(.95,1.79)),90+i,CLIFF,'698497',10,7,True)
        bloom(o,tr(a,.3,.1,.99),r.uniform(.6,1.85),i+32,8)
    # 横切出的岩盐纹和梳凿痕，近处轻微反光。
    for i in range(5):
        spine=[(-1.94-j*.68,1.1+i*.44+.22*cos(j*.77+i*.43),.16+.49*sin(j*.33)) for j in range(18)]
        o.tube(PEARL,spine,.074+i*.034,'bdced0',6,flat=.6)
    for j in range(14):
        a=(-2.5+j*.122,1.4+j*.054,.18+j*.02)
        o.tube(ETCH,[a,tr(a,.104,.17,.024),tr(a,.16,.36,.01)],[.004,.022,.004],'adc8c6',4)
    bedrock(o,(-1.8,-.1,-1.18),(1.9,2.95,1.58),116,HALITE,'a1c1cb',9,7,True)
    bloom(o,(-2.24,2.29,-1.05),1.34,318,9)
    # 弯竹滴嘴、铜束箍、溅水的千层石盂。
    o.tube(WOOD,[(-1.47,1.6,-.78),(-.55,1.47,-.03),(.04,1.32,.68)], [.134,.121,.115],'c69d5e',12)
    for i in range(3):
        a=lerp((-.55,1.47,-.03),(.04,1.32,.68),.52+.18*i)
        o.tube(BRASS,[a,tr(a,.021,-.007,.024)],.131,'d8a560',12)
    o.lathe(SLATE,(.04,0,.69),[(0,.5),(.08,.58),(.43,.68),(.55,.71),(.58,.6),(.25,.46),(.21,.0)],'698398',20)
    o.block((.04,0,.69),.69,.56,20)
    o.lathe(WELL,(.04,.472,.69),[(0,.59),(0,0)],'428b96',22)
    o.tube(DRIP,[(.04,1.32,.68),(.08,1.14,.69),(.13,.88,.75),(.133,.45,.76)],[.05,.037,.031,.045],'b6e9e0',9)
    for i in range(3):
        o.ring(FOAM,(.13,.477+i*.002,.76),.11+i*.115,.009,'cdece1',18,4,.94)
    for i in range(3):
        bloom(o,(-.61+i*.64,0,.18),.27+i*.12,812+i,6)
    art.place(o,(-8.5,0,-.76),end=190)
    art.layout['sites'].append({'kind':'draw','i':0,'p':(-8.46,0,.39),'reach':3.25,'name':'滴雪泉'})
    art.place('26_pail',(-7.42,0,-.55),.24,1.,82,key='empty_pail')

def district(art):
    flower_set(art)
    plateau(art)
    spring(art)
