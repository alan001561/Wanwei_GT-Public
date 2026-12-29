"""北庭测绘。局部原点在独立起点，存盘后由区内父节点一次置于岛内坐标。
地面三角、碰撞三角、长路导线、低层、边口及分块可视几何同次生成。
"""
from form44 import *
from collections import defaultdict
from pathlib import Path
import itertools

AREA=(4096,-228,-8192)
R=random.Random(440877)
COURTS=[
    ('藕香穿堂',0,-55.5,0,'莲心','初开的莲房想请旧友尝一口新米。'),
    ('听雨别业',57,-23.1,-pi/2,'桂露','壶嘴还温着，接的是檐角今晨第一滴雨。'),
    ('落英小筑',73,28,-pi/2,'梅酿','梅瓣先盐后蜜，甜里才留得住早春。'),
    ('篁风书屋',30,65,pi,'竹青','笼盖下的竹叶压着食笺，字迹洇成了青纹。'),
    ('水云茶寮',-29,61,pi,'茶末','两盏浅茶一深一浅，像在等不同的客人。'),
    ('晚照琴台',-70,28,pi/2,'红豆','豆沙慢慢收干，晚课的钟声恰好响了三回。'),
    ('照月轩',-57,-23.1,pi/2,'白杏','杏仁分成两半，给桥上的月与桥下的月。'),
    ('栖霞小院',-49,-71,0,'橘蜜','橘皮在窗下阴干，游子从北路带来一罐蜜。')]
SEAMS={
    'D43_44':((-2048,-60,-608),(-1,0,0),Z,'西渡'),
    'D44_45':((2048,-84,480),(1,0,0),Z,'东渡'),
    'D39_44':((224,-72,-2048),(0,0,-1),X,'北渡')}
SECTION=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
BRIDGE=[(0,0,-5.5),(0,.65,-10.5),(-3.6,1.17,-13.8),(-3.6,1.84,-17.8),(1.3,2.4,-20.8),(1.3,2.4,-25.4),(4.5,1.9,-29),(4.5,1.25,-33.6),(0,.69,-37.3),(0,0,-41.5)]
UNDER=[(-43,0,-23.1),(-31,-.965,-23.1),(-15,-2.4,-23.1),(15,-2.4,-23.1),(31,-.965,-23.1),(43,0,-23.1)]
WEST=[(-79,0,-23.1),(-120,-.7,-28),(-206,-8,-48),(-295,-12,-135),(-453,-18,-181),(-597,-19,-153),(-729,-25,-215),(-808,-32,-341),(-957,-34,-414),(-1041,-37,-486),(-1169,-49,-539),(-1303,-55,-505),(-1443,-50,-549),(-1565,-52,-622),(-1768,-60,-687),(-1872,-60,-656),(-1947,-60,-608),(-2000,-60,-608),(-2032,-60,-608)]
EAST=[(79,0,-23.1),(133,-4,-22),(226,-11,54),(384,-18,79),(502,-25,161),(706,-29,181),(836,-32,261),(1013,-40,217),(1108,-49,266),(1240,-54,404),(1390,-60,448),(1509,-65,396),(1675,-71,435),(1808,-76,561),(1894,-81,527),(1962,-84,480),(2000,-84,480),(2032,-84,480)]
NORTH=[(0,0,-79),(-4,-3,-164),(-92,-8,-233),(-125,-13,-357),(-74,-18,-478),(-113,-24,-591),(-36,-28,-754),(68,-34,-876),(116,-38,-965),(226,-43,-1018),(337,-47,-1150),(312,-56,-1327),(192,-59,-1461),(155,-61,-1640),(221,-64,-1724),(280,-68,-1844),(224,-72,-1942),(224,-72,-2000),(224,-72,-2032)]
WEST_LINK=[WEST[7],(-752,-34,-466),(-629,-32,-514),(-457,-32,-521),(-308,-31,-659),(-224,-30,-771),NORTH[6]]
EAST_LINK=[NORTH[9],(347,-42,-858),(416,-40,-633),(598,-42,-521),(772,-38,-315),(766,-32,-78),(854,-32,75),EAST[6]]
FORKS=(WEST[7],EAST[6],NORTH[6],NORTH[9])

def az(v):return atan2(v[0],v[2])
def planar(v):return (v[0],0,v[2])
def ground(x,z):return (x,0,z)
def curve(pts,step=15):
    # 保留全部控制点，以三次曲线圆顺。无回头弯和自动闭环。
    res=[]
    for i,(a,b) in enumerate(zip(pts,pts[1:])):
        n=max(1,round(length(sub(b,a))/step))
        A=mul(sub(b,pts[max(i-1,0)]),.5)
        B=mul(sub(pts[min(len(pts)-1,i+2)],a),.5)
        for k in range(n):
            t=k/n
            q=add(mix(a,b,t*t*(3-2*t)),add(mul(A,t*(1-t)**2),mul(B,(t-1)*t*t)))
            res.append(q)
    return res+[pts[-1]]
def strip(pts):
    vectors=[norm(planar(sub(b,a))) for a,b in zip(pts,pts[1:])]
    result=[]
    for i in range(len(pts)):
        v=vectors[max(0,i-1)];u=vectors[min(i,len(vectors)-1)]
        side=norm(cross(add(v,u),Y))
        result.append(mul(side,1/max(.6,dot(side,cross(v,Y)))))
    return result
def orient_y(p):
    return dot(cross(sub(p[1],p[0]),sub(p[2],p[0])),Y)
def rim(center,rx,rz,c):
    x,z=center
    return [(x+u,z+v) for u,v in ((-rx,-rz+c),(-rx+c,-rz),(rx-c,-rz),(rx,-rz+c),(rx,rz-c),(rx-c,rz),(-rx+c,rz),(-rx,rz-c))]
def scan_union(polys):
    # 将相连的石坪与廊路做平面并集，按顶点和边交点水平切条，消除叠面。
    edges=[]
    ys=set()
    for poly in polys:
        for (x1,y1),(x2,y2) in zip(poly,poly[1:]+[poly[0]]):
            if abs(y2-y1)<1.e-6:continue
            a=(x2-x1)/(y2-y1);b=x1-y1*a
            edges.append((min(y1,y2),max(y1,y2),a,b))
            ys.update((y1,y2))
    for e,f in itertools.combinations(edges,2):
        if max(e[0],f[0])>=min(e[1],f[1]) or abs(e[2]-f[2])<1e-8:continue
        y=(f[3]-e[3])/(e[2]-f[2])
        if max(e[0],f[0])<y<min(e[1],f[1]):ys.add(y)
    ys=sorted(set(round(y,6) for y in ys))
    def val(e,y):return e[2]*y+e[3]
    for a,b in zip(ys,ys[1:]):
        if b-a<.00003:continue
        y=(a+b)*.5
        segments=[]
        for poly in polys:
            rows=[]
            for (x1,y1),(x2,y2) in zip(poly,poly[1:]+[poly[0]]):
                if min(y1,y2)<y<max(y1,y2):
                    slope=(x2-x1)/(y2-y1)
                    rows.append((0,0,slope,x1-y1*slope))
            rows.sort(key=lambda e:val(e,y))
            for i in range(0,len(rows)-1,2):segments.append(rows[i:i+2])
        segments.sort(key=lambda r:val(r[0],y))
        merged=[]
        for left,right in segments:
            if not merged or val(left,y)>val(merged[-1][1],y)+.00005:
                merged.append([left,right])
            elif val(right,y)>val(merged[-1][1],y):
                merged[-1][1]=right
        for left,right in merged:
            yield [(val(left,a),0,a),(val(right,a),0,a),(val(right,b),0,b),(val(left,b),0,b)]

class Way:
    def __init__(self):
        self.chunks={}
        self.faces=[]
        self.blocks=[]
        self.props=[]
        self.stories=[]
        self.courts=[]
        self.gates={}
        self.paths={}
        self.views=[]
        self.walls=[]
        self.guides=[]
        self.hubs=[]
        self.poly=[]
        self.detail=[]
        self.hub_arms=defaultdict(list)
        self.catalog=json.loads((OUT/'44_catalog.json').read_text(encoding='utf8'))
    def space(self,p,kind='terrace',global_=False):
        k=(int(p[0]//128),int(p[2]//128),kind) if not global_ else (0,0,'shell')
        if k not in self.chunks:self.chunks[k]=Geo(0)
        return self.chunks[k]
    def top(self,pts,mat=ROAD,uv=None,geo=None):
        g=geo or self.space(pts[0])
        if uv is None:uv=[(p[0],p[2]) for p in pts]
        for a,b,c in ((0,1,2),(0,2,3)):
            p=[pts[a],pts[b],pts[c]]
            area=orient_y(p)
            if abs(area)<1e-7:continue
            # 同一张三角表，Godot 为顺时针正面。
            self.faces.append(p if area<0 else [p[0],p[2],p[1]])
            ids=[g.point(pts[i],uv[i],mat) for i in (a,b,c)]
            g.face(*ids,area<0)
    def physical(self,a,b,c,d):
        self.walls.extend(((a,b,c),(a,c,d)))
    def prop(self,code,pos,ang=0,scale=1,tag='',tone=0,hit=True,light=False,extra=False):
        if not code.startswith('44_'):code='44_'+code
        assert code in self.catalog
        s=scale if isinstance(scale,(tuple,list)) else (scale,scale,scale)
        m={"m":code,"p":pos,"a":ang,"s":s}
        if tag:m["id"]=tag
        if tone:m["col"]=tone
        if light:m['light']=True
        if extra:m['extra']=True
        self.props.append(m)
        if hit:
            for q,d,yaw in self.catalog[code]['boxes']:
                center=place(pos,tuple(v*t for v,t in zip(q,s)),turn(ang))
                size=tuple(v*t for v,t in zip(d,s))
                self.blocks.append([center,size,ang+yaw,code])
        return m
    def rock_wall(self,p,q,axis,y,h=3):
        s1=add(p,mul(axis,y));s2=add(q,mul(axis,y))
        self.physical(s1,s2,add(s2,mul(Y,h)),add(s1,mul(Y,h)))
    def path(self,name,pts,w=3.26,cut=True):
        self.paths[name]=pts
        if not cut:return
        for a,b in zip(pts,pts[1:]):
            u=norm(planar(sub(b,a)));v=mul(cross(u,Y),w)
            self.poly.append([(p[0],p[2]) for p in (add(a,v),add(b,v),sub(b,v),sub(a,v))])
        for p in pts[1:-1]:
            self.poly.append([(p[0]+w*cos(i*pi/6),p[2]+w*sin(i*pi/6)) for i in range(12)])
    def desk(self):
        self.poly.append(rim((0,4.25),12.66,9.75,1.28))
        for _,x,z,_,_,_ in COURTS:
            self.poly.append(rim((x,z),14,14,1.93))
        def link(name,coords,w=3.35):
            self.path(name,[ground(x,z) for x,z in coords],w)
        link('west_home',[(0,0),(-10,0),(-21,1),(-34,-5),(-40,-12),(-47,-12),(-58,-12),(-68,-12),(-75,-17),(-79,-23.1)])
        link('east_home',[(0,0),(10,0),(20,3),(33,-1),(42,-10),(47,-12),(68,-12),(76,-18),(79,-23.1)])
        link('north_home',[(0,-41.5),(0,-55.5),(0,-69.5),(0,-79)])
        link('south_home',[(0,8),(0,14),(-3,30),(3,44),(5,53),(2,62)])
        link('ring_12',[(10.5,-55.5),(17,-52),(36,-40),(46,-33),(47,-23.1)])
        link('ring_23',[(47,-23.1),(47,-12),(49,1),(60,14),(63,28)])
        link('ring_34',[(63,28),(58,42),(46,49),(40,55),(30,55)])
        link('ring_45',[(30,55),(18,55),(2,62),(-10,57),(-19,51),(-29,51)])
        link('ring_56',[(-29,51),(-39,51),(-50,46),(-60,38),(-60,28)])
        link('ring_67',[(-60,28),(-58,16),(-54,5),(-47,-12),(-47,-23.1)])
        link('ring_78',[(-47,-23.1),(-47,-34),(-40,-47),(-39,-61),(-49,-61)])
        link('ring_81',[(-49,-61),(-38,-61),(-29,-64),(-19,-58),(-11.36,-55.5)])
        link('garden_return',[(0,-45.5),(-10,-45.5),(-22,-43.5),(-40,-47)])
        link('garden_short',[(0,-45.5),(10,-45.5),(20,-44.2),(36,-40)])
        for i,(_,x,z,a,_,_) in enumerate(COURTS):
            deck=(x,0,z)
            self.path('court_'+str(i),[place(deck,p,turn(a)) for p in ((0,0,10),(0,0,5.55),(0,0,0),(0,0,-5.72),(0,0,-10))],cut=False)
        # 所有铺装为互不重叠的并集。竖向石岸只出现在外轮廓。
        surf=list(scan_union(self.poly))
        for pts in surf:
            self.top(pts)
            for a,b in ((pts[0],pts[3]),(pts[1],pts[2])):
                self.space(a).quad(a,b,sub(b,(0,3.86,0)),sub(a,(0,3.86,0)),ASH)
        # 补足沿 X 正轴的水平岸段，排除连接的桥头。
        boundary=defaultdict(list)
        for pts in surf:
            for a,b in ((pts[0],pts[1]),(pts[3],pts[2])):
                boundary[round(a[2],5)].append([round(a[0],5),round(b[0],5)])
        for z,segs in boundary.items():
            xs=sorted(sum(segs,[]))
            for l,r in zip(xs[::2],xs[1::2]):
                if r-l<.001:continue
                a,b=ground(l,z),ground(r,z)
                self.space(a).quad(a,b,sub(b,(0,3.86,0)),sub(a,(0,3.86,0)),ASH)
    def rail(self,a,b,hit=True):
        direction=planar(sub(b,a));ang=az(direction)-pi/2
        count=max(1,round(length(direction)/2))
        for k in range(count):
            p=mix(a,b,k/count);q=mix(a,b,(k+1)/count)
            c=mix(p,q,.5)
            # 局部 X 对准栏段，抬头角用节点旋转设置，保证坡面连续接触。
            row=self.prop('rail',c,ang,(length(sub(q,p))*.5,1,1),hit=False)
            row['pitch']=atan2(q[1]-p[1],length(planar(sub(q,p))))
            if hit:
                self.blocks.append([add(c,(0,.454,0)),(length(planar(sub(q,p))),.986,.222),ang,'44_rail'])
    def bridge(self):
        self.paths['upper']=BRIDGE
        self.paths['under']=UNDER
        for model,pts,w in (('upper',BRIDGE,1.824),('under',UNDER,1.804)):
            vs=strip(pts)
            run=0
            for i,(a,b) in enumerate(zip(pts,pts[1:])):
                u=vs[i];v=vs[i+1]
                span=length(sub(a,b))
                g=self.space(a)
                def lane(t,r):
                    return mix(add(a,mul(u,r)),add(b,mul(v,r)),t)
                # 石桥身、石缘与可通行平面共用 miter 角点。
                for l,r,m in ((-w,-w+.239,MILK),(-w+.239,w-.239,ROAD),(w-.239,w,MILK)):
                    p=[lane(0,l),lane(1,l),lane(1,r),lane(0,r)]
                    self.top(p,m,[(run,l),(run+span,l),(run+span,r),(run,r)],g)
                for k in (-1,1):
                    p,q=lane(0,w*k),lane(1,w*k)
                    bottom=.373 if model=='upper' else 1.39
                    g.quad(p,q,sub(q,(0,bottom,0)),sub(p,(0,bottom,0)),ASH)
                    if model=='upper':
                        self.rail(lane(0,(w-.107)*k),lane(1,(w-.107)*k))
                        g.cord([sub(p,(0,.138,0)),sub(q,(0,.138,0))],.028,STONE,5)
                    else:
                        g.cord([add(p,(0,.023,0)),add(q,(0,.023,0))],.041,TEA,6)
                        if i!=2:
                            count=max(1,round(span/3.8))
                            for t in range(count):
                                at=mix(p,q,(t+.37)/count)
                                g.rod(at,add(at,(0,.472,0)),.077,OAK,n=7)
                                g.rod(add(at,(0,.417,0)),add(at,(0,.474,0)),.086,BRONZE,n=7)
                if model=='upper':
                    q=[sub(lane(a0,r),(0,.373,0)) for a0,r in ((0,-w),(0,w),(1,w),(1,-w))]
                    g.quad(*q,DARK,mul(Y,-1))
                    self.physical(*q)
                    # 伸缩缝与石钉落到渲染剖分，不在桥面另放水平整片。
                    if i in (1,3,6,8):
                        # 墩顶在支点，在石板下藏入约 5 厘米。
                        base=sub(a,(0,4.66,0))
                        self.prop('pier',base,az(u)-pi/2,hit=True)
                run+=span
        self.hubs.append(('44_桥下', (0,-2.4,-23.1)))
        # 岸脚、近景埠石与荷塘
        for s in (-1,1):
            self.rail((s*2.22,0,-5.348),(s*10.976,0,-5.348),hit=True)
            self.rail((s*2.143,0,-41.698),(s*11.976,0,-41.698),hit=True)
        for i in range(-7,8):
            if i%3==0:
                self.prop('mark',(i*1.19,-.103,-3.925),hit=False,extra=True)
        self.water_plane(-105,-112,111,97,-2.817,6)
        self.prop('skiff',(10.671,-3.088,-12.441),-.38,hit=False)
        for loc in ((-7,-11),(-10,-31),(10,-33),(16,-17),(-24,-13),(26,-31),(-4,-35),(4,-11),(12,-27),(-17,-28)):
            for j in range(13):
                a=j*2.4; r=.94*sqrt(j)
                x,z=loc[0]+r*cos(a),loc[1]+r*sin(a)
                if abs(z+23.1)<2.62 or abs(x)<3.23:continue
                self.prop('lily',(x,-2.835,z),a,R.uniform(.75,1.42),hit=False,extra=True)
                if (j+1)%4==0:self.prop('lotus',(x+.063,-2.869,z+.07),a+.16,R.uniform(.833,1.31),hit=False,extra=True)
        for p in ((-11,-6.3),(-10.5,-6.59),(8.22,-6.18),(9.41,-6.854),(-6,-40.22),(9.41,-40.2)):
            self.prop('reed',(p[0],-2.922,p[1]),p[1],1.26,hit=False)
    def water_plane(self,x1,z1,x2,z2,y,step=5):
        nx=round((x2-x1)/step);nz=round((z2-z1)/step)
        g=self.space(ground(x1,z1),'water')
        g.grid([[(x1+(x2-x1)*i/nx,y,z1+(z2-z1)*j/nz) for i in range(nx+1)] for j in range(nz+1)],CEL,(x2-x1,z2-z1))
    def seam(self,code):
        c,out,along,name=SEAMS[code]
        def at(t,r,h):
            return add(add(sub(c,mul(out,t)),mul(along,r)),mul(Y,h))
        g=self.space(c,'collar')
        rings=[]
        for d in (0,16,31):
            rings.append([at(d,r,h) for r,h in SECTION])
        # 末 16 米严格沿冻结截面。延长段的地坪由道路生成。
        for a,b in zip(rings,rings[1:]):
            for i in range(6):
                g.quad(a[i],a[i+1],b[i+1],b[i],ROCK)
                self.physical(a[i],a[i+1],b[i+1],b[i])
        for r in (-6,-3,0,3):
            self.top([at(0,r,0),at(0,r+3,0),at(16,r+3,0),at(16,r,0)],ASH,geo=g)
        for r in (-6,6):
            # 外段的绳幡可撤，其余侧壁保持。
            self.blocks.append([at(8,r+(-.08 if r<0 else .08),3.48),(.16,6.96,16) if out[2] else (16,6.96,.16),0,'44_拱壁'])
        stop=at(10,0,0)
        self.prop('stop',stop,az(out),1,'stop_'+code,hit=False)
        self.gates[code]={"center":c,"out":out,"axis":along,"deck":[at(0,r,0) for r in (-6,-3,0,3,6)],
                          "normals":[Y]*5,"section":rings[0],"inner":rings[1],"ground":"deep_slate_01",
                          "name":name,"stop":stop,"turn":at(12.34,0,0)}
        self.paths[code].append(at(12.34,0,0))
        for s in (-1,1):
            self.prop('beacon',at(19,s*4.385,0),light=True)
            self.prop('lantern',at(22,s*3.688,9.064),hit=False)
    def highway(self,code,control,seed):
        is_gate=code in SEAMS
        # 冻结口前最后两段不用曲线插值，末段路心为常高。
        pts=curve(control[:-2] if is_gate else control,13.5)
        if is_gate:
            for p in control[-2:]:
                a=pts[-1];n=round(length(sub(p,a))/13)
                pts.extend(mix(a,p,j/n) for j in range(1,n+1))
        vs=strip(pts)
        self.paths[code]=pts
        rng=random.Random(seed)
        w0=[3.475+.364*sin(i*.316+seed)+.126*cos(i*.559) for i in range(len(pts))]
        if is_gate:
            # 使用园路末段的真实断面，避免两组不同切向的端帽在急弯里留下缺口。
            incoming=self.paths[{'D43_44':'west_home','D44_45':'east_home','D39_44':'north_home'}[code]]
            assert incoming[-1]==pts[0]
            vs[0]=norm(cross(planar(sub(incoming[-1],incoming[-2])),Y))
            w0[0]=3.35
            w0[-5:]=[4.25,4.837,5.415,6,6]
        # 岔口的三条来路都切掉最后一段，以同高断面交给唯一的汇合坪。
        # 禁止把两条有坡度的通行面交叠起来。断面内外四条缝线完全共点。
        cut=set()
        for junction in FORKS:
            if junction not in pts:continue
            k=pts.index(junction)
            for j in (k-1,k+1):
                if not 0<=j<len(pts):continue
                p=pts[j]
                pts[j]=(p[0],junction[1],p[2])
                w=w0[j]
                self.hub_arms[junction].append([add(pts[j],mul(vs[j],offset)) for offset in (-w,-w+.412,w-.412,w)])
                cut.add(min(j,k))
        distances=[0.]
        land=[]
        for i,(a,u,w) in enumerate(zip(pts,vs,w0)):
            if i:distances.append(distances[-1]+length(sub(a,pts[i-1])))
            delta=distances[i];shape={}
            for s in (-1,1):
                shore_sign=1 if seed%2 else -1
                if s==shore_sign:
                    section=[(w,0),(w+.49,-.112),(w+2.022,-1.654),(w+7.04,-3.684),(w+14.5,-4.001),(w+22,1.408+.84*sin(delta*.09)),(w+37,15+9*sin(delta*.026)),(w+66,36+18*cos(delta*.04))]
                else:
                    section=[(w,0),(w+.483,-.08),(w+1.97,.587),(w+3.923,1.474+1.02*cos(delta*.1)),(w+7.5,6.18+2.41*sin(delta*.11)),(w+11,16.02+4.11*cos(delta*.034)),(w+24,21+11*sin(delta*.016)),(w+62,45+23*cos(delta*.02))]
                shape[s]=[add(add(a,mul(u,s*r)),mul(Y,h)) for r,h in section]
            land.append(shape)
        for i,(a,b) in enumerate(zip(pts,pts[1:])):
            if i in cut:continue
            run=distances[i];span=distances[i+1]-run
            center=mix(a,b,.5); g=self.space(center,'lane')
            fork=min(length(sub(center,vv)) for vv in FORKS)
            u,v=vs[i],vs[i+1]; w1=w0[i];w2=w0[i+1]
            def left(p,v,r):return add(p,mul(v,r))
            def band(aa,ab,ba,bb,m):
                self.top([left(a,u,aa),left(b,v,ba),left(b,v,bb),left(a,u,ab)],m,[(run,aa),(run+span,ba),(run+span,bb),(run,ab)],g)
            if is_gate and i>=len(pts)-3:
                band(-w1,w1,-w2,w2,ASH)
            else:
                band(-w1,-w1+.412,-w2,-w2+.412,STONE)
                band(-w1+.412,w1-.412,-w2+.412,w2-.412,ROAD)
                band(w1-.412,w1,w2-.412,w2,MILK)
            if i not in (0,len(pts)-2):
                for s in (-1,1):
                    # 两种断面，低侧回水形成砂砾岸，高侧风化带接入断崖。
                    shore=(s==(1 if seed%2 else -1))
                    row,nextrow=land[i][s],land[i+1][s]
                    bank=self.space(center,'bank')
                    if not (i<3 and is_gate) and (not is_gate or i<len(pts)-4) and fork>72:
                        for j in range(7):
                            mat=(GRIT,MOSS,GRIT,ASH,ROCK,ROCK,ROCK)[j]
                            p,q,r,t=row[j],nextrow[j],nextrow[j+1],row[j+1]
                            d=length(sub(p,t))
                            bank.quad(p,q,r,t,mat,Y,[(run,0),(run+span,0),(run+span,d),(run,d)])
                        if shore:
                            near=add(a,mul(u,s*(w1+3.14)));far=add(a,mul(u,s*(w1+18.15)))
                            nn=add(b,mul(v,s*(w2+3.14)));ff=add(b,mul(v,s*(w2+18.15)))
                            self.space(center,'water').quad(*[sub(h,(0,2.204,0)) for h in (near,nn,ff,far)],CEL,Y)
                    if i%5==0 and i>1 and (not is_gate or i<len(pts)-5):
                        loc=mix(row[1],nextrow[1],rng.uniform(.16,.72))
                        self.prop('shore',loc,az(sub(b,a))-.5*pi,rng.uniform(.85,1.67),hit=False,extra=True)
                    if i%9==(seed+s)%9 and i>4 and fork>28 and (not is_gate or i<len(pts)-7):
                        q=mix(row[2],nextrow[2],.56)
                        self.prop('reed' if shore else 'bamboo',sub(q,(0,.134,0)),rng.random()*6.28,rng.uniform(.85,1.37),hit=False,extra=True)
                    if i%13==(seed+s)%13 and i>2 and fork>72 and (not is_gate or i<len(pts)-6):
                        q=mix(row[5],nextrow[5],.51)
                        self.prop('crag',sub(q,(0,1.9,0)),rng.random()*6.28,(2.5,rng.uniform(1.3,3.5),2.67),hit=False)
            if i>2 and i%4==1 and fork>15 and (not is_gate or i<len(pts)-5):
                side=1 if (i//4)%2 else -1
                p=mix(left(a,u,(w1-.453)*side),left(b,v,(w2-.453)*side),.5)
                self.prop('beacon',p,0,light=(i%12==1))
                self.guides.append([code,p,az(sub(b,a))])
            if i>7 and i%21==seed%21 and i<len(pts)-8 and fork>20:
                # 沿线观岩凹龛，灯座与木柱落在本段断面。
                p=mix(a,b,.52)
                yaw=az(sub(b,a))
                self.prop('moon',p,yaw,1.056)
                self.prop('windbell',add(p,(1.63,3.454,.048)),yaw,1.12,hit=False)
            if i>8 and i%27==(seed+5)%27 and i<len(pts)-8 and fork>20:
                p=mix(left(a,u,w1-.894),left(b,v,w2-.894),.5)
                self.prop('sign',p,az(sub(b,a))+.5*pi,.84)
        if is_gate:self.seam(code)
    def join_crossings(self):
        assert len(self.hub_arms)==len(FORKS)
        for hub,arms in self.hub_arms.items():
            assert len(arms)==3
            g=self.space(hub,'lane')
            def bearing(v):return atan2(v[2]-hub[2],v[0]-hub[0])
            ring=sorted([v for arm in arms for v in arm],key=bearing)
            for a,b in zip(ring,ring[1:]+ring[:1]):
                assert 0<(bearing(b)-bearing(a))%tau<pi
                body=any(a in arm and b in arm for arm in arms)
                if body:
                    self.top([hub,a,b,hub],ROAD if length(sub(a,b))>1 else STONE,geo=g)
                else:
                    # 侧岸有连续石唇，碑亭交会处与道路使用同一块面。
                    c,d=mix(hub,a,.952),mix(hub,b,.952)
                    self.top([hub,c,d,hub],ROAD,geo=g)
                    self.top([c,a,b,d],STONE,geo=g)
                    g.quad(a,b,sub(b,(0,5.2,0)),sub(a,(0,5.2,0)),ASH)
            self.hubs.append(('44_接道坪',hub))
    def chamber(self):
        # 地海顶壳为真实多层岩棚。按冻结口挖缺，不沿每个加载单元砌壁。
        g=self.space(O,'shell',True)
        rng=random.Random(4411)
        n=48
        for j in range(n):
            for i in range(n):
                def knot(i,j,up):
                    x=(i-n/2)*4096/n;z=(j-n/2)*4096/n
                    if up:
                        h=78+17*sin(x*.005+z*.002)+12*cos(z*.0081)+8*sin(i*.64+j*3.214)
                        # 天井玉轮的两条吊链没入顶壳。
                        h=mix((0,78,0),(0,h,0),min(1,hypot(x-22,z+108)/179))[1]
                    else:
                        h=-134+11*sin(x*.005+z*.004)+9*cos(z*.003)
                    return (x,h,z)
                for up in (True,False):
                    pts=[knot(a,b,up) for a,b in ((i,j),(i+1,j),(i+1,j+1),(i,j+1))]
                    g.quad(*pts,ROCK if up else DARK,mul(Y,-1) if up else Y)
        for out,axis,fixed,id_ in ((mul(X,-1),Z,(-2048,0,0),'D43_44'),(X,Z,(2048,0,0),'D44_45'),(mul(Z,-1),X,(0,0,-2048),'D39_44'),(Z,X,(0,0,2048),'')):
            loc=dot(axis,SEAMS[id_][0]) if id_ else 0
            for lo,hi in ([(-2048,loc-6),(loc+6,2048)] if id_ else [(-2048,2048)]):
                a=add(fixed,mul(axis,lo));b=add(fixed,mul(axis,hi))
                pts=[add(p,mul(Y,y)) for p,y in ((a,-158),(a,119),(b,119),(b,-158))]
                g.quad(*pts,ROCK,mul(out,-1));self.physical(*pts)
            if id_:
                c=SEAMS[id_][0]
                for (u,h),(v,k) in zip(SECTION[1:5],SECTION[2:6]):
                    p=add(c,add(mul(axis,u),mul(Y,h)));q=add(c,add(mul(axis,v),mul(Y,k)))
                    # 封岩上缘与相邻外壁共用本地 +119 米。按各口相对高度抬升会使西口越出制作层。
                    pts=[p,q,(q[0],119,q[2]),(p[0],119,p[2])]
                    g.quad(*pts,ROCK,mul(out,-1));self.physical(*pts)
                p,q=add(c,mul(axis,-6)),add(c,mul(axis,6))
                pts=[p,q,sub(q,(0,99,0)),sub(p,(0,99,0))]
                g.quad(*pts,ROCK,mul(out,-1));self.physical(*pts)
        self.prop('crown',(19,43,-108),-.124,1.036,'crown',hit=False)
        # 中庭外缘起伏的近中景岩岸。保留长路开口，南壁较高。
        for i in range(36):
            a=i*tau/36
            if abs(sin(a))<.287 or abs(cos(a))<.264:continue
            if a>pi and abs(cos(a))<.4:continue
            p=((106+12*sin(13*a))*cos(a),-10.36,(111+23*cos(5*a))*sin(a))
            self.prop('crag',p,1.4-a,(rng.uniform(2.37,4.7),rng.uniform(2.5,7.8),rng.uniform(2.2,4.9)),hit=False)
        # 承接石埠和沿途转角的深层岩台，低于全部通行层。
        def apron(c,r,h,depth,n=18):
            p,q=c[0],c[2]
            field=self.space(c,'butte')
            rows=[]
            for k in range(4):
                points=[]
                for j in range(n+1):
                    a=tau*j/n
                    radius=r*(1+.064*cos(5*a)+.074*sin(3*a))*(1+.17*k+.051*sin(k*1.71+a))
                    points.append((p+radius*cos(a),h-(0,.12,.378,1)[k]*depth,q+radius*sin(a)))
                rows.append(points)
            field.grid(rows,ROCK,(r*tau,depth),True)
            field.fan(rows[0][:-1],DARK,Y)
        apron(O,139,-5.183,164)
        for p in (WEST[7],EAST[6],NORTH[6],NORTH[9]):
            apron(p,85,p[1]-4.146,125)
        for key,pts in self.paths.items():
            if key not in list(SEAMS)+['link_w','link_e']:continue
            for j,(a,b) in enumerate(zip(pts,pts[1:])):
                if j>=len(pts)-2 and key in SEAMS:continue
                g=self.space(a,'butte')
                u=norm(cross(sub(b,a),Y))
                for s in (-1,1):
                    p,q=add(a,mul(u,s*3.34)),add(b,mul(u,s*3.34))
                    g.quad(sub(p,(0,.33,0)),sub(q,(0,.33,0)),sub(add(q,mul(u,s*8)),(0,11.56,0)),sub(add(p,mul(u,s*8)),(0,11.56,0)),ROCK)
    def garden(self,num):
        name,x,z,a,flavor,line=COURTS[num]
        pos=(x,0,z); A=turn(a)
        def at(p):return place(pos,p,A)
        def put(code,x,y,z,angle=0,s=1,key='',tone=0,hit=True,**kw):
            return self.prop(code,at((x,y,z)),angle+a,s,key,tone,hit,**kw)
        # 正中与后扉贯通，两扇分别向内旋转，合页离柱外缘 10 毫米以上。
        put('hall',0,0,0,key='hall_'+str(num),tone=num)
        put('roof',0,3.981,0,key='roof_'+str(num),tone=num,hit=False)
        put('curtain',0,2.766,4.197,key='drape_'+str(num),tone=num,hit=False)
        put('screen',-3.244,0,-1.851,key='screen_'+str(num),tone=num)
        put('prep',3.297,0,-1.727,key='prep_'+str(num))
        put('basket',4.039,.891,-1.712,hit=False)
        put('mold',3.186,.929,-1.688,key='mold_'+str(num),hit=False)
        put('jar',2.49,.891,-1.871,hit=False)
        put('mill',4.99,0,-2.915,-.527)
        put('vase',-4.85,0,2.297,.281,1.22,hit=False)
        put('windbell',-5.09,3.759,5.079,s=.847,key='bell_'+str(num),hit=False)
        for sign in (-1,1):
            k=str(num)+'_'+('l' if sign<0 else 'r')
            put('casement',sign*4.62,.024,4,0 if sign<0 else pi,key='window_'+k,tone=num,hit=False)
            put('lantern',sign*1.872,3.645,4.563,key='lamp_'+k,tone=num,hit=False,light=(sign<0))
            put('beacon',sign*6.846,0,6.012,light=False)
        # 16 个非重复构图，视点一正一反。可在同一扇窗两侧切换方向。
        kind=('借景','框景','漏景','障景')
        left=-1 if num%2==0 else 1
        views=[]
        for j,(depth,look) in enumerate(((5.817,-3.664),(2.218,10.496))):
            eye=at((3.319*left,1.518,depth))
            target=at((3.319*left,1.518,look))
            v={'title':name+' · '+kind[(2*num+j)%4],'pos':eye,'target':target,'court':num,'outside':j==0,'side':left}
            self.views.append(v);views.append(len(self.views)-1)
        self.courts.append({"name":name,"p":pos,"yaw":a,"flavor":flavor,"door":at((0,0,4)),
            "cook":at((3.283,.93,-1.727)),"approach":at((3.298,0,-.419)),"views":views})
        # 屏后实景与不同园子的标志性来历。
        bg=('plum','stone','plum','bamboo','willow','stone','bamboo','plum')[num]
        put(bg,-3.296,0,-7.212,.42*num,.85+.075*(num%3))
        put(('stone','plum','bamboo','willow','stone','plum','willow','bamboo')[num],3.474,0,8.027,-.22*num,.854)
        put('wall',-6.068,0,11.865 if num!=2 else 9.014,s=.86,tone=num)
        put('wall',6.068,0,-11.93,pi,.899,tone=num)
        # 园席独立可摆放，案、盘、足共用米制基准。
        put('feast',-8.919,0,-.987,pi*.5,1,'table_'+str(num),tone=num)
        put('bench',-8.001,0,-2.131,pi*.5)
        put('bench',-9.929,0,.114,pi*.5)
        put('tea',-9.21,.805,-1.925,hit=False)
        put('cup',-8.94,.805,-1.814,hit=False)
        put('tray',-8.877,.805,-.027,.5*pi,hit=False)
        put('vase',-8.944,.827,.022,s=.831,hit=False)
        # 散置在外廊的近景，不把主要视线穿成同一个模版。
        specialties=[
            [('jar',-2.037,6.591,1.84),('stone',8.17,-7.547,1.431)],
            [('bowl',-5.197,7.883,.893),('bamboo',7.973,1.861,1.158)],
            [('plum',8.13,3.876,1.23),('stone',-8.875,7.499,1.016)],
            [('bamboo',8.17,-5.136,.824),('bamboo',8.277,4.705,1.011)],
            [('tea',-4.152,6.811,1.818),('bowl',8.11,-3.391,1.16)],
            [('gong',7.888,4.416,.874),('plum',-8.311,8.375,.82)],
            [('stone',8.771,7.163,1.038),('bowl',8.17,-2.383,1.25)],
            [('mill',8.286,-7.68,1.03),('willow',-7.911,7.155,.716)]]
        for code,xx,zz,s in specialties[num]:
            put(code,xx,0,zz,num*.39,s)
            if code=='bowl':put('lotus',xx,.632*s,zz,0,s,hit=False)
        for j in range(4):
            put('shore',7.907 if j%2 else -6.654,0,(-8.067,-6.115,7.442,8.438)[j],j+num*.417,.73,hit=False,extra=True)
        self.stories.append([at((-7.423,1.,-.75)),name+' · '+flavor,line])
    def entry(self):
        # 半径四米外的第一个采集点。盆体环足接地，莲梗深植水中。
        # 将整缸连同莲房向西退 0.64 米，为四米安全圆留足胶囊半径。
        self.prop('bowl',(-3.318,0,-4.294),0,.949,'harvest_bowl')
        self.prop('pod',(-3.328,.193,-4.218),0,.97,'pod',hit=False)
        self.prop('lotus',(-3.634,.602,-4.429),.874,.839,'bloom',hit=False)
        self.prop('lily',(-3.121,.629,-4.614),1.23,.579,hit=False)
        self.prop('lily',(-3.525,.613,-4.043),.231,.457,hit=False)
        self.prop('beacon',(2.773,0,-4.457),-.38,1,'pin',light=True)
        self.prop('gong',(-2.528,0,8.116),.473,1,'gong')
        self.prop('sign',(2.381,0,8.935),-.513,1,'way_home')
        self.prop('feast',(7.916,0,4.354),0,1,'table_home')
        for x,z in ((6.979,5.352),(8.907,5.442),(8.906,3.393)):
            self.prop('bench',(x,0,z))
        self.prop('tray',(7.049,.805,4.358),pi*.5,.91,hit=False)
        self.prop('tea',(7.043,.82502,4.254),-.624,.85,hit=False)
        self.prop('cup',(9.073,.805,4.615),0,1,hit=False)
        self.prop('cup',(9.058,.805,4.046),0,1,hit=False)
        self.prop('lantern',(8.873,4.10,4.311),0,1,'home_lamp',hit=False,light=True)
        self.prop('pavilion',(8.873,0,4.311),0,1,'home_roof')
        self.prop('willow',(-8.172,0,-3.791),-.462,1.191)
        self.prop('stone',(-6.618,0,-4.423),-1.264,1.147)
        self.prop('plum',(8.988,0,-3.677),1.083,1.104)
        self.prop('wall',(-7.144,0,5.726),-.087,1.029)
        self.prop('bamboo',(-9.293,0,6.733),-1.891,1.157)
        self.prop('beacon',(-9.74,0,4.903),0,.841,light=True)
        self.prop('moon',(0,0,12.667),0,1,'return_moon')
        for j,(x,z,a) in enumerate(((-6,-4.91,1.87),(-8.26,-4.691,3.672),(9.021,-4.443,1.398),(-8.74,5.209,.147),(-5.344,5.176,-.201),(9.56,5.925,.461))):
            self.prop('shore',(x,0,z),a,.828,hit=False,extra=True)
        # 石埠边缝，收边石料，金线点到为止。
        g=self.space(O,'entry')
        for x in (-10.261,-4.964,5.163,10.582):
            for j in range(3):
                g.box((x+.984*(j-1),.014,-5.192),(.972,.028,.558),ASH,.012)
        for s in (-1,1):
            g.box((1.794*s,.002,3.412),(.076,.004,15.39),DARK,.002)
            g.box((1.779*s,.0048,3.412),(.008,.0018,15.386),BRONZE)
        for j in range(42):
            angle=j*2.39996
            xx,zz=R.choice(((-7.7,-3.24),(8.411,-2.974),(-6.42,4.92)))
            x,z=xx+R.uniform(-1.66,1.75),zz+R.uniform(-.936,.831)
            g.leaf((x,.008,z),(.094*cos(angle),.012,.094*sin(angle)),.035,PETAL if j%2 else ROSE,.01,.276)
        self.stories.extend([
            [(-6.159,1.,-3.221),'雨脚停在袖边','湖石的孔里卡着半枚莲衣。小莲子说，风替它掀开了外套。'],
            [(7.482,1.,4.901),'空着的一副茶盏','茶娘把杯口朝着来路，让晚到的人也知道有人等。'],
            [(-1.853,1.,7.447),'回声的份量','敲一下留客，敲两下送行。钟腹的细金线被旧木槌磨暗了。'],
            [(8.327,-1.43,-23.1),'船家留桨','桥下的水纹正往西去。船家把最后一把桨留给归来的采莲人。'],
            [(0,1.,-45.5),'窗里还有一重园','老匠人把后墙让给一枝梅。站在屏前，枝梢才完整。']])
        self.paths['return']=[(0,0,0),(0,0,8)]
    def avenues(self):
        for name in ('ring_12','ring_23','ring_34','ring_45','ring_56','ring_67','ring_78','ring_81','west_home','east_home','south_home','garden_return','garden_short'):
            pts=self.paths[name]
            for i,(a,b) in enumerate(zip(pts,pts[1:])):
                v=norm(sub(b,a));span=length(sub(b,a))
                count=round(span/6.3)
                if count<1:continue
                for k in range(count):
                    p=mix(a,b,(k+.5)/count)
                    # 路口允许掉头，廊节只进直道，留开主视线。
                    if abs(p[0])<15.5 and -7.01<p[2]<16:continue
                    if min(max(abs(p[0]-x),abs(p[2]-z)) for _,x,z,_,_,_ in COURTS)<15.73:continue
                    if name in ('garden_short','garden_return'):continue
                    if name in ('ring_45','south_home') and abs(p[0]-2)<7 and p[2]>54.5:continue
                    if name=='ring_78' and abs(p[2]+47)<6.2:continue
                    if name=='ring_12' and p[0]>24.3:continue
                    yaw=az(v)
                    self.prop('walk',p,yaw,(1,1,min(1.15,span/count/6.108)))
                    q=add(p,mul(cross(v,Y),1.93))
                    self.prop('lantern',add(q,(0,3.288,0)),yaw,.761,hit=False)
                    if i%2==1:
                        self.prop('shore',add(p,mul(cross(v,Y),2.836)),yaw+pi/2,.895,hit=False,extra=True)
        for p,a in (((0,0,-75.25),0),((-72.621,0,33.72),0),((77.025,0,20.82),.51)):
            self.prop('moon',p,a)
        for u in (-1,1):
            self.prop('beacon',(u*2.38,0,-70.43),0,light=True)
            self.prop('beacon',(u*2.089,0,-43.684),0,light=True)
        self.prop('pavilion',(-.522,0,32.571),-.113,1.058)
        self.prop('stone',(2.17,0,32.71),.667,.796)
    def write(self):
        require_working_files(OUT/'44_ground.m44',OUT/'44_plan.json')
        segments=[]
        print('地坪三角',len(self.faces),'固定盒',len(self.blocks),'陈设',len(self.props),'叙事',len(self.stories),'视点',len(self.views))
        with (OUT/'44_ground.m44').open('wb') as stream:
            stream.write(b'M44T')
            for (ix,iz,key),g in self.chunks.items():
                if not g.v:continue
                blob,rec=g.packed()
                rec.update(offset=stream.tell(),compressed=len(blob),water=key=='water',kind=key)
                stream.write(blob)
                segments.append(rec)
            section=[]
            for faces in (self.faces,self.walls):
                # 先转到引擎的单精度，再与 Geo.arrays 用同一面积门槛。避免两点量化到同一处的零面积碰撞。
                xyz=np.asarray(faces,dtype='<f4')
                normal=np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0])
                data=xyz[np.sum(normal*normal,axis=1)>1.e-19].tobytes()
                compressed=zlib.compress(data,6)
                section.append([stream.tell(),len(data),len(compressed)])
                stream.write(compressed)
        survey={"chunks":segments,"props":self.props,"boxes":self.blocks,"gates":self.gates,"courts":self.courts,"stories":self.stories,
                "paths":self.paths,"views":self.views,"collision":section,"hubs":self.hubs,"guide":self.guides,"start":AREA}
        def trim(x):
            if isinstance(x,float):return round(x,6)
            if isinstance(x,(tuple,list)):return [trim(y) for y in x]
            if isinstance(x,dict):return {i:trim(z) for i,z in x.items()}
            return x
        (OUT/'44_plan.json').write_text(json.dumps(trim(survey),ensure_ascii=False,separators=(',',':')),encoding='utf8')
        print('市廊与步道数据块',len(segments),'地景三角',sum(m["triangles"] for m in segments))
        for k in list(SEAMS)+['link_w','link_e']:
            path=self.paths[k]
            print(k,'导线米数（非实走）',round(sum(length(sub(b,a)) for a,b in zip(path,path[1:])),3))
        print('未作静态布置',set(self.catalog)-set(v['m'] for v in self.props))
def build():
    w=Way()
    w.desk()
    w.bridge()
    w.entry()
    for i in range(8):w.garden(i)
    w.avenues()
    for seed,(k,c) in enumerate(zip(list(SEAMS)+['link_w','link_e'],(WEST,EAST,NORTH,WEST_LINK,EAST_LINK))):
        w.highway(k,c,781+seed)
    w.join_crossings()
    w.chamber()
    w.write()
if __name__=='__main__':build()
