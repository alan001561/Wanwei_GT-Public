"""四坊营造谱。每栋有独立街址、开间、屋脊、用途和临街器具。
门宽和进深均以实际墙皮计。所有室内都有真实后壁、顶、工作面与回头路。
"""
from h23_ways import *

# 名号、中心 X/Z、面宽、进深、首层高度、附楼层数、屋顶或构筑形式、标志物、转身
DESIGNS=[
 [
 ('洗藕舫',-58,89,14.4,12.6,5.25,0,'boat','oar',0),
 ('听米行',-10,90,15.8,11.4,5.67,1,'cross','weights',0),
 ('凝露井',13,89,11.6,12.9,5.83,0,'well','wells',0),
 ('补船寮',-108,90,17.3,13.1,4.4,0,'shed','repair',0),
 ('六瓮引泉',48,91,14.8,12,4.98,1,'boat','pipes',0),
 ('潮刻楼',88,92,13.6,13.6,6.34,3,'tower','bell',0),
 ('晒网连廊',-96,126,19.6,10,4.5,0,'cross','net',1),
 ('远客笺亭',-55,126,13.4,11.2,4.92,1,'well','post',1),
 ('鳞光鱼肆',17,125,16.7,13.2,5.4,0,'boat','fish',1)],
 [
 ('照铁铺',-61,21.7,15.1,9.3,5.8,0,'kiln','anvil',0),
 ('裂栗坊',-10,21.7,14.8,9.1,5.36,1,'cross','nut',0),
 ('椒红曲房',18,21.7,13,9.45,5.57,0,'shed','pepper',0),
 ('七孔烟楼',-93,21.2,12.5,8.9,7,2,'tower','chimney',0),
 ('铸勺监',46,21.9,13.1,9.75,6.5,1,'kiln','ladle',0),
 ('借火铺',87,21.65,14.55,9.6,4.45,0,'shed','lamp',0),
 ('砖印窑',106,21.43,12.4,9.27,5,0,'kiln','brick',0),
 ('木炭栈',-55,40.27,16.5,9.48,5.1,1,'shed','logs',1),
 ('百炼铜阁',8,40.45,17.5,9.3,5.64,2,'cross','coin',1)],
 [
 ('半盏茶斋',-61,-42.63,14.5,9.62,4.85,1,'garden','tea',0),
 ('听笋雨轩',-11,-42.87,15.3,9.64,5.32,0,'cross','bamboo',0),
 ('藏蜜阁',12,-42.61,12.62,9.3,5.96,1,'well','hive',0),
 ('露圃钟庭',-113,-42.32,13.3,10.3,5.62,0,'garden','gong',0),
 ('送风筝舍',-94,-42.54,13.7,9.48,4.47,0,'boat','kite',0),
 ('桑叶书院',43,-42.51,16.35,9.6,5.06,2,'cross','books',0),
 ('雨柿连檐',80,-42.16,15.4,9.86,5.28,0,'garden','fruit',0),
 ('春泥作',-55,-23.83,17.1,9.41,4.56,0,'shed','clay',1),
 ('映星花屋',13,-23.78,15.7,9.36,5.83,2,'tower','bloom',1)],
 [
 ('一人也开席',-65,-108,14.2,12.4,5.9,1,'cross','empty',0),
 ('八珍抄房',6,-105,16.9,12.1,5.26,0,'shed','recipe',0),
 ('百碗堂',80,-106,17.8,13.19,6.17,1,'garden','bowls',0),
 ('西宴鼓楼',-82,-129,14.93,13.3,6.61,3,'tower','drum',0),
 ('藏雪瓷库',0,-131,13.9,11.13,5.01,2,'well','porcelain',0),
 ('迎客云台',19,-130,14.12,14.08,6.02,0,'boat','cloud',0),
 ('茶汤公所',52,-129,17,14.71,5.84,2,'cross','kettle',0),
 ('金箸台',74,-130,13.62,14.07,6.56,1,'shed','chopsticks',0),
 ('东宴牌楼',92,-130,13.14,13.36,7.15,2,'tower','banner',0)]
]
TALES=[
 ('旧桨上的三圈水线','摆渡娘把旧桨削成洗藕板。第三圈水线正好比今年的井水高一掌。','扣响渡铃'),
 ('少半钱的秤砣','行里收米用足秤，分米却用这枚轻砣。余下半钱，是给背篓里睡着的孩子的。','复秤'),
 ('露瓮的缺口','最小一只露瓮漏水，十七年滴在同一块石上。第一朵井花就从凹处长了出来。','接一滴露'),
 ('翻面的铁砧','砧底的圆印来自第一口公锅。师傅翻过它，此后只打锅勺，不打兵刃。','试敲铁砧'),
 ('第一颗开口栗','第一颗爆开的栗子归添炭的人。空壳被串成风铃，挂满了炉边。','拨动栗铃'),
 ('绯红手印','酿曲师封坛时按下小女儿的掌纹。最右一坛的手印已经比她自己的大了。','揭开坛签'),
 ('杯中一线月','茶师不看时辰，只等水面映出石隙的弯月。今夜那弯月比平常早了半盏茶。','转杯映月'),
 ('劈开的竹尺','竹尺一边记笋高，一边记弟弟的身高。最后一个刻痕旁写着，明春回家。','量一节青笋'),
 ('空巢里的糖','冬天搬空的蜂巢里还留着一角蜜。养蜂人说，这是给春天第一只认路的蜂。','拾取巢蜡'),
 ('反扣的碗','桥断的那年，席主给未归的人反扣一只碗。桥修好后，这一席留给独行的客人。','把碗扶正'),
 ('被汤染黄的纸','纸上有八种笔迹，写的是同一锅汤。末行没写盐量，只写了问问同桌。','展开旧方'),
 ('补过的青瓷','这些碗从不同巷子送来，金缮的弧线拼在一起，是整座城走水的路线。','试合金缮')]
TRIMS=[(JADE,TEAL,JADE_FIRE,(ROCK,0x648695)),((TILE,0x75443e),SILK,LIT,(ROCK,0x935749)),((TILE,0x47746b),(CLOTH,0x8caa68),CITRON,(ROCK,0x828d76)),(PEACOCK,(CLOTH,0x982d3d),CITRON,(ROCK,0x93665b))]

def screen(p,w,h,lit=True,detail=True):
    x,y,z=p
    pane=PAPER if not lit else vary(LIT,.76)
    g.box(p,(w,h,.076),pane)
    for s in [-1,1]:
        g.box((x+s*w/2,y,z+.057),(.106,h+.17,.148),TEAK)
        g.box((x,y+s*h/2,z+.057),(w+.13,.099,.152),DARK)
    if detail:
        with g.at(tag='trim',chunk=False):
            count=max(3,int(w/.46))
            for j in range(1,count):
                u=x+w*(j/count-.5)
                g.box((u,y,z+.066),(.044,h,.052),TEAK)
            for sign in [-1,1]:
                g.box((x,y+sign*h*.31,z+.066),(w,.056,.063),TEAK)
            a=min(.37,h*.219)
            for i in range(4):
                u=i*pi/2
                g.spar((x+cos(u)*a,y+sin(u)*a,z+.136),(x-sin(u)*a,y+cos(u)*a,z+.136),.059,.053,HONEY)

def bell(p,s):
    g.lathe(p,[(-.6*s,.541*s),(-.56*s,.54*s),(-.38*s,.45*s),(.24*s,.41*s),(.48*s,.31*s),(.59*s,.12*s),(.67*s,.101*s)],
            [GOLD,BRONZE,BRONZE,BRONZE,GOLD,DARK],12)
    g.oval(add(p,(0,-.66*s,0)),(.102*s,.216*s,.111*s),TEAK)
    g.ring(add(p,(0,-.31*s,0)),.45*s,.035*s,GOLD,12)

def barrel(p,r,h,mat):
    g.lathe(p,[(0,r*.83),(.18*h,r*.97),(.5*h,r),(.84*h,r*.97),(h,r*.83),(h,0)],[mat,mat,mat,mat,HONEY],10)
    for t in [.19,.81]:
        g.ring(add(p,(0,h*t,0)),r*.985,r*.047,BLACK,10)

def reed(p,h,j):
    col=(LEAF,[0x499366,0x63854a,0x579356][j%3])
    for i in range(3):
        x,y,z=add(p,((i-1)*.23,0,.22*sin(i*4)))
        scale=h*(.73+.14*((i+j)%3))
        g.lathe((x,y,z),[(0,.068),(scale,.047)],col,5)
        for k in range(1,6):
            yy=y+k*scale*.155
            g.lathe((x,yy,z),[(0,.081),(.044,.078)],(LEAF,0xb1bb6c),5)
            if k>=3:
                a=k*1.523+i
                b=(x+.78*cos(a),yy+.31,z+.78*sin(a))
                g.spar((x,yy,z),b,.021,.022,col)
                sprig(b,.71,col,4,.138)

def scroll(p,r):
    x,y,z=p
    g.box((x,y,z),(.84*r,1.44*r,.04),PAPER)
    for s in [-1,1]:
        g.box((x,y+s*.76*r,z),(1.06*r,.12,.12),HONEY)
    for j in range(3):
        for i in range(6):
            a=x+(.19-.19*j)*r
            b=y+(.49-.18*i)*r
            g.box((a,b,z+.023),((.063+.06*rand.random())*r,.08*r,.008),DARK)
    g.box((x-.236*r,y-.524*r,z+.03),(.155*r,.133*r,.013),SILK)

def scale_bars(p):
    x,y,z=p
    g.lathe(p,[(0,.27),(.13,.18),(.23,.056),(1.14,.045),(1.19,.098)],BRONZE,9)
    g.spar((x-.91,y+.97,z),(x+.87,y+1.13,z),.063,.066,TEAK)
    for sign in [-1,1]:
        u=x+.73*sign
        height=y+.39+sign*.065
        for j in [-1,1]:
            g.spar((u,y+1.045+sign*.065,z),(u+j*.22,height+.09,z),.013,.014,GOLD)
        bowl((u,height,z),.24,BRONZE,9)
        if sign>0:
            food((u,height+.125,z),1,.151)
        else:
            g.lathe((u,height+.11,z),[(0,.14),(.22,.08),(.26,0)],BLACK,6)

def special_tool(p,j):
    """工作台手艺，十二段旧事各有可细看的原物。"""
    with g.at(p,tag='close',chunk=False):
        if j==0:
            for k in range(3):
                g.box((-.21,.048,.13*k),(.92,.053,.114),HONEY)
            g.spar((-1.29,.107,.08),(1.28,.107,.08),.16,.16,TEAK)
            for k in range(3):
                g.box((.25+.116*k,.19,.08),(.051,.018,.151),GOLD)
            food((-.94,.19,.13),0,.247)
        elif j==1:
            scale_bars(ZERO)
        elif j==2:
            jars((-.58,0,0),.465,.95,CELADON)
            g.lathe((.51,0,0),[(0,.49),(.15,.48),(.16,.41),(.148,0)],[BASALT,LIME,LAGOON],12)
            sprig((.57,.135,0),.39,(LEAF,0x64baa3),6)
            g.oval((.49,.51,0),(.06,.121,.05),JADE_FIRE)
        elif j==3:
            g.lathe(ZERO,[(0,.47),(.16,.47),(.35,.29),(.52,.38),(.62,.47)],BLACK,8,(1.2,.83))
            g.box((0,.654,0),(1.37,.19,.81),BLACK)
            g.ring((0,.758,0),.28,.013,BRONZE,18)
            g.spar((-.84,.083,.39),(1.18,.21,.48),.082,.091,HONEY)
            g.box((.8,.193,.44),(.32,.39,.35),BRONZE)
        elif j==4:
            basket((-.78,0,0),3,.43)
            for k in range(5):
                x=.41+.38*cos(k*tau/5)
                z=.33*sin(k*tau/5)
                g.spar((.41,1.51,0),(x,.41+.09*k,z),.014,.014,GOLD)
                food((x,.21+.09*k,z),3,.168,False)
            g.spar((.41,0,0),(.41,1.53,0),.059,.059,TEAK)
        elif j==5:
            for k in range(3):
                h=.69+.14*k
                x=k*.8-.8
                jars((x,0,-.07),.41,h,RUSSET)
                g.box((x,h-.036,-.07),(.5,.051,.47),SILK)
                g.oval((x,h*.57,.331),(.066+.016*k,.081+.014*k,.018),GOLD)
                for u in range(4):
                    g.oval((x+(u-1.5)*.051,h*.57+.115+.04*sin(u),.32),(.022,.04,.012),GOLD,5,3)
        elif j==6:
            for k in range(4):
                x=.75*cos(k*pi*.5)
                z=.38*sin(k*pi*.5)
                bowl((x,0,z),.221,PORCELAIN)
                g.lathe((x,.124,z),[(0,.18),(.005,0)],(FOOD,0x86ad59),12)
            jars(ZERO,.306,.66,CELADON)
            g.ring((0,.683,0),.154,.024,GOLD)
        elif j==7:
            g.box((0,.035,0),(2.41,.068,.18),HONEY)
            for u in range(22):
                g.box((u*.1-1.05,.078,0),(.014,.019,.079 if u%5 else .17),DARK)
            for x in [-.98,.79]:
                food((x,.0,.27),7,.208)
        elif j==8:
            for u in range(7):
                a=tau*u/6
                x,z=(0,0) if u==6 else (.64*cos(a),.391*sin(a))
                food((x,0,z),6,.21)
            jars((1.03,0,-.09),.278,.55,PORCELAIN)
        elif j==9:
            bowl((-.73,0,.02),.376,PORCELAIN)
            g.lathe((.49,0,0),[(0,.392),(.08,.374),(.21,.216),(.237,.105),(.278,.12),(.278,0)],CELADON,16)
            for x in [.94,1.01]:
                g.spar((x,0,.31),(x-.095,.035,-.32),.031,.034,HONEY)
        elif j==10:
            g.box((0,.039,0),(1.95,.078,1.012),PAPER)
            for i in range(8):
                for k in range(5):
                    g.box((.72-.21*i,.083,.24-.12*k),(.079,.01,.065+.05*rand.random()),DARK)
            g.ring((-.62,.093,.24),.23,.017,RUSSET)
            g.spar((1.08,.078,.33),(1.29,.15,-.37),.073,.065,BRONZE)
        else:
            for i in range(3):
                x=(i-1)*.81
                for k in range(1+i):
                    bowl((x,k*.143,-.04),.372,[CELADON,PORCELAIN,PEACOCK][i])
                    g.spar((x-.15,k*.143+.25,.299),(x,k*.143+.1,.17),.03,.04,GOLD)

def interior(j,w,d,h,trim):
    k=j//3
    g.box((0,h-.23,0),(w-.66,.26,d-.36),DARK,'ceiling',True)
    for x in [-w*.36,0,w*.36]:
        g.box((x,h-.43,0),(.26,.36,d-.4),TEAK)
    for z in [-d*.26,d*.21]:
        g.box((0,h-.59,z),(w-.5,.22,.29),RED)
    # 路径正中从门外一直到台前，不强制行走或读字。
    zz=-d*.5+1.58
    counter((0,0,zz),3.47,1.44,.864,False)
    special_tool((0,.864,zz),j)
    for sign in [-1,1]:
        x=sign*(w*.5-.97)
        g.block((x,1.3,-.11),(1.05,2.6,d*.56),'shelf')
        for tier in range(4):
            y=.17+.72*tier
            g.box((x,y,-.11),(1.12,.104,d*.56),TEAK)
            for m in range(4):
                z=(m-1.5)*d*.117
                kind=(j+m+tier)%5
                col=[CELADON,RUSSET,PORCELAIN,BRONZE,BLACK][kind]
                with g.at(tag='close',chunk=False):
                    if kind in [1,2]:
                        bowl((x,y+.052,z),.328,col,9)
                        bowl((x,y+.17,z),.319,col,9)
                    elif kind==0:
                        barrel((x,y+.052,z),.28,.54,RED)
                    else:
                        jars((x,y+.052,z),.267,.46+.12*(m%2),col,8)
        for step in [-1,1]:
            g.box((x,1.25,step*d*.276-.11),(.89,2.5,.084),HONEY)
        scroll((sign*1.45,2.79,-d*.5+.29),1.41)
        lantern((sign*(w*.5-2.56),h-2.41,d*.17),1.48,trim[2],j,.92)
    for j0 in range(4):
        u=d*.34-.27*j0
        g.box((0,.009,u),(2.91,.017,.22),trim[1] if j0 in [1,2] else BRONZE)
    g.data['volumes'].append(['indoor',rounded(g.pos((0,2.9,zz+.25))),.0,.0])
    title,line,verb=TALES[j]
    site=g.place('story','story_%02d'%j,(0,0,zz+1.64),title,story=j,line=line,verb=verb,prop=rounded(g.pos((-1.45,1.31,zz-.33))))
    g.data['stories'].append([site['id'],title,verb])
    g.data['lanterns'].append(rounded(g.pos((0,3.27,zz+1.03))))

def badge(code,p,trim):
    """临街物件随手艺变化，远处也以尺度和轮廓辨认。"""
    x,y,z=p
    with g.at(p,tag='city',chunk=False):
        if code in ['oar','repair','chopsticks','ladle']:
            for sign in [-1,1]:
                a=(sign*.59,0,0)
                b=(-sign*.69,2.69,.13)
                g.spar(a,b,.12,.13,HONEY)
                if code=='ladle':
                    g.oval(b,(.42,.52,.19),BRONZE,10)
                elif code!='chopsticks':
                    g.spar(b,add(b,(-sign*.32,.75,.03)),.136,.395,RED if code=='repair' else HONEY)
            if code=='repair':
                barrel((0,0,.43),.49,.73,TEAK)
        elif code in ['wells','clay','porcelain','post']:
            for j in range(3):
                jars(((j-1)*.68,0,.26*sin(j*2)),.38,.85+.49*(j==1),[CELADON,RUSSET,PORCELAIN][j])
            if code=='post': scroll((0,2.1,0),1.34)
        elif code in ['weights','nut','pepper','tea','recipe','bowls','empty']:
            g.box((0,.436,0),(1.93,.87,1.021),TEAK)
            g.box((0,.914,0),(2.06,.088,1.11),HONEY)
            if code=='weights':
                scale_bars((0,.96,0))
            elif code in ['nut','pepper','tea']:
                basket((0,.96,0),['nut','pepper','tea'].index(code)+3,.58)
            elif code=='recipe':
                scroll((0,1.91,.12),1.22)
            else:
                for i in [-1,0,1]:
                    for j in range(1+((i+1)*2 if code=='bowls' else 0)):
                        bowl((i*.64,.967+j*.125,0),.302,trim[0])
        elif code in ['net','fish','banner','fruit','cloud','kite']:
            for s in [-1,1]:
                g.spar((s,0,0),(s,3.32,0),.087,.087,TEAK)
            g.spar((-1.23,3.12,0),(1.23,3.12,0),.136,.14,GOLD)
            if code in ['net','fish']:
                for i in range(7):
                    u=-1+i/3
                    g.spar((u,3.15,0),(u*.78,1.02,.21),.026,.026,HONEY)
                    g.spar((-.98+i*.03,3.13-i*.35,i*.033),(.98-i*.03,3.13-i*.35,i*.033),.023,.023,HONEY)
                    if i%2:
                        g.oval((u,1.81+.5*sin(i),.21),(.164,.46,.095),CELADON)
            elif code=='fruit':
                for i in range(5):
                    u=-.84+i*.42
                    g.spar((u,3.14,0),(u,1.05,.14),.022,.022,HONEY)
                    for j in range(4):
                        g.oval((u,2.66-.42*j,.083),(.182,.136,.149),(FOOD,0xf47d33),6,3)
            else:
                r=1 if code=='kite' else .81
                g.poly([(0,3.11,0),(r,2.31,.087),(0,.67,.074),(-r,2.31,.087)],trim[1],FRONT)
                g.spar((-r,2.31,.097),(r,2.31,.097),.063,.073,GOLD)
                g.spar((0,.67,.084),(0,3.11,.094),.048,.062,GOLD)
                if code=='cloud':g.oval((0,2.09,.154),(.54,.21,.11),PAPER)
        elif code in ['bamboo','bloom','books','hive','lamp','kettle']:
            if code=='bamboo': reed(ZERO,4.3,2)
            if code=='bloom':
                jars(ZERO,.58,.99,CELADON)
                sprig((0,.88,0),1.36,(LEAF,0x8ab95c),9)
                for i in range(7):
                    g.oval((.57*cos(i*2.4),1.88+.17*sin(i),.46*sin(i*2.4)),(.162,.131,.172),(LEAF,0xfda9a8),6,3)
            if code=='books':
                for i in range(9):
                    g.box((.12*sin(i),.11+i*.202,0),(1.48,.18,.84),[PAPER,TEAL,TEAK][i%3])
            if code=='hive':
                for k in range(3):
                    barrel(((k-1)*.61,.0,.2*sin(k)),.38,1.19,HONEY)
            if code=='lamp':
                lamp_post(ZERO,3.53,EMBER,1,0)
            if code=='kettle':
                jars(ZERO,.81,1.37,BRONZE)
                g.spar((.51,.84,0),(1.26,1.38,0),.251,.23,GOLD)
        elif code in ['logs','brick','anvil','pipes','chimney']:
            for k in range(4):
                if code in ['pipes','chimney']:
                    g.lathe(((k-1.5)*.45,0,0),[(0,.2),(1.3+k*.51,.18),(1.5+k*.51,.23),(1.54+k*.51,0)],[BRONZE,GOLD,BLACK],7)
                elif code=='anvil':
                    g.box((0,.205+k*.37,0),(1.63-.21*min(k,3-k),.37,.81),BLACK if k<3 else BRONZE)
                elif code=='logs':
                    for j in range(4-k):
                        g.spar((((j-(3-k)/2)*.413),.221+k*.37,-.42),(((j-(3-k)/2)*.413),.221+k*.37,.48),.399,.394,TEAK)
                else:
                    for j in range(3):
                        g.box(((j-1)*.57+.11*(k%2),.14+.28*k,0),(.53,.249,.81),vary(BASALT,.96+j*.09))
        elif code in ['bell','gong','coin','drum']:
            g.spar((-1.13,3.08,0),(1.13,3.08,0),.16,.23,RED)
            for j in [-1,1]:plinth(j*.932,0,3.11,.14)
            if code=='bell':
                bell((0,1.8,0),1.74)
            else:
                for i in range(14):
                    a=tau*i/14
                    b=tau*(i+1)/14
                    p0=(.81*cos(a),1.92+.81*sin(a),0)
                    p1=(.81*cos(b),1.92+.81*sin(b),0)
                    g.spar(p0,p1,.16,.29,GOLD,FRONT)
                    g.poly([(0,1.92,0),p0,p1],PAPER if code=='drum' else BRONZE,FRONT)
                g.oval((0,1.92,.09),(.27,.27,.123),TEAK if code=='drum' else GOLD)
        else:
            raise ValueError(code)
        if code not in ['bamboo']:
            g.block((0,.86,.02),(2.12,1.72,1.16),'craft')

def headpiece(k,kind,w,d,h,roof,style):
    if kind=='kiln':
        g.lathe((0,h-.63,0),[(0,w*.39),(.8,w*.377),(3.01,w*.247),(4.26,w*.126),(8.6,w*.094),(9.2,w*.13),(9.62,w*.129),(9.81,w*.072),(9.7,0)],
                [BRONZE,BASALT,(ROCK,0x824433),BASALT,BLACK,BRONZE,LIME,EMBER],14,(1,.74))
        g.ring((0,h+4.63,0),w*.127,.151,BRONZE,16,(1,.74))
        g.data['volumes'].append(['steam',rounded(g.pos((0,h+9.1,0))),1.56,9.36])
        wing((0,h-.21,d*.36),w+2.04,d*.495,1.19,roof,.24,.66,False)
        return
    if kind=='garden':
        g.box((0,h+.06,0),(w-.17,.34,d-.18),MUD)
        for ii in range(13):
            u=(ii%7-3)*w*.123
            v=(-1 if ii<7 else 1)*d*.29
            if ii%4==2:
                reed((u,h+.18,v),3.2+rand.random()*1.66,ii)
            else:
                sprig((u,h+.18,v),1.28+1.74*rand.random(),(LEAF,[0x7f993f,0x4c9769,0xcea04c][ii%3]),9)
        wing((0,h+.34,d*.39),w+1.64,3.1,1.8,roof,.3,.56,False)
        return
    if kind=='well':
        g.lathe((0,h,0),[(0,w*.55),(.29,w*.54),(1.87,w*.31),(2.13,w*.36),(3.86,w*.18),(4.17,w*.081),(5.21,.01)],
                [BRONZE,roof,GOLD,roof,BRONZE,GOLD],8,(1,d/w),pi/8)
        for i in range(8):
            a=i*pi/4+pi/8
            g.spar((cos(a)*w*.55,h+.16,sin(a)*d*.55),(cos(a)*w*.11,h+4.02,sin(a)*d*.11),.11,.13,GOLD)
        g.oval((0,h+4.77,0),(.27,.44,.27),CITRON,8,4)
        return
    if kind=='shed':
        width=w*.53
        for sign in [-1,1]:
            wing((sign*w*.25,h,0),width+1.21,d+1.72,1.71+.21*sign,roof,.32,.4,False)
        return
    if kind=='cross':
        with g.at((w*.143,h+.76,0),pi/2,chunk=False):
            wing(ZERO,d+2.56,w*.482,3.14,roof,.43,.71,False)
    wing((0,h,0),w+2.34,d+1.92,w*(.244 if kind=='tower' else .167),roof,.46 if kind=='boat' else .38,1.53 if kind=='boat' else .82,style)
    if kind=='tower':
        g.lathe((0,h+w*.238,0),[(0,.4),(.74,.4),(1.62,.12),(1.85,.43),(2.27,.34),(3.46,0)],[GOLD,BRONZE,GOLD,LIT,GOLD],8)

def house(k,i,record):
    name,x,z,w,d,h,upper,style,goods,rev=record
    y=TIERS[k][2]
    yaw=pi if rev else 0
    live=i<3
    trim=TRIMS[k]
    roof,col,light,wall=trim
    if i%3==2:
        roof=vary(roof,1.22)
    if i%2==1:
        wall=vary(wall,.846)
    uid='23_hearth_house_%02d'%(k*9+i)
    with g.at((x,y,z),yaw,tag='city'):
        front=d*.5
        door=3.48 if k!=3 else 4.01
        opening_height=3.67 if k!=3 else 4.04
        rec=dict(id=uid,name=name,level=k,position=[x,y,z],width=w,depth=d,inside=live,form=style,trade=goods,azimuth=yaw,door=0)
        if live:
            rec.update(door=door,height=opening_height,inside_anchor='23_hearth_story_%02d'%(k*3+i))
            # 三面厚墙、两段门颊及单独的过梁。遮挡盒都放在实墙里。
            g.box((0,h/2,-front+.14),(w,h,.28),wall,'wall',True)
            for s in [-1,1]:
                g.box((s*(w*.5-.139),h/2,0),(.278,h,d-.42),wall,'wall',True)
                g.box((s*(w+door)*.25,h*.5,front-.14),((w-door)*.5,h,.28),wall,'wall',True)
                plinth(s*(door*.5+.21),front+.12,opening_height+.12,.183,True)
                g.block((s*(door*.5+.21),opening_height*.5,front+.12),(.41,opening_height,.393),'pillar')
                for t in range(3):
                    g.box((s*(door*.5+.64+t*.174),opening_height-.35+t*.14,front+.366),(1.22+t*.21,.154,.86),TEAK if t==0 else BRONZE)
            g.box((0,(h+opening_height)*.5,front-.14),(door,h-opening_height,.28),RED,'lintel',True)
            interior(k*3+i,w,d,h,trim)
            pt=rounded(g.pos((0,0,front+.72)))
            street=[x,y,LANES[k] if k!=3 else -88.3]
            origin=rounded(g.pos((0,0,-front+3.22)))
            route(name,[street,pt,origin],'indoor',door)
            rec.update(approach=pt,desk=origin,street=street)
        else:
            g.box((0,h*.5,0),(w,h,d),wall,'building',True)
            for sign in [-1,1]:
                sx=sign*1.09
                g.box((sx,1.79,front+.064),(2.09,3.58,.12),TEAK)
                screen((sx,2.38,front+.13),1.44,1.79,False,True)
                g.oval((sx*.32,1.33,front+.234),(.093,.116,.065),BRONZE,7,3)
            g.box((0,3.73,front+.32),(5.1,.23,.78),HONEY)
        g.data['buildings'].append(rec)
        for sign in [-1,1]:
            near=sign*(w*.5-.38)
            for v in [-front+.25,front-.13]:
                plinth(near,v,h,.268,k in [1,3])
                g.box((near,h-.56,v),(1.15,.34,1.03),RED)
            screen((sign*(w*.25+.7),h*.471,front+.061),max(1.5,w*.35-1.04),h*.376,True,i<6)
            if live:
                screen((sign*(w*.25+.7),h*.471,front-.312),max(1.5,w*.35-1.04),h*.376,True,False)
            for u in [-1,1]:
                with g.at((sign*w*.503,0,d*u*.213),sign*pi/2,chunk=False):
                    screen((0,h*.558,0),d*.32,h*.28,i%2==0,False)
            if not live or sign==1:
                lantern((sign*(w*.5-1.06),h-2.33,front+.71),1.42,light if i%2 else LIT,k+i,.89,live)
            if live:
                for u in [0,1]:
                    # 布帘退至门框外，净高和视线不受影响。
                    q=sign*(door*.5+.42+u*.59)
                    g.poly([(q-.274,opening_height-.15,front+.612),(q+.274,opening_height-.15,front+.612),(q+.255,2.23+.16*u,front+.754),(q-.255,2.17+.16*u,front+.754)],col,FRONT)
                    g.spar((q-.243,2.43+.16*u,front+.75),(q+.243,2.49+.16*u,front+.75),.03,.054,GOLD)
        # 实心梁与瓦背之间不留开缝。
        g.box((0,h-.02,0),(w+.6,.31,d+.56),TEAK,'roof',True)
        g.box((0,h-.45,front+.13),(w+.78,.21,.45),BRONZE)
        g.box((0,h-.154,front+.32),(w+1.19,.28,.49),RED)
        sign_y=min(h-.69,opening_height+.47)
        g.box((0,sign_y,front+.57),(3.76,1.03,.22),GOLD)
        g.box((0,sign_y,front+.686),(3.56,.861,.071),DARK)
        g.data['cues'].append(['shop',rounded(g.pos((0,sign_y,front+.747))),name,yaw])
        badge(goods,(-w*.5+1.84,0,front+.89),trim)
        full=h
        sw,sd=w,d
        for j in range(upper):
            ups=3.22 if style!='tower' else 4.51
            wing((0,full+.044,0),sw+2.22,sd+1.85,1.84,roof,.46,.61,False)
            sw*=.818 if style=='tower' else .783
            sd*=.857
            g.box((0,full+ups*.5,0),(sw,ups,sd),TEAK,'upper',True)
            for sign in [-1,1]:
                g.box((sign*(sw*.5-.1),full+ups*.5,0),(.22,ups,sd+.52),RED)
                for u in [-1,1]:
                    screen((u*sw*.244,full+ups*.633,sign*(sd*.5+.051)),sw*.39,ups*.381,True,False)
                if style=='tower':
                    lantern((sign*sw*.44,full+.85,sd*.5+.32),2.06,LIT,j,2.17,False)
            full+=ups
        headpiece(k,style,sw,sd,full,roof,live)
    if not live:
        return
    # 门前悬挂一组本坊颜色的短笺。
    with g.at((x,y,z),yaw,tag='trim'):
        for side in [-1,1]:
            for j in range(5):
                u=side*(w*.5-.73-j*.66)
                g.box((u,h-.694,front+.29),(.34,.34,.148),col)
                g.oval((u,h-.69,front+.379),(.078,.078,.024),GOLD,6,3)

def houses():
    assert len({b[0] for w in DESIGNS for b in w})==36
    assert len({b[8] for w in DESIGNS for b in w})==36
    for k,d in enumerate(DESIGNS):
        for i,item in enumerate(d):
            house(k,i,item)

