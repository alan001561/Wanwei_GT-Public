"""城市放样。设计坐标以出生点为零，导出时只给区内子树一次局部偏移。"""
from kits import *
import collections

def P(x,z,y=0):return (x,y,z)
def point(p,x,z,y=0,a=0):return add(p,rot(P(x,z,y),a))
def rnd(values):return [round(float(v),6) for v in values]
def mi(p,q):return mix(p,q,.5)
def turn(d):return atan2(d[0],d[2])

class Plan:
    def __init__(self):
        self.instances=[];self.paths={};self.pads=[];self.boxes=[];self.sites={};self.blocks=[];self.markers={};self.notes={};self.catalog={};self.layers={};self.gates={};self.light=[];self.railing=[]
        self.r=random.Random(4103)
    def instance(self,name,p,yaw=0,scale=1,near=64,far=330):
        if isinstance(scale,(float,int)):scale=(scale,scale,scale)
        self.instances.append([name]+rnd([*p,yaw,*scale,near,far]))
    def stock(self,name,mesh,low=None):
        self.catalog[name]=mesh.save(name)
        if low:self.catalog[name+'_lo']=low.save(name+'_lo')
    def put(self,name,mesh,p=ORIGIN,low=None,a=0,near=67,far=416):
        self.stock(name,mesh,low);self.instance(name,p,a,1,near,far)
    def barrier(self,tag,p,dims,yaw=0,base=True):
        if base:p=add(p,(0,dims[1]*.5,0))
        self.boxes.append([tag]+rnd([*p,*dims,yaw]))
    def edge(self,tag,a,b,width=.19,h=1.105):
        d=sub(b,a);self.barrier(tag,mi(a,b),(width,h+abs(d[1]),hypot(d[0],d[2])),turn(d))
    def pad(self,tag,a,b,c,d):self.pads.append([tag]+[rnd(v) for v in (a,b,c,d)])
    def rect(self,tag,x0,z0,x1,z1,y=0):self.pad(tag,P(x0,z0,y),P(x0,z1,y),P(x1,z1,y),P(x1,z0,y))
    def mark(self,key,p):self.markers[key]=rnd(p)
    def site(self,key,name,p,reach,kind,detail='',facing=0):
        self.sites[key]=dict(label=name,p=rnd(p),range=reach,kind=kind,text=detail,yaw=facing)
    def lamp(self,p,radius=6,color='amber',strength=.79):self.light.append([*rnd(p),radius,color,strength])
    def post(self,p,angle=0,lit=False):
        self.instance('lantern',p,angle,near=47,far=195);self.barrier('引路灯',p,(.423,2.379,.423),angle)
        if lit:self.lamp(add(p,(0,1.826,0)),6)
    def gate_arch(self,p,yaw=0,s=1):
        self.instance('portico',p,yaw,s,86,462)
        for side in (-1,1):self.barrier('门柱',point(p,side*2.33*s,0,0,yaw),(1.16*s,4.62*s,1.16*s),yaw)
        self.barrier('额枋',point(p,0,0,4.601*s,yaw),(5.93*s,.69*s,1.428*s),yaw)
    def story(self,key,title,location,note):
        self.notes[key]=dict(title=title,pos=rnd(location),text=note);self.site(key,title,location,3.42,'story',note)
    def end(self):
        manifest=read_kits();self.catalog.update(manifest)
        for row in self.instances:assert row[0] in self.catalog,row[0]
        for row in self.boxes:assert min(row[4:7])>0,row
        info={k:getattr(self,k) for k in ('pads','paths','sites','notes','markers','blocks','gates','light','layers','instances','catalog','boxes')}
        (RUN/'41_city.json').write_text(json.dumps(info,ensure_ascii=False,allow_nan=False,separators=(',',':')),encoding='utf8')
        print('建筑',len(self.blocks),'功能室内',sum(b['indoors'] for b in self.blocks),'故事',len(self.notes),'接缝',len(self.gates),'场地面',len(self.pads),'实体碰撞',len(self.boxes),'放置',len(self.instances),'网格',len(self.catalog))

def read_kits():return json.loads((SRC/'masters/41_母件尺寸与锚点.json').read_text(encoding='utf8'))['models']

# 北线与东线分别在距端点 16 米起保持冻结平面。谷线从两座水道拱下穿过。
ROUTES={
'north':[P(-6,-110),P(-6,-162),P(-38,-246,-1),P(-38,-254,-1),P(-38,-422,-1),P(-38,-439,-1),P(-116,-526,-10),P(-134,-669,-17),P(30,-818,-26),P(166,-894,-33),P(214,-1070,-38),P(117,-1217,-46),P(146,-1403,-51),P(319,-1490,-51),P(528,-1668,-53),P(533,-1810,-58),P(480,-1957,-60),P(480,-1990,-60),P(480,-2032,-60),P(480,-2038,-60)],
'east':[P(98,4),P(177,4),P(240,45,-1.5),P(252,45,-1.5),P(440,45,-1.5),P(457,45,-1.5),P(560,108,-7),P(671,96,-13),P(820,184,-22),P(901,334,-31),P(1089,352,-38),P(1216,443,-43),P(1304,644,-54),P(1428,718,-60),P(1593,653,-61),P(1726,546,-64),P(1850,557,-66),P(1978,736,-72),P(2000,736,-72),P(2032,736,-72),P(2038,736,-72)],
'valley':[P(-115,-36),P(-134,-36),P(-217,-36,-3),P(-312,-140,-14),P(-346,-285,-25),P(-233,-338,-30),P(-38,-338,-31),P(104,-338,-31),P(218,-283,-30),P(346,-173,-32),P(346,45,-33),P(346,221,-31),P(268,344,-24),P(134,430,-17),P(-35,406,-10),P(-55,253,-5),P(-17,167,-3),P(-17,91),P(-17,78)],
'spring':[P(104,-338,-31),P(245,-506,-37),P(384,-619,-38),P(571,-646,-37),P(713,-548,-35),P(731,-363,-31),P(682,-197,-23),P(655,-57,-15),P(671,96,-13)],
'orchard':[P(166,-894,-33),P(303,-845,-36),P(370,-739,-38),P(384,-619,-38)]}
GATES={'north':['D36_41',P(480,-2048,-60),(0,0,-1),X,'北涧'],'east':['D41_42',P(2048,736,-72),X,Z,'东峡']}
SECTIONS=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]

def capstone(city,key):
    gate,center,normal,tangent,label=GATES[key];m=Mesh(42);vectors=[]
    def f(v,h,d):return add(add(mul(tangent,v),mul(UP,h)),mul(normal,-d))
    for i in range(len(SECTIONS)-1):
        a,b=SECTIONS[i:i+2];q=[f(*a,16),f(*b,16),f(*b,0),f(*a,0)]
        m.quad(*q,'slate',.94,aim=sub((0,4,0),f(*a,0)))
        if i==0 or i==5:city.edge('接缝岩壁',add(center,f(a[0]+(-.2 if i==0 else .2),0,16)),add(center,f(a[0]+(-.2 if i==0 else .2),0,0)),.4,7)
    for i in range(4):
        u=-6+i*3;q=[f(u,0,16),f(u,0,0),f(u+3,0,0),f(u+3,0,16)];m.quad(*q,'slate',.99,aim=UP);city.pad(gate,*[add(center,t) for t in q])
    for u in [-6,-3,0,3,6]:vectors.append(rnd(add(center,f(u,0,0))))
    # 内侧灯帘与端点分离，开启时整套退出。
    fence=Mesh();yaw=0 if key=='north' else -pi/2
    for s in [-1,1]:
        fence.box((s*5.22,0,0),(.834,3.122,.914),'foot',1,.065,base=True)
        fence.box((s*5.22,3.126,0),(1.1,.19,1.033),'gold',1,.064)
        fence.ellipsoid((s*5.22,3.475,0),(.326,.553,.33),'light',1,14,6)
    for h in (.399,1.165):
        for j in range(22):
            def q(i):return (-5.416+10.832*i/22,h+.354*(i/11-1)**2,.003)
            fence.beam(q(j),q(j+1),.053,'gold',.93,7,caps=False)
    for i in range(-8,9):
        x=i*.555;y=1.18+.298*(x/5)**2
        fence.quad((x-.196,y,0),(x+.196,y,0),(x+.178,y-.457,.063),(x-.178,y-.457,.063),'cloth' if i%2 else 'malachite',.99,aim=Z)
    city.stock('last_cord',fence) if 'last_cord' not in city.catalog else None
    end=add(center,mul(normal,-10));cord=add(center,mul(normal,-9.34));city.put('seam_'+gate,m,center,far=349)
    city.gates[gate]=dict(center=center,normal=normal,tangent=tangent,pad=vectors,profile=SECTIONS,material='deep_slate_01',stop=end,cord=cord,yaw=yaw,label=label)
    city.site(gate,label+'驿 · 折返',end,3.85,'gate');city.mark(gate,end)

def bridge(city,key,a,b):
    length=norm(sub(b,a));yaw=turn(sub(b,a));span=length/7;rx=span/2-1.463;rise=14.63
    center=mi(a,b)
    def component(low):
        m=Mesh(713);n=9 if low else 23;bev=0 if low else .095
        m.mark('跨峡主拱');mat='limestone' if key=='north' else 'chalk'
        for i in range(8):
            z=(i-3.5)*span
            m.box((0,-26.35,z),(11.63,49.7,2.926),'brick',.876,bev)
            m.box((0,-16.575,z),(12.5,.974,3.41),'foot',.88,bev)
            m.box((0,-37.91,z),(13.409,26.0,4.519),'foot',.86,bev)
            for s in (-1,1):m.box((s*5.866,-25.58,z),(.713,49.9,1.172),'limestone',.82,bev)
            if i==7:continue
            c=z+span*.5
            m.arch((0,-16.07,c),rx,1.01,11.81,mat,n,pi/2,rise/rx)
            for j in range(n):
                def q(u):return (c-(rx+1)*cos(pi*u/n),-16.08+(rx+1)*sin(pi*u/n)*rise/rx)
                (z0,y0),(z1,y1)=q(j),q(j+1)
                for s in (-1,1):m.quad((s*5.734,y0,z0),(s*5.734,y1,z1),(s*5.734,-.423,z1),(s*5.734,-.423,z0),'brick',.94,aim=(s,0,0))
            if not low:
                for side in (-1,1):m.arch((side*5.961,-16.07,c),rx-.087,1.041,.607,'chalk',n,pi/2,rise/rx)
        m.box((0,-.486,0),(12,.941,length),'limestone',.965,bev)
        for s in (-1,1):
            m.box((s*5.626,-.225,0),(1.051,.41,length),'foot',.91)
            m.box((s*5.89,.478,0),(.378,.986,length),'brick',1,bev)
            m.box((s*5.884,1.029,0),(.539,.148,length),'roof',1,.021 if not low else 0)
            m.box((s*3.687,.286,0),(.344,.603,length),'chalk',1,.026 if not low else 0)
            m.quad((s*3.796,.383,-length/2),(s*5.767,.383,-length/2),(s*5.767,.383,length/2),(s*3.796,.383,length/2),'water',.95,aim=UP)
            if not low:
                for k in range(36):
                    z=k*length/35-length*.5
                    m.box((s*5.89,.776,z),(.74,1.605,.677),'chalk',.985,.04)
                    m.box((s*5.89,1.596,z),(.91,.17,.823),'roof',.98,.04)
        return m
    city.put('waterway_'+key,component(False),center,component(True),yaw,142,1110)
    for s in (-1,1):city.barrier('水道槽',point(center,s*4.77,0,0,yaw),(2.504,1.271,length),yaw)
    for i in range(8):city.barrier('水道墩',point(center,0,(i-3.5)*span,-50.96,yaw),(12.524,50.881,3.486),yaw)
    city.layers[key]=[rnd(center),rnd(P(center[0],center[2],-31 if key=='north' else -33))]
    for i in range(1,7):
        for s in (-1,1):city.post(point(center,s*3.374,(i-3.5)*span,0,yaw),yaw,i in (2,5))

def ridge(m,a,b,dir_a,dir_b,high,offset_y=0):
    rng=m.random;d=norm(sub(b,a));n=max(2,int(d/12));former=None
    for j in range(n+1):
        t=j/n;p=mix(a,b,t);s=mix(dir_a,dir_b,t);nudge=rng.random()
        profile=[(0,-.076),(1,.23),(4.357,1.53),(6,4.94),(9.2,12.05),(11.86,14.31),(17.77,21.087),(24,34.571),(39,49.887)] if high else [(0,-.075),(1.374,-.423),(3.98,-3.5),(4.02,-8.483),(7.93,-9.564),(11.21,-21.73),(15.01,-44.1),(24,-75.602)]
        strip=[]
        for k,(dist,y) in enumerate(profile):
            h=1+sin(.053*p[2]+p[0]*.017)*.18+sin(.27*p[0]-.11*p[2])*.097+rng.uniform(-.094,.106)
            v=add(add(p,mul(s,dist*(1.0+rng.uniform(-.122,.131)))),(0,y*h+offset_y,0));strip.append(v)
        if former:
            for i in range(len(strip)-1):
                material=('gravel' if i==0 else 'tuff' if i in (1,4) and nudge<.49 else 'cliff')
                m.quad(former[i],strip[i],strip[i+1],former[i+1],material,rng.uniform(.79,1.057),aim=mul(s,-1 if high else 1))
        former=strip

def trail(city,key,path):
    city.paths[key]=[rnd(t) for t in path];isgate=key in GATES;direction=[];half=6 if isgate else 4.2
    # 分岔处先留 18 米同高平台，避免两片不同坡度的面在岔口交叠。
    flat=[ROUTES['valley'][7],ROUTES['spring'][2],ROUTES['north'][9],ROUTES['east'][7]]
    old=path;path=[old[0]]
    for u,v in zip(old,old[1:]):
        axis=unit((v[0]-u[0],0,v[2]-u[2]))
        if u in flat:path.append(add(u,mul(axis,18.0)))
        if v in flat:path.append(add(v,mul(axis,-18.0)))
        path.append(v)
    for a,b in zip(path,path[1:]):direction.append(unit((b[0]-a[0],0,b[2]-a[2])))
    edges=[]
    for i,p in enumerate(path):
        before=direction[max(0,i-1)];after=direction[min(i,len(direction)-1)];avg=unit(add(before,after));side=mul(cross(UP,avg),1/dot(avg,after));edges.append(side)
    junctions=[ROUTES['valley'][7],ROUTES['spring'][2],ROUTES['north'][9],ROUTES['east'][7]]
    for i,(a,b) in enumerate(zip(path,path[1:])):
        if isgate and i==len(path)-2:break
        mid=mi(a,b);d=norm(sub(b,a));m=Mesh(1000+i+len(key));s0,s1=edges[i:i+2];isbridge=isgate and i==3
        def point_local(t,w,h=0):return add(add(sub(mix(a,b,t),mid),mul(mix(s0,s1,t),w)),(0,h,0))
        def lane(u,v,y,mat,k=1):m.quad(point_local(0,u,y),point_local(1,u,y),point_local(1,v,y),point_local(0,v,y),mat,k,aim=UP)
        q=[point_local(t,x) for t,x in [(0,-half),(1,-half),(1,half),(0,half)]]
        city.pad(key,*[add(mid,v) for v in q]);lane(-half,half,0,'flag' if isgate else 'slate',.986 if isgate else 1.1)
        for sign in (-1,1):
            lane(sign*(half-.88),sign*half,.011,'gravel' if not isbridge else 'foot')
            lane(sign*half*.435,sign*half*.48,.016,'inlay' if isgate else 'foot',.912)
        if isbridge:
            bridge(city,key,a,b)
        else:
            terminal=isgate and i>=len(path)-4
            junction=a in junctions or b in junctions
            for s in (-1,1):
                inner=(key in ('north','spring','valley') and s==-1) or (key in ('east','orchard') and s==1)
                cliff_here=inner and not terminal and not junction and d>57 and not (key=='valley' and i in (5,6,9,10))
                if abs(mid[0])<154 and abs(mid[2])<150:cliff_here=False
                if terminal:
                    if i==len(path)-3:
                        forward=direction[i];tr=cross(UP,forward);loc=sub(a,mid)
                        # 岩窗内侧过渡，距边 16 米外保留全净空
                        for j in range(6):
                            u,v=SECTIONS[j:j+2]
                            def w(st,t):return add(add(loc,mul(forward,t*d)),add(mul(tr,st[0]*(1+.8*(1-t))),mul(UP,st[1]*(1+.36*(1-t)))))
                            if s==1:m.quad(w(u,0),w(v,0),w(v,1),w(u,1),'cliff',.93,aim=mul(tr,-1 if j>2 else 1))
                else:
                    ridge(m,point_local(0,s*half),point_local(1,s*half),mul(s0,s),mul(s1,s),cliff_here)
                if d>16:
                    skip0=13.5 if a in junctions else .0;skip1=13.5 if b in junctions else .0
                    n=max(1,int((d-skip0-skip1)/7.9));v0=skip0/d;v1=1-skip1/d
                    if i==0:v0=max(v0,min(.48,6/d))
                    if i==len(path)-2:v1=min(v1,1-min(.48,6/d))
                    for j in range(n):
                        t=v0+(v1-v0)*j/n;u=v0+(v1-v0)*(j+1)/n;A=point_local(t,s*(half-.398));B=point_local(u,s*(half-.398))
                        if not cliff_here and not terminal:
                            m.beam(add(A,(0,.719,0)),add(B,(0,.719,0)),.085,'wood',.91,6,caps=False)
                            m.beam(A,add(A,(0,.966,0)),.121,'foot',1,6)
                            if j==n-1:m.beam(B,add(B,(0,.966,0)),.121,'foot',1,6)
                        if j%6==2 and not terminal:
                            city.post(add(mid,point_local((t+u)*.5,s*(half-.886))),0,j%18==2)
                        if j%6 in (0,4) and not terminal:
                            city.instance('bush',add(mid,point_local((t+u)*.5,s*(half-.328),-.026)),i+j,.55+.4*m.random.random(),48,188)
                    if not terminal:
                        for j in range(max(1,n//2)):
                            t=v0+(v1-v0)*j/max(1,n//2);u=v0+(v1-v0)*(j+1)/max(1,n//2)
                            city.edge('崖边',add(mid,point_local(t,s*(half-.398))),add(mid,point_local(u,s*(half-.398))),.234,1.0)
                if d>60 and not terminal:
                    for j in range(int(d/7)):
                        t=m.random.uniform(.05,.95);v=point_local(t,s*(half-.261),.017);r=m.random.uniform(.123,.421)
                        m.ellipsoid(v,(r,r*.552,r*.83),'foot',m.random.uniform(.64,1.08),6,3,.21)
        city.put('road_'+key+str(i),m,mid,far=525)
    if isgate:capstone(city,key)

def garden(low=False,kind='laurel'):
    m=Mesh({'laurel':64,'cypress':4,'bush':77,'olive':915}[kind]);rng=m.random
    def tuft(p,w,h,n):
        base=(rng.uniform(.8,1.06),rng.uniform(.86,1.13),rng.uniform(.67,1.04))
        m.ellipsoid(p,(w*.846,h*.763,w*.716),'leaf',tuple(v*.825 for v in base),6 if low else 9,4 if low else 5,.244,rng.random()*tau)
        for j in range(n):
            a=rng.random()*tau;t=rng.uniform(-.83,.985);r=sqrt(1-t*t)*w;start=add(p,(cos(a)*r*.59,t*h*.64,sin(a)*r*.57));end=add(p,(cos(a)*r*rng.uniform(.91,1.211),t*h+rng.uniform(.0,.1),sin(a)*r));s=rng.uniform(.163,.334)*w
            leaf(m,start,end,s,'leaf',tuple(v*rng.uniform(.836,1.148) for v in base),rise=s*.26)
            if not low and j%11==0 and kind in ('laurel','bush'):
                for dx,dy in [(0,0),(.033,.048),(-.048,.039)]:m.ellipsoid(add(end,(dx,dy,.04)),(.033,.034,.029),'bread',.93,5,3)
    if kind=='bush':
        for i in range(7):
            a=tau*i/7;root=(.027*cos(a),.002,.022*sin(a));end=(.485*cos(a),rng.uniform(.32,.574),.462*sin(a))
            m.beam(root,end,.045,'bark',1,5,.013);tuft(end,.414,.304,3 if low else 13)
        for j in range(19):
            a=tau*j/19;leaf(m,(.02,0,0),(.68*cos(a),rng.uniform(.17,.9),.72*sin(a)),.117,'leaf',.88,rise=.11)
        return m
    if kind=='cypress':
        m.beam((0,-.08,0),(.045,6.89,.16),.244,'bark',.9,8,.069)
        for j in range(7):tuft((.1*sin(j),1.744+j*.97,.07*cos(j+1)),(1.119-j*.114),1.417,5 if low else 28)
        return m
    stem=[(0,-.075,0),(.058,.562,-.061),(-.183,1.329,.116),(-.229,2.424,.016),(.357,3.595,-.093),(.304,4.399,-.145)]
    for i,(a,b) in enumerate(zip(stem,stem[1:])):m.beam(a,b,.379-i*.056,'bark',.94,8,.326-i*.05)
    for i in range(6):
        t=i*pi/3;m.beam((0,.542,0),(.856*cos(t),.013,.796*sin(t)),.219,'bark',.93,7,.064)
    for j in range(10):
        a=j*2.399;w=2.48-j*.173;start=stem[2+j//4];elbow=(cos(a)*w*.68,start[1]+.653,sin(a)*w*.63);target=(cos(a)*w,3.709+j*.257+rng.uniform(-.478,.335),sin(a)*w)
        m.beam(start,elbow,.162,'bark',.93,7,.102);m.beam(elbow,target,.112,'bark',.91,6,.051)
        tuft(target,rng.uniform(.954,1.385),rng.uniform(.749,1.123),6 if low else 47)
        if not low:
            target2=add(target,(cos(a+.84),-.557,sin(a+.96)));m.beam(elbow,target2,.057,'wood',1,5,.022);tuft(target2,.807,.647,21)
    return m

def cliffasset(i):
    m=Mesh(43+i);r=m.random;n=10;last=[];order=[(-.077,1.081),(.08,1.131),(.263,.906),(.286,.899),(.401,.915),(.415,.786),(.631,.749),(.712,.681),(.74,.616),(.972,.498),(1.055,.236)]
    weights=[r.uniform(.841,1.261) for _ in range(n)]
    for j,(h,rad) in enumerate(order):
        pts=[]
        for k in range(n):
            a=k*tau/n;w=weights[k]*r.uniform(.91,1.075)*rad
            pts.append((w*cos(a)+.169*h,h*(1+.07*sin(a*3+.1*i)+r.uniform(-.012,.012)),w*sin(a)))
        if last:
            for k in range(n):
                t=(k+1)%n;m.quad(last[k],pts[k],pts[t],last[t],'tuff' if j in (5,9) else 'cliff',r.uniform(.798,1.041),aim=last[k])
        last=pts
    for i in range(n):m.tri(last[i],last[(i+1)%n],(.063,1.051,0),'tuff',.877,aim=UP)
    return m

# 名称、中心、净宽进深、朝向、檐高、屋顶、附加标志、室内用途
HOUSES=[
 ('涌轮磨坊',4,-45,13.1,14,0,5.65,0,'风斗','mill'),
 ('青泉浴庐',-46,-88,17,15,0,6.6,3,'双穹','bath'),
 ('昼锦染坊',-72,-88,18,16,0,5.9,1,'晾旗','dye'),
 ('小桂晒房',-99,-85,15,17,0,4.8,2,'层架','leaf'),
 ('器匠瓦舍',-47,-25,14.2,12.6,0,5.1,4,'塔窑','clay'),
 ('回声抄房',-75,-24,16.5,13,0,6.9,5,'书阁','script'),
 ('蜂蜜作坊',-24,-25,12.7,13,0,4.87,3,'蜂龛','honey'),
 ('霜麦粮廪',-25,13,13.7,14,pi,7.6,0,'双斗','wheat'),
 ('泉边盏馆',-48,14.5,19,13,pi,5.6,2,'露台','cup'),
 ('琴弦小院',-74,12,14.5,12.3,pi,5.4,1,'弦架','music'),
 ('落日客舍',-98,12,17.8,14.8,pi,7.78,4,'客楼','guest'),
 ('香盐库',-100,57,16,18,pi,6.12,0,'脊簇',''),
 ('御风望房',-72,53,13,15,pi,8.4,5,'星台',''),
 ('赤釉坊',-45,55,17,15,pi,5.34,3,'花灯',''),
 ('小戏班',6,60,20.7,12.6,pi,6.03,2,'舞腰',''),
 ('雾花廊',34,57,14,20,pi,4.81,1,'悬圃',''),
 ('初绿酿坊',68,58,20,15,pi,6.76,4,'铜釜',''),
 ('缆绳工舍',88,34,12.1,16,pi,8.7,0,'轮台',''),
 ('驿馆',56,25,19.78,13,pi,8.5,2,'鸽阁',''),
 ('叶雨花舍',26,23,12.21,15,pi,5.56,3,'草棚',''),
 ('四季绣房',29,-22,13.4,11.8,0,6.38,5,'织楼',''),
 ('长风油坊',53,-21,16.7,15.7,0,7.5,0,'烟囱',''),
 ('石匠院',82,-19,18.6,14.71,0,5.9,1,'山墙',''),
 ('谷火阁',86,-54,14.3,16.4,0,10.2,4,'雁阁',''),
 ('水钟房',53,-55,17.5,16.3,0,9.7,3,'滴漏',''),
 ('渠首分水亭',26,-87,13,18,0,8.86,2,'长堤',''),
 ('吟风堂',54,-89,20.6,16.1,0,6.8,5,'高窗',''),
 ('云中储阁',85,-89,18.6,13.5,0,8.88,1,'廊亭','')]

def roof(m,w,d,h,style,low,accent):
    q=.0 if low else .041;x=w/2+.493;z=d/2+.524;ridge=.18*w
    m.box((0,h-.105,0),(2*x-.39,.298,2*z-.4),'wood',.87,q)
    m.box((0,h+.097,0),(2*x,.217,2*z),accent,.94,q)
    if style in (0,1,4):
        ridge*=1 if style==0 else .61 if style==1 else .795
        run=0 if style==0 else (.39*x if style==1 else .73*x)
        for side in (-1,1):
            a=(side*x,h+.181,-z);b=(side*x,h+.181,z);c=(0,h+ridge,z-run);e=(0,h+ridge,-z+run)
            m.quad(a,b,c,e,'roof',1,aim=UP)
            if not low:
                for j in range(int(2*z/.418)+1):
                    t=j/int(2*z/.418);p=mix(a,b,t);r=mix(e,c,t);m.beam(p,r,.057,'roof',m.random.uniform(.881,1.07),6,caps=False)
            a=(-x,h+.172,z*side);b=(x,h+.172,z*side);c=(0,h+ridge,side*(z-run))
            m.tri(a,b,c,'brick' if style==0 else 'roof',.96,aim=(0,0,side))
            for corner in [a,b]:m.beam(corner,c,.14,'roof',1,6)
            if style==0:
                m.beam((0,h+ridge*.44,z*side),(0,h+ridge*.44,(z+.08)*side),.457,'malachite',1,14)
                m.beam((0,h+ridge*.44,(z+.07)*side),(0,h+ridge*.44,(z+.12)*side),.304,'gold',.95,12)
        m.beam((0,h+ridge,-z+run-.297),(0,h+ridge,z-run+.297),.142,'roof',.872,9)
    elif style==5:
        rx=x-.668;ry=w*.229
        m.arch((0,h+.167,0),rx,.571,d+.83,'roof',11 if low else 19,0,ry/rx)
        for s in (-1,1):
            for i in range(13):m.wedge((0,h+.176,s*(z-.354)),.0,rx+.12,i*pi/13,(i+1)*pi/13,.37,'brick',1,0,ry/rx)
            m.arch((0,h+.167,s*(z-.038)),rx-.116,.751,.32,'chalk',13,0,ry/rx)
    else:
        for s in (-1,1):
            m.box((0,h+.426,s*(z-.206)),(2*x-.389,.565,.385),'brick',1,q)
            m.box((s*(x-.213),h+.426,0),(.38,.565,2*z-.399),'brick',1,q)
            m.box((0,h+.744,s*(z-.206)),(2*x-.249,.098,.441),'roof',1,q)
        if style==3:
            r=min(x,z)*.762
            m.lathe((0,h+.2,0),[(r,0),(r,.64),(r*1.044,.724),(r*.94,r*.353),(r*.72,r*.601),(r*.39,r*.84),(0,r*.926)],accent,1.,12 if low else 24)
            m.ring((0,h+.2,0),r,.594,.081,'gold',1,16)
            m.ellipsoid((0,h+r*.926+.265,0),(.18,.43,.18),'gold',1,9,4)
        elif not low:
            for side in (-1,1):
                for j in range(8):m.box(((j/7-.5)*w,h+1.047,side*(z-.212)),(.433,.618,.443),'chalk',.96,.05)

def skyline(m,w,d,h,index,shape,low,accent):
    x=w*.296*(-1 if index%2 else 1);z=-d*.247;r=min(w,d)*.139;base=h+.141;n=9 if low else 17;q=0 if low else .041
    if index in (0,7,11,15,21,26):
        for s in ([1,-1] if index in (7,11) else [1]):
            p=(x*s,base,z if s==1 else -z);rise=2.414+index%4*.857
            m.lathe(p,[(r*.72,0),(r*.692,rise*.644),(r*.583,rise*.756),(r*.709,rise*.789),(r*.641,rise*.869),(r*.258,rise),(0,rise+.065)],'brick',.912,n)
            m.ring(p,r*.646,rise*.862,.128,'roof',1,n)
    elif index in (2,3,5,8,9,13,14,19,22,25):
        deck=h+w*.175;w2=w*.314 if index%3 else w*.215;z2=d*.246
        m.box((x,(deck+h)*.5,z),(w2*2,deck-h,z2*2),'brick',.952,q)
        for a in (-1,1):
            for b in (-1,1):m.beam((x+a*(w2-.309),deck,z+b*z2),(x+a*(w2-.309),deck+2.381,z+b*z2),.122,'wood',1,7)
        awning(m,x,deck+2.574,z,w2*2+.746,z2*2+.359,low,'malachite' if index%2 else 'cloth')
        if not low:
            for j in range(7):m.box((x+w2*(j/3-1),deck+.893,z+z2),(.164,1.788,.176),'wood',.9)
            for t in (.34,1.154):m.box((x,deck+t,z+z2),(w2*2+.297,.135,.244),'wood',.87)
    elif index in (1,6,16,24):
        for s in (-1,1):
            p=(s*w*.355,base,-z);height=2.823+index%3*.717
            m.lathe(p,[(r,0),(r,height),(r*1.084,height+.166),(r,height+.376),(r*.802,height+1.234),(0,height+1.659)],'chalk' if s<0 else 'roof',1,n)
            m.ring(p,r,height-.219,.094,'malachite',1,n)
    else:
        ht=3.742+(index%5)*1.043
        m.box((x,base,z),(r*2.,ht,r*2.171),'brick',.98,q,base=True)
        for s in (-1,1):
            m.box((x,base+ht-.96,z+s*r*1.096),(.71,1.347,.122),'cobalt',.872,q)
            m.box((x+s*r*1.011,base+ht-.96,z),(.119,1.347,.721),'cobalt',.91,q)
        m.box((x,base+ht,z),(r*2.32,.23,r*2.393),'chalk',.98,q)
        if index%2==0:m.lathe((x,base+ht,z),[(1.414*r,.151),(1.457*r,.31),(0,2.192)],accent,.931,8)
        else:m.box((x,base+ht+.47,z),(r*2.46,.272,r*2.497),'roof',1,q)

def furnishing(m,id,w,d,low):
    q=0 if low else .025;rng=m.random
    def bench(x,z):m.join(table(low),(x,0,z));return (x,.901,z)
    def pot(p,s=1,material='wine'):m.join(jug(low,material),p,scale=s)
    bx,bz=0,-d*.271
    top=bench(bx,bz) if id not in ('bath','guest','mill') else (0,0,0)
    if id=='mill':
        for x in (-4.77,4.61):
            for j in range(4 if not low else 2):sack(m,(x,0,j*.95-2.319),low)
        m.beam((1.336,1.477,-.421),(6.587,1.477,-.421),.194,'wood',1,9)
        for i in range(10):
            t=tau*i/10;m.beam((2.739,1.477,-.421),(2.739,1.477+1.223*cos(t),-.421+1.223*sin(t)),.087,'wood',.93,6)
            m.beam((2.739,1.477+1.223*cos(t),-.421+1.223*sin(t)),(2.739,1.477+1.223*cos(t+tau/10),-.421+1.223*sin(t+tau/10)),.153,'gold',.845,6)
    if id=='bath':
        m.lathe((0,0,bz),[(2.68,0),(2.69,.63),(2.739,.807),(2.738,.91),(2.448,.912),(2.404,.32)],'malachite',1,12 if low else 28)
        m.lathe((0,0,bz),[(2.459,.74),(0,.74)],'water',1,19);m.ring((0,0,bz),2.68,.812,.073,'gold',.95,16)
        for j in range(5):pot((w*.374,0,1.331*j-3.684),.77+j*.146,'malachite')
    if id in ('dye','leaf','wheat'):
        for j in range(4):
            x=-w*.34+j*w*.223
            if id=='wheat':sack(m,(x,0,bz-1.645),low)
            else:
                m.beam((x,0,bz-1.148),(x,3.827,bz-1.148),.067,'wood',1,7)
                m.beam((x-.68,3.562,bz-1.148),(x+.68,3.562,bz-1.148),.065,'wood',1,7)
                for k in range(6):
                    x0=x-.55+k*.18;t=(-1)**k*.068
                    m.quad((x0,3.594,bz-1.14+t),(x0+.18,3.594,bz-1.14-t),(x0+.18,1.293,bz-.919-t),(x0,1.293,bz-.919+t),('cloth','malachite','linen','cobalt')[j] if id=='dye' else 'leaf',.95,aim=Z)
        for j in range(3):bowl(m,add(top,(j-.944,0,.045)),low,'wine',id!='dye')
    if id in ('clay','cup','honey'):
        for j in range(4):pot(add(top,(.72*j-.973,0,.1*cos(j))),.612+.198*j,['malachite','wine','cobalt','gold'][j])
        for j in range(2):
            m.box((-w*.386,.96+j*.81,0),(1.118,.095,4.595),'wood',.96,q)
            for k in range(5):pot((-w*.39,1.011+j*.81,-1.723+k*.869),.758+.048*j,'wine' if id=='clay' else 'gold' if id=='honey' else 'malachite')
        for z in (-2.061,2.053):m.box((-w*.38,1.194,z),(.203,2.388,.218),'wood',.89)
    if id=='guest':
        for x in [-w*.308,w*.308]:
            m.box((x,.235,bz),(2.473,.47,4.035),'wood',.94,q);m.box((x,.58,bz),(2.38,.266,3.914),'linen',.92,.116)
            m.ellipsoid((x,.805,bz-1.372),(.884,.183,.394),'linen',1,9,5,.049);m.box((x,.738,bz+.687),(2.37,.102,1.952),'cloth',1,q)
        pot((0,0,bz),1.33,'malachite')
    if id=='script':
        for j in range(3):
            x=-1.1+j*.82;m.beam((x,.981,bz-.481),(x,.981,bz+.481),.098,'linen',1,9);m.ring((x,0,bz),.055,.997,.015,'gold',1,7)
        for j in range(5):
            m.box((0,.374+j*.559,-d/2+1.267),(5.775,.102,1.038),'wood',1,q)
            for k in range(14 if not low else 4):m.beam((-2.46+k*.361,.594+j*.559,-d/2+.903),(-2.46+k*.361,.594+j*.559,-d/2+1.724),.163,'linen',rng.uniform(.839,1.049),8)
        for x in (-2.849,2.849):m.box((x,1.52,-d/2+1.27),(.152,3.04,1.064),'wood',.87,q)
    if id=='music':
        for s in (-1,1):m.beam((s*.312,.936,bz),(s*.958,2.294,bz),.088,'gold',1,9)
        m.beam((-1.04,2.324,bz),(1.04,2.324,bz),.091,'wood',1,8)
        m.ellipsoid((0,1.19,bz),(.614,.25,.349),'wood',1,12,6)
        for j in range(7):m.beam(((j-3)*.106,1.22,bz+.077),((j-3)*.217,2.332,bz+.077),.012,'linen',1,6)

def structure(index,spec,low=False):
    title,x,z,w,d,a,h,style,shape,id=spec;indoor=bool(id);m=Mesh(801+index);q=0 if low else .036
    face=d/2-.257;accent=['malachite','roof','gold','cobalt','roof'][index%5]
    m.mark('墙身与基脚');mat='brick' if index%3!=1 else 'limestone';gap=2.036 if indoor else 0
    for side in (-1,1):
        m.box((side*(w/2-.257),h*.5,0),(.514,h,d),mat,.984,q)
        m.box((side*(w/2-.218),.297,0),(.65,.594,d+.138),'foot',.837,q)
        cen=(w*.5+gap)*.5*side;span=w*.5-gap
        m.box((cen,h*.5,face),(span,h,.514),mat,1,q)
        m.box((cen,.279,face+.034),(span,.558,.636),'foot',.947,q)
        for s in (-1,1):
            m.box((side*(w*.5-.223),h*.5,s*face),(.695,h,.699),'limestone',1,q)
            m.box((side*(w*.5-.223),.447,s*face),(.86,.894,.871),'foot',.883,q)
        if not low:
            for t in range(1+int(h/.54)):
                m.box((side*(w*.5-.147),t*.534+.258,face+.132),(.549 if t%2 else .901,.501,.574),'chalk',m.random.uniform(.789,.969),.027)
            for y in (.656,h-.565):m.box((cen,y,face+.261),(span,.101,.139),'limestone',.92,.016)
    m.box((0,h*.5,-face),(w-.369,h,.514),mat,.938,q);m.box((0,.257,-face),(w+.128,.514,.684),'foot',.859,q)
    if indoor:
        m.box((0,h*.5+2.119,face),(gap*2,h-4.238,.515),mat,.99,q)
        m.arch((0,2.571,face+.149),2.038,.386,.861,'chalk',7 if low else 13,0,.857)
        for s in (-1,1):
            m.box((s*2.219,1.291,face+.106),(.384,2.582,.907),'chalk',1,q)
            m.box((s*2.298,.252,face+.096),(.638,.504,1.081),'foot',.911,q)
            m.box((s*2.155,1.572,face-.991),(.157,3.144,1.691),'wood',.896,q)
            if not low:
                for y in (.367,2.636):m.box((s*2.073,y,face-.991),(.039,.121,1.738),'gold',.952)
        m.mark('室内工器');furnishing(m,id,w,d,low)
    else:
        m.box((0,1.575,face+.284),(2.706,3.151,.131),'wood',.87,q)
        for s in (-1,1):
            m.box((s*1.454,1.696,face+.345),(.223,3.392,.35),'chalk',1,q)
            for y in (.481,2.773):m.box((s*.719,y,face+.396),(1.246,.113,.144),'gold',.91)
        m.box((0,3.379,face+.336),(3.299,.411,.551),'chalk',.959,q)
    m.mark('窗与屋脊');roof(m,w,d,h,style,low,accent);skyline(m,w,d,h,index,shape,low,accent)
    for s in (-1,1):
        tx=s*w*.32;ty=1.947 if h<6 else 2.204
        m.box((tx,ty,face+.295),(1.346,1.676,.164),'cobalt',.73,q)
        m.box((tx,ty-.897,face+.402),(1.678,.13,.682),'limestone',1,q)
        if not low:
            for j in (-1,1):
                m.box((tx+j*.814,ty,face+.45),(.404,1.788,.143),'malachite',.896,.02,j*.34)
                m.box((tx+j*.711,ty,face+.477),(.109,1.775,.161),'wood',.794)
            for j in range(6):m.box((tx+j*.221-.55,ty,face+.414),(.026,1.678,.079),'gold',.881)
            m.arch((tx,ty+.807,face+.387),.746,.215,.345,'chalk',9,0,.737)
            for j in range(20):
                u=m.random.uniform(.422,w*.5-2.392);dx=(u+2)*s;r=m.random.uniform(.02,.15);y=m.random.uniform(.583,1.153);v=face+.261
                m.tri((dx,y,v),(dx+r,y+.037,v),(dx+r*.793,y+r*.861,v),'foot',.961,aim=Z)
        if h>6.08:
            for ux in [.155,.351]:
                tx=s*w*ux;m.box((tx,h-1.604,face+.303),(1.01,1.643,.161),'cobalt',.799,q)
                m.box((tx,h-2.462,face+.395),(1.212,.131,.627),'chalk',1,q)
        if not low:
            for j in range(3):
                zp=(j-1)*d*.267
                m.box((s*(w*.5+.021),h*.581,zp),(.119,1.771,1.354),'wood',.744,.021)
                for t in range(5):m.box((s*(w*.5+.096),h*.581-.738+t*.348,zp),(.064,.224,1.215),accent,.907,.017)
    if not low and index%3==0:
        awning(m,0,min(4.629,h-.092),face+1.316,5.138,2.242,False,'cloth' if index%2==0 else 'malachite')
        for s in (-1,1):m.beam((2.413*s,2.736,face+.175),(2.413*s,4.042,face+2.45),.053,'wood',1,6)
    return m

ROOM_STORIES={
'bath':('水线里的贝壳','池沿两条水线相隔一掌。枯水时，大家用半盏水轮流浇门外的小桂。'),
'dye':('试色的布尾','布边留了三种深浅。染师比过雨后的石墙，才挑出远处能认出的绯红。'),
'leaf':('一架两季','上排叶子翻着浅背，下排还沾着露。新桂先晾，老枝才入窑。'),
'clay':('不成套的杯','陶盅各有一道不同的釉线。戏班散场后，凭线就知道哪只杯子该留到明天。'),
'script':('留白的曲谱','最后一行没落墨。抄书人等长台坐满，才肯把大家的笑声写进尾声。'),
'honey':('蜜痕','罐肩有一圈干掉的蜜。挑夫一路走得急，赶在面坯进炉前送到了。'),
'wheat':('双打结','面袋上有两道绳结。最细的麦只留给第一炉，粗粒留在下层慢慢磨。'),
'cup':('温盏','釉面磨去了一小块。每天有人沿着同一方向，转动温热的茶盏。'),
'music':('第七根弦','短弦比别的亮，刚换过。水轮响三下，琴师就在第四拍接进来。'),
'guest':('未凉的水罐','两床之间有一只水罐。后来的人只需添水，不必吵醒先歇下的人。')}

def buildings(city):
    for index,spec in enumerate(HOUSES):
        title,x,z,w,d,a,h,style,shape,id=spec;p=P(x,z);key='court_%02d'%(index+1)
        def local(u,v,y=0):return point(p,u,v,y,a)
        def volume(u,v,sx,sy,sz,y=0):city.barrier(title,local(u,v,y),(sx,sy,sz),a)
        city.put(key,structure(index,spec),p,structure(index,spec,True),a,62,478)
        info=dict(name=title,pos=p,angle=a,dims=(w,h,d),variant=shape,indoors=bool(id),mesh=key)
        if id:
            info.update(door=rnd(local(0,d/2+2)),inside=rnd(local(0,1.744)),use=id)
            for s in (-1,1):
                volume(s*(w/2-.22),0,.654,h,d+.084);volume(s*(w*.5+2.032)*.5,d/2-.257,w*.5-2.032,h,.788)
                volume(s*2.219,d/2-.124,.504,2.725,1.078);volume(s*2.155,d/2-1.248,.167,3.145,1.703)
            volume(0,-d/2+.257,w,h,.58);volume(0,d/2-.257,4.09,h-4.234,.526,4.234);volume(0,0,w,.257,d,h-.22)
            if id=='mill':
                city.instance('grinder',local(0,-.416));volume(0,-.416,3.168,2.913,2.534)
                for s in (-1,1):volume(s*4.684,-.867,.918,1.17,3.791)
                volume(3.975,-.416,5.488,2.736,1.138)
                city.site('mill','推磨 · 细粉',local(0,1.051,1.48),3.257,'work')
            else:
                bz=-d*.271
                if id=='bath':volume(0,bz,5.48,.914,5.48);volume(w*.374,-.969,1.01,1.364,6.34)
                elif id=='guest':
                    for s in (-1,1):volume(s*w*.308,bz,2.487,.982,4.056)
                    volume(0,bz,.781,1.166,.773)
                else:volume(0,bz,2.991,2.439 if id=='music' else 1.847,1.209)
                if id in ('clay','honey','cup'):volume(-w*.386,0,1.15,2.573,4.614)
                if id in ('leaf','dye','wheat'):volume(0,bz-1.333,w*.791,3.841 if id!='wheat' else 1.08,1.243)
                if id=='script':volume(0,-d/2+1.28,5.922,3.188,1.142)
                name,note=ROOM_STORIES[id];city.story('trace_'+id,name,local(0,bz+(2.56 if id=='bath' else .92),.991),note)
            city.lamp(local(.622,1.411,3.472),7.4,'amber',1.24)
        else:volume(0,0,w+.274,h,d+.229)
        city.blocks.append(info)
    p=P(-25,-71);city.instance('hall',p,near=93,far=628);city.instance('oven',add(p,(0,0,-3.41)))
    city.blocks.append(dict(name='环光厨房',pos=p,dims=(15.28,11.689,16),angle=0,variant='天窗大穹殿',indoors=True,mesh='hall',door=P(-25,-60),inside=P(-25,-68.3),use='oven'))
    for s in (-1,1):
        city.barrier('厨房侧墙',add(p,(s*7.31,0,0)),(.869,5.875,16.007));city.barrier('厨房门墙',add(p,(s*4.975,0,7.68)),(5.173,5.831,.816));city.barrier('厨房门柱',add(p,(s*2.569,0,8.105)),(1.281,5.147,1.281))
        for t in (-1,1):city.barrier('穹殿内柱',add(p,(s*4.94,0,t*4.96)),(1.45,5.78,1.45))
        city.instance('table',add(p,(s*5.523,0,0)),pi/2);city.barrier('和面案',add(p,(s*5.523,0,0)),(1.193,1.677,2.974))
        for i in range(3):city.instance('jug',add(p,(s*5.518,.899,(i-1)*.784)),i*.283,.75)
    city.barrier('厨房背墙',add(p,(0,0,-7.68)),(14.66,5.831,.664));city.barrier('灶身',add(p,(0,0,-3.41)),(3.352,2.567,3.323));city.barrier('炉台',add(p,(0,0,-1.631)),(2.167,.98,.642))
    city.lamp(add(p,(0,1.672,-1.111)),5.363,'fire',1.364);city.lamp(add(p,(0,4.884,2.382)),9.884,'amber',1.21)
    city.site('oven','穹窑 · 烤香饼',P(-25,-72.463,1.299),3.385,'work')
    t=P(-68,-46);city.instance('theater',t,near=102,far=660)
    city.blocks.append(dict(name='半月剧场',pos=t,angle=0,dims=(36.52,5.49,25.986),variant='扇形阶座与侧门',indoors=False,mesh='theater'))
    # 看台的八层、放射踏道和肩墙保持和母件相同的半径。
    for i in range(8):
        r=8.4+i*1.155;y=.46*(i+1);length=(pi-.25)/4
        def curve(r,a,y):return add(t,(r*cos(a),y,r*sin(a)))
        for sector in range(4):
            a=pi+.125+sector*length+.046
            for j in range(10):
                u=a+j*(length-.092)/10;v=a+(j+1)*(length-.092)/10
                city.pad('剧场阶座',curve(r,u,y),curve(r,v,y),curve(r+1.155,v,y),curve(r+1.155,u,y))
                city.edge('石座立面',curve(r,u,y-.46),curve(r,v,y-.46),.045,.46)
        for j in range(5):
            a=pi+.125+j*length
            for k in range(2):
                aa=a-.046;bb=a+.046;rr=r+k*.5775;yy=y-.23+k*.23
                city.pad('上座踏步',curve(rr,aa,yy),curve(rr,bb,yy),curve(rr+.5775,bb,yy),curve(rr+.5775,aa,yy))
    for j in range(36):
        a=pi+.0765+j*(pi-.153)/36;b=pi+.0765+(j+1)*(pi-.153)/36
        city.edge('剧场肩墙',curve(17.967,a,0),curve(17.967,b,0),.659,4.658)
    for i in (-1,1):city.gate_arch(add(t,(i*11.501,0,1.251)),pi/2)
    city.site('side','剧场侧门 · 听开席钟',P(-56.5,-44.75,1.54),3.23,'work')
    city.instance('table',P(-103,-46.183));city.barrier('观景席',P(-103,-46.183),(2.976,1.46,1.202))
    m=Mesh(86);m.box((0,.913,0),(1.855,.026,1.191),'cloth',.956,.007)
    for s in (-1,1):bowl(m,(s*.955,.931,0),False,'malachite',False)
    m.lathe((0,.934,0),[(0,0),(.341,0),(.478,.072),(.433,.079),(.34,.046),(0,.046)],'chalk',1,26)
    m.ring((0,.934,0),.451,.078,.012,'gold',.96,26)
    city.put('supper',m,P(-103,-46.183));city.site('table','长台 · 为大家添一席',P(-103,-45.536,1.12),3.24,'work');city.lamp(P(-103,-45.55,3.113),5.61,'amber',1.005)

def paving(m,x,z,w,d,rand=0):
    # 手工切石，路边粒料、缺角、两条车辙与铜嵌带
    rng=m.random;rows=max(2,round(d/.792));count=max(3,round(w/1.373));rh=d/rows;rw=w/count
    for j in range(rows):
        z0=z-d*.5+j*rh+.009;z1=z0+rh-.018
        for i in range(count+j%2):
            a=x-w*.5+max(0,i-j%2*.5)*rw+.013;b=x-w*.5+min(count,i+1-j%2*.5)*rw-.013
            y=rng.uniform(.011,.028);c=rng.uniform(.028,.12) if rng.random()<.45 else .018
            tone=rng.uniform(.861,.99)
            ring=[(a,y,z0+c),(a,y,z1-.018),(a+.018,y,z1),(b-.028,y,z1),(b,y,z1-.03),(b,y,z0+.025),(b-.028,y,z0),(a+c,y,z0)]
            for k in range(1,len(ring)-1):m.tri(ring[0],ring[k],ring[k+1],'limestone' if rand==0 else 'chalk',tone,aim=UP)
            for k,p in enumerate(ring):
                v=ring[(k+1)%8];m.quad(p,v,(v[0],0,v[2]),(p[0],0,p[2]),'foot',.73)
    for s in (-1,1):
        tx=x+s*(w/2+.177)
        m.quad((tx-.185,.023,z-d/2),(tx-.185,.023,z+d/2),(tx+.185,.023,z+d/2),(tx+.185,.023,z-d/2),'inlay',1,[(0,0),(d*.541,0),(d*.541,1),(0,1)],UP)
        for j in range(round(d/.79)):
            tz=z+(j+.48)*d/round(d/.79)-d/2
            m.box((tx+s*.321,.038,tz),(.254,.112,d/round(d/.79)-.021),'foot',rng.uniform(.779,1.045),.021)
            for k in range(3):
                px=tx+s*rng.uniform(.465,1.214);pz=tz+rng.uniform(-.382,.382);r=rng.uniform(.023,.076)
                if k==0:leaf(m,(px,.011,pz),(px+.06,.009,pz-.158),.04,'leaf',.891,rise=.005)
                elif k==1:m.ellipsoid((px,.026,pz),(r,r*.58,r*.751),'gravel',.876,5,3,.13)
                elif j%3==0:
                    for i in range(4):leaf(m,(px,.012,pz),(px+rng.uniform(-.106,.133),rng.uniform(.072,.221),pz+rng.uniform(-.117,.1)),.024,'tuff',1,rise=.058)

def plaza(city):
    ground=Mesh(25)
    def paved(x1,z1,x2,z2,mat='flag'):
        city.rect('市街',x1,z1,x2,z2);ground.quad(P(x1,z1),P(x1,z2),P(x2,z2),P(x2,z1),mat,.998,aim=UP)
    paved(-119,-112,11,34);paved(15,-112,101,34);paved(-119,34,101,82)
    for z in (-79,-24,4,27):
        paved(11,z-3.66,15,z+3.66,'limestone')
        ground.box((13,-.299,z),(5.019,.566,7.363),'foot',.839,.059)
        for s in (-1,1):
            ground.box((13,.282,z+s*3.624),(4.37,.554,.394),'brick',.94,.046)
            ground.box((13,.597,z+s*3.625),(4.502,.128,.482),'chalk',.92,.033)
            city.barrier('跨渠栏',P(13,z+s*3.624),(4.441,.66,.462))
    for x0,x1,z0,z1 in [(-119,101,-112,82)]:
        ground.box(((x1+x0)/2,-6.857,(z0+z1)/2),(x1-x0,9.43,z1-z0),'cliff',.837)
        # 避免在水渠和桥下封顶。负高差处保留可见石砌台基
        for s in (-1,1):
            x=x0+.31 if s<0 else x1-.31;z=z0+.31 if s<0 else z1-.31
            ground.box((x,-1.064,(z1+z0)*.5),(.62,2.11,z1-z0),'brick',.89)
            ground.box(((x0+x1)*.5,-1.064,z),(x1-x0,2.11,.62),'brick',.89)
    for side,x in [(-1,11),(1,15)]:
        ground.box((x+.211*side,-.731,-39),(.43,1.453,146),'brick',.798)
        for a,b in [(-112,-82.72),(-75.28,-27.72),(-20.28,.28),(7.72,23.28),(30.72,34)]:
            if a==-75.28 and side==-1:segments=[(a,-52.1),(-37.9,b)]
            else:segments=[(a,b)]
            city.barrier('水渠石缘',P(x,(a+b)/2),(.311,.861,b-a))
            for p,q in segments:
                ground.box((x,.185,(p+q)/2),(.478,.37,q-p),'foot',.953,.042)
                ground.box((x,.392,(p+q)/2),(.562,.088,q-p),'limestone',.933,.017)
                for j in range(1,int((q-p)/5)):
                    zz=p+j*5;ground.box((x,.65,zz),(.6,.627,.581),'chalk',.96,.049)
    ground.quad(P(11,-112,-.736),P(11,34,-.736),P(15,34,-.736),P(15,-112,-.736),'water',1,aim=UP)
    for x in (11.19,14.81):
        for z in (-47.281,-43.711):
            ground.box((x,.392,z),(.736,3.748,.712),'brick',.863,.057)
        ground.box((x,2.173,-45.427),(.664,.387,4.231),'wood',.947,.049)
    ground.beam((10.334,2.18,-45.416),(15.51,2.18,-45.416),.192,'wood',1,12)
    city.mark('wheel',P(13,-45.416,2.18));city.barrier('水轮',P(13,-45.416,-.754),(3.598,5.949,5.822))
    city.put('base',ground,far=657)
    street=Mesh(5);paving(street,0,-10.667,4.107,36.97);paving(street,4.07,-34.269,4.981,10.237,1)
    city.put('paving',street,far=83)
    city.gate_arch(P(0,-6.473));city.gate_arch(P(-6,-106.27),0,1.24);city.gate_arch(P(94.272,4),pi/2,1.293)
    city.gate_arch(P(-112.391,-36),pi/2,1.065);city.gate_arch(P(-17,74.65),0,1.021)
    city.instance('stall',P(-4.777,-13),pi/2,1,56,166);city.barrier('麦粉摊',P(-4.777,-13),(3.626,2.881,1.874),pi/2);city.barrier('面袋',P(-4.73,-10.812),(1.836,1.25,1.036))
    city.site('buy','石阶市集 · 买麦粉',P(-3.917,-13,1.124),3.439,'work');city.lamp(P(-3.436,-12.971,2.051),4.828,'amber',1.007)
    city.mark('buy',P(-1.382,-13));city.mark('mill',P(4,-42.011));city.mark('oven',P(-25,-70.011));city.mark('side',P(-56.5,-44.75));city.mark('table',P(-103,-43.768));city.mark('return',P(0,7.26));city.mark('spawn',P(0,0))
    city.site('return','歇脚处 · 存下旅程',P(0,7.26,1),3.233,'return')
    for s in (-1,1):
        city.post(P(s*2.971,7.26),0,True);city.post(P(s*3.289,-5.827),0,True)
    market=Mesh(83)
    for i in range(4):
        xx=-6.861-i*.671;yy=.184*(i+1)
        market.box((xx,yy*.5,-13.293),(.674,yy,11.376),'limestone',1,.029)
        city.rect('市集石阶',xx-.3355,-18.981,xx+.3355,-7.605,yy)
        market.box((xx+.306,yy-.046,-13.293),(.062,.061,11.21),'chalk',.966,.008)
    market.box((-12.575,.369,-13.293),(6.724,.733,11.378),'flag',.933,.045);city.rect('市集二坪',-15.937,-18.982,-9.213,-7.604,.736)
    for i in range(3):
        tz=-17.454+i*4.154;city.instance('column',P(-10.136,tz,.736));city.barrier('市集列柱',P(-10.136,tz,.736),(1.173,4.621,1.174))
        awning(market,-12.877,5.384,tz,5.734,4.144,False,('cloth','malachite','cloth')[i]);market.box((-15.537,2.946,tz),(.231,4.427,.237),'wood',1,.019)
        city.instance('table',P(-13.526,tz,.736),pi/2);city.barrier('花架',P(-13.526,tz,.736),(1.192,1.918,2.992))
        for j in range(4):
            if i==0:sack(market,(-13.588,1.635,tz+j*.693-1.064),False)
            else:city.instance('jug',P(-13.53,tz+j*.69-1.023,1.635),0,.81+.108*(j%2))
    for i in range(4):
        tz=-22.586+i*4.96;city.instance('column',P(6.301,tz),0,1.008);city.barrier('滨渠列柱',P(6.301,tz),(1.174,4.671,1.174))
        if i<3:market.arch((6.301,2.91,tz+2.48),2.154,.355,.792,'chalk',15,pi/2,.786)
    market.box((6.335,4.814,-15.146),(1.36,.362,16.437),'chalk',1,.042);market.box((6.335,5.124,-15.146),(1.594,.306,16.724),'roof',.96,.05)
    city.put('market',market,far=165)

def ornament(city):
    rng=city.r;garden_paths=Mesh(99)
    for kind in ('laurel','bush','cypress','olive'):city.stock(kind,garden(False,kind),garden(True,kind))
    for i in range(5):city.stock('rock'+str(i),cliffasset(i))
    def plant(x,z,s,kind='laurel',y=0):
        city.instance(kind,P(x,z,y),rng.random()*tau,s,61 if kind!='bush' else 29,314 if kind!='bush' else 136)
        if kind!='bush':city.barrier('庭树',P(x,z,y),(.727*s,4.316*s,.716*s))
    trees=[(-5.711,-5.615,1.125),(5.811,-2.986,1.21),(-6.437,5.171,1.085),(7.22,8.041,.954),(-5.397,-22.054,.945),(-9.188,-31.024,1.186),(8.968,-29.42,.922),(-3.832,-55.4,1.035),(-11.538,-62.533,1.36),(-18.1,-58.062,.945),(-32.638,-58.371,1.2),(-39.654,-45,1.064),(-50.157,-51.37,1.01),(-86.489,-54.99,1.352),(-110.714,-48.274,1.39),(-108.067,-39.262,.869),(-12.715,19.674,1.442),(-33.431,1.857,1.066),(-59.202,-4.528,.942),(-81.953,-6.174,1.1),(25.25,-6.9,1.077),(44.186,11.269,1.197),(72.926,11.183,1.412)]
    for i,(x,z,s) in enumerate(trees):
        plant(x,z,s,'laurel' if i%4 else 'olive');garden_paths.lathe(P(x,z),[(0,.004),(1.036*s,.014),(1.125*s,.004)],'gravel',.954,11)
        garden_paths.lathe(P(x,z),[(1.026*s,.003),(1.035*s,.104),(1.207*s,.101),(1.208*s,.004)],'foot',1,13)
        for j in range(3):
            a=j*2.087+rng.random();plant(x+cos(a)*s*.819,z+sin(a)*s*.836,s*rng.uniform(.342,.617),'bush',.009)
        for j in range(11):
            a=rng.random()*tau;u=x+cos(a)*s*rng.uniform(1.401,2.87);v=z+sin(a)*s*rng.uniform(1.176,2.368)
            leaf(garden_paths,P(u,v,.021),P(u+rng.uniform(-.167,.135),v+.213,.023),.051,'bread' if j%4==0 else 'leaf',.816,rise=.006)
    for x,z,s in [(-15,-84,.922),(-15,-93,1.172),(-36,-74,.972),(-59,-84,1.31),(-86,-82,.894),(-108,-69,1.194),(-81,-69,1.245),(-63,-70,.877),(22,-56,1.361),(30,-49,1.101),(88,11,1.066),(-21.41,49,1.128),(-54,30,1.362),(-33,27,1.094)]:plant(x,z,s,'cypress')
    # 门槛前的磨损、积土与通往工序的引导带
    for i,b in enumerate(city.blocks):
        if b['mesh']=='theater':continue
        w,h,d=b['dims'];a=b['angle'];pos=b['pos']
        def u(x,z,y=0):return point(pos,x,z,y,a)
        for side in (-1,1):
            for j in range(9):
                xx=side*rng.uniform(2.939,w*.472);zz=d/2+rng.uniform(.202,.713);rx=rng.uniform(.102,.437)
                garden_paths.ellipsoid(u(xx,zz,.027),(rx,rx*.213,rx*.606),'gravel',rng.uniform(.76,.947),6,3,.163)
                if j%5==0:plant(*[u(xx,zz)[k] for k in (0,2)],rng.uniform(.324,.847),'bush')
            if b['indoors']:city.post(u(side*2.958,d*.5+1.667),a,side<0)
        if b['indoors']:
            garden_paths.box(u(0,d*.5+.514,.018),(3.58,.063,.961),'foot',.926,.017,a)
            garden_paths.box(u(0,d*.5+1.242,.017),(3.913,.054,.414),'inlay',.986,.013,a)
    city.put('orchard_edges',garden_paths,far=196)
    for x,z in [(-16,-29.998),(-10.857,-48.524),(-18,-54.606),(-27.989,-59.724),(-34.905,-54.111),(-43.018,-47.434),(-54.514,-41.968),(-65.567,-41.97),(-73.69,-41.979),(-83.635,-47.984),(-95.628,-48.109),(-106.507,-45.674),(-101.889,-31.972),(-86.375,-15.719),(-62.073,-9.868),(-41.799,-9.104),(-22.189,-4.986),(-9.711,-1.665),(2.844,-19.368),(2.893,-27.151),(6.83,-33.632)]:city.post(P(x,z),0,True)
    # 以不同供水、音乐、赠食痕迹说明日常。观察点均在碰撞外。
    city.story('trace_seed','漏下的麦粒',P(-4.129,-10.224,.263),'袋底漏出的麦沿石缝排成一列。摊主每天收摊，都会留下最后一把喂小鸟。')
    city.story('trace_rim','磨亮的水痕',P(9.951,-31.82,.545),'渠壁最亮的地方，正好与磨坊水斗最下沿齐平。雨季之前还要再清一回渠。')
    city.story('trace_seat','缺了一角的座号',P(-65.637,-53.993,.516),'旧石磨成了第一排的座位。沿着缺口摸过去，还能摸到磨麦留下的细槽。')
    city.story('trace_pair','一双空盏',P(-104.464,-46.066,1.12),'看台收起最后一面旗时，送饼的人也该坐下了。这里总为归客多放一只盏。')
    city.story('trace_drift','水道边的湿桂',P(-41.044,-316,-.312),'小枝被水带过了七道拱。掉下去的叶子，会从下方的溪口重新漂回来。')
    city.story('trace_cold','桥影里的风',P(346,57,-32.136),'桥上水声贴着耳边，桥下只剩空空的回响。把壶系在这里，凉得尤其快。')
    m=Mesh(828)
    for i in range(63):
        x=rng.uniform(-4.716,-3.137);z=rng.uniform(-11.606,-9.712);m.ellipsoid(P(x,z,.022),(.018,.017,.044),'bread',1,5,3,.018,rng.random()*pi)
    for j in range(9):
        x=10.756-j*.003;z=-32.88+j*.198;m.box((x,.123+j*.021,z),(.01,.072,.432),'tuff',.814)
    for i in range(3):m.box((-65.037+i*.096,.469,-54.314),(.046,.023,.328),'foot',.892)
    for x,z in [(-30.001,-47.454),(-56.281,-35.928),(-90.681,-58.831),(31.348,-42.337),(77.487,17.974),(-5.26,32.567)]:
        for s in (-1,1):m.box(P(x+s*1.15,z),(.376,.41,.697),'foot',.952,.061,base=True)
        m.box(P(x,z,.499),(2.953,.194,.782),'chalk',.97,.043);city.barrier('歇脚石凳',P(x,z),(2.959,.592,.793))
    city.put('marks',m,far=164)
    city.instance('jug',P(348.499,57,-32.864),0,1.13,47,113)
    city.instance('bush',P(-41,-316,-1),1.433,.679,37,112)
    city.barrier('降温陶壶',P(348.499,57,-32.864),(.643,1.071,.642))

def fountain(city,p,diameter,index):
    m=Mesh(695+index);r=diameter*.5;h=.694;y=2.194
    m.lathe(ORIGIN,[(r+.38,0),(r+.38,.12),(r+.172,.258),(r,.3),(r,.697),(r+.112,.792),(r+.083,.914),(r-.428,.914),(r-.449,.346),(0,.346)],'limestone',.949,30)
    m.ring(ORIGIN,r,.553,.048,'malachite',.971,32);m.ring(ORIGIN,r-.259,.91,.011,'gold',.977,32)
    m.lathe(ORIGIN,[(r-.436,h),(0,h)],'water',1,32)
    m.lathe(ORIGIN,[(.776,h),(.748,.926),(.452,1.192),(.341,y-.43),(1.354,y),(1.43,y+.136),(1.346,y+.206),(.591,y+.006),(.45,y+.08)],'chalk',1,21)
    for i in range(6):
        a=tau*i/6;v=(cos(a),0,sin(a));m.beam(add(mul(v,1.362),(0,y+.193,0)),add(mul(v,1.544),(0,h-.033,0)),.044,'water',1,6,.083)
    m.join(jug(False,'malachite'),(0,y+.06,0),scale=1.296)
    city.put('basin'+str(index),m,p,far=297)
    for i in range(16):
        a=tau*i/16;b=tau*(i+1)/16;rr=r+.25
        city.edge('蓄水池',add(p,(rr*cos(a),0,rr*sin(a))),add(p,(rr*cos(b),0,rr*sin(b))),.372,.93)
    city.mark('basin'+str(index),p)

def undercroft(city):
    rng=city.r;wall=Mesh(21)
    # 城台下沉入层理岩壁，四个路口留出行走宽度。
    for x,z0,z1,sgn in [(-119,-112,-41,-1),(-119,-31,82,-1),(101,-112,-2.4,1),(101,10.4,82,1)]:
        ridge(wall,P(x,z0),P(x,z1),mul(X,sgn),mul(X,sgn),False)
        city.edge('城台矮墙',P(x,z0),P(x,z1),.628,1.133);wall.box(P(x,(z0+z1)/2,.438),(.599,.889,z1-z0),'brick',.916,.036);wall.box(P(x,(z0+z1)/2,.971),(.739,.186,z1-z0),'chalk',.986,.041)
    for z,x0,x1,sgn in [(-112,-119,-12.4,-1),(-112,.4,101,-1),(82,-119,-22,1),(82,-12,101,1)]:
        ridge(wall,P(x0,z),P(x1,z),mul(Z,sgn),mul(Z,sgn),False)
        city.edge('城台矮墙',P(x0,z),P(x1,z),.628,1.133);wall.box(P((x0+x1)/2,z,.438),(x1-x0,.889,.599),'brick',.916,.036);wall.box(P((x0+x1)/2,z,.969),(x1-x0,.186,.739),'chalk',.986,.041)
    city.put('podium',wall,far=577)
    # 下方水镜和露岩。谷底比桥面低 30 米以上，城台至水镜间留空。
    basin=Mesh(21)
    for i in range(13):
        for j in range(13):
            x=-825+i*150;z=-966+j*142
            basin.quad(P(x,z,-81.166),P(x,z+142,-81.166),P(x+150,z+142,-81.166),P(x+150,z,-81.166),'water',.738,aim=UP)
    city.put('sink',basin,far=1728)
    for i,(x,z,r,h) in enumerate([(-158,-161,49,152),(-134,-113,22,86),(-153,54,22,118),(-197,103,59,176),(-273,127,42,142),(103,-196,63,179),(169,-67,41,124),(194,-127,46,159),(215,142,55,144),(90,177,61,105),(13,-459,23,115),(-139,-255,43,125),(-109,-428,32,128),(312,-303,51,131),(439,-197,27,165),(294,-77,32,109),(382,138,21,96)]):
        city.instance('rock'+str(i%5),P(x,z,-83.5),rng.uniform(-pi,pi),(r,h,r*.891),90,1033)
    for key,points in ROUTES.items():
        for i,(a,b) in enumerate(zip(points,points[1:])):
            distance=norm(sub(b,a));direction=unit((b[0]-a[0],0,b[2]-a[2]));side=cross(UP,direction)
            if distance<72:continue
            for j in range(4):
                width=rng.uniform(19,62);ht=rng.uniform(64,153);p=add(mix(a,b,rng.uniform(.1,.92)),mul(side,(1 if j%2 else -1)*(rng.uniform(26,143)+width*1.72)))
                if abs(p[0])<width*1.8+124 and abs(p[2])<width*1.8+117:continue
                if max(map(abs,[p[0],p[2]]))>2047-width*1.91:continue
                if any(min_segment(p,u,v)<width*1.79+13 for tr in ROUTES.values() for u,v in zip(tr,tr[1:])):continue
                pos=(p[0],p[1]-80,p[2]);city.instance('rock'+str(j%5),pos,i*.719,(width,ht,width*rng.uniform(.733,1.1)),120,1077)
                if j%3==0:city.instance('rock'+str((i+2)%5),add(pos,(width*.576,0,width*.324)),i*.716,(width*.541,ht*.877,width*.568),146,906)
    # 其余边界仅有内收岩层，未开交通孔。
    for axis in (0,2):
        for s in (-1,1):
            for i in range(32):
                q=max(-1917,min(1917,-1984+i*128))
                if (axis==0 and s==1 and abs(q-736)<147) or (axis==2 and s==-1 and abs(q-480)<147):continue
                pos=P(q,s*1996,-143) if axis==2 else P(s*1996,q,-147)
                city.instance('rock'+str(i%5),pos,pi/2 if axis==0 else 0,(91,154+rng.random()*81,28),137,988)

    # 连续的岩背独立成网格，端面接近边界但不越界。开口的最后 16 米只有冻结拱面。
    for pick,(axis,sgn,gap,dy) in enumerate([(0,-1,None,0),(2,1,None,0),(0,1,736,-72),(2,-1,480,-60)]):
        for j in range(8):
            start=-2047.91+j*511.9775;stop=start+511.9775;middle=(start+stop)*.5
            loc=P(sgn*2047.94,middle) if axis==0 else P(middle,sgn*2047.94);panel=Mesh(248+j)
            def v(t,h):return P(0,t-middle,h) if axis==0 else P(t-middle,0,h)
            def wall_strip(a,b,lower=-166,upper=103):
                if b-a>.0001:panel.quad(v(a,lower),v(b,lower),v(b,upper),v(a,upper),'cliff',.881)
            if gap!=None and start<gap+6 and stop>gap-6:
                wall_strip(start,gap-6);wall_strip(gap+6,stop);wall_strip(gap-6,gap+6,-166,dy)
                for (a,y),(b,z) in zip(SECTIONS,SECTIONS[1:]):
                    if b>a:panel.quad(v(gap+a,dy+y),v(gap+b,dy+z),v(gap+b,103),v(gap+a,103),'cliff',.894)
            else:wall_strip(start,stop)
            city.put('perimeter_%s_%s'%(pick,j),panel,loc,far=1200)

def min_segment(p,a,b):
    v,u=b[0]-a[0],b[2]-a[2];s,q=p[0]-a[0],p[2]-a[2];t=min(1,max(0,(s*v+q*u)/(u*u+v*v)))
    return hypot(s-v*t,q-u*t)

def make_city():
    city=Plan();plaza(city);buildings(city);ornament(city)
    for i,(x,z,d) in enumerate([(-49,-63,7.144),(35,-60,8.458),(5,28,5.893),(-80,34,6.373),(51,-1,6.224)]):fountain(city,P(x,z),d,i)
    for key,path in ROUTES.items():trail(city,key,path)
    undercroft(city);dynamic_stock(city);city.end()
    for k,p in ROUTES.items():print(k,'设计折线',round(sum(norm(sub(a,b)) for a,b in zip(p,p[1:])),3))
    print('上、下交点',city.layers)


def dynamic_stock(city):
    runner=Mesh();runner.lathe(ORIGIN,[(.949,.001),(.949,.251),(.89,.331),(.172,.354),(.156,.287)],'limestone',.977,36)
    for i in range(14):
        t=tau*i/14;runner.beam((.217*cos(t),.362,.217*sin(t)),(.867*cos(t+.21),.343,.867*sin(t+.21)),.012,'foot',.788,4,caps=False)
    runner.beam((.74,.239,0),(.74,.676,0),.055,'wood',1,10);runner.ring((.74,0,0),.054,.614,.012,'gold',1,9)
    city.stock('mill_runner',runner)
    bag=Mesh();bag.lathe(ORIGIN,[(0,0),(.145,0),(.192,.092),(.164,.331),(.083,.378),(.066,.412),(.106,.479),(.049,.441),(0,.436)],'linen',1,14,6,.11);bag.ring(ORIGIN,.076,.39,.016,'cloth',1,16);city.stock('bag',bag)
    crumb=Mesh();crumb.ellipsoid(ORIGIN,(.027,.044,.031),'flour',.995,6,4,.167);city.stock('crumb',crumb)

if __name__=='__main__':make_city()
