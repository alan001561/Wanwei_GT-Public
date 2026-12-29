"""按水系和路口放样。网格只作寻址，桥梁和下穿段保留独立的顶点。"""
from h30_mesh import *
from h30_reef import crag,shelf
from random import Random
from collections import defaultdict

PORTS={
    "西栈":((-59,0,0),(-1,0,0),9.),
    "北脊":((0,0,-89),(0,0,-1),9.),
    "南汀":((0,0,47),(0,0,1),9.),
    "东庭":((60,0,-4),(1,0,0),8.),
    "叠浦":((-41,0,-78),norm((-4,0,-6)),sqrt(52)),
    "回水":((-42,0,32),norm((-4,0,6)),sqrt(52))
}
GATES={
    "D29_30":((-2048,-84,160),(-1,0,0)),
    "D25_30":((-544,-36,-2048),(0,0,-1)),
    "D30_35":((-544,-48,2048),(0,0,1))
}
JUNCTIONS={
    "结蜡岩":(-745,-41,137),"竹灯湾":(-1412,-68,258),
    "碧蕊关":(-232,15,-627),"滴水阁":(-552,-36,-1418),
    "芦花渡":(-106,-33,770),"照影潭":(-426,-78,1424),
    "千层台":(630,49,-154),"回声坞":(1160,2,-406),
    "龙骨滩":(1536,-48,278)
}
# 五个字段依次为路名、发点、落点、地质区和作者指定的过点。
LINES=[
    ("跨泉蜡桥","西栈","结蜡岩",0,[(-86,0,0),(-164,0,0),(-206,-1,0),(-248,-4,-21),(-302,-11,-31),(-385,-18,8),(-474,-28,6),(-525,-33,42),(-591,-36,117),(-661,-38,154)]),
    ("蜜层廊","结蜡岩","竹灯湾",1,[(-827,-43,108),(-882,-47,138),(-936,-54,206),(-1076,-59,231),(-1194,-58,195),(-1251,-61,244),(-1332,-64,279)]),
    ("玄青涧","竹灯湾","D29_30",2,[(-1514,-70,234),(-1607,-77,145),(-1688,-81,131),(-1791,-86,176),(-1885,-89,213),(-1951,-87,176),(-1998,-84,160)]),
    ("溯光岬","北脊","碧蕊关",3,[(0,0,-126),(26,2,-181),(31,4,-241),(-12,9,-315),(-80,12,-351),(-127,13,-441),(-209,16,-502),(-239,16,-563)]),
    ("倒悬岩庭","碧蕊关","滴水阁",4,[(-216,14,-720),(-287,11,-806),(-348,3,-904),(-368,-2,-1033),(-470,-14,-1117),(-548,-25,-1178),(-569,-31,-1302)]),
    ("灯芯北廊","滴水阁","D25_30",1,[(-525,-37,-1499),(-430,-42,-1592),(-434,-47,-1688),(-495,-45,-1779),(-559,-43,-1847),(-572,-38,-1943),(-544,-36,-1996)]),
    ("绡荷滩","南汀","芦花渡",5,[(0,0,88),(-16,-2,176),(20,-5,247),(89,-6,335),(73,-9,424),(-8,-14,476),(-66,-23,594),(-108,-31,681)]),
    ("听水折廊","芦花渡","照影潭",2,[(-92,-38,845),(-158,-41,946),(-264,-44,996),(-317,-57,1132),(-302,-64,1228),(-392,-73,1332)]),
    ("落金滩","照影潭","D30_35",5,[(-450,-78,1498),(-533,-75,1565),(-621,-63,1661),(-620,-58,1764),(-545,-53,1887),(-544,-48,1996)]),
    ("沉泉短径","叠浦","回水",2,[(-71,-4,-117),(-103,-8,-122),(-126,-13,-84),(-126,-14,-46),(-126,-14,0),(-126,-14,46),(-123,-13,85),(-95,-8,99),(-65,-4,71)]),
    ("绕柱采香路","结蜡岩","碧蕊关",3,[(-733,-39,42),(-666,-33,-54),(-709,-29,-163),(-706,-22,-279),(-603,-16,-384),(-578,-9,-533),(-461,-1,-603),(-325,9,-603)]),
    ("回巢旧道","结蜡岩","芦花渡",0,[(-746,-39,218),(-668,-33,348),(-606,-28,461),(-485,-24,540),(-410,-19,667),(-308,-23,701),(-207,-27,755)]),
    ("披金堤","东庭","千层台",1,[(106,0,-4),(180,3,22),(256,10,18),(350,18,-36),(458,31,-73),(527,41,-141)]),
    ("拱脊栈","千层台","碧蕊关",4,[(576,45,-244),(477,38,-291),(386,29,-442),(254,23,-537),(124,18,-561),(25,15,-646),(-84,15,-699),(-156,16,-678)]),
    ("铜花陉","千层台","回声坞",1,[(737,47,-142),(840,42,-208),(935,29,-293),(984,19,-390),(1096,6,-420)]),
    ("笛雨窟","回声坞","龙骨滩",4,[(1270,-6,-358),(1309,-14,-240),(1409,-21,-129),(1455,-29,-44),(1422,-35,62),(1497,-44,169)]),
    ("垂蜜好望岸","龙骨滩","芦花渡",5,[(1508,-49,392),(1359,-51,446),(1205,-53,542),(1013,-47,547),(845,-42,673),(692,-39,655),(569,-31,583),(416,-23,589),(310,-27,691),(164,-34,769),(26,-37,744)])
]

def xz(v): return v[0],0.,v[2]
def perp(d): return -d[2],0.,d[0]
def safe(a): return abs(a[0])<2047.999 and abs(a[2])<2047.999 and -451.99<a[1]<131.98
def lineangle(d): return atan2(d[0],d[2])
def flatpos(p,y): return p[0],y,p[2]

def path_samples(points,first,last,interval):
    result=[]
    for k in range(len(points)-1):
        a,b=points[k:k+2]
        L=length(sub(a,b))
        d=mul(norm(sub(a,points[k-1])),L) if k else mul(first,L)
        e=mul(norm(sub(points[k+2],b)),L) if k+2<len(points) else mul(last,L)
        if k:
            d=mul(norm(add(norm(sub(a,points[k-1])),norm(sub(b,a)))),L*.94)
        if k+2<len(points):
            e=mul(norm(add(norm(sub(b,a)),norm(sub(points[k+2],b)))),L*.94)
        # 等高跨度不吸收两端坡道的纵切线，桥底与桥面同步保持平直。
        if a[1]==b[1]: d,e=xz(d),xz(e)
        for i in range(max(3,round(L/interval))):
            t=i/max(3,round(L/interval))
            p=add(mix(a,b,t*t*(3-2*t)),add(mul(d,t*(t-1)**2),mul(e,t*t*(t-1))))
            result.append(p)
    return result+[points[-1]]

def at_end(key,guide,start):
    if key in PORTS:
        c,d,w=PORTS[key]
        return c,d if start else mul(d,-1),w
    if key in GATES:
        c,d=GATES[key]
        return sub(c,mul(d,16)),d,6.
    p=JUNCTIONS[key]
    outward=norm(xz(sub(guide,p)))
    return add(p,mul(outward,24)),outward if start else mul(outward,-1),8.

class Land:
    def __init__(self,lib):
        self.lib=lib
        self.faces=array("f")
        self.rails=array("f")
        self.items=[]
        self.routes=[]
        self.gates={}
        self.joints=defaultdict(list)
        self.areas={}
        self.used=set()
        self.count=0
        self.all_points=[]
        self.nearby=defaultdict(list)
        self.districts=[]

    def item(self,name,p,yaw=0.,s=1.,tier=1):
        if isinstance(s,(float,int)): s=(s,s,s)
        self.items.append([name,round3(p),round(yaw,5),round3(s),tier])

    def walk(self,m,a,b,c,tone,mat=PAVE):
        n=cross(sub(b,a),sub(c,a))
        if abs(n[1])<1.e-6: return
        if n[1]<0: b,c=c,b
        m.tri(a,b,c,tone,mat,U,[(p[0]*.25,p[2]*.25) for p in (a,b,c)])
        self.faces.extend((*a,*c,*b))

    def lane(self,m,a,b,c,d,tone,mat=PAVE):
        self.walk(m,a,b,c,tone,mat)
        self.walk(m,a,c,d,tone,mat)

    def wall(self,m,a,b,c,d,color,mat=STONE,collide=True,front=None):
        m.quad(a,b,c,d,color,mat,front)
        if collide: self.rails.extend((*a,*c,*b,*a,*d,*c))

    def guard(self,a,b):
        # 岩缘与栈道的防坠面紧贴真实边线，墙体双面参与物理查询。
        c,d=add(b,(0,1.13,0)),add(a,(0,1.13,0))
        self.rails.extend((*a,*c,*b,*a,*d,*c))

    def terrain(self,m,center,tier=0):
        self.lib.store(m)
        self.item(m.name,O,0,1,tier)
        self.areas[m.name]=round3(center)

    def scan(self):
        for i,(name,a,b,knots,pts) in enumerate(LINES):
            first,d,w=at_end(a,pts[0],True)
            last,e,r=at_end(b,pts[-1],False)
            path=path_samples([first]+pts+[last],d,e,6.5 if i==9 else 11.)
            sections=[]
            total=0.
            for j,p in enumerate(path):
                if j: total+=length(sub(p,path[j-1]))
                tangent=d if not j else (e if j==len(path)-1 else norm(xz(sub(path[j+1],path[j-1]))))
                right=perp(tangent)
                u=j/(len(path)-1)
                base=w*(1-u)+r*u
                offset=min(1,j*.26,(len(path)-j-1)*.26)
                wave=sin(i*1.72+total*.039)*1.56+sin(i*6.12+total*.018)*1.37
                reach=(max(0,cos(.016*total+2*i))**6)*7.82
                if i==9: reach=1.48
                width=base+offset*(wave+reach)
                if i==0 and -183<p[0]<-72: width=6.08
                if i==9 and abs(p[2])<62: width=5.363
                left=sub(p,mul(right,max(4.61,width-.51*offset*sin(total*.13))))
                far=add(p,mul(right,max(4.61,width+.94*offset*sin(total*.15))))
                sections.append((p,left,far,right,total))
                self.all_points.append((p,width,i))
                self.nearby[(floor(p[0]/64),floor(p[2]/64))].append((p,width,i))
            if a in JUNCTIONS: self.joints[a].append(sections[0][1:3])
            if b in JUNCTIONS: self.joints[b].append(sections[-1][1:3])
            self.districts.append(sections)
            series=([JUNCTIONS[a]] if a in JUNCTIONS else [])+path+([JUNCTIONS[b]] if b in JUNCTIONS else [])
            self.routes.append({"label":name,"a":a,"b":b,"p":[round3(p) for p in series]})

    def clear(self,pt,radius,skip=-1):
        u,v=floor(pt[0]/64),floor(pt[2]/64)
        steps=1+int((radius+22)//64)
        for i in range(u-steps,u+steps+1):
            for j in range(v-steps,v+steps+1):
                for p,width,which in self.nearby.get((i,j),[]):
                    if which!=skip and length(xz(sub(pt,p)))<radius+width+4: return False
        return True

    def island(self,label,center,outline,ports,core=False):
        m=Surface("ground"+str(self.count),label)
        self.count+=1
        rng=Random(945+self.count)
        for j,a in enumerate(outline):
            b=outline[(j+1)%len(outline)]
            # 从岸内至城心连续分层，接口边恰好共用两端点。
            rings=[0,.198,.432,.697,.93,1.] if core else [0,.54,.931,1.]
            for i in range(1,len(rings)):
                s,t=rings[i-1:i+1]
                color=tint(0xbc9271 if core else 0x977e66,0x657069,t*.79+rng.uniform(-.024,.024))
                self.lane(m,mix(center,a,s),mix(center,b,s),mix(center,b,t),mix(center,a,t),color)
            if any((length(sub(a,p))+length(sub(b,q))<.01 or length(sub(a,q))+length(sub(b,p))<.01) for p,q in ports):
                continue
            self.guard(a,b)
            y=center[1]
            d0,d1=norm(xz(sub(a,center))),norm(xz(sub(b,center)))
            for k,(lo,hi) in enumerate(((0,-.38),(-.38,-1.44),(-1.44,-4.8),(-4.8,-13.),(-13.,-29.))):
                self.wall(m,add(a,(0,lo,0)),add(b,(0,lo,0)),add(b,(0,hi,0)),add(a,(0,hi,0)),[0x796b52,0x745641,0x56605a,0x455356,0x374c51][k],STONE,False,d0)
            outer=norm(add(d0,d1))
            m.timber(add(a,(0,.02,0)),add(b,(0,.02,0)),.388,.176,0x816247,STONE)
            if j%4!=2:
                m.stem([add(a,(0,.863,0)),add(b,(0,.863,0))],.066,0xa56439,WOOD,6)
                n=max(1,round(length(sub(a,b))/4.4))
                for k in range(n+1):
                    p=mix(a,b,k/n)
                    m.stem([p,add(p,(0,1.063,0))],[.128,.101],0x754030,WOOD,7)
                    m.lathe(add(p,(0,.99,0)),[(0,.148),(.076,.156),(.172,.039)],0xd99b54,BRASS,7)
            else:
                m.stem([add(a,(0,.19,0)),add(b,(0,.19,0))],.349,0x566d69,STONE,6,hard=True)
            for k in range(max(1,int(length(sub(a,b))/6))):
                p=mix(a,b,rng.uniform(.18,.82))
                self.item("fern"+str((k+j)%3),sub(p,mul(outer,.81)),k+j*.72,rng.uniform(.91,1.81),2)
                if (j+k)%2==0: self.item("bloom%d_far"%((k+3*j+self.count)%6),sub(p,mul(outer,1.21)),j*.94,1.343,2)
            if core:
                p=add(mix(a,b,.5),mul(outer,4.74))
                if self.clear(p,3.2): self.item("wax"+str(j%3),add(p,(0,-3.,0)),j,1.52+.74*rng.random(),1)
        self.terrain(m,center)

    def hub(self):
        shore=[(-9,-89),(9,-89),(29,-86),(39,-71),(47,-56),(45,-42),(57,-26),(60,-12),(60,4),(57,13),(46,17),(42,29),(28,41),(9,47),(-9,47),(-18,42),(-31,41),(-36,36),(-48,28),(-55,18),(-59,9),(-59,-9),(-53,-21),(-55,-39),(-48,-55),(-51,-68),(-47,-74),(-35,-82),(-22,-83)]
        outline=[(x,0,z) for x,z in shore]
        self.island("主礁 · 炊烟台",(0,0,-21),outline,[(sub(p,mul(perp(d),w)),add(p,mul(perp(d),w))) for p,d,w in PORTS.values()],True)
        for key,c in JUNCTIONS.items():
            pts=[p for pair in self.joints[key] for p in pair]
            pts.sort(key=lambda p:lineangle(sub(p,c)))
            self.island(key,c,pts,self.joints[key])
        self.item("crown",(0,0,-61),0,1,0)
        self.item("glints",(0,0,-61),0,1,1)
        self.item("canopy",(0,0,-4.38),0,1,1)
        rng=Random(721)
        for k in range(17):
            p=(.51*sin(k*.8)-.72,-.001,-1.18-k*.91)
            if k<7 or k>8: self.item("pollen",p,k*.55,.79,3)
        for k in range(12):
            p=(5.74+k*.42,-.001,-13.83-k*.741)
            self.item("pollen",p,k,.652,3)
        for k in range(14):
            self.item("pollen",(9.5-k*.164,-.001,-14.2+k*1.139),k,.44,3)
        # 殿前留出通向四面的主街，花带分出支巷。
        for k,(x,z) in enumerate([(-7.1,-22.),(5.8,-29.),(-6.4,-37.3),(6.6,-46.4),(-32.,-5.),(33.,-13.),(-27.,27.),(19.,23.),(-37.,9.),(40.,-26.),(-33.,-48.),(27.,-54.),(-34.,-63.),(32.,-69.)]):
            self.item("lightpost",(x,0,z),-.98 if x>0 else 1.,1.,2)
            for j in range(12):
                a=k*2.4+j*.47
                p=add((x,0,z),polar(a,rng.uniform(.64,2.5)))
                self.item("bloom%d_far"%((k+int(j/9))%6) if j%3 else "fern1",p,a,rng.uniform(.737,1.481),2)
        for k,(x,z) in enumerate([(-36,-13),(28,-24),(-31,-52),(42,-31),(-33,19),(15,29),(23,-65),(-26,-67)]):
            self.item("wax%d"%(k%3),(x,-.7,z),k*.3,(1.37,1.8+k*.11,1.37),1)
        for k in range(10):
            a=tau*(k+.5)/10.
            for j in (-1,1):
                self.item("fern3",add(polar(a+.082*j,14.03,11.037),(0,0,-61)),a,1.373,1)

    def portals(self):
        for key,(p,d) in GATES.items():
            axis=Z if d[0] else X
            inside=sub(p,mul(d,16))
            m=Surface("port_"+key,"深青石边口 "+key)
            bed=[]
            for j in range(4):
                D=[-6,-3,0,3,6]
                a,b=(add(p,mul(axis,D[t])) for t in (j,j+1))
                if not j: bed.append(round3(a))
                bed.append(round3(b))
                self.lane(m,a,b,sub(b,mul(d,16)),sub(a,mul(d,16)),0x526369,SLATE)
            curve=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
            arch=[add(p,add(mul(axis,t),mul(U,h))) for t,h in curve]
            for a,b in zip(arch,arch[1:]):
                self.wall(m,a,b,sub(b,mul(d,16)),sub(a,mul(d,16)),0x465663,SLATE,True,sub(p,a))
            self.terrain(m,inside)
            self.gates[key]={"profile":bed,"arch":[round3(v) for v in arch],"kind":"deep_slate_01","stop":round3(sub(p,mul(d,10.)))}

    def road(self,i):
        name,a,b,biome,_=LINES[i]
        sections=self.districts[i]
        rng=Random(5872+i)
        cool=[0x8b7e6a,0x987654,0x677270,0x879063,0x646666,0x938365][biome]
        for k in range(0,len(sections)-1,16):
            m=Surface("ridge%d_%d"%(i,k),name+" · 岩台")
            deco=Surface("edge%d_%d"%(i,k),name+" · 沿路细部")
            spans=sections[k:k+17]
            for j,(prev,nxt) in enumerate(zip(spans,spans[1:])):
                step=j+k
                p,l,r,n,d0=prev
                q,L,R,N,d1=nxt
                bridge=i==0 and -191.<(p[0]+q[0])*.5<-75.
                tunnel=i==9 and abs(p[2])<60.
                gate=b in GATES and step>=len(sections)-6
                cut=(biome in (1,4) and (step+i*7)%23<11) or gate
                t=step+i*7
                c=scale(0x975b38 if bridge else cool,.98+.037*sin(d0*.113))
                # 保留路心点和两道磨亮的路缘，每个可走三角形同时写入碰撞流。
                for side,A,B in ((-1,l,L),(1,r,R)):
                    a1=mix(A,p,.129)
                    b1=mix(B,q,.129)
                    self.lane(m,p,q,b1,a1,c,WOOD if bridge else PAVE)
                    self.lane(m,a1,b1,B,A,scale(c,.748),STONE)
                    self.guard(A,B)
                    low=-1.018 if bridge else (-23.7-8.7*sin(d0*.007))
                    C,D=add(B,(0,low,0)),add(A,(0,low,0))
                    self.wall(m,A,B,C,D,0x704534 if bridge else 0x4a504d,WOOD if bridge else STONE,False,mul(n,side))
                    inside=sub(A,mul(n,side*.13))
                    inside2=sub(B,mul(N,side*.13))
                    if bridge or (not tunnel and (step%8<5 or cut)):
                        self.rail(deco,inside,inside2,not bridge,step)
                    else:
                        m.stem([A,B],[.34,.37],0x676458,STONE,5,False,True)
                    if bridge and abs(p[0]+126)>21 and j%2==1:
                        m.stem([add(A,(0,-28.,0)),add(A,(0,-.82,0))],[1.22,.591],0x54413a,WOOD,7)
                        m.stem([add(A,(0,-5.,0)),add(B,(0,-.89,0))],[.317,.194],0x916045,WOOD,6)
                    if not bridge and not tunnel:
                        depth=8.4 if biome==2 else 4.1
                        # 沿坡蜿蜒水带，河床与岩台有余量相交。
                        w0=add(A,(0,-depth,0))
                        w1=add(B,(0,-depth,0))
                        wide=12.8+6.34*sin(t*.22)+12*(side>0 and biome in [2,5])
                        e0=add(w0,mul(n,side*wide))
                        e1=add(w1,mul(N,side*(12.8+6.34*sin((t+1)*.22)+12*(side>0 and biome in [2,5]))))
                        if safe(e0) and safe(e1) and not gate:
                            m.quad(w0,w1,e1,e0,0x287776 if biome!=5 else 0x397e70,WATER,U,uvscale=((d1-d0)/3.,wide/3.))
                            if side>0 and step%3==0:
                                deco.stem([add(w0,mul(n,.21)),add(mix(w0,w1,.45),mul(n,.47)),add(w1,mul(N,.18))],[.026,.079,.018],0x8bcac0,FOAM,4,False)
                    if gate or tunnel or bridge: continue
                    if (step+side+biome)%3==0:
                        point=mix(A,p,.238)
                        yaw=lineangle(mul(n,-side))
                        if (step+biome)%5==0: self.item("lightpost",point,yaw,1.041,2)
                        else: self.item("fern"+str((t+side)%3),point,t,1.674,2)
                    if step%5==0 and side==1:
                        for th in range(4):
                            self.item("bloom%d_far"%biome,mix(A,p,.14+th*.062),t+th,1+rng.random(),2)
                    if step%4==0:
                        far=add(A,mul(n,side*(23.2+13.6*sin(.126*t+side))))
                        h=48.+25.*sin(.13*step+side)+6.34*biome
                        if max(abs(far[0]),abs(far[2]))<2009 and length(xz(far))>105 and self.clear(far,16.):
                            self.item("rock%d"%((t+side)%4),add(far,(0,-24.,0)),t*.17,(17.,min(h+28.,(127.-far[1]+24.)*.79),15.7),0)
                    if (step+side)%8==0:
                        far=add(A,mul(n,side*6.21))
                        if max(abs(far[0]),abs(far[2]))<2023 and self.clear(far,2.6,i):
                            self.item("wax%d"%((step+side)%3),add(far,(0,-4.31,0)),t,(1.291,1.174+.63*sin(t),1.35),1)
                if bridge:
                    self.wall(m,add(l,(0,-1.,0)),add(r,(0,-1.,0)),add(R,(0,-1.,0)),add(L,(0,-1.,0)),0x533522,WOOD,True,(0,-1,0))
                    for v in range(6):
                        deco.stem([add(mix(l,L,v/6),(0,.004,0)),add(mix(r,R,v/6),(0,.004,0))],.018,0x623c2c,WOOD,4,False)
                    deco.stem([add(l,(0,-1.05,0)),add(r,(0,-1.05,0))],.318,0x985239,WOOD,6)
                if cut:
                    def arch(pos,left,right,v,tan,end):
                        if end:
                            axis=Z if b=="D29_30" else X
                            if dot(axis,tan)<0: axis=mul(axis,-1)
                            return [add(pos,add(mul(axis,x),mul(U,y))) for x,y in ((-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0))]
                        ht=min(27.64+8.1*sin(v*.142),124.-pos[1])
                        if gate: ht=10.+(len(sections)-1-v)*1.38
                        return [left,add(left,(0,ht*.62,0)),add(mix(left,pos,.31),(0,ht*.91,0)),add(pos,(0,ht,0)),add(mix(right,pos,.31),(0,ht*.88,0)),add(right,(0,ht*.61,0)),right]
                    tail=arch(p,l,r,step,n,False)
                    head=arch(q,L,R,step+1,N,gate and step+2==len(sections))
                    for h in range(6):
                        self.wall(m,tail[h],tail[h+1],head[h+1],head[h],scale(0x455b5e,1+.14*sin(h+step*.31)),STONE,True,sub(p,tail[h]))
                    if step%5==0: m.stem(tail,.363,0x766449,STONE,6,False,True)
                if not cut and not bridge and not tunnel and step%11==0:
                    self.item("guide",mix(r,p,.268),lineangle(mul(n,-1)),1.2,1)
            center=spans[len(spans)//2][0]
            self.terrain(m,center,0)
            if len(deco.pos)>0: self.terrain(deco,center,2)

    def rail(self,m,a,b,stone,step):
        color=0x757467 if stone else 0x935233
        n=max(1,round(length(sub(a,b))/4.8))
        m.stem([add(a,(0,.861,0)),add(b,(0,.861,0))],.083,0x9f6d40,WOOD,5,False)
        for k in range(n):
            p=mix(a,b,k/n)
            m.stem([p,add(p,(0,1.136,0))],[.161,.101],color,STONE if stone else WOOD,6,False)
            m.lathe(add(p,(0,1.051,0)),[(0,.164),(.066,.171),(.194,.042)],0xd99946 if k else 0xf4c66c,BRASS if k else LIGHT,6)

    def cavern(self):
        rng=Random(7144)
        m=Surface("vault","深层玄岩 · 天穹与伏流")
        top=[]
        bottom=[]
        for k in range(61):
            row=[]
            bed=[]
            z=(k-30)*2047./30
            for j in range(61):
                x=(j-30)*2047./30
                height=104.+7.34*sin(1.243*j)+11.57*cos(1.872*k+j*.772)+rng.uniform(-7.,7.)
                row.append((x,height,z))
                bed.append((x,-127.+13.*cos(j*.74)+9.*sin(k*.57),z))
            top.append(row)
            bottom.append(bed)
        m.grid(top,lambda u,v:scale(0x304459,.93+.23*sin(tau*7*u+34*v)),STONE,hard=True)
        m.grid(bottom,0x152d39,STONE,flip=True,hard=True)
        # 四周是整岩；洞口的最后十六米在相应凹口内收束。
        for a in range(4):
            n=polar(a*pi*.5)
            axis=perp(n)
            opening=None
            for p,d in GATES.values():
                if dot(n,d)>.99: opening=dot(axis,p)
            coords=[-2047.+i*4094./45. for i in range(46)]
            if opening is not None:
                coords=[t for t in coords if abs(t-opening)>9.]
                coords+= [opening-6.,opening+6.]
                coords.sort()
            for lo,hi in zip(coords,coords[1:]):
                if opening is not None and lo<opening<hi: continue
                p=add(mul(n,2047.1),mul(axis,lo))
                q=add(mul(n,2047.1),mul(axis,hi))
                m.quad(add(p,(0,-155,0)),add(q,(0,-155,0)),add(q,(0,131,0)),add(p,(0,131,0)),0x394752,STONE,mul(n,-1))
        self.terrain(m,O,-1)
        m=Surface("lagoon","泉眼下的翡翠内海")
        for i in range(48):
            a=tau*i/48.
            b=tau*(i+1)/48.
            m.tri((0,-17.9,0),polar(a,224.,-17.9),polar(b,224.,-17.9),0x2b7974,WATER,U)
        for j in range(4):
            a=j*pi*.50+.422
            p=polar(a,112.)
            if not self.clear(p,5): continue
            path=[add(p,(sin(t*.11)*1.44,t,cos(t*.04)*.657)) for t in (-18,-13,-6,0,6,12,18,25,30,36,41,44,49)]
            m.stem(path,[1.62-.078*k for k in range(13)],0x6facaa,WATER,7,False)
            for k in range(4):
                m.ring(add(p,(.2,-17.796,.38)),2.674+k*1.762,.132-.022*k,0x84cfc2,FOAM,22,U,5,.78)
            self.item("rock1",add(p,(0,42.,0)),a,(9.,51.,9.),0)
        self.terrain(m,O,0)
        for j in range(70):
            a=j*2.4
            r=74.+(j%7)*19.+rng.random()*23.
            p=polar(a,r,-26.)
            if self.clear(p,13.) and not (-60<p[0]<61 and -94<p[2]<55):
                self.item("rock%d"%(j%4),p,a,(11.+rng.random()*9.,51.+52.*rng.random(),12.+rng.random()*6.),0)
        for j in range(23):
            a=j*2.4
            p=polar(a,38.+rng.uniform(9.,71.),45.+rng.uniform(.7,17.))
            self.item("rock2",p,a,(12.,53.,13.),0)
            self.item("fern3",p,a,3.2,1)
        for j in range(130):
            p=(rng.uniform(-1970,1970),-139.,rng.uniform(-1970,1970))
            if self.clear(p,51.) and length(xz(p))>208:
                self.item("rock%d"%(j%4),p,rng.uniform(-3,3),(41.,rng.uniform(163.,204.),36.),0)

    def finish(self):
        self.scan()
        self.hub()
        for j in range(len(LINES)): self.road(j)
        self.portals()
        self.cavern()
        with (ART/"30_walk.h30").open("wb") as file:
            file.write(b"WALK30\x00\x01")
            file.write(struct.pack("<ii",len(self.faces)//9,len(self.rails)//9))
            self.faces.tofile(file)
            self.rails.tofile(file)
        writejson(ART/"30_country.json",{"objects":self.items,"terrain":self.areas,"routes":self.routes,"gates":self.gates,"joints":JUNCTIONS})
        print(f"走面 {len(self.faces)//9:,}，立面及桥底 {len(self.rails)//9:,}，环境实例 {len(self.items):,}，放样 {sum(s[-1][-1] for s in self.districts):.3f} 米（未计平台，非实走）")

def make(lib): Land(lib).finish()
