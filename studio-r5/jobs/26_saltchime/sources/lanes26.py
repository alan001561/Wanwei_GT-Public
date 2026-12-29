"""循软硬岩层铺设的盐路。所有控制点相对 Spawn，以 (东、高、南) 米书写。"""
from stone26 import *
from delta26 import bedrock,bloom,crystal
from arcade26 import lantern,gong,drape

HUB=(0,0,0)
N0=(0,-1,-221)
N1=(248,-28,-866)
E1=(796,-28,-241)
S1=(322,-31,826)
N2=(672,-60,-1968)
E2=(1968,-60,-544)
S2=(672,-72,1968)
GATES=[
    ('D26_27','东 · 海眼',E2,(1,0,0),(0,0,1)),
    ('D21_26','北 · 风井',N2,(0,0,-1),(1,0,0)),
    ('D26_31','南 · 煨云',S2,(0,0,1),(1,0,0))]
PROFILE=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]

def describe(a,key,title,points,places,mode='trail',w=5.):
    a.layout['paths'].append({'id':key,'name':title,'points':points,'from':places[0],'to':places[1],'mode':mode,'width':w})

def distance_table(pts):
    distances=[0.]
    for p,q in zip(pts,pts[1:]):
        distances.append(distances[-1]+length(sub(q,p)))
    return distances

def bearing(pts,k):
    a=pts[max(0,k-1)]
    b=pts[min(len(pts)-1,k+1)]
    return unit((b[0]-a[0],0,b[2]-a[2]))

def gate(art,index):
    key,name,start,d,t=GATES[index]
    pos=add(start,mul(d,80))
    def v(inward,side=0,height=0):
        return tr(add(mul(d,-inward),mul(t,side)),0,height)
    design=art.make('26_throat%d'%index)
    distances=[80,74,66,58,49,38,26,16,10,5,0]
    # 最后 16 米只用深板岩，取样恰落在顶点。屋檐、灯和封缆均在我侧。
    rows=[]
    ceiling=[]
    for f in distances:
        k=clamp((f-16)/64)
        rows.append([v(f,s) for s in [-6,-3,0,3,6]])
        ceiling.append([v(f,s*(1+.29*k*(h>0)),h*(1+k*.59)) for s,h in PROFILE])
    design.net(SLATE,rows,lambda j,i:['697b8b','75889a','788797','75889a','697b8b'][i],collision=1,up=True)
    design.net(CLIFF,ceiling,lambda j,i:tint('50677f',.72+.27*sin(i*pi/6)+.06*cos(j)),collision=2)
    for f in [19,29,43,66]:
        k=clamp((f-16)/64)
        spine=[v(f,s*(1+.29*k*(h>0))*.97,h*(1+k*.59)*.98) for s,h in PROFILE]
        design.tube(SLATE,spine,.286,'8593a0',9)
        for side in [-1,1]:
            design.tube(BRASS,[v(f,side*5.67,.7),v(f,side*5.67,1.02)],.323,'ce9049',10)
            if f in [19,43]:
                p=v(f,side*5.18,3.16)
                lantern(design,p,1.21)
                design.tube(WOOD,[v(f,side*6.,3.96),v(f,side*5.,3.96)],.08,'8b442e',8)
    art.place(design,pos,end=345)
    curtain=art.make('26_endline%d'%index)
    # 封缆背后悬一幅防潮苫布，贴合拱洞，不让封闭边口透出空白背景。
    # 织物、缝线、系扣和缆穗归入同一件，宿主解除封缆时整件撤下。
    def hang(u,y):
        t=cos(u*pi*1.5+.033*y)+.28*sin(u*13.7+y*.11)
        return v(9.641+.087*t+.068*cos(.67*y),u,y)
    def crown(u): return 10.-.25*min(4,abs(u))-max(0.,abs(u)-4.)
    ground_tone=['255d6d','325276','6f4235'][index]
    for section in range(12):
        left=section-6
        threads=[left+j*.125 for j in range(9)]
        rows=[[hang(u,h) for u in threads] for h in [0,.127,.24,.31,.97,1.64,1.69,1.83,2.46,3.72,4.74,5.5,5.63,5.84,6.5]]
        rows.append([hang(u,crown(u)) for u in threads])
        curtain.net(CLOTH,rows,lambda j,i:tint('d3995e' if j in (2,6,12) else ground_tone,
            .71+.22*cos((i+section*8)*.61)+.071*(section%2)))
        curtain.tube(LACE,[hang(left,h) for h in [0,.82,1.78,3.02,4.93,6.5,crown(left)]],.027,'c68d55',5)
    def stitch(path,wire,tone):
        curtain.tube(LACE,[v(9.885,u,h) for u,h in path],wire,tone,6)
    for i in range(3):
        z=i*.043
        stitch([(j*.146,3.62+.171*sin(.47*j+index)+.36*sin(.114*j)+z) for j in range(-40,41)],.024,'72b1af' if i else 'e4be7c')
    for i in [-2,-1,0,1,2]:
        x=i*2.272
        s=1. if not i else .51
        for z in [1.,.82]:
            stitch([(x+u*s*z,3.58+h*s*z) for u,h in [(0,1.61),(.94,0),(0,-1.61),(-.94,0),(0,1.61)]],.035,'f7cc84')
        for n in range(3+index):
            x0=x+(n-(2+index)/2.)*.198*s
            h0=.684*s*(1.-.26*abs(n-(2+index)/2.))
            stitch([(x0,3.58-h0),(x0,3.58+h0)],.036,'edb665')
    for sign in [-1,1]:
        for j in range(4):
            s=sign*(.39+1.43*j)
            y=crown(s)-.27
            curtain.tube(BRASS,[v(9.78,s,y),v(9.82,s,y+.34)],.09,'cf9656',7)
            curtain.tube(LACE,[v(9.87,s,y),v(9.94,s*.991,y-.69),v(9.93,s*.981,y-.87)],.038,'bf7842',6)
            curtain.bead(BRASS,v(9.93,s*.981,y-.996),(.118,.16,.11),'e0ae65',8,5)
    for y in [.68,1.33]:
        curtain.tube(LACE,[v(10.,s,y-.24*cos(s*pi/12)) for s in range(-6,7)],.04,'e4aa60',7)
    for i in range(9):
        q=v(10.,(i-4)*1.27,1.33-.24*cos((i-4)*1.27*pi/12))
        curtain.net(RIBBON,[[tr(add(q,mul(t,x)),0,-k*.11) for x in [-.169,.169]] for k in range(5)],lambda j,k:'eabb6c' if j==3 else 'c44e33')
    art.place(curtain,pos,end=170,key=key)
    art.layout['gates'].append({'id':key,'name':name,'p':pos,'axis':d,'side':t,'stop':add(pos,v(10)),'profile':PROFILE,'material':'deep_slate_01','part':design.name})
    describe(art,'tail'+str(index),name,[add(pos,v(f)) for f in [80,66,38,26,16,12,10.7]],(key+'_hall',key),'gate',6.)

def road_props(art):
    o=art.make('26_beacon')
    o.lathe(SLATE,(0,0,0),[(0,.34),(.159,.352),(.301,.279),(.42,.222),(.44,0)],'617588',8)
    o.column((0,.407,0),.13,2.76,'82462e',n=9,solid=False)
    o.block((0,0,0),.327,3.12,8)
    for h in [.613,2.33,2.485,2.966]: o.ring(BRASS,(0,h,0),.135,.035,'e2b363',9,5)
    o.tube(WOOD,[(-.37,2.79,0),(.188,2.828,0),(.88,2.908,0)],[.091,.103,.058],'ac5f36',8)
    o.tube(BRASS,[(0,2.318,0),(.241,2.623,0),(.582,2.844,0)],.049,'c88745',6)
    lantern(o,(.768,2.258,0),.912)
    o.tube(BRASS,[(.768,2.847,0),(.768,2.943,0)],.029,'ca8844',6)
    o.lathe(BRASS,(0,3.16,0),[(0,.19),(.048,.19),(.22,.072),(.31,0)],'dfa252',9)
    drape(o,(-.569,2.77,.064),.418,1.17,'c34b34')
    for i in range(4):
        stone=art.make('26_spur%d'%i)
        # 岩脊与附生矿柱一同长出，柱脚沉入母岩。
        bedrock(stone,(0,-.439,0),(2.14,2.64+.76*i,1.671),201+i,CLIFF,['576f82','617f89','52667d','526581'][i],8,5)
        bloom(stone,(.55,.7,.86),1.097+.23*i,758+i,5)
        for j in range(3):
            bedrock(stone,(-1.3+j*1.176,-.173,1.091+cos(j*2)*.248),(.74,.9+.27*cos(j),.729),334+i*7+j,SLATE,'879d9d',6,3)

def _rill(x,k):
    return x + sin(k*.31)*1.4 + sin(k*.089)*1.8

def lane(art,key,title,controls,link,number,mode='trail',half=5.,river=1):
    """从同一条脊线生成可行走带、河床、拱顶、坡积扇和遮蔽岩脊。"""
    pts=curve(controls,5.7 if mode!='under' else 3.43,4)
    describe(art,key,title,pts,link,mode,half)
    distances=distance_table(pts)
    length_m=distances[-1]
    dirs=[bearing(pts,k) for k in range(len(pts))]
    sides=[cross(UP,d) for d in dirs]
    spans=[]
    vault=[]
    for i,p in enumerate(pts):
        s=distances[i]
        ef=clamp(min(s,length_m-s)/45)
        w=half+ef*(.81*sin(s*.034+number)+.45*cos(s*.096)+.53*sin(s*.014+.62))
        spans.append(w)
        vault.append(ef)
    # 每个岔口在十余米外切开各路，交由单一扇面封合，避免重叠坡面与挡墙。
    first,last=0,len(pts)-1
    for node,start in [(link[0],True),(link[1],False)]:
        if node not in art.joints: continue
        centre,links=art.joints[node]
        order=range(len(pts)) if start else range(len(pts)-1,-1,-1)
        ix=next(i for i in order if length(sub(pts[i],centre))>=16.4)
        if start: first=ix
        else: last=ix
        for j in order:
            how_far=length(sub(pts[ix],centre))
            t=clamp((length(sub(pts[j],centre))-how_far)/22.)
            if t>=1.: break
            x,y,z=pts[j]
            pts[j]=(x,centre[1]+(y-centre[1])*t*t*(3-2*t),z)
        spans[ix]=half
        links.append([add(pts[ix],mul(sides[ix],u*half)) for u in [-1,-.82,-.37,0,.37,.82,1]])
    # 低处沿河，另一边贴岩。分片仅用于视距，同一断面跨片共用。
    for begin in range(first,last,31):
        end=min(begin+31,last)
        origin=pts[(end+begin)//2]
        patch=art.make('26_lane_%s_%02d'%(key,begin//31))
        def here(i,c=0,h=0):
            return tr(add(sub(pts[i],origin),mul(sides[i],c)),0,h)
        indices=list(range(begin,end+1))
        ground=[]
        for i in indices:
            w=spans[i]
            ground.append([here(i,c) for c in [-w,-.82*w,-.37*w,0,.37*w,.82*w,w]])
        palette=['9eadb0','929fa9','9eafb8','94aaae','a6a9ae','8e9fb1','9da9b5','acb4ad','b8b3ae']
        color=palette[number%len(palette)]
        patch.net(SLATE if mode=='under' else FROST,ground,lambda j,i:tint(color,[.729,.889,.963,.986,.947,.881,.781][i]+.043*cos((j+begin)*1.1)),collision=1,up=True)
        # 两股车辙，潮痕沿凹处间断。
        for sign in [-1,1]:
            rows=[]
            for i in indices:
                d=sign*1.19+.27*sin(i*.35+number)
                rows.append([here(i,d-.045,.009),here(i,d+.052,.009)])
            patch.net(WET,rows,lambda j,i:tint(color,.822+.165*cos(.527*(j+begin)+.26)),up=True)
        for sign in [-1,1]:
            rows=[]
            for i in indices:
                w=spans[i]
                k=distances[i]*.064+number
                a=sin(.62*k)+cos(1.12*k)+.33*sin(k*3.71)
                wall=[(w,0),(w+.31,-.34),(w+.18,-.76),(w+.863+.31*a,-1.33),(w+.54+.24*a,-2.42),(w+1.6+.43*a,-4.9),(w+2.63,-8.84)]
                if mode=='under':
                    wall.extend([(w+1.86,-13.9),(w+2.511,-25.67)])
                rows.append([here(i,d*sign,h) for d,h in wall])
            patch.net(CLIFF,rows,lambda j,i:tint('71849a',[1.04,.864,.999,.72,.561,.47,.382,.346,.31][i]),collision=2)
        if mode!='under':
            terrain_section(patch,indices,here,pts,spans,distances,vault,number,river)
        art.place(patch,origin,end=407 if mode!='under' else 378)
    # 路灯在分岔和实转弯加密，盐石交替伸向水侧。
    r=rnd(2500+number)
    last_lamp=-100
    for i in range(first+2,last-1):
        s=distances[i]
        if min(s,length_m-s)<14: continue
        if mode=='under' and abs(pts[i][0])<19: continue
        if s-last_lamp>52+14*sin(i*.41):
            side=river if (i%3) else -river
            q=add(pts[i],mul(sides[i],side*(spans[i]-.68)))
            art.place('26_beacon',q,azimuth(dirs[i])+(pi if side>0 else 0),.954+.139*r.random(),138)
            last_lamp=s
        elif i%3==1 and vault[i]>.94:
            q=add(pts[i],mul(sides[i],-river*(spans[i]-.268)))
            art.place('26_bloom_%d'%r.randrange(4),q,r.uniform(0,TAU),r.uniform(.418,1.262),85,trim=1)
        if mode!='under' and vault[i]>.99 and i%5==0:
            q=add(pts[i],mul(sides[i],-river*(spans[i]+2.98)))
            art.place('26_spur%d'%r.randrange(4),tr(q,0,-1.8),azimuth(dirs[i])+river*pi*.5,r.uniform(.89,1.62),174,trim=1)

def terrain_section(o,indices,here,pts,spans,dist,vault,number,river):
    stream=[]
    foam=[]
    walls=[]
    strata=[]
    for i in indices:
        s=dist[i]
        p=pts[i]
        u=s*.046+number*2.78
        k=sin(u)+.59*sin(2.17*u)+.257*sin(6.91*u)
        d=cos(u*1.38)+.74*sin(u*2.45+.3)
        m=sin(u*.257)*.89+cos(u*.49)*.72
        high=sin(u*.163+4.67*number)
        w=spans[i]
        a=w+1.6+1.13*vault[i]+.25*k
        b=w+11.6+vault[i]*(4.329+2.95*m+1.66*d)
        y=-2.46-.24*cos(u*.1)
        # 湾底、激流、回旋贴岸线；水面在同一截面上顺着线路降低。
        stream.append([here(i,river*x,y) for x in [-w-3.16,w-.1,w+.98,w+2.35,w+.4*(b-w),b,b+6.59]])
        foam.append([here(i,river*(w+1.17+t+.16*d),y+.04) for t in [0,.093+.056*sin(u*3.)]])
        h=(23.+6.*high+4.*m+1.86*d+1.78*k)*(1. if number not in [4,6] else 1.34)
        # 在交会处抬成共同的高洞室，两侧退开，避免将岔路封在墙中。
        retreat=(1.-vault[i])**2
        a+=42.*retreat
        b+=49.*retreat
        h+=23.*retreat
        section=[(-a-2,-7.9),(-a+1.72,-1.06),(-a+.42,.33),(-a+1.1,.68+k*.18),(-a+.68,2.08+.4*k),
                 (-a-1.07+.39*d,3.11+.42*d),(-a+.47,3.53+.43*d),(-a+1.+.61*k,5.68+.46*k),
                 (-a-1.93+.77*d,h*.436),(-a-3.02+k,h*.49),(-a-2.644,h*.71),
                 (-a-.12+k,h*.89),(-a*.39,h*1.02),(1.6,h*(1.03+.031*d)),(b*.39,h*(.947+.051*k)),(b*.639,h*.978),
                 (b+.9,h*.879),(b+1.85+k,h*.87),(b+1.68+d,h*.701),(b-.61+1.33*d,h*.523),
                 (b+1.75+.41*k,h*.387),(b+.61*d,5.15+.718*k),(b+1.38+k,4.625+.52*d),
                 (b-1.52+.6*d,3.141+.66*d),(b-2.68+.57*d,1.214+.41*k),(b-1.1+.86*d,.65+.615*k),
                 (b-2.+d,-.413+.46*d),(b-2.58+.76*d,-1.765+.31*k),(b-3.46+d,-3.5),(b+1.42,-8.02)]
        walls.append([here(i,river*c,t) for c,t in section])
        strata.append([here(i,-river*(a-.61+.11*k),h1+.39*d) for h1 in [3.579,3.702,3.819]])
    o.net(WATER,stream,lambda j,i:['314b63','264460','467d89','295184','193963','215575','397381'][i],up=True)
    o.net(FOAM,foam,lambda j,i:tint('84baba',.81+.116*sin((j+indices[0])*.38)),up=True)
    tones=['232e49','384b66','526982','71899b','53677d','4c5b72','a7c3cd','687e8f','475d76','3b4e68',
        '344962','304058','303e56','1e3049','253851','37516c','364966','445673','445677','607a92','435f7c','536c89',
        '7d9db2','6d91a1','8cb3bb','416481','548096','759998','486583','2e3d5d']
    o.net(CLIFF,walls,lambda j,i:tint(tones[i],.906+.11*sin(.37*(j+indices[0])+1.34*i)),flip=river>0)
    o.net(PEARL,strata,lambda j,i:['7d959f','b6cfd2','7695a5'][i],flip=river<0)

def bridge(art):
    pts=[]
    for j in range(33):
        t=j/32
        pts.append((0,1.18*sin(pi*t)**2,-56.-122.*t))
    pts += [(0,-.53,-190),(0,-1.,-204)]
    describe(art,'bridge','听潮高桥',pts+[N0],('north_bank','N0'),'bridge',4.2)
    o=art.make('26_stone_span')
    w=4.24
    art.joints['N0'][1].append([tr(pts[-1],x) for x in [-w,-3.68,-1.7,0,1.7,3.68,w]])
    o.net(SLATE,[[tr(p,x) for x in [-w,-3.68,-1.7,0,1.7,3.68,w]] for p in pts],lambda j,i:tint('8997a0',.946+.051*cos(j*3.17)+.07*sin(i)),up=True,collision=1)
    for sign in [-1,1]:
        o.net(CLIFF,[[tr(p,sign*x,y) for x,y in [(w,0),(w+.12,-.19),(w,-.36),(w-.26,-.48),(w-.35,-1.124),(w,-1.393)]] for p in pts],lambda j,i:['8e9a9e','c8cec4','7d8493','8d7768','5f697b','36475c'][i],collision=2)
        o.tube(WOOD,[tr(p,sign*(w-.23),.937) for p in pts[:33]],.093,'91432d',8,solid=True)
        o.tube(WOOD,[tr(p,sign*(w-.23),.404) for p in pts[:33]],.049,'b96037',6)
        for i in range(33):
            p=tr(pts[i],sign*(w-.23))
            o.column(p,.114,1.171,'98432d',n=8,solid=True)
            o.bead(BRASS,tr(p,0,1.201),(.12,.151,.12),'e59846',8,4)
            if i%4==0:
                art.place('26_beacon',tr(p,0,1.036),pi if sign==1 else 0,.729,178)
            if i<32:
                q=tr(pts[i+1],sign*(w-.23))
                for f in [-1,1]:
                    o.tube(WOOD,[tr(p,0,.611+f*.17),tr(q,0,.611-f*.17)],.034,'aa5533',5)
        for y,rad in [(-.47,.111),(-1.37,.129)]:
            o.tube(WOOD,[tr(p,sign*(w-.234),y) for p in pts],rad,'9c5534',6)
    o.net(SLATE,[[tr(p,-w,-1.39),tr(p,w,-1.39)] for p in pts],'39485a',collision=2)
    for i in [2,8,23,30]:
        p=pts[i]
        for sign in [-1,1]:
            pos=tr(p,sign*2.91,-20.)
            o.column(pos,1.04,18.69,'516e80',SLATE,10,solid=True)
            for h in [4.4,5.29,15.5,17.669]:
                o.ring(SLATE,tr(pos,0,h),1.167,.176,'86a2a7',10,6)
            o.board(SLATE,tr(pos,0,17.67),(2.776,.95,2.79),'647d89',rim=.19)
    # 两道真实拱肋跨过低岸，钟下保留行走和抬头视线。
    for sign in [-1,1]:
        ribs=[]
        for i in range(33):
            a=pi*i/32
            x=3.13*sign
            ribs.append([(x+dx,-10.11+(10.19+t)*sin(a),-115.094+(28.59+t)*cos(a)) for dx,t in [(-.59,-.8),(.59,-.8),(.59,.16),(-.59,.16)]])
        o.net(SLATE,ribs,lambda j,i:tint('738593',.84+.13*cos(j*3.1)),True,collision=2)
    for i in range(1,32):
        p=tr(pts[i],0,.012)
        o.tube(SLATE,[tr(p,-3.709),tr(p,3.709)],.019,'536476',4)
    art.place(o,end=468)
    # 盐渡两头的独立引道均属已铺台地，不与桥道重复计里程。

def pavement(art):
    for tag,(center,edges) in art.joints.items():
        o=art.make('26_crossing_'+tag)
        q=(0,0,0)
        def angle(p):
            return atan2(p[2],p[0])
        rim=sorted([(sub(p,center),i) for i,s in enumerate(edges) for p in s],key=lambda v:angle(v[0]))
        for i,(p,j) in enumerate(rim):
            b,k=rim[(i+1)%len(rim)]
            segment=[p,b]
            if j!=k:
                a0=angle(p)
                omega=(angle(b)-a0)%TAU
                size=max(2,ceil(omega*9.))
                segment=[]
                for g in range(size+1):
                    t=g/size
                    a=a0+t*omega
                    r=length(p)*(1-t)+length(b)*t-sin(pi*t)*(1.3+.88*sin(a*4))
                    segment.append((r*cos(a),0,r*sin(a)))
                segment[0]=p
                segment[-1]=b
                o.net(CLIFF,[[tr(mul(v,s),0,y) for v in segment] for s,y in [(1.,0),(1.02,-.81),(1.06,-2.56),(1.12,-13)]],lambda h,w:['8296ae','5e7085','497084','304960'][h],collision=2)
                if omega>.51:
                    loc=segment[size//2]
                    art.place('26_beacon',add(center,mul(loc,.94)),pi-angle(loc),1.22,185)
            for a,b in zip(segment,segment[1:]):
                o.face(FROST,[q,a,b],['8d9da9','a0aeb3','a0aeb3'],collision=1,up=True)
        for s in [3.03,3.21,3.42]:
            o.ring(BRASS,(0,.012,0),s,.019,'ae7f4a',40,4)
        art.place(o,center,end=408)

def build(art):
    art.joints={'N0':(N0,[]),'N1':(N1,[]),'S1':(S1,[]),'E1':(E1,[])}
    road_props(art)
    for i in range(3): gate(art,i)
    describe(art,'startN','桥头',[HUB,(3,0,-12),(3,0,-36),(0,0,-56)],('hub','north_bank'),'apron',3.)
    describe(art,'startE','菜棚巷',[HUB,(21,0,0),(39,0,-1),(58,0,-8)],('hub','east_bank'),'apron',3.)
    describe(art,'startS','归程路',[HUB,(0,0,7.5),(0,0,27),(0,0,46)],('hub','south_bank'),'apron',3.)
    describe(art,'startW','背水坡',[HUB,(-6,0,4),(-27,0,5),(-49,0,5),(-60,0,1)],('hub','west_bank'),'apron',3.)
    bridge(art)
    lane(art,'low','桥阴旧纤道',[(-60,0,1),(-87,-3.6,-19),(-99,-7.8,-57),(-87,-10.6,-89),(-61,-12,-108),(-33,-12,-112),(0,-12,-112),(34,-12,-112),(62,-11.2,-121),(77,-9.48,-151),(66,-7.46,-177),(42,-4.31,-196),N0],('west_bank','N0'),0,'under',3.46,-1)
    lane(art,'northA','流霞叠层',[N0,(-33,-2,-304),(-17,-4.38,-368),(33,-6,-410),(132,-12,-498),(198,-19,-617),(182,-24,-754),N1],('N0','N1'),1,river=-1)
    lane(art,'northB','风井盐径',[N1,(289,-33,-1012),(421,-39,-1087),(526,-46,-1243),(463,-48,-1404),(544,-53,-1595),(689,-58,-1784),(703,-59,-1888),(672,-60,-1939),N2],('N1','D21_26_hall'),2,river=1,half=5.72)
    lane(art,'eastA','琉璃浅滩',[(58,0,-8),(137,-3,-26),(194,-7,-7),(269,-9,-27),(351,-12,-129),(457,-15,-167),(571,-21,-163),(676,-26,-202),E1],('east_bank','E1'),3,river=1)
    lane(art,'eastB','盐钟引渠',[E1,(891,-30,-219),(1031,-34,-278),(1127,-38,-392),(1242,-44,-420),(1391,-45,-388),(1595,-48,-402),(1724,-53,-501),(1844,-59,-561),(1930,-60,-544),E2],('E1','D26_27_hall'),4,river=-1,half=5.74)
    lane(art,'southA','朝露水巷',[(0,0,46),(-16,-2,138),(49,-6,207),(56,-9,287),(104,-13,384),(207,-20,481),(261,-24,577),(236,-26,703),S1],('south_bank','S1'),5,river=-1)
    lane(art,'southB','暖盐灶道',[S1,(429,-36,957),(463,-42,1114),(579,-50,1268),(604,-57,1434),(547,-59,1572),(586,-64,1739),(678,-70,1859),(672,-72,1932),S2],('S1','D26_31_hall'),6,river=1,half=5.74)
    lane(art,'upper','覆雪横梁',[N1,(411,-21,-830),(548,-16,-774),(714,-14,-751),(807,-19,-642),(779,-22,-539),(842,-25,-405),E1],('N1','E1'),7,river=-1,half=4.61)
    lane(art,'lower','落梅汊河',[E1,(751,-28,-81),(638,-32,26),(632,-39,165),(516,-44,306),(509,-47,485),(466,-41,632),(366,-33,733),S1],('E1','S1'),8,river=1,half=4.7)
    pavement(art)
