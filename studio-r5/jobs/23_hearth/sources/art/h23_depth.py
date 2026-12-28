"""岩室、水流、矿星与脊上灯火。沿主洞生长，通道穿过完整山体的四处开口。"""
from h23_houses import *

def safe(p,margin):
    for edge in g.data['links']:
        if edge[1]!='port':
            continue
        pts=edge[2]
        for a,b in zip(pts,pts[1:]):
            if min(a[0],b[0])-margin<=p[0]<=max(a[0],b[0])+margin and min(a[2],b[2])-margin<=p[2]<=max(a[2],b[2])+margin:
                return False
    return True

def canopy():
    # 同环共用顶点，切出通往街巷的石喉。越靠近天井，岩层越薄、矿星越密。
    n=108
    rings=[]
    for j,(r,h) in enumerate([(1,-107),(32,-105),(66,-109),(117,-117),(168,-128),(211,-142),(239,-156),(259,-170),(266,-185),(275,-230),(265,-260)]):
        row=[]
        for i in range(n):
            a=tau*i/n
            wave=sin(a*5+j*.3)*.038+sin(11*a-j*.041)*.024+.019*sin(17*a+.32*j)
            radius=r*(1+wave)
            y=min(-98.8,h+(2.7+2.46*j/10)*sin(a*4.0+.3*j)+1.23*cos(2*j+7*a)+rand.uniform(-1.52,1.53))
            row.append((radius*cos(a)*1.06-8,y,radius*sin(a)*1.02-12))
        rings.append(row)
    with g.at(tag='vault'):
        for i in range(n):
            g.poly([(-8,-107,-12),rings[0][i-1],rings[0][i]],(ROCK,0x1a273e),DOWN)
        for j in range(1,len(rings)):
            for i in range(n):
                a,b,c,d=rings[j-1][i-1],rings[j-1][i],rings[j][i],rings[j][i-1]
                if j>7 and not safe(mix(a,c,.5),19):
                    continue
                mat=vary((ROCK,[0x121d37,0x152139,0x16233e,0x19293e,0x1d2d49,0x202e4a,0x283650,0x273d54,0x27344c,0x1b2a43][j-1]),.97+rand.random()*.15)
                g.poly([a,b,c],mat,sub((0,-222,0),a))
                g.poly([a,c,d],mat,sub((0,-222,0),d))
                if j not in range(2,8):
                    continue
                if rand.random()>.13:
                    count=4 if (i+j*7)%13==0 else 1
                    for k in range(count):
                        e=mix(mix(a,b,rand.random()),mix(c,d,rand.random()),rand.random())
                        e=add(e,(0,-1.34-k*.019,0))
                        r=rand.uniform(.093,.386)
                        g.oval(e,(r,r*1.42,r),[NIGHT,(GEM,0x99b4ea),(GEM,0xffd58f)][(i+j)%3],5,2)
                if (i+12*j)%10==0 and j>3:
                    g.lathe(add(a,(0,-.2,0)),[(-rand.uniform(5.5,15),.0),(-4.58,1.6),(.21,3.16)],vary(BASALT,.81),6)
        for j in range(19):
            a=tau*j/19
            if cos(a)>.32 and sin(a)>.32:
                continue
            for k in range(10):
                u=.017*k+a
                r=225+.31*k+sin(k*1.1)*4
                x,z=1.08*r*cos(u)-8,1.04*r*sin(u)-12
                if not safe((x,0,z),23):
                    continue
                h=-174+sin(a*4+.142*k)*17+rand.random()*13
                size=rand.uniform(4.87,12)
                g.lathe((x,h,z),[(-91,size*1.18),(-39,size*1.09),(-37,size*.85),(-16,size*.79),(-14,size*.89),(-3,size*.71),(0,size*.52),(1.8,0)],
                       [INDIGO,BASALT,(ROCK,0x3a4353),(ROCK,0x725146),BASALT,LIME,(ROCK,0x4f4c52)],6,(1,.77),a)
    # 外岩壳补齐四边，唯一空隙为约定的五折顶拱剖面。
    for idx,(_,_,mid,out) in enumerate(PORTS):
        tangent=(0,0,1) if out[0] else (1,0,0)
        ox=mid[2] if out[0] else mid[0]
        def point(s,y):
            return add(mid,add(mul(tangent,s),(0,y,0)))
        with g.at(tag='shell'):
            g.key=('edge',idx)
            top=-98.5-mid[1]
            bottom=-679.25-mid[1]
            for a,b in [(-2048-ox,-6),(6,2048-ox)]:
                g.poly([point(a,bottom),point(b,bottom),point(b,top),point(a,top)],INDIGO,mul(out,-1))
            g.poly([point(-6,bottom),point(6,bottom),point(6,0),point(-6,0)],INDIGO,mul(out,-1))
            for a,b in zip(PROFILE[1:-2],PROFILE[2:-1]):
                g.poly([point(*a),point(*b),point(b[0],top),point(a[0],top)],INDIGO,mul(out,-1))

def ridge_city():
    # 环壁灯窟的壁基与承台，灯窗凿入岩面，门前另铺亭檐。只计作远景群。
    for level,count in enumerate([74,87]):
        for i in range(count):
            a=i*tau/count+.031*level
            reach=174+35*level+5.8*sin(3*a)+4.4*sin(7*a+level)
            x=cos(a)*reach*1.046-3
            z=sin(a)*reach*1.058-9
            al=-210+sin(3*a-.45)*7+cos(6*a)*5+10*(-sin(a))+level*20+rand.uniform(-3.8,4.49)
            if not safe((x,al,z),19):
                continue
            if -135<x<128 and -153<z<143:
                continue
            with g.at((x,al,z),-pi*.5-a,tag='ridge'):
                w=rand.uniform(12.66,17.7)
                d=rand.uniform(5,9.36)
                step=rand.uniform(3.37,4.39)
                floors=rand.choice([1,1,2,2,2,3,4])
                peak=step*floors
                g.lathe((0,0,-1.2),[(-64,12.4),(-19,w*.71),(-16,w*.65),(-9,w*.59),(-1,w*.78),(-.46,w*.82),(0,w*.7),(.01,0)],
                        [INDIGO,BASALT,INDIGO,(ROCK,0x405070),BRONZE,BASALT,(ROCK,0x58667b)],7,(1,.79),.21*i)
                if i%7==0:
                    for j in range(3):
                        rx=(j-1)*4.14
                        g.lathe((rx,.03,0),[(0,2.14),(7.1+j*3,1.33),(9+j*3,1.56),(10+j*3,.92),(14.4+j*3,.01)],[INDIGO,BRONZE,BASALT,(GEM,0xb26a44)],6)
                    continue
                g.box((0,peak/2,0),(w,peak,d),vary(TEAK,.86+.25*rand.random()))
                for j in range(floors):
                    g.box((0,j*step+d*.029,d*.5),(w+1.87,.41,2.24),[BASALT,TEAK][int(j>0)])
                    g.box((0,(j+1)*step-.65,d*.5+.21),(w+.8,.28,1.33),BRONZE)
                    for n in range(5):
                        xx=(n-2)*w*.19
                        window=rand.choice([LIT,LIT,PAPER,CITRON,PAPER,(GLOW,0xff9752),DARK])
                        yy=(j+.451)*step
                        dz=d*.5+.03
                        wx=w*rand.uniform(.042,.077)
                        g.poly([(xx-wx,yy-.74,dz),(xx+wx,yy-.74,dz),(xx+wx,yy+.74,dz),(xx-wx,yy+.74,dz)],window,FRONT)
                        if n%2:
                            g.box((xx,yy,dz+.041),(.095,1.46,.102),TEAK)
                wing((0,peak,0),w+2.77,d+3.33,2.4+rand.random(),[JADE,PEACOCK,(TILE,0x672f35)][i%3],.29,.66+rand.random()*.6,False)
                if floors>=3:
                    for sign in [-1,1]:
                        lantern((sign*w*.46,peak-3.44,d*.5+.99),2.86,LIT,i,1.41,False)

def sun_ring():
    # 二十四瓣朝向接引台，内圈是空的，热汽穿环而上。
    with g.at((-32,-157.45,-139),tag='hero'):
        def p(a,r,h=0):
            return (r*cos(a),r*sin(a),h)
        for r,width,mat in [(17.44,.52,BRONZE),(18.11,.21,CITRON),(19.78,.61,GOLD),(20.42,.24,BRONZE)]:
            for i in range(72):
                a,b=i*tau/72,(i+1)*tau/72
                g.spar(p(a,r),p(b,r),width,width*1.37,mat,FRONT)
        for j in range(24):
            a=j*tau/24
            g.spar(p(a,17.54),p(a,19.83),.36,.32,BRONZE,FRONT)
            g.oval(p(a,18.87,.27),(.48,.48,.27),JADE_FIRE if j%6==0 else LIT,8,4)
            length=24.43 if j%3==0 else 22.04
            u,v=p(a-.098,20.46),p(a+.098,20.46)
            mid=p(a,20.96,.81)
            g.poly([u,mid,p(a,length,.19)],GOLD,FRONT)
            g.poly([v,mid,p(a,length,.19)],BRONZE,FRONT)
            if j%3==0:
                g.oval(p(a,length,.19),(.36,.36,.28),CITRON)
            if j%3==1:
                b=a+.038
                g.spar(p(b,18.44,.19),p(b+.147,18.44,.19),.144,.133,GOLD,FRONT)
        for sign in [-1,1]:
            dest=(sign*28,43.9,-4)
            prev=(sign*14.11,14.07,0)
            g.spar(prev,dest,.464,.47,DARK)
            for k in range(19):
                loc=mix(prev,dest,k*.052)
                g.oval(loc,(.43,.6,.45),BRONZE,6,3)
            lantern((sign*17,-13.71,.15),3.51,CITRON,2,1.8,False)
            a1=(sign*24.3,.82,0)
            a2=(sign*54,-10.2,5)
            cable(a1,a2,5.78,10,True,LIT)
            g.spar(a2,(a2[0]*1.29,37.5,a2[2]),.24,.24,BRONZE)

def canal():
    # 水镜由贯通的低盆承接，岸面在桥间局部露出。码头在水面四米以上。
    with g.at(tag='water'):
        n=68
        last=[]
        for j,(radius,y) in enumerate([(0.001,-232.43),(48,-232.41),(110,-232.43),(148,-232.49),(177,-232.9),(195,-231.27),(220,-224.34),(244,-222.47)]):
            pts=[]
            for i in range(n):
                a=i*tau/n
                x=(radius*(1+.049*sin(3*a))+8.19*sin(6*a)*j/8)*cos(a)
                z=radius*(1+.056*cos(a*4))*sin(a)
                pt=(x,y,z)
                if j>3 and not safe(pt,19):
                    pt=(x,-245.1,z)
                pts.append(pt)
            if j>0:
                for i in range(n):
                    g.poly([last[i-1],last[i],pts[i],pts[i-1]],LAGOON if j<5 else (DIRT,0x424552),UP)
            last=pts
        for i in range(54):
            x=rand.uniform(-147,121)
            z=rand.choice([rand.uniform(52,70),rand.uniform(1,12),rand.uniform(138,155)])
            if abs(x+32)<10 or abs(x-33)<8 or abs(x-65)<10 or abs(x+81)<10:
                continue
            for j in range(5):
                u=x+rand.uniform(-1.7,1.7)
                v=z+rand.uniform(-1.7,1.7)
                r=rand.uniform(.19,.73)
                g.lathe((u,-232.319,v),[(0,r),(.019,0)],(LEAF,0x408569),7)
            for j in range(6):
                a=j*tau/6
                g.oval((x+.115*cos(a),-232.184,z+.115*sin(a)),(.135,.18,.121),(LEAF,0xfda18d),5,3)
            g.oval((x,-232.1,z),(.09,.1,.09),CITRON,6,3)
        for i in range(17):
            x=-120+i*15
            if abs(x-33)<16 or abs(x+32)<12 or abs(x-65)<11 or abs(x+81)<11:
                continue
            for j in range(3):
                z=[53.4,21,-77][j]
                y=[-219.18,-219.21,-199.34][j]
                height=y+232.55
                if j==1 or not -93<x<98:
                    continue
                for k in range(4):
                    u=x+.51*k
                    a=(u,y,z)
                    b=(u+.45,y,z)
                    c=(u+.48,y-height,z+1.85+rand.random()*.28)
                    d=(u,y-height,z+1.99)
                    g.poly([a,b,c,d],(WATER,0x6cabb8),FRONT)
                g.spar((x-.32,y,47 if j==0 else -81),(x-.32,y,z),.46,.34,BASALT)
                g.spar((x+2.32,y,47 if j==0 else -81),(x+2.32,y,z),.46,.34,BASALT)
                for j0 in range(4):
                    g.oval((x+j0*.54,-232.34,z+2.1),(.64,.19,.71),(WATER,0x95cfc2),6,3)

def plum(p,scale,kind):
    """按枝序逐节收细，叶簇由成对的薄叶和花瓣组成。"""
    mat=(LEAF,[0xf2af85,0xd87953,0x83a94f,0xd99191][kind%4])
    with g.at(p,tag='leaf'):
        def branch(a,angle,slope,length,r,level):
            prev=a
            for j in range(3):
                theta=angle+.23*sin(level+j*.92)
                pos=add(prev,(cos(theta)*cos(slope)*length/3,sin(slope)*length/3,sin(theta)*cos(slope)*length/3))
                g.spar(prev,pos,r*(1-j*.17),r*(1-j*.17),vary(TEAK,.871+j*.05))
                prev=pos
                slope+=.045
            if level>0:
                branch(prev,angle+rand.uniform(.54,1.33),slope-.41,length*.728,r*.59,level-1)
                branch(prev,angle-rand.uniform(.49,1.66),slope-.3,length*.826,r*.62,level-1)
                if level==2:
                    branch(mix(prev,a,.429),angle+2.78,.62,length*.71,r*.56,level-1)
            else:
                for i in range(5):
                    x=cos(i*2.4)*scale*.61
                    z=sin(i*2.4)*scale*.61
                    origin=add(prev,(x,.29*sin(i*4.7),z))
                    g.spar(prev,origin,.05,.049,TEAK)
                    sprig(origin,scale*rand.uniform(.66,1.22),vary(mat,.89+.19*rand.random()),7,.34)
                    if i%2:
                        g.oval(add(origin,(.06,scale*.25,.03)),(.091*scale,.113*scale,.105*scale),CITRON if i==1 else (LEAF,0xffbd87),5,3)
        branch(ZERO,kind*2.4,1.492,2.47*scale,.324*scale,3)
        for i in range(6):
            a=i*tau/6
            g.spar((0,.256*scale,0),(.51*scale*cos(a),-.028,.51*scale*sin(a)),.138*scale,.135*scale,TEAK)

def green():
    # 树池不占走线。院内叶片跟随低配开关，根部与花台保持。
    for j,(x,y,z,s) in enumerate([(-47,-228,101,1.13),(-16,-228,118,1.05),(5,-228,99.7,.89),(-70,-228,118,1.47),(52,-228,126,1.1),
                                   (-72,-218,41,1.28),(33,-218,41,1.24),(80,-218,40.76,.83),
                                   (-96,-208,-23.35,1.61),(-71,-208,-22.3,1.22),(-20,-208,-23.4,1.51),(39,-208,-24.1,1.46),(83,-208,-23,1.62),
                                   (-54,-198,-98,1.44),(24,-198,-111,1.83),(54,-198,-96,1.36),(-87,-198,-102,1.61)]):
        with g.at((x,y,z),tag='city'):
            g.lathe(ZERO,[(0,1.22),(.22,1.26),(.57,1.12),(.61,1.26),(.74,1.26),(.74,1.08),(.68,1.04),(.68,0)],
                    [BASALT,LIME,BRONZE,BASALT,LIME,BASALT,MUD],10)
            g.block((0,.37,0),(2.36,.74,2.36),'tree')
            g.block((0,2.07,0),(.46,2.94,.46),'tree')
            for i in range(5):
                a=i*tau/5
                sprig((.73*cos(a),.68,.73*sin(a)),.57,(LEAF,0x88aa4d),5)
        plum((x,y+.68,z),s,j)
    for i,(x,z) in enumerate([(-113,-23),(-104,-21),(-42,-23),(-4,-23),(26,-24),(33,-22),(52,-21),(73,-22)]):
        with g.at((x,-208,z),tag='city'):
            barrel(ZERO,.65,.79,RED)
            g.block((0,.411,0),(1.3,.822,1.3),'bamboo')
            with g.at(tag='leaf',chunk=False):
                reed((0,.74,0),3.28+i%3,i)

def fittings():
    for j, (x,y,z,w) in enumerate([(-32,-228,127,8.96),(-62,-228,108,31),(-2,-228,111,41),(-54,-218,30,26),(7,-218,30,32),(14,-208,-34,28),(43,-198,-90,31)]):
        with g.at((x,y,z),tag='city'):
            if j==0:
                cable((-4.48,4.42,0),(4.48,4.42,0),.218,10,False)
                continue
            # 让横跨街面的灯索从真实檐柱间穿过，不在走道中央立柱。
            for sign in [-1,1]:
                sx=-w*.5 if sign<0 else w*.5
                g.spar((sx,6.82,0),(sx,5.83,-7.7),.101,.092,TEAK)
            cable((-w*.5,6.82,0),(w*.5,6.82,0),1.36,round(w/2.16),True,[CITRON,JADE_FIRE,LIT][j%3])
    for j,(x,y,z) in enumerate([(-91,-228,110),(-48,-228,112),(-3,-228,116),(23,-228,113),(78,-228,110.64),
                               (-85,-218,34.9),(-26,-218,30.27),(29,-218,35),(77,-218,29.43),
                               (-88,-208,-29.84),(-25,-208,-29.5),(27,-208,-29.51),(77,-208,-29.85),
                               (-49,-198,-92),(20,-198,-92),(61,-198,-94)]):
        with g.at((x,y,z),tag='city'):
            lamp_post(ZERO,3.67,[LIT,CITRON,JADE_FIRE][j%3],1 if j%2 else -1,j)
            g.block((0,1.78,0),(.37,3.56,.37),'lantern')
    # 挑空的下市可看到沿渠上三阶的石券明暗。
    for i in [-2,-1,0,1,2]:
        with g.at((33,-228,4+i*14),pi/2,tag='city'):
            for side in [-1,1]:
                g.spar((0,.05,side*4.18),(0,6.43,side*4.18),.29,.26,RED)
                lantern((0,4.29,side*3.12),1.39,JADE_FIRE,0,1.07,False)
            g.spar((0,6.37,-4.27),(0,6.37,4.27),.32,.34,HONEY)

def scenic():
    canopy()
    ridge_city()
    sun_ring()
    canal()
    green()
    fittings()
    g.data['views']=[
        ['arrival','接引台蒸汽',[-32,-225.95,120.75],[-32,-219,45]],
        ['mid','过桥回望',[-32,-213.41,11.5],[-29,-228,105]],
        ['close','洗藕案',[-29.9,-226.3,104.6],[-28.13,-226.94,104.43]],
        ['interior','门槛暗转',[-58,-226.29,91.53],[-58,-226.68,84.2]],
        ['badcorner','底市仰角',[33,-226.3,39.13],[32,-220.8,27]],
        ['hall','满席与主灶',[-34,-195.71,-83.47],[-32,-182.87,-118.41]],
        ['contact','入席接触',[-36.52,-196.79,-102.16],[-40.63,-197.5,-102.08]],
        ['roof','屋脊花园',[-30.4,-205.27,-35.6],[-16,-204.41,-37.23]],
        ['west','石口归灯',[-2017,-309.93,672],[-2045,-308,672]]]
