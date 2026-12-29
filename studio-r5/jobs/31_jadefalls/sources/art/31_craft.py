"""手作近景。桥工用杉木、红棕补漆和藤，食器用开片青釉、金缮及瓷白。"""
import sys
sys.modules["jade"]=__import__("31_mesh")
from jade import *

models={}
def new(name,shader="surface"):
    assert name not in models
    models[name]=Mesh(name,shader)
    return models[name]

def jar(m,p,sc=1,col=TEAL):
    shape=[(0,.17),(.04,.21),(.08,.21),(.15,.225),(.37,.295),(.51,.28),
           (.62,.18),(.68,.17),(.685,.19),(.72,.195),(.735,.147),(.655,.135),(.52,.242),(.15,.155)]
    b={1:(INK,CLAY),2:(SHELL,GLAZE),3:(GOLD,BRONZE),5:(col,GLAZE),6:(SHELL,GLAZE),
       7:(col,GLAZE),8:(GOLD,GLAZE),9:(INK,GLAZE),10:(SILK,GLAZE),11:(TEAL,CLAY),12:(INK,CLAY),13:(INK,CLAY)}
    lathe(m,p,[(h*sc,r*sc) for h,r in shape],col,GLAZE,16,b)
    for s in (-1,1):
        handle=[shift(p,s*x*sc,y*sc,0) for x,y in ((.19,.62),(.31,.61),(.35,.56),(.35,.49),(.29,.45))]
        pipe(m,handle,.028*sc,SHELL,GLAZE,7)
    for i in range(10):
        t=i*tau/10
        m.face([add(p,pol(t+u,.291*sc,y*sc)) for u,y in ((-.09,.49),(0,.515),(.09,.49),(0,.453))],
               GOLD,GLAZE,pol(t,1))

def bowl(m,p,size=.20,full=False):
    shape=[(0,.37),(.12,.37),(.15,.55),(.27,.77),(.5,.98),(.6,1.0),
           (.65,1.02),(.655,.917),(.57,.90),(.32,.71),(.24,.43)]
    b={1:(JADE,GLAZE),2:(SHELL,GLAZE),3:(JADE,GLAZE),5:(TEAL,GLAZE),6:(GOLD,BRONZE),
       7:(SHELL,GLAZE),9:("d3e8d3",GLAZE)}
    lathe(m,p,[(y*size,x*size) for y,x in shape],SHELL,GLAZE,22,b)
    if full:
        lathe(m,p,[(.46*size,.83*size),(.56*size,.9*size)],"ffcb84",GLAZE,22)
        rng=Random(328)
        for j in range(9):
            q=add(p,pol(j*2.4,(.07+j*.074)*size,(.61+.05*rng.random())*size))
            bead(m,q,(size*.265,size*.087,size*.21),"fff4cc",CURD,7)
        for j in range(6):
            bead(m,add(p,pol(j*2.31,(.07+j*.064)*size,.754*size)),
                 (size*.036,size*.02,size*.06),BRICK if j%2 else "b4c96b",GLAZE,5)
        rod(m,shift(p,.08*size,.7*size),shift(p,1.52*size,1.15*size,.28*size),.034*size,PINE,WOOD,7,.06*size)

def lantern(m,p,scale=1):
    """提梁灯，灯芯与罩有各自的轮廓，底下是回字坠。"""
    def s(x,y,z): return shift(p,x*scale,y*scale,z*scale)
    for y in (.12,.72):
        lathe(m,p,[((y+dy)*scale,r*scale) for dy,r in ((-.052,.163),(-.037,.235),(.018,.228),(.055,.162))],
              BRICK,LACQUER,10,{2:(INK,LACQUER),3:(GOLD,BRONZE)})
    profile=[(.165,.163),(.234,.247),(.407,.286),(.604,.242),(.675,.166)]
    lathe(m,p,[(y*scale,r*scale) for y,r in profile],SUN,LIT,10,
          {1:("e27b34",LIT),3:("ffd782",LIT),4:("ee963c",LIT)})
    for i in range(10):
        t=i*tau/10
        pipe(m,[s(cos(t)*r,y,sin(t)*r) for y,r in profile],.012*scale,PINE,WOOD,4)
    torus(m,s(0,.829,0),.081*scale,.014*scale,GOLD,BRONZE,12,4,Z)
    torus(m,s(0,-.032,0),.075*scale,.018*scale,GOLD,BRONZE,4,4,Z)
    rod(m,s(0,-.085,0),s(0,-.29,0),.016*scale,BRICK,CORD,7,.047*scale)

def post(m,p,height,rad=.135):
    lathe(m,p,[(0,rad*1.7),(.08,rad*1.82),(.18,rad*1.42),(.28,rad*1.29),(.31,rad*1.43)],
          "557073",WET,8,{2:("81978a",TRAV),4:(GOLD,BRONZE)})
    rod(m,shift(p,0,.30),shift(p,0,height),rad,PINE,WOOD,9,rad*.84)
    for h in (.38,height-.18,height-.09):
        rod(m,shift(p,0,h-.033),shift(p,0,h+.026),rad*(1.13 if h<1 else 1.01),GOLD,BRONZE,10)

def make_bench():
    m=new("歇脚凳")
    for x in (-.82,.82):
        for z in (-.20,.2):
            timber(m,(x,0,z),(x*.9,.45,z*.73),.12,.118)
        timber(m,(x*.95,.335,-.31),(x*.95,.335,.31),.17,.115,BRICK)
    for j in range(3):
        board(m,(0,.455,(j-1)*.214),(2.24,.115,.211),["804e37","ae7448","905b41"][j])
    timber(m,(-.78,.175,0),(.78,.175,0),.08,.08,GOLD)
    # 缝过一角的靛青席。
    for j in range(7):
        board(m,(-.48,.518,.078*(j-3)),(.80,.016,.081),SILK if j in (1,5) else TEAL,CLOTH,0)
    bowl(m,(.64,.513,.04),.145)

def make_table():
    m=new("双人案")
    for x in (-.79,.79):
        for z in (-.35,.35):
            lathe(m,(x,0,z),[(0,.11),(.06,.11),(.115,.08),(.51,.069),(.61,.108),(.72,.108)],
                  PINE,WOOD,8,{2:(GOLD,BRONZE),5:(BRICK,LACQUER)})
        timber(m,(x,.62,-.51),(x,.62,.51),.20,.14,BRICK)
    for z in (-.415,.415):
        board(m,(0,.62,z),(1.76,.17,.08),PINE)
        board(m,(0,.57,z*1.09),(1.69,.018,.009),GOLD,BRONZE)
    board(m,(0,.758,0),(2.18,.128,1.13),"985633",WOOD,.22)
    for x in (-.52,.52):
        board(m,(x,.834,0),(.694,.026,.917),TEAL,CLOTH)
        for z in (-.36,.36):
            board(m,(x,.851,z),(.688,.008,.028),GOLD,CLOTH,0)
        for i in (0,.033):
            rod(m,(x-.21,.867,.29+i),(x+.22,.867,.29+i),.008,REED,WOOD,7,.013)
    m=new("双碗豆花")
    bowl(m,(-.52,.85,0),.257,True)
    bowl(m,(.52,.85,0),.257,True)
    m=new("点卤盏")
    bowl(m,O,.38,True)

def make_basket():
    m=new("提水篓")
    lathe(m,O,[(0,.73),(.07,.83),(.133,.825),(.186,.773)],"825136",WOOD,24,
          {2:(INK,BRONZE)})
    for j in range(27):
        t=tau*j/27
        timber(m,pol(t,.751,.09),pol(t,.866,.898),.127,.052,
               ["b97841","dfab64","925e3a","b98551"][j%4],WOOD,.18,pol(t,1))
    for j in range(9):
        h=.155+.079*j
        pts=[pol(tau*i/54,.806+.123*h+(.014 if (i+j)%2 else -.016),h) for i in range(55)]
        pipe(m,pts,.024,"e5b671" if j%3 else "7a4930",CORD,5,False)
    for y,r in ((.17,.82),(.48,.854),(.822,.894),(.894,.89)):
        torus(m,(0,y,0),r,.039,GOLD if y==.48 else IRON,BRONZE,28,7)
    for i in range(4):
        t=pi*.25+pi*i/2
        a=pol(t,.91,.135)
        q=pol(t,.98,.934)
        b=pol(t,.11,2.46)
        pipe(m,[a,pol(t,.974,.82),q,b],.039,REED,CORD,7)
        tie(m,lerp(q,b,.055),.05,.016,4,unit(sub(b,q)),BRICK)
    torus(m,(0,2.557,0),.142,.045,IRON,BRONZE,16,7,Z)
    lathe(m,O,[(2.324,.167),(2.367,.174),(2.484,.097)],GOLD,BRONZE,10)
    m=new("篓中泉")
    lathe(m,O,[(.18,.678),(.733,.79),(.77,.76)],"63d5cb",CRYSTAL,26)
    torus(m,(0,.773,0),.58,.011,SHELL,CURD,32,4)

def make_sheave():
    m=new("双槽辘轳")
    for x in (-.164,.164):
        torus(m,(x,0,0),.55,.064,"b67841",WOOD,28,7,X)
        torus(m,(x*1.28,0,0),.51,.017,IRON,BRONZE,26,6,X)
        for i in range(8):
            a=pi*i/4
            timber(m,(x*.81,0,0),(x,.53*cos(a),.53*sin(a)),.085,.092,PINE)
            rod(m,(x,.47*cos(a),.47*sin(a)),(x*1.33,.47*cos(a),.47*sin(a)),.031,GOLD,BRONZE,7)
    rod(m,(-.138,0,0),(.138,0,0),.465,"8d593e",WOOD,24)
    for i in range(4): torus(m,((i-1.5)*.065,0,0),.48,.031,REED,CORD,24,6,X)
    rod(m,(-.39,0,0),(.39,0,0),.101,IRON,BRONZE,12)
    for x in (-.36,.36):
        rod(m,(x*.90,0,0),(x,0,0),.156,GOLD,BRONZE,9)
    timber(m,(.38,0,0),(.38,.35,.37),.076,.064,IRON,BRONZE)
    rod(m,(.36,.35,.37),(.74,.35,.37),.057,REED,WOOD,8,.073)

def make_anchors():
    m=new("岩锚")
    for x in (-.98,.98):
        post(m,(x,0,0),2.72,.156)
        timber(m,(x,.27,-1.23),(x,2.19,0),.185,.19,"683b2c")
        board(m,(x,.115,-1.23),(.462,.23,.515),"708078",WET)
        tie(m,(x,2.209,0),.169,.027,4)
    board(m,(0,2.454,0),(2.843,.281,.29),"ac5d32")
    for x in (-1.253,-.38,.38,1.253):
        tie(m,(x,2.457,0),.181,.022,5,X,BRICK if abs(x)>1 else REED)
    torus(m,(0,2.279,0),.235,.05,GOLD,BRONZE,20,8,Z)
    m=new("引路灯")
    post(m,O,2.67,.097)
    timber(m,(-.19,2.49,0),(.935,2.49,0),.105,.112,BRICK)
    timber(m,(0,2.083,0),(.447,2.495,0),.067,.061,PINE)
    tie(m,(0,2.261,0),.098,.017,5)
    rod(m,(.708,2.503,0),(.708,2.212,0),.015,IRON,BRONZE,5)
    lantern(m,(.708,1.503,0),.823)
    m=new("篾灯")
    lantern(m,(0,.36,0),1)

def make_fern():
    rng=Random(416)
    for variety in range(3):
        m=new(("蕨尾","石耳","水烛")[variety])
        for i in range(11 if not variety else 7):
            angle=i*2.4
            length=rng.uniform(.59,1.2)
            dr=rng.uniform(.38,.805)
            cc=rng.choice([FIR,"639361","6ca471","abc175","398576"])
            axis=pol(angle+pi/2,1)
            def pos(t):
                return pol(angle,dr*length*t**1.4,length*(t*(1.6-.44*dr)-1.09*dr*t*t))
            if variety==0:
                pipe(m,[pos(t/6) for t in range(7)],.008,cc,MOSS,4,False)
                for t in range(3,10):
                    f=t/10
                    for s in (-1,1):
                        tip=add(pos(f+.032),mul(axis,s*(1-f*.84)*.15))
                        m.face([pos(f),tip,pos(f+.11)],palette(cc,1+.18*f),LEAF,UP)
            elif variety==1:
                cen=pol(angle,dr*.25,.032+.18*i/8)
                pts=[add(cen,(.23*cos(tau*j/9),.056*sin(2*tau*j/9),.15*sin(tau*j/9))) for j in range(9)]
                for j in range(9):
                    m.face([shift(cen,0,-.034),pts[j],pts[(j+1)%9]],"edb76d" if i%2 else "c78450",LEAF,UP)
            else:
                pts=[pos(j/6) for j in range(7)]
                strip(m,pts,[add(p,mul(axis,.054*sin(pi*j/6)+.007)) for j,p in enumerate(pts)],cc,LEAF)
                if i%2:
                    a=pol(angle,.278,length)
                    rod(m,O,a,.01,cc,MOSS,5)
                    rod(m,a,shift(a,0,.257),.032,REED,LEAF,7,.016)

def make_story():
    m=new("修桥钉")
    for z in (-.245,.245):
        timber(m,(-.617,0,z),(.617,.016,z),.117,.059,IRON,BRONZE)
        for x in (-.48,-.21,.29,.55):
            rod(m,(x,0,z),(x,.072,z),.041,GOLD,BRONZE,7)
    m=new("量水竹")
    for j in range(4):
        y=.69*j
        rod(m,(0,y,0),(0,y+.697,0),.121,"b9aa61",WOOD,9,.097)
        torus(m,(0,y+.078,0),.114,.019,"696239",WOOD,9,4)
        for i in range(6):
            board(m,(0,y+.147+.093*i,.108),(.174 if i%3==0 else .091,.025,.017),BRICK,LACQUER,0)
    tie(m,(0,1.65,0),.116,.017,5,UP,BRICK)
    m=new("补网梭")
    for x in (-.77,.77): post(m,(x,0,0),1.35,.074)
    for i in range(10):
        pipe(m,curve((-.77,.32+.1*i,0),(.77,.32+.1*i,0),.119,7),.011,REED,CORD,4)
        x=-.72+.16*i
        rod(m,(x,.2+.011*i,0),(x,1.105+.011*i,0),.009,SILK,CORD,4)
    timber(m,(-.29,.55,.046),(.16,.89,.046),.085,.063,BRICK)
    m=new("陶灯盏")
    jar(m,O,1.19,"cc7d47")
    lantern(m,(0,.83,0),.68)
    m=new("双耳瓮")
    jar(m,O,1.63)
    jar(m,(-.81,0,.25),1.01,"ac623a")
    m=new("落籽荚")
    m.append(models["蕨尾"])
    for i in range(3):
        bead(m,(.14*i,.08,.13),(.092,.079,.106),GOLD,CURD,8)
    m=new("茶盐筛")
    for x in (-.47,.47): timber(m,(x,0,0),(x*.7,.683,0),.095,.095)
    lathe(m,(0,.643,0),[(0,.558),(.05,.613),(.178,.66),(.173,.6),(.083,.562)],REED,CORD,20)
    for i in range(44):
        bead(m,add((0,.734,0),pol(i*2.4,i*.011)),(.062,.038,.053),SHELL if i%4 else "829660",CURD,5)
    m=new("回声铃")
    post(m,O,2.46,.088)
    board(m,(.33,2.39,0),(1.27,.124,.144))
    for i in range(3):
        x=.254+.273*i
        rod(m,(x,2.38,0),(x,2.14-.194*i,0),.021,BRICK,CORD)
        lathe(m,(x,1.86-.194*i,0),[(0,.155),(.073,.117),(.209,.094),(.294,.038)],GOLD,BRONZE,8)
        bead(m,(x,1.849-.194*i,0),(.056,.044,.056),IRON,BRONZE,6)
    m=new("风干麻")
    for x in (-.79,.79):
        for z in (-.35,.35): timber(m,(x,0,z),(x,1.473,0),.082,.082)
    board(m,(0,1.431,0),(2.12,.128,.139))
    for i in range(13):
        x=-.581+.09*i
        pipe(m,[(x,.178+.168*cos(i),-.19),(x,1.388,-.118),(x,1.528,0),
                (x,1.404,.099),(x,.33+.141*sin(i),.19)],.032,REED if i%2 else SILK,CORD,6)
    m=new("飞鱼旗")
    post(m,O,2.84,.079)
    for i in range(3):
        y=2.65-i*.5
        pts=[(j*.133,y+.084*sin(.814*j),.113*cos(.915*j)) for j in range(12)]
        strip(m,pts,[shift(p,0,-.33*abs(sin(.27*j+.69))-.039) for j,p in enumerate(pts)],
              [BRICK,SILK,TEAL][i],CLOTH)
    m=new("温碗笼")
    lathe(m,O,[(0,.405),(.056,.447),(.529,.55),(.62,.571),(.622,.527),(.541,.495)],REED,CORD,18)
    for i in range(6): torus(m,(0,.093+.079*i,0),.449+.017*i,.022,PINE,WOOD,20,4)
    for j in range(4): bowl(m,pol(j*1.571,.284,.55),.187)
    m=new("旧滑轮")
    m.append(models["双槽辘轳"],(0,.631,0))
    board(m,(0,.08,0),(.939,.16,1.61))
    tie(m,(.217,.656,0),.175,.013,6,X,BRICK)

def make_all():
    if models: return models
    make_bench()
    make_table()
    make_basket()
    make_sheave()
    make_anchors()
    make_fern()
    make_story()
    return models

if __name__=="__main__":
    for key,m in make_all().items(): print(key,len(m.indices)//3)
