"""可走近的十二处小物与手札。字迹在木牌、绳结、空器和食物之间相互解释。"""
from stone26 import *
from arcade26 import gong,drape,lantern,table
from pottery26 import crock,leaf,fruit
from delta26 import bloom,crystal,bedrock
from lanes26 import bearing

NOTES=[
    ('多出来的一格','旧卤尺顶端另凿了一格。那年水涨，灶头约好，谁先开锅也要给对岸留三撮。'),
    ('草履向外','泉边搁着一双盐硬的草履，鞋尖都朝河。接夜班的人不用点灯，伸脚就是回家的方向。'),
    ('筛下半轮月','新筛是方眼，修补处却绷着细丝。奶奶说，梅子怕硌牙，月亮这么细的盐才肯吃。'),
    ('温着第二只碗','碗底各刻半朵盐花。菜还没上齐，先把小碗反扣在大碗里，等走桥的人一同揭开。'),
    ('雨停以后','补过的蓝围裙被翻面晾起。做盐的人把攒下来的第一捧淡水，留给了洗这条围裙的孩子。'),
    ('空船挂橘','离岸的盐舟总在桅上系一只干橘。遇到浓雾，船家闻到果皮和杉木的香就知道到家了。'),
    ('石缝的小船','桥阴下这只木船装了七颗梅核。水位退去三次，孩子们认定它已经走遍了七座城。'),
    ('解不开的双结','高桥只剩最后一跨时，两岸各放下一根绳。绳结解不开，索性一直留在合拢处。'),
    ('盐路上的两只罐','压在罐底的刻痕写着同一天。一个罐子送盐上风井，另一个带邻家的梅子回来。'),
    ('轮轴的缺齿','引水轮修过很多回，匠人仍留了一格空齿。每转一圈的静默，刚好能听见桥下那声铃。'),
    ('暖灶的借火信','瓦筒里只放了半片炭和两根干枝。来信没有名字，信尾写着，灶还热，煨好再走。'),
    ('落梅花笺','绡带上褪成青白的圆点都是梅汁。等新梅压上去，去年的果香又会跟着回来。')]

def along(art,tag,t,offset):
    path=next(p for p in art.layout['paths'] if p['id']==tag)
    pts=path['points']
    j=int(t*(len(pts)-1))
    d=bearing(pts,j)
    side=cross(UP,d)
    return add(pts[j],mul(side,offset)),azimuth(d)+(-pi/2 if offset>0 else pi/2)

def weave(o,p,r,h,tone='c38750'):
    for i in range(3):
        o.ring(LACE,tr(p,0,h*i/2),r,.026,tone,22,5)
    for sign in [-1,1]:
        for j in range(-5,6):
            x=j*r/6
            b=sqrt(r*r-x*x)
            pts=[]
            for k in range(9):
                u=b*(k/4-1)
                pts.append(tr(p,x if sign>0 else u,h*.47+.007*sin(k*pi*.56+j*pi)*sign,u if sign>0 else x))
            o.tube(LACE,pts,.012,'dcb36b',4)

def skiff(o,scale=1.):
    hull=[]
    for j in range(21):
        x=j/10.-1.
        h=.29*abs(x)**3.3
        w=.34*(1.-.924*abs(x)**1.87)
        hull.append([(1.11*x*scale,(h+y)*scale,z*w*scale) for z,y in [(-1,.37),(-.83,.13),(-.52,.014),(0,.0),(.52,.014),(.83,.13),(1,.37)]])
    o.net(WOOD,hull,lambda j,i:['c28a57','8d4b36','7d4030','693c31','86513e','995438','cf8646'][i])
    for k in [0,6]:
        o.tube(WOOD,[h[k] for h in hull],.032*scale,'d09551',7)
    for row in [hull[0],hull[-1]]:
        o.face(WOOD,row,'8d4e33')
    for i in [5,9,13,16]:
        p,q=hull[i][0],hull[i][-1]
        o.board(WOOD,tr(lerp(p,q,.5),0,-.09*scale),(.135*scale,.031*scale,(q[2]-p[2])*.97),'af6e43',rim=.007*scale)

def object_story(o,i):
    if i==0:
        o.board(WOOD,(0,0,0),(.338,1.419,.149),'a67743',rim=.024,solid=True)
        o.board(BRASS,(0,1.389,0),(.375,.106,.19),'e6b356',rim=.015)
        for j in range(13):
            dy=.155+.093*j
            o.board(INK,(-.067,dy,.079),(.136 if j%3==0 else .087,.022,.011),'863d28' if j!=12 else 'e6d99c',rim=.003)
        o.tube(LACE,[(.121,1.278,.083),(.257,1.21,.1),(.275,.784,.149)],.019,'b8432e',5)
        bloom(o,(-.243,0,.096),.36,52)
    elif i==1:
        for k in [-1,1]:
            x=.142*k
            o.bead(LACE,(x,.044,0),(.109,.044,.264),'bd8d53',12,6)
            for j in range(7):
                o.tube(LACE,[(x-.077,.061,-.14+.047*j),(x,.081,-.14+.047*j),(x+.077,.067,-.14+.047*j)],.014,'dab675',4)
            o.tube(LACE,[(x-.089,.038,.024),(x,.164,.115),(x+.089,.039,.024)],.022,'884a32',6)
            o.tube(LACE,[(x,.164,.115),(x,.063,.215)],.018,'a96643',6)
        bloom(o,(.261,0,-.22),.158,31)
    elif i==2:
        table(o,(0,0,0),1.52,1.239,.631)
        weave(o,(0,.667,0),.504,.15)
        for j in range(15):
            crystal(o,(.294*cos(j*2.4),.74,.31*sin(j*2.4)),.041,.084,(.018,.021),j,'ece8cf',4)
        for j in range(4):
            o.tube(LACE,[(-.27+.035*j,.764,-.179),(-.25+.035*j,.774,.21)],.006,'e6af67',4)
    elif i==3:
        table(o,(0,0,0),1.612,.876,.617)
        for j in [-1,1]:
            p=(j*.333,.617,0)
            profile=[(0,.117),(.038,.128),(.042,.11),(.15,.201),(.214,.23),(.22,.205),(.07,.101),(.068,0)]
            o.lathe(GLAZE,p,profile,'ffe5b9' if j==1 else '448083',18)
            o.ring(BRASS,tr(p,0,.187),.224,.007,'d59846',20,4)
            for u in range(3):
                o.bead(GLAZE,tr(p,.074*cos(u*pi/3),.078,.083*sin(u*pi/3)),(.018,.005,.029),'427578',6,3)
        for j in range(2):
            o.tube(WOOD,[(.524,.633,.272+j*.048),(-.066,.637,.251+j*.042)],[.012,.008],'a95e39',6)
    elif i==4:
        for sign in [-1,1]:
            o.column((sign*1.122,0,0),.072,2.146)
            o.ring(BRASS,(sign*1.122,2.,0),.091,.016,'d4ad54',9,4)
        o.tube(LACE,[(-1.122,2.,0),(0,1.941,0),(1.122,2.,0)],.022,'c29d59',6)
        drape(o,(-.511,1.939,.026),.948,1.374,'336d85')
        o.board(CLOTH,(.182,.882,.139),(.223,.26,.023),'668ca0',rim=.008)
        for j in range(5):
            o.tube(LACE,[(.086+j*.043,.899,.171),(.093+j*.043,.936,.173)],.007,'dbb980',4)
    elif i==5:
        skiff(o,1.12)
        for x in [-.72,0.,.72]:
            o.block((x,0,0),.39,.46)
        o.column((-.326,0,0),.038,1.972,solid=False)
        o.tube(LACE,[(-.324,1.85,0),(.524,1.44,.014),(.961,.496,0)],.014,'b68647',5)
        o.tube(LACE,[(.387,1.5,.013),(.389,1.244,.011)],.015,'ab472d',4)
        o.bead(FRUIT,(.389,1.147,.011),(.119,.105,.119),'ec892f',12,6)
        leaf(o,(.385,1.235,0),(.166,-.048,.059),.061)
    elif i==6:
        skiff(o,.657)
        for j in range(7):
            o.bead(FRUIT,(-.27+j*.087,.244,.071*cos(j*3.16)),(.024,.031,.044),'ad7644',8,5)
        o.tube(WOOD,[(-.21,.237,-.161),(.397,.309,.178)],.021,'da9956',6)
    elif i==7:
        o.column((0,0,0),.151,.958)
        for sign in [-1,1]:
            p=[(sign*(.218+.34*cos(t)),.731+.18*sin(t),.134+.021*cos(2*t)) for t in [TAU*j/19 for j in range(20)]]
            o.tube(LACE,p,.04,'dba358' if sign>0 else 'c65236',7)
            o.tube(LACE,[(0,.79,.21),(sign*.14,.49,.22),(sign*.39,.28,.26)],.039,'d6a459',7)
            gong(o,(sign*.41,.245,.26),.074)
    elif i==8:
        for k in [-1,1]:
            p=(.487*k,0,0)
            crock(o,p,.911,'386b76' if k==1 else '9f623d',False,'a93e30')
            o.block(p,.387,.89)
            o.board(WOOD,tr(p,0,.515,.413),(.168,.224,.037),'e0b665',rim=.009)
        o.tube(WOOD,[(-.96,1.05,0),(.0,1.106,0),(.96,1.05,0)],.052,'af6b39',7)
    elif i==9:
        o.column((0,0,0),.116,.873)
        wheel(o,(0,.913,.123),.574,1)
        o.tube(BRASS,[(0,.917,-.24),(0,.917,.292)],.084,'dcad68',10)
    elif i==10:
        crock(o,(0,0,0),.72,'a35535',True)
        o.block((0.,0.,0.),.33,.736)
        for k in [-1,1]:
            o.tube(WOOD,[(0,.55,0),(k*.22,1.136,.11)],.029,'663229',6)
        o.board(CLOTH,(0,.753,.091),(.2,.254,.012),'e9c897',rim=.006)
        for j in range(5):
            o.board(INK,(-.026+j*.015,.795+j*.036,.099),(.09,.004,.01),'a45532',rim=.001)
        o.bead(SLATE,(.28,.066,.273),(.097,.099,.117),'3b3643')
    else:
        o.column((-.62,0,0),.077,2.39)
        o.tube(WOOD,[(-.72,2.21,0),(.533,2.21,0)],.051,'b56b3c',6)
        drape(o,(-.387,2.154,0),.762,1.417,'9dbcb8')
        for k in range(5):
            o.bead(CLOTH,(.146*cos(k*4),1.27+.42*sin(k*2),.126),(.069,.087,.012),'a7705c',8,4)
        for k in range(3):
            fruit(o,(-.23+.19*k,0,.168*sin(k*2)),1,1.13)

def wheel(o,p,s,gap=0):
    def loc(a,d,z=0):
        return tr(p,d*s*cos(a),d*s*sin(a),s*z)
    for z in [-.146,.146]:
        for d in [.846,1.]:
            o.tube(WOOD,[loc(i*TAU/30,d,z) for i in range(31)],.038*s,'ab6b39',6)
        for j in range(12):
            a=TAU*j/12
            o.tube(WOOD,[loc(a,.06,z),loc(a,.938,z)],.044*s,'955637',6)
            o.bead(BRASS,loc(a,.857,z),.048*s,'d6a35a',7,3)
    for i in range(24-gap):
        a=TAU*i/24
        o.net(WOOD,[[loc(a,r,z) for r in [.824,1.104]] for z in [-.194,.194]],'c1813f')
    o.tube(BRASS,[tr(p,0,0,-.38*s),tr(p,0,0,.38*s)],.121*s,'c9914d',11)

def build(art):
    poses=[((5.84,0,-5.24),-.45),((-17.22,0,2.201),.67),((-43.7,0,-20.93),1.14),((-15.,0,12.),2.31),((25.2,0,8.),-.41),((25.,0,-36.),-.73),
        ((11.,-12.,-114.47),0),((-2.876,1.18,-117.),1.571),along(art,'northA',.35,2.97),along(art,'eastA',.44,-3.19),
        along(art,'southA',.72,2.721),along(art,'lower',.64,-2.637)]
    for i,(name,body) in enumerate(NOTES):
        o=art.make('26_memory%02d'%i)
        object_story(o,i)
        p,angle=poses[i]
        if i>=8:
            # 由制图截面取横向位置。每件物品前方留给玩家与镜头。
            o.ring(BRASS,(0,.017,0),.99,.012,'cb914a',24,4)
        art.place(o,p,angle,end=110)
        art.layout['sites'].append({'kind':'story','i':i,'p':p,'reach':2.54,'name':name})
        art.layout['stories'].append({'title':name,'text':body,'p':p,'direction':angle})
