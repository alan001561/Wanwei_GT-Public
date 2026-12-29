"""青砖万阶埠分层街道、地坪、碰撞和装配的单一空间来源。
编辑使用入口相对米。序列化时以 36_slatequay 锚定岛内点，运行时仅由区域根下的街区节点换算。
"""
from quay36_geometry import *
from quay36_masters import BUILDERS
from quay36_signs import workshop
from collections import defaultdict,Counter
from bisect import bisect_right

P0=(-8192,-228,-12288)
R=Random(362419)
def xyz(x,z,h=0):return (x,h,z)
def flat(p):return (p[0],0,p[2])
def tan(a,b):return norm(flat(sub(b,a)))
def turn(d):return (d[2],0,-d[0])
def phi(d):return atan2(d[0],d[2])
def xzd(a,b):return length(flat(sub(b,a)))
def roundp(p):return [round(q,5) for q in p]
def av(pts):
    n=len(pts)
    return tuple(sum(p[j] for p in pts)/n for j in range(3))
def cardinal(x,z,h,width,depth):
    return [(x+sx*width*.5,h,z+sz*depth*.5) for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
def length_xz(points):return sum(xzd(a,b) for a,b in zip(points,points[1:]))

class Spine:
    def __init__(self,pts):
        self.points=pts
        self.arc=[0.0]
        for a,b in zip(pts,pts[1:]):self.arc.append(self.arc[-1]+xzd(a,b))
        self.total=self.arc[-1]
    def frame(self,s):
        k=max(0,min(len(self.points)-2,bisect_right(self.arc,s)-1))
        a,b=self.points[k:k+2]
        f=(s-self.arc[k])/max(.00001,self.arc[k+1]-self.arc[k])
        p=mix(a,b,f)
        d=tan(a,b)
        return p,d,turn(d),(b[1]-a[1])/max(.00001,xzd(a,b))
def rounded(points,spacing=6,radius=18):
    ps=[]
    for j,p in enumerate(points):
        if j not in (0,len(points)-1):
            a,b=points[j-1],points[j+1]
            r=min(xzd(p,a)*.38,xzd(p,b)*.38,radius)
            q=mix(p,a,r/xzd(p,a))
            t=mix(p,b,r/xzd(p,b))
            segments=max(4,ceil(2*r/spacing))
            for i in range(segments+1):
                f=i/segments
                ps.append(mix(mix(q,p,f),mix(p,t,f),f))
        else:ps.append(p)
    out=[ps[0]]
    for a,b in zip(ps,ps[1:]):
        cnt=max(1,ceil(xzd(a,b)/spacing))
        for k in range(1,cnt+1):out.append(mix(a,b,k/cnt))
    return out

class Place36:
    def __init__(self):
        self.nodes={}
        self.links=[]
        self.surfaces=[]
        self.walls=[]
        self.boxes=[]
        self.rooms=[]
        self.story=[]
        self.chunks={}
        self.inst=defaultdict(list)
        self.all_kinds=Counter()
        self.paths={}
        self.spots={}
        self.puddles=[]
        self.sources=[]
        self.wind=[]
        self.collapse=[]
        self.gates=[]
        self.light_points=[]
        self.special={}
        self.occlusion=[]
        self.boats=[]
    def dot(self,key,pos):
        self.nodes[key]=pos
        return pos
    def link(self,name,a,b,kind,points=()):
        # 只把路心用于引导与复走。实际脚高从下方三角面解。
        seq=[self.nodes[a]]
        for p in list(points)+[self.nodes[b]]:
            if xzd(seq[-1],p)>.002:seq.append(p)
        self.links.append([name,a,b,kind,[roundp(v) for v in seq]])
    def mesh(self,p,layer="body"):
        size={"fine":28,"body":58,"far":152,"river":96,"pool":34,"arch":60,"edge":256,"leaf":36,"flow":72}[layer]
        key=(floor((p[0]+size*.49)/size),floor((p[2]+size*.49)/size),layer)
        if key not in self.chunks:
            self.chunks[key]=Mesh36(False,360144+len(self.chunks)*7)
        return self.chunks[key]
    def put(self,key,p,r=0,s=1,tier=1,slope=0,slope_x=0):
        """tier 0 地衣/脚下，1 近物，2 建筑，3 岩体。slope 表示局部 Z 轴剪切。"""
        assert key in BUILDERS,key
        if isinstance(s,(float,int)):s=(s,s,s)
        size=[25,42,88,176][tier]
        ck=(floor((p[0]+size*.5)/size),floor((p[2]+size*.5)/size),tier)
        self.inst[ck].append([key,*roundp(p),round(r,6),*roundp(s),round(slope,6),round(slope_x,6)])
        self.all_kinds[key]+=1
        return self.inst[ck][-1]
    def skiff(self,center,angle,size,post,stake=False):
        self.boats.append((self.put("skiff",center,angle,size,2),post,stake))
    def moor(self):
        # 船身是刚体。按船中吃水点和前后两处水位求纵倾，沿真实水面停靠。
        cells=defaultdict(list)
        for ck,mesh in list(self.chunks.items()):
            if ck[2]!="river":continue
            for j in range(0,len(mesh.f),3):
                abc=[mesh.p[3*i:3*i+3] for i in mesh.f[j:j+3]]
                for x in range(floor(min(p[0] for p in abc)/9.),floor(max(p[0] for p in abc)/9.)+1):
                    for z in range(floor(min(p[2] for p in abc)/9.),floor(max(p[2] for p in abc)/9.)+1):
                        cells[x,z].append(abc)
        def surface(pos):
            x,y,z=pos
            found=[]
            for a,b,c in cells[floor(x/9.),floor(z/9.)]:
                v=sub(b,a);t=sub(c,a)
                det=v[0]*t[2]-v[2]*t[0]
                if abs(det)<1e-10:continue
                f=((x-a[0])*t[2]-(z-a[2])*t[0])/det
                g=((z-a[2])*v[0]-(x-a[0])*v[2])/det
                if min(f,g,1-f-g)>=-.00001:found.append(a[1]+v[1]*f+t[1]*g)
            if not found:raise ValueError("缆舟下无水面 "+str(pos))
            return min(found,key=lambda h:abs(h-y))
        for k,(row,post,stake) in enumerate(self.boats):
            p=row[1:4]
            ang=row[4]
            d=yaw(Z,ang)
            r=row[5]
            level=surface(p)
            rise=surface(move(p,d,2.56*r))-surface(move(p,d,-2.56*r))
            pitch=round(-atan2(rise,5.12*r),8)
            def offset(local):
                x,y,z=local
                return mul(yaw((x,cos(pitch)*y-sin(pitch)*z,sin(pitch)*y+cos(pitch)*z),ang),r)
            row[1:4]=roundp(sub((p[0],level,p[2]),offset((0,.414,0))))
            row.append(pitch)
            eye=add(row[1:4],offset((0,1.16,4.213)))
            m=self.mesh(eye)
            if stake:
                m.rod(move(post,U,-5.23),move(post,U,.224),.104,7,9,tip=.087)
                for h in [-.097,-.062,.041,.119]:m.hoop(move(post,U,h),.093,.012,9 if h<0 else 11,10)
                if k%3:
                    # 散桩间的斜撑顺坡伸到驳岸下。
                    u=norm(flat(sub(post,eye)))
                    m.timber(move(post,U,-.126),move(move(post,u,1.618),U,-1.026),.139,.123,7)
            else:
                m.hoop(post,.157,.022,8,16)
            knot=move(post,norm(flat(sub(eye,post))),.087 if stake else .137)
            line=[move(mix(eye,knot,v/12),U,-(.176 if stake else .299)*sin(pi*v/12)) for v in range(13)]
            m.cord(line,.019 if stake else .023,8)
            m.rod(move(eye,U,-.146),move(eye,U,.111),.044*r,7,9)
            m.hoop(eye,.051*r,.011,11,10)
            self.special.setdefault("cables",[]).append([roundp(eye),roundp(knot),roundp(post)])
    def box(self,p,sz,yaw_r=0,label="墙",occ=False):
        # 中心，尺寸，弧度，在模块内同时用于查询与静态碰撞。
        self.boxes.append([*roundp(p),*roundp(sz),round(yaw_r,6),label])
        if occ:self.occlusion.append(self.boxes[-1][:-1])
    def wall(self,quad,body=True):
        if body:self.walls.append([roundp(p) for p in quad])
    def floor(self,quad,mt=0,kind="巷",art=True,flag=1,tangent_uv=None):
        assert len(quad)==4
        self.surfaces.append([kind,mt]+[roundp(p) for p in quad])
        c=av(quad)
        # 实心铺装依据同一组面坐标，另有缝底。阶面与近景地砖由真倒角单件封面。
        if art:
            m=self.mesh(c)
            for j in [1,2]:
                pts=[quad[0],quad[j],quad[j+1]]
                coords=None if tangent_uv is None else [tangent_uv[k] for k in (0,j,j+1)]
                m.face(pts,mt,.866,U,uv=coords,flag=flag)
        else:
            self.mesh(c).face([move(p,U,-.012) for p in quad],6,.705,U)
    def tiles(self,x0,x1,z0,z1,y,mt,plank=False):
        # 错缝、细粉、替补石和向沟边倾斜的水痕交替。地坪边界恰落在外圈。
        h=z1-z0
        row=max(1,round(h/(.317 if plank else .648)))
        for j in range(row):
            z=z0+h*(j+.5)/row
            x=x0
            while x<x1-.01:
                w=R.uniform(2.02,3.43) if plank else R.uniform(.91,1.55)
                if x==x0 and j%2:w*=.58
                if x+w>x1-.348:w=x1-x
                p=(x+w*.5,y-.061,z)
                material=mt
                if R.random()<.192:
                    material=R.choice([0,1,4,5,mt]) if not plank else R.choice([7,8])
                if not plank and R.random()<.041:material=2
                # 对近景使用分段倒角，较远由实体铺面着色器接手。
                m=self.mesh(p,"fine")
                m.slab(p,(w-.008,.122,h/row-.009),material,R.uniform(.007,.015),shade=R.uniform(.69,.949),rough=.0021,chips=(not plank and R.random()<.175))
                if not plank and R.random()<.117:
                    for dust in range(R.randint(2,5)):
                        q=(x+w-.024+R.uniform(-.064,.019),y+.0012,z+R.uniform(-.18,.18))
                        r=R.uniform(.003,.016)
                        m.face([q,move(q,X,r),move(move(q,Z,.9*r),X,.37*r)],3,.636,U)
                x+=w
    def plaza(self,name,x0,x1,z0,z1,h,mt=1,fine=True,plank=False,kind="街坪"):
        c=xyz((x0+x1)*.5,(z0+z1)*.5,h)
        if name:self.dot(name,c)
        self.floor(cardinal(c[0],c[2],h,x1-x0,z1-z0),mt,kind)
        if fine:
            # 平面接底下移，只有精细档加载板块。低档保留结构和一致落差。
            self.tiles(x0,x1,z0,z1,h+.0025,mt,plank)
        lip=self.mesh(c)
        pts=cardinal(c[0],c[2],h,x1-x0,z1-z0)
        lip.join([move(p,U,-1.382) for p in pts],pts,0,.65,flag=3)
        return c
    def steps(self,name,a,b,width,n):
        d=tan(a,b); side=turn(d)
        stride=xzd(a,b)/n
        rise=(b[1]-a[1])/n
        assert abs(abs(rise)-.16)<.0001
        self.paths[name]=Spine([a,b])
        for j in range(n):
            y=a[1]+(j+(1 if rise>0 else 0))*rise
            q=move(a,d,stride*j)
            start=(q[0],y,q[2])
            end=move(start,d,stride)
            p=mix(start,end,.5)
            quad=[move(start,side,-width/2),move(start,side,width/2),move(end,side,width/2),move(end,side,-width/2)]
            self.floor(quad,0 if j%4 else 1,"石阶",False)
            m=self.mesh(p)
            edge=quad[0:2] if rise>0 else quad[2:4]
            m.face([edge[0],edge[1],move(edge[1],U,-.175),move(edge[0],U,-.175)],0,.65,mul(d,-1 if rise>0 else 1))
            # 踏步面盖到缝底，档位改变不会移除台阶实体。
            count=4+(j%3)
            ws=[R.uniform(.79,1.13) for k in range(count)]
            g=-width*.5
            for k,w in enumerate(ws):
                w=w*width/sum(ws)
                idx=(j*3+k*7+len(name))%10
                model="stair_%02d"%(idx+1)
                tw=[.98,1.48,1.18,1.98,1.48,1.18,1.83,.88,1.08,1.38][idx]
                td=[.49,.49,.49,.49,.54,.54,.49,.44,.44,.49][idx]
                self.put(model,move(move(p,side,g+w*.5),U,-.16),phi(d)+(pi if rise>0 else 0),((w-.005)/tw,1,(stride-.004)/td),2)
                g+=w
            for s in [-1,1]:
                p1=move(p,side,s*(width*.5+.143))
                m.slab(move(p1,U,-.207),(.288,.622,stride-.003),1,.025,phi(d),rough=.005)
                # 从每一级自身标高垂直收至岩床。外侧墙留出踏步凹口，消除斜排粗基座的出头。
                foot=lambda v:(v[0],-7.738,v[2])
                a1=move(start,side,s*width*.5)
                b1=move(end,side,s*width*.5)
                m.face([a1,b1,foot(b1),foot(a1)],0,.62,mul(side,s),flag=3)
                if (j+(1 if s>0 else 3))%5==0:self.put("grass0",move(p,side,s*(width*.5-.007)),R.random()*TAU,.71,0)
                if j%12==5:
                    self.lamp(move(p1,U,.104),phi(mul(side,-s)),.86)
            if j==0 or j==n-1:
                va,vb=quad[:2] if not j else quad[2:]
                m.face([move(va,U,-.16),move(vb,U,-.16),foot(vb),foot(va)],1,.621,mul(d,-1 if j==0 else 1),flag=3)
        return [a,b]
    def ribbon(self,name,ps,width,material,kind,flag=1,lips=True):
        # 角点用斜接向量，防止弯道张口。在负坐标用 floor，不取整截断。
        frames=[]
        for j,p in enumerate(ps):
            d1=tan(ps[max(0,j-1)],p) if j else tan(ps[0],ps[1])
            d2=tan(p,ps[min(j+1,len(ps)-1)]) if j<len(ps)-1 else d1
            avg=turn(norm(add(d1,d2)))
            s=mul(avg,1/max(.25,dot(avg,turn(d1))))
            w=width if isinstance(width,(int,float)) else width[j]
            frames.append([move(p,s,-w*.5),move(p,s,w*.5)])
        spine=Spine(ps)
        for j,(a,b) in enumerate(zip(frames,frames[1:])):
            quad=[a[0],a[1],b[1],b[0]]
            # 沿弯路的铺装采用实际里程和横距。砖缝随河道折返，整条路不会斜穿世界轴向的方格。
            a0,b0=spine.arc[j:j+2]
            a1,b1=[(width if isinstance(width,(float,int)) else width[k])*.5 for k in (j,j+1)]
            coords=[(-a1,a0),(a1,a0),(b1,b0),(-b1,b0)]
            style={"岩街":7,"木廊":8,"纤道":9,"桥下":9,"桥上":9,"巷":9}.get(kind,flag)
            self.floor(quad,material,kind,True,style,coords)
            if style in (7,9):
                self.coping(quad,a0,b0,j,material,style)
            if lips:
                m=self.mesh(av(quad))
                for i in range(2):
                    q=[a[i],b[i],move(b[i],U,-1.76),move(a[i],U,-1.76)]
                    m.face(q,0,.639,mul(turn(tan(ps[j],ps[j+1])),2*i-1),flag=3)
        self.paths[name]=spine
        return frames
    def coping(self,q,start,end,idx,material,style):
        # 只拿实际的两个三角形插值。随坡路缘、补砖和截水线在弯道内外都伏在同一块面上。
        def site(u,t,h):
            if t<=u:
                p=add(add(mul(q[0],1-u),mul(q[1],u-t)),mul(q[2],t))
            else:
                p=add(add(mul(q[0],1-t),mul(q[2],u)),mul(q[3],t-u))
            return move(p,U,h)
        rng=Random(36161+int(abs(q[0][0]+q[0][2]*21)*1000))
        reach=end-start
        if reach<.13:return
        span=max(.31,xzd(q[0],q[1]))
        def stone(u,v,a,b,rise,mt):
            m=self.mesh(site((u+v)*.5,(a+b)*.5,0),"fine")
            near=.011/span
            sharp=.013/reach
            c0=[site(i,j,-.087) for i,j in [(u,a),(v,a),(v,b),(u,b)]]
            c1=[move(p,U,rise+.069) for p in c0]
            c2=[site(i,j,rise) for i,j in [(u+near,a+sharp),(v-near,a+sharp),(v-near,b-sharp),(u+near,b-sharp)]]
            # 两组斜棱沿垂向合拢，上表面分三角求法线。
            seed=rng.random()
            m.join(c0,c1,mt,.655,seed=seed)
            m.join(c1,c2,mt,.749,seed=seed)
            for k in [1,2]:m.face([c2[0],c2[k],c2[k+1]],mt,.878,U,seed=seed)
        for s in (-1,1):
            # 只在可见处加载。内侧保留狭小过水缺口，外侧在靠桥段改用连续锁边。
            count=ceil(reach/(2.388 if style==7 else 1.87))
            for j in range(count):
                if style==7 and rng.random()<.22:continue
                width=rng.uniform(.161,.309)/span
                a,b=(j+.011)/count,(j+.989)/count
                u=.004 if s<0 else 1.-width-.004
                stone(u,u+width,a,b,rng.uniform(.023,.047),rng.choice((0,1,material,material)))
        if reach>1.3 and (idx%4==0 or style==9):
            t=rng.uniform(.22,.76)
            for j in range(3):
                u=.5+(j-1.5)*.235
                stone(u+.0013,u+.234,t-.111/reach,t+.111/reach,.007,1 if j%2 else material)
            if idx%2==0 and style==7:
                # 补灰后仍露出的两枚铜钉。
                for u in (.371,.604):
                    p=site(u,t,.007)
                    self.mesh(p,"fine").lathe(p,[(-.008,.026),(.004,.024)],11,7)
    def lamp(self,p,r=0,s=1):
        self.put("guide_light",p,r,s,2)
        self.light_points.append(roundp(add(p,yaw((0,2.368*s,.919*s),r))))
        self.box(move(p,U,.884*s),(.427*s,1.768*s,.427*s),0,"灯柱")
    def room(self,uid,title,p,r,style,furniture):
        x,y,z=p
        self.plaza(uid,x-3.5,x+3.5,z-3.5,z+3.5,y,8,True,True,"屋内")
        self.put(style,p,r,1,2)
        def at(q):return add(p,yaw(q,r))
        for xx in [-3.392,3.392]:
            self.box(at((xx,1.94,0)),(.251,3.88,6.978),r,"侧墙",True)
        self.box(at((0,1.94,-3.388)),(6.793,3.88,.214),r,"背墙",True)
        for xx in [-2.568,2.568]:
            self.box(at((xx,1.9,3.38)),(1.65,3.8,.253),r,"窗墙")
            self.put("lantern",at((xx*.723,2.536,4.047)),r,1,1)
        self.box(at((0,3.263,3.386)),(3.486,.181,.323),r,"过梁")
        self.box(at((0,4.277,0)),(8.031,.40,8.086),r,"屋顶")
        self.light_points.append(roundp(at((-1.851,3.121,3.824))))
        self.rooms.append({"id":uid,"name":title,"q":p,"door":at((0,0,3.503)),"angle":r})
        self.put("jar1",at((-2.743,0,1.449)),r,.93,1)
        self.put("jar2",at((-2.392,0,1.963)),r,.69,1)
        self.box(at((-2.619,.306,1.633)),(.971,.612,1.087),r,"陶罐")
        self.put("grass1",at((3.025,.002,3.648)),r,1.26,0)
        self.put("grass0",at((2.4,.002,3.645)),r,.71,0)
        for j in range(4):
            self.put("bundle"+str((j+furniture)%6),at((2.543,0,-1.91+j*.916)),r, .73,1)
        self.box(at((2.546,.321,-.451)),(.862,.642,3.758),r,"陈设")
        if uid=="steam":
            self.put("kiln",at((0,0,-1.6)),r,1,2)
            self.put("steamer",at((0,.932,-1.6)),r,1,1)
            self.box(at((0,.663,-1.6)),(1.365,1.326,1.473),r,"蒸灶")
            self.special["lid"]=at((0,1.301,-1.6))
            self.spots["steam"]=at((0,0,-1.6))
        else:
            table=at((0,0,-1.339))
            self.table(table,r)
            if uid=="share":
                self.spots["share"]=table
                self.special["meal"]=move(table,U,.7815)
            else:
                if uid not in ("account","salt"):
                    self.put("bundle%d"%furniture,move(table,U,.7815),r,.86,1)
                self.put("empty_bowl",at((-.62,.7815,-1.43)),r,1,1)
        workshop(self,uid,p,r)
        self.sources.append(["inside",roundp(at((0,1.58,-1.7))),title])
    def table(self,p,r=0):
        self.put("table",p,r,1,1)
        self.box(move(p,U,.391),(1.72,.782,.918),r,"长案")
    def note(self,uid,p,name,body):
        self.story.append({"id":KEY+uid,"q":roundp(p),"title":name,"text":body})
    def seat(self):
        """灯、桩中心吸附三角层。坡面以实物楔础承平，保留建筑的独立基础与阶旁护肩。"""
        cells=defaultdict(list)
        for row in self.surfaces:
            xy=row[2:]
            for ix in range(floor(min(p[0] for p in xy)/8),floor(max(p[0] for p in xy)/8)+1):
                for iz in range(floor(min(p[2] for p in xy)/8),floor(max(p[2] for p in xy)/8)+1):
                    cells[ix,iz].append(xy)
        def ground(p):
            x,y,z=p
            best=None
            for quad in cells[floor(x/8),floor(z/8)]:
                a=quad[0];u=x-a[0];v=z-a[2]
                for i in [1,2]:
                    b=sub(quad[i],a);c=sub(quad[i+1],a)
                    d=b[0]*c[2]-b[2]*c[0]
                    if abs(d)<1e-8:continue
                    p1=(u*c[2]-v*c[0])/d;p2=(v*b[0]-u*b[2])/d
                    if min(p1,p2,1-p1-p2)<-.000016:continue
                    h=a[1]+p1*b[1]+p2*c[1]
                    if abs(h-y)<.133 and (best==None or abs(h-y)<abs(best-y)):best=h
            return best
        for rows in self.inst.values():
            for row in rows:
                name=row[0]
                if name not in ["guide_light","bollard","gallery","bridge_04","bridge_05","bridge_06","bridge_12"]:continue
                old=row[1:4];base=ground(old)
                if base!=None:row[2]=round(base,5)
                pos=tuple(row[1:4])
                if name=="guide_light" and base!=None:
                    for box in self.boxes:
                        if box[-1]=="灯柱" and abs(box[0]-pos[0])+abs(box[2]-pos[2])<.001:
                            box[1]=round(base+box[4]*.5,5)
                    for lamp in self.light_points:
                        expected=add(old,yaw((0,2.368*row[5],.919*row[5]),row[4]))
                        if length(sub(expected,lamp))<.0006:
                            lamp[1]=round(lamp[1]+base-old[1],5)
                if name=="gallery":
                    for sign in [-1,1]:
                        q=add(pos,yaw((sign*2.677,0,0),row[4]))
                        self.mesh(q).timber(move(q,U,-.326),move(q,U,.058),.356,.362,0)
                else:
                    r=.27*row[5]
                    bottom=[move(move(pos,U,-.223),radial(1,0,j*pi/5),r) for j in range(10)]
                    rim=[move(move(pos,U,.017),radial(1,0,j*pi/5),r*.917) for j in range(10)]
                    self.mesh(pos).join(bottom,rim,0,.674)
    def build(self):
        self.seat()
        self.moor()
        # 让纸图跟随工坊中的实物移动。只取图上有辨识度的舟、廊柱、桥墩、树冠与水边系桩。
        self.special["ink"]=[[row[0],row[1],row[3],row[4],row[5],row[7]]
            for cluster in self.inst.values() for row in cluster
            if row[0] in ("skiff","willow","bollard","guide_light","lattice")]
        archive=Archive36("land")
        for (x,z,layer),obj in sorted(self.chunks.items()):
            if obj:archive.write(layer+"_%d_%d"%(x,z),obj)
        archive.close()
        instances=[]
        for (x,z,t),data in sorted(self.inst.items()):
            s=[25,42,88,176][t]
            instances.append([x*s,z*s,t,data])
        json_write(DATA/"36_layout.json",dict(origin=P0,nodes=self.nodes,links=self.links,rooms=self.rooms,story=self.story,
                    spots=self.spots,special=self.special,lights=self.light_points,
                    sources=self.sources,puddles=self.puddles,occlusion=self.occlusion,gates=self.gates))
        json_write(DATA/"36_collision.json",dict(surfaces=self.surfaces,boxes=self.boxes,walls=self.walls))
        json_write(DATA/"36_arrange.json",instances)
        print("街巷",len(self.links),"路心投影合计（非实测）",round(sum(length_xz(x[-1]) for x in self.links),1))
        print("面",len(self.surfaces),"墙",len(self.walls),"体",len(self.boxes),"件",sum(self.all_kinds.values()),"批",len(instances),"网格",len(self.chunks))
        print("未陈设（交互物运行时放置）",sorted(set(BUILDERS)-self.all_kinds.keys()))
