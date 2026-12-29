"""琥珀潮长出的巢殿、柱状岩和路边构件。"""
from h30_shelter import *

def crag(m,c,H,R,seed,tone,facets=7,top=1.0):
    rng=Random(seed)
    start=rng.random()*tau
    vert=[rng.uniform(.8,1.17) for _ in range(facets)]
    lean=(rng.uniform(-.14,.14)*R,0,rng.uniform(-.14,.14)*R)
    rows=[]
    for h,r in [(0,1.1),(.138,1.19),(.314,1.037),(.644,.92),(.827,1.021*top),(.947,.954*top),(1,.766*top)]:
        row=[]
        for i in range(facets):
            y=H*h+R*.064*sin(i*11.+seed+h*3.) if h>0 else 0.
            row.append(add(c,add(mul(lean,h),polar(start+tau*i/facets+.067*sin(h*4),r*vert[i]*R,y))))
        rows.append(row+[row[0]])
    m.grid(rows,lambda u,v:scale(tone,.55+.48*v+.09*sin(15*u+seed)+.059*cos(v*43)),STONE,hard=True)
    for i in range(facets):
        m.tri(add(c,add(lean,(0,H,0))),rows[-1][i],rows[-1][i+1],scale(tone,1.14+.08*sin(i)),STONE,U)

def shelf(m,c,r,h,color,seed=0,n=15):
    # 溢流在遇冷的台缘凝成不同厚度的裙边。
    rows=[]
    for dy,w in [(-.61,.52),(-.37,.895),(-.18,.973),(.14,1.025),(.351,.987),(.45,.872),(.462,.14)]:
        row=[]
        for i in range(n+1):
            a=tau*i/n
            edge=1+.056*sin(3*a+seed)+.034*sin(7*a+.83*seed)
            y=dy+.094*sin(a*5+seed)-(.228*max(0.,sin(a*6+seed*3))**4 if dy<0 else 0)
            row.append(add(c,polar(a,r*w*edge,y*h)))
        rows.append(row)
    m.grid(rows,lambda u,v:tint(scale(color,.62),0xffdb82,.29+.35*v+.25*sin(pi*v)),WAX,closed=True)
    for j in range(n):
        m.tri(add(c,(0,.444*h,0)),rows[-1][j],rows[-1][j+1],scale(color,1.07),WAX,U)

def drop(m,c,w,h,color):
    m.lathe(c,[(t*h,r*w) for t,r in [(-.93,.035),(-.89,.397),(-.72,.856),(-.53,1),(-.36,.898),(-.13,.484),(.136,.181),(.239,.09)]],lambda u,v:tint(color,0xffec9c,.51*sin(v*pi)),GLAZE,10)

def great_hall(lib):
    m=Surface("crown","悬蜜穹殿 · 层蜡拱脊、巢室与大花冠")
    for k in range(10):
        a=tau*(k+.5)/10.
        p=polar(a,16.)
        crag(m,p,13.9+1.94*sin(4*a),2.379,k+100,0x527879,8)
        for j in range(4):
            q=add(p,polar(a+j*1.62,1.91))
            crag(m,q,4.92+5.74*(.5+.5*sin(k*17+j*2)),1.08,k*30+j,0x687c72,6)
        for j in range(6):
            shelf(m,add(p,(0,9.3+j*1.1,0)),2.96+.417*sin(3*j+a),1.38,0xe79532,3*k+j)
        curve=[polar(a,r,y) for r,y in [(15.8,8.24),(16.3,14.1),(15.97,19.9),(14.88,23.1),(12.25,26.1),(8.41,28.48),(4.393,29.96),(1.561,32.65),(1.304,35.642)]]
        m.stem(curve,[1.24,1.12,.884,.77,.711,.606,.55,.48,.23],0xd0772f,BRASS,8,hard=True)
        m.stem([add(q,polar(a,.7,.23)) for q in curve],.138,0xffd572,LIGHT,6)
        for sign in (-1,1):
            pts=[polar(a+sign*t*pi/10,15.58-.38*t,12.71+6.14*sin(t*pi*.5)) for t in (0,.122,.24,.39,.557,.801,1.)]
            m.stem(pts,[.651,.58,.472,.4,.382,.37,.38],EDGE,WAX,8)
        # 半开重瓣天花。板间有缝隙可看见后方柱状岩。
        rows=[]
        for r,y in ((16.65,18.4),(15.69,21.63),(13.26,24.89),(9.32,27.33),(4.53,29.21),(2.29,32.04)):
            rows.append([polar(a+(j/4.-1)*pi*.096,r-.49*sin(j/8*pi),y+.38*sin(j/8*pi)) for j in range(9)])
        m.grid(rows,lambda u,v:tint(0xbe5a24,0xffca61,.38+.28*v+.27*sin(u*pi)),WAX,flip=False)
        m.petal((0,29.86,0),a,8.17,2.479,6.18,-2.417,0xf9b23e,WAX,1.34,11)
        m.petal((0,31.84,0),a+.31,4.58,1.472,6.99,-1.749,0xffdb72,GLAZE,1.27,8)
    for y,r,t in [(17.63,16.28,.261),(18.808,16.369,.346),(20.16,16.267,.26),(28.4,8.86,.299),(29.83,5.78,.231)]:
        m.ring((0,y,0),r,t,EDGE,BRASS,50,U,7)
    m.lathe((0,29.,0),[(0,.963),(2.6,2.16),(4.05,2.989),(5.38,3.127),(6.527,2.335),(8.9,1.201),(11.276,.105)],0xffb336,LIGHT,15)
    lib.store(m)
    m=Surface("glints","落蜡与花窗 · 低垂的金色水滴")
    rng=Random(134)
    for k in range(10):
        a=tau*k/10
        for j in (-1,0,1,2):
            r=16.4 if j<2 else 15.69
            for t in range(-3,4):
                ang=a+(t+.5*(j%2))*.078
                p=polar(ang,r,19.19+j*1.078+.15*cos(t))
                path=[add(p,turn((sin(q*pi/3)*.721,cos(q*pi/3)*.721,0),ang)) for q in range(7)]
                m.stem(path,.072,0xffc452,WAX,5,False,axis=polar(ang))
                if rng.random()>.26:
                    c=rng.choice([0xea8a22,0xf29530,0xffc361,0xffd071])
                    for i in range(6): m.tri(add(p,polar(ang,.103)),path[i],path[i+1],c,LIGHT if (t+j)%4 else WAX,polar(ang))
        for z in (-1,1):
            ang=a+z*.136
            h=rng.uniform(1.19,5.54)
            p=polar(ang,15.482,17.941)
            m.stem([p,add(p,(0,-h*.28,0)),add(p,(0,-h,0))],[.261,.091,.045],HONEY,WAX,7)
            drop(m,add(p,(0,-h,0)),.224,.862,HONEY)
        path=[polar(a+v*.75,1.422+v*6.1,12.48+v*15.26) for v in [j/8 for j in range(9)]]
        m.stem(path,.042,EDGE,BRASS,5)
        for p in path[1::2]: m.oval(p,(.142,.157,.142),MILK,LIGHT,7,4)
    drop(m,(0,15.,0),2.68,9.41,HONEY)
    for j in range(7):
        m.petal((0,6.88,0),tau*j/7,3.645,1.351,2.87,-1.083,0xffc85d,WAX,1.1,9)
    m.ring((0,11.73,0),3.11,.091,EDGE,BRASS,24)
    lib.store(m)

def geology(lib):
    for k in range(4):
        m=Surface(f"rock{k}",["青玄岩柱","受蚀柱林","垂悬玄岩","拦水赭礁"][k])
        rng=Random(8461+k)
        tone=[0x466468,0x546d68,0x384e5a,0x805c45][k]
        for j in range(9):
            a=j*2.39
            p=polar(a,.282*sqrt(j),0)
            crag(m,p,(1.03-.53*j/9)*rng.uniform(.77,1.15),.47-.2*j/10,k*13+j,tone,6,1 if k!=2 else .67)
        lib.store(m)
    for k in range(3):
        m=Surface(f"wax{k}",["石上叠蜡","蜂窠海绵礁","层蜡台地"][k])
        crag(m,O,4.53,1.87,83+k,0x4c6263,7)
        for j in range(5+k*2):
            p=(.29*sin(1.7*j),1.31+j*.67,.23*cos(j*1.44))
            r=(2.23+.54*sin(.97*j+k)+.26*cos(8*j))*(1-.023*j)
            shelf(m,p,r,.974,0xd18a2c,j*11+k,12)
            if j%2:
                for t in range(4):
                    a=t*1.64+.28*k
                    drop(m,add(p,polar(a,r*.986,-.1)),.136,.58+.33*(sin(3*t+j)+1),HONEY)
        lib.store(m)

def roadside(lib):
    m=Surface("lightpost","分路挑灯 · 曲木撑")
    m.lathe(O,[(0,.268),(.153,.274),(.19,.221),(.477,.196),(.537,.23)],0x4a6064,STONE,7,hard=True)
    m.stem([(0,.481,0),(-.036,1.061,0),(.041,1.766,-.013),(0,2.947,.013),(-.054,3.416,.11)], [.133,.098,.09,.084,.078],CEDAR,WOOD,7)
    m.stem([(0,2.52,0),(0,2.967,.335),(0,3.109,.757),(0,3.303,.932)],[.058,.09,.108,.041],TEAK,WOOD,7)
    m.stem([(0,3.116,.716),(0,2.752,.716)],.023,OLD,WOOD,5)
    for y in (.531,2.832,2.971,3.072): m.ring((0,y,0),.132 if y<1 else .107,.018,EDGE,BRASS,9)
    lantern(m,(0,2.315,.716),1.213)
    lib.store(m)
    m=Surface("guide","归程路牒 · 叶形木牌与平安穗")
    post(m,0,0,2.253,.112)
    for y,s in ((1.213,-1),(1.704,1)):
        m.timber((-.576*s,y,0),(.648*s,y+.018,0),.124,.279,TEAK)
        for t in (-1,1): m.timber((.296*s,y+.108*t,.086),(.493*s,y,.086),.033,.033,MILK,BRASS)
        m.ring((-.354*s,y,.086),.103,.015,0x96dfc3,GLAZE,6,Z)
    lantern(m,(0,2.556,0),.82)
    lib.store(m)
    m=Surface("border","长途止步绳 · 蜡灯与高低流苏")
    for side in (-1,1): post(m,side*5.535,0,1.775,.171)
    for j in range(2):
        m.stem([(i*.456,(1.106 if j else .615)+.0029*i*i,0) for i in range(-12,13)],.034,EDGE,FABRIC,6)
    for k in range(-5,6):
        x=k*.91
        y=1.11+.0114*k*k
        if k%2==0:
            lantern(m,(x,y-.173,0),.535)
        else:
            m.grid([[(x-.126,y,.032),(x+.126,y,.032)],[(x-.173,y-.371,.087),(x+.171,y-.38,.087)]],0x448c84,FABRIC,flip=True,fx=.61)
    lib.store(m)
    m=Surface("pollen","花粉路痕 · 岩面归巢花纹")
    rng=Random(932)
    for k in range(36):
        x=rng.uniform(-.39,.39)
        z=rng.uniform(-.53,.53)
        r=rng.uniform(.006,.036)
        m.tri((x-r,.004,z),(x,.0045,z+r),(x+r,.004,z-.7*r),0xf9bc42,WAX,U)
    for j in range(6): m.petal((0,.006,0),j*pi/3,.19,.047,.003,.008,0xffcf61,WAX,.83,3)
    lib.store(m)
    m=Surface("mote","薄绒花粉")
    m.oval(O,(.016,.022,.016),0xffd778,DUST,5,3)
    lib.store(m)
    m=Surface("canopy","入口引蜂花架 · 编绳与叶穗")
    for s in (-1,1):
        post(m,4.66*s,0,4.779,.195)
        m.stem([(s*4.66,3.346,0),(s*4.268,3.998,0),(s*3.573,4.547,0),(s*2.821,4.819,0)],[.168,.187,.141,.081],TEAK,WOOD,7)
        lantern(m,(s*3.542,3.71,.014),1.54)
        m.stem([(s*3.542,4.062,.014),(s*3.542,4.619,.014)],.019,EDGE,FABRIC,6)
    m.stem([(i*1.012,4.834+.016*i*i,0) for i in range(-6,7)],.178,OLD,WOOD,8)
    m.stem([(i*.487,3.987+.009*i*i,.19) for i in range(-10,11)],.039,EDGE,FABRIC,6)
    for j in range(-9,10):
        c=(j*.487,3.987+.009*j*j,.19)
        if abs(j)>3:
            for sign in (-1,1): m.petal(c,j*2.+sign,.218,.089,-.328,.075,0x477d56,LEAF,.78,4,.71)
        elif j%2==0:
            drop(m,add(c,(0,-.125,0)),.072,.264,HONEY)
    lib.store(m)

def make(lib):
    great_hall(lib)
    geology(lib)
    roadside(lib)
