"""迎香坪与悬柜。建筑本地 +Z 为门前，按岛内米装配。"""
from rv27_objects import *

ROOMS=[
('露珠温室',(-21.,0.,-23.),0.,15.,13.,5.7,'mist','分露盘','将引来的冷泉分给八畦'),
('围炉茶房',(20.,0.,-8.),-pi/2,12.6,12.,4.85,'brew','砂釜','取一枚收好的叶，煎成暖胃茶'),
('筛泥坊',(22.,0.,-26.),0.,14.,11.5,4.5,'soil','配土筛','筛选松壤、塘泥或砂砾作底土'),
('悬柜种阁',(0.,8.8,-43.),0.,23.6,10.45,5.64,'seedbank','种匣','补领已辨认的种子，或初识灯盏姜'),
('阴干楼',(-21.,0.,16.),pi,14.7,12.2,5.1,'store','收叶架','将背篓中的种苗和叶交给木屉保管'),
('同席亭',(20.,0.,16.),pi,15.6,12.,5.18,'share','合席案','把茶留在空席，点亮一盏共食灯')]

def pavilion(d,idx):
    name,o,rot,L,D,H,kind,title,hint=ROOMS[idx]
    glass=idx==0; suspended=idx==3
    g=Mesh();orn=Mesh();pane=Mesh();roof=Mesh()
    def pt(x,y,z):return add(o,yaw((x,y,z),rot))
    def box(x,y,z,w,h,zlen,tag='墙'):d.block(pt(x,y,z),w,h,zlen,rot,name+tag)
    def set_prop(asset,x,y,z,turn=0,size=1,far=142,near=False):
        d.instance(asset,pt(x,y,z),rot+turn,size,far,'solid',near)
    doors=4.6 if idx!=5 else 5.4
    wall=['3b7567','873c2b','775039','853728','765338','81402d'][idx]
    roofcolor=['48877c','3b655e','6e5340','386861','4b6359','436b60'][idx]
    w=L/2;z0=D/2;stride=(L/(8 if suspended else 6))
    # 樟木柱网，矮槛和通风窗。悬阁从东西贯穿，其余面向内院开门
    for sg in (-1,1):
        for x in (-w,-doors/2,doors/2,w):
            z=sg*z0;p=(x,0,z)
            g.lathe(p,[(.31,0),(.337,.14),(.26,.27),(.215,.38),(.209,H-.23),(.31,H-.11),(.32,H)],['68716c','839284','625547',wall,wall,LAC,COPPER],WOOD,10)
            for y in (.35,H-.65,H-.21):
                orn.hoop((x,y,z),.22,.036,GOLD,BRASS,Y,10,5)
            for sign in (-1,1):
                g.beam((x,H-.86,z),(x+sign*.78,H-.23,z),.146,.184,LAC)
                g.beam((x,H-.92,z),(x,H-.21,z+sign*.68),.126,.18,COPPER)
        g.board((0,H-.16,sg*z0),(L+1.2,.32,.35),wall)
        g.board((0,H+.04,sg*z0),(L+1.66,.105,.441),GOLD,BRASS)
        g.beam((sg*w,H-.17,-z0-.4),(sg*w,H-.17,z0+.4),.32,.27,LAC)
        spans=[(-w,-doors/2),(doors/2,w)] if sg>0 and not suspended else [(-w,w)]
        for x0,x1 in spans:
            x=(x0+x1)/2;dz=sg*z0;length0=x1-x0
            g.board((x,.35,dz),(length0,.7,.23),wall)
            for y in (.72,1.12,H-.71):
                g.board((x,y,dz),(length0,.092,.174),GOLD if y==.72 else LAC,BRASS if y==.72 else WOOD)
            pane.face([(x0,.76,dz),(x1,.76,dz),(x1,H-.19,dz),(x0,H-.19,dz)],'8dd6b8' if glass else 'e9b867',GLASS)
            count=math.ceil(length0/(1.34 if glass else .9))
            for m in range(count+1):
                u=x0+length0*m/count
                g.tube([(u,.5,dz),(u,H-.12,dz)],.055 if glass else .066,COPPER if glass else LAC,BRASS if glass else WOOD,6)
                if m<count and not glass:
                    orn.beam((u,1.13,dz),((u+length0/count),H-.75,dz),.037,.045,'bb7743')
                    orn.beam((u,H-.75,dz),((u+length0/count),1.13,dz),.037,.045,'bb7743')
            box(x,H*.5,dz,length0+.26,H,.44)
        if suspended:continue
        box(sg*w,H*.5,0,.42,H,D)
        for y in (.31,.68,1.21,H-.93):
            g.beam((sg*w,y,-z0),(sg*w,y,z0),.198,.58 if y==.31 else .093,wall)
        pane.face([(sg*w,.62,-z0),(sg*w,.62,z0),(sg*w,H,z0),(sg*w,H,-z0)],'7cbea9' if glass else 'd89462',GLASS)
        for m in range(1,10):
            uz=-z0+D*m/10
            g.tube([(sg*w,.53,uz),(sg*w,H,uz)],.057,'855234',WOOD,7)
    if not suspended:
        # 门楣向两边挑起，保留真实净空
        g.branch([(-doors*.65,H-.36,z0+.39),(-doors/2,H-.81,z0+.39),(0,H-.91,z0+.39),(doors/2,H-.81,z0+.39),(doors*.65,H-.36,z0+.39)],.138,LAC,WOOD,10,4)
        g.board((0,H-.64,z0+.42),(2.86,.77,.166),'3d5850')
        for y in (H-.315,H-.99):g.board((0,y,z0+.52),(2.93,.053,.065),GOLD,BRASS)
        for sign in (-1,1):
            set_prop('moon_light' if glass else 'reed_light',sign*(doors/2+.67),H-1.6,z0+.72,0,1.4)
            g.tube([(sign*(doors/2+.67),H-.48,z0+.72),(sign*(doors/2+.67),H+.16,z0+.72)],.031,GOLD,BRASS,6)
        for m in range(3):
            q=((m-1)*.61,H-.65,z0+.53)
            orn.hoop(q,.17,.021,GOLD,BRASS,Z,6,4)
            for sign in (-1,1):
                orn.beam(add(q,(-.105,.075*sign,0)),add(q,(.105,-.075*sign,0)),.027,.022,GOLD,BRASS)
    if glass:
        # 曲面温室，弧肋、压条、局部可开启的藻色穹窗
        ribs=[]
        for j in range(15):
            z=-z0+j*D/14
            row=[((w+.32)*cos(pi*k/20),H+4.1*sin(pi*k/20),z) for k in range(21)]
            g.tube(row,.094 if j%2 else .132,'47766a',BRASS,7)
            ribs.append(row)
        skin(pane,ribs,'70beb2',GLASS)
        for k in range(0,21,2):
            g.tube([row[k] for row in ribs],.073,'bb9658',BRASS,7)
        for row in (ribs[0],ribs[-1]):
            pane.face(row,'70b099',GLASS)
            for k in range(2,20,2):g.tube([(0,H,row[0][2]),row[k]],.064,'d3a55b',BRASS,7)
        g.lathe((0,H+4.03,0),[(1.68,0),(1.5,.24),(.89,.44),(.59,.72),(.51,1.42),(.68,1.5),(.21,1.68),(.017,2.56)],JADE_GLAZE,BRASS,14)
    else:
        rise=(2.34 if not suspended else 3.21)+idx*.08
        for sign in (-1,1):
            rafters=[]
            N=int((L+2.6)/.51)
            for j in range(N+1):
                u=2*j/N-1;row=[]
                for k in range(9):
                    f=k/8
                    x=u*(w+1.33-(1-f)*1.29)
                    y=H+rise*(1-f)**1.82+.93*abs(u)**5*(.33+.67*f)+.21*f**6
                    z=sign*(z0+1.41)*f
                    row.append((x,y,z))
                rafters.append(row)
                roof.tube(row,.066 if j not in (0,N) else .153,tint(roofcolor,1.24 if j%2 else 1.03),GLAZE,6,False)
                if j%2==0:
                    orn.pod(row[-1],(.083,.094,.092),COPPER,BRASS,6,4)
            skin(roof,rafters,roofcolor,GLAZE,sign<0)
            g.tube([r[-1] for r in rafters],.146,ROSE,WOOD,8)
            g.tube([mad(r[-1],Y,.135) for r in rafters],.037,GOLD,BRASS,6)
            g.tube([r[0] for r in rafters],.247,roofcolor,GLAZE,10)
            for u in (-1,1):
                x=u*w
                g.branch([(x,H+rise,0),(x+u*.78,H+rise+.58,0),(x+u*.96,H+rise+1.13,0),(x+u*.62,H+rise+1.45,0)],[.26,.2,.14,.036],GOLD,BRASS,9,4)
        for sign in (-1,1):
            # 漏窗山花
            for k in range(-6,7):
                zz=z0*k/7
                h=rise*(1-abs(k)/8)**1.74
                g.beam((sign*w,H,zz),(sign*w,H+h,zz),.102,.103,LAC)
            orn.hoop((sign*(w+.12),H+rise*.46,0),rise*.39,.067,GOLD,BRASS,X,18,6)
    # 工位面向来客，固定成套碰撞及可达点
    s=-z0+1.48
    zwork=s if not suspended else -3.37
    if kind in ('mist','soil','share'):
        set_prop('working_table',0,0,zwork)
        box(0,.46,zwork,2.8,.92,1.04,'桌')
    if kind=='mist':
        for i in range(3):
            set_prop('urn_1',(i-1)*.89,.91,zwork,0,1.27)
            orn.rug(((i-1)*.89,1.256,zwork),.347,.347,'6dcac0',WATER,18,wrinkle=.015)
        for m in range(8):
            set_prop('urn_0',(-1 if m<4 else 1)*4.97,0,(m%4-1.45)*2.18,0,1.52)
            # 窄口青瓮里露出泥封，根颈落在封泥上。花盆和所栽植株采用同一层级。
            orn.rug(((-1 if m<4 else 1)*4.97,.982,(m%4-1.45)*2.18),.232,.232,'644430',EARTH,15,wrinkle=.034)
            set_prop(f'herb_{(m+3)%12:02}_2',(-1 if m<4 else 1)*4.97,.982,(m%4-1.45)*2.18,1.81*m,1.48,76,True)
            box((-1 if m<4 else 1)*4.97,.84,(m%4-1.45)*2.18,1,1.68,1,'盆')
    elif kind=='brew':
        set_prop('tea_fire',0,0,zwork,0,1.34);box(0,.9,zwork,1.84,1.8,1.84,'灶')
        d.instance('tea_mist',pt(.91,1.96,zwork),rot,1.19,64,'steam',True)
        for sign in (-1,1):
            set_prop('working_table',3.58*sign,0,zwork)
            box(3.58*sign,.45,zwork,2.8,.91,1.04,'桌')
            for j in range(4):set_prop('urn_'+str(j%3),3.58*sign+.62*(j-1.5),.91,zwork,.7*j,.82)
    elif kind=='soil':
        for i in range(3):
            basket(orn,((i-1)*.91,.91,zwork),.37)
            orn.pod(((i-1)*.91,1.152,zwork),(.345,.089,.342),['a86742','5d4a35','c69559'][i],EARTH,12,5,irreg=.19)
        for j in range(6):
            x=(-1 if j<3 else 1)*4.41;z=(j%3-1.1)*1.54
            set_prop('osier',x,0,z,j*2.13,1.62)
            box(x,.33,z,1.29,.67,1.29,'筐')
    elif kind in ('store','seedbank'):
        count=7 if suspended else 5
        for j in range(count):
            x=(j-(count-1)*.5)*2.74
            set_prop('working_cabinet' if abs(x)<.01 else 'drawers',x,0,zwork,0,1.01)
            if abs(x)<.01:set_prop('seed_drawer',x,0,zwork,0,1.01)
            box(x,1.09,zwork,2.69,2.18,.94,'柜')
            for side in (-1,1):set_prop('urn_2',x+.85*side,2.151,zwork,0,.83,72,True)
        if not suspended:
            for sign in (-1,1):
                x=sign*4.6
                for z in (-2.44,2.65):g.tube([(x,0,z),(x,2.2,z)],.083,LAC,WOOD,8)
                for y in (.36,1.12,1.87):g.board((x,y,0),(1.49,.112,5.1),'9a6936')
                for j in range(6):
                    z=(j%3-1)*1.44
                    set_prop(f'herb_{(j+(0 if sign==1 else 6)):02}_3',x,.42 if j<3 else 1.177,z,j*2.34,.51,53,True)
                box(x,1.1,0,1.54,2.2,5.25,'架')
    else:
        for j in (0,1,3,4):
            dish_tea(orn,((j-2)*.515,.91,zwork),.614,True)
        for x in (-.96,0,.96):
            orn.lathe((x,0,zwork+1.13),[(.304,0),(.28,.08),(.186,.21),(.257,.39),(.345,.43),(.374,.51),(.001,.528)],'905331',WOOD,12)
            box(x,.26,zwork+1.13,.71,.525,.71,'凳')
    access=pt(0,0,zwork+(2.44 if kind=='share' else 1.84))
    here=pt(0,0,zwork)
    d.site(kind,0,title,here,3.06,hint,access)
    if suspended:
        door=pt(-w,0,0);outside=pt(-w-1.9,0,0)
    else:
        door=pt(0,0,z0);outside=pt(0,0,z0+2.03)
    d.rooms.append(dict(name=name,center=roundv(o),rot=rot,width=L,depth=D,height=H,door=roundv(door),approach=roundv(outside),station=roundv(access),action=kind))
    d.light.append([*roundv(pt(0,2.62,zwork+1.09)),7.2,1.16,idx in (0,3)])
    for mesh,label,r,style,near in ((g,'frame',350,'solid',False),(pane,'windows',212,'glass',False),(orn,'inlay',94,'solid',True),(roof,'tiles',310,'solid',False)):
        if not mesh.f:continue
        key='house_%02d_'%idx+label
        d.save(mesh,key);d.instance(key,o,rot,1,r,style,near)

def seedyard(d):
    """左侧母株从明到暗；右侧八畦之间留手推车通行，窄渠伏在坪面。"""
    rng=random.Random(173)
    mothers=[(-2.72,-5.93),(-5.23,-7.34),(-7.74,-8.98),(-10.25,-10.47),(-12.9,-10.28),(-15.51,-9.32),(-17.93,-7.56),(-16.02,-5.12),(-12.84,-4.82),(-9.93,-4.91),(-7.35,-12.86),(-10.6,-14.45)]
    shell=Mesh();trim=Mesh()
    for i,(x,z) in enumerate(mothers):
        p=(x,0,z);size=1.24 if i==0 else rng.uniform(.93,1.14)
        shell.lathe(p,[(1.09,-.034),(1.037,.058),(.811,.18),(.42,.237),(.001,.24)],['425846','496045','564b37','705237','6b5037'],EARTH,19,.11,2*i)
        d.block((x,.42,z),1.14,.84,1.14,0,'母株')
        d.site('stock',i,'',p,2.38,'',add(p,(0,0,1.51)))
        d.sites[-1].update(scale=round(size,4),base=.24,rot=round(rng.random()*tau,5))
        for j in range(8):
            a=j*pi*.25+i
            q=polar(p,.854,.081,a)
            trim.pod(q,(.17,.14,.16),rng.choice(['60735a','77745c','7b826b']),STONE,6,4,irreg=.16)
        for j in range(4):
            d.stamp('bank_'+str((j+1+i)%4),polar(p,.741,.124,i+j*1.56),rng.random()*tau,rng.uniform(.38,.59))
        sign=add(p,(.649,.13,.501))
        trim.beam(sign,mad(sign,Y,.42),.046,.049,COPPER)
        trim.board(mad(sign,Y,.36),(.3,.177,.047),'d79757')
        for j in range(3):
            trim.board(add(sign,((j-1)*.065,.352,.024)),(.029,.086-.04*(j%2),.008),INK,SILK)
    # 叶箱、垫石、阴帘和水痕分离，改作时只替换该畦的局部物件
    bed=Mesh();parts=Mesh()
    for j in range(4):
        a=j*pi/2
        p=yaw((0,0,1.17),a)
        bed.board(mad(p,Y,.106),(2.42,.214,.24),'6e7260',STONE,a)
        for k in range(2):
            bed.board(mad(p,Y,.254+k*.126),(2.38,.118,.105),'8b5532',WOOD,a)
        bed.board(mad(p,Y,.397),(2.435,.067,.169),'b2743f',WOOD,a)
        for k in (-1,1):
            parts.pod(add(mad(p,Y,.317),yaw((k*.87,0,.066),a)),.031,GOLD,BRASS,6,3)
        foot=yaw((1.16,0,1.16),a)
        bed.tube([foot,mad(foot,Y,.48)],.119,LAC,WOOD,8)
        bed.tube([mad(foot,Y,.421),mad(foot,Y,.48)],.124,COPPER,BRASS,8)
    for x in (-1.16,1.16):
        bed.tube([(x,.11,-1.158),(x,2.59,-1.158)],.061,'b09052',FIBRE,7)
        for y in (.56,1.12,1.68,2.12,2.54):parts.tube([(x,y,-1.158),(x,y+.047,-1.158)],.074,'73603a',FIBRE,7)
        bed.beam((x,1.97,-1.158),(x,2.523,-.684),.044,.053,'ab8247',FIBRE)
    bed.tube([(-1.28,2.55,-1.158),(1.28,2.55,-1.158)],.073,LAC,WOOD,8)
    d.save(bed,'bed_frame');d.save(parts,'bed_nails')
    for s in range(3):
        dirt=Mesh()
        color=['875b3f','544939','b08052'][s]
        edge=[]
        for j in range(12):
            row=[]
            for k in range(12):
                x=(k/11-.5)*2.27;z=(j/11-.5)*2.27
                h=.332+.024*sin(5*x)*cos(9*z)+.014*cos(z*5)+.018*rng.random()
                if abs(x)<.29 and abs(z)<.29:h=.37
                row.append((x,h,z))
            edge.append(row)
        skin(dirt,edge,color,EARTH,True,uvscale=1.)
        for j in range((28,16,67)[s]):
            p=(rng.uniform(-1,1),.363,rng.uniform(-1,1))
            if max(abs(p[0]),abs(p[2]))<.32:continue
            dirt.pod(p,(.058,.021,.043),tint(color,rng.uniform(.68,1.37)),EARTH,5,3,irreg=.2)
        d.save(dirt,'soil_'+str(s))
        cloth=Mesh()
        drop=(.13,1.24,2.13)[s]
        for j in range(9):
            x=(j-4)*.254
            line=[(x,zheight+.42,-1.08+drop*t) for t,zheight in [(0,2.138),(.32,2.111-.16*drop),(.72,2.117-.18*drop),(1,2.12-.071*drop)]]
            for a,b in zip(line,line[1:]):
                cloth.face([add(a,(-.118,0,0)),add(b,(-.118,0,0)),add(b,(.118,0,0)),add(a,(.118,0,0))],['c88042','c58242','9b5736'][s] if j%3 else 'e0b66b',SILK,w=.14)
        for x in (-1.135,1.135):
            cloth.beam((x,2.536,-1.147),(x,2.54-.071*drop,-1.08+drop),.037,.041,LAC)
        cloth.tube([(-1.2,2.54-.071*drop,-1.08+drop),(1.2,2.54-.071*drop,-1.08+drop)],.062,'bf9956',FIBRE,7)
        d.save(cloth,'shade_'+str(s))
    wet=Mesh()
    for j in range(11):wet.rug((rng.uniform(-.84,.84),.393,rng.uniform(-.84,.84)),.23,.14,'627e66',WATER,12,j,.18)
    d.save(wet,'wet_soil')
    for i in range(8):
        p=(3.41+4.46*(i%2),0,-6.4-4.21*(i//2))
        d.site('plot',i,'第'+'一二三四五六七八'[i]+'畦',p,2.63,'',add(p,(0,0,1.89)))
        d.block(mad(p,Y,.237),2.54,.48,2.54,0,'畦')
        for sign in (-1,1):d.block(add(p,(sign*1.16,1.295,-1.16)),.149,2.59,.149,0,'阴帘竿')
        d.instance('bed_frame',p,distance=106)
        d.instance('bed_nails',p,distance=42,detail=True)
        # 木刻畦签用不同切口数量，兼容小屏辨序
        trim.board(add(p,(0,.363,1.259)),(.68,.236,.051),LAC)
        for j in range(i+1):
            trim.board(add(p,((j-i*.5)*.068,.352,1.29)),(.029,.097,.029),GOLD,BRASS)
    for x in (1.73,9.57):
        for sg in (-1,1):shell.beam((x+.126*sg,.043,-21.68),(x+.126*sg,.043,-4.37),.067,.087,'898975',STONE)
        shell.beam((x,.021,-21.68),(x,.021,-4.37),.187,.023,'59998c',WATER)
    p=(4.91,0,-2.65)
    d.instance('tea_fire',p);d.block(mad(p,Y,.811),1.37,1.62,1.37,0,'小灶')
    d.instance('tea_mist',add(p,(.687,1.461,0)),0,1.,64,'steam',True)
    d.site('brew',1,'石坪小灶',p,2.8,'带上任一收成，煎茶带回席边',add(p,(-1.58,0,0)))
    d.light.append([4.91,1.25,-1.87,3.5,1.16,False])
    d.instance('osier',(6.12,0,-2.62),.27,1.08)
    d.block((6.12,.35,-2.62),.871,.69,.871,0,'灶篮')
    for j in range(6):
        a=j*1.26
        trim.tube([(6.12+.15*cos(a),.11,-2.62+.15*sin(a)),(6.12+.27*cos(a),.63+.1*sin(a),-2.62+.27*sin(a))],[.061,.047],'8d633c',BARK,7)
    d.put(shell,'yard',O,186);d.put(trim,'labels',O,57,'solid',True)

def heartwood(d):
    """主根并非若干直筒拼接。外皮按母线连续扭转，细根从同一曲线的皮层长出。"""
    rng=random.Random(27)
    g=Mesh();detail=Mesh();fittings=Mesh()
    paths=[
        [(-32.9,-5,-22,3.7),(-33.1,4.7,-21.2,3.68),(-30,11.5,-18.8,3.47),(-22,16,-21,4.4),(-14,21,-28,5.15),(-6,27,-31,5.5),(7,31,-33.8,5),(21,25,-34,4.19),(32.6,14,-28.4,3.95),(33,5,-20,3.32),(33,-5,-17,3.28)],
        [(-48,-3,17,3.26),(-47,8,18,3.34),(-42,13,11,3.01),(-39,16,-1,3.78),(-30,19,-8,3.25),(-16,22,-12,2.42),(-6,24,-20,3.05),(1,25,-31,4.3),(-1,34,-40,5.71),(4,48,-44,6.92),(1,61,-42,8.47),(-4,79,-40,11.22)],
        [(44,-5,22,3.11),(43,5,20,2.85),(35,10,19,2.61),(27,14,14,2.86),(20,13.5,4,2.32),(16,11,-6,1.75),(21,12,-15,2.33),(28,16,-24,2.91),(30,25,-33,3.28),(20,37,-40,4.34),(6,43,-44,6.12)],
        [(-32,3,-21,2.35),(-34,9,-29,2.16),(-28,16,-35,2.76),(-17,17.9,-37,2.66),(-5,21,-42,3.21),(9,24,-43,2.46),(16,31,-43,3.2),(15,43,-44,4.08),(8,53,-44,4.93)],
        [(-2,79,-41,6.71),(-18,60,-39,5.38),(-33,55,-26,4.48),(-42,41,-17,4.12),(-44,35,2,3.4),(-37,28,16,3.6),(-25,24,23,2.6),(-16,22,28,2.07),(-5,19,31,1.4),(9,16,37,.78)]]
    for t,path in enumerate(paths):
        samples=curve(path,8)
        pts=[q[:3] for q in samples];r=[q[3] for q in samples]
        g.tube(pts,r,['473b32','514438','514333','423930','42372d'][t],BARK,28,True,rough=.183,flat=.93,seed=t)
        right=None;basis=[]
        for j,p in enumerate(pts):
            tangent=unit(diff(pts[min(j+1,len(pts)-1)],pts[max(0,j-1)]))
            if right is None:right=unit(cross(tangent,Z))
            right=unit(mad(right,tangent,-dot(right,tangent)))
            basis.append((right,cross(tangent,right)))
        for k in range(12):
            strand=[];radii=[]
            for j,p in enumerate(pts):
                a=k*tau/12+sin(j*.114+k*.32+t)*.51+j*.024
                u,v=basis[j]
                strand.append(add(p,add(mul(u,r[j]*.915*cos(a)),mul(v,r[j]*.875*sin(a)))))
                radii.append(r[j]*(.143+.052*cos(k*2.31+j*.21)))
            target=g if k%3==0 else detail
            target.tube(strand,radii,('6c563d','594631','534331','675336','564435')[k%5],BARK,8 if k%3==0 else 6,False,rough=.21)
            if k%4==0:
                for j in range(12,len(pts)-10,13):
                    base=strand[j]
                    if base[1]<14:continue
                    # 老树根瘤上成簇的层孔菌
                    for m in range(4):
                        p=add(base,(rng.uniform(-.48,.48),m*.46,rng.uniform(-.36,.36)))
                        s=rng.uniform(.69,1.61)
                        detail.lathe(p,[(.27*s,-.11*s),(.77*s,-.055*s),(s,0),(.93*s,.114*s),(.43*s,.29*s),(.02*s,.367*s)],['955931','d9a357','f4cc73','bc692f','99522b','855128'],PETAL,12,.22,m+1,.71)
        # 有长有短的细须，中央活动带保留通行净高
        for j in range(8,len(pts)-6,3):
            if pts[j][1]<13 or pts[j][1]>48:continue
            length0=min(pts[j][1]-9.8,rng.uniform(4,16))
            if pts[j][2]<-34:length0*=.49
            if length0<3.2:continue
            for k in range(rng.randrange(2,6)):
                start=add(pts[j],(rng.uniform(-1,1),-r[j]*.46,rng.uniform(-1,1)))
                drop=length0*rng.uniform(.66,1)
                end=add(start,(rng.uniform(-2,2),-drop,rng.uniform(-1.85,1.52)))
                vine=[start,add(mix(start,end,.34),(.57,0,-.183)),add(mix(start,end,.75),(-.23,0,.34)),end]
                detail.branch(vine,[.22,.116,.077,.013],'655133',BARK,6,5,rough=.2,wind=.35)
                if k%2:
                    for q in range(3):
                        bud=add(end,(rng.uniform(-.105,.105),q*.24,rng.uniform(-.08,.08)))
                        detail.pod(bud,(.12,.26,.12),'a5bb64' if q else 'ffb85a',LEAF if q else GLOW,7,4,wind=.84)
    for x,z,r in ((-33,-21.6,3.7),(-48,17.6,3.31),(33,-18.5,3.42),(44,21,3.08)):
        # 圆形根座以相交八边形阻挡，避免用单一小盒漏出边缘
        d.block((x,2.4,z),r*2.03,4.8,r*1.21,0,'古根')
        d.block((x,2.4,z),r*2.03,4.8,r*1.21,pi/2,'古根')
        for k in range(10):
            a=tau*k/10
            loc=polar((x,0,z),r*1.1,-.082,a)
            d.stamp('bank_'+str(k%6),loc,a,rng.uniform(1.14,2.11))
    # 遥望正中空心的铜环药轮，左右两只巨柜从空中探出
    d.timber=np.asarray(g.p,dtype=np.float64)[np.asarray(g.f)]
    wheel=(0,16.86,-33.1)
    for r in (3.04,3.37,4.26):
        fittings.hoop(wheel,r,.11 if r<4 else .21,GOLD,BRASS,Z,64,8)
    for j in range(12):
        a=j*pi/6;u=(cos(a),sin(a),0)
        fittings.tube([mad(wheel,u,3.18),mad(wheel,u,4.26)],.055,GOLD,BRASS,6)
        fittings.pod(mad(wheel,u,3.81),(.177,.178,.207),GLOW_WARM if j%3==0 else JADE_GLAZE,GLOW if j%3==0 else GLAZE,9,5)
    for sg in (-1,1):
        base=(sg*8.9,15.53,-32.24+sg*1.84);s=1.62
        cupboard(fittings,base,5,4,s,'914632',8,True)
        for side in (-1,1):
            pin=add(base,(side*2.08,0,.47))
            # 由柜顶榫座起吊，索股不穿越药屉。下方灯绳单独固定在底板。
            seat=add(base,(side*2.08,s*2.13,.04))
            if sg<0:aim=(seat[0],23.4 if side<0 else 26.7,-29.6 if side<0 else -31.)
            else:aim=(seat[0],30.18,-33.78)
            label=('西' if sg<0 else '东')+'悬柜'+('左' if side<0 else '右')+'榫'
            d.attach_to_root(fittings,'wheel',label,seat,aim,.097,GOLD)
            fittings.tube([pin,mad(pin,Y,-2.1)],.04,ROPE,FIBRE,7)
            d.instance('reed_light',mad(pin,Y,-3.47),size=1.62,distance=310)
    for sg in (-1,1):
        point=add(wheel,(sg*1.84,9.66,-.21))
        d.attach_to_root(fittings,'wheel','药轮'+('西' if sg<0 else '东')+'扣',
                         add(wheel,(sg*1.84,3.74,0)),point,.112,COPPER)
    fittings.tube([add(wheel,(0,4.23,0)),mad(wheel,Y,1.4)],.054,GOLD,BRASS,8)
    d.instance('reed_light',add(wheel,(0,-1.17,0)),0,3.11,371)
    d.put(g,'heartwood',(0,18,-13),641)
    d.put(detail,'burls',(0,18,-13),175,'solid',True)
    d.put(fittings,'wheel',(0,18,-32),478)

STORIES=[
('半只筛','师傅把裂筛穿回两道鱼线。过筛的细泥归小芽，粗粒铺在陶盆底。'),
('错刻的签','旧签把两株写成了同一个名。学徒在叶缘旁补刻了三道缺口。'),
('一人一盏','去年落石封道，散去的采种人依次把杯口翻过来，最后一只留给带路人。'),
('雨声秤','吊绳上第七个结被磨得发白。夜里听见铜坠碰了石台，守圃人就去关水。'),
('苔上旧履','草绳鞋湿透了，鞋底拴了干叶。有人把第二双留在背风口。'),
('半壁石书','岩层薄得像能翻页。拉车人按水痕叠好五片，最上方压着半把陈籽。'),
('对响铃','两只瓷铃各有一道裂。靠近落水的先响，另一只要等回声。'),
('晒晚霞','新摘的赤珠滚进旧叶里，晾满了三盘。空盘搭在炉边，留给走夜路的人。'),
('须编小桥','旧时过水用的两根粗须缠在栏端，新绳照旧一股右捻，一股左捻。'),
('鱼鳞灯','磨薄的贝片围住小灯，倒影跟着潭水游过岩壁。'),
('逆风的种','空籽壳往坡下滚，重籽留在风篦里。木匣背面刻着来年的畦号。'),
('白穗信','晾穗人每往南一步就折一支穗。旅伴回来时，最后一束还没有干。')]

def vignette(d,i,p,angle):
    g=Mesh()
    def at(q):return add(p,yaw(q,angle))
    if i in (0,1,2,5,7,10):
        workbench(g,O,2.52,1,.82,'855132')
        d.block(mad(p,Y,.416),2.52,.83,1.,angle,'叙事桌')
    if i==0:
        basket(g,(-.61,.82,0),.412)
        for n in range(13):
            y=.95+n*.054
            g.tube([(.16+.032*sin(n),y,0),(.96,y,.02)],.012,ROPE,FIBRE,5,False)
        g.hoop((.56,1.28,0),.511,.052,LAC,WOOD,Z,24,6,.31,5.87)
        for x in (.65,.722):g.beam((x,.86,.036),(x,1.67,.036),.021,.029,'cedabb',FIBRE)
    if i==1:
        urn(g,(-.68,.82,0),.78,'9c5e40',2)
        for j in range(6):
            x=-.18+j*.212
            g.board((x,.851,0),(.18,.04,.74),'d9a367',WOOD,.05*cos(j))
            for k in range(3 if j in (1,2) else 1):
                g.board((x,.878,.19-.12*k),(.117,.006,.025),ROSE,SILK)
        scroll(g,(.48,.82,-.37),.98,1.15)
    if i==2:
        for j in range(5):dish_tea(g,((j-2)*.487,.82,.058),.62,j<4)
        hanging_light(g,(.88,.82,-.28),.69,True)
    if i==3:
        g.lathe(O,[(.67,0),(.63,.13),(.46,.27),(.51,.31),(.44,.37),(.01,.4)],'7f7362',STONE,11,.12)
        g.tube([(-.55,0,0),(-.55,2.59,0),(.76,2.59,0)],.084,LAC,WOOD,7)
        g.tube([(0,.91,0),(0,2.59,0)],.021,ROPE,FIBRE,6)
        for j in range(7):g.pod((0,1.02+.21*j,0),.045,ROPE,FIBRE,7,4)
        g.lathe((0,.44,0),[(.193,0),(.216,.083),(.136,.24),(.11,.38),(.047,.56)],GOLD,BRASS,9)
    if i==4:
        for side in (-1,1):
            for j in range(2):
                q=(side*.58+(j-.5)*.37,.046,.14*side)
                g.pod(q,(.16,.063,.41),ROPE,FIBRE,13,4)
                for n in range(8):
                    g.tube([add(q,(-.144,.021,-.22+.059*n)),add(q,(0,.116,-.14+.052*n)),add(q,(.144,.029,-.221+.055*n))],.018,LAC,FIBRE,4)
            for j in range(3):
                g.pod((side*.52,.121,-.55+.068*j),(.287,.023,.087),'b59d57',LEAF,8,4)
    if i==5:
        for j in range(5):
            g.lathe((-.26+.076*cos(j),.82+j*.087,0),[(.49,0),(.65,.03),(.622,.078),(.013,.087)],tint('64777b',.91+.084*j),STONE,8,.13,j,.67)
        for j in range(11):
            g.pod((-.22+.22*sin(j*4.2),1.278,.18*cos(j)),(.047,.028,.036),'c0914b',FIBRE,6,3)
        scroll(g,(.72,.82,0),.53,.72)
    if i==6:
        for sg in (-1,1):
            q=(sg*.883,0,0)
            g.beam(q,mad(q,Y,2.8),.18,.18,ROSE)
            g.tube([(sg*.427,1.11,0),(sg*.427,2.8,0)],.017,ROPE,FIBRE,6)
            g.lathe((sg*.427,1.16+.13*sg,0),[(.321,0),(.281,.18),(.211,.411),(.09,.509),(.03,.61)],'59a192' if sg<0 else 'caa568',GLAZE,12)
            g.pod((sg*.427,1.073+.13*sg,0),.087,GOLD,BRASS,7,4)
        g.board((0,2.71,0),(2.48,.166,.21),LAC)
    if i==7:
        for j in range(3):
            q=((j-1)*.795,.82,0);urn(g,q,1.03,'976648',1)
            for k in range(14):
                g.pod(polar(q,.19+.06*sin(k*1.92),.29+.079*sin(k*2.31),k*2.4),.064,'d6542d' if k%2 else 'e49345',GLAZE,7,4)
    if i==8:
        for sg in (-1,1):g.beam((sg*1.38,0,0),(sg*1.38,1.46,0),.206,.208,LAC)
        for k in range(3):
            g.tube([(-1.42+.071*j,1.16+.16*cos(j*pi/20)+.049*cos(j*.74+k*2.09),.049*sin(j*.74+k*2.09)) for j in range(41)],.053,ROPE,FIBRE,6)
    if i==9:
        hanging_light(g,O,1.82,True)
        for j in range(11):g.pod(polar(O,.53,.47,j*tau/11),(.12,.31,.12),'9acbc2',GLAZE,8,4)
    if i==10:
        basket(g,(-.546,.82,0))
        for j in range(13):
            g.tube([(.148+.064*j,.82,0),(.148+.064*j,1.45+.2*cos(.56*j),-.063)],.028,ROPE,FIBRE,5)
            g.pod((.148+.064*j,.87+.055*sin(j),.04),(.027,.046,.045),'c4893d',FIBRE,6,3)
        g.board((.541,1.08,0),(1.14,.073,.054),LAC)
    if i==11:
        basket(g,O,.67)
        for j in range(21):
            top=polar(O,.76+.41*sin(j),1.53+.274*sin(j*4.23),j*2.4)
            g.branch([O,(.04,.62,.02),mix(top,Y,.5),top],[.019,.018,.013,.009],'b78a4d',FIBRE,6,4)
            g.pod(top,(.059,.298,.063),'fff1b7',PETAL,6,4,wind=.7)
    if i in (3,4,6,8,9,11):d.block(mad(p,Y,.61),2.93 if i==8 else 2.04,1.22,1.16,angle,'叙事件')
    key='tale_%02d'%i;d.save(g,key);d.instance(key,p,angle,1,147)
    title,body=STORIES[i];d.stories.append([title,body])
    d.site('story',i,title,p,2.69,body,at((0,0,1.68)))

def welcome(d):
    p=Mesh();m=Mesh()
    # 出生石坪的嵌铜纹样与行路分岔
    for radius,hue in ((3.92,COPPER),(3.78,GOLD),(2.95,'a28d55'),(1.32,'688275')):
        p.hoop((0,.011,0),radius,.018,hue,BRASS,Y,64,5)
    for j in range(12):
        a=j*pi/6;u=radial(a);t=left(u)
        q=mul(u,3.41)
        p.face([mad(mad(q,Y,.028),u,-.294),mad(mad(q,Y,.027),t,.114),mad(mad(q,Y,.026),u,.287),mad(mad(q,Y,.028),t,-.114)],'e2ac56' if j%3==0 else 'b29962',BRASS)
    for j in range(4):
        a=j*pi/2;u=radial(a)
        for v in range(7,52,3):
            for side in (-1,1):
                q=mad(mul(u,v),left(u),1.22*side)
                p.tube([mad(mad(q,Y,.012),u,-.38),mad(mad(q,Y,.012),u,.38)],.015,'9c915d',BRASS,5,False)
    # 垂绦门从身后迎客，在横梁之下始终保留正中四米以上的空路
    for sg in (-1,1):
        q=(sg*3.37,0,8.12)
        p.lathe(q,[(.48,0),(.51,.139),(.31,.27),(.258,.43),(.231,4.358),(.35,4.6),(.39,4.73)],['637267','7c8168','96744a',LAC,ROSE,GOLD,LAC],WOOD,11)
        p.beam((sg*3.37,3.76,8.12),(sg*2.48,4.57,8.12),.213,.228,'ab6a39')
        d.block(mad(q,Y,2.27),.612,4.54,.612,0,'门')
        hook=mad(mad(q,Y,3.06),X,-sg*.89)
        d.instance('reed_light',hook,size=1.46)
        m.tube([mad(hook,Y,1.24),mad(hook,Y,1.79)],.038,GOLD,BRASS,7)
        for j in range(5):
            r=mad(mad(q,Y,4.22),X,sg*(.5+.159*j))
            m.tube([r,mad(r,Y,-1.71+.31*sin(j))],.056,'b6552f' if j%2 else GOLD,SILK,6,wind=.64)
        d.light.append([*roundv(hook),5.,.93,False])
    p.branch([(-5,5.2,8.12),(-3,4.71,8.12),(0,4.57,8.12),(3,4.71,8.12),(5,5.2,8.12)],.221,'7e4933',WOOD,10,6)
    p.board((0,4.148,8.12),(2.77,.72,.157),'385649')
    for j in (-1,0,1):m.hoop((j*.68,4.14,8.022),.239,.034,GOLD,BRASS,Z,8,5)
    # 空盏始终与归程点共处，交茶后换上有茶的釉盏
    workbench(p,(3.74,0,6.3),2.62,1.04,.91)
    d.block((3.74,.455,6.3),2.62,.91,1.04,0,'归席案')
    dish_tea(m,(4.59,.91,6.29),.614,True)
    urn(m,(2.94,.91,6.23),.78,'5b9886')
    cup=Mesh();dish_tea(cup,O,.72,False);d.save(cup,'cup_empty')
    d.site('return',0,'归程门',(0,0,8),3.4,'在这里存档歇脚，也可以留下茶再走',(0,0,7.57))
    d.site('share',1,'等客的空盏',(3.71,0,6.3),2.6,'把一盏暖胃茶留在这里',(3.71,0,4.83))
    d.put(p,'welcome',O,264);d.put(m,'cord',O,91,'solid',True)
    # 远看成路标，近看能认出器形
    for j in range(4):
        for sign in (-1,1):
            q=yaw((sign*4.75,0,-51.72),j*pi/2)
            d.instance('guide',q,j*pi/2,1.37,314)
            d.block(mad(q,Y,1.47),.67,2.94,.67,0,'路灯')
    for x,z in [(-4.34,-3.8),(10.7,-16.59),(-17.9,-12.92),(10.55,-4.15),(-8.65,6.74),(9.82,6.12),(-6.78,-22.26),(6.81,-22.35)]:
        q=(x,0,z);d.instance('guide',q,0,1.05,174)
        d.block(mad(q,Y,1.2),.5,2.4,.5,0,'圃灯')
        d.light.append([x,2.31,z,4.7,.88,False])

def make_hub(d):
    for i in range(6):pavilion(d,i)
    seedyard(d);heartwood(d);welcome(d)
    for j,(p,a) in enumerate([((12.1,0,-22.17),-.48),((-14.53,0,-14.12),.1),((8.24,0,12.87),-1.89),((-11.1,0,5.32),1.66)]):
        vignette(d,j,p,a)
    for j,key in enumerate(list(PADS)[1:]):
        center,R,name=PADS[key]
        # 每个岔口取两条外连路之间最宽的空扇区，避开主线
        directions=[]
        for a,b,_,k in PATHS:
            if a==key or b==key:
                v=diff(k[0] if a==key else k[-1],center)
                directions.append(atan2(v[2],v[0]))
        directions.sort()
        gap,angle=max((b-a,(a+b)*.5) for a,b in zip(directions,directions[1:]+[directions[0]+tau]))
        side=radial(angle);t=left(side);direction=-angle-pi/2
        base=mad(center,side,.52*R)
        vignette(d,j+4,base,direction)
        root=Mesh()
        for sign in (-1,1):
            q=mad(base,t,sign*2.88)
            d.instance('moon_light' if j in (0,2,5) else 'reed_light',mad(q,Y,1.6),direction,1.34,212)
            root.tube([q,mad(q,Y,1.6)],.169,LAC,WOOD,7)
            d.block(mad(q,Y,.98),.4,1.96,.4,0,'驿灯')
        # 四方归途，各有一组未被连根拔起的野母株
        for k in range(3):
            q=mad(mad(base,side,2.67),t,1.71*(k-1))
            root.lathe(q,[(.82,0),(.63,.147),(.028,.206)],'5e5a3b',EARTH,10,.18,j)
            plant=(j*3+k)%12
            item=d.site('wild',j*3+k,name+' · 林下母株',q,2.18,'',mad(q,side,1.3))
            item.update(herb=plant,base=.205,scale=1.17,rot=k*2.31)
            d.block(mad(q,Y,.4),.87,.8,.87,0,'野生母株')
        giant=mad(center,side,.78*R)
        pts0=[mad(giant,t,-7),add(mad(giant,t,-5),(0,8+j*.93,0)),add(mad(giant,side,1.3),(0,11+j,0)),add(mad(giant,t,6),(0,8.42,0)),mad(giant,t,8)]
        root.branch(pts0,[1.67,1.21,1.55,1.2,1.68],'5c5044',BARK,13,8,rough=.21,seed=j)
        for foot in (pts0[0],pts0[-1]):d.block(mad(foot,Y,2.5),3.42,5,3.42,0,'根脚')
        for k in range(3+j):
            q=add(mad(giant,t,-4+k*8/(j+3)),(0,4.5+sin(k*.78)*2,0))
            root.tube([q,mad(q,Y,6+j*.72)],.046,ROPE,FIBRE,5)
            d.instance('reed_light' if j%2 else 'moon_light',mad(q,Y,-1.37),direction,1.63,244)
        d.put(root,'arbor_'+key,center,369)
    for side,(key,q,out) in SEAMS.items():
        d.site('gate','WENS'.index(side),key,mad(q,out,-10),4.1,'旅途终点，沿路灯可回迎香坪',mad(q,out,-11.65))
    d.cameras=[
       ['01_入口母株',[0,2.46,3.88],[-1.15,2.25,-11.52],64],
       ['02_叶脉',[-2.14,1.46,-4.95],[-2.72,.84,-5.93],46],
       ['03_八畦回看',[5.87,5.53,-23.53],[5.57,.92,-11.67],61],
       ['04_铜轮远望',[0,2.6,32],[0,14.7,-31],54],
       ['05_斜碰门框',[-23.12,2.41,-15.31],[-20.8,1.35,-20.84],68],
       ['06_阁下穿行',[.18,2.08,-54.33],[0,4.21,-34],68],
       ['07_悬柜回眸',[3,10.67,-42.9],[.73,9.6,-46.7],62],
       ['08_砂釜近景',[3.85,1.78,-.93],[4.95,.982,-2.68],46],
       ['09_茶席归灯',[1.35,2.19,2.04],[3.83,1.42,6.49],60]]
