"""铜灶、灯市与餐食母件。坐标为离地米数，所有图案和器形在本文件内生成。"""
from h23_forge import *

def plinth(x,z,h,r,rich=False):
    base=[(0,r*1.41),(.16,r*1.41),(.29,r*1.15),(.5,r*1.1),(.56,r),(h-.48,r*.85),(h-.3,r*1.16),(h-.16,r*1.3),(h,r*1.33)]
    g.lathe((x,0,z),base,[BASALT,LIME,BASALT,GOLD,RED if rich else TEAK,BRONZE,GOLD,RED],10 if rich else 8)

def lantern(p,size=1.,tone=LIT,style=0,cord=.25,full=True):
    # 雁卵灯、六棱药灯与团圆灯各有不同的竹篾骨架。
    rings=[[(0,.16),(.1,.26),(.55,.26),(.64,.16)],[(0,.13),(.16,.25),(.42,.23),(.66,.13)],[(0,.13),(.11,.29),(.32,.34),(.51,.29),(.62,.13)]][style%3]
    n=[8,6,10][style%3]
    h=rings[-1][0]*size
    prof=[(y*size,r*size) for y,r in rings]
    g.lathe(p,prof,tone,n)
    g.lathe(p,[(-.08*size,.08*size),(0,.18*size),(.025*size,.18*size)],BRONZE,n)
    g.lathe(p,[(h-.02*size,.18*size),(h+.05*size,.18*size),(h+.1*size,.055*size),(h+.1*size+cord,.019*size)],DARK,n)
    if full:
        g.lathe(p,[(-.38*size,.045*size),(-.13*size,.022*size),(-.095*size,.058*size),(-.08*size,.045*size)],[SILK,GOLD,TEAK],5)
        with g.at(tag='trim',chunk=False):
            for i in range(0,n,2):
                a=tau*i/n
                for j in range(len(prof)-1):
                    pair=[add(p,(cos(a)*(r+.003),y,sin(a)*(r+.003))) for y,r in prof[j:j+2]]
                    g.spar(*pair,.012*size,.014*size,BRONZE)

def lamp_post(p,h=3.55,tone=LIT,side=1,style=0,full=True):
    x,y,z=p
    with g.at(p,chunk=False):
        if full:
            plinth(0,0,h,.125)
        else:
            g.lathe(ZERO,[(0,.19),(.7,.11),(h,.075)],TEAK,6)
        g.spar((-.24*side,h-.34,0),(.96*side,h-.08,0),.13,.18,RED)
        g.spar((0,h-.96,0),(.49*side,h-.22,0),.09,.09,GOLD)
        lantern((.74*side,h-1.25,0),1.2,tone,style,.28,full)
        g.data['lanterns'].append(rounded(g.pos((.74*side,h-.9,0))))

def cable(a,b,slack=1.2,count=6,lights=True,shade=CITRON):
    prev=a
    for j in range(1,count+1):
        t=j/count
        here=add(mix(a,b,t),(0,-4*slack*t*(1-t),0))
        g.spar(prev,here,.029,.029,DARK)
        if j<count and lights:
            lantern(add(here,(0,-.7,0)),.8,shade if j%3 else LIT,j,.11,False)
        prev=here

def wing(p,w,d,rise,mat,hip=.49,sweep=.75,ornate=True):
    """多段抛物线翼角。两坡的角梁与斜脊沿同一曲面收口。"""
    x,y,z=p
    def edge(s,t,sign):
        return (x+s*w*.5*(1-hip*t),y+rise*(.26*t+.74*t*t)+sweep*(1-t)**2*abs(s)**3,z+sign*d*.5*(1-t))
    n=8 if ornate else 4
    rows=4 if ornate else 2
    for sign in [-1,1]:
        for i in range(n):
            a,b=2*i/n-1,2*(i+1)/n-1
            for j in range(rows):
                r,t=j/rows,(j+1)/rows
                g.poly([edge(a,r,sign),edge(b,r,sign),edge(b,t,sign),edge(a,t,sign)],vary(mat,1+.035*((i+1)%2)),UP)
            aa,bb=edge(a,0,sign),edge(b,0,sign)
            g.spar(aa,bb,.29,.22,TEAK)
            g.spar(add(aa,(0,.13,0)),add(bb,(0,.13,0)),.32,.054,BRONZE)
            if ornate:
                with g.at(tag='trim',chunk=False):
                    for q in range(3):
                        u=a+(b-a)*q/3
                        for j in range(rows):
                            g.spar(add(edge(u,j/rows,sign),(0,.046,0)),add(edge(u,(j+1)/rows,sign),(0,.046,0)),.084,.094,vary(mat,1.36))
        for j in range(rows):
            r,t=j/rows,(j+1)/rows
            a,b=edge(sign,r,-1),edge(sign,r,1)
            c,e=edge(sign,t,1),edge(sign,t,-1)
            g.poly([a,b,c] if j==rows-1 else [a,b,c,e],mat,UP)
            for aa,bb in [(a,e),(b,c)]:
                g.spar(add(aa,(0,.09,0)),add(bb,(0,.09,0)),.23,.2,GOLD if ornate else BRONZE)
        g.spar(edge(sign,0,-1),edge(sign,0,1),.18,.22,TEAK)
        tip=edge(sign,1,1)
        up=add(tip,(.75*sign,.63,0))
        g.spar(tip,up,.24,.26,BRONZE)
        g.oval(up,(.18,.23,.18),GOLD,6,3)
    g.spar(edge(-1,1,1),edge(1,1,1),.4,.34,BRONZE)

def jars(p,r,h,mat=CELADON,n=10):
    g.lathe(p,[(0,.56*r),(.13*h,.75*r),(.51*h,r),(.75*h,.88*r),(.9*h,.5*r),(.94*h,.6*r),(h,.57*r),(h,.44*r),(.84*h,.4*r),(.82*h,0)],
            [mat,mat,mat,mat,BRONZE,mat,PORCELAIN,DARK,DARK],n)

def bowl(p,r,glaze=PORCELAIN,n=12):
    g.lathe(p,[(0,.37*r),(.12*r,.39*r),(.26*r,.7*r),(.54*r,.94*r),(.68*r,r),(.72*r,.92*r),(.59*r,.88*r),(.36*r,.64*r),(.31*r,0)],
            [TEAK,glaze,glaze,BRONZE,glaze,glaze,glaze,glaze],n)

def bench(p,w,depth=.55,height=.46,seat=True):
    x,y,z=p
    s=w/2-.14
    for sign in [-1,1]:
        for j in [-1,1]:
            u=depth*.5-.098
            g.spar((x+s*sign,y,z+j*u),(x+(s-.056)*sign,y+height-.08,z+j*(u-.055)),.106,.106,TEAK)
        g.box((x+s*sign,y+height-.135,z),(.15,.1,depth),RED)
    g.box((x,y+height-.084,z),(w,.11,depth),TEAK)
    g.box((x,y+height-.022,z),(w+.035,.044,depth+.036),HONEY)
    if seat:
        g.box((x,y+height+.015,z),(w-.11,.03,depth-.068),TEAL)

def counter(p,w,d,h,cloth=True):
    x,y,z=p
    bench(p,w,d,h,False)
    if cloth:
        g.box((x,y+h+.009,z),(w*.93,.018,d*.62),SILK)
        for i in [-1,1]:
            g.box((x+i*w*.412,y+h+.021,z),(.046,.009,d*.61),GOLD)
    g.block((x,y+h*.5,z),(w+.035,h,d+.036),'counter')

NAMES=['莲藕','香稻','山菌','红栗','灯椒','嫩茶','花蜜','青笋']
QUOTES=['藕说，空着的孔也能盛住一城汤。','稻粒爱挤，碗里给它留一席。','山菌等了一夜雨，香气才肯走。','栗子把甜藏在裂口里。','灯椒嫌冷，正等一勺热油。','茶芽读着水声慢慢展开。','花蜜沾着勺，舍不得下锅。','笋尖听见锅响，顶开了春泥。']
ING=[0xf1c794,0xffedc7,0xa64c2e,0xa94320,0xf64722,0x9acf4c,0xffac23,0xd7cf7b]

def sprig(p,h,mat,count=6,sw=.22):
    # 保留每片半叶的四个控制点。运行层 23_leaf.gd 按叶脉横切，重新计算两侧法线。
    for j in range(count):
        a=j*2.39996
        q=(cos(a),0,sin(a))
        e=mul((-q[2],0,q[0]),h*sw*(.45+j/count*.5))
        mid=add(p,add(mul(q,h*.37),mul(UP,h*(.4+j/count*.17))))
        tip=add(p,add(mul(q,h*(.45+j/count*.75)),mul(UP,h*(.86-j/count*.57))))
        g.poly([p,add(mid,e),tip,mid],mat,UP)
        g.poly([p,mid,tip,sub(mid,e)],vary(mat,.83),UP)

def food(p,t,r,detailed=True):
    x,y,z=p
    col=(FOOD,ING[t])
    if t==0:
        g.lathe(p,[(0,.91*r),(.2*r,r),(.49*r,r),(.56*r,.94*r),(.56*r,0)],[HONEY,col,col,IVORY],10)
        if detailed:
            for j in range(6):
                a=j*tau/6
                g.lathe((x+.56*r*cos(a),y+.563*r,z+.56*r*sin(a)),[(0,.16*r),(.006*r,0)],(FOOD,0xab6745),5)
    elif t==1:
        for j in range(7 if detailed else 4):
            a=j*2.4
            g.oval((x+r*.47*cos(a),y+.23*r+r*(j%3)*.12,z+.6*r*sin(a)),(.39*r,.24*r,.22*r),col,5,3)
    elif t==2:
        g.lathe(p,[(0,.42*r),(.9*r,.31*r),(.88*r,r),(1.34*r,.66*r),(1.53*r,0)],[IVORY,IVORY,col,col],8)
        if detailed:
            g.spar((x-r*.44,y+r*1.34,z),(x+r*.44,y+r*1.34,z),r*.11,r*.18,IVORY)
    elif t==3:
        g.lathe(p,[(0,.51*r),(.25*r,.9*r),(.84*r,.84*r),(1.26*r,.43*r),(1.5*r,0)],[IVORY,col,col,HONEY],8)
    elif t==4:
        g.lathe(p,[(0,.07*r),(.84*r,.46*r),(1.36*r,.5*r),(1.62*r,.25*r),(1.75*r,.08*r),(2*r,.05*r)],[col,col,col,(LEAF,0x55742f),(LEAF,0x667931)],7,(1.1,.83))
    elif t==5:
        sprig(p,1.35*r,col,5)
    elif t==6:
        g.lathe(p,[(0,r),(.71*r,r),(.76*r,.88*r),(.75*r,0)],[col,IVORY,col],6)
    elif t==7:
        g.lathe(p,[(0,.58*r),(.4*r,.64*r),(.53*r,.53*r),(1.05*r,.51*r),(1.89*r,.07*r),(2*r,0)],[col,IVORY,col,(LEAF,0x729443),col],7)

RECIPES=[
    ('金汤藕盏',[0],'清汤撞开藕孔，浮起一圈小月亮。',0xf5ab43),
    ('雪米灯团',[1,6],'蜜在米团心里，咬开才透光。',0xf2cb96),
    ('山菌茶釜',[2,5],'茶芽托起一顶顶栗色的小伞。',0x747e32),
    ('炭香红栗',[3],'一声轻响，焦壳里露出金黄。',0xa84e21),
    ('椒油双脆',[4,0],'椒油一淋，薄藕片齐声作响。',0xd84925),
    ('碧芽笋汤',[5,7],'茶叶舒展，笋尖翻了个身。',0x72a354),
    ('蜜酿栗饭',[6,3,1],'蜜沿碗沿往下淌，米饭香得发亮。',0xe1922e),
    ('春笋烩菌',[7,2,4],'笋白菌红，锅盖一开就是春天。',0xc67633)]

def dish(k):
    title,items,phrase,color=RECIPES[k]
    g.data['recipes'].append(dict(name=title,ingredients=items,voice=phrase,tone=color))
    with g.at(tag='obj_dish_'+str(k)):
        r=.32+(.042 if k in (0,2,5) else 0)
        bowl(ZERO,r,[CELADON,PORCELAIN,RUSSET,BLACK][k%4],24)
        g.ring((0,r*.24,0),r*.65,.013,GOLD,20)
        g.lathe(ZERO,[(r*.5,r*.79),(r*.588,r*.86),(r*.59,0)],(FOOD,color),18)
        for i in range(6):
            a=tau*i/6
            food((r*.55*cos(a),.581*r,r*.55*sin(a)),items[i%len(items)],r*.215,True)
        food((0,.58*r,0),items[0],r*.35)
        sprig((r*.13,.665*r,-.07),.16,(LEAF,0x89bb4a),4)
        for j in range(8):
            a=j*tau/8
            g.oval((cos(a)*r*.75,r*.612,sin(a)*r*.75),(.017,.012,.011),CITRON if k==3 else IVORY,5,3)

def basket(p,t,r=.53):
    g.lathe(p,[(0,r*.63),(.2*r,r*.84),(.54*r,r),(.61*r,r),(r*.65,.94*r),(.48*r,.86*r),(.46*r,0)],[HONEY,TEAK,HONEY,GOLD,HONEY,MUD],12)
    for j in range(9):
        a=j*2.4
        d=sqrt(j/9)*r*.7
        food(add(p,(cos(a)*d,r*(.42+(1-j/9)*.21),sin(a)*d)),t,r*.26,j<5)
    g.ring(add(p,(0,.29*r,0)),.87*r,.023,HONEY,12)

def stand(p,t,yaw=0):
    with g.at(p,yaw,'city'):
        counter(ZERO,2.38,1.13,.83,False)
        for i in [-1,1]:
            plinth(i*1.07,-.37,2.81,.078)
            g.spar((i*1.07,2.1,-.37),(i*1.07,2.72,.58),.067,.078,HONEY)
        for j in range(6):
            a=(j-3)*.47
            col=[TEAL,SILK,(CLOTH,0xdd9f53),(CLOTH,0x4f5882)][t//2]
            if j%2:
                col=vary(col,1.12)
            g.poly([(a,2.86,-.63),(a+.47,2.86,-.63),(a+.47,2.59,.91),(a,2.59,.91)],col,UP)
            g.poly([(a,2.59,.91),(a+.47,2.59,.91),(a+.42,2.34,.958),(a+.21,2.27,.965),(a+.05,2.34,.958)],col,FRONT)
            g.spar((a+.04,2.38,.961),(a+.43,2.38,.961),.018,.026,GOLD)
        g.spar((-1.43,2.59,.9),(1.43,2.59,.9),.08,.093,HONEY)
        lantern((-.91,1.89,.83),.68,CITRON,t,.19)
        basket((-.43,.83,0),t)
        jars((.76,.83,-.16),.23,.52,[CELADON,RUSSET,PORCELAIN][t%3])
        g.place('harvest','crop_'+str(t),(.02,.0,1.12),NAMES[t],item=t,line=QUOTES[t],prop=rounded(g.pos((.36,.83,.103))))
        g.data['cues'].append(['market',rounded(g.pos((-.43,1.25,.43))),NAMES[t]])

def portal(p,width,height,k=0):
    with g.at(p,tag='city'):
        for sign in [-1,1]:
            u=sign*width/2
            plinth(u,0,height,.45,True)
            g.block((u,height*.5,0),(1.03,height,1.03),'pillar')
            g.spar((u,height-2.21,0),(u-sign*1.88,height-.5,0),.41,.39,RED)
            for j in range(3):
                g.box((u,height-1.07+j*.34,0),(1.36+j*.63,.27,.92+j*.62),[BRONZE,RED,TEAK][j])
            lantern((u-sign*1.06,height-3.19,.25),1.98,LIT,2,.6)
            lantern((u+sign*1.13,height-2.22,.42),1.46,JADE_FIRE if k==0 else CITRON,1,.34)
        g.box((0,height-.47,0),(width+4,.51,.72),RED)
        g.box((0,height-.83,0),(width+2.9,.14,.68),GOLD)
        wing((0,height,0),width+5.65,4.88,2.09,[JADE,PEACOCK][k%2],.33,.98)
        g.box((0,height-1.16,.46),(4.17,1.37,.28),GOLD)
        g.box((0,height-1.16,.62),(3.99,1.21,.12),DARK)
        g.data['cues'].append(['arch',rounded(g.pos((0,height-1.16,.697))),['万 灶 地 京','一 饭 相 逢','山 火 入 席'][k]])

def brazier(p,r=1):
    with g.at(p,tag='city'):
        g.lathe(ZERO,[(0,.35*r),(.18*r,.36*r),(.4*r,.29*r),(.7*r,.63*r),(.8*r,.62*r),(.75*r,0)],[BLACK,BRONZE,TEAK,GOLD,EMBER],12)
        for i in range(5):
            a=i*2.4
            g.lathe((.3*r*cos(a),.79*r,.3*r*sin(a)),[(0,.17*r),(.18*r,.21*r),((.3+.4*rand.random())*r,0)],EMBER,5)

def great_hearth():
    with g.at((-32,-198,-121),tag='hero'):
        g.place('stove','cook',(0,0,17.4),'千家铜灶',prop=rounded(g.pos((0,1.13,16.35))))
        # 炉膛剖面、蓄热石、铜箍、耳环与十二片承口莲瓣。
        g.lathe(ZERO,[(0,13.38),(.48,13.38),(.76,12.72),(1.37,12.56),(1.6,11.9),(4.85,11.78),(5.12,12.56),(5.63,12.76),(5.97,11.9),(5.99,0)],
                [BASALT,LIME,INDIGO,BRONZE,BASALT,BLACK,BRONZE,BLACK,EMBER],48)
        for i in range(24):
            a=i*tau/24
            with g.at((0,0,0),a,chunk=False):
                g.box((0,3.13,11.92),(1.92,2.48,.38),BLACK)
                g.box((0,3.15,12.134),(1.57,2.16,.08),EMBER)
                for j in [-1,0,1]:
                    g.spar((j*.56,2,12.267),(j*.44,4.18,12.267),.083,.1,BLACK)
                g.box((1.51,3.15,11.96),(.5,3.04,.83),BRONZE)
                g.oval((1.51,3.19,12.39),(.24,.24,.14),GOLD,7,3)
                g.spar((-1,7.14,9.94),(0,12.31,15.59),.46,.34,BRONZE)
                g.spar((1,7.14,9.94),(0,12.31,15.59),.46,.34,BRONZE)
        g.lathe(ZERO,[(5.98,7.34),(6.48,9.79),(8.34,12.51),(10.5,14.48),(12.25,15.68),(13.86,16.12),(14.44,16.54),(14.96,16.35),(15.08,15.54),(14.25,15.42),(13.62,14.65),(13.64,0)],
                [BRONZE,BLACK,(BRASS,0x7d4031),BRONZE,(BRASS,0x8d4436),BRONZE,GOLD,BRONZE,BLACK,BLACK,(COAL,0xffad48)],64)
        g.ring((0,12.63,0),15.89,.174,GOLD,56)
        g.ring((0,7.97,0),12.18,.18,BRONZE,48)
        for s in [-1,1]:
            with g.at((s*15.33,12.88,0),s*pi/2,chunk=False):
                for j in range(12):
                    a,b=pi*j/12,pi*(j+1)/12
                    g.spar((4*cos(a),5.29*sin(a),.74+2.4*sin(a)),(4*cos(b),5.29*sin(b),.74+2.4*sin(b)),.87,1.08,GOLD)
            for z in [-6,6]:
                g.block((s*5.93,6.98,z),(10.1,13.96,9.96),'hearth',True)
        g.block((0,6.95,0),(25.87,13.9,7.18),'hearth')
        g.block((0,6.95,0),(8.71,13.9,25.77),'hearth')
        for i in range(16):
            with g.at(yaw=i*tau/16,chunk=False):
                g.block((0,3,12.43),(5.13,6,1.45),'hearth')
        for i in range(17):
            a=i*2.4
            d=12*sqrt(i/17)
            food((d*cos(a),13.54,d*sin(a)),[0,4,2,5,7][i%5],1.12,False)
        # 前灶是供玩家操作的人体尺度工作面。
        counter((0,0,15.95),5.9,1.43,1.1,False)
        for x in [-2.31,2.32]:
            jars((x,1.1,15.89),.39,.89,CELADON)
            g.spar((x,1.6,15.89),(x+.25,2.53,16.1),.085,.09,HONEY)
            g.oval((x+.26,2.6,16.06),(.19,.28,.103),HONEY)
        g.lathe((0,1.1,15.92),[(0,.51),(.13,.79),(.21,.85),(.25,.7),(.2,0)],[BLACK,BRONZE,GOLD,EMBER],18)
        for s in [-1,1]:
            brazier((s*3.42,0,16),1.17)
            g.block((s*3.42,.48,16),(1.42,.96,1.42),'fire')
        for i in range(3):
            x=6.8*(i-1)
            g.data['volumes'].append(['steam',rounded(g.pos((x,14.2,0))),7.2,26+i*3])
        g.data['volumes'].append(['pot',rounded(g.pos((0,1.32,15.93))),.45,1.85])
        for j in [-1,1]:
            with g.at((j*23.5,0,-11.54),tag='hero'):
                g.lathe(ZERO,[(0,3.41),(2,3.3),(3,2.6),(26,2.4),(27,3.16),(28.31,3.33),(30,1.81),(32,1.7),(33,0)],
                        [BASALT,BRONZE,RED,GOLD,JADE,PEACOCK,CITRON,GOLD],12)
                for k in range(4):
                    wing((0,7+k*6.73,0),12.65-k*1.6,10.48-k*1.41,2.26,JADE,.61,1.05,False)
                    for sign in [-1,1]:
                        lantern((sign*3.2,4+k*6.73,2.5),2.42,LIT,2,1.37,False)
                g.block((0,13.5,0),(5.26,27,5.26),'tower',True)

def tables():
    for flank in [-1,1]:
        with g.at((-32+flank*10,-198,-96),pi/2,tag='city'):
            counter(ZERO,14.7,1.68,.82)
            for j in range(8):
                x=-6.17+j*1.75
                for side in [-1,1]:
                    z=side*1.52
                    bench((x,0,z),1.19,.59)
                    g.block((x,.244,z),(1.225,.488,.63),'bench')
                    index=len(g.data['seats'])
                    seat={'position':rounded(g.pos((x,.491,z))),'approach':rounded(g.pos((x,0,side*2.53))),
                          'serving':rounded(g.pos((x,.85,.48*side))),'yaw':round(g.yaw+(pi if side>0 else 0),6)}
                    g.data['seats'].append(seat)
                    g.place('seat','seat_%02d'%index,(x,0,side*2.17),'共灶长席',seat=index)
                    for rod in [-.025,.025]:
                        g.spar((x+.46+rod,.867,side*.68),(x+.34+rod,.867,side*.15),.022,.022,HONEY)
                    bowl((x-.52,.842,side*.43),.123,CELADON,8)
                if j%2==0:
                    jars((x,.846,0),.134,.36,PORCELAIN)
            for sign in [-1,1]:
                lamp_post((7.96*sign,0,0),3.6,CITRON,1,2)
            cable((-7.95,3.59,0),(7.95,3.59,0),.66,8)

def start_feast():
    # 毛坯位置。运行层 23_arch.gd 将首座牌楼、门柱及匾字一并前移到 Z 109.35。
    portal((-32,-228,99),10.7,7.16)
    portal((-32,-218,25.2),11.4,7.3,1)
    for idx,(x,y,z) in enumerate([(-28.18,-228,104.5),(-35.99,-228,90),(-28,-218,41),(-36,-218,34),(-28,-208,-24),(-36,-208,-40),(-28,-198,-86),(-36,-198,-86)]):
        stand((x,y,z),idx,-pi/2 if x>-32 else pi/2)
    for k in range(8):
        dish(k)
        with g.at(tag='obj_sample_'+str(k)):
            food(ZERO,k,.166)
    with g.at(tag='obj_offering'):
        lantern(ZERO,1.18,CITRON,2,.23,False)
    with g.at(tag='obj_latch'):
        for side in [-1,1]:
            plinth(5.73*side,0,3.04,.17)
            lantern((side*5.73,3.05,0),1.33,JADE_FIRE,1,0,False)
        for h in [.7,1.18]:
            cable((-5.73,h+.25,0),(5.73,h+.25,0),.25,9,False)
        for i in range(-4,5):
            x=i*1.15
            g.poly([(x-.19,1.24,0),(x+.19,1.24,0),(x+.12,.49,.04),(x,.4,.04),(x-.12,.49,.04)],TEAL if i%2 else SILK,FRONT)
            g.spar((x-.14,1.02,.017),(x+.14,1.02,.017),.03,.07,GOLD)
    great_hearth()
    tables()
    with g.at((-27.3,-228,124),tag='city'):
        counter(ZERO,2.8,1.32,.82,False)
        g.place('home_table','share',(-1.08,0,-1.67),'接引台 · 留一盏',prop=rounded(g.pos((0,.83,0))))
        jars((1,.83,.1),.27,.68,RUSSET)
        bowl((-.99,.83,.1),.28)
    with g.at((-32,-228,124),tag='city'):
        g.place('return','return',ZERO,'接引台 · 存退')
        for x in [-4.48,4.48]:
            lamp_post((x,0,3),4.61,JADE_FIRE,-1 if x>0 else 1,1)
        for r in [1.27,1.395,1.47]:
            g.ring((0,.009,0),r,.014,BRONZE if r<1.46 else JADE_FIRE,32)
        for a in range(8):
            with g.at(yaw=a*pi/4,chunk=False):
                g.poly([(-.15,.015,.88),(0,.015,1.19),(.15,.015,.88),(0,.015,.46)],GOLD,UP)
