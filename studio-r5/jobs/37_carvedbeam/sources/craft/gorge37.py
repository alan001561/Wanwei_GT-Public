from ways37 import *
from counter37 import workshops

def moon(P):
    # 百榫天轮，两座叠架落到赤岩，层层辐条楔进外圈。
    base=(0,42,-157)
    gs=[Geo(j) for j in range(3)]
    for g in gs:
        for a in (-1,1):
            p=(a*15.873,-42,1.074)
            g.beam(move_y(p,-58),move_y(p,32),4.82,5.26,RED,.279)
            g.beam(move_y(p,-41),(0,-.07,.93),2.43,3.04,EBONY,.13)
            for k in range(5):
                g.beam((a*6,-34+7*k,1.391),(a*19,-34+7*k,1.391),2.321,1.818,NAN,.134)
        for z in (-3.83,3.83):
            g.arc((0,0,z),X,Y,31.2,1.352,RED,n=(80,56,36)[g.lod],seg=6)
            g.arc((0,0,z),X,Y,28.476,.687,BRASS,n=(80,56,36)[g.lod],seg=5)
        g.beam((0,0,-8),(0,0,8),4.14,4.14,EBONY,.17)
        g.tube((0,0,6.56),(0,0,7.846),4.59,BRASS,20)
        g.arc((0,0,4.92),X,Y,24.101,.253,LAMP,n=64,seg=5)
        g.arc((0,0,4.926),X,Y,7.141,.51,LAMP,n=40,seg=6)
        for j,a in enumerate(ring(50)):
            b=(cos(a),sin(a),0)
            x=(-sin(a),cos(a),0)
            z=5.713 if j%2 else 4.917
            c=ax((0,0,0),b,30.389)
            g.beam(ax(c,Z,-z),ax(c,Z,z),1.599,1.361,NAN if j%2 else CEDAR,.087)
            g.tube(ax(c,Z,z),ax(c,Z,z+.671),.479,BRASS,6)
            if j%2==0:
                for u in (-3.31,3.31):
                    tip=ax((0,0,u),b,30.911)
                    g.beam(ax((0,0,u),x,1.97),tip,1.136,1.629,RED,.117)
                    if g.lod==0:
                        g.beam(ax(ax((0,0,u),b,8.37),x,-2.39),ax(tip,x,1.74),.594,.827,BRASS,.064)
                h=ax(c,b,2.483)
                g.beam(ax(h,x,-1.63),ax(h,x,1.63),7.73,.859,MOSS,.062)
            if not g.lod:
                for s in (-1,1):
                    g.tube(ax(c,Z,4.99*s),ax(c,Z,5.87*s),.61,BRASS,10)
        flower(g,(0,0,7.86),3.931,LAMP,4,.44)
    P.handmade('wheel',gs,base,kind=3)
    for s in (-1,1):
        P.put('rock0',(s*20,-157,-159),s*1.44,(17,92,18),3)
        P.put('rock1',(s*42,-109,-176),s,(19,108,24),3)
    P.mark('wheel',(0,.8,-127.5),'view','百榫天轮','五十对穿楔同时咬住轮缘，替高处的灶房提水。',4.93)

def support_rock(P):
    # 原岩完整保留。岩足从原岩内部穿过侵蚀腰，展宽后埋入盆底，不在潭面上截断。
    names=[]
    for j in range(6):
        parts=[]
        name='rockstem'+str(j)
        for lod in range(3):
            g=Geo(lod)
            r=random.Random(371318+j)
            n=(13,9,6)[lod]
            rows=[]
            sweep=[(-1,.912),(-.782,.872),(-.513,.707),(-.494,.741),(-.223,.598),(-.193,.638),(-.047,.534),(0,.457)]
            if lod==1:sweep=sweep[::2]+[sweep[-1]]
            if lod==2:sweep=[sweep[0],sweep[3],sweep[-1]]
            profile=[r.uniform(.832,1.046) for a in ring(n)]
            for t,span in sweep:
                points=[]
                for k,a in enumerate(ring(n)):
                    u=span*profile[k]*(1+.038*sin(t*8+a*3))
                    points.append((u*cos(a)+.041*sin(t*3+j),t,-u*sin(a)+.036*sin(t*4-j)))
                rows.append(points)
            for at,(bottom,top) in enumerate(zip(rows,rows[1:])):
                y0=sweep[at][0]
                y1=sweep[at+1][0]
                for k in range(n):
                    nxt=(k+1)%n
                    coords=[bottom[k],bottom[nxt],top[nxt],top[k]]
                    uv=[(x*.87,y*14.86) for x,y in ((k,y0),(k+1,y0),(k+1,y1),(k,y1))]
                    for ix in ((0,1,2),(0,2,3)):
                        g.face([coords[s] for s in ix],ROCK,.71+.072*sin(k*1.73+j)+y0*.17,[uv[s] for s in ix])
            parts.append(g.save(name))
        P.shape_index[name]=parts
        names.append(name)
    for k,p,a,s,kind in P.objects[:]:
        if k not in ('rock0','rock1') or s[1]<3:continue
        at=move_y(p,s[1]*.36)
        # 世界床面极小值不低于 -285 米，底圈再下嵌七米以上。
        n=int(abs(at[0]*.1671-at[2]+a*17))%len(names)
        P.put(names[n],at,a,(s[0],292+at[1],s[2]),kind)

def geology(P):
    rng=random.Random(44037)
    g=Geo(1)
    water=Geo(1)
    # 低层湖盆和水线，沿古河走向低伏，洞顶保留北侧天井。
    def bed(x,z):
        channel=abs(x-221*sin(z*.0062)+.174*z)
        return -183-67*math.exp(-channel/195)+23*sin(x*.0062+z*.0076)+12*cos(z*.0181)
    def crown(x,z):
        return 96+12*sin(x*.0083)*sin(z*.0074)+8*cos(z*.0188+x*.0029)
    for i in range(48):
        for j in range(48):
            size=4096/48
            p=qr(-2048+i*size,-2048+(i+1)*size,-2048+j*size,-2048+(j+1)*size)
            def quad(fn): return [(x,fn(x,z),z) for x,y,z in p]
            g.face(quad(bed),ROCK,rng.uniform(.64,1.04),out=Y)
            if not (22<=i<26 and 18<=j<24):
                g.face(quad(crown),ROCK,rng.uniform(.653,.893),out=mul(Y,-1))
            if min(bed(x,z) for x,y,z in p)<-175:
                water.face(quad(lambda x,z:-174.62),WATER,out=Y)
    # 竖壁始终停在半开边界。三处开洞用冻结拱线补齐。
    for c,d in [((-2048,-72,736),(-1,0,0)),((2048,-36,224),(1,0,0)),((-352,-84,2048),(0,0,1)),((0,0,-2048),(0,0,-1))]:
        u=Z if d[0] else X
        k=dot(c,u)
        def pt(x,h): return ax(move_y(c,h-c[1]),u,x-k)
        if d[2]<0: intervals=[(-2048,2048)]
        else:
            intervals=[(-2048,k-6),(k+6,2048)]
            g.face([pt(k-6,-309),pt(k+6,-309),pt(k+6,c[1]),pt(k-6,c[1])],ROCK,.628,out=mul(d,-1))
            for (a,h),(b,t) in zip(PROFILE[1:-2],PROFILE[2:-1]):
                g.face([pt(k+a,c[1]+h),pt(k+b,c[1]+t),pt(k+b,126),pt(k+a,126)],ROCK,.88,out=mul(d,-1))
        for lo,hi in intervals:
            n=math.ceil((hi-lo)/80)
            for j in range(n):
                x=lo+(hi-lo)*j/n
                y=lo+(hi-lo)*(j+1)/n
                g.face([pt(x,-309),pt(y,-309),pt(y,126),pt(x,126)],ROCK,.86,out=mul(d,-1))
    P.handmade('basin',[g],kind=4)
    P.handmade('lake',[water],kind=4)
    # 坡壁沿旧河谷而生，不以地址格划块。
    allpath=[p for path in P.paths.values() for p in path]
    for i in range(412):
        x=rng.uniform(-1813,1813)
        z=rng.uniform(-1813,1813)
        r=rng.uniform(39,118)
        if hypot(x,z)<331: continue
        if any((x-q[0])**2+(z-q[2])**2 < (r*1.61+12)**2 for q in allpath): continue
        h=rng.uniform(86,172)
        P.put('rock'+str(i%2),(x,-149,z),rng.uniform(-pi,pi),(r,h,r*.918),5)
    for j in range(46):
        k=tau*j/46
        x=144*cos(k)+12*sin(k*3)
        z=179*sin(k)-51+16*cos(k*7)
        if abs(x)<48 and z<-40: continue
        if any((x-q[0])**2+(z-q[2])**2<45**2 for q in allpath): continue
        P.put('rock'+str(j%2),(x,-117,z),k,(27.7,rng.uniform(84,148),21.434),3)
        if j%3:
            drop=rng.uniform(18,46)
            # 开天井处不悬空挂岩，以天井边实际顶壳承重。
            cx=x
            if z<26 and abs(x)<195:cx=math.copysign(195+14*sin(k*3),x)
            mount=crown(cx,z)+1.25
            P.put('crown_rock',(cx,mount,z),k,(23,min(drop,(130.9-mount)/.69),26),3)
    # 双瀑使用有厚度分层的水幕，并由水材质驱动流动。
    g=Geo(1)
    for s in (-1,1):
        # 高处岩唇、沟沿与上游水线。沟底在下沉水幕的第一排顶点下。
        for r in range(4):
            x=s*(40.25+r*3.31)
            P.put('rock1',(x,-21.52,-161.72+r*.39),.017*r,(4.61,22.79,15.36),3)
            g.lathe((x,-14.173,-157.224+r*.39),[(0,2.39),(12.437,2.871),(16.33,2.249),
                (20.17,2.312),(21.709,1.972),(22.807,2.11)],ROCK,8,.91,aspect=1.46,offset=r*.79,smooth=False)
        g.beam((s*38.505,8.39,-155.82),(s*52.509,8.39,-155.82),15.693,1.619,ROCK,.049)
        for dx in (40.449,50.874):
            g.beam((s*dx,9.632,-162.41),(s*dx,9.373,-148.404),.734,1.119,SLATE,.028)
        for j in range(8):
            z=-162.57+j*1.801
            def channel(x,z):return (s*x,9.396-(z+147.67)*.023,z)
            g.face([channel(40.597,z),channel(50.42,z),channel(50.42,z+1.801),channel(40.597,z+1.801)],
                WATER,1.058,out=Y)
        for j in range(5):
            x=s*(42.63+j*1.512)
            z=-149.845+1.393*sin(j)
            rows=[]
            for t in seq(17):
                y=-190*t+9.5
                front=z+6.7*(1-math.exp(-t*19))
                rows.append([(x+k*1.087+.429*sin(t*15+j),y,front+.89*sin(j+t*16+k)) for k in (-1,0,1)])
            g.strip(rows,WATER,1.226+.092*j,out=Z,u_step=2.1,v_step=.783)
        for k in range(4):
            g.arc((s*45.54,-174.53,-143.41),X,Z,5.439+k*1.642,.137,WATER,n=36,seg=5,scale=.61)
    P.handmade('cascades',[g],kind=3)
    # 洞顶悬石采用正尺度的翻转原件，避免实例负缩放导致法线反向。
    stones=[]
    for lod in range(3):
        g=Geo(lod)
        gardenstone(g,1)
        for arr in (g.pos,g.normal):
            for j in range(0,len(arr),3):
                arr[j+1]*=-1
                arr[j+2]*=-1
        stones.append(g.save('crown_rock'))
    P.shape_index['crown_rock']=stones
    support_rock(P)

if __name__=='__main__':
    p=Plan()
    town(p)
    workshops(p)
    paving(p)
    entrance(p)
    gallery(p)
    ways(p)
    moon(p)
    geology(p)
    assembly_parts(p)
    p.save()
    print('寻路中心线米数，尚非实走', {k:round(sum(length(sub(a,b)) for a,b in zip(v,v[1:])),2) for k,v in p.paths.items()})
