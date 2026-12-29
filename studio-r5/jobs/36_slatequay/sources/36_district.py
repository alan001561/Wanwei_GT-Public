"""组合本区。河床、半月埠浮膜、四条漫流、远岩与街坊。"""
from quay36_town import *
from quay36_routes import outside
from quay36_valley import finish_valleys

def water_skin(w):
    # 束窄后进入桥孔，另一支从水车下经过。水面在两条纤道以下。
    def channel(path):
        old=None
        banks=[]
        for j,(x,y,z,b) in enumerate(path):
            d=tan(xyz(path[max(0,j-1)][0],path[max(0,j-1)][2]),xyz(path[min(len(path)-1,j+1)][0],path[min(len(path)-1,j+1)][2]))
            side=turn(d)
            p=(x,y,z)
            new=[move(p,side,b*(i/4-1)) for i in range(9)]
            banks.append([[round(q[0],5),round(q[2],5)] for q in (new[0],new[-1])])
            if old:
                for k in range(1,9):
                    points=[old[k-1],old[k],new[k],new[k-1]]
                    w.mesh(av(points),"river").face(points,23,.81,U)
                for k in [0,8]:
                    w.mesh(p).face([new[k],old[k],move(old[k],U,-2.474),move(new[k],U,-2.472)],18,.619)
            old=new
        w.special.setdefault("rivers",[]).append(banks)
    channel([(-46,-4.34,-113,17),(-24,-4.412,-86,17),(-17,-4.447,-61,15),(-17,-4.474,-48,15),(-15,-4.53,-28,14),
             (-17,-4.567,-17,14),(-24,-4.582,-5,13),(-22,-4.61,12,12),(-12,-4.764,29,11),(19,-4.885,47,14),(38,-4.925,71,14),(26,-5.064,103,9)])
    channel([(82,-3.87,-102,9.882),(84,-3.916,-63,8.746),(85,-3.938,-47,6.6),(85.2,-3.957,-32,3.1),
             (85.26,-4.032,-16,3.05),(84.91,-4.083,-1,3.617),(79,-4.125,14,8),(50,-4.29,28,9.5),(22,-4.88,46,12)])
    # 雨水从北檐接落至暗沟，再沿有落差的实际槽底漫出。
    pools=[
        ("入埠灯阶",(-.81,0,-4.426),1.798,1.04,[(-1.62,0,-5.11),(-2.81,0,-5.852),(-3.47,0,-7.995),(-3.568,-.16,-8.751)]),
        ("埠头石粉",(1.07,-3.2,-23.425),1.454,1.012,[(.116,-3.2,-22.712),(-3.64,-3.2,-20.722),(-7.313,-3.2,-20.536)]),
        ("背巷檐沟",(16.52,-3.2,-24.737),2.124,.683,[(17.388,-3.2,-25.287),(18.321,-3.2,-26.46),(18.434,-3.2,-27),(18.731,-3.756,-27.152)]),
        ("桥头雨痕",(99.167,3.2,-23.824),1.931,1.108,[(99.13,3.2,-22.91),(99.028,3.2,-20.434),(99.071,3.2,-19),(99.38,2.815,-18.858)])
    ]
    for j,(name,p,rx,rz,path) in enumerate(pools):
        item={"name":name,"q":p,"rx":rx,"rz":rz,"overflow":path}
        w.puddles.append(item)
        m=w.mesh(p,"pool")
        n=32
        def site(a,v):
            k=1+.132*sin(a*3+j)+.032*cos(a*7-j*3)+.062*sin(a*9)
            dy=.009+(.013+.004*sin(a*4+v*11))*(1-v*v)
            return add(p,(rx*v*k*cos(a),dy,rz*v*k*sin(a)))
        rings=[]
        for step in range(1,9):
            v=step/8
            edges=[site(TAU*t/n,v) for t in range(n)]
            if step==1:
                for i in range(n):m.face([site(0,0),edges[i],edges[(i+1)%n]],23,.945,U)
            else:
                for i in range(n):
                    a,b=i,(i+1)%n
                    m.face([rings[-1][a],rings[-1][b],edges[b],edges[a]],23,.91-v**7*.816,U)
            rings.append(edges)
        fm=w.mesh(p,"flow")
        old=None
        for idx in range(1,len(path)):
            a,b=path[idx-1:idx+1]
            side=turn(tan(a,b))
            cnt=max(5,ceil(length(sub(b,a))/.16))
            for k in range(cnt+1):
                if k==0 and idx>1:continue
                q=move(move(mix(a,b,k/cnt),U,.013+.0018*cos(k*.53)),side,.034*sin(k*.83))
                r=.065+.022*cos(k*.822+j)
                pair=[move(q,side,-r),move(q,side,r)]
                if old:
                    fm.face([old[0],old[1],pair[1]],23,.842,U)
                    fm.face([old[0],pair[1],pair[0]],23,.842,U)
                old=pair
        w.sources.append(["drip",p,name])

def cliffs(w):
    # 岸口围合为天然片岩穹穴。所有起伏收进地下层。岩体远端与闭合顶壳相交。
    c=(40,-12,-12)
    pseries=[]
    for j in range(49):
        a=TAU*(j%48)/48
        s=sin(3*a+.92)
        # 东南两向留下贯通的承接山口。
        gap=(-.53<a-pi*2<.211 or a<.32 or 1.09<a<2.35)
        outline=[]
        for r,h in [(1.12,-12),(1.0,16),(.943,29),(.68,42),(.393,48),(.01,56)]:
            k=r*(1+.041*sin(9*a+.31))
            outline.append(add(c,(138*k*cos(a),h+10+.072*h*s,116*k*sin(a))))
        if pseries:
            for k in range(2 if gap else 1,len(outline)):
                q=[outline[k-1],outline[k],pseries[-1][k],pseries[-1][k-1]]
                w.mesh(av(q),"far").face(q,18 if k%3 else 19,.439+.093*cos(a*9),norm(sub(c,av(q))))
        if not gap and j%48:
            w.put("rock%d"%(j%4),move(outline[0],U,-.41),a,(15.6,18.7,14.3),3)
        pseries.append(outline)
    for i in range(1,len(pseries)):
        a=pseries[i-1][0];b=pseries[i][0]
        w.mesh(a,"far").face([a,b,c],18,.528,U)
    # 垂石保持上粗下细。水埠西侧与北侧形成三道高低错落的岩壁。
    for j in range(31):
        x=R.uniform(-49,104);z=R.uniform(-77,46)
        p=(x,R.uniform(26,34),z)
        w.mesh(p,"far").rod(move(p,U,-R.uniform(6.13,17.7)),move(p,U,31),.221,18,7,tip=R.uniform(3.16,8.61))
    for j in range(46):
        p=(-39.6+6.21*sin(j*.37),-9.1,34-j*2.524) if j<32 else (-21+(j-32)*10.33,-10,-84+2.253*sin(j*1.25))
        w.put("rock%d"%(j%4),p,.457*j,(5.143+R.random()*2.88,10.273+R.random()*6.412,5.528),3)
    for i in range(21):
        z=-19.66-i*1.813
        p=(-30.72,-5.514,z)
        w.put("rock2",p,.137*i,(3.16,1.45,2.41),2)
        w.put("grass3",add(p,(2.51,1.261,0)),.57*i,2.43,1)
    for k in range(12):
        x=8.89+5.017*k
        p=(x,-7.359,-52.83+1.07*sin(k*.87))
        w.put("rock%d"%(k%4),p,k*.79,(3.87,3.276+R.random()*1.36,4.11),3)
    # 可回望的高埠灯阁与引水槽，三层真实屋檐逐级收分。
    from quay36_masters import roof
    m=w.mesh((-15,12,-67),"far")
    for x,y,z in [(-16,4.91,-68),(38,5.8,-79)]:
        m.lathe((x,-8,z),[(0,8.5),(y+7,7.4),(y+8,6.8)],18,11)
        for j in range(3):
            size=10-j*1.786
            h=y+j*4.33
            m.slab((x,h+.41,z),(size,.821,size),4,.076)
            for s in (-1,1):
                for r in (-1,1):
                    q=(x+s*size*.378,h+.689,z+r*size*.378)
                    m.rod(q,move(q,U,3.862),.177,7,10)
                    lamp=move(move(q,U,1.524),Z,r*.627)
                    w.put("lantern",lamp,pi/2,1.256,2)
                    peg=move(lamp,U,1.174*1.256)
                    m.timber(move(q,U,3.041),move(move(peg,U,.041),Z,.082*r),.093,.092,8)
                    m.rod(move(peg,U,-.021),move(peg,U,.089),.027,11,8)
                    w.light_points.append(roundp(move(lamp,U,.589*1.256)))
            m.slab((x,h+2.13,z),(size*.58,3.333,size*.58),7,.061)
            for k in [-1,0,1]:
                m.slab((x+k*size*.189,h+2.358,z+size*.297),(size*.147,1.875,.073),14,.036)
            r=Mesh36(False)
            roof(r,size*1.129,size*1.128,0,2.067)
            m.bake(r,(x,h+4.013,z))
    for j in range(9):
        q=(-17.71,14.473,-62.67+j*1.52)
        m.slab(q,(1.535,.313,1.529),0,.021)
        for s in [-1,1]:m.slab(add(q,(s*.695,.394,0)),(.149,.526,1.53),1,.024)
        if j%3==0:
            for s in [-1,1]:m.timber(add(q,(s*.576,-18.44,0)),add(q,(s*.576,0,0)),.336,.358,7)
    for i in range(6):
        p=(-17.42+i*.09,14.644,-49.863)
        m=w.mesh(p,"flow")
        m.face([p,move(p,X,.082),add(p,(.142,-1.5,.39)),add(p,(.043,-1.5,.4))],23,.622,Z)

def shoulders(w):
    # 从入口楼梯向两侧展开扇翼。外沿低位置水槽和缝草，内沿承接护肩。
    for s in [-1,1]:
        for j in range(20):
            h=-.16*j
            def f(t,u):
                v=t/20.
                return (s*(3.884+u*(4.423+.326*sin(pi*v))),h,-8-.55*t+u*u*(.62+1.411*v))
            for k in range(5):
                a,b=k/5,(k+1)/5
                q=[f(j,a),f(j+1,a),f(j+1,b),f(j,b)]
                m=w.mesh(q[0])
                m.face(q,[1,0,4,0,5][(j+k)%5],.781+.108*R.random(),U,seed=R.random())
                m.face([q[1],q[2],move(q[2],U,-.165),move(q[1],U,-.165)],0,.744,mul(Z,-1))
                m.timber(move(q[1],U,-.018),move(q[2],U,-.018),.032,.051,1)
                if j%3==k and not j%2:w.put("grass1",q[1],j*.57,.79,0)
                if k==4:
                    m.face([q[2],q[3],move(q[3],U,-3.255),move(q[2],U,-3.255)],1,.632,mul(X,s))
                    if j%5==0:w.put("bridge_04",q[2],pi/2,.768,1)
        for j in range(10):
            p=(s*(9.83+.141*sin(j*1.73)),-4.734,6.414-1.268*j)
            if s<0 or j<3 or j>7:
                w.put("rock%d"%(j%4),p,j*2.4,(1.68,2.184,2.33),2)
                w.put("grass2",move(p,U,4.614),.79*j,1.684,1)
    # 背巷檐下的真实砖墙、砖墁与沿路树池。
    for j in range(3):
        x=10+6*j
        p=(x,-2.82,-30.93)
        w.put(["store","kitchen","teahouse"][j],p,0,.823,2)
        w.box((x,-1.103,-28.134),(5.67,4.271,.372),0,"巷北檐墙",True)
        m=w.mesh(p)
        m.slab((x,-3.4045,-30.923),(6.042,1.169,6.351),0,.031)
        m.slab((x,-2.309,-27.436),(6,1.769,.765),4,.023)
        for k in range(8):
            m.slab((x-2.624+k*.75,-2.942,-27.054),(.735,.499,.232),[1,0,5][k%3],.019,rough=.005,chips=k==6)
        w.put("lantern",(x,-.85,-27.433),0,.872,1)
        m.timber((x,.276,-28.336),(x,.276,-27.332),.089,.091,7)
        m.timber((x,-.261,-28.111),(x,.275,-27.557),.064,.081,8)
        m.rod((x,.162,-27.433),(x,.278,-27.433),.019,11,8)
        w.light_points.append((x,-.85+.589*.872,-27.433))
    # 廊下、回水湾和回巷沿路保留成片连续石岸，避免模块呈悬浮路片。
    for key,hw in [("gallery",3.6),("tow_bend",3.07),("under",2.794),("homeward",3.93)]:
        spine=w.paths[key]
        for j in range(1,len(spine.points)):
            a=spine.points[j-1];b=spine.points[j]
            sa=spine.frame(spine.arc[j-1])[2];sb=spine.frame(spine.arc[j])[2]
            for s in [-1,1]:
                left=move(move(a,sa,s*(hw-.335)),U,-.336)
                right=move(move(b,sb,s*(hw-.335)),U,-.336)
                m=w.mesh(a)
                m.face([left,right,move(right,U,-10.381),move(left,U,-10.381)],18,.527,mul(sa,s))
                q=[move(move(a,sa,s*(hw-.697)),U,-.182),move(move(b,sb,s*(hw-.697)),U,-.182),right,left]
                m.face(q,26,.713,U)
    for k in range(11):
        p,d,s,g=w.paths["homeward"].frame(1.316+k*7.147)
        for sign in [-1,1]:
            if k in [7,8] and sign>0:continue
            q=move(p,s,sign*(5.815+R.random()*.67))
            w.put("rock%d"%(k%4),move(q,U,-5.453),phi(s),(2.23,2.64,3.77),2)
            for j in range(3):
                w.put("grass%d"%(j%3),move(move(p,s,3.183*sign),d,j*.273),R.random()*TAU,1.16,1)
        if k in [2,3,4]:
            q=move(p,s,-7.778)
            w.put("store" if k%2 else "teahouse",q,phi(s),.911,2)
            w.mesh(q).slab(move(q,U,-1.9125),(6.871,3.825,7.213),1,.041,phi(s))
    # 屋身基座接到下层砌墙，室内地板保持独立。
    for room in w.rooms:
        p=room["q"]
        m=w.mesh(p)
        base=-7.6
        top=p[1]-.119
        m.slab((p[0],(base+top)*.5,p[2]),(6.995,top-base,6.995),0,.043)
        for k in (-1,1):
            for j in range(9):
                q=add(p,yaw((k*3.494,-.296,j*.758-3.04),room["angle"]))
                m.slab(q,(.226,.523,.747),1 if j%2 else 4,.017,room["angle"],rough=.002)
    # 洞底沉沙。投影只及城心，绝不作为行走面。
    for x0 in range(-75,140,23):
        for z0 in range(-91,71,23):
            c=(x0,-6.914+.611*sin(x0*.128)*cos(z0*.256),z0)
            m=w.mesh(c,"far")
            edges=cardinal(x0,z0,-7.592,23,23)
            for j in range(4):m.face([c,edges[j],edges[(j+1)%4]],26,.641,U)
    for uid,prop,where in [
        ("under","jar1",(79.116,-3.2,-42.7)),("garden","bundle4",(98.662,0,27.141)),
        ("take","jar0",(4.56,-3.199,-28.5)),("lamp","bundle5",(55.771,3.2,-20.056))
    ]:
        w.put(prop,where,0,1,1)
    # 归灯悬在原灯柱副臂，按提梁挂点连接，留饭后才点亮。
    tip=add(w.special["home_meal"],(-.347,1.46+1.174*.806,-.70))
    m=w.mesh(tip)
    m.timber((-8.665,2.872,1.055),move(tip,U,.104),.058,.073,7)
    m.cord([move(tip,U,.128),move(tip,U,.027),move(tip,X,.009),move(move(tip,U,.029),X,.035)],.0095,11)

def make_district():
    R.seed(362419)
    w=Place36()
    oldstreet(w)
    outside(w)
    water_skin(w)
    cliffs(w)
    shoulders(w)
    finish_valleys(w)
    return w
if __name__=="__main__":
    w=make_district()
    w.build()
