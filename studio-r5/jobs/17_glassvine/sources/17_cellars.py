"""酿室建筑与四处小作坊。树脂窗由正反两面窗棂和拱扇分色，厅堂南北穿通。"""
def at(base,u,x,h=0.,n=Z,z=0.):
    return add(base,add(mul(u,x),add(mul(UP,h),mul(n,z))))

def window(m,center,u,n,w,h,palette,phase):
    """立柱之间的月瓣花窗，嵌在夯土窗台内。"""
    q=lambda x,y,d=0.: at(center,u,x,y,n,d)
    sill=.81 if h>4 else .66
    top=h-.49
    bottom=sill+.06
    mid=(top+bottom)*.5
    root=0 if phase%2==0 else 1
    for s in (-1,1):
        inner=.14*s
        m.quad(q(-w/2,0,inner),q(w/2,0,inner),q(w/2,sill,inner),q(-w/2,sill,inner),palette[1],LIME,mul(n,s))
        m.quad(q(-w/2,top,inner),q(w/2,top,inner),q(w/2,h,inner),q(-w/2,h,inner),palette[0],BARK,mul(n,s))
    k=.5*w-.123
    for j in range(4):
        a=-k+2*k*j/4
        b=-k+2*k*(j+1)/4
        m.quad(q(a,sill),q(b,sill),q(b,top),q(a,top),palette[2+(j+root)%2],GLASS,n)
    for dh in (sill,top):
        m.beam(q(-.5*w,dh),q(.5*w,dh),.445,.147,palette[0],WOOD)
    for x in (-w*.5,w*.5):
        m.beam(q(x,0),q(x,h),.305,.305,palette[0],BARK,.044)
    for s in (-1,1):
        y=mid+.11
        radius=min(k*.91,(top-bottom)*.422)
        wire=[q(radius*cos(i*tau/20),y+radius*sin(i*tau/20),s*.051) for i in range(21)]
        m.tube(wire,.051,palette[0],WOOD,n=5,cap=False)
        m.beam(q(0,sill,s*.053),q(0,top,s*.053),.059,.059,BRASS,COPPER)
        for sign in (-1,1):
            m.tube([q(sign*k,sill,s*.059),q(sign*.54*k,y-radius*.61,s*.059),q(0,y,s*.059),q(sign*.54*k,y+radius*.61,s*.059),q(sign*k,top,s*.059)],.051,palette[0],WOOD,n=5,cap=False)
            if phase%3==0:
                m.tube([q(sign*k*.88,sill,s*.069),q(sign*k*.88,top,s*.069)],.033,BRASS,COPPER,5)
        m.drop(q(0,y,s*.074),(.137,.154,.137),BRASS,COPPER,n=8,q=4)

def front_arch(m,base,u,n,width,h,palette):
    q=lambda x,y,d=0.: at(base,u,x,y,n,d)
    rise=min(1.86,h*.35)
    spring=h-rise-.18
    xs=[-width*.5*cos(i*pi/16) for i in range(17)]
    ys=[spring+rise*sin(i*pi/16) for i in range(17)]
    for j in range(16):
        m.quad(q(xs[j],ys[j]),q(xs[j+1],ys[j+1]),q(xs[j+1],h),q(xs[j],h),palette[2],GLASS,n)
    path=[q(x,y) for x,y in zip(xs,ys)]
    for s in (-1,1):
        m.tube([add(p,mul(n,.134*s)) for p in path],.14,palette[0],WOOD,10,rib=.055)
        m.tube([add(p,add(mul(n,.243*s),mul(UP,.095))) for p in path],.027,GOLD,COPPER,5)
        for i in (-1,1):
            m.beam(q(i*width*.5,0,s*.1),q(i*width*.5,spring,s*.1),.347,.332,palette[0],BARK,.052)
            m.lathe(q(i*width*.5,0,s*.12),[(0,.35),(.17,.354),(.25,.285),(.47,.256),(.56,.301)],SLATE,STONE,n=9)
            l=q(i*(width*.5-.63),h-.926,s*.44)
            m.tube([q(i*(width*.5-.63),h,s*.44),l],.024,RATTAN,CORK,n=5)
            m.drop(l,(.213,.356,.213),SUN,GLASS,n=9,q=6,lean=-.2)
            for dy in (-.27,.27):m.hoop(add(l,(0,dy,0)),.153,.025,BRASS,COPPER,9,4)
    m.beam(q(-width*.5,h-.066),q(width*.5,h-.066),.935,.193,palette[0],WOOD,.032)

def shell(m,identifier,x,z,y,w,d,height,door,palette,loft=False):
    c=(x,y,z)
    DOC['rooms'].append([identifier,c,w,d,height,door,loft])
    for j in (-1,1):
        n=mul(Z,j)
        doorbase=add(c,mul(n,d/2))
        first=UPPER if loft else height
        front_arch(m,doorbase,X,n,door,first,palette)
        for side in (-1,1):
            wing=(w-door)*.5
            xoff=side*(w+door)*.25
            hcenter=at(doorbase,X,xoff,height*.5)
            hull(identifier+'门侧',hcenter,(wing,height,.44))
            count=max(2,round(wing/3.72))
            for i in range(count):
                origin=at(doorbase,X,xoff+wing*((i+.5)/count-.5))
                window(m,origin,X,n,wing/count,first,palette,i+side)
        if loft:
            for i in range(7):
                origin=at(doorbase,X,((i+.5)/7-.5)*w,UPPER)
                window(m,origin,X,n,w/7,height-UPPER,palette,i)
        sidebase=add(c,mul(X,j*w/2))
        hull(identifier+'侧墙',add(sidebase,mul(UP,.5*height)),(.44,height,d))
        number=max(3,round(d/4.3))
        for i in range(number):
            origin=at(sidebase,Z,((i+.5)/number-.5)*d)
            window(m,origin,Z,mul(X,j),d/number,first,palette,i)
            if loft:window(m,add(origin,mul(UP,UPPER)),Z,mul(X,j),d/number,height-UPPER,palette,i+3)
        lamp(add(doorbase,(0,3.4,j*.84)),1.35,7)
    for a in (-1,1):
        for b in (-1,1):
            origin=add(c,(a*w*.5,0,b*d*.5))
            m.lathe(origin,[(0,.46),(.248,.48),(.47,.353),(.64,.344),(.83,.394)],SHALE,STONE,n=9)
            m.tube([add(origin,(0,.64,0)),add(origin,(0,height*.82,0)),add(origin,(0,height,0))],[.34,.246,.417],palette[0],BARK,n=11,rib=.05)
            for delta in (.91,height-.86):m.hoop(add(origin,(0,delta,0)),.341,.061,BRASS,COPPER,n=12)
    lamp(add(c,(0,3.6,0)),2.25,12)
    if loft:lamp(add(c,(0,8,0)),2,10)

def roof(m,x,z,y,w,d,height,color,crest=True):
    """有飞檐的酒窖拱壳。正脊两端向上翘起，端面有放射木骨。"""
    a,b=w*.5+1.19,d*.5+1.31
    h=4.98 if height>8 else 2.63
    def pt(s,t,dy=0.):
        edge=abs(s)**6
        h0=(1.-abs(s)**1.64)*h
        return (x+a*s,y+height+h0+.92*edge+abs(t)**6*(.3+edge*1.25)+dy,z+t*b)
    for j in range(12):
        t=-1+j/6
        for i in range(16):
            s=-1+i/8
            m.quad(pt(s,t),pt(s+1/8,t),pt(s+1/8,t+1/6),pt(s,t+1/6),shade(color,.87+.15*cos(i*.53+j*.72)),GLAZE,UP)
        s=-1 if not j%2 else 1
        m.beam(pt(s,t,-.07),pt(s,t+1/6,-.07),.286,.34,ASH,WOOD)
    for j in range(17):
        s=j/8-1
        path=[pt(s,i/6-1,.041) for i in range(13)]
        m.tube(path,.112 if j%4 else .161,BRASS if j%4==0 else shade(color,.67),COPPER if j%4==0 else GLAZE,n=7)
    for t in (-1,1):
        for i in range(16):
            a1=i/8-1
            a2=(i+1)/8-1
            p=pt(a1,t)
            q=pt(a2,t)
            m.quad((p[0],y+height,p[2]),(q[0],y+height,q[2]),q,p,shade('ad6541',1.03+.22*sin(i*.4)),GLASS if i in range(4,12) else WOOD,mul(Z,t))
            if i%2==0:
                m.beam((x,y+height,p[2]),p,.116,.145,DARK,WOOD,.018)
        m.tube([pt(i/8-1,t) for i in range(17)],.222,ASH,WOOD,10,rib=.03)
        m.beam((x-a,y+height,z+t*b),(x+a,y+height,z+t*b),.305,.295,ASH,WOOD)
        if crest:
            tail=pt(0,t)
            m.tube(sample_curve([tail,add(tail,(0,.3,.8*t)),add(tail,(0,1.71,1.45*t)),add(tail,(0,1.26,.49*t))],5),[.236*(1-j/19) for j in range(16)],BRASS,COPPER,8)
            m.drop(add(tail,(0,.6,.91*t)),(.236,.35,.235),LEMON,GLASS,n=10,q=6)
    m.beam(pt(0,-1,-.12),pt(0,1,-.12),.44,.43,ASH,BARK)
    for v in (-1,1):
        m.beam((x+v*w/2,y+height-.13,z-b),(x+v*w/2,y+height-.13,z+b),.45,.43,ROOT,BARK)
    if crest:
        for i in (-1,1):
            chimney=pt(.37*i,-.31)
            m.lathe(chimney,[(-1.4,.7),(.9,.653),(1.7,.5),(2.05,.65),(2.2,.8),(2.36,.81),(2.4,.55),(1.67,.51)],OXIDE,GLAZE,14,.05,6)
            m.hoop(add(chimney,(0,2.11,0)),.732,.073,BRASS,COPPER,14)

def rail(m,a,b,label):
    length=mag(sub(b,a))
    n=max(1,round(length/1.95))
    for i in range(n+1):
        q=mix(a,b,i/n)
        m.beam(q,add(q,(0,1.06,0)),.12,.135,DARK,WOOD,.019)
        m.drop(add(q,(0,1.078,0)),(.084,.092,.084),BRASS,COPPER,7,4)
    for y in (.43,.972):m.beam(add(a,(0,y,0)),add(b,(0,y,0)),.097,.092,PINE,WOOD,.017)
    if abs(a[1]-b[1])<.001:
        dims=(max(.15,abs(a[0]-b[0])),1.07,max(.15,abs(a[2]-b[2])))
        hull(label,add(mix(a,b,.5),(0,.535,0)),dims)

def loft_wood(m,s):
    y=UPPER
    for a,b in ((12,21),(25,25)):
        if a==b:continue
        for z in (-86,-78):rail(m,(a*s,y,z),(b*s,y,z),'阁楼栏')
        for u in (a,b):rail(m,(u*s,y,-86),(u*s,y,-78),'阁楼栏')
    rail(m,(25*s,y,-94),(25*s,y,-72.5),'窖坡外栏')
    rail(m,(29.29*s,y,-94),(29.29*s,.025,-74),'斜栏')
    rail(m,(25*s,y,-94),(25*s,0,-74),'斜栏')
    m.quad((25*s,0,-94),(25*s,0,-74),(25*s,.09,-74),(25*s,UPPER,-94),ASH,WOOD,(-s,0,0))
    for i in range(19):
        z=-93.78+i*1.04
        h=.26*(-z-74)
        m.beam((25.13*s,h+.018,z),(28.87*s,h+.018,z),.07,.045,RATTAN,WOOD,.009)
    for a,b,c,d in ((6,25,-98,-86),(6,25,-78,-72),(6,12,-86,-78),(21,25,-86,-78),(25,30,-98,-94)):
        m.floor(a*s,c,b*s,d,y-.249,'643e38',WOOD)
        for z in (c,d):m.beam((a*s,y-.143,z),(b*s,y-.143,z),.205,.27,ASH,WOOD)
        for u in (a,b):m.beam((u*s,y-.143,c),(u*s,y-.143,d),.178,.286,ASH,WOOD)
    for x in (12,21):
        for z in (-86,-78):
            o=(s*x,0,z)
            m.lathe(o,[(0,.34),(.16,.33),(.32,.26),(.44,.218),(4.41,.168),(4.76,.266),(4.94,.387)],ASH,BARK,10,.065)
            m.hoop(add(o,(0,.42,0)),.231,.046,BRASS,COPPER)
            hull('廊柱',add(o,(0,2.49,0)),(.49,4.98,.49))

def village():
    for side in (-1,1):
        m=Form('west_home' if side<0 else 'east_home')
        palette=('6a3e38','b08b66','db8529','fcc055') if side<0 else ('513944','9e805f','dd742b','ffad3c')
        title='琥日压坊' if side<0 else '月返醋楼'
        shell(m,title,18*side,-85,0,24,26,10.05,7.8,palette,True)
        roof(m,18*side,-85,0,24,26,10.05,'3c6663' if side<0 else '593b5a')
        loft_wood(m,side)
        yield m
        m=Form('south_salt' if side<0 else 'south_looms')
        title='岩蜜灶房' if side<0 else '晾藤织棚'
        shell(m,title,25*side,14.5,0,21,17,4.76,6.5,palette)
        roof(m,25*side,14.5,0,21,17,4.76,'774d58' if side<0 else '526e61',False)
        yield m
        m=Form('lower_well' if side<0 else 'lower_pots')
        title='回声泉舍' if side<0 else '补坛窑'
        shell(m,title,18.5*side,-22,DEEP,16.8,12,4.36,5.9,palette)
        roof(m,18.5*side,-22,DEEP,16.8,12,4.36,'47525e' if side<0 else '97534a',False)
        yield m
