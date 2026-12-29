"""穿斗、拱券与桂树。没有贴景板，所有檐、穹顶、叶片和灯架均可绕看。"""
from ww35_mesh import *
from ww35_feast import star, ring_mark, bowl

POST_X=2.48
POST_Z=1.86

def pedestal(m,p,h,palette,stone=False,detail=True):
    m.lathe(p,[(.294,0),(.304,.078),(.289,.112),(.247,.123),(.232,.224),(.19,.298)],SLATE,12)
    m.lathe(p,[(.17,.271),(.159,.36),(.135,h*.74),(.147,h-.23),(.199,h-.16),(.226,h-.12),(.22,h)],palette,12)
    m.lathe(p,[(.208,h-.27),(.236,h-.21),(.214,h-.18)],GOLD if not stone else PALE,12)
    if detail:
        for y,r in [(.315,.18),(.466,.164),(h-.432,.155)]:m.torus(add(p,(0,y,0)),r,.013,BRONZE,12,5)
        for j in range(4):
            a=j*pi*.5
            tip=polar(p,a,.173,h-.75)
            m.face([tip,polar(p,a-.133,.155,h-.40),polar(p,a+.133,.155,h-.40)],GOLD,radial(a))

def roof(m,rise,base,dx,dz,c,detailed=True):
    # 两坡起翘，翼角上扬。横瓦、筒瓦、博风和压脊逐层铺在同一曲面上。
    def tile(x,z):
        sx=abs(x/dx);sz=abs(z/dz)
        return (x,base+rise*(1-sz)**1.78+sx**4*(.18+.39*sz**2)+sz**8*.105,z)
    num=26 if detailed else 10
    depth=8 if detailed else 4
    for sign in (-1,1):
        for i in range(num):
            x1=dx*(i*2/num-1);x2=dx*((i+1)*2/num-1)
            for j in range(depth):
                z1=sign*dz*j/depth;z2=sign*dz*(j+1)/depth
                q=[tile(x1,z1),tile(x2,z1),tile(x2,z2),tile(x1,z2)]
                m.face(q,tint(c,.935+.061*sin(i*3.6+j*.8)),Y)
            if detailed or i%2==0:
                path=[tile(x1,sign*dz*j/depth) for j in range(depth+1)]
                m.sweep(path,.053 if detailed else .075,tint(c,1.19),5)
                m.sweep([path[-1],add(path[-1],(0,0,sign*.067))],.066,GOLD if i%4==0 else JADE,7)
        for x in [-dx,dx]:
            pts=[tile(x,sign*dz*j/depth) for j in range(depth+1)]
            m.sweep(pts,.129,LACQUER,7)
            tip=pts[-1]
            m.sweep([add(pts[-2],(0,.104,0)),add(tip,(0,.118,0)),add(tip,(.037*x,.33,.185*sign)),add(tip,(.036*x,.624,.269*sign))],[.065,.092,.052,.009],GOLD,8)
        hem=[tile(dx*(2*i/num-1),sign*dz) for i in range(num+1)]
        m.sweep([add(p,(0,-.08,0)) for p in hem],.105,PINE,8)
        m.sweep([add(p,(0,-.04,.085*sign)) for p in hem],.026,GOLD,5)
        if detailed:
            for u in range(-4,5):
                x=dx*u/5
                m.sweep([add(tile(x,sign*dz*j/6),(0,-.088,0)) for j in range(7)],.067,WOOD,6)
            for j in range(1,4):
                m.sweep([add(tile(dx*(2*i/12-1),sign*dz*j/4),(0,-.155,0)) for i in range(13)],.074,PINE,8)
    m.sweep([add(tile(dx*(2*i/14-1),0),(0,.063,0)) for i in range(15)],.164,tint(c,1.19),9)
    for s in (-1,1):
        p=tile(dx*s,0)
        m.lathe(p,[(.167,0),(.193,.086),(.066,.282),(.118,.374),(.014,.662)],GOLD,8)

def pavilion(k):
    m=Mesh(['35_tea_hall','35_ochre_hall','35_ferry_hall'][k])
    color=[PINE,LACQUER,JASPER][k]
    top=[TILE,finish("544054",14),finish("2d6c72",14)][k]
    h=[3.29,3.54,3.76][k]
    x=POST_X;z=POST_Z
    for u in (-x,x):
        for v in (-z,z):
            pedestal(m,(u,0,v),h,color)
            for j in range(3):
                w=.342+j*.172
                hh=h-.154+j*.109
                axis=X if j%2==0 else Z
                m.beam(offset((u,hh,v),axis,-w),offset((u,hh,v),axis,w),.194,.108,WOOD if j!=1 else JASPER)
                for s in (-1,1):
                    m.beam(offset((u,hh+.069,v),axis,s*w),offset((u,hh+.069,v),axis,s*.682*w),.217,.084,GOLD if j==2 else color)
            for axis,corner in [(X,u),(Z,v)]:
                base=(u,h-.77,v)
                vec=mul(axis,-1 if corner>0 else 1)
                m.sweep(curve([base,offset(add(base,(0,.498,0)),vec,.38),offset(add(base,(0,.27,0)),vec,.72),offset(add(base,(0,.746,0)),vec,1.026)],10),.061,WOOD,6)
                m.sweep(curve([add(base,(0,.207,0)),offset(add(base,(0,.21,0)),vec,.356),offset(add(base,(0,.723,0)),vec,.413),offset(add(base,(0,.763,0)),vec,.65)],7),.025,GOLD,5)
    for v in (-z,z):
        m.beam((-x-.427,h+.148,v),(x+.427,h+.148,v),.23,.178,LACQUER)
        m.beam((-x,h-.079,v),(x,h-.079,v),.125,.095,WOOD)
        for j in range(-7,8):
            a=j*.28
            m.beam((a-.126,h-.052,v),(a+.019,h+.111,v),.045,.039,GOLD)
            m.beam((a+.126,h-.052,v),(a-.019,h+.111,v),.045,.039,GOLD)
    for u in (-x,x):
        m.beam((u,h+.19,-z-.43),(u,h+.19,z+.43),.23,.171,WOOD)
        m.beam((u,h+.23,0),(u,h+1.36,0),.139,.137,color)
        for s in (-1,1):
            m.beam((u,h+.205,s*1.694),(u,h+1.295,0),.149,.133,WOOD)
    roof(m,1.23+(k==2)*.25,h+.181,x+.85,z+.89,top)
    # 每面只垂肩高以上的幌子，四面保持敞开。
    for s in (-1,1):
        for j in (-1,0,1):
            mid=j*.574
            verts=[]
            for i in range(9):
                a=(i-4)*.067
                y=h-.59-.14*(1-(a/.274)**2)-(.16 if j==0 else 0)
                zz=s*(z+.082+.046*sin(14*a+j))
                verts.append(((mid+a,h-.03,zz),(mid+a,y,zz+.037*s)))
            m.strip(verts,[SILK,INDIGO,RAMIE][k],(0,0,s))
            m.sweep([p[1] for p in verts],.018,GOLD,5)
    return m

def arch(short=False):
    m=Mesh('35_span' if short else '35_vault')
    radius=2.21;h=3.49
    for s in (-1,1):
        p=(radius*s,0,0)
        m.lathe(p,[(.418,0),(.393,.213),(.323,.357),(.294,h-.26),(.343,h-.151),(.45,h)],SLATE,10)
        for y in (.24,h-.169):
            m.torus(add(p,(0,y,0)),.367,.047,BRONZE,12,4)
    segs=13 if not short else 9
    def at(k,r,z):
        a=pi*(k/segs-.5)
        return (sin(a)*r,h+cos(a)*r,z)
    for j in range(segs):
        u=j+.007;v=j+.993
        r=radius-.299
        R=radius+.278+(.161 if j==segs//2 else 0)
        c=tint(SLATE,.938+.146*abs(sin(j*1.3)))
        for s in (-1,1):
            z=.34*s
            m.quad(at(u,r,z),at(v,r,z),at(v,R,z),at(u,R,z),c,(0,0,s))
            if not short:
                m.quad(at(u,r+.061,z*1.008),at(v,r+.061,z*1.008),at(v,r+.105,z*1.008),at(u,r+.105,z*1.008),GOLD,(0,0,s))
        for rr,s in [(r,-1),(R,1)]:
            m.quad(at(u,rr,-.34),at(v,rr,-.34),at(v,rr,.34),at(u,rr,.34),BASALT,mul(sub(at((u+v)*.5,r,0),(0,h,0)),s))
        for k,s in [(u,-1),(v,1)]:
            m.quad(at(k,r,-.34),at(k,r,.34),at(k,R,.34),at(k,R,-.34),BASALT,(s,0,0))
    if not short:
        m.lathe((0,h+radius+.34,0),[(.283,0),(.2,.215),(.096,.236),(.096,.34),(.15,.438),(.011,.785)],BRONZE,8)
        for x in (-1.81,1.81):
            m.sweep([(x,2.58,.26),(x,3.67,.28)],.018,GOLD,5)
            m.lathe((x,2.32,.26),[(.139,0),(.084,.163),(.065,.271)],BRONZE,10)
    return m

def bell():
    m=Mesh('35_echo_bell')
    for x in (-1.16,1.16):
        pedestal(m,(x,0,0),3.09,PINE)
        for z in (.44,-.44):
            first=len(m.v)
            m.beam((x,0,z),(x,1.38,0),.131,.113,PINE)
            for i in range(first,len(m.v)):
                u,h,v=m.v[i]
                if h<.05:m.v[i]=(u,0.,v)
    m.beam((-1.65,3.12,0),(1.65,3.12,0),.275,.269,LACQUER)
    m.sweep([(0,3.12,0),(0,2.36,0)],.055,ROPE,8)
    m.lathe(ORIGIN,[(.735,.826),(.731,.902),(.644,.991),(.542,1.222),(.47,2.19),(.416,2.344),(.231,2.426),(.157,2.461),(.146,2.573)],BRONZE,36,rip=.014)
    for y,r in [(.883,.733),(1.19,.555),(1.329,.542),(1.857,.515),(2.14,.482),(2.391,.316)]:m.torus((0,y,0),r,.025,GOLD,36,6)
    for j in range(12):
        for i in range(3):
            p=radial(tau*j/12,.537-.011*i,1.453+i*.138)
            m.sphere(p,.05,.05,.05,GOLD,7,4)
    m.sweep([(0,.203,0),(0,1.066,0)],.027,ROPE,6)
    m.sphere((0,.777,0),.125,.142,.131,BRONZE)
    return m

def basin():
    m=Mesh('35_lotus_well')
    m.lathe(ORIGIN,[(.69,0),(.734,.093),(.642,.243),(.767,.705),(.807,.746),(.79,.827),(.709,.843),(.679,.756),(.49,.218)],SLATE,36,rip=.027)
    m.torus((0,.712,0),.768,.021,JADE,36)
    m.lathe(ORIGIN,[(.682,.718),(.684,.725)],RIVER,32)
    for i in range(11):
        a=tau*i/11
        m.sphere(radial(a,.767,.478),.073,.177,.027,tint(JADE,.81),10,5,a)
    for j in range(3):
        p=radial(j*2.09,.412,.739)
        m.sphere(p,.175,.008,.136,LEAF,13,4,j*2.09)
        star(m,add(p,(0,.019,0)),.074,CREAM,j,.04)
    m.sweep([(.52,0,-.686),(.52,1.628,-.686)],.086,WOOD,9)
    m.sweep([(.56,1.58,-.78),(.149,1.26,-.138)],.065,TEA,10)
    m.sweep([(.149,1.26,-.138),(.093,1.12,-.094),(.051,.732,-.062)],[.033,.025,.031],POOL,7)
    for j in range(3):m.torus((.052,.736+j*.002,-.062),.06+j*.068,.006,POOL)
    return m

def malt():
    m=Mesh('35_sugar_works')
    m.lathe(ORIGIN,[(.46,0),(.508,.082),(.463,.65),(.456,.692)],WOOD,16)
    for y in (.103,.584):m.torus((0,y,0),.488,.021,BRONZE,16)
    m.lathe(ORIGIN,[(.431,.682),(.596,.81),(.586,.901),(.549,.899),(.51,.805)],BRONZE,24)
    m.lathe(ORIGIN,[(.548,.825),(.556,.865)],HONEY,24)
    m.sweep([(0,.07,-.608),(0,2.15,-.608)],.079,PINE,8)
    m.beam((0,2.118,-.748),(0,2.118,.333),.137,.142,WOOD)
    for i in range(3):
        path=[]
        for j in range(30):
            path.append(radial(j*.38+i*tau/3,.235-.14*sin(pi*j/29),.866+1.154*j/29))
        m.sweep(path,[.068-.039*sin(pi*j/29) for j in range(30)],HONEY if i else CREAM,7)
    return m

def post():
    m=Mesh('35_path_light')
    m.lathe(ORIGIN,[(.274,0),(.249,.128),(.179,.185),(.122,.83),(.242,.924),(.233,1.021)],SLATE,8)
    m.lathe(ORIGIN,[(.162,1.012),(.171,1.409)],PAPER,8)
    m.lathe(ORIGIN,[(.296,1.406),(.312,1.464),(.225,1.506),(.095,1.658),(.079,1.779),(.011,1.89)],TILE,8)
    for j in range(4):
        a=j*pi/2
        m.sweep([radial(a,.168,1),radial(a,.168,1.43)],.016,BRONZE,4)
    m.torus((0,1.012,0),.215,.017,GOLD,8,4)
    return m

def low_bench():
    m=Mesh('35_gallery_bench')
    for x in (-.76,.76):
        m.lathe((x,0,0),[(.168,0),(.151,.07),(.086,.245),(.148,.406)],PINE,8)
    m.beam((-1.121,.408,0),(1.121,.408,0),.492,.117,WOOD)
    m.beam((-.988,.475,0),(.989,.475,0),.37,.024,SILK)
    for x in (-.875,.875):m.beam((x,.488,-.173),(x,.488,.173),.042,.009,GOLD)
    return m

def all_models():
    for k in range(3):yield pavilion(k)
    yield from (arch(),arch(True),bell(),basin(),malt(),post(),low_bench())
