"""可读痕迹与可使用的物件相邻。每件故事都带可辨的器物和不同的手艺。"""
def local_stations():
    for s in (-1,1):
        i=0 if s<0 else 1
        press=(s*16.25,0,-81.6)
        station('press_'+str(i),'press',press,'琥日木榨' if s<0 else '月返木榨')
        hull('木榨承重架',add(press,(0,1.339,.15)),(2.42,2.678,1.91))
        hull('接汁碗',add(press,(0,.18,1.098)),(.624,.36,.624))
        for j,v in enumerate(((s*21.83,0,-89.66),(s*15.83,UPPER,-90.58))):
            n=i*2+j
            station('vat_'+str(n),'vat',v,['背阴石槽','树脂暖阁','泉眼瓮房','晚照风台'][n])
            hull('陶瓮'+str(n),add(v,(0,.763,0)),(1.28,1.526,1.28))
    station('feast','serve',(-6.2,0,-3.89),'分杯长案')
    hull('长案',(-6.2,.416,-3.89),(3.72,.832,1.578))
    station('return','return',(0,0,7),'归途石')
    station('spice_1','spice',(-19.55,0,13),'岩蜜灶')
    station('loom','loom',(19.55,0,13),'染旗机')
    station('spice_3','spice',(-13.8,DEEP,-21.4),'引泉臼')
    station('spice_2','spice',(13.8,DEEP,-21.4),'盐焙盘')
    for p in [(-19.55,0,13),(19.55,0,13),(-13.8,DEEP,-21.4),(13.8,DEEP,-21.4)]:
        hull('手艺台',add(p,(0,.54,0)),(2.29,1.08,1.52))
    story('lid',(-8.7,0,-94.3),'缺耳的压石','压石缺了一耳。旧麻绳换成了新藤，榨坊又能压下今秋第一篮。')
    story('shadow',(-20.8,UPPER,-96.72),'两道蜜线','老窖工把第一年的液面划在坛腹。上面那道，是女儿接手后的第一窖。')
    story('birds',(8.9,0,-93.1),'被啄开的封口','泥面上那三点爪印比指尖还浅。后来，每次封坛，窗边总会多留一串。')
    story('wind',(20.4,UPPER,-96.72),'无声的风铎','铜舌裹了软布。夜里送醋的人，从此不再把睡在楼下的帮工吵醒。')
    story('scoop',(-31.2,0,16.7),'两柄木勺','短勺被握得光亮。一大一小两个人，一直在同一口锅前试甜味。')
    story('thread',(31.2,0,15.9),'桥绳的余线','粗藤先去修桥，卸下的短线染紫，捻成每家席上的一面小旗。')
    story('flow',(-23.62,DEEP,-22.6),'石上的旧水线','水线一年比一年低。守泉人把水槽拐了半圈，省下的水够添三坛醋。')
    story('mend',(23.77,DEEP,-22.88),'鱼骨补缝','新瓮会响，旧瓮会唱。两道鱼骨形铜扣把那一道裂声也留了下来。')
    story('rain',(-9.32,0,-4.18),'无人收的雨斗','屋檐那头还在漏。等远行人回来，接满的头一斗水正好洗杯。')
    story('seed',(8.15,0,-4.69),'刻着种粒的小凳','每吃一串便刻下一个点。今年这个位置的小客人刚好又长高了一指。')
    story('reed',(-11.5,DEEP,-48.6),'打弯的引水笛','最干的那一年，竹管弯向了新栽的小藤。溪水回来后，管子还在唱。')
    story('ferry',(12.42,DEEP,-48.4),'渡篮的旧缆','双峡没有藤桥时，一篮熟果要坐两趟缆。旧缆早已卸下，篮底还带着果香。')

def bench(m,o,w=2.15,d=1.28,h=.72):
    for x in (-1,1):
        for z in (-1,1):
            a=add(o,(x*(w/2-.134),0,z*(d/2-.133)))
            m.beam(a,add(a,(0,h-.035,0)),.112,.124,ROOT)
    for j in range(4):
        z=.25*d*(j-1.5)
        m.beam(add(o,(-w/2,h-.058,z)),add(o,(w/2,h-.058,z)),d*.25,.116,OAK,WOOD,.014)

def loom(m,o):
    bench(m,o)
    for s in (-1,1):
        m.beam(add(o,(s*.86,.72,-.38)),add(o,(s*.86,2.48,-.54)),.127,.127,ASH)
    m.tube([add(o,(-1.01,2.32,-.47)),add(o,(1.01,2.32,-.47))],.098,ROOT,BARK,10)
    m.tube([add(o,(-1.01,.824,.448)),add(o,(1.01,.824,.448))],.089,ROOT,BARK,10)
    for i in range(21):
        x=(i-10)*.069
        pts=[add(o,(x,2.366,-.4)),add(o,(x,1.67,-.078)),add(o,(x,.84,.492))]
        m.tube(pts,.0095,PALE,CLOTH,4)
        if i>0:
            colors=[SEAL,'a7525f','a64555','7e4555','c9955d']
            m.quad(add(pts[1],(-.069,0,.008)),add(pts[1],(0,0,.008)),add(pts[2],(0,0,.008)),add(pts[2],(-.069,0,.008)),colors[i%5],CLOTH,Z)
    m.beam(add(o,(-.86,1.475,.145)),add(o,(.87,1.475,.145)),.065,.065,BRASS,COPPER)

def hand_works():
    local_stations()
    m=Form('workrooms')
    loom(m,(19.55,0,13))
    for i,p in enumerate([(-19.55,0,13),(-13.8,DEEP,-21.4),(13.8,DEEP,-21.4)]):
        m.lathe(p,[(0,.85),(.165,.864),(.26,.78),(.76,.73),(.83,.878),(.95,.85),(.987,.61),(.823,.46),(.69,0)],(OXIDE,JADE,SHALE)[i],STONE,21,.027,7,oval=.875)
        m.hoop(add(p,(0,.815,0)),.84,.032,BRASS,COPPER,22,5,.875)
        m.lathe(add(p,(0,.912,0)),[(0,.568),(.009,.39),(.01,.002)],[SUN,'509998',BONE][i],[NECTAR,WATER,CORK][i],20,oval=.86)
        if i==0:
            for j in (-1,1):m.tube([add(p,(j*.728,0,0)),add(p,(j*.795,2.08,0))],.083,ROOT,BARK,8)
            m.tube([add(p,(-.86,2.01,0)),add(p,(.86,2.01,0))],.089,ROOT,BARK,8)
            for j in range(5):
                m.drop(add(p,(-.46+.23*j,1.86-.072*cos(j*2),0)),(.137,.216,.148),SUN,GLASS,n=8,q=5,lean=-.21)
        if i==1:
            m.tube([add(p,(-.71,0,-.64)),add(p,(-.71,1.68,-.64)),add(p,(0,1.54,-.04))],.116,SAGE,BARK,n=9)
            m.tube([add(p,(0,1.52,-.04)),add(p,(.12,1.32,.08)),add(p,(.134,.904,.126))],.05,'a4d7c5',STREAM,n=7)
            m.leaf(add(p,(0,.944,.05)),add(p,(.345,.956,-.12)),(.4,.12,.29),.122,MINT)
        if i==2:
            for j in range(19):
                m.drop(add(p,polar(2.4*j,.111*sqrt(j),.946+.09*cos(j*.17))),(.128,.111,.102),BONE,CORK,6,4)
        lamp(add(p,(0,2.07,0)),1.12,5.86,'ffc47b' if i!=1 else '8edfcc')
    # 归途石嵌地，不挡三米进出线。
    m.lathe((0,.009,7),[(0,1.251),(.008,1.15),(.009,.003)],TEAL,GLAZE,40,.019,8)
    for r in (.79,1.081,1.19):m.hoop((0,.029,7),r,.021,BRASS,COPPER,40)
    for sign in (-1,1):
        m.leaf((0,.042,7.535),(sign*.43,.054,6.552),(.89,0,.1),.23,PALE,.022,INLAY)
    for i in range(3):m.drop((0,.058,6.75+.18*i),(.075,.024,.082),LEMON,GLASS,n=8,q=4)
    yield m
    m=Form('traces')
    for token,o,title,line in DOC['stories']:
        q=lambda x,y,z:add(o,(x,y,z))
        hull(title,q(0,.455,0),(1.78,.91,1.14))
        if token=='lid':
            m.lathe(o,[(0,.77),(.14,.71),(.52,.656),(.65,.51),(.69,.018)],SLATE,STONE,15,.095)
            m.tube([q(-.56,.61,0),q(-.46,1.,0),q(-.21,.98,0),q(-.15,.66,0)],.094,JADE,STONE,7)
            m.tube([q(.271,.67,0),q(.32,.793,0)],.088,JADE,STONE,7)
            spiral(m,q(0,.22,0),.702,.185,3,.025,n=38)
        elif token in ['shadow','birds','mend']:
            jar(m,o,1.47,[OXIDE,'515865',CERAMIC][['shadow','birds','mend'].index(token)])
            if token=='shadow':
                for i in range(2):
                    for j in range(3):
                        m.tube([q(-.129+.083*j,.686+i*.2,.638),q(-.108+.083*j,.772+i*.2,.639)],.016,BONE,INLAY,5)
            elif token=='birds':
                for j in range(3):
                    m.tube([q(0,1.594,.012),q(.087*(j-1),1.591,.162)],.015,DARK,CORK,5)
                for i in range(8):m.drop(q(.425+.122*cos(i*2.45),.096+i*.054,.393+.112*sin(i*2.45)),(.072,.079,.082),VIOLET,BERRY,7,5)
            else:
                m.tube([q(.11*sin(j*1.75),.25+j*.126,.472+.174*sin(j*.276)) for j in range(9)],.029,DARK,CORK,5)
                for i in range(5):
                    m.tube([q(-.161,.467+i*.14,.58),q(.011,.414+i*.14,.663),q(.182,.467+i*.14,.587)],.024,GOLD,COPPER,5)
        elif token=='wind':
            for i in (-1,1):m.beam(q(i*.8,0,0),q(i*.8,2.47,0),.114,.128,ASH)
            m.beam(q(-.97,2.435,0),q(.97,2.435,0),.146,.147,PINE)
            m.tube([q(0,2.4,0),q(0,1.72,0)],.036,RATTAN,CORK,n=5)
            m.lathe(q(0,1,0),[(0,.526),(.174,.37),(.554,.292),(.767,.09),(.797,.001)],BRASS,COPPER,18,.053,7)
            m.drop(q(0,.961,0),(.112,.137,.114),DARK,WOOD)
            spiral(m,q(0,.85,0),.122,.189,4,.036,SEAL,CLOTH,34)
        elif token=='scoop':
            bench(m,o,1.656,.974,.58)
            m.lathe(q(0,.58,0),[(0,.342),(.24,.446),(.384,.449),(.366,.397),(.067,.262),(.062,.001)],ASH,WOOD)
            for i in (-1,1):
                m.tube([q(.174*i,.814,.106*i),q(i*(.57+.16*i),1.55+.28*i,.199*i)],.039,PINE,WOOD,n=6)
                m.drop(q(.174*i,.814,.106*i),(.159,.193,.072),PINE,WOOD,8,5)
        elif token=='thread':
            bench(m,o,1.68,1.,.61)
            for i in range(4):
                a=q(-.59+i*.396,.611,.15*cos(i*3))
                m.lathe(a,[(0,.181),(.059,.181),(.06,.078),(.541,.078),(.543,.181),(.594,.181),(.601,0)],PINE,WOOD,12)
                spiral(m,add(a,(0,.082,0)),.142,.418,9,.033,[VIOLET,SEAL,TEAL,LILAC][i],CLOTH,80)
        elif token in ['flow','reed']:
            for s in (-1,1):m.tube([q(s*.66,0,0),q(s*.66,.964+.19*s,0)],.12,ROOT,BARK,8)
            path=sample_curve([q(-.86,.96,0),q(-.456,.897,.065),q(.028,1.186,-.102),q(.831,1.25,0)],4)
            m.tube(path,.171,'96925b',BARK,10,rib=.029)
            for j in (2,6,9):
                a=path[j]
                m.tube([add(a,(-.035,0,0)),add(a,(.035,0,0))],.185,BRASS,COPPER,10)
            if token=='flow':
                m.drop(q(0,.45,-.28),(.71,.63,.266),SLATE,STONE,9,6)
                for j in range(3):m.tube([q(-.504,.45+.115*j,-.035),q(.5,.45+.115*j,-.045)],.013,PALE,INLAY,5)
            else:
                for j in range(3):m.drop(q(-.176+j*.17,1.169,.113),(.042,.041,.033),DARK,CORK,7,4)
        elif token=='seed':
            bench(m,o,1.257,.842,.493)
            cup(m,q(.243,.494,0))
            for j in range(8):m.drop(q(-.409+j*.094,.499,.227),(.022,.011,.03),BRASS,INLAY,6,4)
            for sign in (-1,1):m.tube([q(.462*sign,.451,-.269),q(.507*sign,1.02,-.32)],.057,ROOT,BARK,n=7)
            m.beam(q(-.574,.905,-.31),q(.574,.905,-.31),.083,.169,OAK)
        else:
            m.lathe(o,[(0,.352),(.16,.39),(.70,.542),(.738,.542),(.734,.486),(.129,.339),(.065,0)],OAK,WOOD,n=18,oval=.789)
            for j in range(7):m.hoop(q(0,.127+.094*j,0),.395+.027*j,.025,RATTAN,CORK,18,4,.789)
            if token=='rain':
                m.lathe(q(0,.639,0),[(0,.453),(.005,.001)],TEAL,WATER,n=20,oval=.79)
                m.tube([q(-.514,0,-.456),q(-.515,1.89,-.48),q(0,1.818,.0)],.074,ROOT,BARK,n=7)
            else:
                m.tube([q(.521*cos(j*pi/16),.687+.74*sin(j*pi/16),0) for j in range(17)],.038,PINE,CORK,n=6)
                spiral(m,q(.558,.06,.22),.232,.357,5,.039,n=76)
    yield m
