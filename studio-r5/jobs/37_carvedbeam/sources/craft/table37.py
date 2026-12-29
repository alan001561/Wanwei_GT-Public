"""从挑木、合榫到报席。外接角色的 carry 和 grip 均用米制。"""
from joinery37 import *

def trestle(g,w=2.52,d=1.03,h=.87,m=CEDAR):
    for a in (-1,1):
        for b in (-1,1):
            p=(a*(w/2-.132),0,b*(d/2-.138))
            q=(p[0]*.93,h-.127,p[2]*.91)
            g.beam(p,q,.113,.113,m,.014)
            if not g.lod:
                g.timber((p[0],.04,p[2]),(.126,.08,.123),EBONY,.012)
        g.timber((a*(w/2-.178),h*.38,0),(.106,.105,d-.124),m,.009)
    g.timber((0,h*.34,0),(w-.193,.12,.116),m,.012)
    g.timber((0,h-.112,0),(w-.284,.126,d-.282),m,.011)
    if g.lod<2:
        for b in (-1,1):
            g.timber((0,h-.181,b*(d/2-.114)),(w-.21,.059,.045),NAN,.007)
            g.timber((0,h-.052,b*d*.25),(w,.104,d*.5),m,.009,.93 if b==-1 else 1.04)
    else: g.timber((0,h-.052,0),(w,.104,d),m,.0)
    g.point('surface',(0,h,0))

def bench(g):
    trestle(g)
    # 燕尾木样、墨斗、铜凿与木槌，各自直接落在台案上。
    g.timber((-.282,.916,.028),(1.119,.092,.411),NAN,.009)
    g.timber((.314,.914,.061),(.129,.074,.132),CEDAR,.008)
    g.timber((-.986,.936,.25),(.232,.132,.211),EBONY,.02)
    if g.lod<2:
        g.tube((-.986,.958,.25),(-.986,1.063,.25),.075,BRASS,11)
        g.tube((.59,.905,.335),(.924,.906,-.061),.034,CEDAR,9)
        g.tube((.773,.941,-.181),(1.081,.941,.076),.071,EBONY,9)
        for j in range(3):
            z=-.31+j*.085
            g.tube((.403,.891,z),(.62,.891,z),.021,RED,7)
            g.timber((.69,.888,z),(.143,.036,.037),BRASS,.002)
        if not g.lod:
            for k in range(9):
                g.timber((-.769+k*.089,.965,-.12),(.009,.008,.091 if k%3==0 else .046),EBONY,.001)
            for k in range(4):
                g.arc((-.91+.12*k,.9,-.262),X,Y,.032,.006,NAN,t1=pi*1.7,n=10,seg=4)
    g.point('fit',(-.251,.962,.067),Z)

def selection(g):
    trestle(g,2.38,.974,.76,EBONY)
    for j,m in enumerate((CEDAR,NAN,RED)):
        x=.692*(j-1)
        for b in (-1,1):
            g.timber((x,.795,b*.263),(.58,.07,.091),m,.01)
        g.timber((x,.89,-.044),(.511,.121,.628),m,.016,grain=2)
        if not g.lod:
            g.tube((x,.901,.267),(x,.901,.294),.039,BRASS,8)
            for k in range(j+1):
                g.timber((x+(k-j*.5)*.085,.902,.269),(.026,.088,.013),EBONY,.004)
        g.point(f'pick_{j}',(x,1.075,.26),Z)

def blank(g,kind):
    m=[CEDAR,NAN,RED][kind]
    g.timber((0,.061,-.044),(.511,.122,.541),m,.016,.917,grain=2)
    g.timber((0,.138,.227),(.075,.044,.18),BRASS,.007)
    if g.lod<2:
        g.timber((0,.132,0),(.512,.02,.064),MOSS,.003)
        for s in (-1,1): g.timber((s*.25,.068,0),(.017,.13,.064),MOSS,.002)
    if not g.lod:
        flower(g,(0,.066,.229),.044,BRASS,kind,.006)
    g.point('pick',(0,.16,.201),X)

def box_body(g,kind=1):
    # 榫合提盒。盖、提梁、铜包角、榫销，轴心在匣底。
    m=[CEDAR,NAN,RED][kind]
    for x in (-.191,.191):
        g.timber((x,.015,0),(.055,.03,.337),EBONY,.006)
    g.timber((0,.052,0),(.547,.044,.387),EBONY,.009)
    for y in (.119,.216):
        g.timber((0,y,0),(.528,.095,.367),m,.012)
        if not g.lod:
            for j in (-1,1):
                for s in (-1,1):
                    g.timber((s*.244,y,j*.184),(.047,.095,.015),BRASS,.004)
    if g.lod<2:
        for s in (-1,1):
            g.timber((0,.205,s*.193),(.074,.132,.025),BRASS,.005)
        g.timber((0,.135,.202),(.226,.05,.017),MOSS,.005)
        flower(g,(0,.179,.216),.052,BRASS,kind,.006)
    g.point('rest',O)
    g.point('carry',(0,.205,-.205),Z)

def box_lid(g,kind=1):
    m=[CEDAR,NAN,RED][kind]
    g.timber((0,.265,0),(.546,.025,.387),EBONY,.005)
    g.timber((0,.289,0),(.559,.039,.396),m,.009)
    g.timber((0,.314,0),(.495,.022,.333),m,.006)
    g.point('lid',(0,.27,-.196),X)

def box_bail(g,kind=1):
    for s in (-1,1):
        g.beam((s*.276,.071,0),(s*.276,.36,0),.057,.033,EBONY,.009)
        g.beam((s*.276,.36,0),(s*.181,.477,0),.034,.057,EBONY,.007)
        if g.lod!=2:
            g.tube((s*.267,.171,0),(s*.297,.171,0),.043,BRASS,10)
    g.tube((-.197,.477,0),(.197,.477,0),.027,EBONY,g.n)
    if g.lod<2:
        g.tube((-.115,.477,0),(.115,.477,0),.029,BRASS,10)
    g.point('grip',(0,.49,0),X)
    g.point('pin',(0,.171,0),X)

def box(g,kind=1):
    box_body(g,kind)
    box_lid(g,kind)
    box_bail(g,kind)

def assembly_parts(P):
    # 引擎按真实挂点驱动分件。这里的派生件不另算母件。
    for i in range(3):
        for key,func in [('blank',blank),('tray',box_body),('lid',box_lid)]:
            name=f'{key}{i}'
            group=[]
            for lod in range(3):
                g=Geo(lod)
                func(g,i)
                group.append(g.save(name))
            P.shape_index[name]=group
    gs=[]
    for lod in range(3):
        g=Geo(lod)
        box_bail(g)
        gs.append(g.save('bail'))
    P.shape_index['bail']=gs
    g=Geo(0)
    g.arc(O,X,Y,.036,.003,NAN,0,1.35*pi,n=12,seg=4)
    P.shape_index['curl']=[g.save('curl')]
    g=Geo(0)
    for d in [-1,1]:
        g.beam((-.311,.01,d*.321),(.311,.01,d*.321),.033,.019,BRASS,.004)
        g.beam((d*.311,.01,-.321),(d*.311,.01,.321),.031,.019,BRASS,.004)
    P.shape_index['choose']=[g.save('choose')]

def bowl(g,p,s=1,m=JADE,food=1):
    n=(16,10,6)[g.lod]
    if g.lod==2:
        g.lathe(p,[(0,.079*s),(.135*s,.15*s)],m,n)
        return
    prof=[(0,.066),(.02,.067),(.033,.092),(.075,.126),(.126,.148),(.136,.152),(.145,.148),(.146,.13),(.098,.113),(.068,.084),(.057,.026)]
    if g.lod: prof=prof[::2]
    g.lathe(p,[(a*s,r*s) for a,r in prof],m,n,cap=False)
    if food:
        g.lathe(p,[(.1*s,.112*s),(.143*s,.126*s),(.192*s,.082*s),(.20*s,.03*s)],food if food!=1 else RICE,n)
        if not g.lod:
            for i,t in enumerate(ring(5)):
                a=add(p,(.064*s*cos(t),.181*s,.064*s*sin(t)))
                g.tube(a,add(a,(s*.021,s*.008,s*.019)),.012*s,FERN if i%2 else RED,5)
    if not g.lod:
        g.lathe(p,[(.115*s,.147*s),(.123*s,.149*s)],BRASS,n)

def pot(g,p,s=1,m=JADE):
    profile=[(0,.127),(.08,.169),(.24,.196),(.291,.181),(.34,.118),(.363,.083),(.43,.086),(.444,.107),(.465,.098)]
    g.lathe(p,[(h*s,r*s) for h,r in profile[::(1+g.lod)]],m,g.n)
    if g.lod<2:
        g.lathe(p,[(.434*s,.103*s),(.449*s,.116*s),(.472*s,.083*s),(.49*s,.02*s)],NAN,g.n)
        g.lathe(p,[(.199*s,.196*s),(.22*s,.196*s)],BRASS,g.n)
        g.arc(add(p,(.184*s,.242*s,0)),X,Y,.086*s,.017*s,m,-pi*.45,pi*.54,10,5,1.37)

def feast(g):
    trestle(g,3.5,1.61,.81,RED)
    g.timber((0,.818,0),(.61,.016,1.637),MOSS,.004)
    for s in (-1,1):
        for j in (-1,1):
            x=s*1.13
            z=j*.536
            bowl(g,(x,.81,z),.94,JADE)
            if g.lod<2:
                for k in range(2):
                    g.tube((x-.194,.825,z-.16+k*.035),(x+.194,.825,z-.16+k*.035),.009,EBONY,5)
        bowl(g,(s*.575,.81,.126),1.49,TILE,RED if s==1 else FERN)
    pot(g,(1.474,.81,-.075),1.19)
    g.lathe((0,.827,0),[(0,.242),(.031,.276),(.062,.296),(.08,.284)],BRASS,g.n)
    g.point('dish',(0,.908,0))
    g.point('guest',(0,0,1.54),Z)

def rice(g):
    # 叶托蒸饭，不承载人物骨骼。两粒黑芝麻和一小点红曲。
    g.lathe(O,[(0,.165),(.024,.184),(.115,.167),(.213,.119),(.259,.059),(.263,.016)],RICE,g.n,aspect=.88)
    g.lathe(O,[(.001,.182),(.014,.214),(.04,.216)],FERN,g.n)
    if g.lod<2:
        for s in (-1,1):
            x=s*.062
            g.tube((x-.019,.139,.127),(x+.019,.144,.127),.009,EBONY,6)
            g.tube((s*.093,.117,.119),(s*.112,.119,.116),.007,RED,6)
        g.tube((0,.259,0),(0,.283,0),.034,RED,8)
        g.beam((0,.258,0),(-.102,.301,-.017),.051,.016,FERN,.003)
    g.point('steam',(0,.282,0))

def seat(g):
    trestle(g,.75,.535,.461,EBONY)
    g.timber((0,.489,0),(.636,.056,.467),MOSS,.023)
    for s in (-1,1): g.beam((s*.289,.411,-.216),(s*.289,.87,-.26),.066,.058,EBONY,.009)
    g.timber((0,.846,-.257),(.758,.122,.084),CEDAR,.012)
    g.point('sit',(0,.519,.013),Z)

def cupboard(g,i):
    m=WOOD[i%8]
    # 三层搁架，器物由底部直接承在各层面上。
    for s in (-1,1):
        for j in (-1,1):
            g.timber((s*.846,1.055,j*.237),(.091,2.11,.086),m,.008)
    for k,y in enumerate((.16,.76,1.361,2.05)):
        g.timber((0,y,0),(1.88,.073,.62),m,.012)
        if k==3: break
        for c in range(3):
            x=(c-1)*.537
            q=y+.0365
            pp=(x,q,0)
            t=(i+k+c)%5
            if t==0: pot(g,pp,1.08,JADE)
            if t==1: bowl(g,pp,1.37,SLATE,0)
            if t==2:
                for j in range(3 if g.lod==0 else 1):
                    g.timber((x,q+.051+.102*j,0),(.424,.102,.364),[NAN,CEDAR,EBONY][j],.009)
            if t==3: g.lathe(pp,[(0,.171),(.259,.197),(.28,.22),(.336,.19)],NAN,9)
            if t==4: pot(g,pp,.78,TILE)
    g.point('shelf',(0,1.398,0))

def woodpile(g):
    for a in (-1,1): g.timber((a*.773,.091,0),(.153,.182,1.115),EBONY,.019)
    for j in range(3):
        for k in range(4-j):
            z=(k-(3-j)*.5)*.257
            y=.312+j*.222
            x=1.09+.057*sin(j*3+k)
            g.tube((-x,y,z),(x,y,z),.129,CEDAR,(12,8,5)[g.lod],.88+.09*((j+2*k)%4))
            if g.lod==0:
                for s in (-1,1):
                    g.tube((s*x,y,z),(s*(x+.006),y,z),.107,NAN,10)
                    g.arc((s*(x+.008),y,z),Z,Y,.067,.004,CEDAR,n=11,seg=3)
    g.point('stock',(0,.882,0))

def craft_pack():
    pack={}
    for key,title,f in [('bench','合榫案',bench),('selection','三木选案',selection),('feast','六盏家席',feast),
                        ('rice','打盹饭团',rice),('seat','矮靠椅',seat),('pile','捆杉托木',woodpile)]:
        pack[key]=(title,f)
    for i in range(3):
        pack[f'box{i}']=(['赤杉提匣','香楠提匣','朱漆提匣'][i],lambda g,i=i:box(g,i))
        pack[f'shelf{i}']=(['食架','药架','存料架'][i],lambda g,i=i:cupboard(g,i))
    return pack
