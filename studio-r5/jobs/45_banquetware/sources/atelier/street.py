"""北庭开敞厨房、檐廊、担灯、窑砖、芦苇和临水实物。"""
from kitchen import *

TILES=['365556','375957','463e41','23474e','4d5353','424d56']
PIGMENTS=['b9482e','498982','c88a35','863f38','325e64','9d5860']
NAME=['听汤','叠笼','翻玉','照炭','抱瓮','凝露']
def post(m,p,h,low,r=.147,c=WOOD):
    n=8 if low else 16
    m.lathe(p,[(0,0),(r*1.38,0),(r*1.47,.08),(r*1.42,.224),(r*1.21,.252),
               (r*1.17,.316),(r*1.1,.353),(0,.353)],'slate','777467',n)
    m.lathe(p,[(r,.335),(r,h*.3),(.88*r,h-.12),(.93*r,h),(0,h)],'wood',c,n,repeat=2)
    for y in (.355,.487,h-.53,h-.19):
        m.lathe(shift(p,y=y),[(r*.86,-.021),(r*1.08,-.017),(r*1.08,.025),(r*.85,.033)],
                'gold' if not low else 'wood',BRASS,n)
    m.block(shift(p,y=h-.129),(r*2.8,.122,r*2.8),'wood',EDGE,.008 if not low else 0)
    if not low:
        for j in range(4):
            a=j*pi*.5
            start=shift(p,y=h-.47)
            path=[plus(start,rot((r*.62,0,0),a)),plus(start,rot((r*1.64,.085,0),a)),
                  plus(start,rot((r*2.5,.252,0),a)),plus(start,rot((r*3.36,.317,0),a))]
            m.tube(path,[.049,.058,.068,.063],'wood',OAK,6)

def glazed_roof(m,center,width,depth,rise,low,tile='375459',turned=.34):
    # 一对硬山脊，椽、板瓦、滴水都跟随起翘母线。
    w=width*.5;z=depth*.5
    nx=max(8,int(width/(1.04 if low else .26)));ny=4 if low else 9
    def pt(u,v,sgn,add=0):
        y=rise*(1-v)**1.63+turned*(abs(u)**4)*(.49+.51*v)+.054*v**6+add
        return plus(center,(w*u,y,z*v*sgn))
    for d in [-1,1]:
        rows=[[pt(2*j/nx-1,i/ny,d) for j in range(nx+1)] for i in range(ny+1)]
        m.grid(rows,'tile',tile,lambda u,v:(width*.54*u/nx,v*depth*.21/ny),flip=d==1)
        bottom=[[shift(p,y=-.132) for p in row] for row in rows]
        m.grid(bottom,'wood','70402e',lambda u,v:(u*width/nx,v*depth*.27/ny),flip=d!=1)
        m.grid([bottom[-1],rows[-1]],'wood',EDGE,flip=d==-1)
        m.tube([shift(p,y=-.058) for p in rows[-1]],.045,'wood','8e5640',5)
        for end in [-1,1]:
            path=[pt(end,j/ny,d,.038) for j in range(ny+1)]
            m.tube(path,.093,'tile','3c5959',6)
            m.tube([shift(p,y=-.093) for p in path],.081,'wood','855239',6)
        if not low:
            for j in range(nx+1):
                u=2*j/nx-1
                path=[pt(u,v/ny,d,.019) for v in range(ny+1)]
                m.tube(path,.061,'tile',ramp(tile,.92+.126*cos(j*3.19)),6,ratio=.84,repeat=4)
                m.tube([path[-1],shift(path[-1],z=d*.071,y=-.012)],[.065,.069],'celadon','598383',8)
                if j%2==0:
                    m.tube([pt(u,v/ny,d,-.168) for v in range(ny+1)],.047,'wood',OAK,6,repeat=3)
            for j in range(1,ny):
                m.tube([pt(2*k/nx-1,j/ny,d,.007) for k in range(nx+1)],.012,'tile',ramp(tile,1.12),5)
    ridge=[pt(2*k/nx-1,0,1,.079) for k in range(nx+1)]
    m.tube(ridge,.144,'tile','3f6564',7 if low else 12,repeat=4)
    for s in (-1,1):
        p=pt(s,0,1,.076)
        m.tube([p,shift(p,x=.111*s,y=.071),shift(p,x=.19*s,y=.39),shift(p,x=-.042*s,y=.56)],
               [.154,.149,.082,.021],'tile','56857e',7)
        if not low:m.hoop(shift(p,y=.251,x=.152*s),.126,.019,'gold',BRASS,11,5)

def sill(m,p,width,h,low):
    x,y,z=p
    m.block((x,y+.16,z),(width,.32,.261),'stone','72665a',.017 if not low else 0)
    m.block((x,y+.335,z),(width+.018,.07,.281),'slate','89775f',.008 if not low else 0)
    m.block((x,y+.355+(h-.355)/2,z),(width,h-.355,.181),'plaster','e9cfab',.005 if not low else 0)
    m.block((x,y+h+.029,z),(width+.016,.089,.259),'wood','79472d',.008 if not low else 0)
    if not low:
        for i in range(max(2,int(width*2.6))):
            ww=width/int(width*2.6)
            m.block((x-width*.5+ww*(i+.5),y+.139,z+.134),(ww-.014,.183,.018),
                    'slate',ramp('887a68',.86+.18*sin(i*7.87)),.005)
        m.block((x,y+.413,z+.094),(width-.014,.043,.012),'ink','b48c65')
        # 染雨的踢脚和压条嵌在灰泥里。
        for j in range(9):
            hh=.073+.043*sin(3.39*j)
            xx=x+width*(.05+j*.108-.5)
            m.tri([(xx,y+.429,z+.091),(xx+.053,y+.412,z+.091),(xx+.007,y+.419+hh,z+.091)],'plaster','b99e7d')

def lattice(m,p,w,h,low):
    for k in [-1,1]:
        m.block(shift(p,y=k*h*.5),(w,.094,.126),'wood',EDGE)
        m.block(shift(p,x=k*w*.5),(.084,h,.097),'wood',WOOD)
    n=max(3,int(w/.33))
    for i in range(1,n):
        m.block(shift(p,x=w*(i/n-.5)),(.034,h-.041,.042),'wood',OAK)
    if not low:
        for side in (-1,1):
            m.block(shift(p,y=h*.301*side),(w,.033,.048),'wood',OAK)
            for j in range(n):
                c=shift(p,x=w*((j+.5)/n-.5),y=h*.383*side)
                m.tube([shift(c,x=w*.5/n*cos(k*pi*.5),y=.098*sin(k*pi*.5)) for k in range(5)],.013,'wood','bb8050',4)

def hall(i,low):
    m=Mesh()
    # 前后开口、间架和偏厦根据工种变化，桌台均独立，不烘进屋身。
    height=[3.55,3.72,3.94,3.36,3.69,3.57][i]
    shade=PIGMENTS[i]
    for x in (-4.08,4.08):
        for z in (-2.33,2.33):post(m,(x,0,z),height,low,c='8d432e' if i!=4 else '623c31')
        m.block((x,height-.046,0),(.211,.209,5.53),'wood',EDGE)
    for s in [-1,1]:
        m.block((0,height-.036,s*2.33),(9.01,.26,.227),'wood',EDGE,.018 if not low else 0)
        m.block((0,height-.166,s*2.36),(8.13,.042,.236),'wood',OAK)
        if not low: m.block((0,height-.267,s*2.33),(7.93,.139,.149),'wood','8c402c')
    if i!=3:
        glazed_roof(m,(0,height+.07,0),9.77,6.32,.99+.18*(i%3),low,TILES[i])
    else:
        # 宴楼内的炙档直接借楼顶，另做悬烟罩。
        m.block((0,height+.03,0),(8.46,.14,4.83),'wood',EDGE)
    for cx in (-2.204,2.204):
        sill(m,(cx,0,-2.31),3.49,1.04,low)
        lattice(m,(cx,1.956,-2.29),3.29,1.65,low)
    # 三窄幅迎风门帘，空出顾客头顶和灶前视线。
    for j in range(7):
        x=(j-3)*.998
        y0=height-.244
        drape=.57+.073*cos(j*1.85)
        rows=[]
        for a in range(4):
            rows.append([(x+.934*(k/7-.5),y0-drape*a/3+.027*sin(k*.93+j)*a/3,
                          2.412+.063*sin(k*1.3+j)*a/3+.064*(a/3)**2) for k in range(8)])
        m.grid(rows,'silk',shade,flip=True)
        m.tube(rows[-1],.011,'silk','e3b76b',4)
        if not low:
            # 手缝的碗和三缕烟标记，用线迹构成。
            p=(x,y0-.34,2.56)
            m.tube([shift(p,x=.133*cos(pi*k/12),y=-.087*sin(pi*k/12)) for k in range(13)],
                   .012,'silk','ffe4ab',5)
            m.tube([shift(p,x=-.157),shift(p,x=.157)],.009,'silk','ffe4ab',5)
            for k in [-1,0,1]:
                m.tube([shift(p,x=k*.061+.013*sin(q*1.63),y=.028+q*.026) for q in range(6)],.007,'silk','ffe4ab',4)
    for s in (-1,1):
        m.socket('45_canopy_'+str(s),(s*3.56,height-.197,2.52))
    m.socket('45_door',(0,0,2.31))
    m.socket('45_window',(-2.22,1.15,-2.31))
    return m

def waylamp(low):
    m=Mesh()
    post(m,ORIGIN,2.74,low,.101)
    m.tube([(-.284,2.584,0),(.223,2.589,0),(.71,2.67,0)],[.067,.062,.047],'wood',WOOD,8)
    m.tube([(.024,2.29,0),(.301,2.558,0)],.046,'wood',EDGE,6)
    m.put(lamp(low),(.555,2.644,0))
    m.socket('45_light',(.555,2.287,0))
    return m

def grass(low):
    m=Mesh()
    g=random.Random(897)
    for j in range(11 if low else 30):
        p=polar(.247*g.random(),j*2.37,-.024)
        fan(m,p,(.019+g.random()*.019,.21+g.random()*.18),j*2.39,
             g.choice(['557342','748743','789968','4c7c58','95a35c']),low,g.uniform(.74,1.53))
    for j in range(2 if low else 4):
        path=[(.047*j+.044*sin(q*.32+j),.76*q/7,.167*cos(j)*q/7) for q in range(8)]
        m.tube(path,[.011-.00078*k for k in range(8)],'leaf','93a35a',5)
        m.tube(path[5:],[.026,.023,.006],'grain','c8ac6b',5)
    return m
def rock(low):
    m=Mesh()
    n=9 if low else 17
    profile=[(0,-.133),(.83,-.077),(1.011,.146),(.98,.377),(.793,.429),
             (.84,.619),(.712,.738),(.716,.883),(.539,1.022),(0,1.04)]
    def shear(q,a,j):
        f=1+.108*sin(3*a+.28*j)+.061*cos(7*a+j*.461)
        return (q[0]*f+.24*q[1],q[1]+q[0]*.088+.066*q[2]*sin(j*.84),q[2]*f-.096*q[1])
    for j in [0,2,4,6,8]:
        m.lathe(ORIGIN,profile[j:min(10,j+3)],'stone',['525853','626661','565a56','656d63','77816b'][j//2],
                n,ratio=.856,repeat=4,deform=lambda q,a,i:shear(q,a,i+j))
    if not low:
        for j in [3,5,7]:
            r,h=profile[j]
            m.lathe(ORIGIN,[(r+.001,h),(r-.016,h+.015)],'stone','9c9676',n,
                    ratio=.856,repeat=3,deform=lambda q,a,i:shear(q,a,j))
    return m

def bridge_pier(low):
    m=Mesh()
    m.lathe(ORIGIN,[(0,-1),(.966,-1),(.865,-.923),(.658,-.89),(.592,-.21),
                  (.649,-.19),(.748,-.175),(.794,-.077),(.982,-.053),(.945,0),(0,0)],
            'stone','746d61',10 if low else 16,ratio=.92,repeat=4)
    m.hoop((0,-.133,0),.757,.031,'slate','be9c72',10 if low else 16,5,.94,slim=.4)
    return m

def screen(low):
    m=Mesh()
    # 可摘下的栈道端屏，保持洞口截面本身不变。
    for x in (-5.79,-2.62,2.62,5.79):
        post(m,(x,0,0),3.76,low,r=.174)
    for h in (.306,1.134,2.71,3.53):
        m.block((0,h,0),(11.92,.194,.169),'wood',WOOD,.012)
    for x in range(-11,12):
        m.tube([(x*.51,.061,0),(x*.51,2.688,0)],.055,'wood',OAK,7)
    for x in (-4.28,4.28,0):
        m.put(lamp(low),(x,3.395,.232))
    for s in [-1,1]:
        for k in range(2):
            m.tube([(s*(.42+k*.477),1.372,.167),(s*(.915+k*.477),1.867,.167),
                   (s*(.42+k*.477),2.368,.167)],.055,'gold',BRASS,8)
    return m

def trellis(low):
    m=Mesh()
    post(m,ORIGIN,6.27,low,.26,'923e2b')
    for k in (0,1):
        m.block((0,5.91+k*.244,0),(2.18+k*.51,.254,.257),'wood',OAK,.024 if not low else 0,k*pi*.5)
    return m

def belvedere(low):
    m=Mesh()
    for j in range(3):
        w=10.1-1.47*j
        base=j*4.46
        for s in [-1,1]:
            for t in [-1,1]:
                post(m,(s*w*.405,base,t*w*.405),4.22,low,.224,'8b422b')
            m.block((0,base+3.887,.408*w*s),(w,.367,.384),'wood','78422b',.021)
            m.block((.408*w*s,base+3.887,0),(.384,.367,w),'wood','78422b',.021)
        if j!=0:
            m.block((0,base-.122,0),(w+.11,.234,w+.11),'wood',OAK)
            for s in [-1,1]:
                lattice(m,(0,base+1.79,s*w*.405),w*.77,3.116,low)
                t=Mesh();lattice(t,ORIGIN,w*.77,3.116,low)
                m.put(t,(s*w*.405,base+1.79,0),pi*.5)
        glazed_roof(m,(0,base+4.063,0),w+3.11,w+3.11,1.344+j*.175,low,
                    '31555b',.984)
    m.lathe((0,14.45,0),[(0,0),(.73,0),(.42,.76),(.16,1.27),(.49,1.63),
                 (.32,1.95),(.139,2.14),(0,3.59)],'gold','c48c40',10)
    return m

def bamboo(low):
    m=Mesh();g=random.Random(9854)
    for j in range(3 if low else 5):
        h=g.uniform(2.1,4.69)
        u=g.uniform(-.5,.5);v=g.uniform(-.5,.5)
        pts=[(u+.355*cos(2*j)*f*f,f*h,v+.442*sin(j)*f*f) for f in np.linspace(0,1,11)]
        m.tube(pts,[.052-.0027*k for k in range(11)],'leaf','52704b' if j%2 else '667b48',7,repeat=5)
        for k in range(4,11,2 if low else 1):
            if not low:m.hoop(pts[k],.054-.0027*k,.007,'leaf','9caa68',7,4)
            p=pts[k];q=plus(p,polar(g.uniform(.37,.92),1.43*k+j,.274))
            m.tube([p,mix(p,q,.731),q],[.017,.014,.0045],'leaf','667b48',4)
            for t in range(4 if low else 7):
                fan(m,mix(p,q,.612+.061*t),(.073,g.uniform(.286,.577)),j+1.43*k+.55*t,
                    g.choice(['466c53','738547','507556','83a15b']),True,g.uniform(-.966,-.27))
    return m

STORIES=[
 ('错一圈的碗','出窑时，徒弟少描了一圈金。师傅把它留给第一位不带钱的客人。'),
 ('被磨白的量斗','斗底斜了一点。风雪封桥时，每次舀米都能多分出一小把。'),
 ('四道绳结','竹笼上每多一结，就有一户人家在这里学会捏褶。'),
 ('留气的盖','盖上压着三片竹叶，给山那头还没到的孩子留一缕香。'),
 ('一双短箸','掌勺人把长筷锯短了一截。学徒第一次翻锅，就把米粒接住了。'),
 ('干了一半的椒','这半串先见太阳，那半串先闻潮气，炒在一锅反倒合味。'),
 ('一尺火候','折下来的竹签长短不齐。最短的一支记着宴楼上第一回过火。'),
 ('旧铜鸣片','以前敲它叫船工上楼吃饭。如今晚风一来，它还会轻轻应声。'),
 ('歪口汤瓮','水涨过最深一级台阶时，街坊把一锅热汤分成了七船。'),
 ('泡软的莲根','孔里还嵌着一点河砂。挖藕的人今天能赶上头席了。'),
 ('瓷底的雪','一脸严肃的糖匠每年都把第一捧雪藏到杯底。'),
 ('缺角的糖盘','金线补过两次。吃完的人会把一粒糖留给最后收桌的人。')]

def relic(i,low):
    m=Mesh()
    # 各件以旧石砧或矮几落地。读物直接对应几面上的痕迹。
    if i%3:
        m.put(tabletop(.96,.673,.617,low))
    else:
        m.lathe(ORIGIN,[(0,0),(.336,0),(.331,.09),(.249,.125),(.215,.513),(.302,.546),
                     (.342,.571),(.34,.617),(0,.617)],'slate','85765e',10 if low else 22,ratio=.884)
    plane=(0,.617,0)
    if i==0:
        for j in [-1,0,1]:
            m.put(vessel(0 if j==0 else 1,low),(.174*j,.617,.09 if j==0 else -.105))
        m.hoop((0,.618,.09),.133,.0022,'gold',GOLD,22,4)
    elif i==1:
        m.lathe(plane,[(0,0),(.123,0),(.191,.212),(.178,.214),(.116,.034),(0,.032)],'wood','b0875c',12)
        m.ovoid((0,.812,0),(.163,.032,.163),'grain','ffe5ae',18,9)
        m.put(ladle(low),(.073,.829,.032),.32)
    elif i==2:
        for j in range(4):
            m.put(vessel(4,low),(0,.617+.072*j,0),scale=(1.67,1.67,1.67))
            m.hoop((0,.673+.072*j,0),.217,.012,'silk','a56b3c',19,5)
            m.ovoid((.04*j,.685+.072*j,.183),(.024,.037,.031),'silk','d6ab61',8,6)
    elif i==3:
        m.put(urn(low,'698676'),plane)
        for j in range(3):fan(m,(.089,1.082,0),(.039,.161),j+.18,'739350',low,-.34)
    elif i==4:
        m.put(vessel(6,low),(.093,.617,0))
        m.put(chopsticks(low),(-.241,.632,.132),.41,scale=(.86,.75,.75),pitch=-pi*.5)
        m.put(cleaver(low),(.074,.619,-.188),.2)
    elif i==5:
        m.block((0,1.037,0),(.053,.84,.048),'wood',EDGE)
        m.block((0,1.449,0),(.746,.047,.054),'wood',OAK)
        for x in [-.249,.249]:
            m.tube([(x,1.427,0),(x,.766,0)],.009,'silk','d4a06c',5)
            for j in range(9):
                p=(x,1.396-j*.067,.008)
                m.tube([p,shift(p,x=.062*sin(j),y=-.062,z=.062*cos(j)),shift(p,x=.061*sin(j),y=-.169,z=.082*cos(j))],
                      [.018,.037,.002],'skin','d04d20' if x<0 else '943723',7)
    elif i==6:
        m.put(urn(low),plane,scale=(.614,.583,.614))
        for j in range(11):
            m.tube([shift(plane,y=.149),plus(plane,polar(.16,j*2.4,.52+.127*cos(j)))],.007,'wood','d2a15d',5)
    elif i==7:
        for s in (-1,1):m.block((.31*s,1.078,0),(.044,.921,.051),'wood',OAK)
        m.block((0,1.571,0),(.795,.071,.066),'wood',EDGE)
        for j in range(5):
            p=((j-2)*.109,1.58,0)
            m.tube([p,shift(p,y=-.221)],.006,'silk','bc7941',5)
            m.block(shift(p,y=-.429-.032*j),(.09,.517+.078*j,.022),'gold',BRASS,.006)
    elif i==8:
        m.put(urn(low,'9e6b47'),plane,scale=(1.28,1.39,1.28))
        m.put(ladle(low),(-.124,1.232,.088),-.42)
    elif i==9:
        for j in range(7):
            p=polar(.108,.86*j,.627+.004*j)
            lotus(m,p,j,low)
        for j in range(4):fan(m,(.072,.645,.01),(.078,.158),j,'6d9950',low,.21)
    elif i==10:
        m.put(vessel(10,low),plane,scale=(1.5,1.5,1.5))
        for j in range(23):
            p=polar(.066,j*2.4,.746+.015*sin(j))
            m.ovoid(p,(.032,.031,.027),'grain','fff5e6',6 if low else 10,5)
        m.put(kettle(low),(-.255,.617,-.071))
    else:
        m.put(vessel(11,low),plane,scale=(1.45,1.45,1.45))
        m.block((.052,.652,-.028),(.024,.02,.023),'grain','ffcf6c',.004,.72)
        m.tube([(.064,.644,.021),(.104,.647,.09),(.164,.65,.047),(.206,.664,.011)],.0024,'gold',GOLD,6)
    m.socket('45_read',(0,1.077,0))
    return m

def street_bank():
    bank=Bank('45_street')
    for low in [False,True]:
        for i in range(6):bank.add('45_hall%d_%d'%(i,low),hall(i,low))
        for key,f in [('waylamp',waylamp),('grass',grass),('reef',rock),('pier',bridge_pier),
                     ('screen',screen),('trellis',trellis),('tower',belvedere),('bamboo',bamboo)]:
            bank.add('45_%s_%d'%(key,low),f(low))
        for i in range(12):bank.add('45_story%d_%d'%(i,low),relic(i,low))
    bank.close()

if __name__=='__main__':
    street_bank()
