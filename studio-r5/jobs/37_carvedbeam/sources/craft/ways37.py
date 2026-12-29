"""悬廊三脉与两条沿山回接道。可走面、地坪着色和接缝由同一剖分生成。"""
from quays37 import *
from landings37 import landing,BAYS

W=(-831,-38,379)
S=(-225,-45,912)
E=(914,-19,269)
TRACKS={
 'D36_37':[(-40,0,-68),(-86,0,-68),(-147,-1,-82),(-218,-5,-111),(-324,-9,-98),(-386,-12,-47),
    (-435,-16,44),(-520,-20,96),(-663,-23,103),(-738,-29,171),(-766,-32,283),W,
    (-946,-41,396),(-1039,-40,352),(-1181,-37,361),(-1301,-44,452),(-1402,-52,581),
    (-1513,-56,622),(-1618,-61,610),(-1698,-65,651),(-1787,-69,728),(-1861,-72,746),(-1945,-72,736),(-1984,-72,736)],
 'D37_38':[(40,0,-68),(102,0,-68),(201,-3,-91),(296,-6,-66),(354,-8,0),(374,-10,94),
    (454,-16,169),(554,-20,172),(659,-24,143),(773,-23,172),E,(1018,-15,261),(1106,-12,195),
    (1167,-9,68),(1269,-11,13),(1376,-15,28),(1461,-17,118),(1576,-23,184),(1685,-27,161),
    (1813,-33,183),(1908,-36,224),(1954,-36,224),(1984,-36,224)],
 'D37_42':[(0,0,20),(0,0,79),(16,-3,151),(-18,-5,250),(-90,-9,306),(-162,-15,358),(-190,-23,487),
    (-175,-25,586),(-125,-31,667),(-142,-37,775),S,(-226,-49,1042),(-166,-55,1159),
    (-179,-58,1272),(-271,-63,1375),(-377,-67,1442),(-462,-69,1547),(-475,-73,1661),
    (-440,-74,1757),(-363,-80,1852),(-352,-84,1942),(-352,-84,1984)],
 '37_carvedbeam_westloop':[W,(-781,-38,485),(-754,-42,612),(-649,-44,723),(-528,-49,747),(-422,-48,808),(-359,-46,898),S],
 '37_carvedbeam_eastloop':[E,(907,-19,386),(812,-24,532),(787,-29,641),(700,-36,741),(518,-44,837),(402,-47,874),
    (326,-53,976),(222,-56,1024),(48,-55,1014),(-75,-49,933),S]}
JUNCTIONS=(W,E,S)

def spline(nodes):
    path=[nodes[0]]
    for j,(a,b) in enumerate(zip(nodes,nodes[1:])):
        prev=nodes[j-1] if j>0 else sub(mul(a,2),b)
        nxt=nodes[j+2] if j+2<len(nodes) else sub(mul(b,2),a)
        s=mul(sub(b,prev),.5) if j else sub(b,a)
        d=mul(sub(nxt,a),.5)
        if j==len(nodes)-2: d=sub(b,a)
        if j==0: s=sub(b,a)
        for t in seq(max(2,round(length(sub(a,b))/8.65)))[1:]:
            k=t*t*(3-2*t)
            p=ax(ax(lerp(a,b,k),s,t*(1-t)**2),d,t*t*(t-1))
            if j==0 and nodes[0] not in JUNCTIONS: p=lerp(a,b,t)
            if j>=len(nodes)-3 and nodes[-1] not in JUNCTIONS: p=lerp(a,b,t)
            for q in JUNCTIONS:
                r=length(flat(sub(p,q)))
                if r<24: p=(p[0],q[1]+(p[1]-q[1])*max(0,(r-14)/10),p[2])
            path.append(p)
    return path

def arch(P,key,k,gs):
    c,d,title=GATES[key]
    side=Z if abs(d[0])>.5 else X
    def at(s,y,t): return ax(ax(move_y(c,y),side,s),d,-t)
    def plane(t): return [at(s,y,t) for s,y in PROFILE]
    ring0=plane(0)
    profile=[at(s,0,0) for s in (-6,-3,0,3,6)]
    P.joins[key]={'id':key,'center':xyz(c),'out':xyz(d),'name':title,'profile':[xyz(x) for x in ring0],
                  'sample':[xyz(x) for x in profile],'normal':[0,1,0],'material':'deep_slate_01',
                  'stop':xyz(at(0,0,10)),'inside':[xyz(x) for x in plane(16)]}
    for s in (-6.08,6.08):
        P.block(at(s,3.5,20.5),(41,7,.16),along(at(s,0,0),at(s,0,41)),'seam_side')
    for g in gs:
        for t,u in ((0,16),(16,41)):
            for j in range(6):
                a,b=plane(t)[j:j+2]
                p,q=plane(u)[j:j+2]
                g.face([a,b,q,p],SLATE,1.09 if j in (0,5) else .74,out=sub(move_y(c,1),a))
        # 两道内券与铸铜压边均放在接应段外侧的岩壁上。
        for i in (19,30,40):
            for j in range(6):
                a,b=plane(i)[j:j+2]
                g.beam(a,b,1.03,.849,SLATE,.09,1.18)
                if not g.lod: g.beam(a,b,.368,.934,BRASS,.051,.765)
            for s in (-1,1):
                g.lathe(at(5.72*s,0,i),[(0,.593),(.21,.664),(.993,.381)],SLATE,8)
        for s in (-1,1):
            g.beam(at(s*5.91,.67,16.05),at(s*5.91,.67,40),.128,.092,BRASS,.009)
    for s in (-1,1): P.road_lamp(at(s*4.52,0,22),along(at(s,0,0),c),1.34,True)
    P.mark(key.lower(),at(0,.71,10.78),'terminus',title,'本段旅途抵达。循铜钉原路返回，沿途可在岔口换道。',3.42)

def build_path(P,key,index):
    path=spline(TRACKS[key])
    gate=key in GATES
    if gate:
        p,d,_=GATES[key]
        path.extend(ax(p,d,-v) for v in [48,41,32,24,16,10,6,0])
    P.paths[key]=[xyz(p) for p in path]
    frames=[]
    for j,p in enumerate(path):
        d=unit(flat(sub(path[min(len(path)-1,j+1)],path[max(0,j-1)])))
        u=cross(d,Y)
        w=3.851+.552*sin(.123*j+index)+.314*cos(.248*j)
        if j<=2: w=4
        if gate and j>len(path)-13: w=4+2*min(1,(j-(len(path)-13))/5)
        near=min(length(flat(sub(p,k))) for k in JUNCTIONS)
        if near<22: w=max(w,7.7-.142*near)
        frames.append((ax(p,u,-w),ax(p,u,w),u,w,near))
    # 每组约 112 米，渲染独立，中心线可在无图形环境走全程。
    for chunk,begin in enumerate(range(0,len(path)-1,13)):
        end=min(begin+13,len(path)-1)
        gs=[Geo(i) for i in range(3)]
        center=path[(begin+end)//2]
        for j in range(begin,end):
            a,b=path[j:j+2]
            (l,r,u,w,n),(h,t,v,z,o)=frames[j:j+2]
            c=lerp(a,b,.5)
            stop=gate and j>=len(path)-8
            timber=(j//19+index)%4==1 and not stop and n>18 and o>18
            joinzone=n<14 or o<14
            surf='deep_slate_01' if stop else ('timber' if timber else 'slate')
            sections=4 if stop else 1
            for cut in range(sections):
                lo=cut/sections
                hi=(cut+1)/sections
                q=[lerp(l,r,lo),lerp(l,r,hi),lerp(h,t,hi),lerp(h,t,lo)]
                P.walk(q,surf)
                for g in gs:
                    for tri in ((0,1,2),(0,2,3)):
                        ps=[q[k] for k in tri]
                        uv=[(p[0]*.384,p[2]*.343) for p in ps]
                        g.face(ps,CEDAR if timber else SLATE,.93+sin(j*3.12)*.086,uv,Y)
            if not stop:
                for g in gs[:2]:
                    count=(17 if timber else 6) if g.lod==0 else 3
                    for k in range(count):
                        s=(k+.23)/count
                        p,q=lerp(l,h,s),lerp(r,t,s)
                        g.beam(move_y(p,.003),move_y(q,.003),.029 if timber else .064,.024,EBONY if timber else TILE,.003,.747,trim=False)
                        if not g.lod and not timber:
                            for m in (.276,.732):
                                p0=lerp(p,q,m+.021*sin(k*7))
                                g.tube(move_y(p0,.009),move_y(p0,.027),.049,BRASS,6,.82)
            for sign,(p,q) in enumerate(((l,h),(r,t))):
                bay=j==BAYS[index][0] and sign==BAYS[index][1]
                if bay:landing(P,index,p,q,c)
                if not joinzone and not stop and not bay:
                    P.barrier(p,q,.204,1.165)
                for g in gs:
                    g.beam(move_y(p,-.339),move_y(q,-.339),.543,.667,CEDAR if timber else SLATE,.038,1.03)
                    if stop or joinzone or bay: continue
                    g.beam(move_y(p,.975),move_y(q,.975),.168,.156,RED if timber else EBONY,.016)
                    g.beam(p,move_y(p,1.171),.229,.234,RED if timber else SLATE,.021)
                    if g.lod==2: continue
                    g.beam(move_y(p,.256),move_y(q,.256),.104,.098,EBONY,.01)
                    g.beam(move_y(p,.066),move_y(q,.066),.437,.142,SLATE,.024,1.35)
                    for div in range(1,4):
                        e=lerp(p,q,div*.25)
                        g.beam(e,move_y(e,1.114),.133,.136,EBONY,.012)
                    if not g.lod:
                        for div in range(4):
                            e=lerp(p,q,div*.25)
                            f=lerp(p,q,(div+1)*.25)
                            g.beam(move_y(e,.293),move_y(f,.892),.083,.084,NAN,.004)
                            g.lathe(move_y(e,1.116),[(0,.111),(.107,.113),(.211,.026)],BRASS,6)
                if stop or joinzone or bay: continue
                if j%5==sign*2:
                    loc=lerp(p,a,.164)
                    P.road_lamp(loc,along(p,a),1.12,False)
                if j%4==sign and not timber:
                    for m in range(3):
                        spot=lerp(lerp(p,q,.134+.238*m),c,.072)
                        P.put('fern'+str((j+m)%2),spot,m*2,(1.32,1.12,1.29),2)
            if j%3==0 and not stop:
                for g in gs:
                    for s in (-1,1):
                        pos0=ax(a,u,w*.826*s)
                        g.beam(move_y(pos0,-1.062),move_y(pos0,-16.228),1.169,1.448,EBONY,.077)
                        g.beam(move_y(pos0,-7.76),move_y(ax(pos0,unit(sub(b,a)),7.436),-.628),.68,.758,RED,.036)
                        g.beam(move_y(pos0,-.915),move_y(ax(pos0,u,-s*w),-.915),1.525,1.24,RED,.058)
                P.put('rock'+str(j%2),move_y(a,-76.981),j*2.413,(11.67,52.442,14.184),5)
                P.put('rock0',move_y(a,-16.013),j*.236,(6.856,9.436,7.76),5)
            if j%13==4 and not stop and not joinzone:
                P.put('sign',lerp(l,a,.221),along(b,a) if gate or j<len(path)/2 else along(a,b),kind=1)
            if j%2==0 and not timber and not stop and min(n,o)>32 and j>=4:
                k=1 if (j//32+index)%2 else -1
                bump=ax(c,u,k*(19+sin(j*.319)*4))
                P.put('rock'+str(j//2%2),move_y(bump,-17.67),j*.947,
                      (8.73,20.87+21*(.5+.5*sin(.19*j)),9.847),5)
        if gate and end==len(path)-1: arch(P,key,index,gs)
        for g in gs:
            for k in range(0,len(g.pos),3):
                g.pos[k]-=center[0]
                g.pos[k+1]-=center[1]
                g.pos[k+2]-=center[2]
        P.handmade(f'way{index}_{chunk:02}',gs,center,kind=5)

def ways(P):
    for j,key in enumerate(TRACKS): build_path(P,key,j)
    for j,p in enumerate(JUNCTIONS):
        P.mark('fork_'+str(j),p,'fork',['迎杉岔','向水岔','绕梁岔'][j],'跟随地上的铜钉回到前坊。地图可见两道联络路。',6.28)
        P.road_lamp(ax(p,X,5.87),pi,1.24,True)
