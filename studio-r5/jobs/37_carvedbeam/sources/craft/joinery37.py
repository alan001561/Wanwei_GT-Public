"""七类八式。安装平面 Y=0，正面朝 +Z，双扇以各自轴心为原点。"""
from form37 import *

FAMILIES={'plinth':'鼓础','post':'梭柱','cluster':'斗拱','lintel':'榫梁','screen':'透窗','pan':'筒瓦','pivot':'门枢'}
STYLE=['团米','双泉','槐叶','长风','锁云','碎冰','归舟','叠月']
WOOD=[RED,CEDAR,EBONY,RED,CEDAR,EBONY,RED,CEDAR]
INLAY=[BRASS,JADE,NAN,NAN,BRASS,JADE,NAN,BRASS]

def flower(g,c,r,m,i,depth=.013):
    # 细实雕，正面沿 Z。中心的瓣数、镶片和孔圈随作坊变化。
    n=4+i%5
    g.tube(c,ax(c,Z,depth),r*.27,m,8)
    if g.lod: return
    for t in ring(n):
        a=(cos(t),sin(t),0)
        b=(-sin(t),cos(t),0)
        p=[ax(c,a,r*.21),ax(ax(c,a,r*.57),b,r*.22),ax(c,a,r),ax(ax(c,a,r*.57),b,-r*.22)]
        tip=ax(ax(c,a,r*.59),Z,depth)
        for j in range(4):
            g.face([p[j],p[(j+1)%4],tip],m,out=Z)

def plinth(g,i):
    # 真正接地的大方座、收腰、覆盆、柱窝。
    radii=[.455,.42,.455,.49,.43,.47,.45,.414]
    r=radii[i]
    p=[
        [(0,1),(.042,1.07),(.084,1),(.13,.76),(.19,.77),(.22,.9),(.31,.91),(.38,.78),(.42,.74)],
        [(0,1.02),(.08,1.02),(.108,.97),(.16,.94),(.21,.81),(.25,.74),(.32,.94),(.40,.79),(.42,.74)],
        [(0,.95),(.04,1.06),(.11,1.06),(.145,.85),(.205,.8),(.29,.75),(.325,.81),(.39,.79),(.42,.74)],
        [(0,1),(.06,1),(.095,.95),(.18,.67),(.24,.7),(.27,.83),(.30,.85),(.35,.76),(.42,.68)],
        [(0,.96),(.04,1.03),(.11,1.03),(.19,.88),(.24,.84),(.26,.94),(.34,.92),(.38,.8),(.42,.74)],
        [(0,1.02),(.07,1.02),(.13,.9),(.16,.78),(.22,.72),(.26,.74),(.32,.86),(.41,.74),(.42,.69)],
        [(0,1),(.04,1),(.07,.89),(.11,.9),(.16,.79),(.21,.75),(.25,.91),(.32,.9),(.42,.73)],
        [(0,1.03),(.07,1.05),(.085,.94),(.17,.82),(.19,.76),(.25,.85),(.28,.96),(.36,.92),(.42,.8)]][i]
    n=[12,8,8,16,12,8,12,16][i]
    if g.lod==1: p=p[::2]
    if g.lod==2: p=[p[0],p[2],p[-1]]
    g.lathe(O,[(h,r*v) for h,v in p],SLATE,min(g.n,n),v=.86+i*.036,smooth=i not in (1,2,5),offset=pi/n)
    if g.lod<2:
        h,v=p[-3]
        g.lathe(O,[(h-.012,r*v+.004),(h+.008,r*v+.004)],INLAY[i],min(g.n,n),offset=pi/n)
        if not g.lod:
            for a in ring(n):
                d=(sin(a),0,cos(a))
                c=mul(d,r*p[-4][1]*.96)
                g.tube(add(c,(0,p[-4][0]-.014,0)),add(c,(0,h+.008,0)),.027,SLATE,5,.78,.018)
    g.point('column_seat',(0,.42,0))
    g.point('stone_bottom',O)

def post(g,i):
    r=[.255,.235,.245,.238,.26,.24,.23,.255][i]
    swell=.012+i%3*.006
    p=[(0,r+.024),(.096,r+.024),(.18,r),(.6,r+swell),(2.16,r),(3.1,r-.014),(3.27,r+.012),(3.4,r+.012)]
    if g.lod: p=[p[0],p[3],p[-1]]
    g.lathe(O,p,WOOD[i],g.n,1.05-i*.012,smooth=i!=5)
    if g.lod<2:
        for h,radius in ((.1,r+.026),(.19,r+.011),(2.86,r+.001),(3.19,r+.016)):
            g.lathe(O,[(h-.018,radius),(h-.01,radius+.009),(h+.032,radius+.009),(h+.039,radius)],INLAY[i],g.n)
        if not g.lod:
            for a in ring(6+i%4):
                d=(sin(a),0,cos(a))
                g.beam(ax((0,2.8,0),d,r-.005),ax((0,2.46-i*.016,0),d,r-.004),.027,.016,INLAY[i],.003,roll=a)
            flower(g,(0,.32,r+swell*.62),.099,INLAY[i],i)
    g.point('socket',O)
    g.point('beam_seat',(0,3.4,0))
    g.point('lantern',(0,2.69,r+.06),Z)

def cluster(g,i):
    # 一升、两挑和最外承枋。每层从承压面长出。
    m=WOOD[i]
    n=INLAY[i]
    width=1.20+i*.067
    reach=.68+(i%4)*.098
    g.timber((0,.09,0),(.58,.18,.57),m,.04)
    g.timber((0,.226,0),(.68,.096,.66),n,.018)
    for a in (-1,1):
        g.beam((0,.28,.026),(a*width*.43,.34,.026),.277,.175,m,.02)
        g.timber((a*width*.43,.467,.026),(.313,.17,.34),EBONY,.02)
        g.beam((a*width*.43,.504,-.179),(a*width*.43,.588,reach*.84),.16,.16,m,.02)
    g.beam((0,.285,-.41),(0,.51,reach),.225,.21,m,.021)
    g.timber((0,.677,reach-.062),(width+.18,.178,.21),m,.02)
    if g.lod<2:
        g.timber((0,.545,reach+.023),(.238,.144,.13),n,.016)
        for a in (-1,1):
            x=a*width*.43
            g.timber((x,.621,reach*.8),(.238,.154,.21),n,.016)
            g.timber((x,.355,.215),(.241,.14,.078),n,.013)
            if g.lod==0:
                path=[(x+a*k*.27,.292+.19*k**2,.194) for k in seq(5)]
                g.sweep(path,.072,.081,m)
                g.beam((x,.746,reach),(.25*x,.75,.016),.099,.108,EBONY,.009)
        flower(g,(0,.545,reach+.091),.061,BRASS,i)
        g.timber((0,.765,reach-.065),(width+.245,.052,.27),EBONY,.008)
    g.point('seat',O)
    g.point('eave',(0,.79,reach-.06))
    g.point('tie',(0,.59,0),X)

def lintel(g,i):
    w=3.2
    a=w/2
    m=WOOD[i]
    n=INLAY[i]
    g.timber((0,.221,0),(w,.442,.323),m,.027)
    for side in (-1,1):
        g.timber((side*(a+.129),.222,0),(.258,.19,.171),NAN,.012,grain=0)
    if g.lod<2:
        for h in (.06,.371):
            g.timber((0,h,0),(w+.017,.039,.351),n,.009)
        for s in (-1,1):
            x=s*(a-.143)
            g.timber((x,.218,0),(.089,.467,.36),EBONY,.01)
            g.tube((x,.222,-.204),(x,.222,.204),.047,n,8)
            for d in (-1,1):
                g.beam((0,.221,.169),(s*(.184+i*.016),.22+d*.112,.169),.035,.031,n,.005)
        if g.lod==0:
            flower(g,(0,.22,.179),.102,n,i)
            for sign in (-1,1):
                path=[(sign*(.24+k*1.066),.22+(.043+.006*i)*sin(tau*k*(1+i%3)),.167) for k in seq(18)]
                g.sweep(path,.018,.027,n)
    g.point('left_tenon',(-1.6,.22,0),mul(X,-1))
    g.point('right_tenon',(1.6,.22,0),X)
    g.point('plate',(0,0,.178),Z)

def screen(g,i):
    m=WOOD[i]
    n=INLAY[i]
    # 1.94 × 1.84，开孔是真几何。每道花棂都有入框或接榫。
    for s in (-1,1):
        g.timber((s*.916,.92,0),(.108,1.84,.161),m,.013)
    for y in (.055,1.785):
        g.timber((0,y,0),(1.73,.11,.16),m,.012)
    def line(a,b,width=.057,mat=None,z=0):
        g.beam((a[0],.92+a[1],z),(b[0],.92+b[1],z),.076,width,m if mat is None else mat,.006 if g.lod==0 else 0)
    def contour(l,d=.05,mat=None):
        for a,b in zip(l,l[1:]+l[:1]): line(a,b,d,mat)
    def diamond(x,y,r,d=.043,mat=None):
        contour([(x+r,y),(x,y+r),(x-r,y),(x,y-r)],d,mat)
    def rect(cx,cy,w,h,d=.048,mat=None):
        contour([(cx+sx*w,cy+sy*h) for sx,sy in ((1,1),(-1,1),(-1,-1),(1,-1))],d,mat)
    if g.lod<2:
        rect(0,0,.857,.804,.031,n)
    if g.lod==2:
        diamond(0,0,.802,.114)
        line((-.85,0),(.85,0),.082)
    elif i==0:
        g.arc((0,.92,0),X,Y,.548,.052,m,n=24 if not g.lod else 12,seg=6)
        for a in ring(8):
            u,v=cos(a),sin(a)
            k=min(.86/max(abs(u),.01),.81/max(abs(v),.01))
            line((u*.531,v*.531),(u*k,v*k))
        diamond(0,0,.552,.048,n)
        diamond(0,0,.278,.042)
        for s in (-1,1): line((s*.268,0),(s*.548,0))
    elif i==1:
        for s in (-1,1):
            line((s*.228,-.807),(s*.228,.807))
            line((-.857,s*.223),(.857,s*.223))
            for j in (-1,1):
                diamond(s*.536,j*.511,.291,.046,n)
        diamond(0,0,.219,.045)
    elif i==2:
        for s in (-1,1):
            for j in (-1,1):
                a=(s*.843,j*.797)
                line(a,(0,0))
                line((0,j*.805),(s*.68,0),.054,n)
                line((s*.85,0),(0,j*.643),.05)
        diamond(0,0,.284,.055,n)
    elif i==3:
        for s in (-1,1):
            for d in (-.64,-.31,.31,.64):
                line((d,0),(d+s*.18,.81*s))
            line((-.862,s*.36),(.862,s*.36),.045,n)
        line((-.86,0),(.86,0),.079)
        for j in (-1,0,1): diamond(j*.542,0,.163,.051,n)
    elif i==4:
        outer=[(.343,.653),(-.343,.653),(-.653,.343),(-.653,-.343),(-.343,-.653),(.343,-.653),(.653,-.343),(.653,.343)]
        contour(outer,.066)
        for a,b in outer: line((a,b),(a*1.30,b*1.227))
        for a in range(4):
            def rot(h):
                q=rz((h[0],h[1],0),a*pi/2)
                return q[0],q[1]
            path=[rot(p) for p in ((0,0),(.327,0),(.327,.315),(.14,.315),(.14,.646))]
            for a1,b1 in zip(path,path[1:]): line(a1,b1,.055,n)
    elif i==5:
        # 各自交点共用，避免游离短棂。
        lines=[[(-.86,.46),(-.5,.35),(-.205,.823)],[(-.5,.35),(-.28,-.057),(-.082,-.54),(.03,-.82)],
               [(-.86,-.52),(-.28,-.057),(.153,.059),(.334,.799)],[(.153,.059),(.61,-.226),(.86,-.124)],
               [(.28,.52),(.861,.302)],[(-.082,-.54),(.46,-.602),(.61,-.226)],[(.46,-.602),(.735,-.805)]]
        for j,path in enumerate(lines):
            for a,b in zip(path,path[1:]): line(a,b,.065,n if j in (0,5) else m)
    elif i==6:
        for s in (-1,1):
            for j in (-.54,0,.54):
                line((-.86,j),(-.417,j+s*.218),.045)
                line((-.417,j+s*.218),(.417,j+s*.218),.052,n)
                line((.417,j+s*.218),(.86,j),.045)
        line((0,-.81),(0,.81),.077)
    else:
        for a in ring(4):
            c=(.37*cos(a),.92+.37*sin(a),0)
            g.arc(c,X,Y,.366,.036,m,n=20 if not g.lod else 10,seg=5)
            line((.719*cos(a),.719*sin(a)),(.867*cos(a),.823*sin(a)))
        for s in (-1,1):
            for j in (-1,1): line((s*.34,j*.34),(s*.854,j*.801),.048,n)
        diamond(0,0,.31,.036,n)
    if not g.lod:
        for sign in (-1,1):
            for h in (.17,1.67): g.tube((sign*.917,h,.079),(sign*.917,h,.101),.027,n,8)
    g.point('hinge',(-.917,0,0))
    g.point('latch',(.917,.92,.093),Z)
    g.point('sill',O)

def pan(g,i):
    r=.113+(i%3)*.009
    m=TILE if i%3 else MOSS
    # 披水为正 Z，筒瓦盖板瓦并收以当头，后端进入上层瓦。
    for k in (-1,1):
        x=k*.18
        l=(8,5,3)[g.lod]
        rows=[[(x+.185*t,y+.035*t*t,z) for t in [s*2-1 for s in seq(l)]] for y,z in ((.0,0),(.31,-1.04))]
        g.strip(rows,m,.83+i*.048,out=Y,u_step=.75,v_step=.27/l)
        if g.lod<2:
            g.beam((x-.183,.022,.0),(x+.183,.022,.0),.072,.073,m,.013)
    rows=[[(r*cos(pi*t),y+.057+r*sin(pi*t),z) for t in seq(g.n//2)] for y,z in ((.0,.067),(.315,-1.06))]
    g.strip(rows,m,.97,out=Y,u_step=.73,v_step=.33/(g.n//2))
    g.tube((0,.034,-.007),(0,.034,.102),r*1.1,m,g.n)
    if g.lod<2:
        g.arc((0,.034,.105),X,Y,r*.9,.009,INLAY[i],n=g.n,seg=4)
        flower(g,(0,.034,.105),r*.74,INLAY[i],i)
    g.point('tile_seat',O)
    g.point('drip',(0,-r+.03,.104),mul(Y,-1))
    g.point('lap',(0,.31,-1),mul(Z,-1))

def pivot(g,i):
    # 转轴套抱三枚箍，不连门框。可用独立的轴套件重组。
    m=INLAY[i]
    r=.069+i%4*.003
    g.lathe(O,[(0,r+.015),(.052,r+.013),(.086,r),(3.016,r),(3.08,r+.018)],EBONY,g.n)
    for y in (.24,.83+i*.081,2.839):
        if g.lod==2 and .4<y<2: continue
        p=[(-.085,r+.018),(-.066,r+.032),(.065,r+.032),(.085,r+.018)]
        g.lathe((0,y,0),p,m,g.n)
        if g.lod<2:
            g.timber((.18,y,.073),(.361,.089,.038),m,.008)
            g.tube((.337,y,.09),(.337,y,.108),.069,m,g.n//2+2)
            flower(g,(.338,y,.109),.052,EBONY,i,.009)
    g.point('pivot',O)
    g.point('upper',(0,3.08,0))
    g.point('leaf',(.074,1.524,0),X)

def leaf(g,i):
    m=WOOD[i]
    n=INLAY[i]
    w=1.561
    for x in (.104,w-.077):
        g.timber((x,1.546,0),(.147,3.067,.153),m,.014)
    for h in (.128,1.206,2.911):
        g.timber((w*.5,h,0),(w-.254,.196,.14),m,.011)
    for j in range(5 if g.lod==0 else 1):
        span=(w-.317)/(5 if not g.lod else 1)
        g.timber((.174+(j+.5)*span,.664,0),(span+.001,.907,.087),m,.009,.91+.03*j)
    for s in (-1,1):
        g.beam((.194,1.329,s*.009),(w-.163,2.819,s*.009),.083,.078,n,.009)
        g.beam((w-.163,1.329,s*.009),(.194,2.819,s*.009),.083,.078,n,.009)
        g.tube((1.296,1.207,s*.066),(1.296,1.207,s*.129),.099,BRASS,10)
        if g.lod<2:
            g.arc((1.296,1.146,s*.131),X,Y,.104,.019,BRASS,n=13,seg=5)
    for j in range(1,6 if g.lod<2 else 4):
        x=.162+j*(w-.292)/(6 if g.lod<2 else 4)
        g.timber((x,2.053,0),(.049,1.535,.079),m,.006)
    if not g.lod:
        flower(g,(.782,.664,.047),.251,n,i,.019)
        for h in (.132,1.22,2.912):
            for x in (.236,.703,1.188): g.tube((x,h,.069),(x,h,.088),.026,n,8)
    g.point('pivot',O)
    g.point('handle',(1.296,1.195,.136),Z)

def architecture():
    out={}
    for key in list(FAMILIES)+['leaf']:
        for i in range(8):
            forms=[]
            for lod in range(3):
                g=Geo(lod)
                globals()[key](g,i)
                forms.append(g.save(f'{key}{i}'))
            out[key+str(i)]=dict(title=STYLE[i]+FAMILIES.get(key,'门扇'),kind=key,lods=forms)
    return out

if __name__=='__main__':
    pack=architecture()
    write_json(SRC/'masters'/'37_joinery.json',pack)
    print('具名建筑构件',len(pack),'类目',len(FAMILIES)+1)
    print('各档独立三角面',[sum(i['lods'][j]['triangles'] for i in pack.values()) for j in range(3)])
