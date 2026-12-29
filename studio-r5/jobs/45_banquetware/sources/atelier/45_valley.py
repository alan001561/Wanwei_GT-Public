"""北庭岛内局部米坐标。只在根节点下偏移 Spawn，宿主世界偏移由外部一次性施加。"""
from street import *
import sys

Y0=-228
HOME=(8192,Y0,-8192)
def V(x,y,z):return (x,y,z)
def vec(p):return [round(float(a),5) for a in p]
def turn(a):return (cos(a),0,sin(a))
def mean(points):
    return tuple(sum(p[i] for p in points)/len(points) for i in range(3))
def dist(p,q):return length(diff(p,q))
def side(p,q):return norm((q[2]-p[2],0,p[0]-q[0]))
def tri(m,a,b,c,mat,col,uv):
    if cross(diff(b,a),diff(c,a))[1]<0:
        b,c=c,b
        uv=[uv[0],uv[2],uv[1]]
    m.tri([a,b,c],mat,col,uv)
def spline(points,steps=9.):
    # 向心弦长控制切线，避免陡弯处压缩宽度。
    result=[]
    for i,(a,b) in enumerate(zip(points,points[1:])):
        before=points[max(i-1,0)];after=points[min(i+2,len(points)-1)]
        length0=dist(a,b)
        ta=mul(norm(diff(b,before)),length0*.854)
        tb=mul(norm(diff(after,a)),length0*.854)
        if abs(a[1]-b[1])<.001:
            ta=(ta[0],0,ta[2]);tb=(tb[0],0,tb[2])
        else:
            dy=b[1]-a[1]
            ta=(ta[0],dy,ta[2]);tb=(tb[0],dy,tb[2])
        n=max(2,int(length0/steps+.65))
        for k in range(n):
            t=k/n
            result.append(plus(plus(mul(a,2*t**3-3*t*t+1),mul(b,-2*t**3+3*t*t)),
                         plus(mul(ta,t**3-2*t*t+t),mul(tb,t**3-t*t))))
    return result+[points[-1]]

class Town:
    def __init__(self,bank_name='45_valley'):
        self.bank=Bank(bank_name)
        self.prefix='45_' if bank_name=='45_valley' else bank_name+'_'
        self.seed=random.Random(4526)
        self.ground=[];self.blocks=[];self.pieces=[];self.instances=[]
        self.edges=[];self.points={};self.gates=[]
        self.kitchens=[];self.stories=[];self.lights=[];self.tables=[]
        self.views=[];self.shore=[];self.solids=[]
        self.ribbon=[];self.roots=[]
        self.count=0
    def asset(self,key,m,center,reach=230,detail=False,shadows=True):
        if not m.parts:return
        key=self.prefix+key
        # 每段在自己的局部原点保存。减小贴花在 8 km 处的数值抖动。
        for s in m.parts.values(): s.v=[diff(p,center) for p in s.v]
        self.bank.add(key,m)
        self.pieces.append([key,vec(center),reach,int(detail),int(shadows)])
    def add(self,id,p,yaw=0,s=1,reach=146,near=29,group=''):
        if isinstance(s,(int,float)):s=(s,s,s)
        self.instances.append(['45_'+id,vec(p),round(yaw,6),vec(s),int(reach),int(near),group])
    def block(self,p,dim,yaw=0,kind='wall',gate=''):
        self.blocks.append([vec(p),vec(dim),round(yaw,6),kind,gate])
    def point(self,key,p):
        p=tuple(vec(p))
        if key in self.points: assert dist(self.points[key],p)<.005,(key,p,self.points[key])
        self.points[key]=p
    def link(self,title,k1,k2,path,kind):
        self.point(k1,path[0]);self.point(k2,path[-1])
        self.edges.append([title,k1,k2,[vec(p) for p in path],kind])
    def floor_quad(self,points,place='road'):
        for ix in [(0,1,2),(0,2,3)]:
            a,b,c=[points[q] for q in ix]
            if cross(diff(b,a),diff(c,a))[1]<0:b,c=c,b
            assert cross(diff(b,a),diff(c,a))[1]>.002,(place,a,b,c)
            self.ground.append([vec(a),vec(b),vec(c),place])
    def plaza(self,name,c,w,l,front=False):
        g=self.seed
        x,h,z=c;xl=x-w*.5;xr=x+w*.5;za=z-l*.5;zb=z+l*.5
        points=[(xl,h,za),(xl,h,zb),(xr,h,zb),(xr,h,za)]
        self.floor_quad(points,name)
        m=Mesh()
        # 露台的压顶、砖石面、腹墙、下部收脚，不在桥下铺第二张挡路地面。
        profile=[(0,-.02),(0,-.29),(-.23,-.42),(-.23,-.83),(-.68,-.97),(-.91,-3.94),(-1.8,-6.26),(-3.2,-8.25)]
        for j in range(4):
            a=points[j-1];b=points[j]
            p=norm(diff(a,c));q=norm(diff(b,c))
            rows=[]
            for off,y in profile:
                rows.append([shift(plus(a,mul(p,off)),y=y),shift(plus(b,mul(q,off)),y=y)])
            m.grid(rows,'stone','675c51',lambda k,v:(k*dist(a,b)/2.1,v*.61))
            m.tube([shift(a,y=-.45),shift(b,y=-.45)],.122,'slate','8d7c67',6,repeat=dist(a,b)*.68)
        m.quad([shift(q,y=-.0096) for q in points],'slate','534e45',[(a*.63,b*.63) for a,_,b in points])
        self.asset('basement_'+name,m,c,412)
        # 磨青石采用错缝条铺，板间留 9 mm，顶部与三角碰撞相同。
        nx=round(w/(1.14 if front else 1.43))
        nz=round(l/(.665 if front else .814))
        sw,sl=w/nx,l/nz
        floor=Mesh()
        for j in range(nz):
            xs=[xl]+[xl+sw*(k+.5 if j%2 else k+1) for k in range(nx if j%2 else nx-1)]+[xr]
            for k in range(len(xs)-1):
                a,b=xs[k],xs[k+1]
                ax=(a+b)/2;az=za+(j+.5)*sl
                color=g.choice(['9a9586','a49985','a39c89','968f7f','8a8f82'])
                if abs(ax-x)<1.7:color=g.choice(['b8ac92','aca48e','aca28b'])
                if (j in (1,nz-2)) or min(ax-xl,xr-ax)<1.66:color='747b70'
                wear=front and -13<ax<14 and -14<az<9
                hue=ramp(color,g.uniform(.91,1.07))
                border=.019 if wear else .006
                x1=a+border;x2=b-border;z1=az-sl*.5+border;z2=az+sl*.5-border
                foot=[(x1,h,z1),(x1,h,z2),(x2,h,z2),(x2,h,z1)]
                floor.quad(foot,'slate',hue,[(v[0]*.57,v[2]*.57) for v in foot])
                if wear:
                    outer=[(a+.005,h-.008,az-sl*.5+.005),(a+.005,h-.008,az+sl*.5-.005),
                           (b-.005,h-.008,az+sl*.5-.005),(b-.005,h-.008,az-sl*.5+.005)]
                    for ix in range(4):
                        floor.quad([foot[ix-1],outer[ix-1],outer[ix],foot[ix]],'slate',ramp(hue,.82+.046*ix))
                if wear and g.random()<.087:
                    t=g.uniform(.22,.74)
                    p0=mix(foot[0],foot[1],t)
                    path=[shift(p0,x=.082*q,y=.0011,z=.021*sin(q*.85+k)+.016*q) for q in range(g.randint(3,7))]
                    floor.tube(path,.0036,'slate','736657',4,ratio=.5)
        self.asset('flag_'+name,floor,c,327,False,False)
        for i,q in enumerate(points):
            self.add('pier',shift(mix(q,c,.18),y=-1.95),i*pi/2,(5.51,h+93.,5.51),402,65)
        if front:
            # 入口地面。嵌铜「水线」从回望台分向案板与宴桌。
            d=Mesh()
            for x0 in [-1.21,1.21]:
                path=[(x0+.076*sin(t*.57),.0023,-22+t*.407) for t in range(86)]
                d.tube(path,.013,'gold','ba8748',6,.36,hint=(1,0,0))
                for k in range(18):
                    p=path[k*4+8]
                    for s in [-1,1]:
                        d.tube([p,shift(p,x=s*.084,z=-.123),shift(p,x=s*.023,z=-.286)],
                               [.011,.019,.006],'tile','365f5d',5,.39,hint=(1,0,0))
            for r,material,color in [(2.39,'tile','326360'),(2.53,'gold','be9652'),(2.62,'tile','557770')]:
                d.hoop((0,.002,0),r,.027,material,color,64,5,slim=.07)
            for sign in [-1,1]:
                trench=sign*11.24
                for k in range(34):
                    p=(trench,.002,-17+k*.81)
                    d.block(p,(.227,.006,.798),'slate','465750',0)
                    for j in range(5):
                        d.block(shift(p,y=.003,z=(j-2)*.146),(.191,.004,.047),'iron','293631')
            self.asset('threshold',d,(0,0,0),64,False,False)
        for sx in [-1,1]:
            for sz in [-1,1]:
                # 屋外碎石、竹篱与缘苔避开十字交通线。
                bx=x+sx*(w*.5-3.42);bz=z+sz*(l*.5-3.31)
                self.add('bamboo',(bx,h,bz),g.random()*tau,g.uniform(.91,1.36),137,31,'edge')
                self.add('reef',(bx,h-.078,bz),g.random()*tau,(1.54,.74,1.02),138,34)
                self.block((bx,h+.436,bz),(2.74,1.02,1.89),kind='rim')
                for k in range(9):
                    p=(bx+g.uniform(-1.81,1.81),h,bz+g.uniform(-1.91,1.91))
                    self.add('grass',p,k*1.78,g.uniform(.49,1.13),62,20,'edge')
        self.roots.append([vec(c),w,l])

    def ribbon_road(self,title,start,end,controls,width=8.,kind='ridge',step=9.,raw=False):
        path=controls if raw else spline(controls,step)
        self.link(title,start,end,path,kind)
        g=self.seed
        ring=kind=='ring'
        is_gate=kind=='gate'
        self.ribbon.extend(path)
        bounds=[]
        for j,p in enumerate(path):
            a=path[max(0,j-1)];b=path[min(len(path)-1,j+1)]
            d=side(a,b)
            if ring:d=norm((p[0],0,p[2]+211))
            width0=width*(1 if kind in ['ring','bridge','gate','tunnel'] else
                 1+.108*sin(pi*j/(len(path)-1))*sin(.53*j))
            if is_gate:width0=12
            bounds.append((plus(p,mul(d,-width0*.5)),plus(p,mul(d,width0*.5))))
        m=Mesh();decor=Mesh();run=0.;start_seg=0
        for i in range(len(path)-1):
            p=path[i];q=path[i+1]
            a,b=bounds[i];d,c=bounds[i+1]
            s=dist(p,q);w=dist(a,b)
            assert s>.1 and max(p[1],q[1])+Y0<-96,(title,i,p,q)
            # 路形使用同一对角线给地面、精确逐层查询和三角碰撞。
            self.floor_quad([a,b,c,d],kind)
            basecolor='858579' if not ring else 'a4947b'
            if is_gate:basecolor='6f7980'
            uv=[(0,run),(w*.52,run),(w*.52,run+s*.45),(0,run+s*.45)]
            tri(m,a,b,c,'slate',ramp(basecolor,.98+.034*cos(.94*i)),uv[:3])
            tri(m,a,c,d,'slate',ramp(basecolor,.98+.034*cos(.94*i)),[uv[0],uv[2],uv[3]])
            # 贴合三角面的纵向嵌边、横缝和落水口。
            def surface(t,u,h=.002):
                if t<=u: v=plus(a,plus(mul(diff(b,a),u),mul(diff(c,b),t)))
                else:v=plus(a,plus(mul(diff(c,d),u),mul(diff(d,a),t)))
                return shift(v,y=h)
            if not is_gate:
                n=max(2,round(s/(1.51 if kind=='ridge' else .944)))
                for j in range(n):
                    t=(j+.167)/n
                    for v0,v1 in [(0,t),(t,1)]:
                        if v1-v0<.028:continue
                        pts=[surface(t,v0),surface(t,v1),surface(t+.012/s,v1),surface(t+.012/s,v0)]
                        decor.quad(pts,'ink','574f45')
                    if j%2==0:
                        for u in (.26,.5,.74):
                            aa=(j+.24)/n;bb=min(1,(j+1.07)/n)
                            decor.quad([surface(aa,u),surface(aa,u+.004),surface(bb,u+.004),surface(bb,u)],'ink','625d52')
                for t in (.064,.936):
                    m.tube([surface(0,t,.003),surface(t,t,.003),surface(1,t,.003)],.032,
                           'gold' if ring else 'slate','c49c57' if ring else '6e6656',4,.17,hint=side(p,q))
            drop=.94 if kind in ['ring','bridge','tunnel'] else 3.9
            for sign,(left,right) in enumerate([(a,d),(b,c)]):
                sign=-1 if sign==0 else 1
                ds=dist(left,right)
                inward=norm(diff(p,left));inward1=norm(diff(q,right))
                # 山墙逐层承重，桥板下留足通行高度。
                for h1,h2,offset,clr in [(0,-.28,0,'827764'),(-.28,-.44,.079,'514a44'),(-.44,-drop,.099,'676459')]:
                    pp=plus(left,mul(inward,offset));qq=plus(right,mul(inward1,offset))
                    m.quad([shift(pp,y=h1),shift(qq,y=h1),shift(qq,y=h2),shift(pp,y=h2)],
                           'stone',clr,[(0,0),(ds*.52,0),(ds*.52,abs(h2-h1)*.58),(0,abs(h2-h1)*.58)],
                           flip=(sign<0) != ring)
                if is_gate:continue
                if not ring:
                    m.tube([shift(left,y=.021),shift(right,y=.021)],.119,'slate','9e9079',5,repeat=s*.66)
                if kind in ['bridge','tunnel'] and i>0 and i<len(path)-2:
                    for h in (.42,.89):
                        m.tube([shift(left,y=h),shift(right,y=h)],.047,'wood','845a3a',6,repeat=s*.74)
                    n=max(1,int(s/2.61))
                    for j in range(n):
                        v=mix(left,right,j/n)
                        m.tube([v,shift(v,y=.89),shift(v,y=1.056)],[.082,.061,.072],'wood',EDGE,6)
                        m.hoop(shift(v,y=.848),.064,.009,'gold',BRASS,7,4)
                if kind=='ridge':
                    # 蜿蜒驿道两侧是同高岩肩，间隔留出泄水沟与望谷口。
                    extent=4.3+1.82*sin(i*.48+sign)
                    u=plus(left,mul(inward,-extent));v=plus(right,mul(inward1,-extent))
                    pitch=.38*sin(i*.92+sign*.37)
                    near=shift(u,y=pitch-.18);far=shift(v,y=.38*sin((i+1)*.92+sign*.37)-.18)
                    m.quad([left,right,far,near],'moss','77744e',
                           [(0,0),(ds*.38,0),(ds*.38,1.45),(0,1.45)],flip=sign<0)
                    m.quad([near,far,shift(far,y=-9),shift(near,y=-9)],'stone','635e55',
                           [(0,0),(ds*.38,0),(ds*.38,2.64),(0,2.64)],flip=sign<0)
                    if i%2==1:
                        scale=g.uniform(.68,1.9)
                        v=shift(mix(left,u,.54),y=-.35)
                        if max(abs(v[0]),abs(v[2]))<2036:self.add('reef',v,g.uniform(0,tau),(2.14,scale,2.21),119,32,'edge')
                    for t in range(2):
                        v=mix(left,right,g.uniform(.13,.87))
                        v=plus(v,mul(inward,-g.uniform(.17,.57)))
                        self.add('grass',v,g.uniform(0,tau),g.uniform(.58,1.31),47,18,'edge')
                    if (i+sign)%11==0 and max(abs(u[0]),abs(u[2]))<2024:
                        self.add('bamboo',shift(u,y=-.407),g.uniform(0,tau),g.uniform(1.2,2.41),137,37,'edge')
            if kind in ['bridge','ring','tunnel']:
                m.quad([shift(v,y=-drop) for v in [a,b,c,d]],'wood' if ring else 'stone','584735',
                       [(0,0),(w*.43,0),(w*.43,s*.43),(0,s*.43)],flip=ring)
            if not is_gate and not ring and i>0 and i<len(path)-2:
                if i%6==2:
                    x=a if i%12==2 else b
                    r=norm(diff(p,x))
                    v=plus(x,mul(r,.31))
                    self.add('waylamp',v,atan2(-r[2],r[0]),1,177,25)
                    self.block(shift(v,y=1.28),(.28,2.56,.28),kind='pole')
                if kind in ['bridge','tunnel'] and i%4==1:
                    for u in (a,b):
                        v=mix(u,p,.18)
                        if abs(v[2]+211)>11.0 or abs(v[0])<18:
                            self.add('pier',shift(v,y=-.78),0,(1.33,v[1]+110,1.33),426,70)
                if kind=='ridge' and i%3==1:
                    # 避开边口，抬升基岩，形成连续峭壁与沟谷。
                    if max(abs(p[0]),abs(p[2]))<2015:
                        v=shift(p,y=-31)
                        self.add('reef',v,g.uniform(0,tau),(15,21,21),379,107)
                        side_rock=49 if sin(i*.168)>.04 else -44
                        v=plus(shift(p,y=-56),mul(side(p,q),side_rock))
                        if max(abs(v[0]),abs(v[2]))<1980:
                            self.add('reef',v,g.uniform(0,tau),(22,g.uniform(28,82),29),377,111)
            run+=s*.45
            if (i-start_seg>=11 or i==len(path)-2):
                # 接应段以 8 米中点作局部原点，使两端在文件和岛内单精度上都恰好落到边线。
                center=mix(path[0],path[-1],.5) if is_gate else mean(path[start_seg:i+2])
                tag='road_%03d'%self.count
                self.asset(tag,m,center,498 if ring else 311)
                self.asset(tag+'_joints',decor,center,119,True,False)
                m=Mesh();decor=Mesh()
                self.count+=1;start_seg=i+1

    def gate(self,id,p,inward,along):
        q=lambda d,u=0,h=0: shift(plus(plus(p,mul(inward,d)),mul(along,u)),y=h)
        seg=[q(16),q(10),p]
        self.ribbon_road(id+' 接应',id+'_16',id,seg,12,'gate',raw=True)
        cross_section=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
        profile=[q(0,*pair) for pair in cross_section]
        m=Mesh()
        for i in range(6):
            a,b=cross_section[i:i+2]
            points=[q(0,*a),q(0,*b),q(16,*b),q(16,*a)]
            m.quad(points,'slate','7a786b',[(0,0),(3,0),(3,6),(0,6)],flip=id=='D44_45')
            self.solids.append([vec(v) for v in points])
            for h in (4,9,14):
                # 包边退到净空剖面之外。边墙的饰条朝岩侧加厚。
                def rib(pair):
                    x,y=pair
                    return q(h,x+(.126 if x>0 else -.126 if x<0 else 0),
                             y+(.132 if y>=7 else 0))
                t0=rib(a);t1=rib(b)
                m.tube([t0,t1],.092,'stone','917458',6)
        for side_sign in (-1,1):
            a=q(8,side_sign*7,3.5)
            self.block(a,(16,7,2) if id=='D44_45' else (2,7,16),kind='gatewall')
            self.add('waylamp',q(19,side_sign*5.72),0,1,172,23)
        screen=q(10)
        self.block(shift(screen,y=2.81),(11.995,5.62,.28),pi/2 if id=='D44_45' else 0,'travel',id)
        self.asset('vault_'+id,m,q(8),328)
        self.gates.append(dict(id=id,point=vec(p),inward=vec(inward),along=vec(along),
                 cut=[vec(v) for v in profile],samples=[vec(q(0,t)) for t in (-6,-3,0,3,6)],
                 terminal=vec(screen),material='deep_slate_01',height=7))

    def balcony(self):
        center=(0,22,-211)
        def at(a,r=76,y=0):return plus(center,polar(r,a,y))
        def spot(j,r=76,y=0):return at(pi/2-j*tau/96,r,y)
        legs=['rs','re','rn','rw','rs']
        for k in range(4):
            path=[spot(k*24+j) for j in range(25)]
            self.ribbon_road('环楼 · '+['东南宴廊','东北暖阁','西北听风','西南观瀑'][k],
                             legs[k],legs[k+1],path,17.6,'ring',raw=True)
        for k in range(8):
            m=Mesh()
            j0=k*12
            for side_sign in [-1,1]:
                rows=[]
                for r,h in [(0,9.64),(3.6,7.81),(6.8,6.79),(9.11,6.43),(10.476,6.63)]:
                    rows.append([spot(j0+j*.5,76+side_sign*r,h+.436*cos(pi*j/12)**6) for j in range(25)])
                m.grid(rows,'tile','36545a',lambda i,j:(i*.54,j*.812),flip=side_sign>0)
                m.grid([[shift(q,y=-.24) for q in row] for row in rows],'wood','734733',
                       lambda i,j:(i,j*.8),flip=side_sign<0)
                m.tube(rows[-1],.188,'tile','5f8481',7,repeat=13)
                m.tube([shift(q,y=-.314) for q in rows[-1]],.186,'wood','aa5a35',6,repeat=11)
                m.tube([spot(j0+j,76+side_sign*6.55,6.116) for j in range(13)],.202,'wood','854229',7,repeat=16)
                for j in range(24):
                    m.tube([row[j] for row in rows],.055,'tile','5c7671',5,repeat=5)
                    if j%2==0:
                        m.tube([shift(row[j],y=-.337) for row in rows],.116,'wood','8b583d',5,repeat=8)
            m.tube([spot(j0+j*.5,76,9.88+.43*cos(pi*j/12)**6) for j in range(25)],.37,'tile','50736d',9)
            for j in range(j0,j0+12):
                a=pi/2-j*tau/96
                for sign in (-1,1):
                    if j%24 in [0,1,23]:continue
                    p=spot(j,76+6.55*sign)
                    self.add('trellis',p,-a+pi*.5,1,432,33)
                    self.block(shift(p,y=3.05),(.55,6.1,.55),kind='pole')
                    if j%2==0:
                        self.add('lamp',spot(j+.5,76+6.59*sign,5.96),-a,1.45,413,44)
                        self.add('lamp',spot(j+.5,76+10*sign,6.415),-a,2.1,393,57)
                    # 栏杆与阻挡改由整区沿实际入廊宽度统一截断，开间不再跟着柱距留白。
                if j%4==2:
                    v=spot(j)
                    # 横河桥腹的柱础避开下层路心。
                    if abs(v[2]+211)>12.1 and abs(v[0])>10:
                        for r in (69.61,82.39):self.add('pier',spot(j,r,-.71),-a,(2.22,124,2.22),464,101)
                    arc=[]
                    for f in range(13):
                        arc.append(spot(j+f/3,76,-7.2+5.7*sin(pi*f/12)**.57))
                    m.tube(arc,1.38,'stone','907f62',7,repeat=8)
                if j%12==0:
                    # 八座挑楼坐在屋脊交接处，不在开口内造假门。
                    self.add('tower',spot(j,76,7.39),-a+pi*.5,.88 if j%24 else 1.25,657,128)
                if j%12 in (4,8) and j not in (92,):
                    q=spot(j,79.95)
                    self.add('table',q,-a+pi*.5,1,152,20)
                    self.block(shift(q,y=.39),(4.84,.78,1.43),-a+pi*.5,'table')
                    for t in (-1.15,0,1.15):
                        self.add('stool',plus(q,rot((t,0,-1.27),-a+pi*.5)),0,1,102,17)
            self.asset('eaves_%d'%k,m,spot(j0+6),527)

    def kitchen(self,i,c,yaw,variant):
        name=NAME[i]
        def local(x,y,z):return plus(c,rot((x,y,z),yaw))
        self.add('hall%d'%i,c,yaw,1,238,53)
        # 折尺、对灶、反向、回身、错列、直档。操作点取操作人员一侧的净空。
        configs=[
          [(2.34,.0,0),(.0,0,0),(-2.38,.0,0)],
          [(-2.61,-.28,0),(-.28,-.28,0),(2.52,.51,-pi/2)],
          [(2.79,.78,-pi/2),(.0,-.48,0),(-2.52,-.48,0)],
          [(-2.19,.34,pi),(.05,.34,pi),(2.29,.34,pi)],
          [(-2.74,.32,pi/2),(-.27,-.52,0),(2.71,.26,-pi/2)],
          [(2.34,-.41,0),(.0,.12,0),(-2.35,-.41,0)]]
        stations=[]
        for j,(x,z,a) in enumerate(configs[variant]):
            p=local(x,0,z);spin=yaw+a
            key=['board','hearth','plate'][j]
            self.add(key,p,spin,1,128,22,'station')
            extent=[(1.70,.904,.92),(1.22,.895,1.074),(1.63,.843,.93)][j]
            self.block(shift(p,y=extent[1]*.5),extent,spin,key)
            approach=plus(p,rot((0,0,1.066),spin))
            stations.append(dict(kind=key,pos=vec(p),yaw=spin,stand=vec(approach)))
        for x in (-4.08,4.08):
            for z in (-2.33,2.33):
                self.block(local(x,1.751,z),(.406,3.502,.406),yaw,'post')
        for x in (-2.204,2.204):
            self.block(local(x,1.43,-2.31),(3.49,2.86,.267),yaw,'window')
        for sign in [-1,1]:
            p=local(sign*3.56,[3.55,3.72,3.94,3.36,3.69,3.57][i]-.197,2.52)
            self.add('lamp',p,yaw,1,217,36)
            self.lights.append([vec(shift(p,y=-.41)),[1,.48,.182],1.29,5.782])
            # 檐口水迹与后墙间的器物都在同一块地坪上。
            for j in range(3):
                p=local(sign*(3.519-j*.533),0,-1.779)
                self.add('urn',p,yaw,.872+.147*cos(j),81,19)
                self.block(shift(p,y=.237),(.404,.475,.404),yaw,'urn')
        self.kitchens.append(dict(name=name,site=vec(c),yaw=yaw,route=variant,stations=stations))
        for j in range(2):
            t=i*2+j
            x=(-1 if j==0 else 1)*3.349
            if not i and j==1:x=2.579
            pos=local(x,0,1.571)
            self.add('story%d'%t,pos,yaw,1,87,19)
            self.block(shift(pos,y=.429),(.952,.858,.69),yaw,'story')
            stand=local(x,0,2.578)
            self.stories.append(dict(id=t,site=vec(pos),stand=vec(stand),title=STORIES[t][0],note=STORIES[t][1]))
        self.views.append(dict(id=name,eye=vec(local(.2,1.53,5.07)),at=vec(local(0,1.27,0))))

    def banquet_tables(self):
        for j in range(2):
            p=(5.476,0,-4.797-j*4.102)
            self.tables.append(vec(p))
            self.add('table',p,0,1,196,28,'station')
            self.block(shift(p,y=.39),(4.84,.78,1.43),kind='table')
            for sx in [-1,1]:
                q=shift(p,x=2.879*sx)
                self.add('stool',q,sx*.5,1,133,16)
                self.block(shift(q,y=.214),(.413,.428,.413),kind='stool')
            for s in [-1,1]:
                q=shift(p,x=3.572*s)
                self.add('waylamp',q,0 if s<0 else pi,1,180,23)
                self.block(shift(q,y=1.288),(.299,2.58,.299),kind='pole')
                self.lights.append([vec(shift(q,x=-s*.553,y=2.226)),[1,.57,.246],1.18,5.86])
        for x in (-2.963,2.963):
            p=(x,0,8)
            self.add('waylamp',p,0 if x<0 else pi,1,178,25)
            self.block(shift(p,y=1.288),(.299,2.58,.299),kind='pole')

if __name__=='__main__':
    # 入口编译器仍能单独导入 Town，固定版只增编其余部分。
    import importlib
    importlib.import_module('45_district').assemble()
