"""本版本独立核验。每次只解压一个模型或一张材质，步行直接读取首过轨迹和逐次通行记录。"""
import csv, hashlib, math, re, sys, zlib, struct
from collections import Counter, defaultdict
from importlib import import_module
import numpy as np

a=import_module('45_audit')
s=import_module('45_survey')
ART, ROOT, PROJECT, PROOF, ZONE = a.ART,a.ROOT,a.PROJECT,a.PROOF,a.ZONE
TESTS=['light','module','fixtures','seams','budget','detail','input','walk','verify','default']
assert __debug__, '验收请使用常规 Python 解释器'

def logs():
    loaded,logset,tests=set(),{},{}
    for k in TESTS:
        path=PROOF/f'45_R5_{k}.log'
        log=path.read_text('utf-8-sig')
        assert 'Godot Engine v4.8.stable.official.6b1d9928d' in log,k
        assert not re.search(r'ERROR:|WARNING:|LEAKED |^(45_\w+_FAIL|SCRIPT ERROR)',log,flags=re.M),k
        if k in ('light','module'):
            checks=None
            if k=='light': assert '独立六灶已就绪' in log
        elif k=='fixtures':
            assert '45_FIXTURES_OK' in log
            checks=None
        else:
            end='VERIFY' if k=='default' else k.upper()
            ok=re.search(r'^45_'+end+r'_OK \| (\d+) 项',log,re.M)
            assert ok,k
            checks=int(ok[1])
        for record in re.findall(r'^45_LOADED \| (.+)$',log,re.M):
            loaded.update(record.split())
        logset[k]=log
        tests[k]=dict(**a.file_item(path),checks=checks)
    assert '两层 true / true' in logset['walk'] and '回退次数 0' in logset['walk']
    assert '45_FRAMING' in logset['input'] and '96 个筷尖样本' in logset['input']
    assert logset['detail'].count('45_INTENTIONAL_EDGE')==2 and '误回退 0' in logset['detail']
    assert '旧档迁移' in logset['default'] and '45_SEAM_NEGATIVE' in logset['seams']
    return loaded,logset,tests

def family(k):
    # 保守归并。菜色的可见分层、火候端点和两握法不重复计数，整条道路切片只计一组。
    stem=re.sub(r'_[012]$','',k[3:])
    if re.match(r'd\d\d_',stem):return '成品',stem[:3]
    if re.fullmatch(r'v\d\d',stem):return '食器',stem
    if stem.startswith('morph_'):return '烹调形态',stem
    if stem.startswith('prep_'):return '备料',stem
    if stem in ('entry_scallions','entry_slices'):return '备料','prep_0'
    if stem.startswith('pick_'):return '厨具与家具','sticks'
    if stem in ('entry_cup','entry_wick'):return '光与热','cup'
    if stem in ('steam','flame','spark','lamp','waylamp'):return '光与热',stem
    if stem.startswith('story'):return '叙事实物',stem
    if stem.startswith('hall'):return '厨房屋身',stem
    if stem.startswith(('entry_road','entry_vault','portal_')):return '接应','mouth'
    if stem=='screen':return '接应','screen'
    if stem.startswith(('entry_flag','entry_basement','entry_threshold','entry_rail','flag_','basement_','rails_')):
        return '群落及谷道','court'
    if stem.startswith(('eaves','road_','join_','entry_ring_silhouette','balustrade_')):
        return '群落及谷道','ring'
    if stem.startswith('path_'):return '群落及谷道','road'
    if stem.startswith('pantry'):return '群落及谷道','pantry'
    if stem.startswith('inn_'):return '群落及谷道','kiln' if stem=='inn_P' else 'well'
    if stem in ('trellis','tower','charcoal_canopy'):return '群落及谷道',stem
    if stem in ('pier','valley_pier'):return '群落及谷道','pier'
    if stem in ('reef','strata'):return '地景','reef'
    if stem in ('grass','bamboo','entry_rainline'):return '地景',stem
    if stem.startswith('seal_'):return '地景','seal'
    if stem.startswith('cavern_'):return '地景','cavern'
    if stem.startswith(('entry_water','bed_','lake_bed')):return '地景','water'
    if stem=='fall' or stem.startswith('fall_'):return '地景','fall'
    if stem in ('mill','waterwheel') or stem.startswith('mill_'):return '地景','water_mill'
    assert stem in ('blade','board','hearth','kettle','ladle','plate','sticks','stool','table','urn','wok','entry_tray'),stem
    return '厨具与家具',stem

def grouping(table,loaded):
    groups=defaultdict(list)
    for k in sorted(table):
        kind,name=family(k)
        groups[kind+'/'+name].append(k)
    counts=Counter()
    details=[]
    for name,keys in sorted(groups.items()):
        read=[k for k in keys if k in loaded]
        if read:counts[name.split('/')[0]]+=1
        details.append({'同源':name,'实例键':read,'未单独实例化的键':sorted(set(keys)-loaded)})
    assert counts['成品']==24 and counts['食器']==12 and counts['叙事实物']==12
    assert counts['烹调形态']==8 and counts['备料']==8
    return {'同源组':len(groups),'已实例化同源组':sum(counts.values()),'类别':dict(counts),'逐组对应':details}

def read_png(p,n):
    data=p.read_bytes()
    assert data[:8]==b'\x89PNG\r\n\x1a\n'
    pos=8
    types=[]
    while pos<len(data):
        length=struct.unpack('>I',data[pos:pos+4])[0]
        end=pos+8+length
        tag=data[pos+4:pos+8]
        assert zlib.crc32(data[pos+4:end])==struct.unpack('>I',data[end:end+4])[0],p.name
        if tag==b'IHDR':assert struct.unpack('>II',data[pos+8:pos+16])==(n,n)
        if tag in {b'tEXt',b'iTXt',b'zTXt',b'eXIf'}:
            assert not re.search(rb'(?i)([a-z]:[\\/]|/(users|home)/|username|author)',data[pos+8:end]),p.name
        types.append(tag)
        pos=end+4
    assert types[0]==b'IHDR' and types[-1]==b'IEND' and b'IDAT' in types and pos==len(data)
    return hashlib.sha256(data).hexdigest()

def banks(table,loaded):
    assert not loaded-set(table),loaded-set(table)
    totals={}
    full_mats=set()
    used_mats=set()
    worst_norm=worst_dot=0.
    for b in s.BANKS:
        total=opened=tris=seen_tris=0
        with (ART/(b+'.bin')).open('rb') as f:
            assert f.read(8)==b'BW45.02\n'
            for k,desc in table.items():
                if desc['bank']!=b:continue
                assert f.tell()==desc['at'],k
                for name,n,ni,runs in desc['s']:
                    assert [x[0] for x in runs]==sorted(set(x[0] for x in runs))
                    assert all(re.fullmatch('[0-9a-fA-F]{6}',x[1]) for x in runs),k
                mats=set()
                n,nrm,dot=a.check_surfaces(f,desc,k,mats)
                worst_norm=max(worst_norm,nrm)
                worst_dot=max(worst_dot,dot)
                full_mats.update(mats)
                total+=1
                tris+=n
                if k in loaded:
                    used_mats.update(mats)
                    opened+=1
                    seen_tris+=n
            assert not f.read(1),b
        totals[b]={'键总数':total,'已实例化键':opened,'全部档次三角面':tris,'装入的各档三角面合计':seen_tris}
    assert worst_dot<.0005 and worst_norm<.00001
    for i in range(8):
        k='45_morph_%d_'%i
        assert k+'0' in loaded
        left,right=(list(s.faces(k+j,table[k+j])) for j in ('0','1'))
        assert len(left)==len(right) and all(l[0]==r[0] and np.array_equal(l[3],r[3]) for l,r in zip(left,right))
        assert any(np.max(abs(l[1]-r[1]))>.003 for l,r in zip(left,right))
    textures=a.read_json(ART/'45_glaze.json')
    assert full_mats==set(textures)
    images=set()
    with (ART/'45_glaze.bin').open('rb') as f:
        assert f.read(8)==b'BW45MAP\n'
        for mat,(at,size,n,*extras) in textures.items():
            assert at==f.tell()
            raw=zlib.decompress(f.read(size))
            assert len(raw)==7*n*n
            pixels=np.frombuffer(raw,'u1')[:4*n*n].reshape(-1,4)
            assert np.ptp(pixels[:,:3])>0
            for kind in ('colorR','normal'):
                images.add(read_png(ROOT/f'sources/masters/textures/45_{mat}_{kind}.png',n))
        assert not f.read(1)
    return {'实物库':totals,'法线长度最大误差':worst_norm,'切线法线点积最大绝对值':worst_dot,
            '工作纹理张数':2*len(textures),'工作纹理按字节去重':len(images),
            '实例材质':sorted(used_mats),'实例材质数':len(used_mats),'同拓扑变化组':8}

def walk(log,layout):
    entries=[line.split('|',1)[1].strip().split(',') for line in log.splitlines() if line.startswith('45_VISIT |')]
    assert len(entries)>0
    edges=layout['edges']
    visits=defaultdict(list)
    first={}
    delta=0.
    total=0.
    for seq,row in enumerate(entries,1):
        visit,k,direction,n=map(int,row[:4])
        travel,admit=map(float,row[4:6])
        start=np.array(row[6:9],float)
        end=np.array(row[9:12],float)
        assert seq==visit and direction in (-1,1) and n>1 and 0<=admit<=travel+.006
        edge=np.asarray(edges[k][3][::direction])
        delta=max(delta,np.linalg.norm(edge[0]-start),np.linalg.norm(edge[-1]-end))
        assert delta<.275 and travel>=np.linalg.norm(start[[0,2]]-end[[0,2]])-.05,(seq,k,delta)
        if k in first:
            assert admit==0.
        else:
            first[k]=[visit,direction,n,admit]
        visits[k].append(direction)
        total+=travel
    assert len(visits)==len(edges) and all(set(d)=={-1,1} for d in visits.values())
    filename=PROOF/'45_steps.csv'
    tracks=defaultdict(list)
    last=defaultdict(int)
    pts=[]
    with filename.open('r',encoding='utf-8-sig',newline='') as f:
        rows=csv.reader(f)
        assert next(rows)==['visit','edge','sign','tick','x','y','z']
        for row in rows:
            visit,k,direction,tick=map(int,row[:4])
            assert first[k][:2]==[visit,direction] and last[k]<tick<first[k][2]
            last[k]=tick
            p=np.array(row[4:],float)
            assert np.isfinite(p).all()
            pts.append((p[0],p[2]))
            tracks[k].append(p)
    points=sorted(pts)
    gap=math.inf
    pair=[]
    for j,p in enumerate(points):
        i=j-1
        while i>=0 and p[0]-points[i][0]<gap:
            d=math.dist(p,points[i])
            if d<gap:
                gap=d
                pair=[points[i],p]
            i-=1
    assert gap>=1.50
    max_gap=0.
    detail=[]
    conservative=0.
    for k,edge in enumerate(edges):
        direction=first[k][1]
        line=np.array(edge[3][::direction])
        v=np.diff(line,axis=0)
        count=len(tracks[k])
        assert count*1.50==first[k][3],k
        span=0.
        if count:
            r=np.asarray(tracks[k])[:,None,:]-line[None,:-1,:]
            u=((r*v).sum(2)/(v*v).sum(1)).clip(0.,1.)
            err=np.linalg.norm(r-u[:,:,None]*v,axis=2)
            which=err.argmin(1)
            max_gap=max(max_gap,float(err.min(1).max()))
            length=np.linalg.norm(v[:,[0,2]],axis=1)
            along=(np.cumsum(length)-length)[which]+u[np.arange(len(which)),which]*length[which]
            assert np.all(np.diff(along)>0),edge[0]
            # 第二种下限特意再舍弃每条边的第一个选点，用相邻投影步长和 1.5 米中的小者。
            span=float(np.minimum(1.5,np.diff(along)).sum())
            conservative+=span
        detail.append({'序号':k,'路线':edge[0],'首尾':edge[1:3],'正逆次数':[visits[k].count(d) for d in (1,-1)],
            '首过样点':count,'计入米':count*1.5,'再舍首点投影米':round(span,5)})
    text=re.search(r'45_MILEAGE \| 全程 ([\d.]+) 米，纳入图边 ([\d.]+) 米，(\d+) 个全局互距至少 1.50 米的实际落脚，保守去重 ([\d.]+)',log)
    assert text and int(text[3])==len(pts) and float(text[4])==len(pts)*1.5
    assert abs(total-float(text[2]))<.025 and conservative>6000 and max_gap<.22,(max_gap,total,conservative)
    return {'轨迹文件':a.file_item(filename),'方式':'逐次核对方向和端点。首过 CSV 间距由全局 XZ 最近点对复算。各边另算舍去首点的投影下限。',
        '独立图边':len(edges),'双向通过图边':len(visits),'经过次数':len(entries),
        '任务日志总物理行走米_含折返':float(text[1]),'图边移动米_含折返':round(total,3),
        '最近点对':pair,'最小间距米':float(gap),'首过选点数':len(pts),'去重米':len(pts)*1.50,
        '再舍每边首点的投影下限米':round(conservative,4),'离路线最远米':max_gap,
        '各次端点最大差米':float(delta),'逐边':detail}

def runtime_files():
    result=[]
    for p in sorted(PROJECT.rglob('*')):
        if not p.is_file() or any(x.startswith('.') for x in p.relative_to(PROJECT).parts):continue
        if p.suffix in ('.uid','.import'):continue
        assert p.suffix in ('.gd','.tscn','.godot','.json','.bin'),p.name
        if p.suffix in ('.gd','.tscn','.godot'):
            src=p.read_text('utf-8')
            assert not re.search(r'(?i)[A-Za-z]:[\\/]Users[\\/]|^class_name\s|\[autoload\]',src,re.M),p.name
            if p.is_relative_to(ZONE):
                assert not re.search(r'res://(demo/|tests/)|user://|Input\.|AudioServer\.|get_viewport\(',src),p.name
            for k in re.findall(r'(?:preload\(|path=)"([^"]+)"',src):
                file=PROJECT/k[6:] if k.startswith('res://') else (p.parent/k).resolve()
                assert file.is_relative_to(PROJECT) and file.is_file(),k
        result.append(a.file_item(p))
    return result

def run():
    if (ROOT/'ready.json').exists():
        raise RuntimeError('固定版本只读，请在新工作副本验收')
    loaded,logset,tests=logs()
    table=s.meta()
    area=a.read_json(ART/'45_district.json')
    assert area['origin']==[8192,-228,-8192] and len(area['kitchens'])==6 and len(area['stories'])==12
    assert len(set(item['title'] for item in area['stories']))==12
    assert len(set(tuple(i['pos']) for i in area['plates']))==24
    assert len(set(i['id'] for i in area['plates']))==24
    stats=walk(logset['walk'],area)
    print('图边',stats['双向通过图边'],'次',stats['经过次数'],'落脚',stats['首过选点数'],
        '最近',stats['最小间距米'],'去重',stats['去重米'],'二次下限',stats['再舍每边首点的投影下限米'])
    used=grouping(table,loaded)
    results=banks(table,loaded)
    checks=runtime_files()
    clearance=s.survey()
    assert not clearance['入路实体'] and not clearance['边界异常']
    report={'依据':'各无窗口通过日志 45_LOADED 的并集。分层、形态端点、握法、远近档和重复切片均合并。',
        'Python':sys.version.split()[0],'NumPy':np.__version__,'引擎日志':tests,'项目文件':checks,
        '库内键':len(table),'引擎实际创建模型键':len(loaded),'正式接入':0,'外部资产':0,**used,**results}
    a.save_json(PROOF/'45_mileage.json',stats)
    a.save_json(PROOF/'45_district_audit.json',report)
    print('库键',len(table),'实例化',len(loaded),'按源件去重',used['已实例化同源组'],'/',used['同源组'],used['类别'])
    print('材质',results['实例材质数'],'原纹理',results['工作纹理按字节去重'],'运行及测试文件',len(checks))
    print('45_AUDIT_OK')

if __name__=='__main__':run()
