"""构造实地与演示共用、可复算的几何。高程保留海拔，区域外部从不参与计算。"""
import sys
sys.modules["layout"]=__import__("31_layout")
sys.modules["houses"]=__import__("31_houses")
from layout import P,PLAZAS,GATES,PROFILE,ROUTES,ROPES,plan
from houses import *

rng=Random(316018)
world=plan()
world.update(instances=[],solids=[],arches={},checkpoints=[],action_paths=[],hull_groups=[],
             volumes=[],banks=[],sources=[])
meshes=build()
buffers={"floor":array('f'),"rock":array('f')}
world["masters"]=list(meshes.keys())
def place(key,p=O,ang=0,scale=1,lod=0,role=""):
    assert key in meshes, key
    world["instances"].append([key,p,ang,scale,lod,role])

def obj(key,shader="surface",lod=0,role="",pivot=O):
    if key not in meshes:
        new(key,shader)
        place(key,pivot,0,1,lod,role)
    return meshes[key]

def triangle(key,a,b,c):
    v=cross(sub(b,a),sub(c,a))
    if dot(v,v)<1e-15: return
    if key=="floor":
        if abs(v[1])<1e-7: return
        if v[1]>0: b,c=c,b
    buffers[key].extend((*a,*b,*c))

def face_collider(key,pts):
    for i in range(1,len(pts)-1):
        triangle(key,pts[0],pts[i],pts[i+1])

def ground(m,pts,c,k=SLATE,ref=UP):
    m.face(pts,c,k,ref)
    face_collider("floor",pts)

def solid(name,p,extent,ang=0):
    """包络用实际全尺寸。建筑门洞逐段设壳，绝不用堵口的整栋包围盒。"""
    assert min(extent)>0
    world["solids"].append([name,p,extent,ang])
    sides=[add(p,yaw((x*extent[0]/2,-extent[1]/2,z*extent[2]/2),ang))
           for x,z in ((-1,-1),(1,-1),(1,1),(-1,1))]
    top=[shift(q,0,extent[1]) for q in sides]
    for j in range(4): face_collider("rock",[sides[j-1],sides[j],top[j],top[j-1]])
    face_collider("rock",top)
    face_collider("rock",sides)

def make_plaza(label,p,r,seed=1,depth=9):
    m=obj("阶坪·"+label)
    rot=seed*.741
    rings=[]
    count=25
    for y,shrink,rough in [(0,1,.022),(-.19,1.01,.032),(-.32,.99,.028),
                            (-.7,1.016,.062),(-1.36,.96,.069),(-2.9,.9,.072),(-depth,.69,.13)]:
        ring=[]
        for j in range(count):
            t=tau*j/count
            ratio=shrink+rough*(.78*sin(t*3+rot)+.47*sin(t*7-rot))
            ring.append(add(p,pol(t,r*ratio,y*(1+.04*sin(t*5+seed)))))
        rings.append(ring)
    # 地坪两圈石沿有细色差，顶面仍完全平坦。
    for j,q in enumerate(rings[0]):
        b=rings[0][(j+1)%count]
        a1=lerp(p,q,.843)
        b1=lerp(p,b,.843)
        a2=lerp(p,q,.875)
        b2=lerp(p,b,.875)
        ground(m,[p,a1,b1],palette("81948a",.986+.027*rng.random()),WET)
        ground(m,[a1,a2,b2,b1],"b9bc9c" if j%4 else "849982",TRAV)
        ground(m,[a2,q,b,b2],palette("79918d",rng.uniform(.87,1.04)),WET)
    for j,(a,b) in enumerate(zip(rings,rings[1:])):
        strip(m,a,b,["a1b09b","d3c89f","789e95","5d8080","3b6265","294552"][j],
              TRAV if j<4 else SLATE,p,True)
        for i in range(count):
            face_collider("rock",[a[i-1],a[i],b[i],b[i-1]])

def route_sections(r):
    pts=r['points']
    lens=[0]
    for a,b in zip(pts,pts[1:]):
        lens.append(lens[-1]+dist(a,b))
    total=lens[-1]
    start=PLAZAS.get(r["start"],0)
    end=PLAZAS.get(r["end"],0)
    # 只有中心地台以外才起坡。末端保持纵坡变为零。
    foot0=start+1.36 if start else 0.
    foot1=total-(end+1.36 if end else 0.)
    stations=([start-.39] if start else [])+[foot0]+[d for d in lens[1:-1] if foot0+.58<d<foot1-.58]+[foot1]+([total-end+.39] if end else [])
    if start and end and total<start+end+1: return []
    def sample(t):
        for j,(a,b) in enumerate(zip(lens,lens[1:])):
            if b>=t-1e-6:
                return lerp(pts[j],pts[j+1],(t-a)/(b-a))
        return pts[-1]
    section=[]
    for j,t in enumerate(stations):
        local=min(1,max(0,(t-foot0)/(foot1-foot0)))
        p=sample(t)
        # 对长谷保持原断面，最后四十米自然归平；短层间按净长均匀升降。
        if r['name']=="荫下折阶":
            local=min(1,max(0,t-18)/(foot1-18))
        y=lerp(pts[0],pts[-1],local)[1] if r["kind"]!="gorge" else sample(total*local)[1]
        if j==0: y=pts[0][1]
        if j==len(stations)-1: y=pts[-1][1]
        section.append((p[0],y,p[2]))
    # 将实走轨迹写回，不使用规划值替代完工高程。
    r["points"]=([pts[0]] if start else [])+section+([pts[-1]] if end else [])
    result=[]
    for i,p in enumerate(section):
        line=unit(sub(section[min(i+1,len(section)-1)],section[max(0,i-1)]))
        side=unit(cross(line,UP))
        width=r['width']*.5
        if 0<i<len(section)-1: width*=1+.043*sin(i*.8)+.054*sin(i*.24)
        if (r['start'] in ("东迎","北迎") and i==0) or (r['end'] in ("东迎","北迎") and i==len(section)-1):
            width=6
        result.append([p,side,width])
    return result

def seam(name):
    g=GATES[name]
    m=obj("窟口·"+name)
    p=P[name]
    arch=[]
    for d in (16,10,0):
        o=add(p,mul(g["facing"],-d))
        a=[shift(add(o,mul(g["axis"],off)),0,h) for off,h in PROFILE]
        row=[add(o,mul(g["axis"],x)) for x in (-6,-3,0,3,6)]
        arch.append(dict(d=d,arch=a,deck=row,normal=UP,material="deep_slate_01"))
        if len(arch)>1:
            old=arch[-2]
            for j in range(4):
                ground(m,[old["deck"][j],old["deck"][j+1],row[j+1],row[j]],"687f81",SLATE)
            for j in range(6):
                q=[old["arch"][j],old["arch"][j+1],a[j+1],a[j]]
                m.face(q,["496067","526569","4d5d61","465461","445b65","496067"][j],SLATE,shift(sub(o,a[j]),0,2))
                face_collider("rock",q)
    world["arches"][name]=arch
    # 两侧警示短柱放在接应断面以里，绝不侵入冻结的 12 m。
    for n in (-1,1):
        place("引路灯",add(add(p,mul(g["facing"],-18)),mul(g["axis"],n*4.82)),pi if n>0 else 0)
    bar=obj("止步索·"+name,role="gate/"+name)
    a=add(add(p,mul(g["facing"],-9.5)),mul(g["axis"],-5.98))
    b=add(a,mul(g["axis"],11.96))
    for y in (.81,1.46):
        pipe(bar,curve(shift(a,0,y),shift(b,0,y),.29,28),.053,REED,CORD,8)
    for j in range(11):
        k=(j+1)/12
        bottom=shift(lerp(a,b,k),0,1.46-1.16*k*(1-k))
        off=mul(g["axis"],.175)
        bar.face([sub(bottom,off),add(bottom,off),shift(add(bottom,off),0,-.5),
                 shift(bottom,0,-.68),shift(sub(bottom,off),0,-.5)],BRICK if j%2 else GOLD,CLOTH)

def old_bridge():
    m=obj("担露桥·双拱")
    detail=obj("担露桥·缝钉",lod=1)
    # 从南往北。桥下听板径的轴线 Z=-24 m，拱腹向两边让出净空。
    z0=-8.78
    z1=-46.59
    y=-228
    n=98
    step=(z1-z0)/n
    for j in range(n):
        z=z0+(j+.5)*step
        repair=j in (4,5,17,45,46,47,69,78,82,83)
        col=rng.choice(["7b5343","93624a","6f5143","916c54"]) if not repair else "d89454"
        # 拼板过缝处可见下层整梁，顶面碰撞连续。
        width=5.92+rng.uniform(-.053,.061)
        board(m,(rng.uniform(-.035,.035),y-.105,z),(width,.21,-step-.011),col,WOOD,.134)
        slot=[(-2.9,y,z-step/2),(2.9,y,z-step/2),(2.9,y,z+step/2),(-2.9,y,z+step/2)]
        face_collider("floor",slot)
        m.face([shift(q,0,-.054) for q in slot],"452d27",WOOD,UP)
        for x in (-2.26,2.26):
            rod(detail,(x,y-.022,z),(x,y+.014,z),.038,GOLD if repair else IRON,BRONZE,7)
        if repair:
            for s in (-1,1):
                board(detail,(s*2.045,y+.006,z),(.58,.012,.075),IRON,BRONZE,.08)
        elif j%4==1:
            x=rng.choice([-1,1])*rng.uniform(1.31,2.2)
            detail.face([(x,y+.002,z+.14),(x+.24,y+.002,z+.094),
                         (x+.631,y+.002,z-.056),(x+.12,y+.002,z+.06)],"4e4540",WET,UP)
    for s in (-1,1):
        x=s*2.61
        timber(m,(x,y-.36,z0+.4),(x,y-.36,z1-.4),.46,.439,"5d3d34")
        for i in range(14):
            z=z0+(z1-z0)*i/13
            a=(x,y,z)
            post(m,a,1.377,.115)
            tie(detail,shift(a,0,1.049),.124,.018,4,UP,BRICK if i%3==0 else REED)
            if i:
                for level in (.55,1.063):
                    pipe(m,curve(shift(old,0,level),shift(a,0,level),.108,8),.036,REED,CORD,7)
                solid("桥索",lerp(shift(a,0,.537),shift(old,0,.537),.5),(.213,1.106,dist(a,old)))
            old=a
        # 砌拱各楔块真实留出下穿隧道。
        for j in range(34):
            def arch(t):
                return (x,-228.89-6.1*(2*t-1)**2,z0+t*(z1-z0))
            a=arch(j/34)
            b=arch((j+1)/34)
            timber(m,a,b,.754,.966,palette("566e6d",rng.uniform(.8,1.19)),WET,.087,UP)
            if not j%2:
                rod(m,a,(x,y-.229,a[2]),.137,PINE,WOOD,7)
        for z in (z0,z1):
            lathe(m,(x,y-15,z),[(0,1.381),(7,1.24),(9,1.31),(10,.93),(13,.744),(14.66,1.176)],
                  "516b6d",WET,12,{3:("94a596",TRAV)})
            solid("石墩",(x,y-7.67,z),(1.863,14.67,1.913))
    for x in (-1.69,0,1.69):
        timber(m,(x,y-.349,z0),(x,y-.349,z1),.39,.32,PINE)
    for j in range(9):
        z=z0+(z1-z0)*(j+.483)/9
        board(m,(0,y-.738,z),(6.114,.317,.323),PINE)
    # 桥面下侧的可触面，厚度取实际纵向大梁，不吞并桥下低层。
    face_collider("rock",[(-2.87,y-.525,z0),(2.87,y-.525,z0),(2.87,y-.525,z1),(-2.87,y-.525,z1)])

def gorge_profile(o,side,w,t,phase,end=False):
    if end:
        return [shift(add(o,mul(side,dx)),0,h) for dx,h in PROFILE]
    width=w+1.9+1.92*sin(t*.28+phase)+.57*sin(t*.62)
    height=min(-99-o[1],14.3+6.8*sin(t*.207+phase)+1.23*sin(t*.51))
    return [shift(add(o,mul(side,dx)),0,h) for dx,h in
          ((-w,0),(-width-1.82,height*.53),(-width*.72,height*.875),
           (.22*w*sin(t*.216),height),(width*.73,height*.86),(width+1.2,height*.56),(w,0))]

def causeway(r,index):
    if r['kind']=='bridge': old_bridge(); return
    if r['kind']=='seam': seam(r['end']); return
    data=route_sections(r)
    slot=r["name"]
    grotto=r['kind']=="gorge"
    bridge=r['kind']=="sill"
    sides=((-1,-.86,-.776,.776,.86,1) if not bridge else (-1,-.94,-.84,.84,.94,1))
    old_profile=None
    bands=([.0,.16,.34,1.24,1.66,3.8,5.51,8.71,17.8] if not bridge else [.0,.143,.49,.872,1.105])
    tint=["849a8e","cad0a5","547775","537978","45676c","54746d","3d5861","324652"]
    for i,(p,side,w) in enumerate(data):
        if i==0 or (i-1)%21==0: m=obj("岩脊·"+slot+"·"+str(i//21))
        row=[add(p,mul(side,q*w)) for q in sides]
        if i:
            for j in range(len(sides)-1):
                shade=[("74938b",WET),("d7c492",TRAV),
                       ("7f958f" if not bridge else "887f6b",SLATE),
                       ("bdc7ac",TRAV),("678580",WET)][j]
                ground(m,[last[j],last[j+1],row[j+1],row[j]],palette(shade[0],rng.uniform(.945,1.055)),shade[1])
        last=row
        # 岸坡由薄方解层过渡到崖基。桥段只到梁腹。
        skirt=[]
        for s in (-1,1):
            skirt.append([shift(add(p,mul(side,s*w*(1+.04*sin(j*1.44)-
               (.019*j if bridge else .007*j)+(.075*sin(i*.42+j*.83+index) if j>2 else 0)))),0,
               -h*(1+.104*sin(index*3.17+i*.852+j*.409))) for j,h in enumerate(bands)])
        if i:
            for k in (0,1):
                for j in range(len(bands)-1):
                    quad=[previous[k][j],previous[k][j+1],skirt[k][j+1],skirt[k][j]]
                    m.face(quad,palette(tint[j],rng.uniform(.84,1.05)),TRAV if j<4 else SLATE,mul(side,2*k-1))
                    if j<4 or bridge: face_collider("rock",quad)
            if bridge:
                q=[previous[0][-1],previous[1][-1],skirt[1][-1],skirt[0][-1]]
                m.face(q,"324c50",WET,(0,-1,0))
                face_collider("rock",q)
        previous=skirt
        if grotto:
            profile=gorge_profile(p,side,w,i,index,i==len(data)-1 and r['end'] in ("东迎","北迎"))
            # 各汇流点先敞开；西北喀斯特洞间留朝外的水窗。
            if old_profile and i>2 and (i<len(data)-2 or r['end'] in ("东迎","北迎")):
                for j in range(6):
                    if j in (0,5) and 8<(i+index*2)%27<14 and i<len(data)-5: continue
                    q=[old_profile[j],old_profile[j+1],profile[j+1],profile[j]]
                    c=["426269","496869","435e61","456063","4e6f6b","39535a"][j]
                    m.face(q,palette(c,rng.uniform(.9,1.24)),SLATE,sub(shift(p,0,2.1),q[-1]))
                    face_collider("rock",q)
                if i%5==3:
                    top=profile[2 if i%2 else 4]
                    rod(m,top,shift(top,.41,-rng.uniform(1.405,3.237),.079),.546,"83a6a0",TRAV,7,.038)
            old_profile=profile
        if 1<i<len(data)-2:
            s=1 if (index+i//4)%2 else -1
            edge=add(p,mul(side,s*(w-.491)))
            if i%(4 if not grotto else 3)==1:
                place("引路灯",edge,atan2(s*side[2],-s*side[0]),.795 if not grotto else 1.13,2)
                if i%8==1: world["checkpoints"].append([slot,p,edge])
            elif i%3==0:
                item=("蕨尾","水烛","石耳")[(i//3+index)%3]
                place(item,edge,rng.random()*tau,rng.uniform(.68,1.37),1)
            if i%4==0 and not bridge:
                t=add(p,mul(side,-s*(w-.416)))
                lathe(m,t,[(0,.21),(.17,.26),(.39,.179),(.496,.1)],"99ad99",TRAV,6,{1:(JADE,WET)})
            if bridge and i%4==1:
                for k in (0,1):
                    a=lerp(p,row[k*5],.74)
                    lathe(m,shift(a,0,-11.4),[(0,.827),(6,.62),(9.6,.568),(10.58,.913)],
                          "507976",WET,8)

def sites():
    for j,(name,r) in enumerate(PLAZAS.items()):
        make_plaza(name,P[name],r,j,5.47 if name in ("桥头","桥尾") else 13.61)
    for j,r in enumerate(ROUTES): causeway(r,j)
    for j,h in enumerate(world['huts']):
        a=radians(h["angle"])
        p=h["p"]
        n=h["label"]
        def local(x,y,z): return add(p,yaw((x,y,z),a))
        # 豆坊直接坐落在顶泉台，其余各有自己的前廊和落脚面。
        if h["node"]!="泉房":
            make_plaza(n,p,5.85,j+27)
            start=P[h["node"]] if h["node"]!="桥头" else (-15,-228,0)
            front=local(0,0,4.804)
            side=unit(cross(sub(front,start),UP))
            left=mul(side,2.18)
            m=obj("门廊·"+n)
            landing=lerp(start,front,.14 if h["node"]=="桥头" else .42)
            q=[sub(landing,left),add(landing,left),add(front,left),sub(front,left)]
            ground(m,q,"9a9277",TRAV)
            for k in (1,3):
                a1=q[k]
                a2=q[(k+1)%4]
                timber(m,shift(a1,0,-.274),shift(a2,0,-.274),.292,.548,"734c3f",WOOD,.17,UP)
                m.face([a1,a2,shift(a2,0,-.43),shift(a1,0,-.43)],"83775e",WOOD)
            m.face([shift(t,0,-.216) for t in q],"5d463b",WOOD,(0,-1,0))
            h["path"]=[start,front,local(0,0,2.3),local(0,0,.34)]
        else: h["path"]=[P["天井"],local(0,0,5.33),local(0,0,2.3),local(0,0,.34)]
        place(n,p,a)
        h["action"]=local(0,0,.5)
        for s in (-1,1):
            solid(n+"·侧",local(s*3.4,1.695,0),(.317,3.39,6.361),a)
            solid(n+"·门",local(s*2.58,1.687,3.05),(1.966,3.374,.313),a)
            solid(n+"·瓮",local(s*2.6,.452,-2.34),(.887,.904,.898),a)
        solid(n+"·背",local(0,1.689,-3.05),(6.829,3.378,.291),a)
        solid(n+"·梁",local(0,3.522,0),(8.413,.643,7.907),a)
        solid(n+"·额",local(0,2.95,3.215),(3.317,.594,.247),a)
        equip="双人案" if j==0 else h["prop"]
        q=local(0,.039,-1.472)
        place(equip,q,a)
        width,height,depth=[(2.18,.83,1.13),(1.98,1.68,1.98),(2.04,2.56,2.03),
                            (2.33,2.29,1.16),(2.19,2.72,1.43),(2.34,1.636,1.904)][j]
        solid(n+"·"+equip,shift(q,0,height*.5),(width,height,depth),a)
        if j==0: place("双碗豆花",q,a,1,0,"shared")
        if j==5:
            place("点卤盏",local(.242,1.146,-1.509),a,.749,0,"curd")
            h["steam"]=local(.242,1.51,-1.509)
    for r in world["rests"]:
        a=rng.uniform(-.386,.386)
        place("歇脚凳",r["p"],a)
        solid(r["label"],shift(r["p"],0,.265),(2.24,.53,.638),a)
        r["action"]=add(r["p"],yaw((0,0,-.956 if r["p"][2]>P[r["node"]][2] else .956),a))
    for j,entry in enumerate(world["stories"]):
        place(entry["label"],entry["p"],0,1,0,"story/"+str(j))
        if j not in (0,5):
            model=meshes[entry["label"]]
            size=[max(model.v[k::3])-min(model.v[k::3]) for k in range(3)]
            center=[(max(model.v[k::3])+min(model.v[k::3]))*.5 for k in range(3)]
            solid(entry["label"],add(entry["p"],center),size)
    for x,z in ((-3.43,-6.06),(4.47,-5.19),(-3.32,-45.92),(3.334,-46.92)):
        place("引路灯",(x,-228,z),0 if x<0 else pi,1.12)

def rigging():
    # 每一道绳只在实际挂起后出现。手环、木桩和石楔一直留在岩面上。
    for i,(name,lo,hi) in enumerate(ROPES):
        a=shift(P[lo],0,0,-3.5)
        b=shift(P[hi],0,0,PLAZAS[hi]-.93)
        place("岩锚",a,pi)
        place("岩锚",b)
        for end in (a,b):
            for s in (-1,1):
                solid(name+"·足",shift(end,s*.98,1.36),(.364,2.72,.364))
        rock=obj("狭岩·"+name)
        line=obj("攀索·"+name,role="rope/"+str(i))
        cable=[]
        wall=[]
        # 先拉出近垂直岩肋。绳首比平台稍外凸，翻过岩沿后再收脚。
        for j in range(21):
            t=j/20
            y=a[1]+(b[1]-a[1])*t
            z=lerp(a,b,t)[2]+1.23*t+1.25*sin(pi*t)
            mid=(a[0],y,z)
            row=[]
            for k in range(-3,4):
                h=-1.14-.398*abs(k)+.112*sin(j*1.14+k*.669)
                row.append(shift(mid,k*(1.937+.38*cos(j*.568)),0,h))
            wall.append(row)
            if j:
                for k in range(6):
                    q=[last[k],last[k+1],row[k+1],row[k]]
                    rock.face(q,palette(["547577","62857d","688580"][i],rng.uniform(.72,1.124)),WET,Z)
                    face_collider("rock",q)
                    if (j+k+i)%4==0:
                        a1=lerp(last[k],row[k],.7)
                        a2=lerp(last[k+1],row[k+1],.7)
                        timber(rock,a1,a2,.249,.172,"a0b295",TRAV)
            for s in (-1,1):
                if 0<j<20:
                    x=.7*s
                    q=shift(mid,x,0,-.99)
                    rod(rock,shift(q,0,0,-.597),shift(q,0,0,.32),.073,IRON,BRONZE,7)
                    torus(rock,shift(q,0,0,.35),.156,.041,GOLD,BRONZE,12,5,X)
            last=row
            cable.append(shift(mid,0,1.64,-.286))
        cable[0]=shift(a,0,2.279)
        cable[-1]=shift(b,0,2.279)
        for s in (-1,1):
            points=[shift(q,s*.408*(sin(pi*k/20)**.387)) for k,q in enumerate(cable)]
            pipe(line,points,.043,REED,CORD,7)
            for j in range(1,len(points)-1):
                rod(line,points[j],shift(wall[j][3],s*.7,0,.346),.022,BRICK,CORD,6)
        # 梯蹬间距 45 厘米；上端四蹬包红麻。
        for k in range(4,173):
            f=k/176*20
            c=lerp(cable[int(f)],cable[int(f)+1],f%1)
            w=.408*sin(pi*f/20)**.387
            rod(line,shift(c,-w-.068),shift(c,w+.068),.039,BRICK if k>168 or k%12==0 else "cca268",WOOD,6)
        entry=shift(a,0,0,1)
        exit=shift(b,0,0,-1.7)
        climb=[shift(q,0,-1.62,.382) for q in cable]
        climb[0]=a
        climb[-1]=shift(b,0,-1.49,1.575)
        climb[-2]=lerp(climb[-2],climb[-1],.187)
        world["action_paths"].append(dict(label=name,step=i,start=entry,end=exit,lo=lo,hi=hi,
                                          knots=climb,cable=cable,base=a,head=b))
    launch=shift(P["梭首"],0,0,5.71)
    arrive=shift(P["梭尾"],0,0,-6.37)
    place("岩锚",launch)
    place("岩锚",arrive,pi)
    for a in (launch,arrive):
        for s in (-1,1):
            solid("蚕梭架",shift(a,s*.98,1.36),(.364,2.72,.364))
    line=obj("天蚕飞渡")
    path=curve(shift(launch,0,2.33),shift(arrive,0,2.33),4.85,64)
    pipe(line,path,.064,INK,BRONZE,9)
    for j in range(3,len(path)-2,5):
        tie(line,path[j],.07,.017,4,unit(sub(path[j+1],path[j])),GOLD)
    # 梭车以轮槽为原点，随同索上行程。滑轮下方有可握横杆。
    car=obj("悬梭",role="car",pivot=path[0])
    for z in (-.207,.207):
        for x in (-.072,.072):
            torus(car,(x,.122+z*1.197,z),.117,.046,IRON,BRONZE,12,6,X)
            timber(car,(x,.12+z*1.197,z),(x,-.431,0),.084,.083,GOLD,BRONZE)
    rod(car,(-.36,-.443,0),(.36,-.443,0),.059,BRICK,WOOD,9)
    for x in (-.239,.239): tie(car,(x,-.443,0),.057,.013,6,X)
    world["zip"]=dict(start=shift(launch,0,0,-1.3),end=shift(arrive,0,0,1.3),
                      line=path,base=launch,head=arrive)
    # 桥边的悬挑支座及上、下装卸口。篮沿避开两层石台的外轮廓。
    hoist=(7.35,-228,-48.55)
    bottom=(7.35,-348,-48.55)
    winch=obj("挑泉绞架")
    wheel=shift(hoist,-2.657,1.42)
    for z in (-.967,.967):
        a=shift(hoist,-3.393,0,z)
        b=shift(hoist,.32,4.227,z)
        post(winch,a,4.414,.174)
        timber(winch,shift(a,0,4.167),b,.253,.271,"8c5137")
        timber(winch,shift(a,0,1.607),shift(b,-.631,0),.194,.176,PINE)
        tie(winch,shift(a,0,3.809),.18,.028,5,UP,REED)
        solid("绞架柱",shift(a,0,2.168),(.374,4.336,.374))
    for x in (0,-2.72):
        board_pos=shift(hoist,x,4.27)
        timber(winch,shift(board_pos,0,0,-1.23),shift(board_pos,0,0,1.23),.226,.263,BRICK)
    torus(winch,shift(hoist,0,4.091),.214,.046,IRON,BRONZE,20,6,Z)
    pipe(winch,[wheel,shift(wheel,0,2.569),shift(hoist,0,4.095)],.042,REED,CORD,8)
    for s in (-1,1):
        timber(winch,shift(wheel,-.462*s,-1.42,-.264),shift(wheel,-.462*s,0,0),.137,.144,PINE)
        timber(winch,shift(wheel,-.462*s,-1.42,.266),shift(wheel,-.462*s,0,0),.137,.144,PINE)
        a=shift(bottom,-3.09,0,1.17*s)
        post(winch,a,1.264)
    place("双槽辘轳",wheel,0,1,0,"wheel")
    place("提水篓",hoist,0,1,0,"basket")
    place("篓中泉",hoist,0,1,0,"filled")
    cable=obj("吊索",role="line",pivot=shift(hoist,0,4.11))
    rod(cable,(0,0,0),(0,-1,0),.046,REED,CORD,9)
    world["hoist"]=dict(high=hoist,low=bottom,start=shift(hoist,-4.49,0,-1.975),
                        end=shift(bottom,-4.49,0,-1.975))

def export():
    sites()
    rigging()
    __import__("31_cavern").sculpt(sys.modules[__name__])
    limits=[[1.e7]*3,[-1.e7]*3]
    import numpy as np
    total=0
    for key,p,a,s,_,role in world["instances"]:
        m=meshes[key]
        if not m.v: raise RuntimeError("空网格 "+key)
        points=np.frombuffer(m.v,dtype='<f').reshape((-1,3))
        l=points@np.array([[cos(a),0,-sin(a)],[0,1,0],[sin(a),0,cos(a)]])*s+p
        total+=len(m.indices)//3
        bmin=l.min(axis=0)
        bmax=l.max(axis=0)
        if (bmin<[-2048,-680,-2048]).any() or (bmax>[2048,-96.001,2047.999]).any():
            raise RuntimeError(str((key,bmin,bmax)))
        for i in range(3):
            limits[0][i]=float(min(limits[0][i],bmin[i]))
            limits[1][i]=float(max(limits[1][i],bmax[i]))
    path=ROOT/"_local"/"31_district.jdm"
    path.parent.mkdir(exist_ok=True)
    world['bounds']=limits
    write_binary(path,world,list(meshes.values()),buffers)
    report=dict(meshes=len(meshes),source_objects=len(world["masters"]),instances=len(world["instances"]),
                source_triangles=sum(len(m.indices)//3 for m in meshes.values()),placed_triangles=total,
                floor_triangles=len(buffers["floor"])//9,stone_triangles=len(buffers["rock"])//9,
                local_extremes=limits,grades={},fall_cross_sections=world["sources"])
    for r in ROUTES:
        segs=list(zip(r["points"],r["points"][1:]))
        rise=max(abs(a[1]-b[1])/dist(a,b) for a,b in segs)
        report["grades"][r['name']]=round(100*rise/sqrt(1-rise*rise),3)
    (ROOT/"proof"/"headless"/"31_construction.json").write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf8")
    print(json.dumps(report,ensure_ascii=False,indent=1))
    print("中间流",path.stat().st_size,"字节")

if __name__=="__main__": export()
