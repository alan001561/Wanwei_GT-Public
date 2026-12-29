"""地下东口、南口与内河侧径。只在半开边界内做接应，封口与邻区无运行依赖。"""
from quay36_place import *

GATES=[
    ("D36_37","东",(2048,-72,736),X,Z),
    ("D36_41","南",(480,-60,2048),Z,X),
]
PROFILE=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
SECTIONS=[-6,-3,0,3,6]

def gate(w,gid,label,c,d,rail):
    def p(t,u,h=0):return move(move(move(c,d,-t),rail,u),U,h)
    near=p(16,0)
    # 保留精确分段，正轴剖面点在实际网格与碰撞面中均为显式顶点。
    for back,front in [(16,10),(10,0)]:
        for a,b in zip(SECTIONS,SECTIONS[1:]):
            q=[p(back,a),p(back,b),p(front,b),p(front,a)]
            w.floor(q,0,"接应",True,6)
        for (u,h),(v,k) in zip(PROFILE,PROFILE[1:]):
            q=[p(back,u,h),p(back,v,k),p(front,v,k),p(front,u,h)]
            normal=norm(sub(p(back,0,2),q[0]))
            w.mesh(q[0],"arch").face(q,0,.771,normal,flag=3)
            w.wall(q)
    # 两侧封岩从本层底部连续接到顶界以下，避免在接应段上下留出横向露缝。
    low=-452-c[1]
    high=131.999-c[1]
    for s in (-1,1):
        m=w.mesh(c,"edge")
        for off,end in [(6,12),(12,25),(25,47)]:
            for bottom,top in [(low,7),(7,high)]:
                q=[p(0,off*s,bottom),p(0,off*s,top),p(0,end*s,top),p(0,end*s,bottom)]
                m.face(q,18,.76,mul(d,-1))
        w.lamp(p(20,5.1*s),phi(mul(rail,-s)),1.08)
    for (u,h),(v,k) in zip(PROFILE[1:5],PROFILE[2:6]):
        w.mesh(c,"edge").face([p(0,u,h),p(0,v,k),p(0,v,high),p(0,u,high)],18,.632,mul(d,-1))
    w.mesh(c,"edge").face([p(0,-6,low),p(0,6,low),p(0,6,0),p(0,-6,0)],0,.631,mul(d,-1))
    w.gates.append({"id":gid,"label":label,"center":c,"out":d,"along":rail,"profile":PROFILE,
                    "samples":[p(0,q) for q in SECTIONS],"material":"deep_slate_01","limit":p(10,0)})
    w.sources.append(["wind",p(14,0,1.94),label+"侧拱口"])
    w.dot(gid,p(11.23,0))
    w.note("marker_"+label,p(22,-3.2),label+"埠脚记","这段石面被磨成了平坡。挑担的人走到拱里，能稳稳放下满筐食物，再看一眼来路。")
    return near

def rim(w):
    # 旧边界为连续实体断崖，在已冻结两口处精确让出通口。
    for d,ox,oz,break_at in [(mul(X,-1),-2048,0,None),(mul(Z,-1),0,-2048,None),(X,2048,0,736),(Z,0,2048,480)]:
        along=Z if ox else X
        c=(ox,0,oz)
        spans=[(-2048,2048)] if break_at==None else [(-2048,break_at-47),(break_at+47,2048)]
        for a,b in spans:
            n=max(1,ceil((b-a)/69))
            old=[]
            for j in range(n+1):
                t=a+(b-a)*j/n
                p=move(c,along,t)
                inset=0 if j in (0,n) else R.uniform(.6,11.4)
                foot=[(-452,0),(-193,.28),(-111,.75),(-58,1),(-3,.65),(52,.31),(131.999,0)]
                loop=[move(move(p,U,y),d,-inset*s) for y,s in foot]
                if old:
                    for k in range(1,len(loop)):
                        q=[loop[k-1],old[k-1],old[k],loop[k]]
                        w.mesh(q[0],"edge").face(q,18 if k!=2 else 19,.57+.11*R.random(),mul(d,-1))
                old=loop

def nearby_scenery(w,uid,curve,section,mt,offset=0):
    # 取实际路心弧长定位。岩层收放取决于段落，不按地址网格分造孤岛。
    length_m=curve.total
    def w_at(t):
        return 3.68+min(1,t/48,(length_m-t)/54)*(.431*sin(t*.013+.335*offset)+.124*cos(t*.049))
    columns=[]
    banks=[]
    for j,p in enumerate(curve.points):
        t=curve.arc[j]
        p,d,s,grade=curve.frame(t)
        h=w_at(t)
        # 一侧层岩、一侧下泄的河道，向远处扩成挑空大洞。
        exposure=.5+.5*sin(t*.021+offset*.639)
        width=10.422+10*exposure
        vault=12.151+22.064*(.5+.5*sin(t*.009+offset*1.404))
        roofshift=R.uniform(-.437,.549)
        side=section
        def q(u,v):return move(move(p,s,side*u),U,v)
        lo=[(-width,-8.66),(-width*.826,-1.6),(-width*.92,3.1),(-width*1.062,vault*.309+roofshift),
            (-width*.734,vault*.804),(-width*.334,vault*.95+roofshift),(3.6,vault+.428),
            (8.525,vault*.714+roofshift),(8.15,vault*.484),(6.37,5.23+roofshift),(6.646,.68),(h+.192,-.412),(h,-1.69)]
        shape=[q(u,y) for u,y in lo]
        # 邻近街口只留上拱，侧墙在岔路前让出视野。
        river=[q(-h-.11,-1.215),q(-h-1.44,-1.537),q(-width,-1.537)]
        if columns:
            prev,old_r,old_t=columns[-1]
            if old_t>33 and t<length_m-33:
                for chain in ([old_r,river] if not banks else [river]):
                    banks.append([[round(q[0],5),round(q[2],5)] for q in (chain[0],chain[2])])
                for k in range(1,len(shape)):
                    vertices=[prev[k-1],prev[k],shape[k],shape[k-1]]
                    rock=w.mesh(av(vertices),"far")
                    mat=18 if k not in (2,8,10) else (19 if mt!=5 else 31)
                    tint=.53+R.uniform(.03,.259)
                    for f in [vertices[:3],[vertices[0],vertices[2],vertices[3]]]:
                        rock.face(f,mat,tint,norm(sub(move(p,U,1.4),av(f))),seed=t*.018)
                for u in (1,2):
                    quad=[old_r[u-1],old_r[u],river[u],river[u-1]]
                    w.mesh(av(quad),"river").face(quad,23,.885,U)
                for sg in [-1,1]:
                    a,b=curve.points[j-1],curve.points[j]
                    old_side=curve.frame(old_t)[2]
                    apron=[move(a,old_side,sg*w_at(old_t)),move(b,s,sg*h),move(move(b,s,sg*(h+.914)),U,-.213),move(move(a,old_side,sg*(w_at(old_t)+.914)),U,-.213)]
                    w.mesh(av(apron)).face(apron,26,.74,U)
            # 灯近处的肩石和水边植被在独立的小簇中切换。
        columns.append((shape,river,t))
    w.special.setdefault("rivers",[]).append(banks)
    t=9.3
    i=0
    while t<length_m-13:
        p,d,s,g=curve.frame(t)
        side=mul(s,section)
        near=move(p,side,w_at(t)-.468)
        if i%3==0:
            w.lamp(near,phi(mul(side,-1)),.955+.156*sin(i*.327))
        elif i%5==1:
            w.put("bollard",near,phi(d),.956,1)
        elif i%5==4:
            w.put("willow",move(p,side,w_at(t)-.157),phi(side)+.094,1.03+R.random()*.635,2)
        if i%12==4 and t>57 and t<length_m-64:
            boat=move(move(p,side,-w_at(t)-2.991),U,-1.955)
            post=move(move(move(p,side,-w_at(t)-.624),d,4.511),U,-.419+g*4.511)
            w.skiff(boat,phi(d),.94,post,True)
            w.sources.append(["river",roundp(move(move(p,side,-4.343),U,-.67)),"石湾"])
        if t>41 and t<length_m-42:
            q=move(move(p,side,8.465+R.uniform(0,2.615)),U,-2.8)
            w.put("rock%d"%R.randrange(4),q,phi(s),[R.uniform(1.67,2.91),R.uniform(2.25,5.261),R.uniform(2.16,3.452)],3)
            if i%4==0:
                w.put("rock2",move(move(p,side,-15.771),U,-6),phi(d),[4.37,7.85,7.106],3)
        for k in range(5):
            off=R.uniform(-4.991,4.324)
            a,u,ss,sl=curve.frame(t+off)
            lean=R.choice([-1,1])
            q=move(a,ss,lean*(w_at(t+off)-.194+R.uniform(-.062,.173)))
            w.put("grass%d"%(R.randrange(3) if lean==section else 3),q,phi(u)+R.random()*.65,R.uniform(.67,1.55),0)
            if k==0:
                w.put("kerb_%02d"%(1+(i+offset)%8),move(q,U,-.151),phi(u)+pi/2,1,1)
        t+=R.uniform(8.831,13.711);i+=1

def longroad(w,id,title,a,b,points,material,side,bias):
    pts=rounded(points,6.73,46.0)
    guide=Spine(pts)
    def half(t):
        return 3.68+min(1,t/48,(guide.total-t)/54)*(.431*sin(t*.013+.335*bias)+.124*cos(t*.049))
    widths=[half(t)*2 for t in guide.arc]
    if b.startswith("D36_"):
        for j,t in enumerate(guide.arc):
            widths[j]+=max(0,1-(guide.total-t)/31)*(12-2*half(t))
    w.ribbon(id,pts,widths,material,"岩街",1)
    w.link(title,a,b,"岩街",pts)
    nearby_scenery(w,id,guide,side,material,bias)
    return guide

def outside(w):
    east=gate(w,*GATES[0])
    south=gate(w,*GATES[1])
    rim(w)
    w.plaza("fork_e",1550,1570,382,402,-56,4,False)
    w.plaza("fork_s",262,282,1486,1506,-42,5,False)
    e=longroad(w,"eastern","烧窑长街","landing","fork_e",[
        (111,3.2,-24),(145,2.2,-24),(225,-.2,-65),(316,-4.8,-86),(431,-11.6,-62),
        (590,-12.2,11),(712,-15.7,17),(781,-24,99),(812,-28,181),(926,-31,227),(1093,-38.3,212),
        (1201,-43.1,272),(1259,-45.3,355),(1376,-53.4,421),(1484,-56,392),(1550,-56,392)
    ],4,1,2)
    e2=longroad(w,"e_end","回潮石洞","fork_e","D36_37",[
        (1570,-56,392),(1614,-56,392),(1748,-58.3,453),(1787,-61,548),(1841,-64,635),
        (1931,-69.3,674),(1971,-71.41,736),(2002,-72,736),east
    ],0,1,14)
    s=longroad(w,"southern","七汊纤路","pier","fork_s",[
        (80,0,29),(80,-.57,82),(27,-1.2,145),(-71,-3.1,212),(-118,-6.73,342),
        (-86,-8,461),(-102,-16.7,591),(-72,-22,668),(44,-25,733),(147,-29,763),
        (187,-30.2,883),(150,-34,1018),(193,-37.3,1132),(311,-40.7,1281),(272,-42,1419),(272,-42,1486)
    ],5,-1,6)
    s2=longroad(w,"s_end","留火坂","fork_s","D36_41",[
        (272,-42,1506),(272,-42.7,1544),(332,-47.3,1597),(336,-49.1,1688),(305,-52.3,1771),
        (363,-56.1,1866),(464,-59.1,1935),(480,-60,1987),south
    ],2,-1,18)
    c=longroad(w,"estuary","垂泉栈道","fork_e","fork_s",[
        (1560,-56,402),(1560,-56,467),(1505,-55.3,551),(1516,-52,723),(1422,-46.5,808),
        (1296,-41,879),(1234,-39,989),(1091,-33,1033),(993,-26.7,1137),(892,-29.1,1251),
        (769,-32.4,1290),(694,-34.6,1410),(637,-38.9,1553),(534,-43.2,1593),(394,-42.8,1496),(282,-42,1496)
    ],1,1,22)
    for h,x,z in [(-56,1560,392),(-42,272,1496)]:
        for i in [-1,1]:
            for j in [-1,1]:
                w.lamp((x+7*i,h,z+7*j),atan2(-i,-j),1.08)
                w.put("jar0",(x+6.14*i,h,z+7.31*j),0,1.163,1)
    for key,curve,part,tag,desc,prop in [
        ("kiln_rim",e,.286,"倒扣的窑口","烧歪的那批石砖垫进了路肩。摸摸火色最深的地方，还能摸出师傅的指印。","jar0"),
        ("iron",e,.771,"销钉与旧梁","从水里捞上来的这截梁，原来撑着进埠的栈桥。铁色的水从此染亮这里的岩缝。","bundle1"),
        ("reed_cut",s,.462,"七汊分水","割去的芦花拿去絮棉垫，根留在岸边拦泥。来年开春，船工还会在同一处歇脚。","bundle2"),
        ("lamp_end",s2,.643,"灶火不熄","留火人把烧红的木炭埋在冷灰下面，捂一夜，早班船就能先喝一口热的。","jar2"),
        ("old_toll",c,.583,"撤下的木筹","通向两个洞口的这条路曾按挑担数收筹。现在木筹只管报潮汛。","bundle5"),
        ("blue_ash",e2,.587,"冷窑雨釉","这三个釉罐的蓝色，出自潮湿的窑灰。装在最里面的盐，走过雨季仍是干的。","jar1")
    ]:
        p,d,side,slope=curve.frame(curve.total*part)
        w.note(key,move(p,side,.997),tag,desc)
        for k in (-1,0,1):
            q=move(move(move(p,side,2.773),d,k*.841),U,slope*k*.841)
            w.put(prop,q,phi(d)+k*.439,1-.14*abs(k),1)
