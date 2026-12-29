"""只读核验、固定版分卷和恢复。只使用 Python 标准库，不访问网络。"""
from pathlib import Path, PurePosixPath
from io import BytesIO
from itertools import chain
from collections import defaultdict
import argparse
import csv
import hashlib
import json
import os
import re
import shutil
import uuid
import zipfile

ROOT=Path(__file__).resolve().parents[2]
DIRECTORIES=('project','sources','proof','licenses')
CONTRACT='GT-D1.1-N'
OWNER='40_bluecloth'
VERSION='R5.40.1'
ENTRY='res://districts/glass_deep/40_bluecloth/module.tscn'
VOLUMES='proof/volumes/'
RECEIPT='proof/40_volume_receipt.json'
CHUNK=5*1024*1024
WORKSPACE=ROOT.parents[1] if ROOT.parent.name in ('handoff','.local') and ROOT.parents[1].name==OWNER else ROOT
PENDING=[
    '总控独占的 Compatibility 实绘、真实正逆光与天气对照、材质与高光复视、实绘帧时间和显存。',
    '获准现有人体与骨架到位后再核夜景肤色、脸部、持物动作和碰撞接触。本版未附人物。',
    '真机触控与实体手柄、耳机和手机外放听音尚未验证。',
    '未在 Godot 4.7.2 测试。未执行重型导入、烘焙、联区收件、主机总装、发行或上传。'
]

def require(condition,text):
    if not condition:
        raise ValueError(text)

def record(path,raw):
    return {'path':path,'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()}

def load(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))

def save(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    with path.open('xb') as out:
        out.write((json.dumps(obj,ensure_ascii=False,indent=2)+'\n').encode('utf-8'))
        out.flush()
        os.fsync(out.fileno())

def validate_name(name):
    path=PurePosixPath(name)
    require(path.parts and path.parts[0] in DIRECTORIES and name==path.as_posix(),f'非法目录 {name}')
    require(not path.is_absolute() and not set(path.parts)&{'..','__pycache__'} and ':' not in name and '\\' not in name,f'非法相对路径 {name}')
    require(not any(k.startswith('.') or k.endswith((' ','.')) for k in path.parts),f'隐藏内容或路径无效 {name}')
    require(not name.lower().endswith(('.exe','.dll','.pyc','.uid','.import','.bak','.writing','.blend1')),f'非交付文件 {name}')
    return path

def inside(base,path):
    require(path.resolve().is_relative_to(base.resolve()),'路径超出当前本组目录')
    return path

def content(base):
    for group in DIRECTORIES:
        directory=inside(base,base/group)
        require(directory.is_dir(),f'缺目录 {group}')
        for folder,subdirs,files in os.walk(directory,followlinks=False):
            subdirs[:]=sorted(d for d in subdirs if not d.startswith('.') and d!='__pycache__')
            for filename in sorted(files):
                if filename.startswith('.') or filename.endswith(('.pyc','.import','.uid','.blend1')):continue
                path=inside(base,Path(folder)/filename)
                name=path.relative_to(base).as_posix()
                validate_name(name)
                require(not path.is_symlink(),f'不能交链接 {name}')
                yield name,path

def catalog(base):
    return sorted([record(n,p.read_bytes()) for n,p in content(base)],key=lambda row:row['path'])

def validate_files(base,primary):
    index={r['path']:r for r in primary}
    sent={r['path']:r for r in load(base/'proof/40_tested_files.json')}
    require({name:row for name,row in index.items() if name.startswith('project/')}==sent,'项目和送测输入不同，需重跑 40_verify.ps1')
    for name in ('project/project.godot','project/'+ENTRY[6:],'project/tests/verify.gd',
                 'sources/masters/40_靛雨灯街_工坊.blend','sources/design/40_geometry.json','licenses/40_assets.json',
                 'sources/design/40_制作与接入.md','proof/40_复验说明.md','proof/40_回传和恢复.md',
                 'proof/40_失败修复.md','licenses/40_素材与使用范围.md'):
        require(name in index,f'缺件 {name}')
    for name in index:
        p=base/name
        if p.suffix not in {'.gd','.gdshader','.tscn','.godot','.py','.ps1','.md','.json','.csv','.log','.txt'}:continue
        text=p.read_text(encoding='utf-8-sig')
        require(not re.search(r'(?i)[a-z]:[/\\]+users[/\\]|/home/[a-z0-9_]{2,}/|/Users/[\w\u4e00-\u9fff]{2,}/',text),'存在个人目录 '+name)
        if name.startswith('project/districts/'):
            require('class_name ' not in text and 'user://' not in text and 'res://demo/' not in text and 'res://tests/' not in text,
                    '运行模块出现非本区引用 '+name)
            for path in re.findall(r'res://[^"\s\']+',text):
                require(path.startswith(ENTRY.rsplit('/',1)[0]+'/'),'超出模块资源范围 '+name)
    app=(base/'project/project.godot').read_text(encoding='utf8')
    require('[autoload]' not in app and 'renderer/rendering_method="gl_compatibility"' in app,'独立工程配置')
    require(not any('40_approved/' in n for n in index),'隔离测试对象误入交件')
    assets=load(base/'licenses/40_assets.json')
    stats=assets['统计']
    require(assets['版本']==VERSION and assets['制作组']==OWNER and stats['自制唯一原件']==63 and stats['外部素材入包']==0,'素材清册异常')
    shapes=load(base/'sources/design/40_geometry.json')
    instances=load(base/'proof/40_instances.json')['原件']
    seen=set()
    for asset in assets['原件']:
        original=asset['来源']
        require(original in index,'台账所指原件缺失 '+original)
        if asset['类别']=='模型':
            key=asset['编号']
            digest=asset['运行近档几何sha256']
            require(asset['实例数']==instances[key]>0 and digest==shapes[key]['high'] and asset['运行远档几何sha256']==shapes[key]['low'],'模型台账与证据不一致 '+key)
        else:
            digest=asset['sha256']
            require(digest==index[original]['sha256'],'纹理或声音与台账不一致 '+original)
        require(digest not in seen,'原件重复 '+asset['编号'])
        seen.add(digest)
    require(len(seen)==stats['自制唯一原件'] and sum(instances.values())==stats['模型实例仅供核对'],'原件去重或实例总数异常')
    return len(sent)

def rows(base,name):
    with (base/'proof'/name).open(encoding='utf-8-sig',newline='') as source:
        return list(csv.DictReader(source))

def evidence(base):
    def log(name):
        text=(base/f'proof/logs/40_{name}.log').read_text(encoding='utf-8-sig')
        require(not re.search(r'(?im)^(?:SCRIPT ERROR|SHADER ERROR|WARNING|ERROR|FATAL):',text),'最新复测异常 '+name)
        return text
    result=log('verify')
    require('40_BLUECLOTH_VERIFY_OK' in result and '40 验收缺陷 []' in result,'无完整统一验收')
    require('11 份引擎声音资源' in log('import'),'缺声音导入回读')
    require('原命令导入返回 0，生成 11 份声音资源' in log('direct_import'),'原命令导入未完成')
    direct=log('direct_verify')
    require('40_BLUECLOTH_VERIFY_OK' in direct and '40 原命令独立复验退出 0' in direct,'原命令独立复验未完成')
    require('40 独立演示就绪' in log('guest_headless'),'缺独立演示检查')
    require('无演示目录 true' in log('portable'),'缺移植检查')
    require('有效 79/79' in log('camera_plan'),'机位检查不完整')
    for probe,marker in [('market','40 市街缺陷 []'),('survey','接缝异常 []'),('walk','40 实走缺陷 []'),('playtest','40 输入缺陷 []')]:
        require(marker in log(probe),'单项复跑未确认 '+probe)
    for marker in ['立柱承托 28/28，桥下净空 28/28','三层边界射线 1536/1536','交互后离点 208 次，接线或箭头受阻 0',
                   '入户按最大俯角仰查瓦面 8/8','40 D39_40 终点按键','40 D40_45 终点按键','40 导览布局 12 次']:
        require(marker in result,'未找到正式复测记录 '+marker)
    require('40 回读通过' in log('blender') and '伞帘形态键回读' in log('blender'),'缺 Blender 回读')
    require(result.count('主支路样点 750，越界 0，含西南两口')==3,'自动适配全图未覆盖三种视口')
    checked=log('sources')
    require('数据一致性异常 []' in checked,'缺母件与运行库解压回读')
    for rel in ('sources/masters/40_靛雨灯街_工坊.blend','project/districts/glass_deep/40_bluecloth/40_workshop.res'):
        require(hashlib.sha256((base/rel).read_bytes()).hexdigest() in checked,'回读后文件变更 '+rel)
    parts=re.findall(r'^40 分项 (\S+) 通过 耗时 (\d+) ms',result,re.M)
    require([r[0] for r in parts]==['器物','契约','晴雨','导览','街坊','实走','输入'],'缺分项验收')
    walk=re.search(r'去重水平下界 ([\d.]+) m \| 总移动 ([\d.]+) m \| 扫掠 (\d+) .*物理射线 (\d+) .*最大离面偏差 ([\d.]+) m',result)
    require(walk,'长路结果缺失')
    require(walk[0] in direct and walk[0] in log('walk'),'长路三轮结果不符')
    known=set()
    sums=defaultdict(float)
    for r in rows(base,'40_edges.csv'):
        a=tuple(round(float(r['起'+k]),2) for k in 'XYZ')
        b=tuple(round(float(r['终'+k]),2) for k in 'XYZ')
        token=tuple(sorted((a,b)))
        require(token not in known and a!=b,'发现重复或零长路段')
        known.add(token)
        value=float(r['去重水平下界米'])
        require(0<value<=min(float(r['正向实际米']),float(r['逆向实际米']))+.00001,'单段超过实测')
        sums[r['主支路']]+=value
    distance=sum(sums.values())
    require(len(sums)==7 and distance>=6000. and abs(distance-float(walk[1]))<.002,'实走里程复算错误')
    support=rows(base,'40_support.csv')
    require(len(support)==int(walk[4]) and max(float(q['绝对误差米']) for q in support)<.0001,'碰撞复核不符')
    interactions=rows(base,'40_street.csv')
    require(len(set(q['交互'] for q in interactions))==48,'街坊实走交互位数异常')
    require('D39_40/深度0/地坪[2]' in result and '40_bluecloth/lamps 缺字段' in result and '新场景读回' in result,'反例或读回缺失')
    retained='新档 40_trip_0000000003.json 第一本原样 true 未提交第二本原样 true'
    require(retained in result and retained in direct,'未证实隔离重启后保留旧记录、绕过未提交的第二本')
    cases=load(base/'proof/40_camera_plan.json')['机位']
    require(len(cases)==79 and not any('实绘' in q for q in cases),'无窗口机位记录混入实绘')
    require(all(1.528<q['视线高']<1.536 and q['岛内脚点']==cases[0]['岛内脚点'] for q in cases[:12]),'同地点样本不相符')
    require(len({(q['夜色'],q['下雨'],q['选项']['reverse']) for q in cases[:12]})==12,'缺少同地点晴雨或正逆光组合')
    peak=int(re.search(r'引擎静态内存峰值 (\d+) 字节',result)[1])
    tests=[
        {'name':'轻量导入','status':'通过','scope':'无窗口，仅 11 WAV','proof':'proof/logs/40_import.log'},
        {'name':'原命令复跑','status':'通过','scope':'干净副本直接执行指定两条无窗口命令','proof':'proof/logs/40_direct_verify.log'},
        {'name':'器物工坊','status':'通过','scope':'Blender 4.5.16 LTS 后台回读','proof':'proof/logs/40_blender.log'},
        {'name':'母件与材质场','status':'通过','scope':'逐块解压与原始通道复核','proof':'proof/logs/40_sources.log'},
        {'name':'独立演示','status':'通过','scope':'无窗口启动','proof':'proof/logs/40_guest_headless.log'},
        {'name':'可移植模块','status':'通过','scope':'无演示资源，重建与平移','proof':'proof/logs/40_portable.log'},
        {'name':'统一验收','status':'通过','scope':'Godot 4.8 headless / Dummy，项目配置 Compatibility',
         'parts_ms':{n:int(t) for n,t in parts},'static_peak_bytes':peak,'proof':'proof/logs/40_verify.log'},
        {'name':'接缝与回退','status':'通过','scope':'两口三剖面及宿主开闭，四向封岩 1536 次采样。西口 1 毫米偏差与存档缺字段均定位并恢复。中断提交及副本名干扰复验后，旧记录和未提交档均保留。','proof':'proof/logs/40_verify.log'},
        {'name':'岸台与镜头','status':'通过','scope':'岸柱与下层净空 28 组，八处瓦面碰撞，离点接线与箭头 208 次。','proof':'proof/logs/40_verify.log'},
        {'name':'双向步行','status':'通过','scope':'同一行走胶囊分步扫掠，含独立边口往返',
         'unique_min_m':round(distance,3),'total_m':float(walk[2]),'sweeps':int(walk[3]),'edges':len(known),'rays_ground':len(support),
         'segments_m':{n:round(t,3) for n,t in sums.items()},'proof':'proof/40_edges.csv'},
        {'name':'三街实物操作','status':'通过','scope':'引擎事件，48 个街坊操作位置','proof':'proof/40_street.csv'},
        {'name':'送餐与返程','status':'通过','scope':'引擎输入驱动短委托、回礼、存退重进。外口实走后按键回标。未接真人设备。','proof':'proof/logs/40_playtest.log'},
        {'name':'机位预检','status':'通过','scope':'79 个可站立机位，无图像与 GPU 采样','proof':'proof/40_camera_plan.json'}]
    return tests

def zip_payload(base,items):
    store=BytesIO()
    with zipfile.ZipFile(store,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for item in items:
            path=item['path']
            data=(base/path).read_bytes()
            require(record(path,data)==item,'封包过程文件变化 '+path)
            info=zipfile.ZipInfo(path,(2026,12,27,0,0,0))
            info.create_system=3
            info.external_attr=0o100644<<16
            z.writestr(info,data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    return store.getvalue()

def recover(base,ready,dest=None):
    require((ready['contract'],ready['owner'],ready['version'],ready['entry'],ready['depends_on'],ready['volumes'])==(CONTRACT,OWNER,VERSION,ENTRY,[],RECEIPT),'交件身份不符')
    receipt=inside(base,base/RECEIPT)
    parts=load(receipt)
    index={item['path']:item for item in ready['files']}
    require(len(ready['files'])==len({n.casefold() for n in index}),'清单重名')
    for name in index:validate_name(name)
    require(record(RECEIPT,receipt.read_bytes())==index[RECEIPT],'分卷回执摘要不符')
    require((parts['contract'],parts['owner'],parts['version'],parts['part_size'])==(CONTRACT,OWNER,VERSION,CHUNK),'回执身份不符')
    require(len(parts['parts'])==len([n for n in index if n.startswith(VOLUMES)])>0,'分卷数量不符')
    package=BytesIO()
    for seq,item in enumerate(parts['parts'],1):
        name=item['path']
        require(name==VOLUMES+f'40_bluecloth_{VERSION}.zip.{seq:03d}','卷序或卷名错误')
        path=inside(base,base/name)
        require(path.is_file() and not path.is_symlink(),'缺分卷 '+name)
        require(path.stat().st_size<=CHUNK,'卷尺寸异常 '+name)
        raw=path.read_bytes()
        require(record(name,raw)==item==index[name],'分卷校验错误 '+name)
        package.write(raw)
    require(record(parts['archive']['path'],package.getvalue())==parts['archive'],'合卷摘要不符')
    primary={n:r for n,r in index.items() if n!=RECEIPT and not n.startswith(VOLUMES)}
    require(len(primary)==parts['primary_files'],'主件数量不符')
    package.seek(0)
    with zipfile.ZipFile(package) as z:
        require(len(z.namelist())==len(primary) and set(z.namelist())==set(primary),'压缩内容清单不符')
        for item in z.infolist():
            name=item.filename
            validate_name(name)
            require(item.file_size==primary[name]['bytes'] and item.file_size<100*1024*1024,'压缩项字节异常')
            data=z.read(item)
            require(record(name,data)==primary[name],'合卷回读内容不符 '+name)
            if dest:
                file=inside(dest,dest/name)
                file.parent.mkdir(parents=True,exist_ok=True)
                with file.open('xb') as f:f.write(data)
    if dest:
        for item in chain(parts['parts'],[index[RECEIPT]]):
            name=item['path']
            validate_name(name)
            file=inside(dest,dest/name)
            file.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(inside(base,base/name),file)
        shutil.copyfile(base/'ready.json',dest/'ready.json')
    return len(primary),len(parts['parts'])

def check(base):
    ready=load(base/'ready.json')
    require((ready['contract'],ready['owner'],ready['version'],ready['entry'],ready['depends_on'])==(CONTRACT,OWNER,VERSION,ENTRY,[]),'交件身份不符')
    disk=catalog(base)
    require(disk==ready['files'],'交件文件名、字节或摘要不符')
    actual={f.relative_to(base).as_posix() for f in base.rglob('*') if f.is_file() and '.local' not in f.relative_to(base).parts}
    require(actual=={r['path'] for r in disk}|{'ready.json'},'出现未列入清单的正式文件')
    tested=validate_files(base,disk)
    require(evidence(base)==ready['tests'] and ready['pending']==PENDING,'复测摘要与实证不同')
    require(ready['asset_counts']==load(base/'licenses/40_assets.json')['统计'],'统计与台账不符')
    payload,volumes=recover(base,ready)
    print(f"40 {VERSION} 通过，清单 {len(disk)} 文件，{sum(i['bytes'] for i in disk)} 字节，送测工程 {tested} 项，{volumes} 卷重组回读 {payload} 项")
    print('40 ready.json SHA-256',hashlib.sha256((base/'ready.json').read_bytes()).hexdigest())

def failures_in_copy(stage,manifest):
    """只破坏一次性副本的首卷。绝不改动交件与真实素材。"""
    probe=inside(ROOT,ROOT/'.local'/('vol_test_'+uuid.uuid4().hex))
    (probe/VOLUMES).mkdir(parents=True)
    shutil.copyfile(stage/RECEIPT,probe/RECEIPT)
    name=load(stage/RECEIPT)['parts'][0]['path']
    for reason in ('缺分卷','分卷校验错误'):
        if reason=='分卷校验错误':
            changed=bytearray((stage/name).read_bytes())
            changed[len(changed)//2]^=1
            (probe/name).write_bytes(changed)
        try:
            recover(probe,manifest)
        except ValueError as ex:
            require(str(ex)==reason+' '+name,'出现意外防错结果 '+str(ex))
            print('40 反例拒收',ex)
        else:
            raise ValueError('未识别损坏分卷 '+name)
    payload,volumes=recover(stage,manifest)
    print(f'40 未损坏副本 {volumes} 卷完整回读，逐项比对通过，主件 {payload} 项')

def build(preview):
    require(ROOT.name==OWNER and not (ROOT/'ready.json').exists(),'只在本组制作根封包')
    final=inside(ROOT,ROOT/'handoff'/VERSION)
    require(preview or not final.exists(),'固定版已存在，请保留原版')
    stage=inside(ROOT,ROOT/'.local'/('seal_'+uuid.uuid4().hex))
    stage.mkdir(parents=True)
    for name,source in content(ROOT):
        if name==RECEIPT or name.startswith(VOLUMES):continue
        target=inside(stage,stage/name)
        target.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(source,target)
    primary=catalog(stage)
    validate_files(stage,primary)
    tests=evidence(stage)
    bundle=zip_payload(stage,primary)
    parts=[]
    (stage/VOLUMES).mkdir(parents=True)
    for i,offset in enumerate(range(0,len(bundle),CHUNK),1):
        name=VOLUMES+f'40_bluecloth_{VERSION}.zip.{i:03d}'
        (stage/name).write_bytes(bundle[offset:offset+CHUNK])
        parts.append(record(name,(stage/name).read_bytes()))
    receipt={'contract':CONTRACT,'owner':OWNER,'version':VERSION,'part_size':CHUNK,
        'archive':record(f'40_bluecloth_{VERSION}.zip',bundle),'parts':parts,'primary_files':len(primary),
        'coverage':'四目录主件。分卷、回执、ready.json 不递归写进压缩包。按序合卷后核对全卷、ZIP 校验值和每项 SHA-256。'}
    save(stage/RECEIPT,receipt)
    manifest={'contract':CONTRACT,'owner':OWNER,'version':VERSION,'entry':ENTRY,'depends_on':[],
              'files':catalog(stage),'tests':tests,'pending':PENDING,
              'asset_counts':load(stage/'licenses/40_assets.json')['统计'],'volumes':RECEIPT}
    recover(stage,manifest)
    save(stage/'ready.json',manifest)
    check(stage)
    if preview:
        failures_in_copy(stage,manifest)
        print('40 暂存复核目录',stage.relative_to(ROOT).as_posix())
        return
    final.mkdir(parents=True,exist_ok=False)
    for item in manifest['files']:
        name=item['path']
        target=inside(final,final/name)
        target.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(stage/name,target)
    require(catalog(final)==manifest['files'],'写入后清单不一致')
    recover(final,manifest)
    save(final/'ready.json',manifest)
    check(final)
    print('40 固定交件',final.relative_to(ROOT).as_posix())

if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('mode',choices=('preview','build','audit','restore'),nargs='?',default='audit')
    mode=ap.parse_args().mode
    if mode in ('preview','build'):
        build(mode=='preview')
    else:
        package=ROOT if (ROOT/'ready.json').is_file() else inside(ROOT,ROOT/'handoff'/VERSION)
        if mode=='restore':
            destination=inside(WORKSPACE,WORKSPACE/'.local'/('restored_'+uuid.uuid4().hex))
            destination.mkdir(parents=True)
            recover(package,load(package/'ready.json'),destination)
            check(destination)
            print('40 已从分卷恢复到',destination.relative_to(WORKSPACE).as_posix())
        else:check(package)
