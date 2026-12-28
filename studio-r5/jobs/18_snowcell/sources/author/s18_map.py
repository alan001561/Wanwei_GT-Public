"""白绒冰坊 · 冰脉与析出的台地。圆台切口共享边，行走网格直接来自可见表面。"""
from s18_core import *

NODES={
    # (坐标，台地半径，地名)
    "H": ((0,-228,-4096),15.0,"问火暖房"),
    "B": ((0,-228,-4128),11.0,"三岔风铃"),
    "C": ((20,-224,-4258),17.5,"燕翅烘架"),
    "D": ((12,-226,-4322),18.0,"眠乳冷窖"),
    "R": ((42,-237,-4188),16.5,"听滴汤棚"),
    "L": ((-40,-237,-4188),14.5,"梁底绳栈"),
    "F": ((-122,-230,-4178),17.5,"背风染坊"),
    "T": ((-94,-226,-4322),18.0,"松糖暖亭"),
    "W": ((-846,-282,-3826),19.0,"缝帆汤屋"),
    "E": ((846,-249,-4036),19.0,"橘盐火舍"),
    "S": ((206,-266,-3130),19.0,"归瓷茶棚"),
    "w": ((-2032,-300,-3424),0.,"西 · 收帆"),
    "e": ((2032,-252,-3680),0.,"东 · 鸣盏"),
    "s": ((160,-264,-2064),0.,"南 · 解绳"),
}
GATES={
    "w":("D17_18",(-2048.,-300.,-3424.),(-1.,0.,0.),Z),
    "e":("D18_19",(2048.,-252.,-3680.),X,Z),
    "s":("D18_23",(160.,-264.,-2048.),Z,X)
}
PROFILE=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
XSEC=[-6.,-3.,0.,3.,6.]
# 每条边只建一次。主段三条，不靠反向重复来增加里程。
PATHS=[
    ("H","B",5.1,SLATE,"出灶街",[]),
    ("B","C",4.2,ICE2,"照月冰梁",[(0,-225,-4156),(0,-220,-4188),(8,-220.8,-4223)]),
    ("C","D",4.5,ICE3,"蓝芯背廊",[(23,-224.8,-4285)]),
    ("B","R",4.35,ICE1,"风卷下坡",[(32,-231.2,-4140),(47,-235.1,-4161)]),
    ("R","L",4.6,SLATE,"檐下回声",[(0,-237,-4188)]),
    ("L","D",4.9,ICE2,"乳泉石岸",[(-59,-234.4,-4235),(-38,-229,-4290)]),
    ("B","F",5.3,SLATE,"汤篓长道",[(-52,-229,-4137),(-93,-229.5,-4158)]),
    ("F","T",5.2,ICE1,"绵雪长廊",[(-131,-229,-4233),(-123,-227,-4282)]),
    ("T","D",5.1,SLATE,"温泉绕行",[(-57,-226,-4333),(-20,-226,-4331)]),
    ("L","F",4.,ICE3,"接绳窄路",[(-78,-233,-4188)]),
    ("F","W",5.4,ICE2,"帆影溪谷",[
        (-203,-233,-4152),(-288,-240,-4109),(-348,-245,-4048),(-410,-248,-3967),
        (-511,-254,-3915),(-632,-266,-3926),(-729,-276,-3892)]),
    ("W","w",6.,SLATE,"冻潮纤道",[
        (-975,-284,-3776),(-1116,-290,-3787),(-1230,-295,-3718),(-1304,-302,-3626),
        (-1442,-304,-3582),(-1560,-300,-3594),(-1660,-299,-3552),(-1757,-297,-3465),
        (-1836,-296,-3422),(-1920,-299,-3424),(-1988,-300,-3424)]),
    ("R","E",5.3,ICE1,"橘皮驿道",[
        (140,-238,-4206),(231,-244,-4235),(343,-250,-4221),(427,-255,-4165),
        (493,-257,-4071),(575,-255,-4022),(691,-251,-4025),(773,-249,-4054)]),
    ("E","e",6.,ICE3,"折光东坳",[
        (983,-251,-3976),(1075,-256,-3890),(1168,-260,-3852),(1270,-263,-3863),
        (1360,-268,-3893),(1472,-268,-3876),(1565,-264,-3827),(1668,-262,-3738),
        (1762,-258,-3691),(1875,-254,-3680),(1982,-252,-3680)]),
    ("H","S",5.5,SLATE,"陶片引水台",[
        (0,-228,-4042),(-36,-233,-3972),(-51,-240,-3891),(-29,-245,-3782),
        (28,-248,-3686),(118,-252,-3606),(173,-257,-3520),(181,-261,-3431),
        (152,-265,-3320),(167,-266,-3218)]),
    ("S","s",6.,ICE2,"南溜回水",[
        (255,-265,-3025),(264,-262,-2911),(211,-260,-2787),(124,-258,-2684),
        (85,-258,-2579),(107,-264,-2457),(152,-268,-2342),(177,-269,-2243),
        (160,-265,-2157),(160,-264,-2112)]),
    ("E","S",4.7,SLATE,"借火古渠",[
        (823,-247,-3933),(765,-248,-3838),(654,-251,-3751),(589,-253,-3662),
        (564,-258,-3576),(562,-261,-3464),(515,-266,-3347),(398,-269,-3264),
        (281,-267,-3199)]),
]

def path_samples(start,end,via,radius0,radius1,w0,w1,step):
    """平面切线连续，高程由节点实测值给定，平台处坡度为零。"""
    first=via[0] if via else end
    last=via[-1] if via else start
    a=along(start,norm(xz(sub(first,start))),sqrt(max(0.,radius0**2-w0**2)))
    b=along(end,norm(xz(sub(last,end))),sqrt(max(0.,radius1**2-w1**2)))
    pts=[a]+via+[b]
    tangent=[]
    for i,p in enumerate(pts):
        one=pts[max(0,i-1)]
        two=pts[min(len(pts)-1,i+1)]
        left=norm(xz(sub(p,one)))
        right=norm(xz(sub(two,p)))
        vel=norm(add(left,right))
        tol=0.
        if i and i<len(pts)-1:
            sl1=(p[1]-one[1])/dist(xz(one),xz(p))
            sl2=(two[1]-p[1])/dist(xz(two),xz(p))
            if sl1*sl2>0: tol=2.*sl1*sl2/(sl1+sl2)
        tangent.append(shift(vel,y=tol))
    samples=[]
    for j,(a,b) in enumerate(zip(pts,pts[1:])):
        seg=dist(xz(a),xz(b))
        count=max(2,ceil(seg/step))
        for k in range(count):
            t=k/count
            p=mix(a,b,t*t*(3-2*t))
            p=along(p,tangent[j],(t**3-2*t*t+t)*seg)
            p=along(p,tangent[j+1],(t**3-t*t)*seg)
            g=mul(sub(b,a),6*t*(1-t)/seg)
            g=along(g,tangent[j],3*t*t-4*t+1)
            g=along(g,tangent[j+1],3*t*t-2*t)
            samples.append((p,turn(norm(xz(g)))))
    samples.append((pts[-1],turn(norm(xz(tangent[-1])))))
    return samples

class District:
    def __init__(self):
        self.geo=Mesh()
        self.wayside=Mesh()
        self.optional=Mesh()
        self.triangles=[]
        self.shell=[]
        self.obstacles=[]
        self.ends=defaultdict(list)
        self.samples={}
        self.chunks=[]
        self.model={"schema":5,"nodes":{},"routes":[],"gates":[],"sites":[],"lights":[],"spots":[],"stories":[],"details":[],"arches":[]}
        self.random=random.Random(1801)
        self.road_points=[]
        self.max_slope=0.
        self.widths={}
        self.walk_ranges=[]
    def save(self,mesh,name):
        row=mesh.save(name)
        if row: self.chunks.append(row)
    def top(self,m,a,b,c,grade=1.):
        pts=list(map(point32,(a,b,c)))
        if cross(sub(pts[1],pts[0]),sub(pts[2],pts[0]))[1]<0: pts.reverse()
        uv=[(x*.5,z*.5) for x,y,z in pts]
        self.geo.face(m,pts,uv=uv,shade=grade)
        self.triangles.extend([pts[0],pts[2],pts[1]])
    def skin(self,m,a,b,c,d,side,col=None,**kw):
        self.geo.quad(m,a,b,c,d,c=col,expect=side,**kw)
        if dot(cross(sub(b,a),sub(d,a)),side)<0:
            self.shell.extend((a,b,c,a,c,d))
        else: self.shell.extend((a,c,b,a,d,c))
    def obb(self,f,center,size,code,angle=0.):
        self.obstacles.append([list(point32(f(center))),list(size),round(f.yaw+angle,7),code])
    def interaction(self,code,title,loc,kind,extra="",reach=2.8):
        self.model["spots"].append({"id":"18_snowcell."+code,"name":title,"p":point32(loc),"kind":kind,"hint":extra,"reach":reach})
    def flare(self,p,energy,radius,kind="fire"):
        self.model["lights"].append([point32(p),energy,radius,kind])
    def details(self,mesh,name,p,distance=94.):
        self.save(mesh,name)
        self.model["details"].append([name,p,distance])
    def boundary(self,which,pts,p):
        if NODES[which][1]>0.:
            center=NODES[which][0]
            v=norm(sub(p,center))
            start=atan2(v[2],v[0])%PI2
            order=sorted((atan2(dot(sub(x,center),turn(v)),dot(sub(x,center),v)),x) for x in pts)
            self.ends[which].append((start,[x for _,x in order]))
    def edge_cap(self,v,w,down,normal,m,grade=1.):
        a,b=shift(v,y=-down),shift(w,y=-down)
        self.skin(m,v,w,b,a,normal,shade=grade)
    def add_roads(self):
        for index,(na,nb,width,mat,name,via) in enumerate(PATHS):
            a,ra,_=NODES[na]
            b,rb,_=NODES[nb]
            steps=path_samples(a,b,via,ra,rb,width,width,3.3 if index<10 else 7.9)
            key=na+nb
            self.samples[key]=steps
            centerline=[a]+[p for p,v in steps]+([b] if rb else [])
            self.road_points.extend(p for p,v in steps)
            self.model["routes"].append({"a":na,"b":nb,"name":name,"p":centerline,"key":key,"safe":key in ("HB","BF","FT","TD"),"type":mat})
            self.widths[key]=width
            prior=None
            old_depth=0.
            last_was=0.
            length_so_far=0.
            line=[]
            thickness={ICE1:.62,ICE2:2.45,ICE3:5.7,SLATE:3.1}[mat]
            for j,(p,v) in enumerate(steps):
                if j:
                    last=steps[j-1][0]
                    delta=dist(p,last)
                    length_so_far+=delta
                    self.max_slope=max(self.max_slope,abs(p[1]-last[1])/delta)
                d=min(j,len(steps)-1-j)
                fade=clamp(d/3.)
                width_now=width+fade*(.36*sin(j*.63+index)+.22*cos(j*.38-index))
                if index in (0,1,4): width_now=width
                depth=thickness*(1.+.09*sin(j*.53)*fade)
                row=[point32(along(p,v,q*width_now)) for q in (-1,-.5,0,.5,1)]
                line.append((p,v,width_now,depth,row))
                if j==0: self.boundary(na,row,p)
                if j==len(steps)-1: self.boundary(nb,row,p)
                if prior is not None:
                    shade=1.+.03*sin(j*.5+index)
                    for k in range(4):
                        which=mat
                        if k in (0,3) and index in (5,6,8,10,12,14,16): which=SLATE
                        self.top(which,prior[k],prior[k+1],row[k+1],shade)
                        self.top(which,prior[k],row[k+1],row[k],shade)
                    # 同一落点的底面及切边，封住梁下视角。桥体不向河床延伸。
                    for k,sign in [(0,-1),(-1,1)]:
                        down_a=shift(prior[k],y=-old_depth)
                        down_b=shift(row[k],y=-depth)
                        self.skin(mat,prior[k],row[k],down_b,down_a,mul(v,sign),shade=.89)
                        if index!=1 and d>1 and j>2 and (key!="RL" or abs(p[0])>26.):
                            spread=1.4+1.3*(1+sin((j+index)*.49))
                            flank_a=along(shift(down_a,y=-9.-1.7*cos(j*.79)),v,sign*spread)
                            flank_b=along(shift(down_b,y=-9.-1.7*cos((j+1)*.79)),v,sign*(spread+.5))
                            # 只在底面以下生长，旁边各段用连贯的沉积脊连接。
                            self.geo.quad(BASALT,down_a,down_b,flank_b,flank_a,expect=mul(v,sign))
                            self.geo.quad(BASALT,flank_a,flank_b,shift(flank_b,y=-85.),shift(flank_a,y=-85.),expect=mul(v,sign),shade=.67)
                    self.skin(mat,shift(prior[0],y=-old_depth),shift(prior[-1],y=-old_depth),shift(row[-1],y=-depth),shift(row[0],y=-depth),DOWN,shade=.69)
                prior=row
                old_depth=depth
            self.road_fittings(index,key,mat,line)
            self.walk_ranges.append((key,round(length_so_far,3)))
        for key,(p,r,label) in NODES.items():
            self.model["nodes"][key]=[p,r,label]
            if r:
                self.road_points.append(p)
                self.mesa(key,p,r)
        for key,gate in GATES.items(): self.gate(key,*gate)
    def mesa(self,key,p,r):
        arms=sorted(self.ends[key])
        for i,(angle,side) in enumerate(arms):
            for a,b in zip(side,side[1:]): self.top(SLATE,p,a,b)
            a=side[-1]
            b=arms[(i+1)%len(arms)][1][0]
            a0=atan2(a[2]-p[2],a[0]-p[0])
            a1=atan2(b[2]-p[2],b[0]-p[0])
            d=(a1-a0)%PI2
            assert d<5.65,(key,round(d,3),"路口切面重叠")
            n=ceil(d*r/2.7)
            prior=a
            for j in range(1,n+1):
                alpha=a0+d*j/n
                side=unit(alpha)
                cur=along(p,side,r+.46*sin(j*.88+i)*sin(pi*j/n)) if j<n else b
                self.top(SLATE,p,prior,cur,1.02)
                a1=shift(prior,y=-3.9)
                b1=shift(cur,y=-3.9)
                self.skin(ICE3,prior,cur,b1,a1,side)
                self.geo.quad(BASALT,a1,b1,shift(cur,y=-161),shift(prior,y=-161),expect=side,shade=.8)
                prior=cur
    def gate(self,key,mark,p,out,side):
        inside=along(p,out,-16.)
        assert dist(inside,NODES[key][0])<.00001
        cs=[]
        entrance=[]
        for offset in (16.,10.,0.):
            center=along(p,out,-offset)
            row=[along(center,side,t) for t in XSEC]
            outline=[shift(along(center,side,t),y=h) for t,h in PROFILE]
            if cs:
                for j in range(4):
                    self.top(SLATE,cs[-1][j],row[j],row[j+1])
                    self.top(SLATE,cs[-1][j],row[j+1],cs[-1][j+1])
                for j in range(6):
                    m=entrance[-1][j]
                    n=entrance[-1][j+1]
                    self.skin(SLATE,m,n,outline[j+1],outline[j],sub(shift(inside,y=4.),mix(m,n,.5)))
            cs.append(row)
            entrance.append(outline)
        self.model["gates"].append({"id":mark,"p":p,"out":out,"key":key,"axis":side,"section":cs[-1],"outline":entrance[-1],"material":"deep_slate_01"})
        self.interaction(mark,"系上返程灯",along(p,out,-10.5),"gate",mark,3.9)
    def road_fittings(self,index,key,mat,line):
        pass
    def dump(self):
        self.save(self.geo,"path")
        self.save(self.wayside,"wayside")
        self.save(self.optional,"trim")
        self.model["solids"]=self.obstacles
        self.model["chunks"]=self.chunks
        self.model["slope"]=self.max_slope
        save_json(ART/"18_chart.json",self.model)
        with (ART/"18_floor.s18").open("wb") as f:
            f.write(b"S18F")
            f.write(struct.pack("<II",len(self.triangles),len(self.shell)))
            for p in self.triangles+self.shell: f.write(struct.pack("<fff",*p))
        print("总计",sum(x["tri"] for x in self.chunks),"三角形，地坪",len(self.triangles)//3,"最大坡正弦",round(self.max_slope,4))
        print("独立路身，不含广场和口内平段",sum(x[1] for x in self.walk_ranges),"米")
        for key,row in self.walk_ranges: print(key,row)
