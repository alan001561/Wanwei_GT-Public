"""以三处岩性突变形成的钙华台池为中心。湍流带、同心堤、干湿线和溅水带随落差变化。"""
import sys
sys.modules["jade"]=__import__("31_mesh")
from jade import *

def sculpt(ctx):
    global obj,place,face_collider,world,solid,rng,P,ROUTES
    obj=ctx.obj
    place=ctx.place
    face_collider=ctx.face_collider
    solid=ctx.solid
    rng=ctx.rng
    world=ctx.world
    P=ctx.P
    ROUTES=ctx.ROUTES
    vault()
    catchments()
    spurs()
    edges()

def radial(o,a,b,h=0,count=54,jitter=.057,phase=0):
    result=[]
    for i in range(count):
        t=tau*i/count
        r=1+jitter*(.701*sin(3*t+phase)+.4*sin(5*t-phase)+.268*cos(8*t+phase)+.14*sin(16*t-phase))
        result.append(shift(o,a*r*cos(t),h,b*r*sin(t)))
    return result

def crag(m,p,rx,rz,h,seed,top=.72,count=11,hue="516e73",collide=False):
    # 风蚀层向瀑心稍倾，顶沿折面，底部扩张入水。
    previous=None
    q=p
    for j,(level,rad,shade) in enumerate(((0,1.13,.48),(.157,1.08,.69),(.284,.83,.82),
            (.299,.97,.88),(.63,.881,.72),(.707,.998,1.03),(.718,.937,1.19),
            (.781,.847,1.07),(.937,top,.69),(1,top*.86,.98))):
        center=shift(q,rx*.136*sin(level*3.77+seed),h*(level-1),rz*.124*sin(seed*.673+2.81*level))
        a=radial(center,rx*rad,rz*rad,0,count,.18,seed+level*.7)
        a=[shift(row,0,min(abs(h)*.019,rx*.137)*sin(seed+i*3.486)) for i,row in enumerate(a)]
        if previous:
            for k in range(count):
                quad=[previous[k-1],previous[k],a[k],a[k-1]]
                m.face(quad,palette(hue,shade*(.95+.126*sin(k*2.78+seed))),TRAV if j in (3,6) else SLATE,sub(a[k],center))
                if collide: face_collider("rock",quad)
        previous=a
    for j in range(count):
        m.face([center,a[j],a[j-1]],palette(hue,1.19),TRAV,UP if h>0 else (0,-1,0))
        if collide: face_collider("rock",[center,a[j],a[j-1]])

def vault():
    m=obj("穹顶·玉壶")
    center=(0,-97.58,-147)
    count=101
    for ring in range(16):
        r=11+ring**1.79*4.42
        y=-min(22,ring*.37+.021*ring**2)
        a=radial(center,r,r*.929,y,count,.043,ring*.39)
        a=[shift(q,0,-(.32+.6*ring)*(1.1+.42*sin(tau*i/count*6)+.36*cos(i*1.27+ring*.52))) for i,q in enumerate(a)]
        if ring:
            for j in range(count):
                q=[old[j-1],old[j],a[j],a[j-1]]
                cc=palette("34485b",1.04+.42*cos(.196*j+ring*.9)+rng.uniform(-.08,.13))
                m.face(q,cc,SLATE,(0,-1,0))
                face_collider("rock",q)
        else:
            for j in range(count): m.face([center,a[j-1],a[j]],"cde7d3",LIT,(0,-1,0))
        old=a
    # 以石缝射入的光斑压住天顶，方向与演示主光相同。
    vein=obj("天光·石隙",shader="haze",lod=2)
    for i in range(6):
        x=-15+i*3.79
        z=-175-i*6.42
        q=[(x,-99,z),(x+2.2,-99,z-1.3),(x+55,-255,z+62),(x+21,-255,z+69)]
        vein.face(q,"d8f6d7",2,Z,[(0,0),(1,0),(1,1),(0,1)])
    # 低处围岩避让两条支谷及高处可步行区域。
    for i in range(90):
        a=tau*i/90
        d=444+22*sin(7*a)+31*sin(12*a)
        p=add(center,pol(a,d))
        if (p[0]>242 and p[2]<-151) or (p[2]<-376 and -267<p[0]<139): continue
        top=shift((p[0],-100,p[2]),0,-rng.uniform(3.74,46.4))
        crag(m,top,rng.uniform(23,50),rng.uniform(38,69),310,i,top=.855,count=11,hue="314c59")
    for i in range(103):
        d=rng.uniform(63,339)
        a=tau*i/103
        p=add(center,pol(a,d))
        height=rng.uniform(8.71,59)
        if p[2]<-133 and d<319: height=min(height,9.8 if p[2]<-206 else 19)
        q=shift(p,0,-height)
        crag(m,q,rng.uniform(1.4,6.56),rng.uniform(1.41,6.63),-height+1.4,i*1.637,.119,7,"49646a")
    # 三道无玩家可达面的外缘岩壳是此区终止面，东、北仅剔除已冻结开口。
    shell=obj("外缘·盲岩")
    for along in (0,2):
        for s in (-1,1):
            gate=None
            if along==0 and s==1: gate=-544
            if along==2 and s==-1: gate=672
            def local(t,y):
                edge=(-2048 if s<0 else 2047.984)
                return (edge,y,t) if along==0 else (t,y,edge)
            spans=[-2048,2047.984] if gate is None else [-2048,gate-6,gate+6,2047.984]
            for i,(a,b) in enumerate(zip(spans,spans[1:])):
                lows=[(-679,-96.25)] if gate is None or i!=1 else [(-679,-300),(-290,-96.25)]
                for y0,y1 in lows:
                    pts=[local(a,y0),local(b,y0),local(b,y1),local(a,y1)]
                    shell.face(pts,"233e4c",SLATE,sub(O,pts[0]))
                    face_collider("rock",pts)

def pool(label,center,a,b,level):
    """由内向外，台池和白色矿边共形。缺口随溢流方向，在跌水正上方收低。"""
    phase=level*1.04
    water=obj("镜水·"+label,"pool")
    shelf=obj("玉阶·"+label)
    count=71
    def rim(amount,y=0):
        return radial(center,a*amount,b*amount,y,count,.043,phase)
    old=None
    for f in (.269,.667,.906,.967,1):
        row=rim(f)
        for j in range(count):
            def uv_at(t,x): return ((x*cos(tau*t/count)+1)*.5,(x*sin(tau*t/count)+1)*.5)
            if old:
                pts=[old[j-1],old[j],row[j],row[j-1]]
                uv=[uv_at(j-1,oldf),uv_at(j,oldf),uv_at(j,f),uv_at(j-1,f)]
            else:
                pts=[center,row[j],row[j-1]]
                uv=[(.5,.5),uv_at(j,f),uv_at(j-1,f)]
            water.face(pts,"69c3bc",level+1,UP,uv)
        old=row
        oldf=f
    for j,(radius,h,col) in enumerate(((.973,-.21,"569c95"),(1.017,.462,"f4e9be"),
                 (1.055,.521,"d9e2bd"),(1.081,.196,"97beb0"),(1.093,-.316,"609889"),
                 (1.08,-.421,"d1cf9f"),(1.032,-1.61,"9dab91"),(1.008,-2.33,"648f89"),
                 (.978,-4.06,"a5b797"),(.942,-6.61,"728d75"),(.886,-11.7,"486565"),
                 (.952,-17.371,"557e74"),(.861,-30,"31525a"),(.805,-45,"537371"),
                 (.742,-71,"37505a"),(.8,-91,"2f4855"))):
        row=[]
        for i,pt in enumerate(rim(radius,h)):
            t=tau*i/count
            noise=.314*sin(7*t+level)+.182*sin(13*t)+.079*sin(19*t)
            lip=max(0,1-abs(t-pi*.5)/.706)*1.63 if level<3 else 0
            row.append(shift(pt,0,noise*(.315+min(abs(h)*.19,2.7))-lip))
        if j:
            for i in range(count):
                pts=[old[i-1],old[i],row[i],row[i-1]]
                n=add(sub(row[i],center),(0,12 if j<3 else 0,0))
                shelf.face(pts,palette(col,.984+.045*sin(i*.421+j*.36)),TRAV if j<10 else SLATE,n)
                if j>=3: face_collider("rock",pts)
        old=row
    world["volumes"].append(dict(label=label,center=center,rx=a,rz=b))
    for i in range(21):
        t=tau*i/21
        if abs(t-1.57)<.871: continue
        edge=shift(center,a*1.031*cos(t),-.16,b*1.029*sin(t))
        for s in range(3):
            tall=rng.uniform(.65,2.67)
            bottom=shift(edge,s*.372,0,s*.348)
            middle=shift(bottom,.274*cos(t),tall*.8,.262*sin(t))
            tip=shift(bottom,.45*cos(t),tall,.391*sin(t))
            rod(shelf,bottom,middle,.213,"78c5b7",CRYSTAL,6,.263)
            rod(shelf,middle,tip,.263,"d2e0bb",CRYSTAL,6,.013)

def sheet(label,src,dst,width,level):
    m=obj("乳瀑·"+label,"fall")
    froth=obj("瀑缘·"+label,"foam",lod=2)
    mist=obj("水雾·"+label,"haze",lod=2)
    # 三维实心跌水。背面、前表面、两边和唇部以同一曲线闭合，厚度 1.5–3.4 m。
    def pt(u,t,back=0):
        x=lerp(src,dst,t)[0]+(u-.5)*width*(1+.214*t*t+.053*sin(t*9+level))
        y=lerp(src,dst,t*t)[1]+.39*sin(u*13+level)*(1-t)
        z=lerp(src,dst,t)[2]+(.74+.76*t)*sin(15*u+level+t*3)+.363*sin(39*u+t*7)
        return (x,y,z-back*(2.41+.63*sin(13*u+t)+.28*cos(23*t)))
    N=36
    M=29
    for j in range(M+1):
        t=j/M
        front=[pt(i/N,t) for i in range(N+1)]
        back=[pt(i/N,t,1) for i in range(N+1)]
        if j:
            t0=(j-1)/M
            for i in range(N):
                u=i/N
                u1=(i+1)/N
                uv=[(u,t0),(u1,t0),(u1,t),(u,t)]
                for f,g,s in ((old,front,1),(last,back,-1)):
                    m.face([f[i],f[i+1],g[i+1],g[i]],"9be9dc",level+1,(0,.36*(1-t),s),uv)
            for i in (0,N):
                m.face([old[i],last[i],back[i],front[i]],"e1fff3",level+1,(i-N*.5,0,0),
                       [(0,t0),(.031,t0),(.031,t),(0,t)])
        if j in (0,M):
            for i in range(N):
                m.face([front[i],back[i],back[i+1],front[i+1]],"d7f3da",level+1,UP if j==0 else (0,-1,0),
                       [(i/N,t),(i/N,t-.026),((i+1)/N,t-.026),((i+1)/N,t)])
        old=front
        last=back
    # 独立的细流在主幕前方留出可见视差。
    for i in range(16):
        u=rng.uniform(-.054,1.066)
        start=rng.uniform(.02,.293)
        end=rng.uniform(.813,1.02)
        w=rng.uniform(.046,.264)
        t0=start
        for j in range(16):
            t=lerp((start,0,0),(end,0,0),(j+1)/16)[0]
            def ribbon(T,s):
                return shift(pt(u,T),w*s*(1+.09*sin(i+12*T)),0,.314+1.52*sin(T*pi)+.044*i)
            froth.face([ribbon(t0,-1),ribbon(t0,1),ribbon(t,1),ribbon(t,-1)],"c6ffff",1,Z,
                       [(0,t0),(1,t0),(1,t),(0,t)])
            t0=t
    for i in range(23):
        p=shift(dst,rng.uniform(-width*.61,width*.61),.537,rng.uniform(-3.8,4.8))
        height=rng.uniform(3.1,15.81)
        v=pol(rng.uniform(-.729,.729),rng.uniform(2.46,7.331))
        mist.face([sub(p,v),add(p,v),shift(add(p,v),2.6,height,1),shift(sub(p,v),1,height,1.6)],
                  "bbefe7",1,Z,[(0,1),(1,1),(1,0),(0,0)])
    for j in range(5):
        width1=(j+1)*2.229
        a=radial(shift(dst,0,.41+.024*j),width*.47+width1,width1,0,39,.083,j*.43)
        b=radial(shift(dst,0,.44+.024*j),width*.47+width1+.743,width1+.69,0,39,.088,j*.43)
        for i in range(39):
            froth.face([a[i-1],a[i],b[i],b[i-1]],"edffeb",2,UP,
                       [((i-1)/39,0),(i/39,0),(i/39,1),((i-1)/39,1)])
    world["sources"].append(dict(label=label,top=src,foot=dst,width=width,thickness=dist(pt(.5,.5,0),pt(.5,.5,1))))

def catchments():
    pool("泉眼",(13,-117.57,-270),22,27,0)
    pool("风池",(4,-195.46,-202),26.8,31.83,1)
    pool("石乳池",(-2,-275.64,-137),33.81,35.07,2)
    # 低池的流出端在吊篮下方，岸线从旧桥底部向东转折。
    pool("滴青潭",(-6,-350.234,-72),40.35,31.431,3)
    sheet("云梳",(11,-117.364,-246),(6,-195.766,-199),18.44,0)
    sheet("玉带",(2,-195.37,-174),(-3,-275.884,-137),25.117,1)
    sheet("碎珠",(-6,-275.479,-105),(-11,-350.612,-74),29.6,2)
    lake=obj("沉玉泽","pool")
    center=(0,-355.17,-135)
    a=radial(center,503,482,0,79,.068)
    for i in range(len(a)):
        lake.face([center,a[i],a[i-1]],"388888",6,UP,[(.5,.5),(.5+.474*cos(i*tau/79),.5+.474*sin(i*tau/79)),
                   (.5+.474*cos((i-1)*tau/79),.5+.474*sin((i-1)*tau/79))])

def spurs():
    m=obj("碧落·重崖")
    # 左右收束，给镜头留出中间的负形，不掩盖三道白瀑。
    for x,y,z,w,h,b in [
        (-60,-284,-120,12,86,17),(58,-279,-146,13,96,17),(-55,-213,-191,13,176,12),
        (49,-203,-212,15,164,17),(12,-129,-290,21,242,16),(-36,-128,-269,19,235,13),
        (82,-155,-212,18,221,17),(67,-177,-191,13,193,13),(-75,-163,-252,12,217,13),
        (-118,-166,-254,22,216,18),(-154,-216,-99,25,164,18),(120,-189,-141,19,193,24),
        (-214,-222,-67,28,141,23),(141,-213,-83,14,172,15),(217,-252,-7,11,110,18),
        (-87,-273,8,27,107,22),(113,-289,22,9,92,18),(48,-330,-68,5,54,9)]:
        crag(m,(x,y,z),w,b,h,rng.random()*13,.58,14,"436768")
    for i in range(49):
        t=tau*i/49
        d=305+45*sin(t*8.4)
        q=add((0,-356,-114),pol(t,d))
        if q[2]<-399 or (q[2]<-274 and q[0]>91): continue
        h=60+126*(1+sin(t*7+.56))*.5
        crag(m,shift(q,0,h),rng.uniform(4.8,16.7),rng.uniform(6,15),h+32,t*3.41,.613,9,"385762")
    # 路下天然石柱，柱径和高度按下层路径避让。开孔留出桥下与吊篮。
    sampled=[p for r in ROUTES for p in r["points"]]
    for i,r in enumerate(ROUTES):
        if r["kind"] in ("bridge","seam","sill"): continue
        bank=None
        for j,p in enumerate(r["points"][2:-2:3]):
            if p[1]<-328 or p[0]>2009 or p[2]<-2008: continue
            lower=[q for q in sampled if q[1]<p[1]-12 and abs(q[0]-p[0])<43 and abs(q[2]-p[2])<43]
            radius=8.7 if len(lower)==0 else min(8.7,min(((q[0]-p[0])**2+(q[2]-p[2])**2)**.5 for q in lower)*.59-4.71)
            if radius<2.12: continue
            if dist((p[0],0,p[2]),(7.35,0,-48.55))<radius+1.7: continue
            bank=obj("岩柱·"+str(i)+"·"+str(j//8))
            crag(bank,shift(p,0,-6.93),radius,radius*1.14,p[1]+388,rng.uniform(.02,12),.69,7,"416567")

def edges():
    # 随水流自然聚集的荧萤与沿岩垂下的藤，按焦点卸载。
    m=obj("岸生·垂帘",lod=2)
    for j in range(126):
        t=tau*j/126
        center=world["volumes"][(j*7)%3]
        if .583<t<2.472: continue
        a,b=center["rx"],center["rz"]
        p=shift(center["center"],a*1.094*cos(t),-.58,b*1.094*sin(t))
        length=rng.uniform(1.459,7.366)
        pts=[shift(p,.163*sin(k*.843+t),-k*length/12,.223*cos(k*.812)) for k in range(13)]
        pipe(m,pts,.049,"45775b",MOSS,4)
        for i,q in enumerate(pts[:-1]):
            s=(-1)**i
            tip=shift(q,s*.344,-.572,.242)
            m.face([q,shift(q,s*.329,-.168,.083),tip,shift(q,s*.086,-.332,.111)],
                   "84ab66" if i%3 else "64a06c",LEAF,Z)
    for j,(key,first) in enumerate((("桥头",.67),("泉房",-.72),("瀑脚",.66),("天井",-.31))):
        for i in range(6):
            p=P[key]
            place(("水烛","蕨尾","石耳")[i%3],add(p,pol(first+.112*i,6.65 if j==3 else 7.504)),
                  i*.428,.56+.13*i,1)
