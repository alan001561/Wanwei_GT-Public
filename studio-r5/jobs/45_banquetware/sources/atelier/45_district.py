"""百味瓷宴馆 · 谷道、六灶、雨廊。只增编整区，不改首席及食物库。"""
import importlib
from street import *

v=importlib.import_module('45_valley')
vec,side,dist,mean=v.vec,v.side,v.dist,v.mean
HUBS={
    'A':(0,0,2),'B':(-178,7,2),'C':(188,9,2),'D':(0,22,-204),
    'E':(-543,-17,-211),'F':(0,31,-492),
    'W':(-289,-8,-211),'T':(302,-8,-211),'P':(-1091,-43,196),'N':(-608,-13,-1128)}
OPEN={'A':'wen','B':'enw','C':'wne','D':'ns','E':'ew','F':'sne',
      'W':'sew','T':'nsw','P':'wen','N':'swn'}
WIDTH=8.0
NAMES=['听汤灶','叠笼灶','翻玉灶','照炭灶','抱瓮灶','凝露灶']
PLACES=dict(zip('ABCDEF',NAMES))
PLACES.update(W='西洄渡',T='东洄渡',P='晒瓷埠',N='笋泉驿',rs='环楼南檐',
              rn='环楼北檐',re='观潮栏',rw='听风栏',D44_45='西口',D40_45='北口')
DIR={'n':(0,0,-1),'s':(0,0,1),'e':(1,0,0),'w':(-1,0,0)}
def flat(p,q):
    return hypot(q[0]-p[0],q[2]-p[2])

class District(v.Town):
    def __init__(self):
        super().__init__()
        site=json.loads((ART/'45_landing.json').read_text('utf-8'))
        self.pieces=[p for p in site['assets'] if p[0] not in
            ['45_entry_rail','45_entry_ring_silhouette']]
        self.instances=[p for p in site['props'] if p[-1] not in ('vista','ceiling')]
        self.blocks=[b for b in site['collision'] if b[3]!='rim' or max(b[1])<6]
        self.gates,self.solids,self.ground=site['gates'],site['vault'],site['walk']
        self.kitchens,self.stories,self.lights=[site['kitchen']],site['stories'],site['lights']
        self.tables=[site['tables'][0]]
        self.rims=[];self.portals={};self.rivers=[];self.channels=[];self.cascades=[];self.wheels=[]
        self.stopovers=[];self.shelter=[];self.roofs=[];self.footprints=[]
        self.slots=[];self.arrows=[];self.paths=[]
        for g in self.gates:
            p=g['point']
            self.link(PLACES[g['id']]+'接应',g['id']+'_16',g['id'],
                 [plus(p,mul(g['inward'],i)) for i in (16,10,0)],'gate')
        self.views=[dict(id='听汤',eye=[-5.5,1.53,-2.38],at=[-5.7,1.27,-7.45])]

    def fence(self,m,a,b,tall=True,wood=True,secondary=False):
        size=dist(a,b)
        if size<.01:return
        self.rims.append([vec(a),vec(b)])
        if not tall:return
        material='wood' if wood else 'stone'
        color=WOOD if wood else '887766'
        # 近景手栏与立桩都从同一条道路剖面生长。端头做铜帽。
        for h,r in ([(.34,.038)] if secondary else [(.34,.038),(.887,.062)]):
            m.tube([shift(a,y=h),shift(b,y=h)],r,material,color,6,repeat=size*.624,caps=False)
        n=max(1,round(size/2.9))
        for j in range(n):
            p=mix(a,b,j/n)
            if secondary and j==0:
                m.tube([shift(p,y=.892),shift(p,y=1.016)],[.091,.074],'gold',BRASS,7)
                continue
            m.tube([p,shift(p,y=.137),shift(p,y=.956),shift(p,y=1.04)],
                    [.124,.096,.071,.098],material,EDGE if wood else '777568',6)
            m.tube([shift(p,y=.948),shift(p,y=.985)],.094,'gold',BRASS,6,caps=False)

    def harbor(self,tag):
        x,h,z=HUBS[tag]
        kitchen=tag in 'ABCDEF'
        index='ABCDEF'.find(tag)
        w,l=(30,36) if kitchen else (28,28)
        offset=7 if kitchen else 0
        c=(x,h,z-offset)
        self.point(tag,(x,h,z))
        self.footprints.append([tag,vec(c),w,l])
        if tag!='A':
            self.plaza(tag,c,w,l)
        m=Mesh()
        for key,d in DIR.items():
            half=(w if d[0] else l)*.5
            across=turn=(0,0,1) if d[0] else (1,0,0)
            mid=plus(c,mul(d,half))
            root=shift(mid,z=offset if d[0] else 0)
            ends=[plus(mid,mul(across,k*.5*(l if d[0] else w))) for k in [-1,1]]
            if key not in OPEN[tag]:
                self.fence(m,*ends)
                continue
            # 道路与院基只在真实边缘相接，中心线穿过院内净空。
            for ix,k in enumerate([-1,1]):
                self.fence(m,ends[ix],plus(root,mul(turn,k*WIDTH*.5)))
            dst=tag+'.'+key
            route=[HUBS[tag],root]
            if key=='n' and kitchen:
                route=[HUBS[tag]]+[(x+u,h,z+t) for u,t in
                    [(0,-2),(.81,-5.1),(.81,-13.3),(0,-17.3)]]+[root]
            self.link(PLACES[tag]+' · '+dict(n='北',e='东',w='西',s='南')[key]+'廊',tag,dst,route,'court')
            if tag!='A' or key!='n':
                for sign in (-1,1):
                    p=plus(plus(root,mul(across,sign*4.52)),mul(d,-.66))
                    self.add('waylamp',p,atan2(turn[2]*sign,-turn[0]*sign),1.,195,32)
                    self.block(shift(p,y=1.34),(.314,2.68,.314),kind='pole')
            # 压边与窄铜拼缝标出院内外，留出中央回车宽度。
            for j in range(3):
                t=plus(root,mul(d,-.15-j*.127))
                m.tube([shift(plus(t,mul(across,k*3.98)),y=.0029) for k in (-1,1)],
                    .018 if j!=1 else .036,'gold' if j==1 else 'tile',BRASS if j==1 else '366463',5,.16,hint=d)
        self.asset('rails_'+tag,m,c,184)
        if not kitchen:
            self.wayside(tag,c)
            return
        if index>0:
            # 每个灶使用独立器具布置，故事放到廊柱外侧，让出进灶通道。
            self.kitchen(index,(x-5.7,h,z-9.45),0,index)
            for j in range(2):
                t=index*2+j
                story=self.stories[t];old=story['site']
                pos=[x+(-11.09 if not j else -1.075),h,z-8.97]
                story.update(site=pos,stand=vec(shift(pos,z=1.105)))
                obj=next(o for o in self.instances if o[0]=='45_story'+str(t))
                obj[1]=pos
                block=next(b for b in self.blocks if b[3]=='story' and flat(b[0],old)<.025 and b[0][1]-h<1.4)
                block[0]=vec(shift(pos,y=.4))
                block[1]=[.69,.80,.615] if t%3==0 else [.96,.8,.675]
            p=(x+5.476,h,z-6.797)
            self.tables.append(vec(p))
            self.add('table',p,0,1,174,27,'station')
            self.block(shift(p,y=.39),(4.84,.78,1.43),kind='table')
            for sign in (-1,1):
                q=shift(p,x=sign*2.879)
                self.add('stool',q,.5*sign,1,90,17)
                self.block(shift(q,y=.214),(.425,.428,.425),kind='stool')
                q=shift(p,x=sign*3.572)
                self.add('waylamp',q,pi if sign>0 else 0,1,180,24)
                self.block(shift(q,y=1.33),(.307,2.66,.307),kind='pole')
                self.lights.append([vec(shift(q,x=-sign*.555,y=2.297)),[1,.55,.226],1.15,5.81])
            # 每灶背街有备料与盛装区，随灶种摆设。通行线两侧有意留缺口。
            self.pantry(index,c)
        layout=self.kitchens[index]
        layout['hub']=tag
        layout['hub_pos']=vec(HUBS[tag])
        layout['table']=self.tables[index]
        layout['full_name']=NAMES[index]
        self.roofs.append([vec(layout['site']),[5.03,3.22]])
        self.shelter.append([tag,vec(c)])
        hooks=json.loads((ART/'45_implements.json').read_text('utf-8'))['45_table_0']['sockets']
        for j in range(4):
            key='45_seat_%02d'%[6,8,9,11][j]
            p=plus(self.tables[index],hooks[key])
            self.slots.append(dict(id='45_banquetware_d%02d'%(index*4+j),socket=key,
                     pos=vec(p),stand=vec((p[0],h,p[2]+.89)),hub=tag))

    def pantry(self,index,c):
        x,h,z=c
        q=(x+5.84,h,z-8.24)
        self.add('table',q,0,1,140,28)
        self.block(shift(q,y=.39),(4.84,.78,1.43),kind='table')
        props=[['v04','v04','v05','v07'],['v06','v07','v06','v02'],
               ['v05','v08','v08','v03'],['v09','v02','v09','v06'],['v10','v11','v10','v11']]
        for sign in [-1,1]:
            for j,a in enumerate((-1.92,-.384,.384,1.92)):
                self.add(props[index-1][j],shift(q,x=a,y=.782,z=.434*sign),0 if sign>0 else pi,1,61,17)
        m=Mesh()
        # 在案后做高低不同的晾架，笼、锅、转签、莲盅和甜柑各有用途。
        for sign in [-1,1]:
            post(m,shift(q,x=sign*2.65,z=-.52),2.92,False,r=.108)
            self.block(shift(q,x=sign*2.65,y=1.46,z=-.52),(.301,2.92,.301),kind='post')
        m.tube([shift(q,x=k*2.91,z=-.52,y=2.79) for k in [-1,1]],.102,'wood',EDGE,8)
        for j in range(7):
            a=(j-3)*.71
            u=shift(q,x=a,y=2.79,z=-.52)
            m.tube([u,shift(u,y=-.48)],.014,'silk','b99c6b',5)
            for t in range(3+index%3):
                p=shift(u,x=.038*sin(2.41*t),y=-.46-.131*t,z=.057*cos(t*2.2))
                if index==1:
                    m.hoop(p,.097,.016,'wood','dca562',16,5)
                elif index==2:
                    fan(m,p,(.105,.33),j+t,'688448',False,-1.21)
                elif index==3:
                    m.tube([p,shift(p,x=.067,y=-.198,z=.033)],[.053,.007],'skin','c84522',7)
                elif index==4:
                    lotus(m,p,t,False)
                else:
                    m.ovoid(p,(.075,.066,.069),'skin','f69b32',10,6)
        self.asset('pantry_%d'%index,m,q,104)
        if index==3:
            m=Mesh()
            for a in (-1,1):
                for b in (-1,1):
                    p=shift(c,x=a*12.93,z=b*13.4)
                    post(m,p,8.29,False,.292)
                    self.block(shift(p,y=4.1),(.875,8.22,.875),kind='post')
                m.block(shift(c,x=a*12.93,y=8.06),(.413,.45,28.7),'wood',EDGE,.044)
                m.block(shift(c,z=a*13.4,y=8.14),(28.1,.52,.49),'wood',WOOD,.052)
            glazed_roof(m,shift(c,y=8.43),29.3,30.0,3.3,True,'3b6266',1.031)
            self.asset('charcoal_canopy',m,c,524)
            self.roofs.append([vec(c),[14.67,15.]])

    def wayside(self,tag,c):
        # 中途站的方向由支路决定，在没有开口的一面安窑、候潮亭或取水渠。
        k=next(i for i in DIR if i not in OPEN[tag])
        d=DIR[k];p=plus(c,mul(d,8.74));a=atan2(-d[0],-d[2])
        m=Mesh()
        for x in (-3.17,3.17):
            for z in (-1.74,1.74):
                sign=(x,0,z)
                post(m,sign,3.31,False,.138)
                self.block(shift(plus(p,rot(sign,a)),y=1.64),(.417,3.28,.417),a,'post')
        glazed_roof(m,(0,3.41,0),8.7,5.25,1.09,False,'385958',.54)
        for s in (-1,1):
            self.add('lamp',plus(p,rot((s*2.12,3.3,1.92),a)),a,1.5,174,41)
        if tag=='P':
            m.lathe(ORIGIN,[(2.14,0),(2.22,.18),(1.92,1.07),(1.31,1.73),(.62,1.89),(.43,2.94),(.31,2.96)],
                 'stone','97644c',32,ratio=.72,repeat=6)
            for y in (.18,.46,.75,1.08,1.34,1.66,1.88):
                r=2.22-.337*y-.23*y*y
                m.hoop((0,y,0),r,.043,'stone','c29167',32,6,.72)
            m.lathe((0,.032,1.293),[(.71,0),(.76,.255),(.55,.621),(.17,.82),(0,.82)],'iron','4b433c',15,ratio=.46)
            self.block(shift(p,y=1.07),(4.44,2.14,3.24),a,'kiln')
            for i in (-1,1):
                self.add('urn',plus(p,rot((i*2.57,0,1.03),a)),a,1.68,70,24)
        else:
            for sign in (-1,1):
                t=plus(p,rot((sign*1.89,0,0),a))
                self.add('stool',t,a,1.12,91,23)
                self.block(shift(t,y=.241),(.477,.482,.477),kind='stool')
            m.lathe(ORIGIN,[(0,0),(.831,0),(.852,.157),(.638,.18),(.53,.73),(.862,.76),(.87,.81),(0,.81)],
                  'slate','787366',18,8,.039)
            self.block(shift(p,y=.406),(1.73,.812,1.73),a,'well')
            self.add('kettle',shift(p,y=.811),a+.44,1.32,66,26)
            for j in range(6):
                self.add('v01',plus(p,polar(.533,j*tau/6,.811)),j,1,46,16)
        out=Mesh();out.put(m,p,a);self.asset('inn_'+tag,out,p,284)
        self.roofs.append([vec(p),[2.66,4.36] if d[0] else [4.36,2.66]])
        self.stopovers.append([tag,vec(plus(p,mul(d,-3.01)))])

    def road(self,name,u,w,knots,style='bridge',step=10.8):
        # 楼内外界线在同一环形剖面上。独立道路不把退让面叠铺到院内。
        def stop(k,other):
            if k in ('rs','rn','re','rw'):
                center=(0,22,-211)
                sign=1 if flat(other,center)>76 else -1
                return plus(self.points[k],mul(DIR[k[1]],8.8*sign))
            return self.points[k]
        p=stop(u,knots[0]);q=stop(w,knots[-1])
        controls=[p]+knots+[q]
        path=v.spline(controls,step)
        # 端面必须正交，最后一段不让样条把朝向拉偏。
        path[1]=mix(p,knots[0],min(.55,step/dist(p,knots[0])))
        path[-2]=mix(q,knots[-1],min(.55,step/dist(q,knots[-1])))
        steps=path[:]
        if u.startswith('r'):steps.insert(0,self.points[u])
        if w.startswith('r'):steps.append(self.points[w])
        self.link(name,u,w,steps,style)
        # 环楼是 96 段弦，不是切线圆。用弦方程放样接头，内缘缩回一弦差，
        # 外缘则在栈道两侧补扇形踏板，避免切点通行、并行两人却踩空的裂缝。
        for node,j in [(u,0),(w,-1)]:
            if not node.startswith('r'):continue
            radial=DIR[node[1]]
            axis=rot(radial,pi/2)
            center=path[j]
            sag=WIDTH*.5*sin(pi/96)/cos(pi/96)
            exterior=flat(center,(0,22,-211))>76
            edge=plus(center,mul(radial,-sag))
            patch=Mesh()
            if not exterior:path[j]=edge
            for sign in (-1,1):
                a=plus(edge,mul(axis,4*sign))
                b=plus(center,mul(axis,4*sign)) if exterior else edge
                tri=[center,a,b]
                if cross(diff(a,center),diff(b,center))[1]<0:tri=[center,b,a]
                self.ground.append([*[vec(z) for z in tri],'ring'])
                patch.tri(tri,'slate','a0957b',[(z[0]*.58,z[2]*.58) for z in tri])
            self.asset('join_'+node+('_out' if exterior else '_in'),patch,center,420)
        self.ribbon.extend(path)
        ridge=style=='ridge'
        brook=style=='brook'
        gate=w.endswith('_16')
        widths=[]
        dev=[]
        for j,t in enumerate(path):
            d=side(path[max(j-1,0)],path[min(j+1,len(path)-1)])
            width=WIDTH/2
            if ridge:width+=min(1.,j/4.,(len(path)-j-1)/4.)*(.63+.51*sin(j*.48))
            if gate:width+=max(0,1-(len(path)-j-1)/3.)*2
            widths.append(width)
            dev.append(d)
        self.paths.append([name,[vec(t) for t in path],widths])
        def flank(j,sig,off=0,y=0):
            return shift(plus(path[j],mul(dev[j],(widths[j]+off)*sig)),y=y)
        def safe(t,margin=0):
            return max(abs(t[0]),abs(t[2]))<2047.99-margin
        # 三角面对角线、地面查询与边石用完全一致的参数域。
        m=Mesh();detail=Mesh();start=0;run=0
        stream=[]
        n=len(path)-1
        g=self.seed
        for i in range(n):
            a,b=flank(i,-1),flank(i,1)
            c,d=flank(i+1,1),flank(i+1,-1)
            l=dist(path[i],path[i+1])
            assert l>.1 and abs(path[i][1]-path[i+1][1])/l<.315,(name,i,l,path[i:i+2])
            self.floor_quad([a,b,c,d],style)
            def surface(t,k,h=.002):
                if t<=k:r=plus(a,plus(mul(diff(b,a),k),mul(diff(c,b),t)))
                else:r=plus(a,plus(mul(diff(c,d),k),mul(diff(d,a),t)))
                return shift(r,y=h)
            def top(z,poly,mat,col,tex=None):
                uv=tex or [(0,0),(1,0),(1,1),(0,1)]
                for k in [(0,1,2),(0,2,3)]:
                    v.tri(z,*[poly[j] for j in k],mat,col,[uv[j] for j in k])
            sw=dist(a,b)*.58
            color='847e71' if ridge else '858a7c' if brook else '948a7b'
            top(m,[a,b,c,d],'slate',ramp(color,.974+.044*cos(i*1.43)),
                [(0,run),(sw,run),(sw,run+l*.58),(0,run+l*.58)])
            # 铺石实缝，嵌铜、泄水砖和不规则路肩。近景层可整体卸下。
            num=max(1,round(l/(1.63 if ridge else 1.16)))
            for s in range(num):
                t=(s+.078)/num
                for k1,k2 in [(0,t),(t,1)]:
                    if k2-k1>.016:
                        top(detail,[surface(t,k1),surface(t,k2),surface(t+.016/l,k2),surface(t+.016/l,k1)],
                                'ink','554e45')
                for k1 in ([.212,.533,.83] if s%2 else [.328,.695]):
                    p0=t;p1=min(1,t+.981/num)
                    ts=[p0]+([k1] if p0<k1<p1 else [])+[p1]
                    for t0,t1 in zip(ts,ts[1:]):
                        top(detail,[surface(t0,k1),surface(t0,k1+.0022),surface(t1,k1+.0022),surface(t1,k1)],
                            'ink','675e50')
            for k in (.083,.917):
                for t0,t1 in [(0,k),(k,1)]:
                    top(m,[surface(t0,k-.004,.003),surface(t0,k+.004,.003),
                          surface(t1,k+.004,.003),surface(t1,k-.004,.003)],
                        'tile' if ridge else 'gold','52635c' if ridge else 'bc905b')
            if ridge or brook:
                bank_sign=1 if '北' in name or brook else -1
                def river_pt(j):
                    gap=min(1.,j*.25,(n-j)*.25)
                    r=flank(j,bank_sign,(8.5+3.5*sin(j*.32))*gap+5.4,-8.7 if brook else -9.6)
                    return r
                if i==0:stream.append(river_pt(0))
                stream.append(river_pt(i+1))
                ww=4.2 if brook else 3.35
                uv=[(0,run),(2.4,run),(2.4,run+l*.42),(0,run+l*.42)]
                top(m,[plus(stream[j],mul(dev[j],s*ww)) for j,s in [(i,-1),(i,1),(i+1,1),(i+1,-1)]],
                             'water','589f9b' if brook else '447a79',uv)
            for sign,(left,right) in enumerate([(a,d),(b,c)]):
                sign=sign*2-1
                length_side=dist(left,right)
                def wall(l0,r0,l1,r1,material,c0):
                    ln=length_side*.422;hh=dist(l0,l1)*.43
                    m.quad([l0,r0,r1,l1],material,c0,[(0,0),(ln,0),(ln,hh),(0,hh)],flip=sign<0)
                wall(left,right,shift(left,y=-.227),shift(right,y=-.227),'stone','ae9275')
                wall(shift(left,y=-.227),shift(right,y=-.227),flank(i,sign,-.144,-.386),
                    flank(i+1,sign,-.144,-.386),'stone','685548')
                wall(flank(i,sign,-.144,-.386),flank(i+1,sign,-.144,-.386),flank(i,sign,-.17,-.946),
                     flank(i+1,sign,-.17,-.946),'stone','75685a')
                if not ridge:
                    self.fence(detail,left,right,secondary=True)
                    # 远档保留连续扶手和石基。近景才有铜帽、格档。
                    m.tube([shift(left,y=.891),shift(right,y=.891)],.056,'wood',EDGE,5,caps=False)
                    m.tube([left,shift(left,y=.946)],.087,'wood',WOOD,5,caps=False)
                    if i%3==1 and 1<i<n-1:
                        t=mix(left,path[i],.18)
                        self.add('pier',shift(t,y=-.791),0,(1.682,t[1]+91,1.682),318,64,'abutment')
                else:
                    self.fence(m,left,right,False)
                    def shoulder(j):
                        fac=min(1.,j*.335,(n-j)*.335)
                        u=flank(j,sign,1.24+(.42+.413*sin(j*.58+sign))*fac,-.079+.094*cos(j*.83+sign))
                        s=flank(j,sign,3.47+1.13*sin(.36*j+sign)*fac,-.44+.61*cos(j*.64+sign)*fac)
                        if sign==bank_sign:
                            edge=plus(stream[j],mul(dev[j],-sign*2.67))
                            end=shift(edge,y=-1.8)
                        else:
                            end=flank(j,sign,8.4+fac*4.6,fac*(2.8+4.4*sin(j*.315))-.6)
                        return [flank(j,sign),u,s,end,(end[0],-209.,end[2])]
                    verts=[shoulder(j) for j in (i,i+1)]
                    for level in range(4):
                        r1,r2=verts[0][level:level+2];s1,s2=verts[1][level:level+2]
                        # 路肩上表面朝上。高差大的外壁朝向谷内。
                        if level<3:
                            top(m,[r1,s1,s2,r2],['slate','moss','stone'][level],
                                ['827b68','747554','6b695a'][level],[(0,0),(l*.44,0),(l*.44,1.64),(0,1.64)])
                        else:wall(r1,s1,r2,s2,'stone','565751')
                    # 断续缘石防踩空，缺口处有石芽、蕨草或望水护木。
                    if sign==bank_sign and i%7 in (1,2,3,4):
                        self.rims.pop()
                        self.fence(detail,left,right)
                    if gate and i==n-1:
                        # 加宽的末节是斜线。石条圆截面必须在平接线前收头。
                        end=mix(right,left,.33/length_side)
                        m.tube([shift(left,y=.071),shift(end,y=.071),shift(mix(right,left,.16/length_side),y=.022)],
                               [.138,.138,.058],'slate','967f63',6)
                    else:
                        m.tube([shift(left,y=.071),shift(right,y=.071)],.138,'slate','967f63',6,caps=False)
                    if i not in (0,n-1):
                        for j in range(2):
                            t=g.uniform(.04,.92)
                            p=mix(mix(left,verts[0][1],.64),mix(right,verts[1][1],.64),t)
                            self.add('grass',shift(p,y=-.022),g.random()*tau,g.uniform(.58,1.42),55,18,'edge')
                        t=verts[0][2]
                        if safe(t,4):
                            self.add('reef',shift(t,y=-.48),g.random()*tau,(2.27,g.uniform(.62,2.36),1.62),128,34,'edge')
                            if i%7==int(sign>0):
                                self.add('bamboo',shift(t,y=-.13),g.random()*tau,g.uniform(1.05,1.86),132,38,'edge')
                        if sign!=bank_sign and i%2 and 2<i<n-3:
                            # 贴着谷壁的岩脉，岩根下沉，用同一套剖分衔接土坡。
                            t=flank(i,sign,24.9+4.64*sin(i*.47),-34)
                            if safe(t,24):
                                self.add('reef',t,g.random()*tau,(12.35,g.uniform(39,71),14.12),390,83,'ridge')
                if i%5==2 and sign==(-1 if i%10==2 else 1):
                    p=mix(left,path[i],.092)
                    self.add('waylamp',p,atan2(dev[i][2]*sign,-dev[i][0]*sign),1,203,36)
                    self.block(shift(p,y=1.34),(.322,2.68,.322),kind='pole')
                    if i%15==2:self.lights.append([vec(shift(p,y=2.19)),[1,.519,.179],1.1,6.02])
            m.quad([shift(z0,y=-.939) for z0 in [a,b,c,d]],'stone','504c43',
                   [(0,0),(sw,0),(sw,l*.47),(0,l*.47)],flip=False)
            run+=l*.58
            if i-start>=8 or i==n-1:
                center=mean(path[start:i+2])
                key='path_%03d'%self.count
                self.asset(key,m,center,371)
                self.asset(key+'_near',detail,center,141,True,False)
                self.count+=1
                m=Mesh();detail=Mesh();start=i+1
        if stream:
            self.rivers.append([name,[vec(t) for t in stream]])
            self.channels.append([name,[[vec(plus(q,mul(dev[i],sign*ww))) for sign in (-1,1)]
                                       for i,q in enumerate(stream)]])

    def network(self):
        for tag in HUBS:self.harbor(tag)
        self.balcony()
        # 每段实体栏杆与碰撞取同一弦。南北内外均可过，东西只能从外环进入。
        for sign in (-1,1):
            rails=Mesh()
            radius=76+8.54*sign
            def rim(j):
                return plus((0,22,-211),polar(radius,pi/2-j*tau/96))
            for j in range(96):
                a,b=rim(j),rim(j+1)
                if j%24 in (0,23) and (j%48 in (0,47) or sign>0):
                    end=4./(radius*sin(tau/96))
                    if j%24==0:
                        a=mix(a,b,end)
                    else:
                        b=mix(b,a,end)
                        rails.tube([b,shift(b,y=1.026)],.092,'wood',EDGE,7)
                self.fence(rails,a,b)
            self.asset('balustrade_'+('outer' if sign>0 else 'inner'),rails,(0,22,-211),429)
        for obj in self.instances:
            if obj[0]=='45_stool' and abs(obj[1][1]-22)<.02 and flat(obj[1],(0,22,-211))>60:
                self.block(shift(obj[1],y=.214),(.43,.428,.43),kind='stool')
        self.road('西蒸桥','A.w','B.e',[(-36,0,2),(-74,2,14),(-125,6,7),(-149,7,2)])
        self.road('东玉桥','A.e','C.w',[(33,0,2),(76,3,-6),(134,8,10),(158,9,2)])
        self.road('引宴长阶','A.n','rs',[(0,0,-29),(0,8,-62),(0,16,-95),(0,22,-120.2)],step=6.)
        self.road('伏火南廊','rs','D.s',[(0,22,-154),(0,22,-181)],step=6.)
        self.road('伏火北廊','D.n','rn',[(0,22,-240),(0,22,-267)],step=6.)
        self.road('北檐听雨','rn','F.s',[(0,22,-313),(25,24,-371),(18,30,-443),(0,31,-461)])
        self.road('蒸云栈','B.n','rw',[(-178,7,-40),(-187,10,-83),(-183,16,-145),
                    (-158,19,-189),(-120,22,-211),(-98,22,-211)])
        self.road('翻玉悬脊','C.n','re',[(188,9,-45),(212,12,-101),(190,18,-162),
                    (151,21,-201),(115,22,-211),(95,22,-211)])
        self.road('西洄下汀','B.w','W.s',[(-212,7,2),(-273,4,-39),(-310,-5,-116),(-289,-8,-178)])
        self.road('东洄下汀','C.e','T.s',[(226,9,2),(317,6,-47),(340,-3,-107),(302,-8,-174)])
        self.road('一线天 · 环楼下层','W.e','T.w',[(-247,-8,-211),(-109,-8,-211),
                 (0,-8,-211),(137,-8,-211),(265,-8,-211)],'brook',12.0)
        self.road('藕花渡','W.w','E.e',[(-323,-8,-211),(-392,-12,-242),(-472,-16,-229),
                    (-510,-17,-211)],'brook')
        self.road('梨泉涧','T.n','F.e',[(302,-8,-237),(331,-3,-313),(246,9,-386),
                    (191,18,-451),(94,28,-508),(32,31,-492)],'ridge',11.)
        self.road('西窑背河','E.w','P.e',[(-584,-17,-211),(-686,-21,-198),(-752,-24,-111),
                    (-875,-29,-65),(-908,-32,23),(-957,-38,151),(-1049,-43,196)],'ridge',14.)
        self.road('西口 · 灰青盐道','P.w','D44_45_16',[(-1128,-43,196),(-1210,-47,227),
                    (-1359,-53,206),(-1482,-64,287),(-1542,-65,372),(-1708,-73,399),
                    (-1829,-80,453),(-1945,-84,480),(-2016,-84,480)],'ridge',14.)
        self.road('北汲泉道','F.n','N.s',[(0,31,-542),(-48,27,-632),(-191,19,-683),
                    (-290,17,-748),(-451,8,-756),(-536,-5,-862),(-620,-11,-932),
                    (-608,-13,-1085)],'ridge',14.)
        self.road('北口 · 叠瀑径','N.n','D40_45_16',[(-608,-13,-1182),(-575,-17,-1286),
                    (-520,-19,-1381),(-539,-21,-1493),(-492,-24,-1641),(-588,-33,-1826),
                    (-608,-36,-1947),(-608,-36,-2012)],'ridge',14.)
        self.road('古瓷驮道','P.n','N.w',[(-1091,-43,154),(-1189,-36,14),(-1171,-30,-192),
                    (-1308,-24,-383),(-1294,-20,-598),(-1201,-19,-670),(-1087,-12,-857),
                    (-914,-7,-929),(-767,-11,-1083),(-661,-13,-1128)],'ridge',14.)
        # 环楼与两层廊桥共用谷空。桥下通行区内不立墩，也不缩小行走碰撞。
        under=( -277, 289 )
        def retained(part):
            k,p,_,size,*_=part
            if k=='45_pier' and p[1]>-6 and under[0]<p[0]<under[1] and abs(p[2]+211)<8+size[0]:
                return False
            return True
        self.instances=list(filter(retained,self.instances))
        # 柱头仍扣住桥腹，柱脚深入起伏岩床下。以长轴重复石材，避免整根拉伸一片纹理。
        for part in self.instances:
            if part[0]=='45_pier':
                part[3][1]=round(part[1][1]+206.,5)
                part[0]='45_valley_pier'
        for low in (False,True):
            pier=bridge_pier(low)
            stone=pier.parts['stone']
            stone.uv=[(u,v*36.) for u,v in stone.uv]
            self.bank.add('45_valley_pier_'+str(int(low)),pier)

    def geology(self):
        """含门洞的完整封岩、层状洞顶、向下游跌落的水和河床。
        只将本侧的通路和岩缘列入可行走面，低处水池从不返回虚假高度。
        """
        g=self.seed
        self.seals=[]
        for sign in 'wnes':
            edge=DIR[sign]
            along=(0,0,1) if edge[0] else (1,0,0)
            origin=mul(edge,2048 if sign in 'wn' else 2047.75)
            gap={'w':480,'n':-608}.get(sign)
            spans=[(-2048,gap-6),(gap+6,2047.75)] if gap else [(-2048,2047.75)]
            for tag,(lo,hi) in enumerate(spans):
                self.seals.append([sign,lo,hi])
                columns=max(3,round((hi-lo)/63))
                m=Mesh();last=None;start=0
                for j in range(columns+1):
                    t=lo+(hi-lo)*j/columns
                    near=abs(gap-t) if gap else 4096
                    amplitude=min(1.,min(t+2048,2047.75-t,near-6)/128.)
                    column=[]
                    for level,alt in enumerate([-233,-109,-92,-36,-7,17,52,95,126]):
                        off=amplitude*(34+18*sin(j*.849+level*.56)+g.uniform(-8,13))
                        p=plus(plus(origin,mul(along,t)),mul(edge,-off))
                        column.append((p[0],alt+amplitude*4.7*cos(t/77+level),p[2]))
                    if last:
                        for k in range(len(column)-1):
                            poly=[last[k],column[k],column[k+1],last[k+1]]
                            if j in (1,columns):self.solids.append([vec(t0) for t0 in poly])
                            clr=['474e50','756451','5c5f59','747367','61695e','555d59','494e50','615d54'][k]
                            m.quad(poly,'stone',ramp(clr,g.uniform(.89,1.09)),
                                   [(0,0),(5,0),(5,4),(0,4)],flip=sign in 'ws')
                    last=column
                    if j-start>=6 or j==columns:
                        # 四分之一米的局部基点可精确表示两端，避免边岩重组时在半开边界多出微米。
                        center=plus(origin,mul(along,round((lo+((start+j)/2)*(hi-lo)/columns)*4)/4))
                        self.asset('seal_%s%d_%02d'%(sign,tag,j),m,center,755,False,False)
                        start=j;m=Mesh()
        # 门洞之外的下槛与拱肩岩层填实至边界，内壁仍按既定的剖面回读。
        for gate in self.gates:
            p=gate['point'];a=gate['along'];b=gate['inward']
            m=Mesh()
            def point(r,y,t=0):return shift(plus(plus(p,mul(a,r)),mul(b,t)),y=y)
            def wall_panel(points,color):
                normal=cross(diff(points[1],points[0]),diff(points[2],points[0]))
                m.quad(points,'stone',color,[(0,0),(1,0),(1,5),(0,5)],flip=dot(normal,b)<0)
            wall_panel([point(-6,-121),point(6,-121),point(6,0),point(-6,0)],'535557')
            for j in range(1,5):
                start,end=gate['cut'][j:j+2]
                wall_panel([start,end,(end[0],125,end[2]),(start[0],125,start[2])],'686c63')
            for sign in (-1,1):
                rows=[[point(sign*(6+r),y,d) for d in (.012,5,10,16,19)] for r,y in
                   [(.02,0),(.02,7),(.79,11.8),(8.2,18.5),(18.6,16.4),(31.2,-24)]]
                m.grid(rows,'stone','565f5a',lambda i,j:(i,j*2),flip=sign*(1 if b[0] else -1)<0)
            for j in range(1,5):
                aa,ab=gate['cut'][j:j+2]
                poly=[plus(aa,mul(b,16)),plus(ab,mul(b,16)),
                      shift(plus(ab,mul(b,17.1)),y=17.2),shift(plus(aa,mul(b,17.1)),y=17.2)]
                wall_panel(poly,'73736a')
            self.asset('portal_'+gate['id'],m,p,487)
        # 切开山腹可见多处挑空。洞底起伏只作视觉岩床，不加入可走面。
        for cx in range(-1920,2048,256):
            for cz in range(-1920,2048,256):
                def bed(x,z,ceiling):
                    x=min(2047.75,x);z=min(2047.75,z)
                    ref=102 if ceiling else -151
                    return (x,ref+(7 if ceiling else 14)*(sin(x*.011+z*.015)+cos(z*.024)+
                                     .77*sin(x*.051+z*.03)+.59*cos(z*.111+x*.052)),z)
                m=Mesh()
                for upper in (False,True):
                    rows=[[bed(cx-128+i*32,cz-128+j*32,upper) for i in range(9)] for j in range(9)]
                    m.grid(rows,'stone','596060' if upper else '474e46',
                           lambda i,j:(i*3.2,j*3.2),flip=not upper)
                self.asset('cavern_%d_%d'%((cx+1920)//256,(cz+1920)//256),m,(cx,0,cz),657,False,False)
        # 复用真实岸线。急弯不能用相邻河心切线重算水岸，否则会露出三角缝。
        for ix,(_,bank) in enumerate(self.channels):
            line=self.rivers[ix][1]
            m=Mesh();start=0
            for j in range(len(line)-1):
                for s in (0,1):
                    p,q=bank[j][s],bank[j+1][s]
                    h=dist(p,q)*.38
                    base=[(v[0],-210.,v[2]) for v in (q,p)]
                    m.quad([p,q,*base],'stone','4d5952',[(0,0),(h,0),(h,38),(0,38)],flip=s==0)
                    # 水线冲蚀出的浅色石唇，随水道收放，不伸到路面。
                    m.tube([shift(p,y=-.066),shift(q,y=-.066)],.197,'moss','627a5b',6,.87,h,caps=False)
                if j==0 or j==len(line)-2:
                    k=0 if j==0 else -1
                    p,q=bank[k]
                    m.quad([p,q,(q[0],-210.,q[2]),(p[0],-210.,p[2])],'stone','585e56',
                           [(0,0),(3,0),(3,39),(0,39)],flip=j!=0)
                if j-start>=12 or j==len(line)-2:
                    self.asset('bed_%d_%d'%(ix,j),m,mean(line[start:j+2]),370)
                    start=j+1;m=Mesh()
        # 承接首席水面的 48 段外轮廓，池壁穿入洞床。
        m=Mesh()
        rim=[(477*cos(a),-19-.016*477+.39*sin(8*a+1.55),477*sin(a)-156)
             for a in [tau*k/48 for k in range(49)]]
        m.grid([rim,[(p[0],-211.,p[2]) for p in rim]],'stone','4d5a56',
               lambda u,k:(u*12,k*32),wrap=True)
        self.asset('lake_bed',m,(0,-64,-156),765,False,False)
        # 沿水脉的峭壁与钟乳柱受路心及上下层净空约束，不能截断行程。
        centers=np.array([point for _,_,_,line,_ in self.edges for point in line])[:,[0,2]]
        for i in range(386):
            if i<163:
                ang=i*2.40008
                r=g.uniform(52,555)
                x,z=cos(ang)*r,-183+sin(ang)*r
            else:
                q=g.choice(centers)
                x,z=q[0]+g.uniform(-184,184),q[1]+g.uniform(-184,184)
            distance=np.sqrt(np.min((centers[:,0]-x)**2+(centers[:,1]-z)**2))
            extent=min((distance-22)*.51,(2046-max(abs(x),abs(z)))*.51,g.uniform(33,107))
            if extent<9:continue
            h=g.uniform(39,175)
            self.add('reef',(x,-114,z),g.uniform(0,tau),(extent,h,extent*.82),552,74,'crag')
            if i%3:
                self.add('reef',(x,111,z),g.uniform(0,tau),(extent*.96,g.uniform(35,97),extent),504,52,'ceiling')
        for j,(x,y,z,a,h) in enumerate([
                 (-73,-21,-98,-.92,52),(83,-23,-315,.47,74),(-376,-22,-286,.89,42),
                 (-872,-40,3,2.98,53),(-586,-33,-1490,-1.32,69),(-1151,-23,-820,-1.94,47)]):
            center=(x,y,z)
            self.cascades.append(vec(center))
            m=Mesh()
            for i in range(7):
                # 断续的薄流各有凹凸边与水沫，跌落时向前抛出。
                seed=1.76*i
                def point(u,t):
                    return rot(((i-3)*1.02+u+.106*sin(8.72*t+seed),
                        h*(1.-t*t),.59+5.44*t+.67*sin(t*3.04)+.237*cos(seed)),a)
                rows=[[point(u,j/19.) for u in [-.421,.038,.429]] for j in range(20)]
                m.grid(rows,'water','9bd5ce',lambda u,j:(u*.48,j*.68))
                for s in (-1,1):
                    m.tube([point(s*.413,k/18) for k in range(19)],.048,'mist','e5eee0',4,caps=False)
                for j0 in range(6):
                    p=shift(point(g.uniform(-.52,.52),1),y=g.uniform(-.25,.29))
                    m.ovoid(p,(.46,g.uniform(.19,.88),.62),'mist','d6eee3',7,4)
            for r in (2.78,3.37,4.44):
                m.hoop(point(0,1),r,.05,'water','cde4ca',32,5,.82,7,.039)
            # 上游岩龛、下游潭床与水面靠在同一处。
            m.lathe(rot((0,-.24,6.2),a),[(0,-210.-y),(8.9,-210.-y),(8.6,-17),(10.5,-.1),(10.21,0),(0,0)],
                    'stone','5e655d',27,5,.11)
            m.lathe(rot((0,-.236,6.2),a),[(0,0),(10.03,0)],'water','478889',27,5,.107)
            self.add('reef',plus(center,rot((-1,-33,-10.11),a)),a,(19.,h+36,13.),409,66,'crag')
            out=Mesh();out.put(m,center)
            self.asset('fall_%d'%j,out,center,426,False,False)
        # 巨岩下伸到岩床，保留原来的最高点，独立岩层纹理按竖向重排。
        for part in self.instances:
            key,p,_,scale,_,_,kind=part
            if key!='45_reef' or kind not in ['crag','ridge','ceiling']:
                continue
            part[0]='45_strata'
            if kind=='ceiling':
                p[1]=round(130.72-.162*scale[1],5)
            else:
                scale[1]=round(scale[1]+(p[1]+208.)/1.071,5)
                p[1]=-208.
        for low in (False,True):
            mass=rock(low)
            for surf in mass.parts.values():
                surf.uv=[(u*2.8,v*5.44) for u,v in surf.uv]
            self.bank.add('45_strata_'+str(int(low)),mass)
        self.water_mill()

    def water_mill(self):
        # 六辐双圈、木斗和铜销。物体原点在水平主轴，转动时架脚静止。
        wheel=Mesh()
        for sign in (-1,1):
            for r in (3.94,4.27):
                wheel.hoop((0,.64*sign,0),r,.119,'wood',OAK,48,6)
            wheel.lathe((0,.64*sign,0),[(.43,-.18),(.42,.16),(.382,.227),(0,.227)],'wood',WOOD,16)
            for k in range(12):
                wheel.tube([polar(.22,k*tau/12,.64*sign),polar(4.19,k*tau/12,.64*sign)],
                       [.108,.092],'wood',EDGE,6,repeat=4)
        for j in range(24):
            a=j*tau/24
            wheel.block(polar(4.12,a),(.684,1.56,.113),'wood',OAK,.015,-a+.25)
            for k in (-1,1):
                wheel.tube([polar(4.16,a,.681*k),polar(4.16,a,.833*k)],.087,'gold',BRASS,7)
        out=Mesh();out.put(wheel,pitch=pi*.5)
        self.bank.add('45_waterwheel',out)
        for i,target_x in enumerate([-216.,162.]):
            line=self.rivers[0][1]
            front,back=next((p,q) for p,q in zip(line,line[1:]) if p[0]<=target_x<=q[0])
            stream=mix(front,back,(target_x-front[0])/(back[0]-front[0]))
            center=shift(stream,y=3.48)
            self.wheels.append(vec(center))
            m=Mesh()
            m.tube([(0,0,-3.86),(0,0,3.86)],.214,'wood',WOOD,9)
            for k in [-1,1]:
                for s in [-1,1]:
                    foot=(s*2.63,-3.38,k*2.71)
                    m.tube([foot,(0,0,k*2.71)],[.237,.188],'wood',EDGE,8,repeat=5)
                    m.lathe(foot,[(.52,-1.12),(.49,-.12),(.41,.18),(0,.18)],'slate','7a8276',9)
                m.tube([(0,0,k*2.71),(0,0,k*2.91)],.49,'gold',BRASS,11)
                m.tube([(-2.31,-2.65,k*2.71),(2.31,-2.65,k*2.71)],.147,'wood',WOOD,7)
                for j in range(4):
                    m.tube([(2.29+.39*u,-3.472+.013*j,.742*k+.24*k*j+.13*sin(j+1.2*u)) for u in range(6)],
                           [.013,.041,.036,.053,.027,.003],'mist','ccdedb',5,caps=False)
            out=Mesh();out.put(m,center)
            self.asset('mill_'+str(i),out,center,265)

    def distance_models(self):
        # 最远档仍为带纹理的独立三维器物，保留腰封、流苏与地坪接点。
        m=Mesh()
        m.tube([(0,0,0),(0,-.158,0)],.012,'wood',WOOD,4)
        m.lathe(ORIGIN,[(.067,-.58),(.171,-.465),(.177,-.276),(.085,-.151)],
                'paper','ff9e44',9,6,.036,repeat=3)
        for h in [-.58,-.171]:
            m.lathe((0,h,0),[(0,-.01),(.085,-.01),(.112,.027),(0,.027)],'wood',EDGE,8)
        m.tube([(0,-.583,0),(0,-.663,0),(.02,-.84,0)],[.011,.025,.021],'paper','b84323',5)
        for k,p in [('45_mount',ORIGIN),('45_flame',(0,-.347,0)),('45_tassel',(0,-.599,0))]:
            m.socket(k,p)
        self.bank.add('45_lamp_2',m)
        m=tabletop(4.84,1.43,.78,True,True)
        m.block((0,.781,0),(4.774,.0026,.474),'silk','a73e2a',freq=1.8)
        for sign in (-1,1):
            for i in range(6):
                x=(i-2.5)*.768
                m.quad([(x+u,.782,.434*sign+v) for u,v in
                        [(-.302,-.208),(-.302,.208),(.302,.208),(.302,-.208)]],'silk','355f5a')
                m.socket('45_seat_%02d'%(i+(6 if sign>0 else 0)),(x,.782,.434*sign))
        for x in (-1.87,0,1.87):
            p=(x,.783,0)
            m.lathe(p,[(0,0),(.103,.02),(.099,.109),(.058,.158),(0,.198)],'celadon','528679',7)
            m.tube([shift(p,y=.084,x=.078),shift(p,y=.16,x=.161)],[.026,.019],'celadon','85a891',5)
        self.bank.add('45_table_2',m)

    def save(self):
        self.bank.close()
        out_json(ART/'45_district.json',dict(origin=v.HOME,assets=self.pieces,props=self.instances,
            walk=self.ground,collision=self.blocks,lights=self.lights,gates=self.gates,vault=self.solids,
            kitchens=self.kitchens,kitchen=self.kitchens[0],stories=self.stories,tables=self.tables,
            plates=self.slots,rims=self.rims,edges=self.edges,points=self.points,places=PLACES,views=self.views,
            waterways=self.rivers,channels=self.channels,cascades=self.cascades,wheels=self.wheels,stops=self.stopovers,
            roofs=self.roofs,courts=self.footprints,seals=self.seals,scope='本侧独立版，端屏由本地演示或宿主解除'))
        measure=sum(dist(p,q) for e in self.edges for p,q in zip(e[3],e[3][1:]))
        print('六灶',len(self.kitchens),'物件',len(self.instances),'地坪三角',len(self.ground),
              '图边',len(self.edges),'边长合计',round(measure,2),'米，仅作设计参考，不作实走')

def assemble():
    site=District()
    site.network()
    site.geology()
    site.distance_models()
    site.save()
