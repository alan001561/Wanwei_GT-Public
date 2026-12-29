"""沿长路辨方向。窑、井架、潮尺与泉洞均在主路视线内，行走线优先。"""
from quay36_place import *
from quay36_signs import waymark

def marks(w,ref,title,at,key,eye):
    w.special.setdefault("landmarks",[]).append(dict(id=KEY+ref,title=title,base=roundp(at),road=key,eye=roundp(eye)))

def fork(w,east):
    # 三路交会处展开为落水洞。每个方向只保留实际通行弧段开口。
    c=w.nodes["fork_e" if east else "fork_s"]
    directions=[(-1,0,0),X,Z] if east else [X,Z,(0,0,-1)]
    rng=Random(362073 if east else 367556)
    lateral=[.17,.89,.48] if east else [.342,.51,.817]
    previous=None
    count=76
    center=move(c,U,29.6 if east else 34.9)
    for j in range(count+1):
        a=TAU*(j%count)/count
        d=radial(1,0,a)
        r=47+4.217*cos(5*a+lateral[0])+2.883*sin(9*a)
        t=1+.064*cos(4*a+lateral[2])
        profile=[(r*1.067,-10),(r,-1.64),(r*.963,5.11),(r*.94,11.71),
                 (r*.765,17.613),(r*.479,23.83*t),(r*.133,28.64*t)]
        loop=[move(move(c,d,u),U,h) for u,h in profile]
        if previous:
            mid=radial(1,0,a-pi/count)
            opening=any(dot(mid,f)>.903 for f in directions)
            for k in range(4 if opening else 1,len(loop)):
                q=[previous[k-1],previous[k],loop[k],loop[k-1]]
                part=w.mesh(av(q),"far")
                for tri in [q[:3],(q[2],q[3],q[0])]:
                    part.face(tri,18 if k!=3 else (19 if east else 31),.551+rng.random()*.18,norm(sub(c,av(tri))))
            w.mesh(c,"far").face([center,previous[-1],loop[-1]],18,.683,mul(U,-1))
            w.mesh(c,"far").face([move(c,U,-9),loop[0],previous[0]],26,.642,U)
            # 小水湾收住栈道下回水，口沿砌墙蜿蜒到底。
            def lagoon(x):return move(move(c,U,-2.299),x,43)
            w.mesh(c,"river").face([move(c,U,-2.299),lagoon(d),lagoon(radial(1,0,a-pi*2/count))],23,.806,U)
            if not opening and j%2==0:
                p=move(move(c,mid,rng.uniform(25,39)),U,-7.)
                w.put("rock%d"%(j%3),p,a,(6.69,rng.uniform(7.,12.),6.47),3)
            if j%3==1:
                start=move(c,mid,rng.uniform(9.,26.))
                m=w.mesh(c,"far")
                m.rod(move(start,U,rng.uniform(11.,18.)),move(start,U,26.93),.143,18,8,tip=2.861)
        previous=loop
    mat=4 if east else 5
    w.tiles(c[0]-10,c[0]+10,c[2]-10,c[2]+10,c[1]+.0025,mat)
    m=w.mesh(c)
    m.slab(move(c,U,-2.524),(19.989,3.717,19.989),0,.056,flag=3)
    # 环形沙石镶带，中心留净。每条来路在外圈都有实体地标。
    for i in range(48):
        theta=TAU*i/48
        q=move(c,radial(1,0,theta),6.285)
        w.mesh(q,"fine").slab(move(q,U,-.032),(.21,.079,.793),11 if i%4==0 else 1,.009,-theta)
    signs=[((8.207,0,-4.71),"东"),((4.796,0,8.073),"泉"),((-8.1,0,4.84),"归")] if east else [
        ((8.07,0,4.831),"泉"),((-4.827,0,8.104),"南"),((4.782,0,-8.303),"归")]
    for v,g in signs:waymark(w,add(c,v),phi(mul(v,-1)),g,mat)
    # 地势间的两座作坊隔河呼应，桩腿下沉至岩床。
    for j in range(3):
        q=add(c,(-11.56+j*10.014,1.067+.334*j,-19.555)) if east else add(c,(-18.982,.533+j*.255,-10.391+j*10.608))
        r=0 if east else pi/2
        w.put(["store","kitchen","teahouse"][j],q,r,1.096,2)
        m.slab(move(q,U,-.33),(8.136,.66,8.136),1,.029)
        for s in (-1,1):
            for t in (-1,1):
                post=add(q,(3.451*s,-.548,3.431*t))
                m.rod(move(post,U,-10.7),post,.263,7,9)
                m.rod(move(post,U,-4.62),move(post,U,-4.197),.33,0,10)
            eye=add(q,yaw((s*2.031,2.363,4.435),r))
            w.put("lantern",eye,r,1.45,2)
            m.rod(move(eye,U,1.632),add(q,yaw((s*2.031,4.082,3.601),r)),.073,7,7)
        for k in range(2):
            v=add(q,yaw((-.734+k,0,2.738),r))
            w.put(("jar1" if j%2 else "bundle2"),v,r,1.,1)
    if east:
        support=add(c,(-4.41,.521,-13.468))
        m.slab(move(support,U,-2.173),(7.483,4.346,6.261),4,.041,flag=3)
        w.put("firemouth",support,0,1.024,2)
        w.light_points.append(roundp(add(support,(0,1.06,3.11))))
        marks(w,"east_kiln","烧窑岔",support,"fork_e",c)
    else:
        support=add(c,(-12.914,.061,3.657))
        m.slab(move(support,U,-2.49),(5.945,4.98,6.244),1,.077,flag=3)
        w.put("lift",support,pi/2,1.72,2)
        marks(w,"south_well","分水埠",support,"fork_s",c)

def gate_mouth(w,entry):
    # 延长段由内向外收至冻结拱，仅触及离口 16 米的横断面。近口不增加任何侵入净空的装饰。
    c,d,s=entry["center"],entry["out"],entry["along"]
    def here(t,u,h):return move(move(move(c,d,-t),s,u),U,h)
    m=w.mesh(here(35,0,0),"arch")
    rings=[]
    stages=[(16,1,1),(21,1.194,1.098),(29,1.343,1.446),(43,1.711,1.952),(61,2.761,2.615)]
    for t,rise,lift in stages:
        loop=[here(t,u*rise,(h if h>0 else -8)*lift) for u,h in entry["profile"]]
        if rings:
            old=rings[-1]
            for k in range(1,len(loop)):
                q=[old[k-1],old[k],loop[k],loop[k-1]]
                for tri in (q[:3],(q[0],q[2],q[3])):
                    m.face(tri,1 if t==21 else 18,.69,norm(sub(here(t,0,1),av(tri))),flag=3 if t==21 else 0)
        rings.append(loop)
    # 护券落在端面内侧，厚度避开 16 米承接段。
    for i in [0,1]:
        t=17.08+i*4.38
        r=1.031+i*.176
        points=[here(t,u*r,h*(1.016+.087*i)) for u,h in entry["profile"]]
        for j in range(1,7):
            a,b=points[j-1],points[j]
            m.timber(a,b,.47,.49,0)
            for j1 in range(4):
                p=mix(a,b,.125+.25*j1)
                m.rod(move(p,d,-.236),move(p,d,-.272),.081,11,8)
        for u in (-1,1):
            x=here(t,6*r*u,0)
            m.slab(move(x,U,-2.128),(.871,4.627,.916),1,.05)
    # 独立终点的木栅在运行时解除。石记在 22 米内侧，保留所有 16 米的平段。
    waymark(w,here(22,-4.172,0),phi(mul(d,-1)),entry["label"],0)
    for sign in (-1,1):
        pts=[here(t,sign*h,y) for t,h,y in [(16,5.99,-.028),(22,5.561,-.059),(35,4.682,-.229),(47,3.399,-.521),(55,3.703,-.928)]]
        for j in range(1,len(pts)):
            q=[pts[j-1],pts[j],move(pts[j],s,sign*9.339),move(pts[j-1],s,sign*8.971)]
            m.face(q,26,.742,U)
        for j in range(3):
            q=here(26+j*7,(8.507+j*.781)*sign,-6.75)
            w.put("rock%d"%j,q,phi(d)+j*.67,(2.78,4.15,4.38),3)
    m.face([here(16,-11,-4.854),here(16,11,-4.854),here(61,11,-4.82),here(61,-11,-4.82)],18,.71,U)

def bank_sights(w):
    # 沿水侧设短作业台，基座在河床以下。切台与路面之间留排水缝，不在行走线中添台阶。
    entries=[
        ("eastern",.286,"柴窑口","firemouth",1,0.,1.046),
        ("eastern",.771,"沉梁井","lift",1,1.,1.266),
        ("e_end",.587,"雨釉架","porcelain",1,0.,1.),
        ("southern",.462,"七汊芦湾","reeds",-1,0.,1.),
        ("s_end",.643,"留火台","firemouth",-1,0.,.802),
        ("estuary",.583,"悬筹瀑","fall",1,10.,1.)]
    rng=Random(369017)
    for i,(name,t,title,kind,sg,slide,scale) in enumerate(entries):
        path=w.paths[name]
        p,d,s,grade=path.frame(path.total*t+slide)
        across=mul(s,-sg)
        face=phi(mul(across,-1))
        def q(span,h,along=0.):return move(move(move(p,across,span),U,h),d,along)
        m=w.mesh(p)
        g=q(7.732,0)
        marks(w,"bank%02d"%i,title,g,name,p)
        if kind!="fall":
            m.slab(q(7.732,-3.172),(7.251,6.344,6.97),1 if i%2==1 else 4,.073,face,flag=3)
            m.slab(q(7.732,-.163),(7.582,.286,7.096),0,.038,face)
        if kind=="firemouth":
            w.put(kind,g,face,scale,2)
            w.light_points.append(roundp(q(7.732-scale*3.24,.991*scale)))
            w.sources.append(["fire",roundp(q(7.732-scale*2.26,.77)),title])
            for sign in (-1,1):
                for j in range(4):
                    for k in range(3):
                        at=q(5.144+.426*k,.085+.174*j,sign*(2.818+.05*j))
                        o=face+pi*.5*(j%2)
                        m.slab(at,(.409,.168,.389),2 if j%2==0 else 4,.011,o,rough=.003,chips=(j==0))
                w.put("jar2",q(7.59,0,2.877*sign),face,.979,1)
            if i==0:
                for j in range(4):
                    u=q(9.91,0,-2.888+j*1.843)
                    w.put("jar0",u,face,1.2,1)
            else:
                for sign in (-1,1):
                    a=q(5.084,0,sign*3.12)
                    m.timber(a,move(a,U,4.37),.167,.167,7)
                    m.timber(q(5.084,3.665,sign*3.12),q(5.084,4.279,sign*2.461),.124,.131,8)
                    w.put("lantern",q(5.084,2.786,sign*2.747),face,1.151,1)
                    m.rod(q(5.084,4.124,sign*2.747),q(5.084,4.285,sign*2.747),.026,11,8)
                m.timber(q(5.084,4.25,-3.356),q(5.084,4.25,3.356),.217,.173,7)
        elif kind=="lift":
            w.put(kind,g,face,scale,2)
            for j in range(4):
                a=q(5.344+j*.773,.257,-2.572)
                b=q(7.889+j*.762,.374,2.496)
                m.timber(a,b,.417,.547,7)
                m.rod(move(a,U,.179),move(a,U,.348),.047,11,9)
            for sign in (-1,1):
                w.put("bollard",q(5.044,0,sign*2.964),face,.81,1)
        elif kind=="porcelain":
            for row in range(2):
                depth=6.289+row*2.97
                for j in range(3):
                    h=.392+j*.842
                    m.slab(q(depth,h),(5.422,.109,.773),7,.016,face)
                    for k in range(7):
                        where=q(depth,h+.0545,(k-3)*.701)
                        w.put("jar%d"%([1,2,1,0][(j+k+row)%4]),where,face+rng.uniform(-.42,.42),rng.uniform(.71,1.06),1)
                for v in (-2.539,0,2.539):
                    m.timber(q(depth+.313,0,v),q(depth+.313,2.973,v),.153,.157,7)
                for b in (-1,1):
                    m.timber(q(depth,2.976,b*2.722),q(depth,3.127,-b*2.721),.146,.127,8)
            for j in range(12):
                a=q(5.328,2.889,j*.487-2.69)
                b=q(9.897,3.288,j*.487-2.69)
                m.timber(a,b,.48,.089,8)
        elif kind=="reeds":
            # 七片向上游挑出的窄长石舌拦泥，水烛随势聚生。
            for j in range(7):
                offset=-3.126+j*1.031
                a=q(5.246,0,offset)
                reach=3.24+2.407*sin(pi*(j+.34)/7)
                b=q(5.246+reach,.06,offset+.161)
                m.timber(a,b,.649,.361,26,.716)
                for k in range(8):
                    pt=move(mix(a,b,(k+.54)/8),U,.174)
                    w.put("grass3",move(pt,d,rng.uniform(-.142,.142)),rng.random()*TAU,rng.uniform(1.41,2.94),1)
            w.put("willow",q(9.752,-.031,-2.746),face,1.24,2)
            w.put("lift",q(4.861,0,.116),face,.775,2)
        else:
            # 岩顶裂隙的五股薄水随高度摊开，水幕底部落入已有河道。
            for j in range(5):
                base=(j-2)*.85
                q0=q(8.426,11.287,base)
                m.rod(q0,move(q0,U,20.5),.31,31,8,tip=2.707)
                prev=None
                for k in range(22):
                    u=k/21.
                    x=8.426-1.1*u+.037*sin(k*.539)
                    y=11.317-13.224*(.212*u+.788*u*u)
                    b=base+sin(3*u+j*2.71)*.156
                    a=.139+.226*u+.068*sin(k*2.155)
                    pts=[q(x,y,b-a),q(x-.04,y,b+a)]
                    if prev:
                        sheet=w.mesh(pts[0],"flow")
                        for tri in [(prev[0],prev[1],pts[1]),(prev[0],pts[1],pts[0])]:
                            sheet.face(tri,23,.773,mul(across,-1))
                    prev=pts
            for sign in [-1,1]:
                a=q(4.655,-5.21,sign*3.79)
                m.rod(a,move(a,U,10.15),.162,7,9)
                m.rod(move(a,U,9.147),move(a,U,9.642),.219,11,8)
            for j in range(13):
                a=-3.8+j*7.6/13
                b=a+7.6/13
                def line(v):return q(4.655,3.249+.063*v*v,v)
                m.timber(line(a),line(b),.049,.051,8)
                loc=line((a+b)*.5)
                m.rod(loc,move(loc,U,-.523),.017,9,7)
                m.slab(move(loc,U,-.65),(.231,.495,.054),9 if j%3 else 10,.012,face+.087*j)
            w.sources.append(["river",roundp(q(7.461,-1.5)),"垂泉入河"])
        # 每个停靠点留下不同的出水沟和风化槽，不占中线。
        for j in range(4):
            p0,d0,s0,g0=path.frame(path.total*t+slide+4.622+j*1.372)
            a=move(move(p0,s0,-2.889*sg),U,-.159)
            w.put("gutter_%02d"%(1+(i+3*j)%8),a,phi(d0)+pi/2,1,1,slope_x=-g0)

def finish_valleys(w):
    fork(w,True)
    fork(w,False)
    for entry in w.gates:gate_mouth(w,entry)
    bank_sights(w)
