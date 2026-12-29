"""独立解包、顶点核验与 Blender 母件复原。无网络，无系统写入。"""
from pathlib import Path
import hashlib, json, math, zipfile
from collections import Counter
import numpy as np

BASE=Path(__file__).resolve().parent.parent
ROOT=BASE/'project'/'districts'/'glass_deep'/'26_saltchime'
VAULT=ROOT/'26_vault.bin'
MUSIC=ROOT/'26_music.bin'

def archive():
    with zipfile.ZipFile(VAULT) as z:
        assert z.testzip() is None
        meta=json.loads(z.read('26_index.json'))
        geo={name:z.read('g/'+name) for name in meta['surfaces']}
        solids={entry[2:]:z.read(entry) for entry in z.namelist() if entry.startswith('p/')}
    return meta,geo,solids

def arrays(raw,meta):
    start=0
    for kind,n,m in meta[0]:
        data=[]
        for width in (3,3,2,3):
            ar=np.frombuffer(raw,np.dtype('<f4'),n*width,start).reshape((n,width))
            start+=4*n*width
            data.append(ar)
        f=np.frombuffer(raw,np.dtype('<i4'),m,start).reshape((-1,3))
        start+=m*4
        yield kind,*data,f
    assert start==len(raw)

def matrix(angle,scale):
    c,s=math.cos(angle),math.sin(angle)
    return scale*np.asarray([[c,0,-s],[0,1,0],[s,0,c]],dtype='f8')

def placed(v,loc):
    return v @ matrix(loc[4],loc[5])+np.asarray(loc[1:4])

def group_of(name):
    # 家族按同一套原创母件合并，网格分片、器物配色、实例和运行状态一律不重复计原件。
    groups=[
        ('釉陶瓮',('jar',)),('木桶',('pail',)),('果篮与鲜蔬',('basket',)),
        ('瓷盘与腌菜',('dish',)),('听火灶与锅内状态',('hearth','salt_pan','pan_','fire','simmer')),
        ('河滩盐花',('bloom',)),('盐渡与九方晒池',('delta','sluice','leach','highwater','rime','pondlip','leat')),
        ('滴雪泉',('mother_seam',)),('沿路盐灯',('beacon',)),('风化岩片',('spur',)),
        ('三口剖面与封缆',('throat','endline')),('听潮高桥',('stone_span',)),
        ('河岸路网与岔口',('lane_','crossing_')),('盐河穹窿',('river_cellar',)),('悬钟盐拱',('bell_moon',)),
        ('归程石',('landing',)),('卵石道',('mosaic',)),('架空幡绳',('ridge_cords',)),
        ('盐角草',('glasswort',)),('潮轮与支架',('liftwheel','sluice_frame')),('风井吊架',('salt_derrick',)),
        ('暖灶棚',('kiln_raft',)),('系缆盐舟',('salt_scow','mooring'))]
    key=name[3:]
    for label,prefix in groups:
        if key.startswith(prefix): return label
    if key.startswith('house'): return ['听火亭','朝露棚','封雪坊','路口摊','候潮茶寮','问钟楼','舟师簿房'][int(key[5:])]
    if key.startswith('memory'): return '近景旧事'+key[6:]
    raise ValueError('未知母件 '+name)

def audit():
    db,geo,solids=archive()
    lay=db['layout']
    base=np.array(lay['origin'])
    assert (base==[-8192,-228,4096]).all() and db['version']==5
    seen={}
    issues=[]
    lo=np.full((3,),1e7)
    hi=np.full((3,),-1e7)
    positions={}
    physics={}
    surfaces=Counter()
    census=Counter()
    family={}
    tallest=0.
    largest_normal_error=0.
    walk_area=0.
    floor_physics={}
    for name,spec in db['surfaces'].items():
        assert name.startswith('26_')
        x=geo[name]
        digest=hashlib.sha256(x).hexdigest()
        seen[name]=digest
        family.setdefault(group_of(name),[]).append(name)
        vertices=[]
        for kind,v,n,uv,c,f in arrays(x,spec):
            assert np.isfinite(v).all() and np.isfinite(n).all() and np.isfinite(uv).all() and np.isfinite(c).all()
            assert np.min(f)>=0 and np.max(f)<len(v)
            assert np.min(c)>=0 and np.max(c)<1.00001
            surfaces[lay['kinds'][kind]]+=len(f)
            census['vertices']+=len(v)
            census['triangles']+=len(f)
            census['surfaces']+=1
            largest_normal_error=max(largest_normal_error,float(abs(np.linalg.norm(n,axis=1)-1.).max()))
            u=v[f[:,1]]-v[f[:,0]]
            w=v[f[:,2]]-v[f[:,0]]
            bads=int(np.sum(np.linalg.norm(np.cross(u,w),axis=1)<1e-10))
            if bads: issues.append([name,'零面',bads])
            delta_uv=(uv[f[:,1]]-uv[f[:,0]])
            gamma_uv=(uv[f[:,2]]-uv[f[:,0]])
            area_uv=abs(delta_uv[:,0]*gamma_uv[:,1]-delta_uv[:,1]*gamma_uv[:,0])
            census['flat_uv_faces']+=int(np.count_nonzero(area_uv<1e-10))
            vertices.append(v)
        positions[name]=np.concatenate(vertices)
        if name in solids:
            all_triangles=np.frombuffer(solids[name],'<f4').reshape((-1,3,3))
            assert sum(spec[1])==3*len(all_triangles)
            physics[name]=all_triangles.reshape((-1,3))
            floor=all_triangles[:spec[1][0]//3]
            if len(floor):
                norm=np.cross(floor[:,2]-floor[:,0],floor[:,1]-floor[:,0])
                assert (norm[:,1]>0).all(),name
                steep=np.linalg.norm(norm[:,[0,2]],axis=1)/norm[:,1]
                tallest=max(tallest,float(steep.max()))
                floor_physics[name]=float(norm[:,1].sum()*.5)
        assert len(spec[0])>0
    assert set(positions)=={i[0] for i in db['places']}
    for item in db['places']:
        name=item[0]
        for vertices in [positions[name],physics.get(name)]:
            if vertices is None: continue
            m=placed(vertices,item)+base
            a,b=m.min(axis=0),m.max(axis=0)
            lo=np.minimum(lo,a)
            hi=np.maximum(hi,b)
            if min(a[0]+10240,a[1]+680,a[2]-2048,-6144-b[0],-96-b[1],6144-b[2])<-.0002:
                issues.append([name,'越界',a.tolist(),b.tolist()])
        if name in floor_physics: walk_area+=floor_physics[name]*item[5]**2
        if item[8]:
            assert not any(db['surfaces'][name][1]),'可拆饰包含物理面 '+name
    for g in lay['gates']:
        pos=np.asarray(g['p'])+base
        for key,expected in [('D26_27',[-6144,-288,3552]),('D21_26',[-7520,-288,2048]),('D26_31',[-7520,-300,6144])]:
            if g['id']==key: assert (pos==expected).all()
    ear={}
    with zipfile.ZipFile(MUSIC) as z:
        assert z.testzip() is None
        song=json.loads(z.read('26_sound.json'))
        for k,v in song.items():
            b=z.read('26_'+k+'.pcm')
            assert len(b)==v['samples']*2 and v['peak']<.99 and v['rms']>0.
            ear[k]=hashlib.sha256(b).hexdigest()
    assert largest_normal_error<1e-5
    report={'母件数':len(seen),'不同几何负载摘要数':len(set(seen.values())),
        '实际放置条目':len(db['places']),'原创造型组':len(family),'独立声轨':len(set(ear.values())),
        '层内岛坐标最小':lo.tolist(),'层内岛坐标最大':hi.tolist(),
        '几何数据':dict(census),'最大法线长度误差':largest_normal_error,
        '行走三角斜率上界':tallest,'行走面水平投影累加平方米含跨层及共面接边':round(walk_area,4),
        '材质分面':dict(surfaces),'异常':issues,
        '原创造型组明细':family,'唯一模型摘要':seen,'声轨摘要':ear}
    return report

if __name__=='__main__':
    report=audit()
    print(json.dumps(report,ensure_ascii=False,indent=2))
    if report['异常']: raise SystemExit(1)
