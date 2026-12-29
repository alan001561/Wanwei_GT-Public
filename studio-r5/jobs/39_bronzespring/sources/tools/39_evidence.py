# -*- coding: utf-8 -*-
"""按一次整套复验的编号核对轨迹、运行库存、授权与可编辑母件。只写本组的工作证据。"""
from pathlib import Path
import csv, hashlib, json, math, re, shutil, struct, sys, zlib
import zstandard

ROOT=Path(__file__).resolve().parents[2]
PROOF=ROOT/'proof'
ACCEPT=PROOF/'39_accept'
MASTERS=ROOT/'sources/masters'
ASSETS=ROOT/'project/districts/glass_deep/39_bronzespring/art'
LICENSES=ROOT/'licenses'
MAPS=dict(bronze='铜绿与锤印',gilt='鎏金磨耗',glaze='开片釉',slate='层理岩',travertine='矿泉钙华',
          cedar='杉木纹理',tile='釉瓦',silk='绢布',leaf='叶脉',pave='湿石铺装')
SOUND=dict(spring='泉畔水声',cascade='开闸落水',string='池边拨弦',turn='转轮',select='移签',lift='捧盏',note='留灯',
           deny='条件未足',pour='注水',simmer='煨成',fire='起火',bath='入院',read='读札',serve='同席',step='步石',splash='踩水')
HISTORY=['39_land.log','39_land_fixed.log','39_contact_before.log','39_compass_before.log','39_compass_check.log',
         '39_compass_load_before.log','39_guest_leak_before.log']
EXTRA=['39_fields.log','39_sound.log','39_masters.log','39_make.log','39_contact.log','39_guest_early.log','39_paths.log']

def require(ok,what):
    if not ok:raise ValueError(what)

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def save_json(path,content):
    path.write_text(json.dumps(content,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')

def gather(label):
    require(re.fullmatch(r'39_\d{8}_\d{6}_\d{3}',label),'复验编号格式错误')
    src=ROOT/'.local39'/('review_'+label[3:])/'project'
    same=0
    for p in (ROOT/'project').rglob('*'):
        rel=p.relative_to(ROOT/'project')
        if not p.is_file() or any(c.startswith('.') for c in rel.parts):continue
        require(digest(src/rel)==digest(p),'当前工程与复测副本不一致 '+str(rel))
        same+=1
    files={}
    for key in ['index','verify','models','plan','reopen','routes']:
        suffix='.csv' if key=='routes' else '.log'
        f=PROOF/(label+'_'+key+suffix)
        if key!='routes':
            text=re.sub(r'\x1b\[[0-9;]*m','',f.read_text(encoding='utf-8'))
            require(not re.search(r'(^|\n)(?:ERROR:|WARNING:|SCRIPT ERROR|失败 · )',text),'复验含报错 '+key)
            required=dict(index='[ DONE ] first_scan_filesystem',verify='39_VERIFY_PASS',models='高低档 98',
                          plan='39_PLAN_ONLY_PASS',reopen='39_REOPEN_PASS')
            require(required[key] in text,'缺完成标记 '+key)
        files['39_'+key+suffix]=f
    verify=files['39_verify.log'].read_text(encoding='utf-8')
    trace=re.search(r'实走采样 res://(\.guest39/39_traces/39_routes_walk\d+_\d+\.csv)',verify).group(1)
    require(digest(src/trace)==digest(files['39_routes.csv']),'轨迹不是本次原文件')
    for name in EXTRA:files[name]=PROOF/name
    for name in HISTORY:files['history/'+name]=PROOF/name
    for filename,original in files.items():
        new=ACCEPT/filename
        new.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(original,new)
        require(digest(original)==digest(new),'回读不符 '+filename)
    print('复验编号',label,'在测副本与当前工程逐文件一致',same,'个，轨迹原件',Path(trace).name)
    return verify

def trajectories(verify):
    table=ACCEPT/'39_routes.csv'
    with table.open('r',encoding='utf-8',newline='') as f:rows=list(csv.reader(f))[1:]
    require('路程采样 %d'%len(rows) in verify,'采样行数与验收日志不符')
    paths={key:[] for key in ('D38_39','D39_40','D39_44')}
    history={}
    before=None
    largest=0.
    for i,r in enumerate(rows,1):
        name,way=r[:2]
        x,y,z,travel,floor=map(float,r[3:8])
        require(int(r[2])==i and int(r[8])==0 and abs(y-floor)<.009,'物理接触异常行 %d'%i)
        require(2048<=x<6144 and -14336<=z< -10240 and -680<=y< -96,'越界行 %d'%i)
        require([math.floor((u+16384.)/256.) for u in (x,z)]==list(map(int,r[9:11])),'地址错误行 %d'%i)
        largest=max(largest,abs(y-floor))
        if before:
            diff=travel-before[3]
            require(0.<=diff<2. and math.dist(before[:3],(x,y,z))<=diff+.0003,'连续性异常行 %d'%i)
        before=x,y,z,travel
        if name not in paths:continue
        history.setdefault((name,way),[]).append((x,y,z))
        if way!='去':continue
        dx=x-4096.
        dz=z+12288.
        a,b=(-dx,dz) if name=='D38_39' else ((dx,dz) if name=='D39_40' else (dz,dx))
        if a<64.:continue
        require(a>abs(b),'离开互斥扇区')
        points=paths[name]
        if points:require(points[-1][0]<a and a-points[-1][0]<2.,'去程非单调或跳变')
        points.append((a,b))
    print('轨迹逐行核验',len(rows),'行，位置、门归属、地址、地坪、胶囊和累计连续，最大地坪差 %.5f 米'%largest)
    print('轨迹摘要',digest(table))
    # 与引擎路段名称无关。各扇区互斥，纵轴严格单调，每跨 16 米取第一个样本，弦长不超过实际路径。
    conservative=0.
    for gate,points in paths.items():
        target=64.
        selected=[]
        for point in points:
            if point[0]>=target:
                selected.append(point)
                target+=16.
        assert len(selected)>100
        subtotal=sum(math.dist(p,q) for p,q in zip(selected,selected[1:]))
        conservative+=subtotal
        ret=history[gate,'回']
        require(math.dist(ret[-1],(4096,-228,-12288))<.3,'回程未达入口 '+gate)
        require(math.dist(ret[0],history[gate,'去'][-1])<.01,'折返点断裂 '+gate)
        print(gate,'去程扇区样本',len(points),'保留弦段',len(selected)-1,'水平下界 %.3f 米'%subtotal)
    require(conservative>6000.,'独立核验未达六公里')
    print('去程独立水平下界 %.3f 米，排除中心、回走、支线、超调和高差。'%conservative)

def privacy():
    total=0
    for p in sorted(MASTERS.glob('39_*.blend')):
        with p.open('rb') as f,zstandard.ZstdDecompressor().stream_reader(f,read_across_frames=True) as stream:
            raw=stream.read()
        require(raw.startswith(b'BLENDER-v405'),'母件文件头错误')
        reject=[b'Users\\',b'Users/',b'.worktrees',b'AppData\\',b'gt-studio-r5',str(ROOT).encode()]
        profile=Path.home().name
        if len(profile)>1 and not profile.isascii():reject.extend([profile.encode(),profile.encode('utf-16-le')])
        require(not any(t in raw for t in reject),'母件含本地路径 '+p.name)
        print('解压母件',p.name,'展开字节',len(raw),'个人路径匹配 0')
        total+=1
    require(total==4,'母件册数不符')

def inventory(verify):
    used=json.loads(re.search(r'^39_INVENTORY (.*)$',verify,re.M).group(1))
    catalog=json.loads((MASTERS/'39_catalog.json').read_text(encoding='utf-8'))
    require(set(catalog)==set(used['models']) and len(catalog)==49,'模型去重清单不一致')
    require(set(MAPS)==set(used['textures']) and set(SOUND)==set(used['sound']),'贴图或声音清单不一致')
    recipes=json.loads((ASSETS/'39_surfaces.json').read_text(encoding='utf-8'))
    require(set(used['materials'])<=set(recipes),'材质缺失')
    entries=[]
    def record(kind,key,title,source,runtime,details):
        def ref(p):
            return dict(path=p.relative_to(ROOT).as_posix(),bytes=p.stat().st_size,sha256=digest(p))
        entries.append({'id':'39_'+kind+'_'+key,'名称':title,'类别':kind,'来源':'39_bronzespring 本组原创','版本':'R5.1.0',
                        '授权边界':'本委托工程交付与内部复验，按项目权利人决定改用与再分发，无第三方素材授权依赖',
                        '取得':'本地生成','独立引擎实例化':True,'正式总装体验':False,
                        '母件或生成器':[ref(p) for p in source],'运行件':[ref(p) for p in runtime],'参数':details})
    for idx,(key,info) in enumerate(catalog.items()):
        bundle='39_01_vessels' if idx<12 else ('39_02_bronzes' if idx<24 else ('39_03_courts' if idx<33 else '39_04_tableland'))
        script='q39_vessels' if idx<24 else ('q39_court' if idx<33 else 'q39_life')
        runtime=[]
        for grade in ('high','low'):
            ds=info[grade]
            p=ASSETS/(ds['key']+'.39mesh')
            buf=p.read_bytes()
            magic,n=struct.unpack_from('<4sI',buf)
            require(magic==b'Q39M' and json.loads(buf[8:8+n])==ds and len(zlib.decompress(buf[8+n:]))==ds['bytes'],'网格对应异常 '+key)
            runtime.append(p)
        detail=dict(尺寸米=info['high']['size'],高低档面数=[info[g]['triangles'] for g in ('high','low')],挂点=info['high']['hooks'])
        record('mesh',key,info['title'],[MASTERS/(bundle+'.blend'),MASTERS/(script+'.py')],runtime,detail)
    for key,title in MAPS.items():
        file=ASSETS/('39_'+key+'.39map')
        blob=file.read_bytes()
        magic,n,raw=struct.unpack_from('<4sII',blob)
        require(magic==b'Q39T' and n==512 and raw==7*n*n and len(zlib.decompress(blob[12:]))==raw,'贴图对应异常 '+key)
        record('map',key,title,[MASTERS/'39_fields.py'],[file],dict(分辨率=[n,n],通道='sRGB 色、线性粗糙度、切线空间法线'))
    for key,title in SOUND.items():
        file=ASSETS/('39_'+key+'.39snd')
        blob=file.read_bytes()
        magic,hz,n,loop=struct.unpack_from('<4sIII',blob)
        require(magic==b'S39A' and hz==24000 and len(zlib.decompress(blob[16:]))==n*2,'声音对应异常 '+key)
        record('sound',key,title,[MASTERS/'39_sound.py'],[file],dict(单声道=True,采样率=hz,时长秒=round(n/hz,5),循环=bool(loop)))
    require(len(entries)==len(set(e['id'] for e in entries))==75,'原件去重异常')
    require(len({v['sha256'] for e in entries for v in e['运行件']})==124,'运行件内容重复')
    ledger={'contract':'GT-D1.1-N','owner':'39_bronzespring','version':'R5.1.0','运行装配':used,
            '计数':{'本组唯一原件':75,'运行原件实例化':75,'外部素材取得':0,'外部素材实例化':0,'正式总装体验':0},
            '首场材质数量':len(used['materials']),'材质配方总数':len(recipes),'未在首次装配引用的配方':sorted(set(recipes)-set(used['materials'])),'原件':entries}
    save_json(LICENSES/'39_inventory.json',ledger)
    print('引擎初次装配',len(used['models']),'件模型，',len(used['textures']),'套贴图，',len(used['sound']),'段声音，实际材质',len(used['materials']),'配方',len(recipes))
    print('唯一原件',len(entries),'外部取得 0，正式体验 0。运行文件去重 124，高低档不重计。')
    print('台账摘要',digest(LICENSES/'39_inventory.json'))

if __name__=='__main__':
    require(not (ROOT/'ready.json').exists(),'固定版只读，请在复原工作副本执行')
    if len(sys.argv)==2:
        verification=gather(sys.argv[1])
    else:
        verification=(ACCEPT/'39_verify.log').read_text(encoding='utf-8')
    trajectories(verification)
    privacy()
    inventory(verification)
    print('39_EVIDENCE_PASS')
