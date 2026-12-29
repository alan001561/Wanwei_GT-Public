"""雨廊、路灯、苔痕、水边草木与手作遗留。"""
from table37 import *

def lantern(g):
    g.tube((0,.086,0),(0,.725,0),.036,EBONY,8)
    for h in (.075,.635):
        g.lathe(O,[(h-.026,.111),(h,.183),(h+.032,.181),(h+.057,.133)],EBONY,g.n)
    p=[(.102,.154),(.152,.228),(.278,.273),(.447,.273),(.562,.245),(.638,.16)]
    if g.lod: p=[p[0],p[2],p[3],p[-1]]
    g.lathe(O,p,LAMP,(16,10,6)[g.lod])
    if g.lod<2:
        for a in ring((8,5)[g.lod]):
            d=(sin(a),0,cos(a))
            for (h0,r0),(h1,r1) in zip(p,p[1:]):
                g.tube(ax((0,h0,0),d,r0),ax((0,h1,0),d,r1),.012,RED,4)
        for h in (.119,.604): g.lathe(O,[(h-.01,.189),(h+.01,.192)],BRASS,9)
    g.lathe(O,[(-.231,.044),(-.087,.027),(-.036,.054),(.011,.025),(.05,.018)],SILK,8)
    if not g.lod:
        for j in range(5):
            g.tube((.024*cos(j),-.057,.024*sin(j)),(.057*cos(j),-.253,.057*sin(j)),.007,BRASS,4)
    g.point('hook',(0,.725,0))
    g.point('light',(0,.362,0))

def stand(g):
    g.lathe(O,[(0,.346),(.081,.37),(.255,.231),(.299,.206)],SLATE,min(10,g.n),smooth=False)
    g.timber((0,1.776,0),(.176,2.994,.176),EBONY,.018)
    g.beam((-.34,3.024,0),(1.17,3.024,0),.149,.139,CEDAR,.019)
    g.beam((0,2.556,0),(.474,3.024,0),.127,.107,CEDAR,.013)
    g.tube((.839,2.775,0),(.839,3.035,0),.018,BRASS,6)
    if g.lod<2:
        for h in (.39,2.433,3.19): g.timber((0,h,0),(.225,.061,.225),BRASS,.009)
        g.lathe((0,3.251,0),[(0,.101),(.078,.144),(.23,.016)],TILE,8)
    g.point('lamp',(.839,2.775,0))

def railing(g):
    # 长 2.4 米，立柱落点在段首。同宽的深色压栏在三档都保留。
    g.timber((0,.606,0),(.185,1.212,.185),RED,.016)
    g.timber((1.20,1.066,0),(2.406,.143,.188),EBONY,.022)
    g.timber((1.20,.203,0),(2.406,.115,.124),RED,.012)
    g.lathe((0,1.208,0),[(0,.125),(.066,.114),(.13,.033)],BRASS,min(g.n,8))
    if g.lod<2:
        for j in range(1,6):
            g.timber((.4*j,.614,0),(.079,.774,.079),RED,.009)
        if not g.lod:
            for i in (0,1,2):
                x=i*.8+.4
                p=[(x-.376,.62,0),(x,.941,0),(x+.376,.62,0),(x,.299,0)]
                for j in range(4): g.beam(p[j],p[(j+1)%4],.064,.052,NAN,.005)
                g.tube((x,.614,-.062),(x,.614,.062),.068,BRASS,8)
    else:
        g.timber((1.2,.614,0),(.175,.779,.141),RED,0)
    g.point('first',O)
    g.point('next',(2.4,0,0),X)

def flag(g):
    g.tube((-.54,0,0),(.54,0,0),.031,EBONY,7)
    for k in (-1,1):
        g.tube((k*.436,-.1,0),(k*.436,.048,0),.019,BRASS,6)
    rows=[]
    for a in seq((11,6,2)[g.lod]):
        rows.append([(s-.5,-.058-a*1.54+.12*abs(s-.5)*a,.041*sin(tau*(s+a*.36))+.106*a*a) for s in seq((11,5,2)[g.lod])])
    g.strip(rows,SILK,out=Z,u_step=.071,v_step=.125)
    if g.lod<2:
        for s in (-1,1):
            g.tube((s*.462,-.067,.026),(s*.462,-1.514,.131),.019,BRASS,5)
        g.arc((0,-.664,.11),X,Y,.298,.021,BRASS,n=17,seg=5)
        flower(g,(0,-.665,.11),.243,BRASS,4,.018)
    g.point('suspend',O)

def fern(g,i):
    rng=random.Random(9007+i)
    for j in range((15,9,5)[g.lod]):
        a=tau*j*.38197
        d=(cos(a),0,sin(a))
        v=cross(Y,d)
        r=rng.uniform(.27,.72)
        h=rng.uniform(.34,.84)*(1.41 if i else 1)
        rows=[]
        for k in seq((6,4,3)[g.lod]):
            o=ax((0,h*(1.44*k-.81*k*k),0),d,r*k*k)
            w=.07*(.021+sin(pi*k)**.72)*(1.64 if i else .75)
            rows.append([ax(o,v,-w),ax(o,Y,w*.46),ax(o,v,w)])
        g.strip(rows,FERN,rng.uniform(.78,1.26),out=Y,u_step=.15,v_step=.5)
        if not g.lod:
            for k in range(1,len(rows)-2):
                g.tube(rows[k][1],rows[k+1][1],.005,FERN,4,1.54)
        if i and j%3==0 and g.lod!=2:
            base=(d[0]*r*.5,h*.867,d[2]*r*.5)
            g.tube((0,-.025,0),base,.013,FERN,4)
            g.lathe(base,[(0,.027),(.033,.055),(.073,.047),(.109,.017)],SILK,6)
    g.point('soil',O)

def gardenstone(g,i):
    # 节理岩块，迎水切脚，随层面偏移。
    rng=random.Random(1967+i)
    n=(11,8,5)[g.lod]
    shapes=[]
    r=[rng.uniform(.78,1.2) for _ in range(n)]
    f=[rng.uniform(-.17,.17) for _ in range(n)]
    for j,(h,s) in enumerate([(-.32,.84),(.1,1.01),(.58,.96),(.71,1),(.86,.71),(1.1,.42)]):
        if g.lod==2 and j in (1,3): continue
        a=[]
        for k,t in enumerate(ring(n)):
            x,z=cos(t)*r[k]*s,-sin(t)*r[k]*s
            a.append((x*.89+h*.216,h+.149*x+f[k]*.43,z*.893+.09*h))
        shapes.append(a)
    for j,(a,b) in enumerate(zip(shapes,shapes[1:])):
        for k in range(n):
            l=(k+1)%n
            m=ROCK if i!=2 else SLATE
            c=.86+.113*j+rng.uniform(-.096,.06)
            tex=[(k*.39,j*.21),((k+1)*.39,j*.21),((k+1)*.39,j*.21+.21),(k*.39,j*.21+.21)]
            g.face((a[k],a[l],b[l]),m,c,tex[:3])
            g.face((a[k],b[l],b[k]),m,c,[tex[0],tex[2],tex[3]])
    # 节理变形后的帽面非共面，逐三角以星形中心闭合，防止凹角翻面。
    for row,d,m,v in ((shapes[-1],Y,ROCK if i!=2 else SLATE,1.21),(shapes[0],mul(Y,-1),ROCK,.63)):
        center=tuple(sum(p[k] for p in row)/n for k in range(3))
        for k in range(n):
            pts=(center,row[k],row[(k+1)%n])
            g.face(pts,m,v,[(p[0]*.67,p[2]*.59) for p in pts],out=d)

def sign(g):
    # 铜刻路引。方向由所在支路切线决定。
    g.lathe(O,[(0,.311),(.084,.316),(.234,.177)],SLATE,(12,8,5)[g.lod])
    g.timber((0,1.14,0),(.134,1.868,.134),EBONY,.018)
    g.timber((0,1.65,0),(1.032,.446,.156),RED,.018)
    for s in (-1,1):
        g.beam((-.06,1.65,s*.084),(.403,1.65,s*.084),.041,.051,BRASS,.005)
        g.beam((.278,1.779,s*.084),(.415,1.65,s*.084),.041,.042,BRASS,.005)
        g.beam((.278,1.521,s*.084),(.415,1.65,s*.084),.041,.042,BRASS,.005)
        if not g.lod: flower(g,(-.266,1.65,s*.084),.143,BRASS,3,.016*s)
    g.point('way',(0,1.65,0),X)

def relic(g,i):
    # 十二种旧物，连同案几形成近景。下沿接地，主体摆在 0.66 米面上。
    trestle(g,1.35,.779,.66,WOOD[i%8])
    if i==0: # 剩下的桐尺
        for j in range(3):
            g.timber((0,.68+j*.04,-.18+j*.14),(1.16-j*.136,.04,.156),NAN,.007)
            if not g.lod:
                for k in range(13): g.timber(((k-6)*.066,.702+j*.04,-.18+j*.14),(.008,.006,.086 if k%3 else .119),EBONY,.001)
    elif i==1: # 山泉盏
        for j in (-1,0,1): bowl(g,(j*.395,.66,0),1.13,JADE,0)
        g.lathe((0,.66,0),[(.119,.128),(.128,.136)],WATER,14)
    elif i==2: # 断梳
        g.timber((0,.704,-.2),(1.025,.088,.121),NAN,.021)
        for j in range(12):
            x=(j-5.5)*.078
            g.tube((x,.692,-.196),(x,.692,.233 if j!=8 else -.089),.032,NAN,7,1,.014)
    elif i==3: # 铃
        for j in (-1,1): g.timber((.406*j,1,0),(.062,.68,.069),RED,.008)
        g.timber((0,1.325,0),(1.034,.067,.089),EBONY,.01)
        for j in (-1,0,1):
            g.tube((j*.25,1.32,0),(j*.25,1.13,0),.014,SILK,5)
            g.lathe((j*.25,1.132,0),[(-.234,.108),(-.21,.104),(-.099,.078),(-.038,.084),(0,.024)],BRASS,g.n)
    elif i==4: # 半幅织锦
        for k in range(4): g.timber((0,.695+.07*k,.023),(.99-k*.081,.07,.547),[MOSS,SILK][k%2],.024)
        g.tube((-.57,.99,0),(.57,.99,0),.053,NAN,9)
    elif i==5: # 六角灯胎
        for a in ring(6):
            p=(.293*cos(a),.66,.293*sin(a))
            g.tube(p,ax(p,Y,.59),.022,NAN,6)
        for h in (.682,1.23): g.arc((0,h,0),X,Z,.294,.022,NAN,n=6,seg=5)
        g.lathe((0,.66,0),[(0,.139),(.073,.121),(.24,.083)],LAMP,8)
    elif i==6: # 纸舟
        for a in (-1,1):
            x=.304*a
            g.beam((x-.26,.796,0),(x,.69,0),.234,.059,RICE,.009)
            g.beam((x,.69,0),(x+.26,.796,0),.234,.059,RICE,.009)
            g.tube((x,.698,0),(x,1.102,0),.019,EBONY,5)
            g.face([(x,.794,.011),(x+.196,.847,.011),(x,1.101,.011)],SILK,out=Z)
    elif i==7: # 小铁轮
        g.arc((0,1.034,.034),X,Y,.331,.043,EBONY,seg=6)
        for a in ring(7): g.tube((0,1.034,.034),(.33*cos(a),1.034+.33*sin(a),.034),.018,BRASS,6)
        g.tube((0,1.034,-.12),(0,1.034,.134),.075,BRASS,9)
    elif i==8: # 酒瓮
        for j in (-1,1): pot(g,(.284*j,.66,0),1.19,TILE if j<0 else JADE)
    elif i==9: # 算筹
        for j in range(11):
            x=.09*(j-5)
            g.tube((x,.697,-.2),(x,.697,.214),.025,EBONY,5)
            for k in range(1+j%3):
                g.tube((x,.699,.17-k*.078),(x,.699,.114-k*.078),.039,RED if j==5 else NAN,7)
        for z in (-.238,.238): g.timber((0,.709,z),(1.176,.098,.123),CEDAR,.01)
    elif i==10: # 盆草
        pot(g,(0,.66,0),1.22,JADE)
        for a in ring(6):
            p=(.32*cos(a),1.527+.133*sin(3.7*a),.236*sin(a))
            g.tube((0,1.165,0),p,.012,FERN,5)
            g.lathe(p,[(-.032,.019),(.019,.079),(.077,.027)],SILK,6)
    else:
        for j in (-1,0,1):
            g.tube((j*.326,.784,-.302),(j*.326,.784,.302),.124,RICE,10)
            g.tube((j*.326,.784,-.066),(j*.326,.784,.066),.134,SILK,10)
    g.point('read',(0,1.234,.236),Z)

def garden_pack():
    out={'lamp':('腰鼓灯',lantern),'stand':('斜挑灯柱',stand),'rail':('回纹栏',railing),
         'flag':('谷纹幡',flag),'sign':('刻铜路引',sign)}
    for i in range(2): out[f'fern{i}']=(['岩缝蕨','丹穗草'][i],lambda g,i=i:fern(g,i))
    for i in range(3): out[f'rock{i}']=(['铁锈岩','丹砂岩','潮石'][i],lambda g,i=i:gardenstone(g,i))
    for i,title in enumerate(('余尺','第三盏','断梳','静铃','半幅锦','空灯胎','纸渡','旧辘轳','两封酒','红筹','岭上花','家书卷')):
        out[f'relic{i}']=(title,lambda g,i=i:relic(g,i))
    return out
