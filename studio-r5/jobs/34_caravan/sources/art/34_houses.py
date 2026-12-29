"""依柱网分出进深。构件的占地和门洞与 34_sites.gd 一致。"""
def post(o,x,z,height,light):
    o.turn((x,0,z),[(0,.259),(.132,.261),(.18,.218),(.273,.181),(.331,.191)],JET,0,8,False)
    o.turn((x,0,z),[(.306,.166),(.385,.165),(height-.15,.123),(height,.19)],WALNUT,1,10)
    for h in (.345,height-.319):
        o.turn((x,h,z),[(0,.173),(.06,.17),(.093,.14)],light,2,9,False)
    for h,w in ((height-.18,.51),(height-.04,.73)):
        o.plank((x,h,z),(w,.132,.42),WOOD)

def wall(o,width,pat,tone,bright):
    # 原点在墙脚，门侧上半部做透光花格，避开灶烟积灰带。
    for i in range(4):
        o.plank((0,.134+.251*i,0),(width,.248,.182),WALNUT if i in (0,3) else WOOD)
    if pat=='board':
        for i in range(8):
            o.plank((0,1.121+i*.291,0),(width,.282,.171),WOOD if i%2 else WALNUT)
    else:
        o.plank((0,1.936,0),(width,1.819,.109),bright,5 if pat=='paper' else 3)
        o.plank((0,3.066,0),(width,.548,.19),tone,1)
        n=max(2,int(width/.47))
        for i in range(n+1):
            x=width*(i/n-.5)
            o.beam((x,.997,.084),(x,2.82,.084),.049,.064,WALNUT)
        for i in (1.059,1.407,2.397,2.752):
            o.plank((0,i,.099),(width,.047,.074),WALNUT)
        for i in range(n):
            x=width*(i/n-.5)
            k=width/n
            h=1.225 if i%2 else 2.569
            o.sweep([(x,h,.131),(x+k/2,h+.142,.131),(x+k,h,.131),(x+k/2,h-.142,.131),(x,h,.131)],.019,HEART,1,4)
        for i in range(2):
            o.plank((0,.988+i*1.882,0),(width,.081,.244),HEART)

def hall_body():
    o=Craft('hall','柱础、出跳斗拱、双层格栅和长窗。迎客面留出 3.6 米通车宽度。','中庭地坪','04_驿馆')
    for z in (-3,3):
        for x in (-4,-2,2,4):
            post(o,x,z,3.54,GOLD)
        o.plank((0,3.39,z),(8.733,.266,.244),WALNUT)
        o.plank((0,3.216,z),(8.37,.07,.266),HEART)
        for x in (-4,-2,2,4):
            for d in (-1,1):
                o.sweep(cubic((x,2.659,z),(x+d*.12,2.814,z),(x+d*.14,3.266,z),(x+d*.716,3.34,z),6),
                    [(.059+.006*i,.065) for i in range(7)],WOOD,1,6,Z)
    for x in (-4,4):
        o.transform()
        post(o,x,0,3.54,HEART)
        o.beam((x,3.324,-3.406),(x,3.324,3.406),.246,.222,WALNUT)
        for j in (-1,1):
            o.transform((x,0,1.5*j),pi/2 if x==4 else -pi/2)
            wall(o,3,'paper' if j==1 else 'board',INDIGO,'ffad57')
    for x in (-3,3):
        o.transform((x,0,3))
        wall(o,2,'paper',PLUM,'ffb861')
    for x,w in ((-3,2),(0,4),(3,2)):
        o.transform((x,0,-3),pi)
        wall(o,w,'board' if x else 'silk',PETROL,'da8850')
    o.transform()
    for i in range(-3,4):
        o.beam((i*1.17,3.591,-3.816),(i*1.17,3.591,3.816),.155,.196,WOOD)
    for x in (-1.58,1.58):
        o.plank((x,.037,3.007),(.55,.064,.413),GOLD,2)
    o.close()

def roof_point(a,t,side,mode):
    # 顶脊平缓，悬山两端上翘。横向沿瓦垄弯曲。
    x=a*(4.33+.71*t)
    y=[6.234,6.78,5.911][mode]-[2.542,3.015,2.241][mode]*(1-(1-t)**1.53)
    y+=abs(a)**4*(.153+.593*t*t)
    return V((x,y,t*4.111*side))

def tiles(mode,tone,trim):
    o=Craft(('roof','roof_wind','roof_earth')[mode],'弧形瓦沟逐列减薄，两端挑角，瓦当对齐椽头。','中庭地坪','04_驿馆')
    N=26 if mode!=2 else 22
    for sign in (-1,1):
        s=sign
        lines=[[roof_point(i*2/N-1,t*.1,s,mode) for i in range(N+1)] for t in range(11)]
        o.sheet(lines if s<0 else lines[::-1],tone,16)
        for i in range(N+1):
            path=[row[i]+Y*.018 for row in lines]
            o.sweep(path,[.044+.029*j/10 for j in range(11)],trim if i in (0,N) else tone,16,6)
            end=path[-1]
            o.bar(end-Z*.047*s,end+Z*.087*s,.105,trim,16,8)
            if i%2==0:
                o.bar(end+Z*.09*s,end+Z*.108*s,.04,GOLD,2,6)
        for j in (0,N):
            o.sweep([row[j]-.112*Y for row in lines],.11,WOOD,1,8)
        for j in (1,3,5,7,9):
            o.sweep([p+Y*.018 for p in lines[j]],.023,trim,16,5)
        o.sweep([p-Y*.099 for p in lines[-1]],.115,WALNUT,1,8)
        for k in (-1,1):
            corner=lines[-1][0 if k<0 else N]
            o.sweep(cubic(corner-X*.496*k-Y*.113,corner+X*.114*k,corner+X*.337*k+Y*.112,corner+Y*.449+X*.291*k),
                    [.13-.0112*j for j in range(11)],GOLD,2,7)
    for side in (-1,1):
        ridge=[roof_point(side,j*.1,1,mode) for j in range(11)]
        edge=[V((p.x,3.68,p.z)) for p in ridge]
        ridge2=[roof_point(side,j*.1,-1,mode) for j in range(11)]
        edge2=[V((p.x,3.68,p.z)) for p in ridge2]
        o.sheet([edge,ridge],WOOD,1)
        o.sheet([ridge2,edge2],WOOD,1)
        for z in (-2,-1,0,1,2):
            x=(4.326+abs(z)*.181)*side
            o.beam((x,3.691,z),(x,roof_point(side,abs(z)/4.111,1,mode).y,z),.101,.116,TEA)
    ridge=[roof_point(j/9,0,1,mode) for j in range(-9,10)]
    o.sweep(ridge,.161,trim,16,9)
    o.sweep([p+.148*Y for p in ridge],.031,GOLD,2,6)
    for p in (ridge[0],ridge[-1]):
        o.turn(p,[(0,.17),(.12,.211),(.24,.161),(.44,.062),(.551,.017)],GOLD,2,9)
    o.close()

def awning(name,tone,trim,depth):
    o=Craft(name,'扎染门帘沿中缝拉开，主纹取枣核形。','门楣正中','04_驿馆')
    o.beam((-2.028,0,0),(2.028,0,0),.086,.086,HEART)
    for sign in (-1,1):
        panel=[]
        for j in range(9):
            t=j/8
            panel.append([V((sign*(.04+1.874*i/14+(.464-.416*i/14)*t*t),-t*(depth+.107*sin(i*.9)),.061*sin(i*1.992)+.166*t*t)) for i in range(15)])
        o.sheet(panel,tone,27)
        for j in (6,8):
            o.sweep([p+.015*Z for p in panel[j]],.019,trim,17,4)
        c=V((.999*sign,-depth*.406,.126))
        o.sweep([c+x for x in (-X*.144,Y*.174,X*.144,-Y*.174,-X*.144)],.022,trim,17,5)
        o.oval(c,(.069,.101,.022),GOLD,2,8,5)
    o.close()

def stall():
    o=Craft('stall','折叠摊篷四角拉高，弧檐留下五片印花布舌。','摊位中心','04_驿馆')
    for i in (-1,1):
        for k in (-1,1):
            x=2.11*i
            z=1.28*k
            o.turn((x,0,z),[(0,.176),(.128,.192),(.18,.099)],JET,0,6,False)
            o.bar((x,.062,z),(x,3.04,z),.068,HEART,1,8)
            o.band((x,2.731,z),.081,.015,GOLD,2,9)
        o.beam((i*2.105,2.77,-1.572),(i*2.105,2.77,1.565),.112,.121,WOOD)
        o.bar((-2.32,2.78,1.274*i),(2.32,2.78,1.274*i),.063,WOOD,1,8)
    for i in range(5):
        lines=[]
        for j in range(11):
            t=j/5-1
            lines.append([V(((i-2.5+u/6)*.974,2.773+.64*(1-abs(t))+.137*(abs(u/3-1)**1.4)-.061*sin(i*.9),t*1.622)) for u in range(7)])
        bottom=[v-Y*(.217+.12*sin(.524*u)) for u,v in enumerate(lines[-1])]
        o.sheet(lines+[bottom],PLUM if i%2 else RED,3)
        o.sweep(bottom,.017,GOLD,17,5)
        a=lines[-1][3]
        o.sweep([a-Y*.051,a+X*.071-Y*.149,a-Y*.233,a-X*.071-Y*.149,a-Y*.051],.015,SAND,17,5)
    o.beam((-2.56,3.418,0),(2.56,3.418,0),.084,.096,HEART)
    o.close()

def far_roof():
    o=Craft('eaves_far','远景保留两端挑起的屋脊和成组暖窗。','中庭地坪','04_驿馆')
    for s in (-1,1):
        rows=[[roof_point(i*.25,j/4,s,0) for i in range(-4,5)] for j in range(5)]
        o.sheet(rows,INDIGO,16)
        o.sweep([p-Y*.095 for p in rows[-1]],.111,WOOD,1,5)
        for x in (-4,4):
            o.bar((x,0,s*3),(x,3.81,s*3),.175,WALNUT,1,6)
        o.plank((0,.608,s*3),(7.944,1.216,.124),WALNUT)
        for x in (-3,0,3):
            o.plank((x,2.014,s*3),(1.821,1.456,.106),JM,5)
        for x in (-4,4):
            o.beam((x,1.849,0),(x,1.849,3*s),3.654,.148,WOOD)
    o.bar((-4.7,6.316,0),(4.7,6.316,0),.16,PETROL,16,8)
    o.close()

hall_body()
tiles(0,INDIGO,PETROL)
tiles(1,'245060','539880')
tiles(2,'873e35','ae583a')
awning('valance',PLUM,SAND,.68)
awning('valance_teal',PETROL,CREAM,.57)
stall()
far_roof()
