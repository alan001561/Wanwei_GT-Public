"""长路里的手艺。每段选一处平缓水岸，落脚位置和手边都由该段断面得到。"""
from rv27_objects import *

def wheels(d):
    g=Mesh()
    # 双道水轮绕本地轴转，桨斗留出上方盛水口
    for z in (-.32,.32):
        for r in (1.55,1.89):g.hoop((0,0,z),r,.082,'814d2c',WOOD,Z,40,6)
        g.hoop((0,0,z),.39,.063,GOLD,BRASS,Z,18,6)
        for j in range(12):
            a=j*pi/6;u=(cos(a),sin(a),0)
            g.beam((0,0,z),mad((0,0,z),u,1.92),.072,.112,'8c6034',WOOD,up=Z)
            g.pod(mad((0,0,z),u,1.556),.093,GOLD,BRASS,6,3)
    for j in range(16):
        a=j*pi/8;u=(cos(a),sin(a),0);q=(-u[1],u[0],0)
        panel=mul(u,1.934)
        g.beam(mad(panel,Z,-.46),mad(panel,Z,.46),.344,.087,'996438',WOOD,up=u)
        for s in (-1,1):
            g.beam(mad(mad(panel,q,.133),Z,-.46),mad(mad(panel,q,.133),Z,.46),.068,.168,'c48342',WOOD,up=u)
            lip=mad(panel,Z,s*.44)
            g.tube([mad(lip,q,-.183),mad(lip,q,.18)],.041,COPPER,BRASS,6)
    g.tube([(0,0,-.67),(0,0,.67)],.26,LAC,WOOD,12)
    g.tube([(0,0,.58),(0,0,.708)],.29,GOLD,BRASS,12)
    d.save(g,'waterwheel')
    g=Mesh()
    # 芦篾风轮，透光的叶片在铜环内挠曲
    for j in range(9):
        a=j*tau/9
        u=(cos(a),sin(a),0);v=(-sin(a),cos(a),0)
        g.tube([O,mul(u,1.46)],.044,'956546',FIBRE,6)
        surface=[]
        for k in range(7):
            f=k/6
            p=mul(u,.18+1.16*f)
            surface.append([add(add(p,mul(v,w*(.041+f*.729))),mul(Z,w*f*.21+.084*sin(pi*f))) for w in (0,.39,.69,1)])
        skin(g,surface,['cb8141','eac780','e5a64d','9e5839'] if j%2 else ['5b856a','9da967','c2c877','7d8c42'],SILK,False)
    g.hoop(O,1.478,.048,COPPER,BRASS,Z,36,6)
    g.pod((0,0,.126),.179,'fac472',GLOW,9,5)
    d.save(g,'windreed')

def bend_stop(d,idx,line):
    kinds=['store','mist','seedbank','brew']
    tag=idx//3 if idx<12 else [0,2,1,3][idx-12]
    rng=random.Random(208+idx)
    which=1 if idx in [0,1,5,6,7,9,11,12,14] else -1
    def merit(j):
        return abs(line[j+1][0][1]-line[j-1][0][1])*.67+abs(j/len(line)-.49)*.22+max(0,5.16-length(line[j][1]))*.45
    j=min(range(int(len(line)*.29),int(len(line)*.75)),key=merit)
    p,n=line[j]
    u=mul(unit(n),which);angle=atan2(-u[0],-u[2])
    o=mad(p,u,length(n)-1.42)
    def P(x,y,z):return add(o,yaw((x,y,z),angle))
    g=Mesh();deco=Mesh();water=Mesh()
    def addm(name,x,y,z,rot=0,size=1,far=191,style='solid',trim=False):
        d.instance(name,P(x,y,z),angle+rot,size,far,style,trim)
    def bounds(x,y,z,w,h,D):
        d.block(P(x,y,z),w,h,D,angle,'路歇')
    def cord(base,drop,s,use_cool=False):
        g.tube([base,mad(base,Y,-drop)],.026,ROPE,FIBRE,6)
        addm('moon_light' if use_cool else 'reed_light',base[0],base[1]-drop-.86*s,base[2],0,s,181)
    # 低矮承台与基岩咬合。正面留可达带
    g.lathe((0,0,-.24),[(1.49,-1.8),(1.84,-.46),(1.79,-.12),(1.68,.082),(.03,.082)],'696e5d',STONE,15,.081,idx,.634)
    bounds(0,1.01,-.12,3.09,2.07,1.63)
    site=d.site(kinds[tag],idx+2,PATHS[idx][2]+" · "+['石叶屉','转水车','山种柜','风炉'][tag],o,2.93,
        ['和阴干楼共用木屉','借流泉给主圃引水','从沿途补充已识的种子','取背篓中的叶煎茶'][tag],P(0,0,1.86))
    site['segment']=idx
    if tag==0:
        # 平展岩理的层片石书，晾叶穿在横木上
        for cabinet in ('working_cabinet','seed_drawer'):addm(cabinet,0,.084,-.37,0,.81)
        for side in (-1,1):
            x=side*2.58
            for k in range(8):
                r=1.4+.21*sin(k*.73+idx)*side-k*.058
                q=(x+.18*sin(k*.64+idx),-.84+.844*k,-1.95+.125*sin(k))
                g.lathe(q,[(r*.81,0),(r,.23),(r*1.04,.41),(r*.85,.751),(r*.48,.84),(.001,.89)],
                        ['474f4e','4c5a59','8e9978','626855','647958','788b58'],STONE,9,.24,idx+k,.69)
            bounds(x,2.52,-1.94,2.51,5.21,1.91)
        g.branch([(-3.2,4.52,-1.18),(-2.,4.17,-1.11),(0,4.09,-.94),(2.,4.31,-.78),(3.1,4.92,-1.04)],.16,'654428',BARK,9,5,rough=.14)
        for k in range(9):
            x=(k-4)*.47;z=-.93+.085*sin(k)
            drop=.57+.72*rng.random()
            g.tube([(x,4.13+.14*abs(x),z),(x,4.09-drop,z)],.015,ROPE,FIBRE,4)
            for side in (-1,1):
                p0=(x,4.33-drop,z)
                q=(x+.176*side,3.72-drop,z+.14*side)
                edge=mix(p0,q,.51)
                g.face([p0,mad(edge,X,-.133),q,mad(edge,X,.126)],'ae7334' if k%3 else 'd5a45a',LEAF,w=.47)
        cord((1.9,4.28,-.58),1.27,1.24)
    elif tag==1:
        addm('waterwheel',-.13,1.64,-2.1)
        # 山溪进水槽接在轮沿，背后立柱一直插到涧底
        for x in (-2.58,2.58):
            g.beam((x,-6.4,-2.65),(x,4.28,-2.65),.27,.28,LAC)
            g.beam((x,2.18,-2.65),(x*.59,4.31,-2.72),.22,.23,'805838')
            g.beam((x,-5.7,-2.1),(x*.71,1.77,-.841),.18,.24,'986542')
        g.beam((-.13,1.64,-3.07),(-.13,1.64,-.96),.147,.138,COPPER,BRASS)
        for z in (-1.,-3.13):
            g.beam((-.13,-6.1,z),(-.13,1.71,z),.241,.258,'7c5232')
            g.hoop((-.13,1.64,z),.295,.054,GOLD,BRASS,Z,14,6)
        for z in (-2.51,-1.85):
            g.beam((-2.682,4.22,z),(2.28,4.031,z),.124,.316,LAC)
            g.beam((-2.682,4.1,z),(2.28,3.94,z),.141,.23,COPPER,BRASS)
        stream=[]
        for x,y,z in curve([(-2.72,4.23,-2.17),(.71,4.172,-2.16),(1.86,3.801,-2.06),(2.15,2.16,-2.09),(2.21,-1,-2.22),(2.47,-3.81,-2.71)],4):
            stream.append([(x,y,z+h) for h in (-.281,-.181,.116,.26)])
        skin(water,stream,['83caba','60babc','96c7bc','c2e6ce'],WATER,False,uvscale=1.)
        urn(g,(.63,.09,-.052),1.45,'659981')
        cord((-2.53,4.17,-1.951),.746,1.12,True)
    elif tag==2:
        # 层层铜箍托住高架种匣，内层标本来自同一植物母件
        for cabinet in ('working_cabinet','seed_drawer'):addm(cabinet,0,.083,-.09,0,1.07)
        for side in (-1,1):
            x=side*1.5
            g.tube([(x,-.41,-.84),(x,5.47,-.84)],.118,'785534',WOOD,7)
            for y in (.77,1.16,2.57,4.78):
                g.tube([(x,y,-.84),(x,y+.082,-.84)],.166,GOLD,BRASS,8)
        g.board((0,5.19,-.84),(4.67,.264,.34),ROSE)
        for k in range(3):g.hoop((0,4.193,-1.47),1.81+k*.248,.073,GOLD if k==2 else '789778',BRASS,Z,32,7)
        g.beam((0,2.24,-.73),(0,6.63,-.73),.108,.103,COPPER,BRASS)
        cord((0,5.21,-.522),.74,1.61,True)
        for k in range(5):
            addm('urn_2',(k-2)*.482,2.369,-.124,0,.71,73,'solid',True)
    else:
        addm('tea_fire',.1,.083,-.12)
        addm('tea_mist',.785,1.55,-.12,0,1.,61,'steam',True)
        addm('osier',-.938,.083,-.27,.41,.87)
        g.tube([(0,-5.4,-1.53),(0,6.32,-1.53)],.113,LAC,WOOD,8)
        g.tube([(0,4.62,-1.67),(0,4.62,-.91)],.083,COPPER,BRASS,7)
        addm('windreed',0,4.62,-.82)
        for i in range(13):
            q=((i-6)*.36,-1.13,-2.76+sin(i*3)*.36)
            tip=add(q,(.72*sin(i+.291),4.37+.68*sin(i*1.57),0))
            g.branch([q,add(mix(q,tip,.63),(-.49,0,.11)),tip],[.082,.058,.028],'8b8245',FIBRE,5,3,wind=.32)
            g.pod(tip,(.136,.449,.123),'ddd4a7',PETAL,6,4,wind=.46)
        cord((.86,3.13,-1.47),.69,.87)
        g.beam((0,3.13,-1.47),(.98,3.13,-1.47),.103,.113,LAC)
    if idx>=12:
        for j in range(10):
            foot=(-2.13+.54*j,-1.39,-2.06-.46*math.sin(j*2))
            addm('bank_'+str(j%6),foot[0],foot[1],foot[2],j*1.46,1.97)
    for m,key,style in [(g,'halt_','solid'),(water,'spring_','water')]:
        if not m.f:continue
        label=key+str(idx).zfill(2)
        d.save(m,label);d.instance(label,o,angle,1.,271,style)

def outcrop(d):
    # 岩圈只收住未相接的外边，不将无路岩内登记为步行面
    for j,(side,(_,p,out)) in enumerate(SEAMS.items()):
        along=Z if side in ('W','E') else X
        k=dot(p,along)
        for part,(a,b) in enumerate(((-2047.99-k,-6.014),(6.014,2047.99-k))):
            N=math.ceil((b-a)/27)
            ridge=[]
            for i in range(N+1):
                s=a+(b-a)*i/N
                strength=smooth((abs(s)-6)/32)
                q=mad(p,along,s)
                edge=[]
                for l,(r,h) in enumerate(((.01,-395),(12,-303),(21,-236),(12,-149),(17,-104),(21,-87),(17,-63),(14,-21),(26,21),(18,46),(9,92),(.01,108))):
                    depth=.01+(r+4.05*cos(s*.053+l*.56+j)+2.44*sin(s*.162-l))*strength if r>.5 else .01
                    point=mad(q,out,-depth)
                    edge.append((point[0],h+3.36*sin(s*.11+1.35*l),point[2]))
                ridge.append(edge)
            g=Mesh()
            skin(g,ridge,'34494b',STONE,side in ('E','N'))
            d.put(g,'edge_'+side+str(part),p,320.,'solid',False,True)
