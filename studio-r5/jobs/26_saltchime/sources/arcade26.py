"""七间有不同进深、檐线、门扇和工位的盐户。访客从正门或侧廊穿行。"""
from stone26 import *
from pottery26 import crock,leaf,basket
from delta26 import crystal,bloom

def lantern(o,p,s=1.,color='ffc16a'):
    def pos(x,y,z): return tr(p,x*s,y*s,z*s)
    profile=[(-.36,.128),(-.298,.219),(-.126,.301),(.082,.31),(.27,.228),(.345,.128)]
    o.lathe(LIGHT,p,[(s*y,s*r) for y,r in profile],color,12)
    for y in [-.405,.345]:
        o.lathe(BRASS,pos(0,y,0),[(0,.159*s),(.055*s,.157*s),(.06*s,0)],'a65434',12)
    for i in range(6):
        a=TAU*i/6
        o.tube(WOOD,[pos(r*cos(a),y,r*sin(a)) for y,r in profile],.008*s,'ad552e',4)
    for y,r in [(-.27,.237),(.21,.263)]:
        o.ring(BRASS,pos(0,y,0),r*s,.011*s,'e88f40',12,4)
    o.tube(LACE,[pos(0,.396,0),pos(0,.688,0)],.013*s,'d0a05e',4)
    o.bead(BRASS,pos(0,-.433,0),.053*s,'d79d4e',8,4)
    o.lathe(RIBBON,pos(0,-.746,0),[(0,.061*s),(.19*s,.032*s),(.268*s,.02*s)],'c93d28',9)
    o.light(p,1.24*s,4.6*s)

def gong(o,p,r=.5):
    # 铃壳断面由厚向薄，内腔留空。三片云纹压在肩上。
    def v(x,y,z): return tr(p,r*x,r*y,r*z)
    o.lathe(BRASS,p,[(r*h,r*x) for h,x in [(-1.23,.886),(-1.18,1.),(-1.09,.977),(-.93,.825),(-.34,.77),(.12,.695),(.34,.48),(.36,.25),(.42,0)]],'b3804a',24,flutes=6,groove=.035)
    for h,x,w in [(-1.17,1.,.035),(-.933,.85,.032),(-.51,.801,.024),(.093,.711,.034)]:
        o.ring(BRASS,v(0,h,0),x*r,w*r,'e9b765',24,5)
    for i in range(8):
        a=i*TAU/8
        o.bead(GLAZE,v(.748*cos(a),-.213,.748*sin(a)),(.084*r,.132*r,.084*r),'659a8c',7,4)
    o.tube(BRASS,[v(.233*cos(t),.34+.349*sin(t),0) for t in [pi*i/12 for i in range(13)]],.061*r,'c9a356',7)
    o.tube(WOOD,[v(0,-.87,0),v(0,-1.474,0)],.074*r,'5d3831',6)
    o.bead(BRASS,v(0,-1.47,0),.2*r,'d7a155',10,6)
    o.tube(LACE,[v(0,-1.59,0),v(.02,-2.08,.043)],.032*r,'aa492c',5)
    rows=[]
    for i in range(8):
        y=i/7
        rows.append([v(x+.13*sin(4*y),-2.064-y*1.24,.048+.3*y) for x in [-.169,.169]])
    o.net(RIBBON,rows,'dc6032')

def table(o,p,w=2.,d=.88,h=.835,tone='ad6843'):
    for dx in [-1,1]:
        for dz in [-1,1]:
            q=tr(p,dx*(w/2-.108),0,dz*(d/2-.108))
            o.column(q,.071,h-.07,'723e31',n=8)
            o.ring(BRASS,tr(q,0,.084),.076,.013,'ba764c',8,4)
        o.board(WOOD,tr(p,dx*(w/2-.107),.228),(.088,.074,d-.092),'773b27')
    o.board(WOOD,tr(p,0,h-.112),(w,.112,d),tone,rim=.022,solid=True)
    for j in range(2):
        o.board(INK,tr(p,0,h-.002,(-1+2*j)*d/6.),(w-.07,.003,.007),'63382f',rim=.001)
    for side in [-1,1]:
        o.board(WOOD,tr(p,0,h-.19,side*(d/2-.113)),(w-.15,.082,.08),'784032')

def drape(o,left,width,drop,tone,fringe=True):
    rows=[]
    m=13
    for i in range(8):
        t=i/7
        rows.append([tr(left,width*j/(m-1),-t*drop*(.93+.065*sin(pi*j/(m-1)))-.04*sin(j*1.3)*t,.09*sin(j*1.55)+.037*t*t) for j in range(m)])
    o.net(RIBBON,rows,lambda j,i: tint('f8cc80' if j==6 else tone,.83+.17*cos(i*1.58)))
    if fringe:
        for j in range(0,m,3):
            p=rows[-1][j]
            o.tube(LACE,[p,tr(p,0,-.175,.013)],[.014,.028],'d9a55e',4)

def roof(o,w,d,h,kind,skin):
    # 檐线中低边高。瓦片共面铺设，收边用陶筒和交叉斗拱。
    ridge=h+[1.8,1.24,2.4,.99,1.92,2.25,1.51][kind]
    width=w+1.04
    depth=d+1.17
    def tile(x,t,side):
        x1=x*width*(.81+.19*t)
        y=h+(ridge-h)*(1-t)**1.55+.61*abs(x)**4*(.23+.77*t)
        return (x1,y,side*depth*t)
    for side in [-1,1]:
        if kind in [1,3]:
            # 菜架与摊子以条纹张篷覆顶。
            for i in range(9):
                rows=[]
                for j in range(8):
                    row=[]
                    for k in range(5):
                        x=-1+(i+k*.25)*2/9
                        row.append(tr(tile(x,j/7,side),0,-.093*sin(pi*k*.25)*sin(pi*j/7)))
                    rows.append(row)
                o.net(CLOTH,rows,skin if i%2==0 else 'edc591',up=True,collision=2)
                if side==1:
                    row=rows[-1]
                    o.net(CLOTH,[row,[tr(p,0,-.274-.148*sin(pi*k*.25),.035) for k,p in enumerate(row)]],skin if i%2==0 else 'efc88a')
        else:
            o.net(GLAZE,[[tile(i/14-1,j/10,side) for i in range(29)] for j in range(11)],lambda j,i:tint(skin,.85+.07*sin(4.7*i)+.13*j/10),up=True,collision=2)
            for i in range(23):
                line=[tile(i/11-1,j/7,side) for j in range(8)]
                o.tube(GLAZE,line,.079,tint(skin,1.28+.07*sin(i*2.37)),5)
                o.bead(GLAZE,tr(line[-1],0,-.064,side*.01),(.093,.108,.079),'60828a',6,3)
            for j in range(2,10,2):
                o.tube(GLAZE,[tr(tile(i/12-1,j/10,side),0,.024) for i in range(25)],.037,tint(skin,1.1),4)
        for dy,c,rad in [(-.146,'753932',.137),(-.018,'eba657',.048)]:
            o.tube(WOOD,[tr(tile(i/14-1,1.,side),0,dy) for i in range(29)],rad,c,7)
        for dx in [-1,1]:
            o.tube(WOOD,[tr(tile(dx,j/8,side),0,-.05) for j in range(9)],.119,'9b4b31',7)
            o.tube(BRASS,[tr(tile(dx,j/8,side),0,.079) for j in range(9)],.041,'d89345',5)
        for x in [-.7,0,.7]:
            o.tube(WOOD,[tr(tile(x,j/8,side),0,-.149) for j in range(9)],.126,'78422f',7)
    o.tube(WOOD,[tr(tile(i/10-1,0,1),0,.071) for i in range(21)],.154,'864331',8)
    for dx in [-1,1]:
        p=tile(dx,0,1)
        o.tube(BRASS,[p,tr(p,dx*.26,.084),tr(p,dx*.51,.33),tr(p,dx*.48,.56),tr(p,dx*.29,.62)], [.193,.134,.113,.073,.028],'d89445',8)
        if kind in [2,4,5]:
            gong(o,tr(tile(dx,1,1),0,-.367),.281)

def frame(o,w,d,h,kind,color):
    for side in [-1,1]:
        for sign in [-1,1]:
            foot=(w*side,0,d*sign)
            o.column(foot,.205,h+.24,'8b4230' if kind!=6 else '65413c')
            o.lathe(SLATE,foot,[(0,.323),(.139,.326),(.207,.249),(.31,.228),(.33,.21)],'526375',8)
            for height in [.354,h-.675,h-.57,h-.29]:
                o.ring(BRASS,tr(foot,0,height),.205,.033,'d69850',9,5)
            for height,k in [(h-.467,.61),(h-.276,.87),(h-.094,1.18)]:
                o.board(WOOD,tr(foot,0,height),(k,.168,.425),'a7462c')
                o.board(WOOD,tr(foot,0,height+.078),(.33,.136,k*.88),'cf733e')
            for axis in [(-side,0,0),(0,0,-sign)]:
                o.tube(WOOD,[tr(foot,0,h-1.04),add(tr(foot,0,h-.71),mul(axis,.41)),add(tr(foot,0,h-.32),mul(axis,1.07))],.113,'a05336',6)
        o.board(WOOD,(0,h-.28,d*side),(2*w+.6,.263,.282),'883728',rim=.042)
        o.board(WOOD,(0,h-.199,d*side+.142),(2*w+.45,.049,.04),'f0b570')
        o.board(WOOD,(w*side,h-.198,0),(.273,.238,2*d+.61),'804331')
    if kind not in [1,3]:
        # 背壁半透窗棂与下部挡风板，两侧始终有至少 3.4 米净通道。
        for side in [-1,1]:
            cx=side*(w*.52)
            o.board(WOOD,(cx,0,-d),(w*.96,1.265,.169),'81533e',solid=True)
            for y in [.121,1.192,h-.653]:
                o.board(WOOD,(cx,y,-d+.01),(w,.117,.251),'b55735')
            for k in range(8):
                x=cx+(k-3.5)*w/8.
                o.board(WOOD,(x,1.28,-d),(.054,h-1.86,.08),'ac5439')
                if kind in [0,2,4]:
                    o.board(CLOTH,(x,1.36,-d-.065),(.436,h-2.07,.012),'bc8c65',rim=.002)
            for j in [-1,1]:
                o.board(WOOD,(cx,2.03+j*.252,-d+.076),(w*.93,.055,.059),'ac643d')
            o.board(WOOD,(side*w,0,-d+1.09),(.145,1.15,2.11),'784435',solid=True)
        o.column((0,0,-d),.113,h,'7a4032')
    for x in [-1,1]:
        lantern(o,(x*(w-.626),h-1.021,d+.485),.961,'ffc367' if kind%2 else 'ffa650')
        mount=x*(w-.626)
        o.tube(WOOD,[(mount,h-.197,d-.063),(mount,h-.19,d+.563)],.058,'99432c',7)
        o.tube(BRASS,[(mount,h-.163,d+.485),(mount,h-.396,d+.485)],.024,'e2a751',6)
        o.ring(BRASS,(mount,h-.329,d+.485),.068,.015,'ca9047',9,5)
        if kind!=3:
            drape(o,(x*w-(1.83 if x>0 else 0),h-.327,d+.229),1.83,1.017 if kind!=5 else 1.52,color)
    o.board(WOOD,(0,h-.671,d+.185),(2.48,.599,.137),'5a3632',solid=True)
    for y in [h-.679,h-.122]:
        o.board(BRASS,(0,y,d+.256),(2.49,.039,.032),'cc9652',rim=.009)
    for x in [-1.127,1.127]:
        o.bead(BRASS,(x,h-.373,d+.263),(.054,.058,.029),'dcad61',7,4)
    roof(o,w,d,h,kind,['354d63','378681','425468','ba4c2f','385967','334965','55577b'][kind])

def room(art,i,name,p,rot,w,d,h,kind,tone):
    o=art.make('26_house%d'%i)
    art.place(o,p,rot,end=285)
    frame(o,w,d,h,i,tone)
    def at(x=0,y=0,z=0): return world(p,(x,y,z),rot)
    def place(key,x,y,z,ang=0,s=1.,end=86,tag='',trim=0):
        art.place(key,at(x,y,z),ang+rot,s,end,tag,trim)
    def site(k,x,z,label,r=2.82):
        art.layout['sites'].append({'kind':k,'p':at(x,0,z),'i':0,'name':label,'reach':r})
    art.layout['rooms'].append({'p':p,'rot':rot,'name':name,'kind':kind,'width':w*2,'depth':d*2,'placard':at(0,h-.375,d+.292),'approach':[at(0,0,d+2.4),at(0,0,d),at(0,0,1.27)]})
    if i==0:
        place('26_hearth',0,0,-.656)
        place('26_salt_pan',0,0,-.656,tag='built')
        place('26_pan_salt',0,0,-.656,tag='done')
        place('26_pan_liquid',0,0,-.656,tag='soup')
        place('26_simmer',0,.862,-.656,tag='steam')
        for k in range(2): place('26_fire%d'%k,0,0,-.656,tag='fire%d'%k)
        # 烟罩、引烟管、三股吊链和靠墙搁下的长柄。
        o.lathe(BRASS,(0,0,-.656),[(2.61,1.21),(2.697,1.24),(3.24,.51),(3.48,.36),(6.431,.37),(6.57,.476),(6.64,.44),(6.635,.327),(6.305,.306)],'744445',14)
        for y,r in [(2.659,1.24),(3.289,.481),(6.427,.389),(6.552,.461)]:
            o.ring(BRASS,(0,y,-.656),r,.039,'c08047',14,5)
        for j in [-1,1]:
            o.tube(BRASS,[(1.2*j,2.65,-.65),(1.52*j,h-.3,-.65)],.022,'e4b566',5)
        table(o,(-2.765,0,-1.773),2.362,.998)
        place('26_jar1',-3.214,.835,-1.712,s=.733)
        place('26_pail',-2.15,.835,-1.722,s=.746)
        for j in range(7):
            o.tube(WOOD,[(2.13+j%3*.27,.115+j//3*.186,-2.3),(2.141+j%3*.283,.162+j//3*.183,-.58+j%2*.17)],.11,'874631',7)
        o.tube(WOOD,[(2.7,.09,-2.56),(2.3,2.84,-3.03)],.042,'ba7542',8)
        o.lathe(BRASS,(2.7,0,-2.56),[(.02,.243),(.095,.261),(.169,.169)],'b87844',9)
        site('stove',0,.517,'听火煎台',3.17)
    elif i==1:
        for k,side in enumerate([-1,1]):
            x=side*1.63
            table(o,(x,0,-.719),2.841,1.37,.792)
            place('26_basket%d'%k,x-.49,.792,-.643,s=1.04)
            place('26_basket%d'%k,x+.63,.792,-.857,ang=.64,s=.89)
            place('26_basket%d'%k,x*1.74,0,-1.92,s=.972)
            o.block((x*1.74,0,-1.92),.555,.63,14)
            for j in range(4):
                a=(x-.81+j*.46,h-.42,-1.752)
                o.tube(LACE,[a,tr(a,0,-1.26-.27*sin(j))],.011,'d9ab71',4)
                for num in range(4):
                    pos=tr(a,.079*sin(j+num),-.642-num*.18-.21*sin(j),.076*cos(j+num))
                    o.bead(FRUIT,pos,(.091,.146,.096),'d07733' if k else '789c59',7,4)
                    leaf(o,tr(pos,0,.114),(.141,-.091,.039),.042)
        site('pick',0,.342,'盐地菜架',3.52)
    elif i==2:
        for j in range(6):
            x=-3.27+1.27*j
            place('26_jar%d'%(j%4),x,0,-d+.659,j*.36,s=.92+.16*(j%2))
            o.block((x,0,-d+.659),.46*(.92+.16*(j%2)),1.02*(.92+.16*(j%2)),14)
        table(o,(0,0,-.63),3.83,1.223,.806)
        place('26_jar0',-1.08,.806,-.74,s=.658)
        place('26_jar3',1.11,.806,-.52,s=.702)
        crock(o,(0,.806,-.69),.633,'479693',True)
        o.tube(WOOD,[(.01,1.27,-.697),(.327,1.849,-.61)],.024,'da9551',7)
        for j in [-1,1]:
            place('26_jar2',j*2.89,0,-.56,s=1.31)
            o.block((j*2.89,0,-.56),.605,1.335,16)
        site('pickle',0,.414,'封雪瓮',3.)
        place('26_simmer',0,1.384,-.692,s=.374,tag='steep')
    elif i==3:
        table(o,(0,0,-.671),5.542,1.345,.793)
        o.net(CLOTH,[[(-1.74,y,z),(1.74,y,z)] for y,z in [(.794,-1.18),(.798,-.016),(.753,.031),(.457,.048),(.437,.054),(.399,.059)]],lambda j,k:'f0c275' if j==4 else 'b64531')
        for side in [-1,1]:
            place('26_jar%d'%(1 if side==1 else 0),side*2.196,.793,-.739,s=.68)
            for k in range(2):
                o.tube(WOOD,[(side*.751+k*.032,.814,-.931),(side*.751+k*.032,.815,-.388)],[.011,.006],'efbd76',6)
        o.lathe(GLAZE,(0,.794,-.697),[(0,.129),(.038,.156),(.129,.204),(.168,.236),(.18,.214),(.061,.126),(.058,0)],'efd8a6',16)
        for k in range(4):
            place('26_dish%d'%k,(k-1.5)*.801,.797,-.318,s=.971,tag='plate%d'%k)
        gong(o,(2.735,2.571,.688),.344)
        site('serve',0,.35,'分一碗 · 路口摊',3.34)
    elif i==4:
        table(o,(0,0,-.746),3.67,1.21,.738)
        for dx in [-1,1]:
            table(o,(dx*2.777,0,-.796),1.13,1.18,.432)
            o.bead(CLOTH,(dx*2.777,.452,-.796),(.49,.083,.481),'af5038',12,5)
            place('26_jar3',dx*1.274,.738,-.963,s=.428)
        o.lathe(GLAZE,(0,.738,-.768),[(0,.166),(.09,.242),(.24,.218),(.317,.115),(.342,.142),(.369,0)],'427680',16)
        o.tube(GLAZE,[(.17,.893,-.767),(.284,.953,-.767),(.417,1.072,-.767)],[.085,.06,.041],'54958a',8)
        lantern(o,(-2.1,2.318,-1.985),.79)
        site('rest',0,.237,'煮一碗茶 · 换灯',3.18)
    elif i==5:
        gong(o,(0,3.216,-1.52),.924)
        for side in [-1,1]:
            o.column((side*1.57,0,-1.52),.161,3.62,'78372d')
            for height in [.263,2.824,3.37]:
                o.ring(BRASS,(side*1.57,height,-1.52),.174,.038,'c58d4c',10,5)
        o.board(WOOD,(0,3.74,-1.52),(4.28,.311,.321),'a95739')
        site('chime',0,.137,'借一声回音',3.31)
    else:
        table(o,(0,0,-.771),4.2,1.234,.804)
        o.board(CLOTH,(0,.804,-.77),(2.382,.012,.821),'efd8a2',rim=.004)
        for j in [-1,1]:
            o.tube(WOOD,[(j*1.192,.842,-1.284),(j*1.192,.842,-.267)],.048,'904b31',7)
        for k in range(3):
            pts=[(-1.+.192*n,.822,-.762+.25*sin(n*.67+k*1.13)) for n in range(11)]
            o.tube(INK,pts,.008,['604542','a24336','355473'][k],4)
        site('map',0,.37,'摊开盐路图',3.17)

def build(art):
    room(art,0,'听火亭',(11,0,-15),0,4.14,3.21,3.856,'stove','bb4530')
    room(art,1,'朝露棚',(23.5,0,-14),-.061,4.19,3.04,3.476,'pick','338672')
    room(art,2,'封雪坊',(37.6,0,-17.44),-.186,4.63,3.32,3.971,'pickle','c06c33')
    room(art,3,'路口摊',(-7.8,0,12.8),pi,3.74,2.74,3.464,'serve','bc4831')
    room(art,4,'候潮茶寮',(17.64,0,19.8),pi+.26,4.39,3.49,3.857,'rest','327d77')
    room(art,5,'问钟楼',(15.48,0,-43.26),-.13,4.18,3.2,4.714,'chime','c07835')
    room(art,6,'舟师簿房',(-29.4,0,20.),pi-.18,4.22,3.1,3.671,'map','3c7376')
