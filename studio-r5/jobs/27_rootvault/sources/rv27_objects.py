"""27 近景器物库。桌脚、灯座、器底与挂钩都有各自的装配基准。"""
from rv27_valley import *
GOLD='d7a653';COPPER='a66838';ROSE='8b3e2a';LAC='603625';INK='334748'
BONE='f0dbad';JADE_GLAZE='4d9b88';GLOW_WARM='ffbd54';ROPE='bc945e'

def urn(g,p,s=1,c=JADE_GLAZE,kind=0):
    profiles=[
    [(0,0),(.18,0),(.21,.04),(.2,.08),(.29,.22),(.314,.39),(.26,.51),(.18,.56),(.165,.65),(.21,.666),(.21,.708),(.155,.718),(.145,.648),(.15,.52),(.04,.39)],
    [(0,0),(.14,0),(.15,.03),(.21,.065),(.3,.22),(.325,.31),(.32,.343),(.29,.348),(.27,.23),(.2,.1),(0,.069)],
    [(0,0),(.226,0),(.25,.054),(.252,.42),(.224,.47),(.18,.49),(.202,.503),(.213,.54),(.16,.55),(.14,.44),(0,.38)]]
    profile=profiles[kind]
    g.lathe(p,[(r*s,h*s) for r,h in profile],c,GLAZE,16)
    bands=[[(.207,.05),(.3,.256),(.306,.286),(.207,.69)],[(.154,.03),(.297,.217),(.319,.325)],[(.248,.076),(.245,.377),(.214,.523)]][kind]
    for r,h in bands:g.hoop(mad(p,Y,h*s),r*s,.012*s,GOLD if kind!=1 else BONE,BRASS,Y,15,4)
    if kind==2:
        g.lathe(mad(p,Y,.544*s),[(.203*s,0),(.224*s,.032*s),(.157*s,.058*s),(.079*s,.062*s),(.04*s,.093*s),(.067*s,.127*s),(.018*s,.162*s)],'995534',WOOD,14)
        g.board(add(p,(0,.228*s,.254*s)),(.2*s,.211*s,.012*s),'f5d49c',SILK)
        g.pod(add(p,(0,.231*s,.269*s)),(.054*s,.069*s,.005*s),'b33f22',SILK,8,4)
    if kind==0:
        for sg in (-1,1):
            g.hoop(add(p,(sg*.26*s,.467*s,0)),.087*s,.023*s,c,GLAZE,Z,12,5,stretch=1.27)

def hanging_light(g,p,s=1,teal=False):
    # 含落脚铜柱、棱纸、腰线、灯胆、提环
    body='81dfd4' if teal else 'ffb449'
    g.lathe(p,[(s*r,s*h) for r,h in [(.23,0),(.26,.055),(.17,.112),(.164,.15),(.24,.174)]],COPPER,BRASS,10)
    g.lathe(p,[(s*r,s*h) for r,h in [(.15,.132),(.246,.19),(.274,.33),(.249,.493),(.152,.599)]],
            [tint(body,.73),body,between(body,'fff1ae'),body,tint(body,.8)],GLOW,12,.025)
    for i in range(8):
        a=i*pi/4
        g.tube([polar(p,r*s,h*s,a) for r,h in [(.162,.13),(.25,.19),(.278,.33),(.252,.5),(.157,.605)]],.012*s,'783c26',WOOD,4,False)
    for h,r in ((.19,.25),(.505,.241),(.125,.181)):g.hoop(mad(p,Y,h*s),r*s,.017*s,GOLD,BRASS,Y,12,4)
    g.lathe(p,[(r*s,h*s) for r,h in [(.175,.558),(.29,.591),(.33,.62),(.257,.627),(.124,.685),(.07,.727),(.065,.77)]],ROSE,WOOD,9)
    g.hoop(mad(p,Y,.826*s),.074*s,.015*s,GOLD,BRASS,Z,10,5)

def dish_tea(g,p,s=1,filled=True):
    urn(g,p,s,'82b6a1',1)
    if filled:
        g.rug(mad(p,Y,.268*s),.285*s,.285*s,'b26227',GLAZE,25,wrinkle=0)
        for k in range(4):
            q=polar(p,.12*s,.273*s,k*pi*.5)
            g.pod(q,(.061*s,.012*s,.024*s),'c6bb66' if k!=2 else '658548',LEAF,7,3)
    for j in range(8):
        q=polar(p,.289*s,.187*s,j*pi/4)
        g.pod(q,(.024*s,.031*s,.024*s),'ffe4b3',GLAZE,5,3)

def workbench(g,p,L=2.8,D=1.04,H=.91,c='955733'):
    for x in (-1,1):
        for z in (-1,1):
            foot=add(p,(x*(L*.5-.16),0,z*(D*.5-.153)))
            g.lathe(foot,[(.099,0),(.114,.044),(.084,.103),(.074,H*.61),(.102,H-.185),(.094,H-.09)],LAC,WOOD,8)
            g.hoop(mad(foot,Y,.11),.078,.014,COPPER,BRASS,Y,8,4)
        g.beam(add(p,(x*(L*.5-.16),.21,-D*.5+.1)),add(p,(x*(L*.5-.16),.21,D*.5-.1)),.073,.083,LAC)
    for sign in (-1,1):
        g.board(add(p,(0,H-.145,sign*(D*.5-.164))),(L-.19,.132,.089),LAC)
        g.board(add(p,(0,H-.143,sign*(D*.5-.113))),(L-.38,.024,.018),GOLD,BRASS)
    for k in range(4):g.board(add(p,(0,H-.056,(k-1.5)*D*.25)),(L,.112,D*.25-.006),tint(c,1+.043*cos(k*4)))

def cupboard(g,p,nx=4,ny=4,scale=1.,color=ROSE,open_i=-1,hero=False,slide_part=None):
    # 由四周榫梁与逐屉药格装成，抽屉有错动、锁孔与扁铜环
    L=nx*.58*scale;H=ny*.46*scale;D=.77*scale
    def P(x,y,z):return add(p,(x,y,z))
    for sign in (-1,1):
        g.beam(P(sign*(L/2+.046*scale),0,0),P(sign*(L/2+.046*scale),H+.21*scale,0),.129*scale,D,LAC)
        g.beam(P(sign*(L/2+.046*scale),0,D*.51),P(sign*(L/2+.046*scale),H+.21*scale,D*.51),.046*scale,.059*scale,GOLD,BRASS)
    for h in (.079*scale,H+.21*scale):
        g.board(P(0,h,0),(L+.38*scale,.16*scale,D+.19*scale),LAC)
        g.board(P(0,h+.04*scale,D*.64),(L+.34*scale,.034*scale,.025*scale),GOLD,BRASS)
    for i in range(nx):
        for j in range(ny):
            owner=g
            if slide_part is not None and j*nx+i==open_i:g=slide_part
            dx=(i-(nx-1)*.5)*scale*.58;dy=(.37+.46*j)*scale
            slide=scale*(.35 if j*nx+i==open_i and slide_part is None else .016+.009*sin(2*i+3*j))
            drawer=P(dx,dy,slide)
            g.board(drawer,(.553*scale,.431*scale,D),tint(color,1+.13*sin(i*7+j*3)))
            front=mad(drawer,Z,D*.526)
            g.board(front,(.292*scale,.176*scale,.038*scale),COPPER,BRASS)
            g.board(add(front,(0,.025*scale,.026*scale)),(.208*scale,.073*scale,.025*scale),BONE,SILK)
            g.hoop(add(front,(0,-.091*scale,.068*scale)),.056*scale,.012*scale,GOLD,BRASS,Z,8,4,stretch=1.12)
            if hero:
                for s in (-1,1):
                    g.pod(add(front,(s*.18*scale,.11*scale,0)),.021*scale,GOLD,BRASS,5,3)
                if j*nx+i==open_i:
                    for n in range(9):
                        pos=add(drawer,((n%3-1)*.117*scale,.242*scale,(.248+.06*sin(n))*scale))
                        g.pod(pos,(.101*scale,.062*scale,.042*scale),'b68a43',FIBRE,7,3)
            g=owner

def basket(g,p,r=.41):
    g.lathe(p,[(r*x,r*y) for x,y in ((.75,0),(.86,.1),(1,.74),(.94,.76),(.86,.11),(.22,.08))],'98612e',FIBRE,16)
    for i in range(7):
        g.hoop(mad(p,Y,(.11+i*.108)*r),(.85+i*.026)*r,r*.037,ROPE if i%2 else 'ab7642',FIBRE,Y,16,4)
    for j in range(14):
        g.tube([polar(p,.85*r,0,j*tau/14),polar(p,1.021*r,.73*r,j*tau/14)],.027*r,'cda462',FIBRE,4,False)
    g.hoop(mad(p,Y,.7*r),r,r*.056,ROPE,FIBRE,Z,16,5,pi,pi,1.03)

def kettle(g,p,r=.44):
    g.lathe(p,[(r*x,r*h) for x,h in [(0,0),(.68,0),(.98,.42),(1,.68),(.81,1),(.57,1.13),(.6,1.19),(.44,1.24),(.04,1.22)]],'455a5a',BRASS,20)
    for h,rad in ((.34,.933),(.47,.994),(1.16,.6)):g.hoop(mad(p,Y,h*r),r*rad,r*.035,GOLD,BRASS,Y,18,5)
    g.lathe(p,[(x*r,h*r) for x,h in ((.56,1.24),(.395,1.37),(.17,1.39),(.113,1.44),(.163,1.61),(.05,1.66))],'a16836',BRASS,13)
    g.branch([add(p,(x*r,y*r,0)) for x,y in ((.7,.46),(1.13,.68),(1.32,1.05),(1.53,1.21))],[.29*r,.22*r,.137*r,.161*r],COPPER,BRASS,10,4)
    g.hoop(mad(p,Y,.75*r),r*1.04,r*.061,LAC,WOOD,Z,24,7,pi,pi,1.47)
    g.hoop(mad(p,Y,.75*r),r*1.04,r*.09,ROPE,FIBRE,Z,12,7,pi*1.36,pi*.28,1.47)

def stove(g,p):
    g.lathe(p,[(.67,0),(.69,.093),(.6,.21),(.546,.81),(.62,.86),(.64,.91),(.58,.958),(.42,.91),(.34,.74)],
        ['665146','745646','a55938','bd6b43','8c5139','8c5139','c48c56','542a23','2f2925'],STONE,16,.038)
    for h,r in ((.164,.645),(.814,.573),(.897,.631)):g.hoop(mad(p,Y,h),r,.027,'c7955c',BRASS,Y,16,6)
    g.pod(add(p,(0,.381,.55)),(.312,.235,.074),'382827',STONE,14,5)
    for j in range(6):
        q=add(p,((j-2.5)*.074,.317,.625))
        g.tube([q,add(q,(.027,.149+.071*cos(j),0)),add(q,(-.038,.185+.063*cos(j),0))],[.06,.039,.006],'ff7f2f' if j%2 else 'ffb838',GLOW,6,False)
    for sign in (-1,1):
        g.tube([add(p,(.33*sign,.266,.49)),add(p,(.47*sign,.116,.79))],.071,'713c25',BARK,6)
    kettle(g,mad(p,Y,.92),.448)

def scroll(g,p,width=.55,h=.62,rot=0.):
    for a in (0,h):
        g.beam(add(p,(-width*.58,a,0)),add(p,(width*.58,a,0)),.051,.051,LAC,WOOD,.5)
    for i in range(2):
        lo=-width*.51+i*width*.51
        g.face([add(p,(lo,0,.006)),add(p,(lo+width*.51,0,.006)),add(p,(lo+width*.51,h,.006)),add(p,(lo,h,.006))],BONE,SILK)
    for j in range(3):
        q=add(p,((j-1)*width*.24,h*.84,.01))
        for k in range(4-j%2):
            g.board(add(q,(.012*sin(j+k),-h*.121*k,0)),(width*(.095+.029*sin(k*3)),.018,.006),INK,SILK)
    g.board(add(p,(-width*.21,h*.14,.012)),(width*.161,h*.128,.006),'b7452b',SILK)

def handcraft(d):
    # 根颈锁在原点，提起时湿土与散须一起离开。麻箍留有分株的小结。
    soil=Mesh()
    soil.lathe(O,[(.008,-.239),(.064,-.211),(.117,-.147),(.148,-.061),(.132,-.014),(.057,.006),(.002,.0)],
               ['44332a','5f402e','714d35','71482c','765735','543d2a','775536'],EARTH,16,.13,.7,.9)
    for j in range(11):
        a=tau*j/11
        q=polar(O,.091,-.014,a)
        pts=[q,polar(O,.152,-.066,a+.17),polar(O,.124,-.143,a+.21),polar(O,.074,-.235,a+.02),
             polar(O,.069+.037*sin(j),-.261-.042*cos(j*4),a-.37)]
        soil.branch(pts,[.009,.008,.005,.004,.001],'e4b766' if j%3 else 'ad7d40',FIBRE,5,4)
        if j%2:
            soil.branch([pts[2],polar(O,.133,-.206,a+.62),polar(O,.145,-.225,a+.84)],[.003,.002,.0004],'e3bc86',FIBRE,4,3)
    soil.hoop((0,-.077,0),.147,.006,'c89a54',FIBRE,Y,20,5,stretch=.919)
    soil.pod((.011,-.076,.141),(.023,.012,.014),ROPE,FIBRE,8,4)
    d.save(soil,'root_ball')
    seed=Mesh()
    seed.lathe(O,[(.005,-.034),(.029,-.019),(.031,.0),(.023,.024),(.003,.046)],
               ['87502b','c78535','eab25d','ebd593','fff5bf'],FIBRE,10,.072,.34,.66)
    seed.branch([(0,-.025,.01),(-.013,0,.019),(-.008,.026,.013),(.003,.045,0)],
                [.003,.0028,.0021,.0011],'fff1be',FIBRE,4,3)
    d.save(seed,'grain')
    # 每一味在悬轮内沿占一叶。双层铜脉合抱乳色灯芯，回席后才出现。
    token=Mesh()
    for sign in (-1,1):
        token.branch([(0,0,0),(sign*.33,.33,0),(sign*.29,.69,0),(0,1.18,0)],
                     [.066,.048,.032,.022],GOLD,BRASS,7,5)
    token.branch([(0,.021,0),(.053,.51,.04),(0,1.07,0)],[.054,.034,.012],COPPER,BRASS,6,6)
    for j in range(3):
        for sign in (-1,1):
            token.beam((.022,.18+j*.235,.012),(sign*(.33-j*.035),.37+j*.2,0),.027,.031,GOLD,BRASS)
    token.pod((0,.482,.051),(.198,.371,.092),'ffb554',GLOW,11,5)
    d.save(token,'wheel_leaf')

def local_library(d):
    handcraft(d)
    g=Mesh();hanging_light(g,O)
    d.save(g,'reed_light')
    g=Mesh();hanging_light(g,O,teal=True)
    d.save(g,'moon_light')
    g=Mesh()
    g.lathe(O,[(.29,-.146),(.29,0),(.32,.09),(.247,.21),(.158,.31),(.111,.59),(.135,.82),(.132,.87)],'657774',STONE,8)
    g.tube([(0,.8,0),(0,1.87,0)],.092,ROSE,WOOD,7)
    for h in (.85,1.66,1.81):g.tube([(0,h,0),(0,h+.061,0)],.128,GOLD,BRASS,8)
    hanging_light(g,(0,1.87,0),1.22)
    d.save(g,'guide')
    g=Mesh()
    g.lathe(O,[(.29,-.146),(.32,.09),(.176,.31),(.125,.87),(.105,1.86),(.21,1.91)],['556761','657774','567069','834836','934420',GOLD],WOOD,6)
    g.lathe(O,[(.175,1.98),(.32,2.12),(.326,2.36),(.183,2.529)],['c58a40','ffbf57','ffcf79','ecad47'],GLOW,7)
    g.lathe(O,[(.18,2.51),(.402,2.627),(.079,2.74),(.014,2.953)],'905330',GLAZE,7)
    d.save(g,'guide_far')
    for i in range(3):
        g=Mesh();R=(.83,1.52,1.8)[i];H=(7.3,9.6,4.5)[i]
        profile=[(1,0),(.94,.21),(1.13,.32),(.99,.35),(.81,.65),(.89,.69),(.57,.72),(.44,.93),(.21,.98),(.025,1)]
        g.lathe(O,[(R*r,H*y) for r,y in profile],['344749','4b5c5b','556767','627670','556464','7d8775','70856a','657574','71877b','9faa80'],STONE,8+i,.31,i*2.41,squash=.81)
        d.save(g,f'tooth_{i}')
    for i in range(6):
        rng=random.Random(i*11+4)
        g=Mesh()
        if i<4:
            light=['c2ab5b','8cc088','5faba4','7fb06d'][i]
            shade=['677443','35654e','2c6863','407c61'][i]
            for j in range([11,9,7,8][i]):
                a=2.4*j+i;L=rng.uniform(.15,.61);H=rng.uniform(.24,.96)*[.75,1.15,.8,1][i]
                origin=polar(O,.22*rng.random(),-.04,a)
                pts=[origin,polar(origin,.21*L,.6*H,a),polar(origin,.66*L,H,a),polar(origin,L,.86*H,a)]
                W=[.033,.079,.126,.061][i]
                rows=[]
                for k,p in enumerate(pts):
                    normal=unit(add(Y,mul(radial(a),[-1,-.8,-.2,.3][k])))
                    rows.append([g.vert(mad(p,radial(a+pi/2),sg*width),normal,between(shade,light,k/3),((sg+1)*.5,k/3),LEAF,k/4)
                                 for sg,width in [(-1,W*[.18,1,.78,.04][k]),(1,W*[.18,1,.78,.04][k])]])
                g.grid(rows)
                if i==2 and j%3==0:g.pod(pts[-2],(.035,.089,.035),'ffc851',GLOW,5,3)
        else:
            g.pod((0,.023,0),(.61,.182,.41),'426358',STONE,8,4,irreg=.14)
            for j in range(5):
                p=polar(O,rng.uniform(.05,.38),.08,j*2.4)
                h=rng.uniform(.12,.5)
                g.tube([p,mad(p,Y,h)],[.049,.034],'b0ac83',FIBRE,5,False)
                g.lathe(mad(p,Y,h),[(.04,-.02),(.153,.01),(.14,.044),(.071,.094),(.002,.102)],['918667','cbc393','c9854c' if i==4 else '629b8f','b0592d' if i==4 else '489790','e4994f'],GLOW if i==5 else PETAL,7,.18,j)
        d.save(g,f'bank_{i}')
    g=Mesh()
    workbench(g,O)
    d.save(g,'working_table')
    g=Mesh();stove(g,O);d.save(g,'tea_fire')
    g=Mesh();dish_tea(g,O,.69);d.save(g,'tea_dish')
    g=Mesh();basket(g,O);d.save(g,'osier')
    for i in range(3):
        g=Mesh();urn(g,O,1.,['54877d','7ab3a5','bc8252'][i],i)
        d.save(g,'urn_'+str(i))
    g=Mesh();cupboard(g,O,4,4,1.0,ROSE,5,True)
    d.save(g,'drawers')
    g=Mesh()
    for sign in (-1,1):
        g.beam((sign*1.206,0,0),(sign*1.206,2.05,0),.131,.77,LAC)
    for h in (.079,2.05):g.board((0,h,0),(2.7,.16,.96),LAC)
    for i in range(4):
        for j in range(4):
            dx=(i-1.5)*.58;dy=.37+.46*j
            z=.35 if j==1 and i==1 else .016
            g.board((dx,dy,z),(.553,.431,.77),tint(ROSE,1+.13*sin(i*7+j*3)))
            g.face([(dx-.135,dy-.077,z+.396),(dx+.135,dy-.077,z+.396),(dx+.135,dy+.077,z+.396),(dx-.135,dy+.077,z+.396)],GOLD,BRASS)
    d.save(g,'drawers_far')
    g=Mesh();drawer=Mesh()
    cupboard(g,O,4,4,1.0,ROSE,5,True,drawer)
    d.save(g,'working_cabinet');d.save(drawer,'seed_drawer')
    # 可拆的药畦编篱套件。三种外观共用同一畦边和尺寸。
    for variant in (1,2):
        g=Mesh()
        for j in range(4):
            theta=j*pi/2.
            def P(x,y,z):return yaw((x,y,z),theta)
            if variant==1:
                for k in range(13):
                    x=(k-6)*.158
                    g.tube([P(x,.167,1.221),P(x,.501+.028*cos(k*3.7),1.223)],[.023,.018],ROPE,FIBRE,5)
                for k in range(3):
                    g.tube([P(i*.079,.215+k*.109,1.223+.023*cos(i*pi*.5+pi*k)) for i in range(-13,14)],.018,'d2aa65',FIBRE,4,False)
            else:
                for k in (-1,1):
                    g.hoop(P(k*.668,.341,1.233),.128,.021,'68ac91',GLAZE,yaw(Z,theta),10,5)
                    g.pod(P(k*.668,.341,1.253),.052,GLOW_WARM,GLOW,7,4)
                g.tube([P(-1.016,.43,1.196),P(1.016,.43,1.196)],.038,'488574',GLAZE,7)
        d.save(g,'border_'+str(variant))
    for key,c,m in [('leaf_chip','a2d672',LEAF),('pollen','ffc668',GLOW),('drop','7cc1cb',GLAZE),('clod','a36e42',EARTH)]:
        chip=Mesh()
        if m==LEAF:
            shell=[]
            for j in range(7):
                t=j/6;row=[]
                for f in (-1,0,1):
                    pos=(t-.5,.12*sin(t*pi)+abs(f)*.047*sin(t*pi),(.01+sin(t*pi)*.235)*f)
                    row.append(chip.vert(pos,Y,between(c,'d7e683',t),(.5+.5*f,t),LEAF))
                shell.append(row)
            chip.grid(shell)
        else:chip.lathe(O,[(.061,-.34),(.241,-.224),(.273,-.085),(.204,.118),(.04,.417)],c,m,7,.24 if m==EARTH else .03)
        d.save(chip,key)
    # 立体茶汽带，边缘和顶部透明度由材质控制，不依赖整图贴片
    steam=Mesh()
    for j in range(4):
        line=[]
        a=j*pi/4.
        for k in range(15):
            t=k/14; row=[]
            center=polar(O,.038+.082*t,1.32*t,a+j+sin(t*pi))
            for s in (-1,0,1):
                q=mad(center,radial(a),s*(.074+.135*t))
                row.append(steam.vert(q,radial(a+pi/2),'f7e9b5',((s+1)*.5,t),SILK,j*.25))
            line.append(row)
        steam.grid(line)
    d.save(steam,'tea_mist')
    # 独立旅途的收束门与末端拱同形。由宿主显式接管后连同挡体移除
    g=Mesh()
    g.face([(x,h,0) for x,h in reversed(PROFILE)],'425e61',SLATE)
    for sign in (-1,1):
        for j in range(10):
            h=7.12 if j==9 else (8.76 if j>=6 else 9.2)
            x=sign*(.306+j*.594)
            g.tube([(x,0,.084),(x,h,.084)],.164,tint('744b35',.85+.2*sin(j)),WOOD,8)
        for y in (1.31,5.32,6.96):
            g.board((sign*2.964,y,.293),(5.82,.268,.25),LAC)
            g.board((sign*2.964,y+.044,.426),(5.68,.042,.034),GOLD,BRASS)
        hanging_light(g,(sign*3.76,2.49,.76),2.13)
        g.tube([(sign*3.76,4.36,.76),(sign*3.76,5.32,.76)],.048,ROPE,FIBRE,6)
    for r in (1.47,1.68,1.81):g.hoop((0,3.52,.461),r,.055,GOLD,BRASS,Z,36,6)
    for j in range(12):
        a=j*pi/6
        g.pod((1.28*cos(a),3.52+1.28*sin(a),.464),(.113,.113,.064),GLOW_WARM,GLOW,8,4)
    g.tube([(0,2.63,.614),(0,4.41,.615)],.081,GOLD,BRASS,8)
    for sg in (-1,1):g.branch([(0,2.78,.616),(sg*.78,3.34,.616),(sg*.8,3.88,.616),(0,4.38,.616)],.087,'e9bf69',BRASS,7,4)
    d.save(g,'terminus')
