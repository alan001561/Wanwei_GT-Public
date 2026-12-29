"""河段的生活设施和可拆近景。归程石、引卤槽、架空盐线、潮轮、风井与留火灶。"""
from stone26 import *
from delta26 import bedrock,bloom,crystal
from pottery26 import leaf,crock,fruit
from arcade26 import lantern,gong,drape,table
from memory26 import along,wheel,skiff
from lanes26 import bearing

def return_stone(art):
    o=art.make('26_landing')
    # 保留正中 3 米以上的穿行线，折返时两侧石牙与盐灯成对出现。
    for side in [-1,1]:
        p=(side*2.41,0,0)
        o.lathe(SLATE,p,[(0,.541),(.102,.617),(.237,.58),(.282,.501),(.336,.433),(.537,.426),(.639,.352),
            (.808,.317),(1.031,.386),(1.17,.414),(1.19,.331),(1.22,0)],'668298',8,pi/8)
        o.block(p,.584,1.24)
        for h,m in [(.243,.57),(.46,.431),(1.126,.419)]:
            o.ring(BRASS,tr(p,0,h),m,.017,'cc9658',12,4)
        o.column(tr(p,0,1.216),.125,1.831,'8c422c',n=9,solid=False)
        o.block(tr(p,0,1.22),.125,1.832)
        o.tube(WOOD,[tr(p,-side*.176,2.882),tr(p,side*.366,2.887),tr(p,side*1.133,3.126)],.089,'995438',8)
        o.tube(BRASS,[tr(p,0,2.436),tr(p,side*.28,2.71),tr(p,side*.61,2.958)],.036,'d89649',5)
        lantern(o,tr(p,.914*side,2.25),1.19)
        drape(o,tr(p,.227*side-(.658 if side<0 else 0),2.844,-.075),.675,1.27,'9f382a')
        bloom(o,tr(p,.429*side,.041,-.338),.361,241+side,5)
        for a in [-1,1]:
            # 归字纹为两次折返的铜丝嵌线。
            pts=[tr(p,.174*u,.704+.16*v,.419*a) for u,v in [(-1,1),(1,1),(1,-1),(-1,-1),(-1,.32),(.31,.32),(.31,-.36),(-.21,-.36)]]
            o.tube(BRASS,pts,.018,'f1c479',5)
    for i in range(4):
        o.ring(BRASS,(0,.008,0),1.117+.121*i,.014,'c28e51',42,4,1.,i*.081,TAU-.153*i)
    for k in range(8):
        a=k*pi/4
        pts=[rotate((x,.009,z),a) for x,z in [(-.117,.62),(0,.951),(.117,.62),(0,.252)]]
        o.face(PEARL,pts,'d4dfce',up=True)
    art.place(o,(0,0,7.5),end=166)
    # 从盐渡另一面进来也读得到字。
    art.layout['signs']=[['归程石',[2.41,1.619,7.308],pi,.182],['归程石',[-2.41,1.619,7.692],0,.182]]
    for x,z in [(2.41,-.143),(-2.41,.143)]:
        o.board(WOOD,(x,1.399,z),(.91,.421,.071),'653933',rim=.026)
        for y in [1.411,1.765]:
            o.board(BRASS,(x,y,z),(.89,.026,.086),'d99645',rim=.006)

def gathering(art):
    # 从盐泉到听火亭、候潮茶寮的卵石嵌道，均以同一块台地为承托面。
    o=art.make('26_mosaic')
    paths=[
        [(-6.2,0,2.1),(1.49,0,1.61),(5.31,0,-2.941),(11.,0,-8.26),(11.,0,-12.69)],
        [(10.1,0,-6.733),(16.8,0,-5.61),(23.1,0,-6.43),(29.1,0,-6.71),(35.83,0,-10.31),(37.1,0,-14.69)],
        [(5.,0,2.1),(11.,0,4.8),(17.1,0,9.28),(16.7,0,14.01)],
        [(-7.83,0,3.7),(-8.23,0,7.51),(-7.8,0,10.9)],
        [(5.29,0,-16.2),(6.79,0,-27.01),(11.4,0,-33.58),(14.89,0,-39.25)]]
    r=rnd(78531)
    for controls in paths:
        pts=curve(controls,.84,3)
        for j,p in enumerate(pts[:-1]):
            d=bearing(pts,j)
            side=cross(UP,d)
            dist=length(sub(pts[j+1],p))
            for k in range(-2,3):
                if r.random()<(.34 if abs(k)==2 else .08): continue
                c=add(tr(p,0,.01+.003*(k%2)),add(mul(side,.612*k),mul(d,.25*dist*(k%2))))
                x=.26+r.uniform(-.026,.03)
                z=.423*dist
                pts0=[(-x,-.72*z),(-.64*x,-z),(.69*x,-z),(x,-.47*z),(x,.7*z),(.62*x,z),(-.49*x,z),(-x,.54*z)]
                edge=[add(c,add(mul(side,u+r.uniform(-.023,.023)),mul(d,v))) for u,v in pts0]
                o.face(FROST,edge,tint(['81979f','899da4','a5b3b1','9aa9a9','a4b4b4'][k+2],r.uniform(.944,1.078)),up=True)
                o.net(SLATE,[edge,[tr(v,0,-.018) for v in edge]],'668191',True)
    art.place(o,end=144,trim=1)
    # 竹排与低矮盐阶引水，旧池与新池的卤槽在各方台地转折处交会。
    o=art.make('26_leat')
    for a,b in [((-37.,0,-5.1),(-1.,0,-5.1)),((-37.,0,-17.),(-1.,0,-17.)),((-37.,0,-29.),(-1.,0,-29.)),
                ((-37.,0,-41.),(-1.,0,-41.)),((-37.,0,-41.),(-37.,0,-5.1)),((-1.,0,-41.),(-1.,0,-5.1))]:
        d=unit(sub(b,a))
        right=cross(UP,d)
        length_m=length(sub(b,a))
        row=[(q,h) for q,h in [(-.179,.01),(-.148,.043),(-.107,.041),(-.093,.012),(.093,.012),(.106,.041),(.147,.043),(.18,.01)]]
        rails=[[add(tr(p,0,h),mul(right,q)) for q,h in row] for p in [a,b]]
        o.net(SLATE,rails,lambda i,j:['778f91','b1c6bf','acb9ae','466b78','3b6879','9fb8b6','d0cdc0','7f9293'][j],up=True)
        o.net(WELL,[[add(tr(p,0,.023),mul(right,t)) for t in [-.096,.096]] for p in [a,b]],'5998a2',up=True)
        for j in range(ceil(length_m/3)):
            p=add(a,mul(d,1.718+3*j))
            for s in [-1,1]:
                t=add(tr(p,0,.046),mul(right,s*.14))
                o.tube(BRASS,[add(t,mul(right,-.045)),add(t,mul(right,.045))],.015,'b98148',4)
    art.place(o,end=131)
    # 架空的盐线贯穿三家，布幡的最低点高于门楣。
    line=art.make('26_ridge_cords')
    for a,b,shade in [((6.8,3.874,-11.76),(19.1,3.64,-11.1),'c6472c'),((19.1,3.64,-11.1),(33.48,4.13,-14.73),'47917e')]:
        points=[tr(lerp(a,b,j/20),0,-.5*sin(pi*j/20),.16*sin(pi*j/20)) for j in range(21)]
        line.tube(LACE,points,.024,'ac7942',6)
        for i in range(2,20,2):
            p=points[i]
            if i%6==0:
                lantern(line,tr(p,0,-.363),.527)
            else:
                drape(line,tr(p,-.274),.549,.501 if i%4 else .683,shade if i%4 else 'dcb269',False)
    art.place(line,end=118,trim=1)

def flora(art):
    # 盐角草在浅滩边缘以节间储水，远离卤液的长叶向亮处展开。
    for k in range(3):
        o=art.make('26_glasswort%d'%k)
        r=rnd(21446+k)
        for i in range(9):
            a=TAU*r.random()
            dist=r.uniform(.026,.326)
            v=(sin(a),0,cos(a))
            pos=mul(v,dist)
            h=r.uniform(.286,.664)
            c=['6b9372','879856','b7663d'][k]
            for j in range(5):
                d=tr(mul(v,.023+.015*j),0,h*.222)
                o.tube(LEAF,[pos,add(pos,mul(d,.78)),add(pos,d)],[.022,.034,.017],
                    mix(c,['a0c375','d0af69','e78a47'][k],j*.194),5)
                if j in [1,3]:
                    v2=add(mul(d,1.3),rotate((.064,.008,0),a+j))
                    o.tube(LEAF,[pos,add(pos,mul(v2,.78)),add(pos,v2)],[.012,.029,.009],c,5)
                pos=add(pos,d)
        for j in range(7):
            a=j*TAU/7.
            leaf(o,(0,.014,0),(.39*cos(a),.162,.391*sin(a)),.063,'5e9264',.125)
    r=rnd(13818)
    for p in [(-40,0,-34),(-44,0,-7),(-53,0,7),(-51,0,21),(46,0,7),(48,0,-27),(42,0,-40),
              (23,0,31),(19,0,-48),(-16,0,29),(-26,0,35),(3.97,0,-32),(-7.4,0,-2.61)]:
        for i in range(4):
            pos=tr(p,r.uniform(-1.4,1.4),0,r.uniform(-.74,.77))
            art.place('26_glasswort%d'%r.randrange(3),pos,r.uniform(0,TAU),r.uniform(.64,1.42),61,trim=1)

def tidewheel(art):
    # 轮轴沿栈道方向，低水叶片切进水面，压力槽将卤水引到上方。
    mill=art.make('26_liftwheel')
    wheel(mill,(0,0,0),4.82,1)
    for i in range(24):
        t=TAU*i/24.
        p=(4.26*cos(t),4.26*sin(t),0.)
        mill.tube(BRASS,[tr(p,0,0,-.839),tr(p,0,0,.838)],.071,'c48e4a',6)
    support=art.make('26_sluice_frame')
    for z in [-1.84,1.84]:
        for x in [-1,1]:
            support.tube(WOOD,[(x*2.94,-8.4,z),(x*.38,.29,z)],.24,'994735',10)
            support.tube(BRASS,[(x*.52,-.261,z),(x*.31,.45,z)],.28,'bb8345',10)
        support.board(WOOD,(0,-.37,z),(2.03,.49,.49),'8b4a39',rim=.071)
        lantern(support,(0,-1.1,z+.157),.913)
        for w in [-1,1]:
            support.tube(WOOD,[(w*.27,-1.27,z),(w*1.54,-3.33,z)],.136,'be6d43',7)
    support.tube(BRASS,[(0,0,-2.167),(0,0,2.167)],.398,'963d28',12)
    for i in range(1,10):
        x=-2.12+.31*i
        support.tube(LACE,[(x,5.861,-1.55),(x,5.181,-1.28)],.031,'c98948',6)
    for z in [-1.45,1.45]:
        support.tube(WOOD,[(-5.29,-6.2,z),(-5.1,5.614,z)],.192,'794939',8)
        support.tube(WOOD,[(-5.26,5.614,z),(.59,5.662,z)],.13,'9e5731',7)
    support.board(WOOD,(-2.45,5.741,0),(6.36,.27,3.18),'894730',rim=.081)
    support.tube(DRIP,[(-4.678,5.779,-1.52),(-4.61,4.992,-1.66),(-4.54,2.84,-1.83),(-4.613,-4.553,-1.992)],[.319,.297,.18,.141],'85c6ca',8)
    for i,(tag,t,side) in enumerate([('eastA',.437,1),('eastB',.812,-1)]):
        pts=next(p['points'] for p in art.layout['paths'] if p['id']==tag)
        j=int(t*(len(pts)-1))
        direction=bearing(pts,j)
        pos=tr(add(pts[j],mul(cross(UP,direction),11.71*side)),0,1.97)
        yaw=azimuth(direction)+(0 if side>0 else pi)
        art.place(support,pos,yaw,end=220)
        art.place(mill,pos,yaw,end=220,key='wheel%d'%i)

def stage(o,w,d):
    # 河岸工作架从水下斜撑到岩脊标高，横担、绳束与铺板分别制作。
    for side in [-1,1]:
        for sign in [-1,1]:
            x,z=side*(w-.381),sign*(d-.331)
            o.column((x,-7.8,z),.197,7.58,'774232',n=8,solid=False)
            for y in [-1.38,-1.27,-.618]:
                o.ring(LACE,(x,y,z),.221,.031,'cb9561',9,5)
            o.tube(WOOD,[(x,-3.31,z),(x-side*2.46,-.39,z)],.128,'995438',7)
            o.tube(WOOD,[(x,-2.61,z),(x,-.36,-z)],.115,'7d422e',7)
        o.board(WOOD,(0,-.512,side*(d-.318)),(2*w+.12,.364,.34),'804033',rim=.055)
    for j in range(14):
        offset=d*((j+.5)/7-1.)
        o.board(WOOD,(0,-.153,offset),(2*w+.04*cos(j*3.712),.153,d/7.-.009),tint('ac6a47',.91+.082*sin(j*2.3)))
    for z in [-d+.3,d-.3]:
        for j in range(-3,4):
            o.bead(BRASS,(w*j*.29,.012,z),(.064,.018,.064),'c79151',7,3)

def wind_lift(art):
    o=art.make('26_salt_derrick')
    stage(o,4.66,3.11)
    for sign in [-1,1]:
        for side in [-1,1]:
            z=side*1.778
            x=sign*3.471
            o.tube(WOOD,[(x,0,z),(x*.87,5.479,z*.928),(x*.73,10.51,z*.806)],[.265,.217,.187],'90452f',9)
            for y in [.45,.612,5.276,5.474,9.887]:
                o.ring(BRASS,(x*(1.-.026*y),y,z*(1.-.016*y)),.239,.028,'cd9348',9,5)
            for j in range(2):
                o.tube(WOOD,[(x*(1-j*.13),j*5.1+.39,z),(-x*(.87-j*.13),(j+1)*5.-.38,z*.882)],.103,'b9613e',7)
        o.board(WOOD,(0,5.236,sign*1.656),(7.16,.211,.257),'7d3e2e')
        o.board(WOOD,(0,10.168,sign*1.438),(7.57,.247,.288),'8e402c')
        o.column((sign*1.32,0,0),.211,2.74,'714132',solid=False)
        lantern(o,(sign*3.17,4.562,1.824),1.02)
    for side in [-1,1]:
        rows=[]
        for j in range(8):
            t=j/7
            rows.append([(x*.566,10.58+(1.-t)**2*1.14+abs(x/7)**4*.446,t*2.46*side) for x in range(-7,8)])
        o.net(GLAZE,rows,lambda j,i:tint('446575',1.+.12*cos(2*i)),up=True)
        o.tube(BRASS,rows[-1],.054,'e1ad62',7)
        for i in range(0,15,2): o.tube(GLAZE,[row[i] for row in rows],.089,'748b89',6)
        drape(o,(side*2.474-.396,9.916,1.73),.791,3.049,'377d85')
    o.tube(WOOD,[(-2.1,2.48,0),(2.1,2.48,0)],.28,'9d5a36',10)
    for j in range(15):
        x=-.776+.112*j
        points=[(x,2.48+.424*cos(k*TAU/16.),.424*sin(k*TAU/16.)) for k in range(17)]
        o.tube(LACE,points,.056,'d8b066',6)
    o.tube(LACE,[(0,2.48,.439),(0,10.28,.445),(0,10.48,1.26),(0,10.31,2.228),(0,6.677,2.248)],.058,'d9ab69',6)
    for i in range(4):
        a=TAU*i/4.
        o.tube(LACE,[(0,6.72,2.24),(.694*cos(a),5.638,2.24+.52*sin(a))],.028,'cc8e43',5)
    o.lathe(LACE,(0,4.68,2.24),[(0,.529),(.047,.574),(.953,.715),(1.,.686),(.96,.598),(.28,.392)],'ad7842',14,stretch=.789)
    for h in range(6): o.ring(LACE,(0,4.723+h*.186,2.24),.562+h*.029,.026,'dcb570',14,4,.789)
    bloom(o,(0,5.328,2.24),.849,263)
    for i in range(3):
        pos,ang=along(art,'northB' if i else 'northA',[.641,.38,.797][i],10.74 if i else -10.74)
        art.place(o,pos,ang,[.83,1.,.74][i],end=252)

def wind_kiln(art):
    kiln=art.make('26_kiln_raft')
    stage(kiln,5.213,3.015)
    for j,(x,z,s) in enumerate([(-2.31,-.52,1.18),(.38,-1.066,.75),(2.574,-.07,.981)]):
        p=(x,0,z)
        profile=[(0,1.041),(.23,1.133),(.42,1.06),(1.326,1.011),(1.681,.831),(2.148,.51),(2.56,.399),(4.811,.311),(4.96,.421),(5.103,.413),(5.123,.266),(4.774,.227)]
        kiln.lathe(SAND,p,[(s*y,s*r) for y,r in profile],lambda i,k:mix('b35231','583036',min(1.,i/12)),18)
        for y,r in [(.29,1.087),(1.166,1.024),(2.043,.59),(2.754,.378),(4.838,.39)]:
            kiln.ring(BRASS,tr(p,0,y*s),s*r,.043*s,'cc8748',18,5)
        mouth=[tr(p,.53*cos(a)*s,(.423+.55*sin(a))*s,1.042*s) for a in [pi*i/12 for i in range(13)]]
        kiln.tube(SLATE,mouth,.093*s,'875340',7)
        kiln.face(EMBER,mouth,'ab4019')
        for k in range(6):
            emberp=tr(p,(-.3+.12*k)*s,.422*s,1.091*s)
            kiln.bead(EMBER,emberp,(.084*s,.124*s,.064*s),'ee8129',7,4)
        kiln.light(tr(p,0,.78*s,1.361*s),1.14,5.61)
    for x in [-4.11,4.06]:
        crock(kiln,(x,0,.771),.858,'346d75')
        crock(kiln,(x,0,1.816),.554,'b05e3a',True)
    for i in range(4):
        tag='southA' if i<2 else 'southB'
        pos,ang=along(art,tag,[.27,.677,.352,.8][i],-10.62 if i<2 else 11.53)
        scale=[.75,.91,1.14,1.047][i]
        art.place(kiln,pos,ang,scale,end=227)
        for x,z,s in [(-2.31,-.52,1.18),(2.574,-.07,.981)]:
            cap=world(pos,(x,5.08*s,z),ang,scale)
            art.place('26_simmer',cap,ang,scale*2.84,end=154,trim=1)

def ferries(art):
    o=art.make('26_salt_scow')
    skiff(o,3.218)
    for j in [-1,1]:
        o.tube(WOOD,[(j*1.41,.86,-.76),(j*1.41,2.26,-.62),(j*1.41,2.48,0),(j*1.41,2.26,.62),(j*1.41,.85,.76)],.054,'a85a36',6)
    cloth=[]
    for j in range(11):
        a=pi*j/10
        cloth.append([(x*.375,1.29+1.226*sin(a)-.069*cos(x*.349),.72*cos(a)) for x in range(-4,5)])
    o.net(CLOTH,cloth,lambda j,i:['c8793d','db9c4c','944634'][i%3])
    for x in [-1.891,2.158]: crock(o,(x,.639,0),.67,'407885')
    lantern(o,(2.59,1.74,.13),.54)
    o.tube(WOOD,[(2.464,.81,.097),(2.403,2.181,.111),(2.69,2.11,.146)],.036,'9e653e',6)
    o.tube(WOOD,[(-3.73,.276,-1.698),(-1.66,1.569,-.77)],.045,'ae6736',7)
    for i in range(5):
        x=-3.56+1.76*i
        o.tube(FOAM,[(x-.91,.252,.815),(x,.236,.91),(x+.61,.217,.878)],.037,'87b9c1',4)
    for pos,angle in [((15.23,-15.494,-85.32),.36),((-27.7,-15.494,-129.69),-.27),((-94.7,-15.494,-97.34),.913)]:
        art.place(o,pos,angle,end=209)
    # 泊船处的空心栈桩穿过浅滩，两道缆线拴到舷侧。
    pier=art.make('26_mooring')
    for side in [-1,1]:
        pier.column((side*3.68,-3.71,1.41),.129,5.68,'63403b',n=8,solid=False)
        for k in range(4):
            pier.ring(LACE,(side*3.68,1.609+k*.061,1.41),.157,.029,'c18f4c',10,4)
        pier.tube(LACE,[(side*3.69,1.633,1.41),(side*3.198,1.51,.926),(side*3.216,1.928,.106)],.044,'c39658',6)
    for loc,ang in [((15.23,-15.494,-85.32),.36),((-27.7,-15.494,-129.69),-.27),((-94.7,-15.494,-97.34),.913)]: art.place(pier,loc,ang,end=193)

def build(art):
    return_stone(art)
    gathering(art)
    flora(art)
    tidewheel(art)
    wind_lift(art)
    wind_kiln(art)
    ferries(art)
