"""层间桥、共用地坪与四个定尺石口。曲线控制点都在岛内局部坐标中。"""
from h23_craft import *

TIERS=[
    (-123,105,-228,79,138,'听潮水市',0x738997),
    (-104,120,-218,15,47,'赤釜火巷',0x9a7162),
    (-127,93,-208,-49,-17,'风茗屋脊',0x738c87),
    (-94,103,-198,-142,-81,'百家食堂',0x887281)
]
SPINES=[-81,-32,65]
LANES=[107,32,-33,-92]
PORTS=[
    ('D22_23','西 · 回声石栈',(-2048,-312,672),(-1,0,0)),
    ('D23_24','东 · 熔金渠',(2048,-264,416),(1,0,0)),
    ('D18_23','北 · 天井茶道',(160,-264,-2048),(0,0,-1)),
    ('D23_28','南 · 垂灯渡',(160,-276,2048),(0,0,1))
]
PROFILE=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]

def route(label,points,kind='city',width=0):
    g.data['links'].append([label,kind,[rounded(p) for p in points],width])

def opening(a,b,gaps):
    cursor=a
    for x,r in sorted(gaps):
        if x-r>cursor+.01:
            yield cursor,x-r
        cursor=max(cursor,x+r)
    if b>cursor+.01:
        yield cursor,b

def parapet(p,q,mat=BRONZE,fancy=True):
    d=dist(p,q)
    if d<.2:
        return
    g.spar(add(p,(0,.115,0)),add(q,(0,.115,0)),.26,.21,BASALT)
    g.spar(add(p,(0,.91,0)),add(q,(0,.91,0)),.16,.116,mat)
    count=max(1,ceil(d/(3.8 if fancy else 7.)))
    for i in range(count+1):
        b=mix(p,q,i/count)
        g.spar(b,add(b,(0,1.06,0)),.154,.154,LIME if fancy else BASALT)
        if fancy:
            g.lathe(add(b,(0,1.035,0)),[(0,.165),(.09,.165),(.24,0)],mat,5)
    if fancy:
        g.spar(add(p,(0,.47,0)),add(q,(0,.47,0)),.087,.085,DARK)

def voussoir(x,y,z,w,h,depth=1.69,lit=False):
    """拱洞留空。券石按各自的扇角切缝，拱后有真实内弧面。"""
    r=w*.5-1.21
    arc=min(r*.84,h*.61)
    spring=y-h
    front=z+depth*.5
    back=z-depth*.5
    def curve(t,t2=0):
        return (x+cos(t)*(r+t2),spring+sin(t)*(arc+t2))
    for i in range(15):
        a,b=pi*i/15,pi*(i+1)/15
        s,t=curve(a),curve(b)
        k,j=curve(a,.68),curve(b,.68)
        mat=vary(BASALT,.83+.24*rand.random())
        for dz,normal in [(front,FRONT),(back,(0,0,-1))]:
            g.poly([(*s,dz),(*t,dz),(t[0],y,dz),(s[0],y,dz)],mat,normal)
        g.poly([(*s,front),(*t,front),(*t,back),(*s,back)],INDIGO,(-cos((a+b)/2),-1,0))
        g.poly([(*s,front+.027),(*t,front+.027),(*j,front+.027),(*k,front+.027)],BRONZE if i==7 else vary(LIME,.82+.18*(i%2)),FRONT)
    for sign in [-1,1]:
        u=x+sign*(w*.5-.605)
        base=min(spring-2.4,-235)
        g.box((u,(y+base)/2,z),(1.21,y-base,depth),BASALT)
        g.block((u,(y+base)/2,z),(1.21,y-base,depth),'arch')
        g.box((u,spring,z),(1.41,.52,depth+.52),BRONZE)
    if lit:
        lantern((x,spring+arc-2.72,front+.56),2.31,LIT,2,1.02,False)

def terrace(idx):
    x0,x1,y,z0,z1,title,color=TIERS[idx]
    g.data['trails'].append([title,x0,x1,y,z0,z1])
    # 平台由完整双面楼板承托。中缝以下用真实拱券支撑下层顶板。
    with g.at(tag='deck'):
        g.floor((x0,y,z0),(x1,y,z0),(x1,y,z1),(x0,y,z1),(SLATE,color),'L'+str(idx))
        g.box(((x0+x1)/2,y-.54,(z0+z1)/2),(x1-x0,1.076,z1-z0),INDIGO)
        g.block(((x0+x1)/2,y-.541,(z0+z1)/2),(x1-x0,1.078,z1-z0),'soffit',True)
        for side,z in enumerate([z0,z1]):
            for f,h,mat in [(.19,.27,LIME),(.51,.21,BRONZE),(.97,.45,BASALT)]:
                g.box(((x0+x1)/2,y-f,z+(.14 if side else -.14)),(x1-x0+.2,h,.32),mat)
            if side and idx==0:
                gaps=[(-32,6.1)]
            elif side==0 and idx==3:
                gaps=[(35,6.1)]
            else:
                gaps=[(-81,4.33),(-32,6.25),(65,4.66)]
                if not side and idx==0:
                    gaps.append((33,4.56))
            for a,b in opening(x0,x1,gaps):
                parapet((a,y,z),(b,y,z),GOLD if idx==3 else BRONZE)
                g.block(((a+b)*.5,y+.51,z),(b-a,1.02,.26),'rail')
        for side,x in enumerate([x0,x1]):
            gaps=[]
            if idx==0:
                gaps=[(107,6.18 if not side else 4.62)]
            if idx==1 and side:
                gaps=[(32,6.18)]
            for a,b in opening(z0,z1,gaps):
                parapet((x,y,a),(x,y,b),BRONZE)
                g.block((x,y+.51,(a+b)*.5),(.26,1.02,b-a),'rail')
        for x in range(-107,120,20):
            if x0<=x-10 and x+10<=x1:
                voussoir(x,y-1.06,z1-1.14,20,8.46 if idx in (1,2) else 10.8,2.1,x!=33 and idx!=0)
        for j in [-1,1]:
            z=LANES[idx]+j*2.28
            for x in range(x0+1,x1-1,3):
                if abs(x+32)<7:
                    continue
                g.poly([(x,y+.009,z),(x+1.75,y+.009,z),(x+2.24,y+.009,z+j*.126),(x,y+.009,z+j*.126)],BRONZE,UP)
        for x in [-32]:
            for side in [-1,1]:
                a=x+side*2.57
                g.spar((a,y+.013,z0),(a,y+.013,min(z1,-83) if idx==3 else z1),.075,.018,GOLD)
    # 实际引导路径不经过桌、炉和楼梯扶手。
    z=LANES[idx]
    hi=[103,119,90,83][idx]
    lo=[-122,-98,-110,-87][idx]
    if idx!=3:
        route(title,[(lo,y,z),(hi,y,z)])
    else:
        route(title,[(-87,y,-88.3),(83,y,-88.3)])

def smooth(path,step=12):
    result=[path[0]]
    for i,(a,b) in enumerate(zip(path,path[1:])):
        prev=path[i-1] if i else a
        nex=path[i+2] if i+2<len(path) else b
        size=dist(a,b)
        m=mul(nrm(sub(b,prev)),min(size,.74*dist(b,prev)))
        n=mul(nrm(sub(nex,a)),min(size,.74*dist(nex,a)))
        count=max(2,round(size/step))
        for q in range(1,count+1):
            t=q/count
            pos=add(mix(a,b,t*t*(3-2*t)),add(mul(m,t*(1-t)**2),mul(n,t*t*(t-1))))
            result.append(pos)
    return result

def cross_sections(points,r):
    sections=[]
    for i,p in enumerate(points):
        before=sub(p,points[max(i-1,0)])
        after=sub(points[min(i+1,len(points)-1)],p)
        d=nrm(cross(before,UP)) if i else nrm(cross(after,UP))
        e=nrm(cross(after,UP)) if i<len(points)-1 else d
        f=nrm(add(d,e))
        sections.append((p,mul(f,r/max(.2,dot(e,f)))))
    return sections

def split_side(p,q,down,mat):
    g.poly([p,q,add(q,(0,-down,0)),add(p,(0,-down,0))],mat)

def ribbon(points,r,tag,rich=False,trail=-1):
    side=cross_sections(points,r)
    col=[PAVING,(SLATE,0x735862),(SLATE,0x637673),(SLATE,0x696782)][max(0,trail)]
    for i,((a,u),(b,v)) in enumerate(zip(side,side[1:])):
        if trail>=0:
            g.key=(128,floor(a[0]/128),floor(a[2]/128))
        left,right=sub(a,u),add(a,u)
        endleft,endright=sub(b,v),add(b,v)
        g.floor(left,a,b,endleft,col,tag)
        g.floor(a,right,endright,b,col,tag)
        g.poly([add(p,(0,-.86,0)) for p in (left,right,endright,endleft)],BASALT,DOWN)
        for sign in [-1,1]:
            p,q=add(a,mul(u,sign)),add(b,mul(v,sign))
            split_side(p,q,.86,INDIGO)
            parapet(p,q,BRONZE,rich)
            if trail<0:
                m=mix(p,q,.5)
                angle=atan2(q[0]-p[0],q[2]-p[2])
                with g.at(add(m,(0,.49,0)),angle,chunk=False):
                    g.block(ZERO,(.226,1.01,dist(p,q)),'rail')
            if rich:
                j,k=add(p,mul(u,-sign*.069)),add(q,mul(v,-sign*.069))
                g.spar(add(j,(0,.019,0)),add(k,(0,.019,0)),.12,.028,GOLD)
                if i%2==0:
                    lamp_post(add(p,mul(u,-sign*.04)),3.23,LIT if sign>0 else CITRON,-sign,(i+1)%3)
            if trail>=0 and (i+int(sign>0)*2)%5==1:
                with g.at(add(p,mul(u,-sign*.08)),atan2(-u[2],u[0]),chunk=False):
                    lamp_post(ZERO,3.73,[LIT,EMBER,JADE_FIRE,CITRON][trail],-sign,i,False)
        if rich:
            for j in range(4):
                t=(j+.42)/4
                p,q=mix(left,endleft,t),mix(right,endright,t)
                g.spar(add(p,(0,.018,0)),add(q,(0,.018,0)),.079,.036,vary(LIME,.71))
        elif trail>=0:
            gorge(i,a,u,b,v,trail)
    return side

def bridge_ways():
    for l in range(3):
        y=TIERS[l][2]
        a,b=TIERS[l][3],TIERS[l+1][4]
        for j,(x,r) in enumerate(zip(SPINES,[4.3,6.2,4.61])):
            bend=[-3.2,0,3.9][j]*(-1 if l==1 else 1)
            points=[(x+bend*sin(i*pi/8)**2,y+i*1.25,a-1.28+(b-a+2.56)*i/8) for i in range(9)]
            # 端点切线与平台正交，跨台连接留完整宽度。
            points[1]=(x,y+1.25,points[1][2])
            points[-2]=(x,y+8.75,points[-2][2])
            points=[(x,y,a)]+points+[(x,y+10,b)]
            with g.at(tag='deck'):
                ribbon(points,r,'bridge_%d_%d'%(l,j),True)
            route('三阶·%d·%d'%(l,j),points,'ramp',r*2)
    # 低位驳货道实际钻过火巷、园圃与东出栈道。净高大于一层楼。
    low=[(33,-228,79),(33,-228,45),(33,-228,5),(33,-228,-21),(40,-228,-31),(58,-228,-33),(113,-228,-33),(137,-228,-21),(146,-228,9),(146,-228,65),(136,-228,98),(117,-228,107),(105,-228,107)]
    points=smooth(low,6.8)
    with g.at(tag='deck'):
        ribbon(points,4.49,'under')
    route('雨井下的驳货道',points,'under',8.98)
    for x,z in [(33,68),(33,32),(33,6),(60,-33),(83,-33),(140,82)]:
        with g.at((x,-228,z),tag='city'):
            lamp_post((3,0,0),3.15,JADE_FIRE,-1,1)
    # 正走、退回与外环分开存。横向路段在建筑之间穿行。
    main=[(-32,-228,116),(-32,-228,104.5)]
    for edge in g.data['links']:
        if edge[1]=='ramp' and edge[2][0][0]==-32:
            main.extend(edge[2])
    main.append((-32,-198,-103.6))
    route('接引台至铜灶',main,'main')
    for index,x in enumerate([-81,65]):
        ls=[e for e in g.data['links'] if e[1]=='ramp' and e[2][0][0]==x]
        path=[(-32,-228,107),(x,-228,107)]
        for e in ls:
            path+=e[2]
        path+=[(x,-198,-88.3),(-32,-198,-88.3)]+list(reversed(main[2:-1]))+[(-32,-228,107)]
        route(['西环·过火','东环·问茶'][index],path,'loop')
    route('水市底环',[(33,-228,107)]+points+[(33,-228,107)],'loop')

def gorge(i,a,u,b,v,k):
    # 石脉纵向延伸，退台一侧露天井，挖方一侧留下薄层岩肩。
    for sign in [-1,1]:
        def edge(j):
            p,w=(a,u) if j==0 else (b,v)
            s=p[0]*.0103+p[2]*.0087
            h=sin(s*.77+sign*1.63+k)*.5+.5
            h2=h*h
            spread=1.4+4.2*h
            def loc(d,y):
                return add(add(p,mul(nrm(w),sign*d)),(0,y,0))
            width=sqrt(dot(w,w))
            highest=19+24*h2+9*sin(s*.32+sign)
            return [loc(width,-.74),loc(width+spread,-1.14-2*h),loc(width+spread*1.4,1.4+5*h2),
                    loc(width+spread*1.8+2,1.98+9*h2),loc(width+spread+2.3,highest*.82),loc(width+2.7,highest),loc(.0,highest+2.8)]
        rows,cols=edge(0),edge(1)
        for j in range(len(rows)-1):
            mat=[INDIGO,BASALT,(ROCK,[0x736078,0xbb6534,0x46786e,0x655078][k]),BASALT,INDIGO,(ROCK,0x1b253e)][j]
            g.poly([rows[j],cols[j],cols[j+1],rows[j+1]],vary(mat,.82+.22*rand.random()),mul(u,-sign))
        if (i+sign)%7==0:
            pos=add(rows[1],(0,1.1,0))
            for j in range(4):
                tip=add(pos,(rand.uniform(-.74,.74),.7+rand.random()*2.8,rand.uniform(-.74,.74)))
                g.spar(pos,tip,.21,.29,[BRONZE,EMBER,JADE_FIRE,NIGHT][k])
        if (i+2*sign)%13==0:
            m=mix(rows[3],cols[3],.52)
            for j in range(3):
                for n in range(2):
                    light=add(m,add(mul(nrm(sub(b,a)),(n-.5)*2.35),(0,j*2.6,0)))
                    g.spar(light,add(light,(0,1.28,0)),.94,.7,[LIT,CITRON,LIT][j])

def junction(idx):
    code,title,mid,out=PORTS[idx]
    tangent=(0,0,1) if out[0] else (1,0,0)
    def local(d,x,h=0):
        return add(add(sub(mid,mul(out,d)),mul(tangent,x)),(0,h,0))
    with g.at(tag='border'):
        g.key=('gate',idx)
        for j in range(4):
            x=-6+j*3
            g.floor(local(16,x),local(16,x+3),local(0,x+3),local(0,x),PAVING,code)
        for a,b in zip(PROFILE,PROFILE[1:]):
            g.poly([local(0,*a),local(0,*b),local(16,*b),local(16,*a)],PAVING,mul(add(mul(tangent,a[0]+b[0]),(0,a[1]+b[1]-8,0)),-1))
        # 切口到边线为止。岩套延伸到内侧二十七米再接天然壁。
        for i,(a,b) in enumerate(zip(PROFILE,PROFILE[1:])):
            g.poly([local(16,*a),local(16,*b),local(27,a2(b),b[1]*1.29),local(27,a2(a),a[1]*1.29)],BASALT)
        for side in [-1,1]:
            lamp_post(local(18,side*5.58),4.1,LIT,-side,idx,False)
            pos=local(8,side*6.15,3.5)
            g.block(pos,(16,7,.3) if out[0] else (.3,7,16),'border_wall')
        g.block(local(8,0,10.4),(16,.8,8) if out[0] else (8,.8,16),'arch')
        g.place('border','end_'+code,local(10,0),title,port=code)
        g.data['ports'].append(dict(id=code,kind='gate',position=mid,normal=out,profile=[rounded(local(0,*s)) for s in PROFILE],
                                    samples=[rounded(local(0,x)) for x in [-6,-3,0,3,6]],surface='deep_slate_01',stop=local(10,0)))

def a2(e):
    return e[0]*1.31

def arteries():
    controls=[
        [(-123,-228,107),(-171,-228,107),(-242,-232,118),(-325,-239,174),(-474,-244,296),(-601,-253,322),(-728,-248,305),(-892,-256,355),(-1061,-272,508),(-1152,-274,590),(-1296,-282,612),(-1461,-291,586),(-1581,-297,599),(-1758,-301,687),(-1875,-310,694),(-1966,-312,672),(-2032,-312,672)],
        [(120,-218,32),(183,-218,32),(305,-226,17),(451,-229,-13),(610,-221,33),(747,-224,150),(814,-230,237),(931,-237,288),(1051,-245,265),(1214,-243,174),(1343,-250,150),(1547,-248,214),(1699,-257,363),(1825,-259,424),(1962,-264,416),(2032,-264,416)],
        [(35,-198,-142),(35,-198,-197),(5,-206,-292),(-78,-216,-406),(-97,-220,-551),(-11,-222,-720),(31,-216,-810),(39,-223,-933),(-21,-229,-1088),(-4,-237,-1219),(135,-242,-1380),(209,-238,-1536),(229,-248,-1678),(174,-254,-1802),(160,-264,-1955),(160,-264,-2032)],
        [(-32,-228,138),(-32,-228,193),(-15,-232,333),(74,-238,470),(113,-247,593),(95,-241,733),(19,-244,862),(-26,-253,966),(-8,-263,1098),(104,-269,1215),(222,-268,1338),(238,-260,1485),(169,-265,1646),(111,-270,1785),(134,-273,1896),(160,-276,1950),(160,-276,2032)]
    ]
    for i,path in enumerate(controls):
        ps=smooth(path,16)
        # 首尾与相接平台法向对齐，最后一段路心斜率精确归零。
        ps[1]=mix(path[0],path[1],.31)
        ps[-2]=mix(path[-2],path[-1],.78)
        with g.at(tag='artery'):
            ribbon(ps,6,PORTS[i][0]+'_road',False,i)
        junction(i)
        route(PORTS[i][0],ps+[g.data['ports'][-1]['stop']],'port',12)
        if i%2==0:
            pos=ps[len(ps)//3]
            with g.at(pos,atan2(ps[len(ps)//3+1][0]-pos[0],ps[len(ps)//3+1][2]-pos[2]),tag='artery'):
                cable((-5.84,7.32,0),(5.84,7.32,0),1.6,9)

def city_floor():
    for i in range(4):
        terrace(i)
    bridge_ways()
    arteries()

