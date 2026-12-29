"""石坪、谷径与悬廊的交会剖面。坐标为相对入口的东、高、南三分量。"""
from rv27_mesh import *

SEAMS={
'W':('D26_27',(-2048,-60,-544),(-1,0,0)),
'E':('D27_28',(2048,-96,672),(1,0,0)),
'N':('D22_27',(416,-96,-2048),(0,0,-1)),
'S':('D27_32',(416,-24,2048),(0,0,1))}
PROFILE=((-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0))
# 路心、地势、相接平台半径
PADS={
'A':((0,0,0),57,'迎香坪'),
'W1':((-573,-17,-155),31,'苔雨汊'),'W2':((-1218,-43,-484),27,'千层石埠'),
'E1':((624,-54,62),34,'铃泉湾'),'E2':((1350,-88,395),32,'晾霞台'),
'N1':((182,-36,-626),32,'根桥背'),'N2':((38,-83,-1275),28,'照叶潭'),
'S1':((-110,-34,706),36,'风籽垭'),'S2':((309,-9,1436),30,'白穗坡')}
# 弯点按地下水和根系走向逐段给出，4 个共用岔口连成环带
PATHS=[
('A','W1','濛苔道',[(-92,0,0),(-146,-3,-14),(-207,-9,-53),(-284,-12,-48),(-366,-10,-57),(-451,-11,-116),(-514,-14,-139)]),
('W1','W2','岩书湾',[(-667,-20,-165),(-745,-23,-235),(-852,-32,-248),(-964,-40,-309),(-1000,-43,-385),(-1094,-45,-455)]),
('W2','W','西望·片岩门',[(-1333,-45,-490),(-1412,-49,-551),(-1494,-52,-653),(-1583,-56,-672),(-1733,-51,-619),(-1854,-56,-553),(-1944,-60,-544)]),
('A','E1','听铃栈',[(93,0,0),(174,-7,-29),(246,-14,-41),(337,-19,-19),(434,-36,30),(522,-48,41)]),
('E1','E2','悬泉曲',[(701,-60,84),(785,-65,145),(859,-68,252),(943,-63,286),(1050,-72,251),(1179,-84,280),(1268,-87,359)]),
('E2','E','东望·露桥门',[(1445,-87,401),(1543,-90,478),(1588,-91,557),(1681,-98,613),(1788,-102,608),(1870,-96,662),(1944,-96,672)]),
('A','N1','垂须岭',[(0,0,-95),(21,-3,-148),(92,-8,-223),(93,-14,-307),(51,-17,-377),(65,-26,-461),(150,-37,-557)]),
('N1','N2','落星湾',[(196,-36,-708),(129,-47,-811),(65,-51,-906),(-34,-63,-992),(-63,-69,-1097),(-6,-79,-1194)]),
('N2','N','北望·镜根门',[(64,-86,-1352),(151,-94,-1409),(246,-95,-1471),(288,-101,-1563),(270,-97,-1689),(336,-91,-1816),(402,-93,-1872),(416,-96,-1946)]),
('A','S1','载风塬',[(0,0,94),(-16,-4,172),(-85,-11,267),(-149,-22,330),(-153,-32,435),(-91,-38,557),(-88,-36,626)]),
('S1','S2','向暖坡',[(-109,-36,786),(-35,-34,886),(94,-27,986),(134,-18,1094),(205,-9,1182),(298,-6,1278),(327,-5,1369)]),
('S2','S','南望·锦穗门',[(296,-10,1506),(327,-18,1595),(424,-23,1697),(466,-26,1828),(424,-24,1908),(416,-24,1956)]),
('W1','N1','滴水长湾',[(-581,-17,-238),(-548,-27,-346),(-473,-34,-443),(-388,-39,-584),(-254,-45,-663),(-132,-42,-688),(-21,-38,-636),(96,-36,-620)]),
('N1','E1','照叶渡',[(265,-38,-609),(382,-40,-585),(456,-45,-498),(493,-45,-366),(591,-48,-271),(639,-55,-193),(648,-59,-59)]),
('E1','S1','飞花回汀',[(606,-54,158),(549,-57,249),(525,-59,343),(457,-55,493),(332,-42,582),(206,-45,617),(81,-45,691),(-14,-39,704)]),
('S1','W1','雾茎坡',[(-204,-34,681),(-328,-33,600),(-358,-24,492),(-472,-21,365),(-532,-16,265),(-591,-21,123),(-617,-19,-2),(-592,-18,-83)])]
STONE_PATH=['698884','748883','618180','687c7e','6a8787','69787e','6a8987','668283','66827e','8f8870','908771','8e8671','68837e','6e8981','728579','748672']

def horiz(d):return unit((d[0],0,d[2]))
def left(d):return (-d[2],0,d[0])
def chord(key,toward,r=6.0):
    p,R,_=PADS[key]
    d=horiz(diff(toward,p))
    return mad(p,d,sqrt(R*R-r*r)),mul(left(d),r)
def make_route(i):
    a,b,name,controls=PATHS[i]
    start,v=chord(a,controls[0])
    if b in PADS:
        end,z=chord(b,controls[-1]);z=mul(z,-1)
    else:
        gate,c,d=SEAMS[b]
        end=mad(c,d,-34);z=mul(left(d),6)
    knots=[start]+controls+[end]
    dense=curve(knots,22)
    center=[start]
    for p in dense[1:-1]:
        if dist(p,center[-1])>=8.4 and dist(p,end)>6:center.append(p)
    center.append(end)
    rows=[]
    for j,p in enumerate(center):
        t=j/(len(center)-1)
        tangent=horiz(diff(center[min(j+1,len(center)-1)],center[max(0,j-1)]))
        width=6+(min(1,t*9,(1-t)*9))*(-.46+sin(t*12+i*3.68)*.98+.41*cos(t*34+i*2.11))
        n=mul(left(tangent),width)
        if j==0:n=v
        if j==len(center)-1:n=z
        if a=='A' and j<3: p=(p[0],0.,p[2])
        if j<2: p=(p[0],start[1],p[2])
        if j>=len(center)-2:p=(p[0],end[1],p[2])
        rows.append((p,n))
    if b in SEAMS:
        for inset in (24,16,10,5,0):rows.append((mad(c,d,-inset),z))
    return rows

def gallery():
    # 平直的悬柜段覆在北径上空。下层可横穿，上层经两侧展坡抵达
    knots=[(-37,0,-6,3.5),(-41,1.35,-14,3.3),(-43,3.55,-24,3.1),(-39,5.9,-34,3.4),(-30,8.08,-41,3.8),(-21,8.8,-43,4.0),(-13,8.8,-43,6.5),(-5,8.8,-43,6.5),(5,8.8,-43,6.5),(13,8.8,-43,6.5),(21,8.8,-43,4.0),(30,8.08,-41,3.8),(39,5.9,-34,3.4),(43,3.55,-24,3.1),(41,1.35,-14,3.3),(37,0,-6,3.5)]
    s=curve(knots,6);rows=[]
    for i,q in enumerate(s):
        p=(q[0],min(8.8,max(q[1],0)),q[2])
        if 30<=i<=60:p=(p[0],8.8,-43.)
        d=horiz(diff(s[min(len(s)-1,i+1)],s[max(0,i-1)]))
        rows.append((p,mul(left(d),min(6.5,q[3]))))
    return rows

def ground_band(mesh,rows,cc,kind,along=0.,seed=0):
    pairs=[]
    for i,(p,v) in enumerate(rows):
        if i>0:along+=dist(rows[i-1][0],p)
        d=unit(diff(rows[min(i+1,len(rows)-1)][0],rows[max(0,i-1)][0]))
        norm=unit(cross(v,d))
        if norm[1]<0:norm=mul(norm,-1)
        pair=[]
        # 片岩门前从 34 米处过渡到五个真实地坪顶点，接缝无需邻侧做插值补点。
        lanes=(-1,-.5,0,.5,1) if kind==SLATE and i>=len(rows)-6 else (-1,1)
        for k in lanes:
            point=mad(p,v,k)
            uv=(k*length(v),along) if kind==WOOD else (point[0],point[2])
            dye=1+.05*sin(i*.72+seed)+.035*cos(i*.4+k)
            pair.append(mesh.vert(point,norm,tint(cc,dye),uv,kind))
        pairs.append(pair)
    for a,b in zip(pairs,pairs[1:]):
        if len(a)==len(b):mesh.grid([a,b])
        else:
            assert (len(a),len(b))==(2,5)
            mesh.tri(a[0],a[1],b[2])
            for j in range(4):mesh.tri(a[0 if j<2 else 1],b[j+1],b[j])

def pad_outline(key,all_rows):
    center,radius,name=PADS[key];chords=[]
    for i,(a,b,n,_) in enumerate(PATHS):
        if key not in (a,b):continue
        p,v=all_rows[i][0 if a==key else -1]
        if key==b:v=mul(v,-1)
        v0,v1=diff(p,v),add(p,v);off=diff(p,center);a0=atan2(off[2],off[0])
        half=math.asin(length(v)/radius)
        chords.append((a0-half,a0+half,v0,v1))
    chords.sort()
    ring=[];sides=[]
    for k,ch in enumerate(chords):
        nxt=chords[(k+1)%len(chords)]
        end=nxt[0]+(tau if k==len(chords)-1 else 0)
        start=ch[1]
        assert end>start
        steps=math.ceil(radius*(end-start)/3.8)
        span=[ch[3]]
        for i in range(1,steps):
            t=i/steps;a=start+t*(end-start)
            r=radius+sin(t*pi)*(1.65*sin(a*6+.17)+.7*cos(a*12))
            span.append(polar(center,r,0,a))
        span.append(nxt[2])
        sides.append(span)
        ring.extend(span)
    return ring,sides

def ground_pad(mesh,key,ring):
    p,R,name=PADS[key];m=PAVE
    center=mesh.vert(p,Y,'90a39a' if key=='A' else '8a9280',(p[0],p[2]),m)
    ids=[]
    for i,q in enumerate(ring):
        ids.append(mesh.vert(q,Y,tint('647d76' if key=='A' else '647675',1+.088*sin(i*1.4)),(q[0],q[2]),m))
    for i,a in enumerate(ids):mesh.tri(center,a,ids[i-1])

def world_path():
    all_rows=[make_route(i) for i in range(len(PATHS))]
    paths=[];mesh=Mesh();outlines={}
    for key in PADS:
        ring,sides=pad_outline(key,all_rows)
        ground_pad(mesh,key,ring);outlines[key]=sides
    for i,(a,b,name,_) in enumerate(PATHS):
        rows=all_rows[i]
        ground_band(mesh,rows,STONE_PATH[i],SLATE if b in SEAMS else PAVE,seed=i)
        center=[PADS[a][0]]+[q for q,n in rows]
        if b in PADS:center.append(PADS[b][0])
        path=dict(id=f"27_rootvault.trail.{i:02}",title=name,a=a,b=b,line=[roundv(q) for q in center],length=round(sum(dist(q,r) for q,r in zip(center,center[1:])),4))
        paths.append(path)
    upper=gallery()
    ground_band(mesh,upper,'a2774c',WOOD)
    paths.append(dict(id='27_rootvault.trail.16',title='穿柜廊',a='UW',b='UE',line=[roundv(q) for q,_ in upper],length=round(sum(dist(p[0],q[0]) for p,q in zip(upper,upper[1:])),4)))
    return mesh,all_rows,outlines,paths,upper
