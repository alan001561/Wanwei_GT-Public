"""依谷势展开的片岩、沿水根系和各口拱壁。脚下路基由 rv27_routes 给出。"""
from rv27_routes import *

class District:
    def __init__(self):
        self.assets={};self.pieces=[];self.sites=[];self.boxes=[];self.batches={}
        self.basins=[];self.stories=[];self.rooms=[];self.light=[];self.cameras=[]
        self.valley_ends={key:[] for key in PADS}
        self.suspensions=[]
    def save(self,g,key,origin=O):
        if key in self.assets:raise ValueError('资源重名 '+key)
        self.assets[key]=g.export(key,origin)
    def put(self,g,key,origin=O,distance=390,style='solid',detail=False,collision=False):
        if not g.f:return
        self.save(g,key,origin)
        self.instance(key,origin,0,1,distance,style,detail,collision)
    def instance(self,key,pos,angle=0,size=1,distance=165,style='solid',detail=False,collision=False):
        self.pieces.append([key,roundv(pos),round(angle,5),round(size,5),distance,style,detail,collision])
    def stamp(self,key,pos,angle=0,size=1,detail=True):
        # 只将同一地址内同类远景合并，保留地址间独立的可见性
        cell=(int((pos[0]+2048)//256),int((pos[2]+2048)//256))
        self.batches.setdefault((key,cell,detail),[]).append([*roundv(pos,3),round(angle,4),round(size,4)])
    def settle(self,ground):
        # 以同一网格的重心坐标精确投放路灯和路边草脚，避免坡道上按中心点高度悬空
        table={}
        for fi in ground.f:
            a,b,c=[ground.p[v] for v in fi]
            u=diff(b,a);v=diff(c,a)
            inv=1./(u[0]*v[2]-u[2]*v[0])
            for x in range(math.floor(min(a[0],b[0],c[0])/16),math.floor(max(a[0],b[0],c[0])/16)+1):
                for z in range(math.floor(min(a[2],b[2],c[2])/16),math.floor(max(a[2],b[2],c[2])/16)+1):
                    table.setdefault((x,z),[]).append((a,u,v,inv))
        def foot(y,x,z):
            heights=[]
            for a,u,v,inv in table.get((math.floor(x/16),math.floor(z/16)),[]):
                r=((x-a[0])*v[2]-(z-a[2])*v[0])*inv
                s=((z-a[2])*u[0]-(x-a[0])*u[2])*inv
                if r>=-.00001 and s>=-.00001 and r+s<=1.00001:heights.append(a[1]+u[1]*r+v[1]*s)
            return min(heights,key=lambda h:abs(h-y),default=None)
        for (key,cell,detail),items in self.batches.items():
            if not (key=='guide' or key.startswith('bank_')):continue
            keep=[]
            for row in items:
                x,y,z,angle,scale=row
                h=foot(y,x,z)
                if h is None:continue
                if key=='guide':
                    row[1]=round(h,5)
                    self.block((x,h+1.39*scale,z),.628*scale,2.78*scale,.628*scale,angle,'引路灯')
                elif max(abs(x),abs(z))>25 or y<0.:
                    row[1]=round(h-.022*scale,5)
                keep.append(row)
            items[:]=keep
        self.batches={key:v for key,v in self.batches.items() if v}
    def block(self,p,w,h,d,angle=0,tag=''):
        self.boxes.append([*roundv(p),round(w,4),round(h,4),round(d,4),round(angle,5),tag])
    def long_block(self,a,b,h,d,offset=0.,tag=''):
        delta=diff(b,a)
        self.block(mad(mix(a,b,.5),Y,h*.5+offset),hypot(delta[0],delta[2]),h+abs(delta[1]),d,atan2(-delta[2],delta[0]),tag)
    def site(self,kind,index,title,pos,reach=2.8,tip='',access=None):
        item={'id':f'27_rootvault.{kind}.{index:02}','kind':kind,'i':index,'title':title,'p':roundv(pos),'r':reach,'tip':tip}
        if access:item['access']=roundv(access)
        self.sites.append(item)
        return item
    def as_data(self):
        return dict(pieces=self.pieces,batches=[[k,x,z,d,v] for (k,(x,z),d),v in self.batches.items()],boxes=self.boxes,sites=self.sites,
                    basins=self.basins,stories=self.stories,rooms=self.rooms,lights=self.light,cameras=self.cameras,
                    suspensions=self.suspensions)

    def attach_to_root(self,mesh,key,label,pin,aim,radius,metal,ornament=None):
        """吊索从榫座出发，取主根表面的首交点，铜套咬入树皮。"""
        if ornament is None:ornament=mesh
        v=np.array(unit(diff(aim,pin)))
        a=self.timber[:,0];u=self.timber[:,1]-a;w=self.timber[:,2]-a
        n=np.cross(v,w);u0=pin-a;delta=np.cross(u0,u)
        det=np.einsum('ij,ij->i',u,n)
        with np.errstate(invalid='ignore',divide='ignore'):
            s=np.einsum('ij,ij->i',u0,n)/det
            t=np.einsum('ij,j->i',delta,v)/det
            distance=np.einsum('ij,ij->i',w,delta)/det
            hits=distance[(s>=0)&(t>=0)&(s+t<=1)&(distance>0.)&(distance<dist(pin,aim))]
        assert len(hits),('找不到承重根',label)
        run=float(hits.min())
        direction=tuple(v.tolist())
        surface=mad(pin,direction,run)
        tip=mad(surface,direction,.104)
        start_id=len(mesh.p)
        mesh.tube([pin,tip],radius,metal,BRASS,10)
        self.suspensions.append(dict(label=label,key=key,pin=roundv(pin),surface=roundv(surface),
                                   tip=roundv(tip),first_vertex=start_id,run_m=round(run,6)))
        for base,sg in ((pin,1.),(surface,-1.)):
            ends=[mad(base,direction,sg*t*radius) for t in (-.23,.54,1.49,1.62,2.37)]
            mesh.tube(ends,[radius*r for r in (2.16,2.21,1.7,1.86,1.48)],'996341',BRASS,10)
            for j,r in ((1,2.24),(3,1.86)):
                ornament.hoop(ends[j],r*radius,.19*radius,'f0b968',BRASS,direction,13,5)
        # 斜向绞丝围绕真实受力轴旋转。廊索的细绞股可单独卸下。
        x=unit(cross(direction,Z));y=cross(direction,x)
        count=math.ceil(run*4.5)
        for side in (-1,1):
            curve_pts=[]
            for j in range(count+1):
                angle=j/count*run*3.172
                pos=mad(pin,direction,j/count*run)
                curve_pts.append(mad(pos,add(mul(x,cos(angle)),mul(y,sin(angle))),radius*.961*side))
            ornament.tube(curve_pts,.16*radius,'d69b52',BRASS,5,False)

def skin(g,rows,c,m=STONE,flip=False,weights=None,uvscale=.22):
    """有方向的开口条带，法线来自相邻截面的局部切线。"""
    verts=[];v=0
    for j,row in enumerate(rows):
        if j:v+=dist(row[len(row)//2],rows[j-1][len(row)//2])
        ids=[];u=0
        for k,p in enumerate(row):
            if k:u+=dist(row[k-1],p)
            a=diff(row[min(len(row)-1,k+1)],row[max(0,k-1)])
            b=diff(rows[min(len(rows)-1,j+1)][k],rows[max(0,j-1)][k])
            n=unit(cross(a,b))
            if length(n)<.1:n=Y
            if flip:n=mul(n,-1)
            color=c[k] if isinstance(c,list) else c
            weight=weights[k] if weights else 0
            # 水使用第二纹理通道记录有符号的落差。支流背坡反向，平潭只留交叠微波。
            if m==WATER:weight=max(-1,min(1,-b[1]/max(.001,length(b))*8.))
            ids.append(g.vert(p,n,tint(color,.91+.08*n[1]+.053*math.sin(v*.17+k*.8)),(u*uvscale,v*uvscale),m,weight))
        verts.append(ids)
    g.grid(verts,flip)

GEO=['54676c','586565','45585d','496364','456265','455b5d','486265','3b575d','3f575f','645f56','6c6656','626156','425e5e','3c5d5b','46685c','566959']
TINT=['99997f','94a68c','759a91','89b9a6','739b93','76988e','79a19b','82aba6','749b98','b9ae72','d4ae63','b79667','839e79','7c9980','749680','9b9c69']
# 岩层和拱肩一直覆盖镜头远裁面。轻量档乘 0.66 后仍覆盖 548 米，给机臂和定焦步距留余量。
HULL_RANGE=886

def facet(g,a,b,c,dye):
    # 单个断层面以最长边作纹向，窄角也保留真实面积。
    a,b,c=max(((a,b,c),(b,c,a),(c,a,b)),key=lambda s:dist(s[0],s[1]))
    dx=diff(b,a);dy=diff(c,a);dz=cross(dx,dy)
    assert length(dz)>.000001,(a,b,c)
    g.face([a,b,c],dye,STONE,[(0,0),(length(dx),0),(dot(unit(dx),dy),length(dz)/length(dx))])

def collar(g,cave,road,seed):
    """连接岩坪断层与谷道的整圈截面，两个共点恰落在路缘。"""
    assert len(cave)==len(road)==37
    assert dist(cave[0],road[0])<.00001 and dist(cave[-1],road[-1])<.00001
    # 洞顶下缘和两翼转角错开，石层越过水线后按岩理向内折回。
    rows=[]
    for j in range(5):
        t=j/4.;row=[]
        for k,(a,b) in enumerate(zip(cave,road)):
            edge=min(k,len(road)-1-k)
            if j in (0,4) or edge==0:
                row.append(a if j==0 else b)
                continue
            q=mix(a,b,t)
            ridge=min(.79,dist(a,b)*.063)*sin(pi*t)
            if edge<5:ridge*=.14*edge
            wav=.51*sin(2.14*k+t*6.42+seed)+.37*cos(k*.651-t*4.17)
            row.append(mad(q,Y,ridge*wav))
        rows.append(row)
    for j,(a,b) in enumerate(zip(rows,rows[1:])):
        for k in range(len(a)-1):
            depth=min(k,len(a)-2-k)
            color=between('314747',GEO[seed],.46+.33*sin(depth*.79+j*.45))
            color=tint(color,.92+.14*cos(k*.73+seed)+(.21 if depth in (1,8) else 0))
            if k!=0:facet(g,a[k],a[k+1],b[k],color)
            if k!=len(a)-2:facet(g,a[k+1],b[k+1],b[k],tint(color,.977))

def gate_lining(g,rim,arch,axis,seed):
    """24 至 34 米接应段之外，沿岩沟的消失线把两翼收束到拱脚。"""
    if dot(diff(rim[-1],rim[0]),axis)<0:arch=arch[::-1]
    for side in [0,1]:
        rock=rim[:17] if side==0 else rim[::-1][:17]
        foot,shoulder=(arch[:2] if side==0 else arch[::-1][:2])
        color=between(GEO[seed],'647477',.47)
        for j in range(16):
            to=foot if j<9 else shoulder
            facet(g,rock[j],rock[j+1],to,tint(color,.84+.072*cos(j*1.17)))
        facet(g,rock[9],foot,shoulder,color)
    skin(g,[rim[16:21],arch[1:6]],between(GEO[seed],'59696b',.68),STONE)

def tunnel(d,i,rows):
    a,b,name,_=PATHS[i]; rng=random.Random(8827+i)
    g=Mesh();fall=Mesh();deco=Mesh();arch=Mesh()
    surfaces=[[],[]];water=[[],[]];top=[]
    invert=(i%3==1)
    # 水平零点取路缘，石层由断落的小坎、冲沟、湿岸和仰拱逐级折返
    cross_section=[(0,0),(.035,-.4),(.085,-2.05),(.12,-4.7),(.17,-8.2),(.58,-9.6),(.93,-9.3),(1.03,-6.2),(1.08,-1.45),(1.03,2),(1.20,6.8),(1.41,9.9),(1.31,13.7),(1.35,18.1),(1.08,22.3),(.92,23.8),(.7,25.2)]
    if b in SEAMS:
        gate,seam,out=SEAMS[b]
        axis=Z if b in 'WE' else X
    for j,(p,n) in enumerate(rows):
        t=j/(len(rows)-1);w=length(n);axis_normal=unit(n)
        to_end=dist(p,rows[-1][0]);seam_fade=smooth((to_end-26)/64) if b in SEAMS else 1
        if b in SEAMS and to_end<=24.1:break
        openside=1-smooth(min(dist(p,rows[0][0]),to_end if b in PADS else 1000)/56)
        base=(1.03+.26*sin(i+j*.107)+.13*cos(j*.31))*(1+openside*.63)
        height=(1+.24*sin(j*.18+i)+.16*cos(j*.28))*(1+openside*1.12)
        roof=[]
        for k,sg in enumerate((-1,1)):
            wide=(11+4.3*sin(i*1.81+j*.16+k*2.3)+4.6*math.sin(j*.09)**2)
            if invert==bool(k):wide*=1.38
            wide*=base
            rim=[]
            for u,(x,y) in enumerate(cross_section):
                ledge=(x*wide+min(2,x*2)*(.48*sin(j*2.21+u*.66+i)+.35*cos(j*.413+u*.9)))*seam_fade
                drop=(y*(height if y>0 else 1.)+.43*sin(j*.6+u*.94)*min(1,x*6))*seam_fade
                drop+=max(0,min(y*.37,7))*(1-seam_fade)
                if u==0:drop=0
                q=add(mad(p,axis_normal,sg*(w+ledge)),(0,drop,0))
                rim.append(q)
            surfaces[k].append(rim)
            level=-3.54 if a=='A' and j<len(rows)//2 else -3.24
            head=(-3.52-.21*sin(j*.1+i))*(1.-openside)+level*openside
            water[k].append([add(mad(p,axis_normal,sg*(w+x*wide*seam_fade)),(0,head,0)) for x in (.058,.16,.6,1.13)])
            roof.append(rim[-1])
            if seam_fade<.9 or openside>.95 or j<2 or j>=len(rows)-2:continue
            # 交替的钙华柱、菌伞、草丛和引路铃灯
            if rng.random()<.56:
                loc=add(mad(p,axis_normal,sg*(w+.24*wide)),(0,-6,0))
                d.stamp('tooth_'+str(rng.randrange(3)),loc,rng.random()*tau,rng.uniform(.42,1.33),False)
            if (j+k*3)%7==i%7:
                d.stamp('guide',mad(p,axis_normal,sg*(w-.38)),atan2(n[0],n[2]),rng.uniform(.84,1.18),False)
            for s in range(rng.randrange(1,4)):
                tangent=left(axis_normal)
                loc=mad(mad(p,axis_normal,sg*(w-rng.uniform(.22,.74))),tangent,rng.uniform(-1.5,1.5))
                loc=mad(loc,Y,-.09)
                d.stamp('bank_'+str((i+(j//9)+k+s)%6),loc,rng.random()*tau,rng.uniform(.52,1.36))
            if j%13==(i+k)%13:
                basept=add(mad(p,axis_normal,sg*(w+wide*.78)),(0,12*height,0))
                lip=add(mad(p,axis_normal,sg*(w+wide*.29)),(0,-5,0))
                branch=[mad(basept,Y,12),mad(basept,left(axis_normal),3.5),add(mad(lip,Y,12),mul(left(axis_normal),-2)),mad(lip,Y,3),lip]
                deco.branch(branch,[2.1,1.6,1.35,.84,.31],'544c40',BARK,9,4,rough=.27,seed=i+j)
                for t0 in (-1,1):
                    tip=mad(lip,left(axis_normal),t0*6)
                    deco.branch([branch[-3],add(mix(tip,branch[-3],.5),(0,1,0)),tip],[.69,.4,.1],'756548',BARK,7,4,rough=.17)
        y=7+seam_fade*(25.2*height-7)
        top.append([roof[0],add(mad(p,axis_normal,-.72*w),(0,y+2.1+.37*cos(j),0)),add(p,(0,y+3.6+.44*sin(j),0)),add(mad(p,axis_normal,.62*w),(0,y+2.7+.39*sin(j*.2),0)),roof[1]])
    for k,sg in enumerate((-1,1)):
        colors=[tint(GEO[i],v) for v in (1.45,1.16,1.06,.68,.53,.51,.51,.62,.85,1.05,.84,.99,.94,.87,.72,.72,.77)]
        colors[2]=TINT[i];colors[8]=between(TINT[i],GEO[i],.51)
        skin(g,surfaces[k],colors,STONE,sg>0)
        skin(fall,water[k],['72bba9','467d7b','2c625f','294e51'],WATER,sg<0,uvscale=1)
    skin(g,top,tint(GEO[i],.68),STONE,True)
    def cross_end(j):
        return surfaces[0][j][:-1]+top[j]+surfaces[1][j][-2::-1]
    d.valley_ends[a].append((i,cross_end(0)))
    if b in PADS:d.valley_ends[b].append((i,cross_end(-1)))
    if b in SEAMS:
        # 最后 16 米完全按共用剖面。记录的端点直接用于几何强校验
        caps=[]
        for r in (0,5,10,16,24):
            row=[add(mad(mad(seam,out,-r),axis,s),(0,h,0)) for s,h in PROFILE]
            caps.append(row)
        skin(arch,caps,['56676b','647477','61777b','728183','61777b','647477','56676b'],SLATE,b in 'WN')
        gate_lining(g,cross_end(-1),caps[-1],axis,i)
        d.put(arch,'arch_'+b,seam,HULL_RANGE,'slate',False,True)
        # 拱圈退到 19 米，绝不挤占净空
        for r in (19.2,23.28):
            center=mad(seam,out,-r)
            ring=[add(mad(center,axis,s),(0,h+.11,0)) for s,h in PROFILE]
            deco.tube(ring,.19,'807967',BRASS,8)
            for side in (-1,1):
                d.stamp('guide',mad(center,axis,5.48*side),0,1.19,False)
    mid=rows[len(rows)//2][0]
    d.put(g,f'valley_{i:02}',mid,HULL_RANGE)
    d.put(fall,f'runoff_{i:02}',mid,385,'water')
    d.put(deco,f'ravine_{i:02}',mid,368)

def basin(d,key,sides):
    p,R,name=PADS[key];home=key=='A'
    id0=list(PADS).index(key)
    rng=random.Random(727+id0)
    g=Mesh();pool=Mesh();grotto=Mesh()
    edges={};rims=[]
    def coord(q):return tuple(round(v,4) for v in q)
    for num,span in enumerate(sides):
        vertical=[];river=[]
        for j,edge in enumerate(span):
            radial_d=horiz(diff(edge,p));t=j/(len(span)-1)
            pinch=sin(pi*t)**.79
            cut=pinch*(7+1.3*cos(j*.66)+rng.uniform(0,2))
            row=[]
            for i,(x,h) in enumerate([(0,0),(.52,-.47),(.39,-2.23),(1.83,-5.9),(5,-13.3),(19,-16.6),(26,-12),(26,-5),(29,2),(24,7),(26,12),(31,19),(23,27),(27,37),(16,51),(9,59),(-5,67)]):
                l=x+.38*cut+rng.uniform(-1,1)*min(x*.16,1) if i else 0
                if i>8:l+=cut*cos(i*.8+j*.3)*.43
                h*=1.04 if home else .69
                y=h+min(1,abs(h)*.17)*sin(.35*j+.91*i)*2.2*pinch
                row.append(add(mad(edge,radial_d,l),(0,y,0)))
            vertical.append(row)
            river.append([add(mad(edge,radial_d,u),(0,-3.54 if home else -3.24,0)) for u in (0,4,8,17,32)])
            if j<1 or j>=len(span)-1:continue
            if j%3==0:
                loc=add(mad(edge,radial_d,14+cut),(0,-7,0))
                d.stamp('tooth_'+str(j%5%3),loc,rng.random()*tau,rng.uniform(2.3,4.45),False)
            for k in range(3):
                loc=mad(edge,radial_d,-rng.uniform(.6,1.65))
                loc=mad(loc,left(radial_d),rng.uniform(-1.4,1.4))
                d.stamp('bank_'+str((num+k+id0)%6),loc,rng.random()*tau,rng.uniform(.84,1.66))
            if j%4==2 and pinch>.65:
                # 层间越过石床的泉帘，扇形下摆止于同一池面
                from_p=mad(edge,radial_d,23+cut*.18)
                base=mad(edge,radial_d,17.2)
                start=add(from_p,(0,12+rng.random()*17,0))
                lower=add(base,(0,-3.71 if home else -3.42,0))
                line=curve([add(start,mul(radial_d,10)),start,mad(start,radial_d,-4),add(mix(start,lower,.44),mul(radial_d,-1.6)),lower],5)
                water=[]
                for k,q in enumerate(line):
                    u=k/(len(line)-1)
                    water.append([mad(q,left(radial_d),s*(1.44-.46*sin(pi*u)+.2*cos(k))) for s in (-1,-.51,.32,1)])
                skin(pool,water,['b1d7bd','74b9b5','86c6b1','bee3c5'],WATER,uvscale=1)
                for m in range(5):
                    q=mad(lower,left(radial_d),rng.uniform(-1.5,1.5))
                    pool.rug(mad(q,Y,.2+rng.random()*.04),rng.uniform(.6,2.1),rng.uniform(.3,1.6),'bfdfc9',WATER)
            if j%4==0:
                a=add(mad(edge,radial_d,10),(0,46 if home else 32,0))
                b=add(edge,(0,19+12*rng.random(),0))
                for l in range(3):
                    q=mad(b,radial_d,rng.uniform(-2,6))
                    start=add(mad(a,Y,19 if home else 13),mul(left(radial_d),l*1.48))
                    grotto.branch([start,a,mad(b,Y,7+l),q],[.9-l*.22,.55,.21,.025],'534939',BARK,7,4,rough=.15)
        skin(g,vertical,['71837a','727d6c','45554f','233c3f','1b3035','243c42','39595b','536a69','647b71','5d6e5c','415557','475c60','394d4f','3e5354','354747','293b3c','283e40'],STONE,False)
        skin(pool,river,['c4d499','5e9987','45847e','336b68','2e595b'],WATER,True,uvscale=1)
        for row in (vertical[0],vertical[-1]):edges[coord(row[0])]=row
        rims.append([row[-1] for row in vertical])
    # 按路缘坐标配对，连接四向分岔。环顶复用肩石顶点，避免相交处露出背景。
    crowns={}
    for seed,end in d.valley_ends[key]:
        first,last=edges[coord(end[0])],edges[coord(end[-1])]
        arch=[mad(mix(first[-1],last[-1],u),Y,1.44*sin(pi*u)) for u in (.25,.5,.75)]
        collar(g,first+arch+last[::-1],end,seed)
        crowns[coord(first[-1])]=arch
        crowns[coord(last[-1])]=arch[::-1]
    border=[]
    for rim in rims:border.extend(rim+crowns[coord(rim[-1])])
    ring=[];high=83 if home else 59
    for edge in border+[border[0]]:
        v=diff(edge,p);a=atan2(v[2],v[0]);row=[]
        for i,scale in enumerate((.043,.35,.61,.84)):
            h=high-scale*scale*(13 if home else 9)+scale*(3.1*sin(3*a+i)+2.47*cos(7*a-i))
            row.append(add(p,(scale*v[0],h,scale*v[2])))
        ring.append(row+[edge])
    skin(g,ring,['658d81','3d5a59','344b49','324848','304045'],STONE)
    apex=mad(p,Y,high+.849)
    for j in range(1,len(ring)):
        facet(g,apex,ring[j-1][0],ring[j][0],tint('70968c',.84+.13*sin(j*.28)))
    d.put(g,'bowl_'+key,p,HULL_RANGE)
    d.put(pool,'water_'+key,p,382,'water')
    d.put(grotto,'tapers_'+key,p,305,'solid',True)

def skywalk(d,upper):
    frame=Mesh();brass=Mesh()
    sides=[[mad(p,v,sg) for p,v in upper] for sg in (-1,1)]
    for sign,edge in zip((-1,1),sides):
        frame.tube([mad(p,Y,-.22) for p in edge],.31,'56362c',WOOD,9)
        frame.tube([mad(p,Y,.95) for p in edge],.082,'8f432f',WOOD,8)
        frame.tube([mad(p,Y,.41) for p in edge],.05,'ab723a',BRASS,6)
        frame.tube([mad(p,Y,-.57) for p in edge],.093,'ad7142',BRASS,7)
        for j in range(0,len(edge)-1,2):
            p=edge[j];q=edge[min(j+2,len(edge)-1)]
            d.long_block(p,q,1.05,.21,0,'廊栏')
            frame.tube([mad(p,Y,-.34),mad(p,Y,.98)],.088,'64382b',WOOD,7)
            if j%6==0:
                brass.pod(mad(p,Y,1.065),(.133,.19,.133),'d89c4c',BRASS,8,4)
                brass.tube([mad(p,Y,.82),mad(p,Y,.86)],.123,'dba451',BRASS,7)
                if j%12==0:d.instance('reed_light',mad(p,Y,1.09),size=.57,distance=128)
            # 在两侧岩坪落地的斜托架，北径正中留空
            if j in (12,18,24,30,36,60,66,72,78,84):
                foot=(p[0],0.,p[2])
                frame.tube([foot,mad(p,Y,-.2)],.26,'603729',WOOD,11)
                frame.lathe(foot,[(.51,0),(.5,.28),(.43,.37),(.375,.62),(.302,.68)],'6b7772',STONE,9)
                d.block(mad(foot,Y,p[1]*.5),.78,p[1],.78,0,'廊脚')
                for side in (-1,1):
                    r=edge[j+2*side]
                    frame.beam(mad(p,Y,-1.87),mad(r,Y,-.38),.215,.258,'84502e')
    for j,(p,v) in enumerate(upper):
        if j%3==0 and p[1]>.36:
            frame.beam(mad(diff(p,v),Y,-.27),mad(add(p,v),Y,-.27),.33,.44,'633e2f')
        if j<len(upper)-1:
            # 逐块铺板，按坡度上缘贴合，刻出分缝
            nextp,nextv=upper[j+1]
            for f in (.0,.25,.5,.75):
                c=mix(p,nextp,f);n=mix(v,nextv,f)
                brass.tube([mad(diff(c,n),Y,.005),mad(add(c,n),Y,.005)],.007,'533c2d',WOOD,4,False)
    # 两端挑出屋檐，以实物横梁和斜撑托住廊面。承重索走到测得的根皮为止。
    for x in (-11.7,11.7):
        frame.beam((x,8.497,-52.42),(x,8.497,-34.72),.562,.606,'72442d')
        for z in (-51.94,-35.14):
            back=z<-43.
            toward=1 if back else -1
            pin=(x,8.78,z)
            frame.beam((x,8.19,z),(x,7.44,z+3.8*toward),.331,.332,'9a6139')
            frame.beam((x,7.31,z+3.8*toward),(x,8.44,z+3.8*toward),.411,.383,'663e2f')
            for offset in (-.275,.275):
                frame.hoop((x,8.492,z+offset),.416,.054,'b78148',BRASS,Z,8,5)
            if x<0:aim=(-14.8,65.,-39.) if back else (-13.2,23.4,-28.)
            else:aim=(16.,42.,-44.) if back else (14.,28.4,-34.3)
            label='穿柜廊'+('西' if x<0 else '东')+('北' if back else '南')
            d.attach_to_root(frame,'gallery',label,pin,aim,.151,'745231',brass)
    d.put(frame,'gallery',O,335)
    d.put(brass,'gallery_brass',O,137,'solid',True)
