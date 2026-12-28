"""只补入首圈可见的地貌和实物路引。读取本组已有造型算子，不重编旧的 41 件。"""
import json
from pathlib import Path

SRC=Path(__file__).resolve().parent
for src in ("17_forms.py","17_orchard.py"):
    path=SRC/src
    exec(compile(path.read_text(encoding="utf-8"),str(path),"exec"),globals())

R=Random(171051)
PLUM='763d66'
DEW='8eb4ae'
visible=[]
lights=[]
fences=[]

def lamp(m,p,r,hang,color=SUN,real=False):
    # 叶脉扣住三片琥珀，底下垂一颗独立的铜坠。
    top=add(p,(0,hang,0))
    m.tube([top,add(p,(0,r*1.43,0))],max(.016,r*.065),RATTAN,CORK,n=5)
    m.drop(p,(r,.95*r*1.61,r),color,GLASS,n=10,q=6,lean=-.18)
    for j in range(5):
        a=tau*j/5
        path=[add(p,polar(a+.13*sin(i*pi/5),r*v,r*y)) for i,(v,y) in enumerate(((.21,1.54),(.867,1.12),(1.06,.351),(.979,-.438),(.598,-1.246),(.15,-1.56)))]
        m.tube(path,r*.066,BRASS,COPPER,n=5)
    for q,rad in ((1.34,.621),(-1.37,.411)):
        m.hoop(add(p,(0,q*r,0)),r*rad,r*.105,BRASS,COPPER,n=10,q=4)
    m.drop(add(p,(0,-r*1.84,0)),(r*.18,r*.32,r*.18),GOLD,COPPER,n=6,q=4)
    if real:lights.append([p,min(3.1,.73+r*2.),min(14.,4.5+r*9.),'ffbd70'])

def hewn_face(m,side,lo,hi,phase):
    """带冲蚀软夹层的崖缘，收口在首圈六条既有可走面以下。"""
    z=-8 if side==1 else -60
    steps=max(6,int((hi-lo)/1.47))
    height=[-.051,-.31,-1.37,-1.81,-3.7,-4.12,-6.71,-7.21,-10.47,-11.61,-13.50,-18.8]
    offset=[-.04,.42,.95,.78,.57,.94,1.41,1.79,1.42,2.47,4.05,4.18]
    colors=['606d69','536162','6a756a','5a6265','3c525b','535966','69766a','48605d','35465b','4b5d64','3b5253']
    rows=[]
    for k,y in enumerate(height):
        line=[]
        for j in range(steps+1):
            x=lo+(hi-lo)*j/steps
            fault=sin(.241*x+phase)+.21*cos(.97*x+phase*1.93)+.087*sin(k*1.31+x*3.)
            dy=.356*fault+.115*sin(x*1.43) if 1<k<10 else 0.
            depth=offset[k]+(.32*sin(.410*x+phase)+.184*sin(x*1.07+k*.37) if k>0 else 0.)
            if k==10:depth=4.  # 与下层地坪两岸的 -12 和 -56 米边缘重合
            line.append((x,y+dy,z-side*depth))
        if rows:
            for j in range(steps):
                m.quad(rows[-1][j],rows[-1][j+1],line[j+1],line[j],
                       shade(colors[k-1],.84+.134*sin(j*.676+phase)+R.uniform(.01,.185)),STONE,(0,0,-side))
        rows.append(line)

def shoreline():
    m=Form('approach_rock')
    for s in (-1,1):
        for i,(a,b) in enumerate(((-52,-41),(-35,35),(41,52))):
            hewn_face(m,s,a,b,1.17*i+4*s)
        # 下层河岸，水面保持低于木步。暗藻只落在流水以下。
        z=-34+3*s
        for i in range(34):
            x=-51.+i*3.
            m.quad((x,-13.5,z),(x+3,-13.5,z),(x+3,-15.4,z-.39*s),(x,-15.4,z-.42*s),JADE,STONE,(0,0,-s))
        # 曲折岩架承住根道，从斜坡旁下望仍能看到成层岩表。
        for j in range(26):
            z=-60+j*2
            y=lambda i:(2.8 if s<0 else 1.64)*max(0.,sin(pi*i/26))**1.45
            path=[(s*47.,y(j)-2.17,z),(s*47.,y(j+1)-2.17,z+2.)]
            for dx in (-1,1):
                a=(s*47+dx*2.98,y(j)-.021,z)
                b=(s*47+dx*2.98,y(j+1)-.021,z+2)
                m.quad(a,b,path[1],path[0],ROOT,BARK,(dx,-1,0))
        for side in (-1,1):
            a,b=(44.1,55.5) if side>0 else (-55.5,-44.1)
            z=28. if s>0 else -110.
            m.quad((a,-.042,z),(b,-.042,z),(b,-21,z+.63*s),(a,-21,z+.63*s),SLATE,STONE,(0,0,s))
        for j in range(36):
            a=-54+j*3.
            x=a+1.5
            if abs(x)<7. and s>0:continue
            z=28. if s>0 else -110.
            b=a+3.
            za=z+(.84+.56*sin(a*.21))*s
            zb=z+(.84+.56*sin(b*.21))*s
            m.quad((a,-.015,z),(b,-.015,z),(b,-20.,zb),(a,-20.,za),shade(SHALE,.86+.21*sin(j*1.41)),STONE,(0,0,s))
    # 远处岩穹有两个相错的落光孔。留足南路和两条出谷线。
    for j in range(46):
        z=-206+j*7.
        for i in range(43):
            x=-150.+i*7.
            def vault(a,b):
                u=a+.9*cos(b*.056)+.36*sin(.36*a)
                v=b+1.5*sin(.031*a)+.51*cos(.24*b)
                h=58.2+8.23*sin((v+.66*u)*.043)+5.7*cos(.091*u-.026*v)+2.3*sin((v-u)*.149)
                return (u,h,v)
            if ((x-24.)/18.)**2+((z+74.)/31.)**2<1. or ((x+56.)/17.)**2+((z+12.)/9.)**2<1.:continue
            m.quad(vault(x,z),vault(x+7,z),vault(x+7,z+7),vault(x,z+7),shade('344959',.88+.11*cos(i+j*.75)),STONE,(0,-1,0))
    # 半环形天然层理，背靠酿楼，向东渐倾。两侧各留一条敞开出谷线。
    for side in (-1,1):
        profile=[(-33,0.),(-13,7.),(-1,12.),(2,10.),(11,5.),(15,5.9),(19,2.),(31,1.),(33,5.),(44,6.),(48,11.),(56,2.),(72,-3.)]
        rows=[]
        for k,(h,d) in enumerate(profile):
            strip=[]
            for j in range(75):
                a=math.radians(5.+j*170./74)
                phase=.024*j+.065*k
                r=159.+13.*sin(a*4.7+side)+7.61*cos(a*8.6-k*.013)+3.94*sin(18.74*a+phase)+2.78*cos(33.25*a+phase)-d
                p=(cos(a)*r*.73,h+3.8*cos(2*a)+1.43*cos(a*9.+k*.07),-43.-sin(a)*r*.83)
                if side==1:
                    p=(cos(a)*r*.83,p[1],sin(a)*r*.66+4.)
                    # 出谷线在这里顺坡弯向东南。岩脚随谷口退开，高处保留挑檐。
                    retreat=max(0.,1.-j/6.)**2*max(0.,min(1.,(18.-h)/15.))
                    p=(p[0],p[1],p[2]+14.*retreat)
                strip.append(p)
            if rows:
                for i in range(74):
                    a=rows[-1][i]
                    b=rows[-1][i+1]
                    if side==1 and abs(a[0])<23. and k<=4:continue
                    col=shade(['354b5b','3d555c','526460','3d5157','576469','536765'][k%6],.83+.15*cos(i*2.62)+R.uniform(.08,.31))
                    m.quad(a,b,strip[i+1],strip[i],col,STONE,sub((0,0,-44),a))
            rows.append(strip)
    yield m

def water_and_rock():
    m=Form('spring_water')
    def rippled(x,z):
        return (x,-14.03-.00267*x+.024*sin(.52*x+z*.6)+.017*cos(x*1.81-z*2.44),z)
    for j in range(94):
        x=-94.+2.*j
        for i in range(6):
            z=-37+i
            m.quad(rippled(x,z),rippled(x+2,z),rippled(x+2,z+1),rippled(x,z+1),shade('337779',1.+.087*cos(.31*x+z)),WATER,UP,uv=((x,z),(x+2,z),(x+2,z+1),(x,z+1)))
    for j in range(59):
        x=R.uniform(-42.,42.)
        z=-34.+R.choice([-1,1])*R.uniform(2.27,2.83)
        if abs(x)<4.2 or 29.7<abs(x)<35.3:continue
        p=(x,-14.414,z)
        r=R.uniform(.28,.68)
        m.drop(p,(r*1.29,r*.97,r*.73),R.choice([SLATE,SHALE,JADE]),STONE,n=8,q=5,lean=.17)
        for i in range(3):
            m.leaf(add(p,(0,.282,0)),add(p,polar(i*2.,.416,R.uniform(.588,.875))),X,.094,DEW)
    for s in (-1,1):
        # 两道岩泉从门侧流下来，逐次收细，颜色随水头变化。
        for j in range(4):
            x=s*(32.85+.314*j)
            h=-3.28-.37*j
            path=sample_curve([(x,h,-59.45),(x,h-.32,-58.6),(x,-6.14,-58.18),(x,-10.4,-57.54),(x,-13.62,-57.3)],3)
            m.tube(path,[.11+.036*sin(j+i*.77) for i in range(len(path))],shade(DEW,1.-.08*j),STREAM,n=6)
    yield m

def braid(m,control,widths,col,wraps=3,res=6):
    p=sample_curve(control,res)
    widths=[widths[min(i//res,len(widths)-1)]*(1.-i%res/res)+widths[min(i//res+1,len(widths)-1)]*(i%res/res) for i in range(len(p))]
    m.tube(p,widths,col,BARK,n=14,phase=.07,rib=.096)
    tangent=X
    normals=[]
    for i,o in enumerate(p):
        f=unit(sub(p[min(i+1,len(p)-1)],p[max(i-1,0)]))
        v=unit(cross(f,tangent),Z)
        tangent=unit(cross(v,f),X)
        normals.append((tangent,v))
    for j in range(wraps):
        strand=[]
        for i,(u,v) in enumerate(normals):
            a=tau*j/wraps+i*.154+.29*sin(i*.24)+.8
            strand.append(add(p[i],mul(add(mul(u,cos(a)),mul(v,sin(a))),widths[i]*.965)))
        m.tube(strand,[v*(.11+.021*(j%3)) for v in widths],shade(col,1.46 if j%2==0 else .62),BARK,n=6,rib=.06)

def twin_bough():
    m=Form('twin_bough')
    for s in (-1,1):
        def curve(points):return [(s*x,y,z) for x,y,z in points]
        braid(m,curve([(17,-3.1,-9.84),(17.3,2.27,-10.95),(16.4,7.1,-15.44),(12.51,9.192,-21.69),
            (10.24,10.45,-30.2),(11.64,13.6,-39.9),(18.13,10.2,-51.97),(21.3,4.33,-55.86),(21.8,-3.,-57.32)]),
            [2.18,1.81,1.91,1.07,1.33,1.73,1.19,1.38,1.996],ROOT if s<0 else ASH,4)
        braid(m,curve([(10.4,10.2,-30.1),(13.74,14.5,-29.52),(20.48,18.51,-22.57),(39.33,23.89,-7.86),(60.1,41.31,-16.3),(67.9,57.37,-25.19)]),
            [1.13,1.95,2.74,3.36,4.092,5.26],ROOT,4)
        braid(m,curve([(16.8,1.6,-10.67),(13.7,-3.48,-13.84),(8.1,-3.89,-18.85),(5.07,-1.83,-26.45),(4.3,-1.58,-34.17),(5.94,-3.93,-43.67),(9.7,-4.2,-52.77),(21.78,-.55,-57.62)]),
            [1.36,1.16,.94,.99,1.24,1.29,1.3,1.4],'603841',3)
    # 横根托住石鞍。两侧向上拱起，给斜穿树根的两条下层坡道保留净高。
    braid(m,[(-73,13,-40),(-55,-1.7,-38),(-38,-3.03,-34.7),(-18,-5.11,-33.13),(-5,-2.91,-34.22),
              (2,-2.59,-34.),(15,-3.42,-34.96),(35,-3.16,-35.15),(48,-1.64,-32.92),(60,2.42,-31.),(78,27.,-28.)],
        [3.1,1.58,1.63,1.94,1.91,1.81,2.07,1.69,1.84,2.31,3.78],ROOT,4)
    for j in range(4):
        x=-4.67+j*3.11
        m.drop((x,-1.14,-34.),(2.44,1.12,2.317),shade(SLATE,.91+.112*j),STONE,n=11,q=6,lean=.16)
    # 桥中回望的单束根眼，洞口与远处拱门相叠。
    for z,h,g in [(-31.2,14.,-1.),(-39.69,17.92,1.)]:
        path=[(-12.7,10.5,z+3.76),(-8.24,10.9,z-.86),(-4.91,h-.927,z-.69),(g*.76,h+.81,z),(6.13,h-.85,z+1.27),(10.6,11.5,z+.74),(12.81,11.94,z-2.71)]
        braid(m,path,[.92,.857,1.08,.695,.808,1.21,1.37],'7b4342',3)
    braid(m,[(-61.,43.,-94.),(-30.,24.1,-108.),(-9.7,20.6,-113.),(7.48,19.68,-109.),(36.,27.74,-107.),(76.8,55.,-83.)],[5.12,3.3,2.5,2.9,4.27,5.28],ROOT,4)
    yield m

def hanging():
    m=Form('curtains')
    colors=['663960','8c486c','683b6a','ad6278','452e57','86557e','6c5468','74507e','547461']
    def strand(top,length,width):
        phase=R.uniform(0.,tau)
        n=R.randint(6,10)
        line=[add(top,(.18*sin(i*.76+phase),-length*i/n,.19*cos(i*.91+phase))) for i in range(n+1)]
        m.tube(line,[.044*(1.-.91*j/n) for j in range(n+1)],'463644',BARK,n=5,cap=False)
        for i in range(1,n):
            a=phase+2.4*i
            span=width*(1.19-.62*i/n)
            offset=polar(a,span*1.37,-span*R.uniform(.65,1.51))
            m.leaf(line[i],add(line[i],offset),polar(a+pi/2.),span*.64,R.choice(colors),fold=.27)
        if R.random()<.3:
            m.drop(line[-1],(.071,.157,.068),GOLD,GLASS,n=6,q=4,lean=.23)
    for side in (-1,1):
        path=sample_curve([(17*side,2.1,-11),(16.4*side,7.,-15.44),(12.51*side,9.19,-21.69),(10.24*side,10.45,-30.2),(11.64*side,13.6,-39.9),(18.13*side,10.2,-51.97),(21.3*side,4.33,-55.86)],6)
        for i,top in enumerate(path):
            strand(top,min(top[1]+2.55,R.uniform(2.7,9.92)),R.uniform(.45,1.01))
            if i%2==0:
                a=add(top,(-side*.77,.35,.59))
                strand(a,R.uniform(2.74,6.72),.443)
        for i in range(11):
            x=side*(.72+i*.847)
            strand((x,14.4-.034*x*x,-31.34+.1*x),R.uniform(1.15,2.96),.454)
    yield m

def guidance():
    m=Form('honey_path')
    for s in (-1,1):
        # 桥边石灯和灰泥脚座离开中心净道，金线在下桥处朝两间压坊分叉。
        for j,z in enumerate((-7.32,-60.76)):
            x=s*4.12
            p=(x,0,z)
            m.lathe(p,[(0,.428),(.123,.45),(.196,.361),(.29,.325),(.497,.273),(.589,.342),(.637,.232)],SLATE,STONE,n=10,flute=.052)
            m.tube([add(p,(0,.52,0)),add(p,(s*.192,1.56,0)),add(p,(s*.132,2.46,0)),add(p,(-s*.063,3.43,0)),add(p,(-s*.716,3.683,0))],[.173,.125,.109,.097,.051],ROOT,BARK,n=10,rib=.063)
            spiral(m,add(p,(s*.146,1.778,0)),.139,.26,4.5,.029,n=38)
            for k in range(6):
                o=add(p,(-s*.43,3.584,0))
                m.leaf(o,add(o,polar(k*2.4,.56,-.262+.47*sin(k*1.52))),polar(k*2.4+pi/2),.198,'7b6857' if k%3 else SAGE)
            lamp(m,add(p,(-s*.638,2.53,0)),.351,1.148,SUN,True)
            fences.append(['灯座'+str(s)+'_'+str(j),(x,.95,z),(.96,1.9,.96)])
        # 归途石两侧，灯绳折出谷中葡萄的轮廓。
        p=(s*3.71,0,7.97)
        m.lathe(p,[(0,.313),(.135,.349),(.27,.25),(.42,.212),(.463,.285)],JADE,STONE,9)
        m.tube([add(p,(0,.432,0)),add(p,(s*.16,2.,0)),add(p,(0,2.83,0)),add(p,(-s*.75,2.981,0))],[.115,.09,.079,.034],ROOT,BARK,9,rib=.055)
        lamp(m,add(p,(-s*.618,2.17,0)),.278,.758,LEMON,True)
        fences.append(['归途灯'+str(s),add(p,(0,.89,0)),(.70,1.78,.70)])
        for k in range(4):
            x=s*(5.02+3.19*k)
            z=-63.19-k*1.27
            # 三叶纹镶在地坪上，尖端沿分路指向门，不替玩家移动。
            for t in (-1,1):
                o=(x,.019,z)
                a=add(o,(s*.428,.006,-.185))
                b=add(o,(-s*.294,.006,.026+t*.198))
                c=add(o,(-s*.136,.003,.016))
                m.quad(o,a,b,c,GOLD if t>0 else BRASS,INLAY,UP)
        # 树脂灯标记两座压榨台，细雾光映在铜箍上。
        lamp(m,(s*18.,4.15,-81.42),.276,3.315,LEMON,True)
        m.tube([(s*20.82,4.68,-78.),(s*18.,7.535,-81.42),(s*20.81,4.68,-86.)],.032,RATTAN,CORK,n=6)
        for i in range(3):
            lamp(m,(s*(6.66+.52*i),7.16+i*.66,-30.67),.273+.09*(i%2),5.2-.71*i,SUN,i==1)
    for i in range(5):
        lamp(m,(-1.56+i*.78,10.75+.36*abs(2-i),-31.28),.347 if i!=2 else .56,3.98-.37*abs(2-i),LEMON,i==2)
    yield m

def manufacture():
    STAGE.mkdir(parents=True,exist_ok=True)
    (STAGE/'.gdignore').touch()
    entries=[]
    for builder in (shoreline,water_and_rock,twin_bough,hanging,guidance):
        for m in builder():
            rec=m.save()
            assert max(abs(v) for v in rec["min"]+rec["max"])<280.
            assert rec["min"][1]>-452. and rec["max"][1]<132.
            visible.append([rec["key"],(0,-1,-39),314. if rec["key"]!="curtains" else 164.,rec["key"]=="curtains"])
            entries.append(rec)
            print('首圈路引母件',rec["key"],rec["verts"],rec["faces"])
    for where,payload in [(STAGE/'waymarks.json',entries),(JOB/'proof/17_approach_mesh.json',entries),
                         (RUN/'17_waymarks.json',{"details":visible,"lights":lights,"hulls":fences})]:
        where.write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

if __name__=='__main__':manufacture()
