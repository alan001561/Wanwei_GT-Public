"""以实际解压的高低档三角面与纵坡通行带相交测试，含净空、灯座与边界。"""
from collections import Counter, defaultdict
from importlib import import_module
import math, zlib
import numpy as np

a = import_module('45_audit')
ART, PROOF = a.ART, a.PROOF
BANKS = ['45_entry','45_street','45_implements','45_feast','45_finish','45_valley']
EPS = 1.e-7

def meta():
    result = {}
    for bank in BANKS:
        for key, info in a.read_json(ART / (bank+'.json')).items():
            assert key not in result, key
            result[key] = dict(info, bank=bank)
    return result

def faces(key, info):
    with (ART / (info['bank']+'.bin')).open('rb') as fh:
        fh.seek(info['at'])
        raw = zlib.decompress(fh.read(info['size']))
    assert len(raw) == info['raw']
    off = 0
    for name, n, ni, _ in info['s']:
        verts = np.frombuffer(raw, '<f4', 3*n, off).reshape(-1, 3)
        norms = np.frombuffer(raw, '<f4', 3*n, off+12*n).reshape(-1, 3)
        idx = np.frombuffer(raw, '<i4', ni, off+48*n).reshape(-1, 3)
        assert np.max(idx) < n and np.min(idx) >= 0, key
        yield name, verts, norms, idx
        off += n*48+ni*4
    assert off == len(raw)

def matrix(angle, size, ceiling):
    # 引擎使用 YXZ 欧拉角，悬岩绕自身 Z 翻转后应用 Y 偏航。
    c, s = math.cos(angle), math.sin(angle)
    sx, sy, sz = size
    if ceiling:
        sx, sy = -sx, -sy
    return np.array([[c*sx,0,-s*sx],[0,sy,0],[s*sz,0,c*sz]])

def envelope(desc, rot, pos):
    low = np.asarray(desc['min'])
    high = np.asarray(desc['max'])
    mid = (low+high)*.5 @ rot + pos
    span = (high-low)*.5 @ np.abs(rot)
    return mid-span,mid+span

def verify_landings(area,table):
    """用实际着色面和物理三角互验接应地坪，冻结坐标独立于布局文件。"""
    expected=[('D44_45',[6144,-312,-7712],0),('D40_45',[7584,-264,-10240],2)]
    assets={r[0]:np.array(r[1]) for r in area['assets']}
    origin=np.array([8192,-228,-8192])
    def signature(tri):
        return tuple(sorted(tuple(float(x) for x in pt) for pt in tri))
    collision=Counter(signature(np.asarray(q[:3])+origin) for q in area['walk'] if q[3]=='gate')
    report=[]
    for k,(gate,center,axis) in enumerate(expected):
        key='45_entry_road_%03d'%k
        name,pts,normals,faces0=next(faces(key,table[key]))
        world=pts+assets[key]+origin
        tri=world[faces0]
        inward=world[:,axis]-center[axis]
        along=world[:,2-axis]-center[2-axis]
        assert name=='slate' and np.all(world[:,1]==center[1]),(gate,'材质或标高')
        assert np.all(normals==[0.,1.,0.]),(gate,'顶点法线')
        assert set(zip(inward,along))=={(a,b) for a in (0,10,16) for b in (-6,6)},(gate,'地坪顶点')
        # Godot 使用顺时针正面。检查面积与三条内部共边抵消后留下的六条边。
        signed=-np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])[:,1]*.5
        assert np.all(signed>0) and signed.sum()==192.,(gate,'地面朝向或面积')
        edge_count=Counter()
        for vertices in tri:
            tag=signature(vertices)
            assert collision[tag]==1,(gate,'物理剖分偏差',tag)
            del collision[tag]
            for a,b in zip(vertices,np.roll(vertices,-1,axis=0)):
                edge_count[signature([a,b])]+=1
        boundary=[]
        for (a,b),n in edge_count.items():
            assert n in (1,2),(gate,'重复边')
            if n==2:continue
            assert (a[axis]==b[axis] and a[axis]-center[axis] in (0,16)) or (
                a[2-axis]==b[2-axis] and abs(a[2-axis]-center[2-axis])==6),(gate,'内部裂缝')
            boundary.append(math.dist(a,b))
        assert len(boundary)==6 and sum(boundary)==56.,(gate,'开口轮廓')
        report.append({'接口':gate,'岛内中心':center,'网格':key,'地坪面积平方米':float(signed.sum()),
                       '实际顶点法线全向上':len(normals),'对应物理三角':len(tri),'地坪周长米':sum(boundary)})
    assert not collision,'多余的地坪碰撞面'
    return report

def shifted_collision(area,table):
    # 将一处物理顶点单独抬高。场景和制件库保持只读，不改源文件中的任何数值。
    copy_walk=list(area['walk'])
    j=next(i for i,tri in enumerate(copy_walk) if tri[3]=='gate' and tri[0][0]<-2000)
    tri=list(copy_walk[j])
    tri[0]=list(tri[0])
    tri[0][1]+=.001
    copy_walk[j]=tri
    try:
        verify_landings(dict(area,walk=copy_walk),table)
    except AssertionError as exc:
        assert 'D44_45' in str(exc) and '物理剖分偏差' in str(exc)
        return {'walk索引':j,'顶点':0,'偏移毫米':1,'定位':str(exc),'原数据复核口数':len(verify_landings(area,table))}
    raise RuntimeError('接应段碰撞顶点偏差未检出')

def clips(triangles, extent):
    """分离轴检验。输入为几何点经过路心、偏航和线性坡度逆变换后的坐标。"""
    if not len(triangles):
        return False
    valid = ((triangles.min(1) <= extent) & (triangles.max(1) >= -extent)).all(1)
    t = triangles[valid]
    if not len(t):
        return False
    e = np.roll(t,-1,axis=1)-t
    axis = np.concatenate([np.cross(e[:,0],e[:,1])[:,None,:]]+
                          [np.cross(e,b) for b in np.eye(3)],axis=1)
    limit = np.abs(axis) @ extent
    proj = t @ axis.transpose(0,2,1)
    return bool(np.any(((proj.min(1)<=limit+1.e-8) & (proj.max(1)>=-limit-1.e-8)).all(1)))

def first_hit(start, end, tris):
    """双面线段与三角面交点。以参数 0 至 1 返回最近遮挡。"""
    ray=end-start
    x=tris[:,0]
    edge1,edge2=tris[:,1]-x,tris[:,2]-x
    p=np.cross(ray,edge2)
    det=np.einsum('ij,ij->i',edge1,p)
    use=abs(det)>1.e-11
    if not use.any():
        return math.inf
    inv=1./det[use]
    t=start-x[use]
    q=np.cross(t,edge1[use])
    u=np.einsum('ij,ij->i',t,p[use])*inv
    v=(q@ray)*inv
    z=np.einsum('ij,ij->i',edge2[use],q)*inv
    valid=(u>=0)&(v>=0)&(u+v<=1)&(z>=.00001)&(z<=1.00001)
    return float(z[valid].min()) if valid.any() else math.inf

def sightlines(area,table):
    # 目标落在挑楼实际屋脊轮廓内。沿视线查最先相交的实物器件，不凭地标点判断可见。
    objects=[]
    roof=[]
    for i,(name,p,yaw,scale,r,near,role) in enumerate(area['props']):
        rot=matrix(yaw,scale,role=='ceiling')
        pos=np.array(p)
        if name=='45_tower':
            roof.append((i,pos,rot))
        objects.append((name,pos,rot,near,r))
    for name,p,r,*_ in area['assets']:
        objects.append((name,np.array(p),np.eye(3),-1,r))
    scans=[]
    for label,base in [('Spawn',(0,0,0)),('Return',(0,0,8)),('西洄渡',area['points']['W']),
                       ('东洄渡',area['points']['T']),('叠笼灶',area['points']['B'])]:
        eye=np.array(base)+[0,1.513,0]
        for low in (False, True):
            targets=sorted(roof,key=lambda q:np.linalg.norm(q[1]-eye))[:3]
            beams=[]
            for index,center,rot in targets:
                goal=center+np.array([0.,13.7,0.])@rot
                beams.append([index,goal,math.inf,'',-1])
            ends=np.array([b[1] for b in beams])
            dd=ends-eye
            inv=np.divide(1.,dd,out=np.full_like(dd,1.e18),where=np.abs(dd)>1.e-15)
            for i,(name,pos,rot,near,reach) in enumerate(objects):
                delta=np.linalg.norm(pos-eye)
                if name=='45_strata':
                    delta=math.hypot(pos[0]-eye[0],pos[2]-eye[2])
                if delta>reach: continue
                if near<0:
                    key=name
                else:
                    tier=int(low or delta>(55 if name=='45_tower' else near))
                    if name in ('45_lamp','45_table') and delta>(58 if low else 91):tier=2
                    key=name+'_'+str(tier)
                l,h=envelope(table[key],rot,pos)
                if np.any(h<np.minimum(eye,ends.min(0))) or np.any(l>np.maximum(eye,ends.max(0))):continue
                first=(l-eye)*inv
                last=(h-eye)*inv
                close=np.maximum(np.minimum(first,last).max(1),0.)
                far=np.minimum(np.maximum(first,last).min(1),1.)
                hits=np.where(close<=far)[0]
                if not len(hits):continue
                for mat,verts,_,indices in faces(key,table[key]):
                    tri=(verts@rot+pos)[indices]
                    for j in hits:
                        beam=beams[j]
                        z=first_hit(eye,beam[1],tri)
                        if z<beam[2]:
                            beam[2:]=[z,key,i]
            names=[b[3] for b in beams]
            visible=sum(int(k.startswith('45_tower_')) for k in names)
            print('回望',label,int(low),'挑楼首命中',visible,'/',len(beams),names)
            scans.append({'视点':label,'离地米':1.513,'低档':low,'候选楼':len(beams),
                '先遇挑楼':visible,'前景首命中':names,'视点谷内坐标':eye.tolist(),
                '目标与首命中距离米':[[b[1].tolist(),round(float(b[2]*np.linalg.norm(b[1]-eye)),4)
                    if math.isfinite(b[2]) else None] for b in beams]})
    return scans

class Corridor:
    def __init__(self, area):
        self.ground = np.array([item[:3] for item in area['walk']])
        self.xz = self.ground[:,:,[0,2]]
        self.lo, self.hi = self.xz.min(1),self.xz.max(1)
        self.inv = np.linalg.inv(self.xz[:,1:]-self.xz[:,:1])
        self.sections = []
        self.nearby = defaultdict(list)
        widths = Counter()
        for name, u, v, points, kind in area['edges']:
            for j, (p,q) in enumerate(zip(points,points[1:])):
                start, end = np.asarray(p), np.asarray(q)
                delta = end-start
                length = math.hypot(delta[0],delta[2])
                dx,dz,grade = delta[0]/length,delta[2]/length,delta[1]/length
                basis = np.array([[dx,-dx*grade,dz],[0,1,0],[dz,-dz*grade,-dx]])
                w = 5.99 if kind=='gate' else (.32 if kind=='court' else 1.50)
                # 中心线与斜路两段三角面可有厘米级分差。起测高度避开压边、饰缝和脚面。
                low, high = (.022,6.99) if kind=='gate' else (.116,2.22)
                c = .5*(start+end)+[0,.5*(low+high),0]
                size = np.array([length*.5,(high-low)*.5,w])
                lo = np.minimum(start,end)+[-w,low,-w]
                hi = np.maximum(start,end)+[w,high,w]
                n = len(self.sections)
                for tile in self.cells(lo,hi):
                    self.nearby[tile].append(n)
                self.sections.append((lo,hi,c,basis,size,name,j,kind))
                widths[kind] += 1
        self.widths = dict(widths)

    @staticmethod
    def cells(lo,hi):
        for x in range(math.floor(lo[0]/24.), math.floor(hi[0]/24.)+1):
            for z in range(math.floor(lo[2]/24.), math.floor(hi[2]/24.)+1):
                yield x,z

    def floors(self,p):
        xz=np.array([p[0],p[2]])
        ix=np.where(((xz>=self.lo-.0002)&(xz<=self.hi+.0002)).all(1))[0]
        if not len(ix):
            return np.array([])
        weights=((xz-self.xz[ix,0])[:,None,:]@self.inv[ix])[:,0]
        w=np.column_stack((1-weights.sum(1),weights))
        ok=w.min(1)>=-.00003
        return (w[ok]*self.ground[ix[ok],:,1]).sum(1)

    def candidates(self,lo,hi):
        if hi[1]<-84 or lo[1]>38:
            return []
        numbers=set()
        for cell in self.cells(lo,hi):
            numbers.update(self.nearby.get(cell,[]))
        return [self.sections[i] for i in sorted(numbers)
                if (self.sections[i][0]<=hi).all() and (self.sections[i][1]>=lo).all()]

def survey():
    area = a.read_json(ART/'45_district.json')
    t = meta()
    route = Corridor(area)
    points = np.array(area['origin'])
    examples = []
    bounds = []
    bases = []
    wheel_report = []
    contacts = defaultdict(list)
    incidents = defaultdict(list)
    outside = []
    tests = 0
    cache = {}
    def inspect(key, pos, yaw, size, role, i):
        nonlocal tests
        rot = matrix(yaw,size,role=='ceiling')
        pos = np.array(pos)
        lo,hi = envelope(t[key],rot,pos)
        bounds.extend([lo,hi])
        if np.any(lo < [-2048-EPS,-452-EPS,-2048-EPS]) or np.any(hi>=[2048,132,2048]):
            outside.append([key,i,lo.tolist(),hi.tolist()])
        base = key[:-2]
        if base=='45_valley_pier' or (base=='45_strata' and role!='ceiling'):
            bases.append(hi[1]-lo[1])
            assert lo[1]<-200., (key,i,lo)
        if base.startswith(('45_hall','45_board','45_hearth','45_plate','45_story','45_table',
                            '45_waylamp','45_trellis','45_stool','45_urn')):
            heights = route.floors(pos)
            error = min([abs(y-lo[1]) for y in heights],default=999.)
            contacts[base].append(error)
            if error>.0022:
                examples.append([key,i,round(float(error),5),pos.tolist()])
        near = route.candidates(lo,hi)
        if not near:
            return
        if key in cache:
            groups=cache[key]
        else:
            groups=list(faces(key,t[key]))
            if role!='slice':
                cache[key]=groups
        for name, verts, normals, idx in groups:
            p = verts @ rot + pos
            tri = p[idx]
            tmin, tmax = tri.min(1), tri.max(1)
            for box0,box1,c,basis,ext,label,segment,kind in near:
                tests+=1
                small = ((tmin<=box1)&(tmax>=box0)).all(1)
                if small.any() and clips((tri[small]-c)@basis,ext):
                    incidents[key].append([i,role,label,segment,name])
    for i,(name,p,angle,scale,_,_,role) in enumerate(area['props']):
        for tier in ([0,1,2] if name+'_2' in t else [0,1]):
            if tier==2:
                assert t[name+'_0']['sockets']==t[name+'_2']['sockets'], name
            inspect(name+'_'+str(tier),p,angle,scale,role,i)
    for i,(key,p,*_) in enumerate(area['assets']):
        inspect(key,p,0,[1,1,1],'slice',i)
    for i,p in enumerate(area['wheels']):
        inspect('45_waterwheel',p,0,[1,1,1],'wheel',i)
        pair=next((x,y) for x,y in zip(area['channels'][0][1],area['channels'][0][1][1:])
                  if x[0][0] <= p[0] <= y[0][0])
        p0,p1=np.mean(pair[0],axis=0),np.mean(pair[1],axis=0)
        on=p0+(p1-p0)*((p[0]-p0[0])/(p1[0]-p0[0]))
        depth=float(on[1]-p[1]-t['45_waterwheel']['min'][1])
        diff=abs(float(p[2]-on[2]))
        assert diff<.002 and .5<depth<1.3,(i,diff,depth)
        wheel_report.append({'轮轴':p,'水面米':float(on[1]),'横向中线差米':diff,'下缘吃水米':depth})
    for g in area['gates']:
        # 端屏闭合时有意阻挡，按开屏后的净空做路面测试，独立校验端屏边界。
        rot=matrix(math.pi/2 if g['id']=='D44_45' else 0.,[1,1,1],False)
        bounds.extend(envelope(t['45_screen_1'],rot,g['terminal']))
    low,high = np.min(bounds,axis=0)+points, np.max(bounds,axis=0)+points
    output = {
        '范围':'图边各直段。街外宽3米高0.116至2.22米，院内路心宽0.64米。开屏后接应段宽11.98米高0.022至6.99米。桌上餐品与动态特效另测。',
        '算法':'解压实体高低档，偏航和倒挂变换后，逆坡度分离轴相交。灯座等取网格最低点对原点处实际三角地坪。',
        '实例变换含多档':len(bounds)//2,'分段':len(route.sections),'按类型':route.widths,'面组与路段配对':tests,
        '岛内包围米':[low.tolist(),high.tolist()],'边界异常':outside,'伸入岩床的支墩和岩柱_含双档':len(bases),
        '接应地坪':verify_landings(area,t),'碰撞反例':shifted_collision(area,t),'水轮':wheel_report,
        '入路实体':dict(incidents),'错位脚点':examples,'测量点数':sum(map(len,contacts.values())),
        '最大落差米':max(map(max,contacts.values())),
        '各类脚点':{k:[len(v),max(v)] for k,v in sorted(contacts.items())}}
    print('实际网格',len(bounds)//2,'路段',len(route.sections),'面组配对',tests,'包围',low,high,'异常',len(outside),outside[:3])
    for k, v in list(incidents.items())[:15]:
        print('入路',k,len(v),v[:4])
    print('地面点',output['测量点数'],'异常',len(examples),examples[:4],'最大差',output['最大落差米'])
    assert not incidents and not outside and not examples, '有网格进入通行带、越界或脚点悬空'
    samples=sightlines(area,t)
    output['挑楼视线_候选静态双面三角_不计光雾']=samples
    assert all(q['先遇挑楼']>=1 for q in samples), '有回望位置被挡'
    a.save_json(PROOF/'45_clearance.json',output)
    return output

if __name__=='__main__':
    survey()
