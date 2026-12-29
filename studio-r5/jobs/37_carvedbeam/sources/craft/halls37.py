from plan37 import *

def pitched(g,w,d,i,h):
    """歇山混合屋面。端角上挑，板瓦纵搭，脊端卷尾。"""
    half=w*.5+1.27
    reach=d*.5+1.27
    rise=1.796+w*.078+(i%3)*.304
    course=round(w/.435)
    lift=.76+.12*(i%4)
    def profile(s,t,a):
        return (s*(half-1.64*t),h+.12+rise*(.46*t+.54*t**2)+lift*abs(s)**5*(1-.63*t),a*reach*(1-t))
    for a in (-1,1):
        ns,nt=[(course,10),(14,6),(8,3)][g.lod]
        rows=[[profile(2*s-1,t,a) for s in seq(ns)] for t in seq(nt)]
        for j in range(nt):
            for k in range(ns):
                p=[rows[j][k],rows[j][k+1],rows[j+1][k+1],rows[j+1][k]]
                uv=[((k+aa)*2*half/(ns*1.21),(j+bb)*reach*.76/nt) for aa,bb in ((0,0),(1,0),(1,1),(0,1))]
                g.face(p,TILE,.91+.105*sin(k*7+j*.27),uv,out=Y)
        # 板下檐枋和封檐板。倾斜山面用实面闭合。
        for k in range(ns):
            p,q=rows[0][k:k+2]
            g.beam(move_y(p,-.133),move_y(q,-.133),.233,.254,EBONY,.014,trim=False)
            if g.lod<2:
                g.beam(move_y(p,-.119),move_y(q,-.119),.255,.056,NAN,.007,trim=False)
        # 檐椽横过封檐板，承每片板瓦的前唇与后搭。挑角另用斜撑接回屋身。
        pans=round(half*2/.72)
        for j in range(pans):
            s=2*(j+.5)/pans-1
            x,y,z=profile(s,0,a)
            if not g.lod:
                g.beam((x,y-.093,z+a*.064),(x,y+.234,z-a*1.034),.23,.147,CEDAR,.012)
            if j%3==0 or j==pans-1:
                g.beam((x,y-.135,z),(x*.814,h-.112,z-a*min(reach-.088,1.44)),.241,.239,RED,.016)
        # 屋架落在收顶板上。次檩沿曲面连接到椽列，近处保留檐底的深浅层次。
        for m in (-.71,-.36,0,.36,.71):
            p=profile(m,.14,a)
            q=(p[0],h-.071,min(abs(p[2]),d*.45)*a)
            g.beam(q,move_y(p,-.064),.175,.184,EBONY,.016)
            g.beam(move_y(p,-.067),move_y(profile(m,.83,a),-.056),.195,.166,NAN,.012)
        if g.lod<2:
            for x in range(course+1):
                k=x*2/course-1
                prev=profile(k,0,a)
                for t in seq(5 if g.lod==0 else 3)[1:]:
                    q=profile(k,t,a)
                    g.tube(move_y(prev,.018),move_y(q,.018),.059,TILE,6 if g.lod==0 else 4,1.24,cap=False)
                    prev=q
                if g.lod==0:
                    g.beam(move_y(profile(k,.0,a),-.124),move_y(profile(k,.31,a),-.134),.136,.198,RED,.013)
        for sign in (-1,1):
            ridge=[profile(sign,j,a) for j in seq(nt)]
            for p,q in zip(ridge,ridge[1:]):
                # 山墙的斜角收口。
                g.face([p,q,(ridge[0][0],h-.17,0)],TILE,.81,out=(sign,0,0))
                g.tube(p,q,.149,TILE,8 if g.lod==0 else 5,1.19,cap=False)
                if g.lod<2:
                    g.tube(move_y(p,.117),move_y(q,.117),.041,BRASS,5,cap=False)
            if g.lod<2:
                end=ridge[0]
                tail=[(end[0]+sign*.303*t,end[1]+.5*t*t,end[2]+a*.265*t) for t in seq(5)]
                for k in range(5):
                    g.tube(tail[k],tail[k+1],.146-k*.026,TILE,6,1.09,.12-k*.026)
    # 檐下收顶，屋顶不透光。飞檐外部留可见的椽阵。
    g.timber((0,h-.093,0),(w+.24,.186,d+.24),EBONY,.018)
    for a in (-1,1):
        e=profile(a,1,1)
        g.beam((0,e[1]-.152,0),e,.405,.379,TILE,.029)
        if g.lod<2:
            path=[(e[0]+a*.812*t,e[1]+.69*t*t-.09*t,0) for t in seq(8)]
            g.sweep(path,.279,.216,TILE)
            g.arc(move_y(e,.325),X,Y,.24,.071,BRASS,n=12,seg=4)
            for k in range(3):
                g.lathe((e[0]-a*(.42*k+.64),e[1]+.095,0),[(0,.151),(.21-k*.042,.132),(.355-k*.054,.026)],BRASS,6)
    if not g.lod:
        g.lathe((0,h+rise+.133,0),[(0,.296),(.218,.317),(.33,.205),(.407,.226),(.743,.023)],BRASS,12)

def roomside(P,gs,center,span,a,style,door,corners,level,name):
    # 立面自下至上，先柱脚和槛墙，再窗和上墙。保留整扇净口。
    def at(x,y,z=0): return pos(center,x,y,z,a)
    def bar(x,y,z,w,h,d,m,b=.007,c=1):
        for g in gs: g.beam(at(x-w/2,y,z),at(x+w/2,y,z),d,h,m,b,c)
    def panel(x,y,w,h,m,th=.24):
        bar(x,y,0,w,h,th,m,.007)
    def wall(x,y,w,h):
        P.block(at(x,y),(w,h,.26),a)
    m=WOOD[style]
    n=INLAY[style]
    half=span/2
    sides=[]
    if door:
        sides=[(-half,-1.59),(1.59,half)]
        P.door(door,center,a,style)
        panel(0,3.642,3.18,1.116,EARTH)
        wall(0,3.642,3.18,1.116)
        bar(0,3.127,.065,3.65,.134,.381,EBONY)
        bar(0,3.43,.175,2.61,.478,.13,EBONY)
        for k in (-1,1):
            bar(0,3.43+k*.197,.243,2.57,.027,.026,n,.003)
            for g in gs: g.beam(at(k*1.661,0),at(k*1.661,3.183),.247,.247,m,.016,roll=-a)
            hp=at(k*1.661,1.54)
            P.block(hp,(.244,3.08,.244),a,'jamb')
            P.lamp(at(k*2.14,2.321,.616),.87,True)
            for g in gs:
                g.beam(at(k*2.14,3.1,.04),at(k*2.14,3.1,.738),.085,.091,EBONY,.009)
                g.tube(at(k*2.14,3.1,.616),at(k*2.14,2.949,.616),.018,BRASS,5)
        bar(0,.015,0,3.162,.03,.326,EBONY,.009)
        P.signs.append([name,xyz(at(0,3.419,.25)),round(a,7),.0085])
    else: sides=[(-half,half)]
    for lo,hi in sides:
        width=hi-lo
        x=(lo+hi)/2
        wall(x,2.1,width,4.2)
        panel(x,.177,width,.354,SLATE,.425)
        panel(x,.696,width,.696,EARTH)
        bar(x,.356,0,width,.086,.48,SLATE,.014,1.18)
        bar(x,.963,0,width,.148,.378,m)
        bar(x,1.018,0,width,.052,.433,n)
        panel(x,3.543,width,1.317,EARTH)
        bar(x,2.905,0,width,.102,.342,m)
        bar(x,3.033,0,width,.044,.283,n)
        count=max(1,round(width/3.62))
        bay=width/count
        for k in range(count):
            base=lo+bay*k
            mid=base+bay*.5
            sw=min((bay-.61),1.94)
            P.put('screen'+str(style),at(mid,1.044,.034),a,(sw/1.94,1,1))
            flank=(bay-sw)*.5
            for sign in (-1,1):
                cx=mid+(sw+flank)*sign*.5
                panel(cx,1.963,flank,1.842,EARTH)
                if level==0:
                    for g in gs[:2]:
                        g.beam(at(cx,.386,.14),at(cx,2.879,.14),.042,.052,m,.005)
            if k>0: corners.append((at(base,0),a))
            P.put('lintel'+str(style),at(mid,3.639),a,(bay/3.2,1,1))
            P.put('cluster'+str(style),at(mid,3.164,.021),a)
            for g in gs[:2]:
                g.beam(at(mid,3.909,.49),at(mid,3.909,1.26),.23,.176,m,.014)
                if level==0:
                    for t in range(3):
                        r=base+(t+.5)*bay/3
                        g.beam(at(r-bay/6+.014,.194,.212),at(r+bay/6-.014,.194,.212),.047,.276,SLATE,.016,.78+.32*((t+k)%3)*.42)
        for g in gs[:1]:
            # 手抹墙脚两根压水线和铜装边。
            for s in (-1,1):
                g.beam(at(lo,.498,.132*s),at(hi,.498,.132*s),.027,.054,RED,.004)
                g.beam(at(lo,.575,.132*s),at(hi,.575,.132*s),.021,.017,n,.003)

def stair(P,gs,o,x,z0,z1,w,h,steps,sidewell=True):
    def q(t,y,u=0): return pos(o,x+u,y,z0+(z1-z0)*t)
    dy=h/steps
    for j in range(steps):
        t,s=j/steps,(j+1)/steps
        y=dy*(j+1)
        p=[q(t,y,-w/2),q(t,y,w/2),q(s,y,w/2),q(s,y,-w/2)]
        P.walk(p,'step')
        for g in gs:
            g.face(p,CEDAR if j%3 else NAN,.91+.04*(j%4),out=Y)
            g.face([p[0],p[1],move_y(p[1],-dy),move_y(p[0],-dy)],EBONY,out=(0,0,1 if z1<z0 else -1))
            if not g.lod:
                g.beam(move_y(p[0],-.027),move_y(p[1],-.027),.064,.051,NAN,.008)
    for a in (-1,1):
        u=a*(w*.5-.022)
        for g in gs:
            g.beam(q(0,-.127,u),q(1,h-.127,u),.175,.375,EBONY,.016)
            g.beam(q(0,1.133,u),q(1,h+1.133,u),.139,.143,RED,.012)
            if g.lod<2:
                g.beam(q(0,.202,u),q(1,h+.202,u),.105,.106,RED,.007)
            for j in range(0,steps+1,2 if g.lod<2 else 4):
                g.beam(q(j/steps,j*dy-.086,u),q(j/steps,j*dy+1.158,u),.094,.094,RED,.008)
                if not g.lod: g.lathe(q(j/steps,j*dy+1.198,u),[(0,.087),(.049,.078),(.091,.017)],BRASS,7)
        for j in range(0,steps,4):
            P.barrier(q(j/steps,j*dy,u),q((j+4)/steps,(j+4)*dy,u),.153,1.18,'stair_rail')
        if sidewell:
            P.rails(q(0,h,u+a*.107),q(1,h,u+a*.107))
    if sidewell:
        P.rails(q(0,h,-w/2),q(0,h,w/2))
    for g in gs:
        # 斜板封底，真实的上下层视线。
        g.face([q(0,-.145,-w/2),q(0,-.145,w/2),q(1,h-.145,w/2),q(1,h-.145,-w/2)],EBONY,out=mul(Y,-1))

def deck(P,gs,x1,x2,z1,z2,y,mat=CEDAR,walk=True):
    if walk:
        P.walk(qr(x1,x2,z1,z2,y),'wood')
        P.overhead(qr(x1,x2,z1,z2,y-.197))
    for g in gs:
        p=qr(x1,x2,z1,z2,y)
        p2=[move_y(q,-.197) for q in p]
        g.face(p2,EBONY,.89,out=mul(Y,-1))
        for i in range(4):
            j=(i+1)%4
            g.face([p[i],p[j],p2[j],p2[i]],EBONY,.82)
        count=max(1,round((z2-z1)/(.354 if not g.lod else 1.24))) if g.lod<2 else 1
        for j in range(count):
            a=z1+j*(z2-z1)/count
            b=z1+(j+1)*(z2-z1)/count
            g.face(qr(x1,x2,a,b,y),mat,.94+.064*sin(j*28),[(x1*.38,a*.78),(x1*.38,b*.78),(x2*.38,b*.78),(x2*.38,a*.78)])
            if not g.lod:
                g.face(qr(x1,x2,a,a+.012,y+.001),EBONY,.71)
                if j%2==0:
                    for x in (x1+.104,x2-.104): g.tube((x,y,a+.135),(x,y+.004,a+.135),.014,BRASS,5)
        if g.lod<2:
            for j in range(1,round((z2-z1)/1.77)):
                z=z1+j*1.77
                g.beam((x1,y-.216,z),(x2,y-.216,z),.168,.201,EBONY,.014)

def house(P,i):
    title,x,z,w,d,levels=HOUSES[i]
    s=i%8
    o=(x,0,z)
    gs=[Geo(j) for j in range(3)]
    sides=[(0,0,d*.5,w,'front'),(pi,0,-d*.5,w,'back'),(pi/2,w*.5,0,d,'east'),(-pi/2,-w*.5,0,d,'west')]
    for level in range(levels):
        y=level*4.2
        corners=[(pos(o,j*w*.5,y,k*d*.5),0 if k==1 else pi) for j in (-1,1) for k in (-1,1)]
        for a,dx,dz,span,side in sides:
            active=(level==0 and (side=='front' or (side=='back' and i in (2,3,4,5)))) or (
                level==2 and ((i==3 and side=='back') or (i==4 and side in ('front','back'))))
            door=f'gate_{i:02}_{level}_{side}' if active else None
            roomside(P,gs,pos(o,dx,y,dz),span,a,s,door,corners,level,title)
        for p,a in corners:
            P.put(f'plinth{s}',p,a)
            P.put(f'post{s}',move_y(p,.42),a)
            P.put(f'cluster{s}',move_y(p,3.18),a)
            P.block(move_y(p,1.96),(.571,3.92,.571),a,'column')
            P.block(move_y(p,.175),(.852,.35,.852),a,'base')
        if level:
            u=5.8 if level==1 else 2.5
            # 楼板绕梯井四分，楼梯从 5 米处向北，再折回。
            L,R=x+u-1.311,x+u+1.311
            B,T=z-4,z+5
            for l,r,b,t in [(x-w/2,L,z-d/2,z+d/2),(R,x+w/2,z-d/2,z+d/2),
                            (L,R,z-d/2,B),(L,R,T,z+d/2)]:
                deck(P,gs,l,r,b,t,y)
            stair(P,gs,move_y(o,y-4.2),u,5 if level==1 else -4,-4 if level==1 else 5,2.622,4.2,24)
            for g in gs:
                for a,dx,dz,span,side in sides:
                    p=pos(o,dx,y,dz)
                    # 连桥口的上沿压条不能挡路。
                    g.beam(pos(p,-span*.5,-.205,.156,a),pos(p,span*.5,-.205,.156,a),.464,.329,RED,.02)
                    g.beam(pos(p,-span*.5,-.099,.36,a),pos(p,span*.5,-.099,.36,a),.127,.06,BRASS,.011)
            P.fixture(f'shelf{(i+level)%3}',pos(o,-w/2+.85,y,1.134), (1.885,2.111,.623),pi/2)
            if i!=4 or level!=2:
                P.fixture('seat',pos(o,-3.66,y,1.536),(.75,.893,.566),pi/2)
                P.fixture('bench',pos(o,-3.526,y,-1.914),(2.521,1.087,1.031))
        P.lamp(pos(o,-2.441,y+2.951,0),1.2,True)
        for g in gs: g.tube(pos(o,-2.441,y+3.768,0),pos(o,-2.441,y+4.109,0),.022,BRASS,5)
    h=levels*4.2
    P.overhead(qr(x-w/2-.12,x+w/2+.12,z-d/2-.12,z+d/2+.12,h-.186))
    # 每个瓦当贴合弧檐，前后裙瓦及滴水。
    width=w+2.54
    count=round(width/.72)
    for a in (-1,1):
        for j in range(count):
            k=2*(j+.5)/count-1
            y=h+.094+(.76+.12*(i%4))*abs(k)**5
            P.put('pan'+str(s),pos(o,k*width/2,y,a*(d/2+1.31)),0 if a>0 else pi,(width/count/.72,1,1),6)
    for j in (-1,1):
        P.put('flag',pos(o,j*(w*.5-.65),3.252,d/2+.661),0,(.732,.924,.732),2)
        for g in gs: g.beam(pos(o,j*(w*.5-.65),3.252,d/2),pos(o,j*(w*.5-.65),3.252,d/2+.692),.091,.093,EBONY,.009)
    # 为绝对坐标建筑网格重设中心，距离计算使用真实楼心。
    for g in gs:
        for k in range(0,len(g.pos),3):
            g.pos[k]-=x
            g.pos[k+2]-=z
        pitched(g,w,d,i,h)
    P.handmade(f'hall{i}',gs,o)
    P.roof_lines.append([x,z,w,d,h,i])
    P.fixture(f'relic{i}',pos(o,-w*.5+1.533,0,d*.5-2.298),(1.353,1.411,.783),0)
    P.mark(f'note_{i}',pos(o,-w*.5+1.533,.92,d*.5-2.298),'story',*TALES[i],2.42)
    P.fixture('shelf'+str(i%3),pos(o,-w/2+.756,0,-1.48),(1.881,2.111,.621),pi/2)
    P.fixture('seat',pos(o,-1.987,0,-d/2+1.37),(.759,.913,.555),.31)
    if i not in (3,4,5):
        P.fixture('seat',pos(o,w*.5-1.923,0,1.018),(.765,.91,.564),-1.57)
        P.fixture('bench' if i%3 else 'feast',pos(o,w*.5-2.263,0,-1.109),
                  (2.526,1.03,1.041) if i%3 else (3.503,1.26,1.619))
    if i==2:
        P.fixture('bench',(-2.22,0,-24.6),(2.521,1.086,1.03))
        P.mark('fit',(-2.1,.97,-24.327),'fit','如合榫台','循着墨线，将提梁扣进两枚暗榫。',2.87)
    if i==4:
        P.fixture('feast',(-2.68,8.4,-86.6),(3.505,1.213,1.616))
        for j in (-1,1):
            for k in (-1,1):
                P.fixture('seat',(-2.68+j*1.127,8.4,-86.6+k*1.437),(.754,.913,.56),pi if k==1 else 0)
        P.mark('table',(-2.208,9.281,-86.278),'table','顶层家宴','席上留了一只空碟，等匣里的米饭上桌。',3.13)
    P.points.append([title,[x,0,z+1.08],[x,0,z+d/2+2.67]])

def town(P):
    for i in range(len(HOUSES)): house(P,i)
    P.fixture('selection',(-2.26,0,-10.46),(2.382,1.194,.978))
    P.fixture('pile',(-4.29,0,-13.979),(2.264,.887,1.127),1.571)
    P.mark('select',(-2.237,1.02,-10.256),'select','听泉挑木','木纹会留在这只匣上。',2.93)
    P.mark('home',(0,0,7.5),'return','回程石','可以在这里记下行程，稍后再来。',2.88)
    P.mark('lookout',(-34,8.4,-67),'view','望脊外廊','往东看，整条巷的屋脊落在脚下。',3.26)
