"""九段岩脉。交叉口在邻接端共享一整圈断面，桥与水巷各有独立底面。"""
from ww35_atlas import *

NODES={
 'court_w':amph(-1.98,68.), 'court_n':amph(.77,68.),
 'court_r':amph(-1.345,68.), 'court_e':amph(1.982,68.),
 'turn':(-531.,-24.,151.),'kilns':(-1180.,-61.,64.),
 'pier':(-134.,-19.,-646.),'ridge':(-427.,-34.,-1236.),
 'D34_35':(-2032.,-96.,160.),'D30_35':(-544.,-48.,-2032.)
}

LINKS=[
 ('west','桂屑坡','court_w','turn',[(-131,-3,46),(-242,-8,126),(-337,-13,159),(-431,-19,176)]),
 ('wine','卧瓮湾','turn','kilns',[(-679,-31,154),(-793,-35,234),(-912,-48,215),(-1047,-52,117)]),
 ('kiln','百窑栈','kilns','D34_35',[(-1357,-73,91),(-1530,-85,234),(-1692,-86,271),(-1852,-93,182),(-1954,-96,160),(-1996,-96,160),(-2017,-96,160)]),
 ('north','叠响坡','court_n','pier',[(97,-4,-147),(92,-7,-279),(23,-11,-344),(-64,-13,-396),(-155,-17,-540)]),
 ('ridge','滴乳脊','pier','ridge',[(-179,-21,-797),(-222,-28,-963),(-291,-28,-1130)]),
 ('snow','碎银隘','ridge','D30_35',[(-579,-38,-1371),(-665,-44,-1550),(-592,-48,-1733),(-538,-47,-1908),(-544,-48,-1976),(-544,-48,-2011),(-544,-48,-2022)]),
 ('bridge','穿桂悬桥','turn','pier',[(-512,-17,39),(-539,-14,-93),(-530,-12,-235),(-488,-13,-401),(-380,-19,-519),(-264,-19,-606)]),
 ('water','枕河下巷','kilns','court_r',[(-1080,-59,-88),(-926,-56,-212),(-698,-50,-247),(-530,-49,-235),(-370,-43,-221),(-234,-32,-151),(-175,-19,-76),(-106,-6,-42)]),
 ('east','翠汀水脉','court_e','pier',[(135,-3,68),(330,-11,95),(458,-26,44),(629,-30,-150),(712,-39,-296),(650,-44,-451),(579,-39,-570),(480,-37,-646),(298,-26,-725),(96,-27,-704)])
]
HUBS={'kilns':('石瓮口',2),'turn':('连桥台',1),'pier':('回音渡',0),'ridge':('银泉关',2)}

def tangent(a,b):
    return unit((b[0]-a[0],0,b[2]-a[2]))

def chord(a,b):return length(sub(a,b))

def joint(name,p):
    q=NODES[name]
    if name not in HUBS:return q
    return offset(q,tangent(q,p),15.)

def ribbon(idx,route):
    label,title,a,b,pts=route
    knots=[joint(a,pts[0]),*pts,joint(b,pts[-1])]
    points=[]
    for i,(p,q) in enumerate(zip(knots,knots[1:])):
        prev=knots[i-1] if i>0 else p
        nxt=knots[i+2] if i+2<len(knots) else q
        out=unit(sub(q,prev)) if i>0 else tangent(p,q)
        incoming=unit(sub(nxt,p)) if i+2<len(knots) else tangent(p,q)
        L=chord(p,q)
        between=curve([p,offset(p,out,.318*L),offset(q,incoming,-.318*L),q],max(3,ceil(L/5.7)))
        if not points:points.append(p)
        points.extend(between[1:])
    rows=[];distance=0.
    for j,p in enumerate(points):
        if j:distance+=chord(p,points[j-1])
        d=tangent(points[max(0,j-1)],points[min(len(points)-1,j+1)])
        if j==0:d=tangent(knots[0],knots[1])
        if j==len(points)-1:d=tangent(knots[-2],knots[-1])
        side=(-d[2],0,d[0])
        w=5.77+.847*sin(.0178*distance+idx)+.397*cos(.073*distance+1.18)
        if label=='bridge' and -344<p[2]<-112:w=4.676
        if label=='water':w+=.49
        if b.startswith('D'):
            w=6+(w-6)*min(1.,chord(p,NODES[b])/60.)
        if j==0 and a.startswith('court_'):p=offset(p,Y,.012)
        if j==len(points)-1 and b.startswith('court_'):p=offset(p,Y,.012)
        rows.append((p,side,w,distance))
    return rows

def lock(A,id,title,center,inward,edge):
    base="35_"+id
    deck=Mesh(base+'_deck');roof=Mesh(base+'_roof');cord=Mesh(base+'_cord')
    profile=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
    def point(t,offset_,h=0):return offset(offset(offset(center,edge,offset_),inward,t),Y,h)
    cuts=[0.,10.,16.]
    for d,e in zip(cuts,cuts[1:]):
        for k in [-6.,-3.,0.,3.]:
            deck.quad(point(d,k),point(d,k+3),point(e,k+3),point(e,k),SLATE,Y,
                      uv=[(k,d),(k+3,d),(k+3,e),(k,e)])
        for (x,y),(u,v) in zip(profile,profile[1:]):
            roof.quad(point(d,x,y),point(e,x,y),point(e,u,v),point(d,u,v),BASALT,
                      add(mul(edge,-(x+u)),(0,-(y+v)*.54,0)))
    # 固定端面绝不放灯、台阶或突出装饰；独立版只额外挂可解除的终点绳。
    for h in [.69,1.17]:
        pts=[point(10.,i*.49,h+.173*(i/12)**2) for i in range(-12,13)]
        cord.sweep(pts,.037,ROPE,7)
    for j in range(-4,5):
        p=point(10.,j*1.17,1.19+.129*(j/4)**2)
        cord.lathe(p,[(.131,-.612),(.114,-.548),(.094,-.22),(.142,-.073),(.043,0)],PAPER,8)
        cord.torus(offset(p,Y,-.084),.138,.017,GOLD,8,4)
    A.model(cord)
    A.put(id+'_cord',ORIGIN,0,1.,0,'end_'+id,3400)
    A.solid(point(10.,0),( .189,12.) if id=='D34_35' else (12.,.189),7.005,'end_'+id)
    A.region(deck);A.region(roof,'tunnel')
    A.d['gates'].append({'id':id,'title':title,'point':rounded(center),'stop':rounded(point(10,0)),
                         'normal':rounded(mul(inward,-1)),'kind':'gate','material':'deep_slate_01'})

def join_fan(A,hub,rims):
    o=NODES[hub]
    m=Mesh('35_joint_'+hub);edge=Mesh('35_joint_'+hub+'_rim')
    def angle(p):
        d=sub(p,o)
        return atan2(d[0],d[2])%tau
    ring=[]
    for k,pair in enumerate(rims):
        for p in pair:ring.append((angle(p),k,p))
    ring.sort()
    for i,(a,j,p) in enumerate(ring):
        b,k,q=ring[(i+1)%len(ring)]
        if b<a:b+=tau
        if k==j:
            m.face([p,q,o],SLATE,Y)
            continue
        n=ceil((b-a)*10.)
        rim=[p]
        for index in range(1,n):
            f=index/n
            rim.append(polar(o,a+(b-a)*f,15.54+sin(f*pi)*1.28+.249*sin(index*.91)))
        rim.append(q)
        for u,v in zip(rim,rim[1:]):
            m.face([o,u,v],SLATE,Y)
            edge.quad(u,v,offset(v,Y,-11.),offset(u,Y,-11.),BASALT,sub(u,o))
        if n>7:
            middle=rim[n//2]
            inward=tangent(middle,o)
            yaw=atan2(inward[0],inward[2])
            p=offset(middle,inward,2.13)
            A.put('path_light',p,yaw,1.75,0,'warm',274)
            A.solid(p,.533,3.31)
            if b-a>1.31:
                for s in (-1,1):
                    q=add(p,rotate((s*2.404,0,.89),yaw))
                    A.put('gallery_bench',q,yaw,1.,0,'base',160)
                    A.solid(q,(2.254,.509),.51,'base',yaw)
    for r in [4.7,4.943,7.9]:
        edge.torus(add(o,(0,.013,0)),r,.027,GOLD,42,4)
    A.d['guides'].append([hub,HUBS[hub][0],rounded(o)])
    A.region(m);A.region(edge,'trim',350)

def wall_point(row,side,j,mode,seed,extra=0.):
    p,axis,w,t=row
    u=.019*t+seed*1.67+2.17*side
    noise=sin(u*1.89)*.71+cos(u*.481)*.32
    ridge=3.17*sin(u*.923)+.929*cos(u*4.521)
    # 分层错动的石灰岩腰和被地下河掏空的内凹脚。
    if mode=='roof':
        pts=[(.08,-.81),(.42,.381),(1.21,3.17+noise),(.916,6.84+noise),
             (.239,7.71+noise*1.71),(-1.791,10.63+ridge*.34),(-w,12.5+ridge*.27)]
    elif mode=='cliff':
        pts=[(.05,-.83),(.61,.44),(.837,1.39+noise*.36),(1.78,3.9+noise),
             (1.23,5.84+noise),(2.48,9.211+ridge*.61),(4.666,13.64+ridge),(7.98,24.1+ridge*2.21)]
    else:
        pts=[(0.,0.),(.087,-.454),(-.183,-1.39),(.96,-3.352),(1.618,-5.197),(3.27,-12.39),(5.15,-22.31)]
    d,h=pts[j]
    mix=.0 if j==0 or (mode=='roof' and j==6) else .17+.10*j
    d+=mix*(sin(u*1.81+j*2.62)*.61+sin(t*2.45)*.327)+extra
    if mode=='roof' and j==6:d=-w;h=12.5+1.59*sin(t*.026)+.592*cos(t*.052)
    return add(offset(p,axis,side*(w+d)),(0,h,0))

def valley(A,idx,label,title,rows,start,stop,theme):
    ident=label+'_%02d'%start
    deck=Mesh('35_walk_'+ident)
    sides=Mesh('35_rim_'+ident)
    relief=Mesh('35_relief_'+ident)
    accents=Mesh('35_motif_'+ident)
    rng=Random(35391+idx*571+start)
    for j in range(start,stop):
        p,s,w,t=rows[j]
        q,u,v,b=rows[j+1]
        mid=lerp(p,q,.5)
        bridge=label=='bridge' and -347.<mid[2]<-115.
        cross_low=label=='water' and abs(mid[0]+530)<63.
        near_court=(mid[0]**2+(mid[2]+20)**2)**.5<89.
        c=tint(theme,1.014+.027*sin(j*1.38))
        # 行走面主路与两侧石压边同高，宽度不同。窄缝作为着色纹理处理。
        for side in (-1,1):
            a=offset(p,s,side*w);d=offset(q,u,side*v)
            a0=offset(a,s,-side*.575);d0=offset(d,u,-side*.575)
            deck.quad(p,q,d0,a0,WOOD if bridge else c,Y,
                      uv=[(0,t),(0,b),(v-.575,b),(w-.575,t)])
            deck.quad(a0,d0,d,a,tint(PINE if bridge else theme,.739),Y,
                      uv=[(w-.575,t),(v-.575,b),(v,b),(w,t)])
            sides.quad(a,d,offset(d,Y,-.45),offset(a,Y,-.45),BASALT,mul(s,side))
            if bridge:
                sides.quad(offset(a,Y,-.45),offset(d,Y,-.45),offset(q,Y,-.45),offset(p,Y,-.45),PINE,mul(Y,-1))
            if near_court:continue
            tunnel=label in ('kiln','snow') and len(rows)-j<10
            opening=label in ('west','ridge','water') and (int(t/157.)+idx)%3==1
            tunnel=tunnel or (not cross_low and not bridge and opening)
            wet=label in ('water','east','wine') and side==(-1 if label!='east' else 1)
            wall='roof' if tunnel else 'cliff' if not wet and not bridge and not cross_low and ((side>0)==(idx%2==1) or sin(.011*t+side)>.44) else 'bank'
            if bridge:wall=''
            if wall:
                last={'roof':6,'bank':6,'cliff':7}[wall]
                for k in range(last):
                    pa=wall_point(rows[j],side,k,wall,idx)
                    pb=wall_point(rows[j+1],side,k,wall,idx)
                    pc=wall_point(rows[j+1],side,k+1,wall,idx)
                    pd=wall_point(rows[j],side,k+1,wall,idx)
                    col=[BASALT,theme,BASALT,SLATE,theme,BASALT,SLATE][k]
                    target=mul(s,-side if wall!='bank' else side)
                    if wall=='roof' and k>=4:target=mul(Y,-1)
                    relief.face([pa,pb,pc],tint(col,.854+.197*rng.random()),target)
                    relief.face([pa,pc,pd],tint(col,.825+.177*rng.random()),target)
                if wall=='bank' and not cross_low:
                    l1=offset(a,Y,-3.33-.23*sin(.028*t));l2=offset(d,Y,-3.33-.23*sin(.028*b))
                    w1=12.+4.38*sin(t*.0113);w2=12.+4.38*sin(b*.0113)
                    r1=offset(l1,s,side*w1);r2=offset(l2,u,side*w2)
                    relief.quad(l1,l2,r2,r1,RIVER,Y)
                    far1=offset(offset(r1,s,side*3.),Y,7.2+5.2*sin(t*.019))
                    far2=offset(offset(r2,u,side*3.),Y,7.2+5.2*sin(b*.019))
                    relief.quad(r1,r2,far2,far1,tint(BASALT,.89),mul(s,-side))
            # 向外一侧的栏索沿曲线连成一条，下方留透景。
            if bridge or wall=='bank':
                for h in ([.47,1.067] if bridge else [.785]):
                    z1=offset(offset(a,s,-side*.124),Y,h)
                    z2=offset(offset(d,u,-side*.124),Y,h)
                    sides.sweep([z1,lerp(z1,z2,.5) if bridge else offset(lerp(z1,z2,.5),Y,-.143),z2],.068 if bridge else .032,LACQUER if bridge else ROPE,5,False)
                pillar=offset(a,s,-side*.124)
                sides.sweep([pillar,offset(pillar,Y,1.239 if bridge else .968)],[.094,.071],PINE,6)
                sides.lathe(pillar,[(.106,1.176 if bridge else .901),(.099,1.241 if bridge else .978),(.039,1.316 if bridge else 1.028)],BRONZE,6)
                if bridge and j%4==0 and abs(p[2]+235)>18:
                    bottom=offset(pillar,Y,-58.)
                    sides.sweep([bottom,offset(pillar,Y,-.315)],[.927,.419],SLATE,8)
                    for t0 in (-1,1):
                        k0=rows[max(0,min(len(rows)-1,j+t0*2))]
                        target=offset(offset(k0[0],k0[1],k0[2]*side),Y,-.431)
                        sides.sweep([offset(pillar,Y,-6.38),target],[.331,.257],PINE,6)
            if bridge:
                div=max(1,round((b-t)/.442))
                for n in range(div):
                    point=offset(lerp(p,q,n/div),Y,.008)
                    end=offset(lerp(a,d,n/div),Y,.008)
                    accents.quad(point,end,lerp(end,offset(d,Y,.008),.022/div),lerp(point,offset(q,Y,.008),.022/div),PINE,Y)
            if (j+idx*3)%9==0 and side==(1 if j%2 else -1):
                foot=offset(p,s,side*(w-.641))
                A.put('path_light',foot,t*.071,1.086,0,'warm',208)
                A.solid(foot,.339,2.067)
            if j%4==0 and side==-1 and not tunnel and not bridge:
                f=offset(p,s,side*(w-.42))
                A.put('fern' if (j//4+idx)%3 else 'lumen_reed',f,t,.774+rng.random()*.58,1,'base',88)
            if j%3==0 and wall=='cliff':
                loc=offset(a,s,side*1.378)
                A.put('scree_'+str((j//3)%3),loc,t*.014,(1.04+rng.random()*.671,1.63+rng.random()*4.,1.38),0,'base',180)
            if j%4==0 and wall=='bank' and not cross_low:
                loc=offset(offset(a,s,side*12.14),Y,-5.81)
                A.put('scree_'+str((idx+j)%3),loc,t*.094,(4.33,5.34+9.16*rng.random(),3.614),0,'base',240)
    A.region(deck)
    A.region(sides,'rock',341)
    if relief.idx:A.region(relief,'trim',434)
    if accents.idx:A.region(accents,'trim',129,1)

def routes(A):
    seams={'D34_35':('瓮火西口',(-2048.,-96.,160.),X,Z),'D30_35':('凝露北口',(-544.,-48.,-2048.),Z,X)}
    rims={k:[] for k in HUBS}
    for idx,route in enumerate(LINKS):
        label,title,a,b,pts=route
        rows=ribbon(idx,route)
        way=[row[0] for row in rows]
        for n,i in [(a,0),(b,-1)]:
            p,axis,w,t=rows[i]
            if n in HUBS:
                rims[n].append((offset(p,axis,w),offset(p,axis,-w)))
                if i==0:way.insert(0,NODES[n])
                else:way.append(NODES[n])
        theme=[SLATE,finish('735956'),finish('62515a'),finish('556a76'),finish('55606d'),finish('687c8b'),LIME,finish('405c63'),finish('38635c')][idx]
        for j in range(0,len(rows)-1,54):
            valley(A,idx,label,title,rows,j,min(j+54,len(rows)-1),theme)
        if b in seams:
            gate=seams[b]
            lock(A,b,*gate)
            way.extend([offset(gate[1],gate[2],t) for t in [12.,10.,8.,4.,0.]])
        A.d['paths'].append(dict(id='35_reunion/'+label,title=title,a=a,b=b,
                                     points=[rounded(p) for p in way]))
    for hub,neighbors in rims.items():join_fan(A,hub,neighbors)
    A.d['crossing']=[[-530.,-12.,-235.],[-530.,-49.,-235.]]
