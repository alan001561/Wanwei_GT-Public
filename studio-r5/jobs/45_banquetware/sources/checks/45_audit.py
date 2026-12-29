"""首席复核。只读取实际装入记录对应的网格，逐件释放，输出去重表及完整性摘要。"""
import json, hashlib, re, zlib
from collections import defaultdict
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
PROJECT=ROOT/'project'
ZONE=PROJECT/'districts/glass_deep/45_banquetware'
ART=ZONE/'art'
PROOF=ROOT/'proof'
def read_json(p):return json.loads(p.read_text(encoding='utf-8'))
def save_json(p,value):
    p.write_text(json.dumps(value,ensure_ascii=False,indent=2,allow_nan=False)+'\n',encoding='utf-8')
def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def file_item(p):
    return {'path':p.relative_to(ROOT).as_posix(),'bytes':p.stat().st_size,'sha256':digest(p)}

def group(k):
    if k.startswith('45_entry_'):
        name=k[9:]
        if name in ('basement_landing','flag_landing','rainline','threshold','rail'):return '45_entry_court'
        if name in ('slices','scallions'):return '45_entry_garnish'
        if name in ('cup','wick'):return '45_entry_firecup'
        if name.startswith(('road_','vault_')):return '45_entry_gate'
        return k
    if k.startswith('45_d00_'):return '45_d00'
    return re.sub('_[01]$','',k)

def check_surfaces(f,desc,key,used_mats):
    f.seek(desc['at'])
    raw=zlib.decompress(f.read(desc['size']))
    assert len(raw)==desc['raw']
    offset=0
    tris=0
    normal_error=0.
    tangent_error=0.
    for mat,n,ni,runs in desc['s']:
        used_mats.add(mat)
        assert ni%3==0 and runs[-1][0]==n
        floats=np.frombuffer(raw,dtype='<f4',count=12*n,offset=offset)
        assert np.isfinite(floats).all(),key
        xyz=floats[:3*n].reshape(-1,3)
        normals=floats[3*n:6*n].reshape(-1,3)
        normal_error=max(normal_error,abs(np.linalg.norm(normals,axis=1)-1.).max().item())
        uv=floats[6*n:8*n].reshape(-1,2)
        assert np.max(uv)>np.min(uv),key
        tangents=floats[8*n:12*n].reshape(-1,4)
        tangent_error=max(tangent_error,abs((tangents[:,:3]*normals).sum(axis=1)).max().item())
        assert np.abs(tangents[:,3]).min()==1.
        offset+=48*n
        idx=np.frombuffer(raw,dtype='<i4',count=ni,offset=offset).reshape(-1,3)
        offset+=ni*4
        assert idx.min()>=0 and idx.max()<n and np.isfinite(xyz).all()
        if key in ('45_entry_road_000','45_entry_road_001') and mat=='slate':
            # 只检查路面。后一个面组是立面的岩石。
            assert np.ptp(xyz[:,1])<.00015
            assert np.min(normals[:,1])>.999
        tris+=ni//3
    assert offset==len(raw)
    assert normal_error<.0005,(key,normal_error)
    return tris,normal_error,tangent_error

def run():
    lines=(PROOF/'45_verify.log').read_text('utf-8').splitlines()
    assert any(l.startswith('45_VERIFY_OK') for l in lines)
    keys=set(next(l for l in lines if l.startswith('45_LOADED')).split('|')[1].split())
    assert len(keys)>0
    matches=set()
    mats=set()
    groups=defaultdict(list)
    tri=0
    worst_normal=worst_tangent=0.
    banks={}
    tables={}
    for b in ('45_feast','45_implements','45_street','45_entry'):
        meta=read_json(ART/(b+'.json'))
        selected=set(meta)&keys
        assert not selected & matches
        matches|=selected
        tables.update(meta)
        with (ART/(b+'.bin')).open('rb') as file:
            assert file.read(8)==b'BW45.02\n'
            for k in sorted(selected):
                count,n,t=check_surfaces(file,meta[k],k,mats)
                tri+=count
                worst_normal=max(worst_normal,n);worst_tangent=max(worst_tangent,t)
                groups[group(k)].append(k)
        banks[b]={'装入键':len(selected),'按同源归并':len(set(map(group,selected)))}
    assert keys==matches
    material_db=read_json(ART/'45_glaze.json')
    assert mats.issubset(material_db)
    # 点验每一个本次使用的材质的数据和贴图库依赖，未用资源不重复入账。
    with (ART/'45_glaze.bin').open('rb') as f:
        assert f.read(8)==b'BW45MAP\n'
        for mat in mats:
            start,size,n,*_=material_db[mat]
            f.seek(start)
            assert len(zlib.decompress(f.read(size)))==7*n*n
            for tag in ('colorR','normal'):
                path=ROOT/f'sources/masters/textures/45_{mat}_{tag}.png'
                assert path.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n'
    # 分离夹具与本次可用实物。附加原件含同组脚下材料的工艺表达，不把表现状态当新品。
    fixture={'45_entry_gate','45_screen'}
    assert fixture.issubset(groups)
    scene=read_json(ART/'45_landing.json')
    assert scene['origin']==[8192,-228,-8192]
    assert len(scene['tables'])==2 and len(scene['stories'])==2
    # 用旋转后的实际包围盒角点检查全部道具与局部地景，不把体量只看作一个原点。
    bounds=[]
    contacts=[]
    def add_box(k,p,scale,yaw,turnover=False):
        item=tables[k]
        lo=np.array(item['min']);hi=np.array(item['max'])
        vv=np.array([[x,y,z] for x in (lo[0],hi[0]) for y in (lo[1],hi[1]) for z in (lo[2],hi[2])])*scale
        if turnover:vv[:,:2]*=-1
        c,s=np.cos(yaw),np.sin(yaw)
        q=vv@np.array([[c,0,-s],[0,1,0],[s,0,c]])+p+np.asarray(scene['origin'])
        bounds.extend([q.min(axis=0),q.max(axis=0)])
        return float(q[:,1].min())
    for name,p,yaw,scale,_,_,category in scene['props']:
        for tier in (0,1):
            k=name+'_'+str(tier)
            y=add_box(k,p,scale,yaw,category=='ceiling')
            if name in ('45_table','45_hearth','45_board','45_plate','45_hall0','45_waylamp','45_story0','45_story1'):
                err=abs(y-scene['origin'][1]-p[1])
                assert err<.00018,(k,err)
                contacts.append(round(err,6))
    for k,p,*_ in scene['assets']:add_box(k,p,[1,1,1],0.)
    low=np.min(bounds,axis=0)
    high=np.max(bounds,axis=0)
    assert (low>=np.array([6144,-680,-10240])-.00018).all(),low
    assert (high<np.array([10240,-96,-6144])).all(),high
    runtime=sorted(p for p in PROJECT.rglob('*') if p.is_file() and
                   not any(x.startswith('.') for x in p.relative_to(PROJECT).parts) and p.suffix not in ('.uid','.import'))
    for p in runtime:
        if p.suffix not in ('.gd','.tscn','.godot'):continue
        src=p.read_text('utf-8')
        assert not re.search(r'(?i)[A-Za-z]:[\\/]Users[\\/]|^class_name\s|[\[]autoload[\]]',src,re.MULTILINE),p.name
        if p.is_relative_to(ZONE):
            assert 'res://demo/' not in src and 'res://tests/' not in src and 'user://' not in src
    files=[file_item(p) for p in runtime]
    report={'范围':'听汤灶首席；两座端口单独验断面；未接主机','依据':'proof/45_verify.log 中的 45_LOADED',
        '独立加载键':len(matches),'按源件去重':len(groups),'其中仅边口夹具':len(fixture),
        '小院含远景':len(groups)-len(fixture),'正式游戏集成':0,'复制外部原件':0,
        '库分项':banks,'分组合并明细':dict(sorted(groups.items())),'实际材质':sorted(mats),
        '实际材质数':len(mats),'三角合计_多档分层相加非单帧':tri,
        '法线长度最大误差':worst_normal,'切线与法线点积最大绝对值':worst_tangent,
        '道具及地景岛内包围米':[low.tolist(),high.tolist()],
        '落地抽样_含高低档':len(contacts),'最大落差米':max(contacts),'运行及测试目录文件':files}
    save_json(PROOF/'45_entry_audit.json',report)
    print('加载',len(matches),'键，源件',len(groups),'，小院与远景',len(groups)-len(fixture),'，夹具',len(fixture),'，材质',len(mats))
    print('落地',len(contacts),'处，包围范围',low,high,'，法线误差',worst_normal,'，切线点积',worst_tangent)
    print('项目路径与文件摘要',len(files),'条；排除隐藏档与缓存')
if __name__=='__main__':run()
