"""麦乡聚落。建筑正门朝局部 +Z，地坪在 0，结构外包络 8×7 米。"""
from oven_form import *
from oven_kit import tiles

def house(key,title,style):
    start(key,title,'窑居')
    render=[(CLAY,'d7915c'),(CLAY,'cbb18a'),(CLAY,'b35431')][style]
    size=3.5
    # 砌脚、夯筑墙和外露竖枋。两面侧墙均真正留窗洞。
    for side in (-1,1):
        x=side*3.83
        for y,h,m in ((.407,.814,GRANITE),(1.072,.523,render),(3.327,1.143,render)):
            block((x,y,0),(.34,h,7),m,.038)
        for z in (-2.54,0,2.54):
            block((x,2.046,z),(.335,1.429,1.886 if z else 1.124),render,.018)
        for z in (-1.082,1.082):
            for y in (1.332,2.749):
                block((x,y,z),(.476,.151,1.277),BEAM)
            for i in (-1,0,1):
                block((x,2.01,z+.342*i),(.094,1.401,.059),BEAM,.007)
        for z in (-3.314,-.021,3.322):
            block((side*3.816,1.944,z),(.422,3.88,.403),BEAM,.032)
            for y in (.431,3.431):block((side*3.816,y,z),(.463,.191,.433),OAK)
        # 门厅边墙
        block((side*2.577,1.952,3.332),(2.464,3.899,.333),render,.03)
        tiles(min(1.371*side,3.935*side),max(1.371*side,3.935*side),0,.834,3.339,.399,.281)
        block((side*1.489,1.746,3.342),(.283,3.492,.493),BEAM,.038)
        block((side*1.494,.301,3.345),(.418,.602,.512),GRANITE,.049)
        block((side*1.496,3.409,3.347),(.496,.375,.604),CEDAR)
        for j in range(4):
            block((side*(1.956+j*.422),1.897,3.519),(.17,.17,.061),MILK,.018,basis=((.707,.707,0),(-.707,.707,0),Z))
        if style==2:
            # 静置的陶烟道从地面贴墙贯入屋顶
            spin((side*3.22,0,-2.62),[(.49,0),(.481,.81),(.393,1.243),(.378,5.341),(.48,5.433),(.464,5.711),(.31,5.721),(.302,5.421)],[GRANITE,KILN,TILE,KILN,TERRA,BRONZE,ASH],12)
    block((0,1.947,-3.321),(7.70,3.893,.353),render,.026)
    block((0,3.677,3.344),(3.021,.451,.364),CEDAR,.025)
    for z in (-3.421,3.421):
        block((0,3.842,z),(8.419,.211,.434),BEAM)
    # 屋内斜撑和门上三枚麦粒
    for x in (-2.951,0,2.951):
        block((x,3.658,0),(.22,.322,6.751),BEAM)
    for x in (-1.799,1.799):
        beam((x,3.614,3.605),(x*1.42,2.77,3.61),.188,.184,OAK)
    for i in range(3):
        j=i-1
        ellipse((.187*j,3.689,3.627),(.111,.171,.066),GOLD,8,4)
    block((0,.063,3.348),(2.681,.126,.587),GRANITE,.023)
    for x in (-2.741,2.741):
        block((x,2.719,3.544),(1.327,.084,.158),OAK)
        cloth_panel((x-.539,2.685,3.586),(x+.539,2.685,3.586),.653,[TEAL,RUST,TEAL][style],8,.21)
    end()

def house_roof(key,title,kind):
    start(key,title,'窑居')
    mat=[TILE,DRY,(CLAY,'765356')][kind]
    if kind<2:
        top=6.294 if kind==0 else 6.827
        for s in (-1,1):
            for z in (-3.53,3.53):
                face([(0,top-.091,z),(s*4,3.807,z),(0,3.811,z)],(CLAY,'965436') if not kind else (CLAY,'d39960'),Z if z>0 else mul(Z,-1))
                beam((s*4.527,3.698,z),(0,top,z),.26,.227,BEAM)
                beam((0,3.847,z),(s*1.65,top-1.047,z),.178,.238,BOARD)
                if s>0:block((0,(top+3.888)*.5,z),(.207,top-3.888,.232),CEDAR)
            for z in (-4.012,-2,0,2,4.012):
                beam((s*4.569,3.687,z),(0,top,z),.236,.224,BEAM)
            beam((0,top+.121,0),(s*4.544,3.842,0),.201,8.553,tint(mat,.63))
            for j in range(32):
                z=(j-15.5)*.268
                finish=(s*4.578,3.915+R.uniform(-.03,.031),z)
                tube((0,top+.174,z),finish,.151,tint(mat,R.uniform(.87,1.147)),.153,steps=7)
                if not kind:
                    tube(finish,add(finish,(s*.052,-.026,0)),.105,TERRA,.089,7)
            if kind:
                for f in (.23,.567,.856):
                    block((s*f*4.55,top*(1-f)+f*3.853+.31,0),(.112,.103,8.688),OAK)
        tube((0,top+.292,-4.466),(0,top+.292,4.543),.242,COPPER if not kind else BEAM,steps=12)
        for z in (-4.545,4.545):ellipse((0,top+.325,z),(.245,.29,.211),GOLD,10,5)
    else:
        # 三层错搭弧瓦，山墙用拱顶封口
        for s in (-1,1):
            z=3.481*s
            for j in range(14):
                a=j*pi/14;b=(j+1)*pi/14
                face([(0,3.749,z),(4*cos(a),3.749+2.276*sin(a),z),(4*cos(b),3.749+2.276*sin(b),z)],KILN,mul(Z,s))
        for j in range(24):
            a=j*pi/24;b=(j+1)*pi/24
            p=(4.341*cos(a),3.834+2.344*sin(a),0)
            q=(4.341*cos(b),3.834+2.344*sin(b),0)
            beam(p,q,.198,8.182,tint(TILE,.71))
            for k in range(4):
                z=(k-1.5)*2.057
                beam(add(p,(0,.114,z)),add(q,(0,.114,z)),.121,2.039,tint(mat,R.uniform(.86,1.225)),.011)
            for s in (-1,1):
                beam(add(p,(0,.007,4.063*s)),add(q,(0,.007,4.063*s)),.362,.307,TERRA if j%2 else KILN)
        for i in (-1,1):
            hoop((0,4.779,i*3.537),.622,.102,GOLD,Z,18,6)
            wheel((0,4.779,i*3.554),.586,BEAM,.125,8)
    end()

def cart():
    start('cart','双轮谷车与补丁帆布','陈设')
    for s in (-1,1):
        wheel((0,.531,.625*s),.525,OAK,.093,12)
        beam((-1.104,.631,.392*s),(2.053,.843,.297*s),.082,.102,BEAM)
        block((-.748,.283,.31*s),(.132,.566,.088),CEDAR)
    tube((0,.539,-.714),(0,.539,.714),.092,BEAM,steps=8)
    for j in range(5):
        block((0,.647,(j-2)*.183),(1.965,.122,.179),tint(OAK,R.uniform(.86,1.08)))
    for s in (-1,1):
        for y in (.768,.938):
            block((s*.919,y,0),(.074,.148,.96),CEDAR)
            block((0,y,s*.46),(1.82,.143,.073),OAK)
        for x in (-.826,.826):
            block((x,1.211,.497*s),(.076,1.336,.085),BEAM)
            rivet((x,.92,.541*s),.018)
    for x in (-.533,.178,.521):
        r=.321 if x<0 else .246
        spin((x,.681,-.031),[(.04,0),(r,.089),(r*1.127,.348),(r*.829,.611),(.112,.784),(.139,.831)],CLOTH,10,rough=.07)
        hoop((x,1.351,-.031),.198,.023,RUST,steps=10)
    for i in range(10):
        f=i/10;g=(i+1)/10
        y=1.919+.213*sin(pi*f)
        h=1.919+.213*sin(pi*g)
        face([(-1.05,y,-.763+1.51*f),(1.057,y,-.763+1.51*f),(1.057,h,-.763+1.51*g),(-1.05,h,-.763+1.51*g)],TEAL,Y)
    cloth_panel((-1.051,1.921,.745),(1.056,1.921,.745),.293,TEAL,12,.74)
    end()

def rotor():
    # 风从南北狭口进出。双抱箍、两层榫圈、卷帆和毂齿共用一个局部 Z 轴。
    start('sails','十二帆穿峡风轮','奇观')
    for side in (-1,1):
        z=1.018*side
        for i in range(36):
            a=TAU*i/36;b=TAU*(i+1)/36
            for r,mat in ((8.893,CEDAR),(16.422,BEAM)):
                arch_segment((0,0,z),r-.234,r+.251,a+.002,b-.002,.373,tint(mat,R.uniform(.85,1.19)))
            if i%3==0:
                rivet((16.431*cos(a),16.431*sin(a),z),.178)
        hoop((0,0,z),16.722,.071,GOLD,Z,steps=48,cuts=5)
        hoop((0,0,z),3.421,.186,COPPER,Z,steps=36,cuts=6)
    for i in range(12):
        a=TAU*i/12
        u=(cos(a),sin(a),0)
        v=(-sin(a),cos(a),0)
        def at(x,y,z=0):return add(mul(u,x),add(mul(v,y),mul(Z,z)))
        for side in (-1,1):
            beam(at(.011,0,side*.831),at(17.882,0,side*1.037),.411,.486,BOARD,.044,ref=Z)
            beam(at(2.713,0,side*.831),at(8.721,4.054,side*1.01),.283,.327,CEDAR,.021,ref=Z)
            beam(at(16.376,0,side*1.01),at(15.366,3.674,side*.981),.218,.226,BEAM,.017,ref=Z)
        for f in (.0,.333,.664,1.0):
            ring=12.74+f*4.732
            beam(at(ring,0,-1.223),at(ring,0,1.211),.251,.226,CEDAR)
        # 曲面帆实际扭转受风，前后缘分色。
        def sailpoint(f,t):
            return at(6.13+10.025*f, (.28+t*(1.891+2.058*f))*(1-.054*f), .761-1.53*t-.64*sin(pi*f)*sin(pi*t))
        for j in range(6):
            for k,l in ((0,.097),(.097,.82),(.82,.896),(.896,1)):
                f,g=j/6,(j+1)/6
                m=([CLOTH,HAY,CLOTH,TEAL][i%4] if k==.097 else (RUST if k==.82 else OAK))
                face([sailpoint(f,k),sailpoint(f,l),sailpoint(g,l),sailpoint(g,k)],m,Z,uv=[(f,k),(f,l),(g,l),(g,k)])
        for f in (0,.5,1):
            tube(sailpoint(f,0),sailpoint(f,1),.086,CEDAR,steps=6)
        beam(at(16.237,0,0),at(16.312,3.975,0),.154,.675,BEAM,ref=Z)
        block(at(17.891,0,0),(.432,.546,2.416),GOLD,.045,basis=(u,v,Z))
    tube((0,0,-1.976),(0,0,1.786),2.437,BEAM,2.337,24)
    for side in (-1,1):
        hoop((0,0,1.801*side),2.035,.156,BRONZE,Z,24)
        wheel((0,0,1.96*side),1.796,OAK,.349,12)
    end()
    start('mill_tower','风轴榫架与石砌底座','奇观')
    for side in (-1,1):
        for x in (-1,1):
            a=(x*6.681,0,side*3.272)
            b=(x*1.922,23.862,side*2.745)
            beam(a,b,.978,1.002,CEDAR,.109)
            block((x*6.513,1.121,side*3.261),(1.85,2.242,1.92),GRANITE,.12)
            beam((x*6.36,1.271,side*3.161),(-x*4.18,12.741,side*3.119),.401,.51,BEAM)
            beam((x*4.122,12.741,side*3.119),(-x*2.779,20.216,side*2.742),.374,.482,BOARD)
        for i in range(5):
            block((0,4.211+(i*4.23),3.051*side),(14.165-i*1.738,.518,.523),BEAM,.035)
        block((side*2.135,22.787,0),(.791,.956,7.498),OAK,.042)
    tube((0,22,-4.395),(0,22,4.395),.843,BRONZE,steps=12)
    end()

def wheat(dense=True):
    start('ears' if dense else 'straw','饱实金麦穗' if dense else '风下短麦茬','田野')
    count=7 if dense else 11
    for k in range(count):
        x,z=R.uniform(-.268,.268),R.uniform(-.241,.241)
        h=R.uniform(.728,1.126) if dense else R.uniform(.312,.562)
        a=R.uniform(0,TAU)
        dx,dz=R.uniform(.014,.171),R.uniform(-.063,.047)
        def stalk(f):
            return (x+f*f*dx,h*f,z+f*f*dz)
        base=(LEAF,'968248')
        color=tint(GRAIN,R.uniform(.88,1.144))
        for j in range(3):
            f,g=j/3,(j+1)/3
            for t in (0,pi*.5):
                off=ringpoint(.012,a+t)
                face([sub(stalk(f),off),add(stalk(f),off),add(stalk(g),off),sub(stalk(g),off)],base,Z,sway=[f*f,f*f,g*g,g*g])
            leaf1=ringpoint(.142,a+j*2.4,.151)
            shoulder=add(stalk(.15+.219*j),leaf1)
            e=ringpoint(.021,a+pi*.5+j*2.4)
            tip=add(shoulder,ringpoint(.155,a+.19+j*2.4,.041))
            # 以叶脊为切分线，根、肩、尖的权重使叶片顶点连续。
            for side in (-1,1):
                edge=add(shoulder,mul(e,side))
                vein=add(shoulder,(0,.012,0))
                face([stalk(.15+.219*j),edge,vein],grade(base,HAY,.19*j),Y,sway=[.084+j*.1,.24+j*.142,.24+j*.142])
                face([edge,tip,vein],grade(base,HAY,.19*j),Y,sway=[.24+j*.142,.47+j*.13,.24+j*.142])
        if dense:
            for i in range(9):
                f=.804+i*.023
                side=1 if i%2 else -1
                p=stalk(f)
                q=add(p,ringpoint(side*.031,a,.046))
                v=ringpoint(.017,a+pi*.5,.0)
                mid=lerp(p,q,.5)
                upper=add(mid,ringpoint(.016*side,a,.008))
                lower=sub(mid,ringpoint(.013*side,a,.003))
                for v0,v1,fac in ((add(mid,v),upper,1.0),(upper,sub(mid,v),.936),(sub(mid,v),lower,.872),(lower,add(mid,v),1.13)):
                    out=sub(lerp(v0,v1,.5),mid)
                    face([p,v0,v1],tint(color,fac),out,sway=[f*f,f*f+.028,f*f+.028])
                    face([v0,q,v1],tint(color,fac),out,sway=[f*f+.028,f*f+.054,f*f+.028])
                tip=add(q,ringpoint(.018*side,a,.069))
                face([add(q,mul(v,.17)),sub(q,mul(v,.17)),tip],tint(color,1.14),Z,sway=[f*f+.052,f*f+.052,f*f+.095])
    end()

def landscape():
    for i in range(3):
        start('rock'+str(i),('层状页岩','崩塌断柱','盐晶夹层')[i],'田野')
        n=9
        base=[R.uniform(.821,1.117) for k in range(n)]
        layers=[]
        for y,r in ((-.15,.87),(.11,.997),(.294,.961),(.316,1.013),(.611,.89),(.654,.931),(.9,.689),(1,.474)):
            layer=[]
            for k in range(n):
                a=k*TAU/n
                layer.append(add((y*.194,0,y*.116),ringpoint(r*base[k]*R.uniform(.957,1.035),a,y+.07*sin(a+.5))))
            layers.append(layer)
        color=[(ROCK,'594854'),(ROCK,'775354'),(ROCK,'8c6a5c')][i]
        for j in range(7):
            for k in range(n):
                l=(k+1)%n
                face([layers[j][k],layers[j][l],layers[j+1][l],layers[j+1][k]],tint(color,R.uniform(.86,1.079)*(.68 if j in (2,4) else 1)),ringpoint(1,k*TAU/n))
        for j in range(n):
            face([(.19,1,.1),layers[-1][j],layers[-1][(j+1)%n]],tint(color,1.223),Y)
        end()
    start('fern','石缝的蕨和金盏草','田野')
    for i in range(16):
        a=i*2.4
        h=R.uniform(.31,.684)
        d=R.uniform(.216,.52)
        p=ringpoint(.01,a)
        u=ringpoint(.062,a+pi*.5)
        q=ringpoint(d*.46,a,h*.776)
        tip=ringpoint(d,a,h)
        mat=tint((LEAF,'708351'),R.uniform(.81,1.18))
        for s in (-1,1):
            edge=add(q,mul(u,s))
            spine=add(q,(0,.026,0))
            face([p,edge,spine],tint(mat,.94+.106*s),Y,sway=[0,.22,.22])
            face([spine,edge,tip],tint(mat,.94+.106*s),Y,sway=[.22,.22,.43])
        if i%3==0:
            ellipse(tip,(.045,.04,.046),GRAIN,5,3,sway=.43)
    end()

def props():
    start('way','麦芒路标与归途铃','路具')
    block((0,1.316,0),(.173,2.632,.182),BEAM,.017)
    block((0,.192,0),(.403,.384,.409),GRANITE,.032)
    for h in (.517,1.897,2.422):block((0,h,0),(.214,.132,.224),BRONZE,.008)
    block((0,2.176,0),(1.28,.415,.124),OAK,.019)
    block((0,2.167,.079),(1.211,.343,.052),TEAL,.013)
    for i in range(3):
        beam((-.411+.279*i,2.047,.127),(-.218+.279*i,2.167,.127),.041,.046,HAY,.004)
        beam((-.411+.279*i,2.288,.127),(-.218+.279*i,2.167,.127),.041,.046,HAY,.004)
    beam((-.156,2.602,0),(.551,2.602,0),.078,.081,OAK)
    tube((.42,2.608,0),(.42,2.399,0),.012,BEAM,steps=6)
    spin((.417,2.415,0),[(.098,0),(.072,.07),(.042,.11),(.001,.12)],GOLD,10)
    ellipse((.417,2.394,0),(.026,.035,.024),BRONZE,7,3)
    cloth_panel((-.105,1.752,.122),(.118,1.752,.122),.68,RUST,4,.88)
    end()
    start('archway','归窑门楣与红绳','路具')
    for s in (-1,1):
        for j in range(6):block((s*2.733,.311+j*.618,0),(.568,.611,.593),tint(GRANITE,R.uniform(.77,1.12)),.047)
        block((s*2.733,.308,0),(.804,.617,.794),SHALE,.062)
        beam((s*2.729,2.781,0),(s*1.684,3.818,0),.218,.19,BEAM)
    block((0,3.863,0),(6.873,.315,.381),CEDAR)
    for s in (-1,1):
        beam((0,4.706,0),(3.491*s,4.068,0),.197,.92,TILE)
        beam((0,4.63,.407),(3.451*s,4,.407),.153,.159,TERRA)
    cloth_panel((-1.5,3.744,.075),(1.5,3.744,.075),.524,RUST,18,.545)
    for i in range(8):
        x=(i-3.5)*.41;y=3.539-.307*(1-(x/1.517)**2)
        tube((x,y,0),(x,3.743,0),.014,DRY,steps=5)
        ellipse((x,y,0),(.034,.079,.049),GOLD,7,4)
    end()
    start('post','木桥望柱','路具')
    block((0,.621,0),(.214,1.266,.214),BEAM)
    block((0,1.084,0),(.262,.089,.262),BRONZE,.012)
    block((0,.212,0),(.321,.443,.322),GRANITE)
    block((0,1.252,0),(.292,.133,.293),OAK)
    end()
    start('loom','半幅织机','旧物')
    for x in (-.85,.85):
        beam((x,0,.51),(x,2.21,-.26),.106,.123,CEDAR)
        beam((x,0,-.593),(x,1.63,-.036),.11,.094,BEAM)
    for y in (.728,1.97):
        tube((-1.034,y,.516-y*.361),(1.034,y,.516-y*.361),.093,BOARD,steps=9)
    for i in range(25):
        x=(i-12)*.052
        tube((x,.768,.302),(x,1.986,-.091),.011,CLOTH if i%3 else RUST,steps=4)
    cloth_panel((-.671,1.493,.069),(.677,1.493,.069),.806,TEAL,12,.074)
    end()
    start('yoke','空扁担与汲水桶','旧物')
    for x in (-.969,.969):
        spin((x,0,0),[(.001,.005),(.239,.012),(.307,.587),(.263,.587),(.21,.061),(.002,.051)],OAK,12)
        for h in (.093,.484):hoop((x,h,0),.244+.121*h,.021,METAL,steps=12,cuts=4)
        for z in (-.28,.28):tube((x,.514,z),(x,1.04,0),.013,DRY,steps=6)
    beam((-1.21,1.047,0),(1.21,1.122,0),.075,.138,CEDAR)
    end()
    start('balance','缺一枚砝码的杆秤','旧物')
    block((0,.118,0),(.574,.236,.558),GRANITE)
    tube((0,.156,0),(0,1.662,0),.066,BEAM,steps=8)
    beam((-.81,1.458,.086),(.811,1.641,.086),.064,.092,GOLD)
    for s in (-1,1):
        c=(s*.711,.976+.103*s,.084)
        for j in range(3):
            p=add(c,ringpoint(.254,j*TAU/3))
            tube(p,add(c,(0,.574,0)),.009,BEAM,steps=4)
        spin(c,[(.001,-.057),(.176,-.044),(.274,.002),(.266,.019),(.002,-.029)],BRONZE,14)
    end()
    start('sheaf','扎红绳的秋收束','旧物')
    for i in range(31):
        a=2.4*i
        low=ringpoint(.22*(1-.023*i),a)
        high=ringpoint(.221*(1-.021*i),a+pi,R.uniform(.852,1.291))
        tube(low,high,.019,tint(DRY,R.uniform(.7,1.12)),.012,4)
        ellipse(high,(.029,.13,.032),tint(HAY,R.uniform(.77,1.17)),5,3)
    for k in range(3):hoop((0,.466+k*.031,0),.085,.022,RUST,steps=10,cuts=4)
    end()
    start('pour','青釉汤罐','旧物');pot(O,1.628,COPPER);end()
    start('barrel','漏水的旧酱缸','旧物')
    pot(O,2.112,KILN)
    curve([(.073,.988,.523),(.149,.838,.601),(.09,.794,.637),(.103,.562,.661),(.042,.42,.643)],.013,ASH)
    end()
    start('script','焦木计量牌','旧物')
    block((0,.018,0),(.628,.036,.384),BEAM,.014)
    for k in range(12):
        x=(k-5.5)*.045
        beam((x,.039,-.103),(x+.041,.039,.105 if k%4 else .03),.009,.012,DRY,.001)
    end()
    start('kneel','卷起的麻席','旧物')
    tube((-.496,.137,0),(.498,.137,0),.137,CLOTH,steps=14)
    for x in (-.407,.376):hoop((x,.137,0),.14,.014,TEAL,X,14,4)
    end()
    start('broken','换下的车轮','旧物')
    wheel((0,.575,0),.559,BEAM,.141,9);end()
    start('peel','面包铲与隔热柄','旧物')
    block((0,.558,0),(.432,.656,.048),BOARD,.022)
    beam((0,.336,0),(0,2.2,0),.066,.061,BEAM,.013)
    for y in (1.51,1.617,1.724):tube((0,y,0),(0,y+.064,0),.054,DRY,steps=6)
    end()
    start('brazier','路亭炭钵','旧物')
    spin(O,[(.35,0),(.33,.178),(.137,.231),(.097,.718),(.382,.89),(.392,.948),(.221,.785)], [GRANITE,SHALE,METAL,BRONZE,BRONZE,ASH],12)
    for i in range(14):
        p=ringpoint(.225*(1-i/15),2.398*i,.913+.014*(i%3))
        ellipse(p,(.114,.072,.084),GLOW if i%3 else ASH,7,4)
    end()

def create_village():
    for j,(a,b) in enumerate((('赭脊窑房','垂檐陶瓦顶'),('石灰仓廊','厚捆茅顶'),('双烟道烤房','环拱瓦顶'))):
        house('house'+str(j),a,j)
        house_roof('cap'+str(j),b,j)
    cart()
    rotor()
    wheat()
    wheat(False)
    landscape()
    props()
