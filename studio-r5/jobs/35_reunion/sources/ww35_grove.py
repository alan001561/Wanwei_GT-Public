"""古桂主干、分级枝簇、桂蕊、蕨叶与岩芽。曲线沿切向逐截面平行移动。"""
from ww35_mesh import *

def leaf(m,p,v,width,col,up=Y,full=True):
    s=unit(cross(v,up))
    if length(s)<.6:s=X
    n=unit(cross(s,v))
    if n[1]<0:n=mul(n,-1)
    if not full:
        q=offset(p,v,.43);end=add(p,v)
        m.face([p,offset(q,s,-width),end,offset(q,s,width)],col,n,
               uv=[(0.,0.),(-1.,.43),(0.,1.),(1.,.43)])
        return
    pts=[(0,0),(.23,.73),(.53,1.),(.79,.68),(1.,0.)]
    rows=[]
    for t,w in pts:
        a=offset(offset(p,v,t),n,sin(t*pi)*width*.367)
        row=[]
        for i in (-1,0,1):
            q=offset(offset(a,s,i*width*w),n,-abs(i)*width*w*.422)
            row.append(m.vertex(q,unit(offset(n,s,i*.59)),(i*w,t),tint(col,1.-.12*abs(i)+.18*t)))
        rows.append(row)
    m.sew(rows)

def blossom(m,p,r,rng,full=True):
    h=rng.random()*tau
    normal=unit((sin(h),rng.uniform(-.7,.6),cos(h)))
    u=unit(cross(normal,Y));v=cross(normal,u)
    for i in range(4):
        a=tau*i/4+h
        d=add(mul(u,cos(a)),mul(v,sin(a)));s=cross(d,normal)
        q=offset(offset(p,d,r*.65),normal,r*.27)
        tip=offset(offset(p,d,r),normal,r*.21)
        col=tint(PETAL,rng.uniform(.91,1.12))
        if full:
            m.face([p,offset(q,s,-.41*r),offset(tip,s,-.22*r),offset(tip,s,.22*r),offset(q,s,.41*r)],col,normal)
        else:m.face([p,offset(q,s,-.45*r),tip,offset(q,s,.45*r)],col,normal)
    if full:m.sphere(offset(p,normal,r*.24),r*.23,r*.21,r*.23,HONEY,6,3)

def pick_branch():
    m=Mesh("35_picking_branch")
    rng=Random(7113)
    main=curve([(0,0,0),(-.67,1.64,.06),(.257,2.397,-.21),(1.38,2.57,.07)],13)
    m.sweep(main,[.157*(1-i/16)**1.5 for i in range(14)],BARK,13,True,.07)
    for i in range(5):
        a=i*2.39996
        m.sweep([main[1],radial(a,.183,.146),radial(a,.344,.023)],[.094,.065,.012],BARK,7)
    for j in range(9):
        q=main[7+j%6]
        d=radial(j*2.39996,.57+.14*(j%3),.53 if j%3==0 else -.47)
        end=add(q,d)
        path=curve([q,offset(offset(q,d,.48),Y,.23),offset(end,Y,.23),end],8)
        m.sweep(path,[.043*(1-i/10) for i in range(9)],BARK,6)
        for i in range(3,9):
            p=path[i]
            a=j*2.39996+i*.914
            leaf(m,p,radial(a,.29,.067*sin(i+j)-.04),.061,tint(LEAF,rng.uniform(.91,1.27)))
            if i%2==0:
                for k in range(5):
                    c=polar(p,k*2.4,.072,-rng.random()*.19)
                    blossom(m,c,rng.uniform(.033,.064),rng)
    return m

def plume(near):
    m=Mesh("35_gui_plume" if near else "35_gui_cloud")
    rng=Random(1817)
    # 枝簇原点在枝梢，四周有透光孔，暖花集中在叶下。
    for j in range(12 if near else 8):
        a=j*2.39996
        r=1.117*rng.uniform(.65,1.51)
        q=radial(a,r,rng.uniform(-.54,.728))
        if near:
            m.sweep([ORIGIN,offset(mul(q,.46),Y,.126),q],[.044,.024,.007],BARK,4,False)
        for i in range(10 if near else 6):
            p=offset(mul(q,rng.uniform(.57,1)),radial(i*2.4),rng.uniform(.04,.39))
            d=radial(i*2.4+a,rng.uniform(.37,.79),rng.uniform(-.24,.28))
            leaf(m,p,d,.121 if near else .309,tint(LEAF if j%3 else TEA,rng.uniform(.74,1.36)),Y,False)
        for k in range(5 if near else 2):
            p=add(q,radial(k*2.4,.22,rng.uniform(-.37,-.13)))
            blossom(m,p,rng.uniform(.08,.181) if near else .217,rng,False)
    return m

def great_tree():
    rng=Random(628)
    m=Mesh('35_ancestral_osmanthus')
    sprigs=[];cables=[]
    spine=curve([(0,-.147,0),(-3.8,6.4,.421),(6.82,10.8,-4.1),(3.73,20.3,-.8)],26)
    diam=[(2.479*(1-i/29)**1.19+.96*(1-i/26)**12) for i in range(27)]
    m.sweep(spine,diam,BARK,43,True,.103,1.,.017)
    for j in range(15):
        a=j*2.39996
        r=rng.uniform(4.13,7.98)
        path=curve([spine[rng.randrange(2,6)],radial(a-.372,r*.54,.36),radial(a+.119,r*.676,.429),radial(a,r,-.257)],9)
        rs=[1.18*(1-i/9)**1.63+.068 for i in range(10)]
        m.sweep(path,rs,tint(BARK,rng.uniform(.76,.98)),11,True,.089,1.,.054)
    for j in range(18):
        a=j*2.39996
        height=6.+.41*j
        start=spine[6+j]
        rad=rng.uniform(8.4,14.5)*(1-j*.021)
        end=offset(add(start,radial(a,rad)),Y,rng.uniform(1.73,6.025))
        p1=add(start,radial(a-.72,rad*.35,height*.29))
        p2=add(start,radial(a+.22,rad*.873,rng.uniform(.75,4.36)))
        points=curve([start,p1,p2,end],12)
        r0=1.02-.031*j
        m.sweep(points,[r0*(1-i/14)**1.35 for i in range(13)],BARK,14,True,.064,1.,.057)
        if j<10:cables.append(points[8])
        for k in range(4):
            b=a+(.71+k*.13)*(-1 if k%2 else 1)
            u=points[6+k*2]
            tip=add(u,radial(b,rng.uniform(2.07,4.91),rng.uniform(-.79,2.976)))
            spray=curve([u,add(u,radial(b-.415,.96,1.08)),add(tip,(-.387,.63,.44)),tip],6)
            m.sweep(spray,[.287*(1-i/7)**1.61+.015 for i in range(7)],BARK,7,True,.058)
            for p in (spray[4],tip):sprigs.append((p,rng.uniform(.921,1.837),rng.random()*tau))
    for j in range(12):
        sprigs.append((add(spine[-1],radial(j*2.40,rng.uniform(.39,3.21),rng.uniform(-1.32,.661))),rng.uniform(1.,1.655),j))
    # 古桂朱缎顺树瘤绕行，金边、垂下来的许愿线各自独立。
    for h in (2.83,3.27):
        path=[]
        for i in range(55):
            a=tau*i/54
            p=polar((-1.037,h,.06),a,2.423+.117*sin(5*a+.3),.421*cos(a+.253))
            path.append(p)
        m.sweep(path,.129,SILK,6)
        for s in (-1,1):m.sweep([offset(q,Y,.119*s) for q in path],.022,GOLD,4)
    for j,p in enumerate(cables):
        end=offset(p,Y,-min(p[1]-3.85,2.55+(j%4)*.87))
        m.sweep([p,end],.018,ROPE,5)
        cables[j]=offset(end,Y,-.8)
    return m,sprigs,cables

def fern():
    m=Mesh('35_fern')
    rng=Random(1215)
    for j in range(9):
        a=j*2.39996;r=rng.uniform(.33,.88);h=rng.uniform(.33,.979)
        stem=curve([ORIGIN,(0,h*.67,0),radial(a,.51*r,h*1.24),radial(a,r,h*.61)],7)
        m.sweep(stem,[.014-.0017*i for i in range(8)],TEA,4,False)
        for i in range(2,8):
            for s in (-1,1):
                leaf(m,stem[i],radial(a+s*.79,.24-i*.017,.052),.046,tint(LEAF,1+i*.051),Y,False)
    return m

def cluster():
    m=Mesh('35_lumen_reed')
    rng=Random(59)
    for j in range(14):
        a=j*2.4
        q=radial(a,rng.random()*.35)
        h=rng.uniform(.17,.84)
        m.sweep([q,offset(q,Y,h*.5),add(q,radial(a,.122,h))],[.014,.017,.007],LEAF,4)
        m.sphere(add(q,radial(a,.122,h)),.058,.104,.058,POOL,6,3)
        leaf(m,q,radial(a-.49,.31,h*.75),.068,MOSS,Y,False)
    return m

def stone(k):
    m=Mesh('35_scree_'+str(k))
    rng=Random(872+k)
    n=7+k
    ring=[rng.uniform(.769,1.117) for j in range(n)]
    rings=[]
    for i,(r,y) in enumerate([(.79,-.209),(1.,.237),(.821,.66),(.413,1.)]):
        rings.append([(sin(tau*j/n+.058*i)*r*ring[j]+.133*y,y+rng.uniform(-.08,.08),
                       cos(tau*j/n+.058*i)*r*ring[j]*.822) for j in range(n)])
    for i in range(3):
        for j in range(n):
            face=[rings[i][j-1],rings[i][j],rings[i+1][j],rings[i+1][j-1]]
            m.face(face,tint([BASALT,SLATE,MOSS][k],rng.uniform(.75,1.19)),radial(tau*(j-.5)/n))
    m.face(rings[-1],tint(MOSS,.98) if k==2 else SLATE,Y)
    return m

def all_models():
    loose=Mesh('35_loose_flower')
    blossom(loose,ORIGIN,.049,Random(35),False)
    yield loose
    yield pick_branch()
    yield plume(True)
    yield plume(False)
    yield fern()
    yield cluster()
    for k in range(3):yield stone(k)
