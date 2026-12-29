"""读取作者母件原始数组，复核变换、贴地、层叠投影、网格和素材去重。无需渲染。"""
from rv27_mesh import *
from collections import Counter, defaultdict
from itertools import product
import csv,hashlib

def read_json(path):return json.loads(path.read_text(encoding='utf-8-sig'))
geo=read_json(MODULE/'data/27_terrain.json')
flora=read_json(MODULE/'data/27_flora.json')
report=ROOT/'proof'
licenses=ROOT/'licenses'
engine_file=Path(os.environ.get("ROOTVAULT_STOCKTAKE_27",PROJECT/'.27_test/27_stocktake.json'))
engine=read_json(engine_file if engine_file.exists() else report/'27_stocktake.json')
assert engine['failures']==0
motion_file=engine_file.with_name('27_effects.json')
motion=read_json(motion_file if motion_file.exists() else report/'27_effects.json')
assert motion['failures']==0
assets={m['key']:m for m in geo['assets']}
for plant in flora:
    for item in plant['meshes']:assets[item['key']]=item

def read_mesh(key):
    with (TEMP/('27_'+key+'.rvmesh')).open('rb') as f:
        sig,N,I=struct.unpack('<4sII',f.read(12));assert sig==b'RV27'
        p,n,c,uv,kind=[np.fromfile(f,dtype='<f4',count=N*d).reshape(-1,d) for d in (3,3,4,2,2)]
        a=np.fromfile(f,dtype='<i4',count=I).reshape(-1,3)[:,::-1]
        assert f.read(1)==b''
    return p,n,c,uv,kind,a

def mesh_check():
    summary=Counter();records=[]
    for key,data in assets.items():
        p,n,c,uv,kind,a=read_mesh(key)
        assert len(a)==data['f'] and len(p)==data['v'] and a.min()>=0 and a.max()<len(p),key
        assert all(np.isfinite(v).all() for v in (p,n,c,uv,kind)),key
        lengths=np.linalg.norm(n,axis=1);assert np.max(abs(1-lengths))<.00021,key
        b=p[a];e=np.cross(b[:,1]-b[:,0],b[:,2]-b[:,0]);sz=np.linalg.norm(e,axis=1)
        normal=n[a].mean(axis=1);cosine=np.einsum('ij,ij->i',normal,e)/np.maximum(sz,1e-12)
        d=int((sz<1e-11).sum());wrong=int((cosine<-.00001).sum())
        t=uv[a];d1=t[:,1]-t[:,0];d2=t[:,2]-t[:,0]
        broken=int((abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])<1e-11).sum())
        summary.update(vertices=len(p),faces=len(a),bad_area=d,wrong=wrong,uv=broken,meshes=1)
        records.append([key,len(p),len(a),d,wrong,broken,round(float(np.max(abs(1-lengths))),7)])
    with (report/'27_meshes.csv').open('w',encoding='utf-8-sig',newline='') as f:
        csv.writer(f).writerows([['名称','顶点','三角面','零面积','法线反向','退化UV','法线模长最大误差']]+records)
    assert summary['bad_area']==summary['wrong']==summary['uv']==0,summary
    return summary

def xy_measure():
    # 0.5 米中心采样，按 XZ 唯一格子求并集。按三角面索引局部边框，避免铺满全地图。
    p,n,_,_,_,f=read_mesh('walkable');pt=p[f].astype(np.float64)
    norm=np.cross(pt[:,1]-pt[:,0],pt[:,2]-pt[:,0])
    assert np.all(norm[:,1]>0.)
    physical=float(np.linalg.norm(norm,axis=1).sum()*.5)
    horizontal=float(norm[:,1].sum()*.5)
    sampled=[]
    for tri in pt:
        xx,zz=[np.arange(math.ceil(tri[:,k].min()*2-.5),math.floor(tri[:,k].max()*2-.5)+1) for k in (0,2)]
        if len(xx)==0 or len(zz)==0:continue
        x=xx[:,None]*.5+.25-tri[0,0];z=zz[None,:]*.5+.25-tri[0,2]
        u=tri[1]-tri[0];v=tri[2]-tri[0];det=u[0]*v[2]-u[2]*v[0]
        a=(x*v[2]-z*v[0])/det;b=(z*u[0]-x*u[2])/det
        ind,idz=np.where((a>=-1e-9)&(b>=-1e-9)&(a+b<=1.+1e-9))
        sampled.append(((xx[ind]+4096)*8192+(zz[idz]+4096)).astype(np.int32))
    cells=np.unique(np.concatenate(sampled))
    mapped=np.unique((cells//8192//512)*16+(cells%8192//512))
    return {'triangles_3d_m2_including_both_levels':round(physical,3),'projected_sum_m2_including_both_levels':round(horizontal,3),
      'sample_pitch_m':.5,'projected_union_m2_before_obstacles':len(cells)*.25,'sampled_cells_with_walkmesh':len(mapped),
      'max_grade_degrees':round(float(np.max(np.arccos(norm[:,1]/np.linalg.norm(norm,axis=1)))*180/pi),4)}

def height(q,planes):
    a=planes[:,0];u=planes[:,1]-a;v=planes[:,2]-a
    x=q[0]-a[:,0];z=q[2]-a[:,2];det=u[:,0]*v[:,2]-u[:,2]*v[:,0]
    with np.errstate(divide='ignore',invalid='ignore'):
        s=(x*v[:,2]-z*v[:,0])/det;t=(z*u[:,0]-x*u[:,2])/det
    ks=np.where((s>=-1e-5)&(t>=-1e-5)&(s+t<=1.00001)&(abs(det)>1e-11))[0]
    hits=a[ks,1]+s[ks]*u[ks,1]+t[ks]*v[ks,1]
    assert hits.size>0,('无落脚',q)
    return float(hits[np.argmin(abs(hits-q[1]))])

def shell_edges():
    # 只量岩腔、拱、地坪的结构面。可独立行走的木廊不属于围护面。
    exterior=[];parts=0;triangles=0;interior_pairs=0
    deck=next(path for path in geo['paths'] if path['a']=='UW')
    for key,o,rot,size,*_ in geo['pieces']:
        if not (key=='walkable' or key.startswith(('valley_','bowl_','arch_'))):continue
        assert rot==0 and size==1,key
        p,_,_,_,kind,f=read_mesh(key)
        if key=='walkable':
            layer=kind[f[:,0],0]==WOOD
            assert int(layer.sum())==2*(len(deck['line'])-1)
            f=f[~layer]
        p=p+np.asarray(o,dtype='<f4')
        parts+=1;triangles+=len(f)
        edges=np.sort(np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),axis=1)
        unique,n=np.unique(edges,axis=0,return_counts=True)
        assert n.max()<=2,key
        interior_pairs+=int((n==2).sum())
        exterior.extend((key,*p[pair]) for pair in unique[n==1])
    addresses=defaultdict(list);index={};points=[];max_error=0.;edges=defaultdict(list)
    adjacent=list(product((-1,0,1),repeat=3))
    def weld(p):
        nonlocal max_error
        v=tuple(p.tolist())
        if v in index:return index[v]
        x,y,z=np.floor(p.astype('d')*2500.).astype('i').tolist()
        for i,j,k in adjacent:
            for group in addresses.get((x+i,y+j,z+k),()):
                error=math.dist(v,points[group])
                if error<=.00031:
                    max_error=max(max_error,error);index[v]=group
                    return group
        group=len(points);index[v]=group;points.append(v);addresses[x,y,z].append(group)
        return group
    for key,a,b in exterior:
        i,j=weld(a),weld(b)
        assert i!=j,key
        edges[min(i,j),max(i,j)].append(key)
    assert max(map(len,edges.values()))==2
    def ends(a,b):return tuple(sorted([tuple(roundv(a,4)),tuple(roundv(b,4))]))
    actual={ends(points[i],points[j]) for (i,j),keys in edges.items() if len(keys)==1}
    expected=set()
    for side,gate in geo['seams'].items():
        axis=Z if side in ('W','E') else X
        for section in (gate['profile'],[(s,0.) for s in (-6,-3,0,3,6)]):
            q=[mad(mad(gate['p'],axis,s),Y,h) for s,h in section]
            expected.update(ends(a,b) for a,b in zip(q,q[1:]))
    assert actual==expected and len(actual)==40,(actual-expected,expected-actual)
    pairs=sum(len(keys)==2 for keys in edges.values())
    assert triangles*3==2*(interior_pairs+pairs)+len(actual)
    return dict(parts=parts,triangles_excluding_gallery=triangles,internal_pairs=interior_pairs,
            paired_cut_edges=pairs,maximum_weld_m=round(max_error,9),allowed_gate_edges=len(expected),unexpected_edges=0)

def hanging_hardware():
    # 从实际索股的两圈顶点重取轴心。用三角面平面交点与三条半空间测试，独立比对建模时的结果。
    models={}
    for key,o,rot,size,*_ in geo['pieces']:
        if key not in ('heartwood','gallery','wheel','house_03_frame','house_03_tiles','house_03_windows'):continue
        p,_,_,_,_,f=read_mesh(key)
        assert rot==0. and size==1
        models[key]=(p.astype('d')+o,f)
    def triangles(key):
        p,f=models[key]
        return p[f]
    trunk=triangles('heartwood')
    house=np.vstack([triangles(k) for k in models if k.startswith('house_03_')])
    def crossings(p,v,faces,max_dist):
        a,b,c=faces[:,0],faces[:,1],faces[:,2]
        n=np.cross(b-a,c-a)
        with np.errstate(divide='ignore',invalid='ignore'):
            t=np.einsum('ij,ij->i',a-p,n)/np.einsum('ij,j->i',n,v)
        hit=np.where((t>=0)&(t<=max_dist))[0]
        q=p+t[hit,None]*v
        inside=np.ones(len(hit),dtype=bool)
        for u,w in ((a,b),(b,c),(c,a)):
            inside&=np.einsum('ij,ij->i',n[hit],np.cross(w[hit]-u[hit],q-u[hit]))>=-1e-12
        return np.sort(t[hit[inside]])
    supports=[];seat_error=[];core_error=[];surface_error=[]
    for item in geo['suspensions']:
        key=item['key'];first=item['first_vertex'];p,f=models[key]
        pin=p[first:first+10].mean(0)
        tip=p[first+11:first+21].mean(0)
        v=tip-pin;run=np.linalg.norm(v);v/=run
        core_error.extend([dist(pin,item['pin']),dist(tip,item['tip'])])
        hits=crossings(pin,v,trunk,run)
        assert len(hits),('吊索未到根面',item)
        surface_error.append(dist(pin+hits[0]*v,item['surface']))
        assert abs(run-hits[0]-.104)<.0001,item
        # 工作台、柜顶和轮圈先于索股生成，不把索套自身当成支承面。
        local=p[f[f.max(axis=1)<first]]
        seat=crossings(pin+.48*np.array(Y),-np.array(Y),local,.95)
        assert len(seat),('索脚无梁',item)
        err=min(abs(seat-.48))
        assert err<(.4 if '药轮' in item['label'] else .024),(item,err)
        seat_error.append(err)
        # 沿轴和八条周向母线检查悬阁立柱、屋瓦及窗面。
        x=np.array(unit(cross(v,Z)));y=np.cross(v,x)
        for j in range(9):
            delta=(x*cos(j*pi/4)+y*sin(j*pi/4))*(.19 if j<8 else 0.)
            assert not len(crossings(pin+delta,v,house,run)),('吊索穿入屋面或门窗',item,j)
        supports.append([item['label'],round(float(hits[0]),6),round(float(err),6)])
    assert len(supports)==10 and max(core_error+surface_error)<.0001
    return dict(tethers=len(supports),root_error_m=round(max(surface_error),7),axis_error_m=round(max(core_error),7),
                checked_against_roof_and_window=9*len(supports),intersections=0,
                columns=['name','to_root_m','distance_to_support_face_m'],rows=supports)

def world_check():
    lo=np.array([np.inf]*3);hi=-lo; count=0
    mat={}
    def points(key):
        if key not in mat:mat[key]=read_mesh(key)[0]
        return mat[key]
    def add_bounds(a,b):
        nonlocal lo,hi,count
        lo=np.minimum(lo,a);hi=np.maximum(hi,b);count+=1
    for key,o,angle,size,*_ in geo['pieces']:
        v=points(key).astype(np.float64)
        R=np.array([[cos(angle),0,-sin(angle)],[0,1,0],[sin(angle),0,cos(angle)]])
        if key.startswith('herb_') and key.endswith('_3'):
            v=np.stack((-v[:,1],v[:,0]-v[:,0].min(),v[:,2]),axis=1)
        q=v@R*size+o
        add_bounds(q.min(0),q.max(0))
    ground=read_mesh('walkable');terrain=ground[0][ground[-1]].astype(np.float64)
    guide_errors=[]
    for key,ix,iz,detail,members in geo['batches']:
        v=points(key)
        for x,y,z,angle,size in members:
            assert (math.floor((x+2048)/256),math.floor((z+2048)/256))==(ix,iz)
            # 围绕 Y 旋转的保守外接柱；临边再检查实际顶点
            radial_m=np.linalg.norm(v[:,[0,2]],axis=1).max()*size
            lower=np.array([x-radial_m,y+v[:,1].min()*size,z-radial_m]);upper=np.array([x+radial_m,y+v[:,1].max()*size,z+radial_m])
            if max(abs(lower[0]),abs(upper[0]),abs(lower[2]),abs(upper[2]))>2047:
                rot=np.array([[cos(angle),0,-sin(angle)],[0,1,0],[sin(angle),0,cos(angle)]])
                q=v@rot*size+[x,y,z];lower=q.min(0);upper=q.max(0)
            add_bounds(lower,upper)
            if key=='guide':guide_errors.append(abs(height((x,y,z),terrain)-y))
    assert np.all(lo>=[-2048.00001,-452,-2048.00001]) and np.all(hi<=[2048.00001,131.999,2048.00001]),(lo,hi)
    assert max(guide_errors)<.0001,max(guide_errors)
    assert np.max(abs(ground[0][:,0]))==np.max(abs(ground[0][:,2]))==2048
    soil=[]
    for k in range(3):
        m=read_mesh('soil_'+str(k));soil.append(height((0,.37,0),m[0][m[-1]]))
    assert all(abs(y-.37)<.0001 for y in soil)
    roots=[(key,float(points(key)[:,1].min())) for key in assets if key.startswith('herb_')]
    assert len(roots)==60 and max(abs(y) for key,y in roots)<.00001
    return {'rotated_or_conservative_bounds':count,'min_island':roundv(lo+[-4096,-228,4096]),'max_island':roundv(hi+[-4096,-228,4096]),
            'road_lamps':len(guide_errors),'lamp_max_y_error_m':round(max(guide_errors),7),'soil_center_m':soil,'herbs_with_root_at_zero':len(roots)}

def contacts():
    # 对照每个形态的真实顶点、半荫和深荫的最低布边。加入最大生长期缩放和风摆竖向振幅。
    tables={k:read_mesh(k) for k in assets if k.startswith(('herb_','shade_','working_','urn_','runoff_','spring_','bed_frame'))}
    highest=[]
    for plant in flora:
        for j,item in enumerate(plant['meshes']):
            p,_,_,_,attribute,_=tables[item['key']]
            scale=(.82+.32*.96,.83+.68*.49,1.,1.,1.)[j]
            values=.37+scale*(p[:,1]+.017*attribute[:,1]**2)
            highest.append((float(values.max()),plant['name'],j))
    tip,name,stage=max(highest)
    shade_low=min(float((tables['shade_'+str(j)][0][:,1]-.017*tables['shade_'+str(j)][4][:,1]**2).min()) for j in range(3))
    assert shade_low-tip>.05,('遮阴布接触叶尖',name,stage,shade_low,tip)
    # 贴地以摆件自身支脚和工作台面计算；吊灯、入土桩和格栅不作为落地桌。
    seated=[]
    for key,origin,turn,s,*_ in geo['pieces']:
        if key not in ('working_table','working_cabinet','bed_frame','urn_0','urn_1','urn_2'):continue
        vertices=tables[key][0]
        if key=='working_table':
            seated.append((key,abs(vertices[:,1].min()*s+origin[1])))
            assert abs(vertices[:,1].max()-.91)<.001
            feet=vertices[abs(vertices[:,1])<.00001][:,(0,2)]
            assert len(np.unique(np.sign(feet),axis=0))==4
        if key=='bed_frame':seated.append((key,abs(vertices[:,1].min()*s+origin[1])))
        if key.startswith('urn_') and abs(origin[0])<31 and abs(origin[2])<52:
            support=0 if abs(origin[1])<.01 else .91 if origin[1]<1 else 2.13*1.01+(8.8 if origin[1]>9 else 0)
            seated.append((key,abs(vertices[:,1].min()*s+origin[1]-support)))
    assert len(seated)>32 and max(d for _,d in seated)<.002,seated
    water=[]
    for key,(p,_,_,_,attrib,_) in tables.items():
        if key.startswith(('runoff_','spring_')):
            assert np.all(attrib[:,0]==8)
            # 泉帘和溪谷水流均为四列连续断面
            rows=p.reshape(-1,4,3)
            flow=attrib[:,1].reshape(-1,4)
            n=1 if key.startswith('spring_') else 2
            total=0
            for samples,speeds in zip(np.split(rows,n),np.split(flow,n)):
                drop=samples[:-2,:,1]-samples[2:,:,1]
                use=abs(drop)>.006
                assert np.all(speeds[1:-1][use]*drop[use]>0),key
                total+=int(use.sum())
            water.append([key,total])
    return dict(shade_low_m=round(shade_low,5),tallest_at_bed_m=round(tip,5),tallest_species=name,stage=stage,
        shade_margin_m=round(shade_low-tip,5),stages_tested=len(highest),supports=len(seated),
        support_max_m=round(float(max(d for _,d in seated)),6),directional_water_meshes=len(water),
        downhill_vectors_checked=sum(n for _,n in water))

def transfer_clearance():
    # 实测轨迹按侧倾档分类。对任意水平朝向用顶点的水平半径作界，计入材质最大摆幅。
    # 帘下余量取整张布的最低点，低篱余量取最高横档。立竿、人物接触单独验收。
    curves={k:np.array(v,dtype=np.float64) for k,v in motion['transfer_curves'].items()}
    variants=motion['transfer_classes']
    assert len(variants)==36 and len(curves)==3
    ceiling=[]
    for j in range(3):
        p,_,_,_,kind,_=read_mesh('shade_'+str(j))
        ceiling.append(float((p[:,1]-.017*kind[:,1]**2).min()))
    overhead=min(ceiling)
    rail=max(float(read_mesh('border_'+str(j))[0][:,1].max()) for j in (1,2))
    fence=read_mesh('bed_frame')[0]
    assert float(fence[fence[:,1]<.55,1].max())<=rail
    roots=read_mesh('root_ball')[0].astype('d')
    radius=np.linalg.norm(roots[:,[0,2]],axis=1)
    reach=max(s['r'] for s in geo['sites'] if s['kind']=='plot')+.07-.32
    outer=float(np.linalg.norm(roots,axis=1).max())
    drift=math.sqrt((.059*.85)**2+(.035*.85)**2+.017**2)
    plant_rows=[];lower=[]
    for group,states in curves.items():
        assert states.shape==(241,3) and np.isfinite(states).all()
        horizontal,base,tilt=states.T
        assert abs(horizontal[0])<.00001 and abs(horizontal[-1]-1)<.00001 and tilt.min()>=0. and tilt.max()<=1.12
        # 相邻采样点取较大垂向投影，在相位断点处另给浮点误差余量。
        cosine=np.cos(tilt)
        sine=np.sin(tilt)
        c=np.maximum(cosine[1:],cosine[:-1])[:,None]
        s=np.maximum(sine[1:],sine[:-1])[:,None]
        hi=np.maximum(base[1:],base[:-1])
        lo=np.minimum(base[1:],base[:-1])
        under=lo+(c*roots[:,1]-s*radius).min(axis=1)
        # 水平包围超过半径 0.90 米才可能碰到畦沿，按最远合法操作点计。
        near_frame=horizontal[1:]*reach+outer>=.90
        lower.append([group,round(float(under[near_frame].min()-rail),6)])
        for key,g in variants.items():
            if group!=g:continue
            stage=int(key[-1])
            scale=(.82+.32*.96,.83+.68*.49,1.)[stage]
            points,_,_,_,kind,_=read_mesh(key)
            points=points.astype('d')
            assert points[:,1].min()>=-.00001
            world_high=(c*points[:,1]+s*np.linalg.norm(points[:,[0,2]],axis=1)+drift*kind[:,1]**2)*scale
            margin=overhead-(hi+world_high.max(axis=1)).max()
            plant_rows.append([key,g,round(float(margin),6)])
    assert len(plant_rows)==36
    assert min(r[2] for r in plant_rows)>.02 and min(r[1] for r in lower)>.02,(plant_rows,lower)
    return dict(variants=len(plant_rows),classes=len(curves),samples_per_class=241,intervals_per_variant=240,
        lower_cloth_m=round(overhead,6),upper_rail_m=round(rail,6),
        canopy_min_m=min(r[2] for r in plant_rows),root_min_m=min(r[1] for r in lower),
        clearance_columns=['mesh','peak_tilt_rad','overhead_margin_m'],rows=sorted(plant_rows),
        root_columns=['peak_tilt_rad','lower_rail_margin_m'],root_rows=lower)

def family(k):
    if k.startswith('snd_'):return '声音/'+k[4:]
    if k.startswith('herb_'):return '植物/'+flora[int(k[5:7])]['name']
    if k.startswith('house_'):return '空间/'+geo['rooms'][int(k[6:8])]['name']
    if k.startswith('tale_'):return '旧事/'+geo['stories'][int(k[5:7])][0]
    if k.startswith(('arch_','edge_')) or k=='terminus':return '地貌/边口与收束门'
    if k.startswith(('valley_','bowl_','tooth_')) or k=='walkable':return '地貌/谷壁路基与石坪'
    if k.startswith(('runoff_','water_','spring_')):return '地貌/溪潭泉帘'
    if k.startswith(('arbor_','ravine_','tapers_','bank_')):return '地貌/林下根群与岸生带'
    if k.startswith('halt_'):
        return '路歇/'+['石叶屉','转水车','山种柜','风炉'][[0,0,0,1,1,1,2,2,2,3,3,3,0,2,1,3][int(k[-2:])]]
    if k in ('waterwheel','windreed'):return '路歇/'+('转水车' if k=='waterwheel' else '风炉')
    if k.startswith(('bed_','soil_','border_','shade_')) or k in ('wet_soil','yard','labels'):return '环境/八畦与分种坪'
    for name,ids in {'古根与悬药轮':'heartwood burls wheel wheel_leaf','穿柜廊':'gallery gallery_brass','归程门':'welcome cord',
        '路灯与挂灯':'reed_light moon_light guide guide_far','药柜':'drawers drawers_far working_cabinet seed_drawer',
        '釉罐':'urn_0 urn_1 urn_2','手作台':'working_table','藤篮':'osier','石灶茶釜':'tea_fire tea_mist',
        '同席茶盏':'tea_dish cup_empty','移栽根团与种粒':'root_ball grain','手边微粒':'leaf_chip pollen drop clod'}.items():
        if k in ids.split():return '环境/'+name
    raise RuntimeError(k)

def ledger():
    ids=defaultdict(list)
    for resource in sorted(ART.glob('*.res')):
        key=resource.stem[3:];category=family(key)
        ids[category].append(dict(file=resource.name,sha256=hashlib.sha256(resource.read_bytes()).hexdigest(),observed=engine['observed'].get(resource.stem,'')))
    hits=sum(all(r['observed'] for r in rows) for rows in ids.values())
    assert hits==len(ids)
    table={'owner':'27_rootvault','release':'R5.27.1','authored_sets':len(ids),'observed_sets':hits,'observed_res':len(engine['observed']),
        'counts':dict(Counter(k.split('/')[0] for k in ids)),'external_included':0,'formal_integration_confirmed':0,'items':ids}
    (licenses/'27_原创去重.json').write_text(json.dumps(table,ensure_ascii=False,indent=2),encoding='utf-8')
    print('原创单元',len(ids),'观察到的独立资源',len(engine['observed']),table['counts'])
    return len(ids)

if __name__=='__main__':
    data={'geometry':mesh_check(),'projection':xy_measure(),'placement':world_check(),'contacts':contacts(),'transfer':transfer_clearance(),
          'shell':shell_edges(),'hardware':hanging_hardware(),'authored_sets':ledger()}
    print('几何',data['geometry']);print('投影',data['projection']);print('放置',data['placement'])
    print('叶尖、支脚和溪流',data['contacts'])
    print('移栽动态余量（米）',{k:v for k,v in data['transfer'].items() if not isinstance(v,list)})
    print('地下岩腔边界',data['shell'])
    print('主根悬索与横梁',data['hardware'])
    (report/'27_metrics.json').write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf8')
