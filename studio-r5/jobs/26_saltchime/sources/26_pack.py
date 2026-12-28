"""26 组固定版归档。先建候选并解回，再独立运行 26_verify.ps1，最后封存。"""
from pathlib import Path
import argparse,importlib.util,io,json,re,shutil,tempfile,zipfile

HOME=Path(__file__).resolve().parent.parent
reader=importlib.util.spec_from_file_location('readback',HOME/'sources/26_restore.py')
restore=importlib.util.module_from_spec(reader)
reader.loader.exec_module(restore)
VERSION=restore.VERSION
OWNER=restore.GROUP
require=restore.require
sha=restore.digest
SPOOL=HOME/'.local'/'validation'
TARGET=HOME/'handoff'/VERSION
PART_SIZE=10*1024*1024
LOCAL='project/districts/glass_deep/26_saltchime'
PREFIX='26_'+VERSION+'.zip.'

def save(path,obj):
    with path.open('x',encoding='utf-8',newline='\n') as f:
        f.write(json.dumps(obj,ensure_ascii=False,indent=2)+'\n')

def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))

def tree_safety(path):
    require(path.resolve().is_relative_to(HOME) and not path.is_symlink(),'越界或链接 '+path.name)

def transfer(frm,to):
    tree_safety(frm)
    tree_safety(to)
    require(not to.exists(),'目标存在 '+to.name)
    to.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(frm,to)
    require(sha(frm.read_bytes())==sha(to.read_bytes()),'复制校验失败 '+frm.name)

def scan(root):
    stats={'文本':0,'Blender母件':0,'运行库':0,'着色器':0,'运行与演示脚本':0,'测试脚本':0}
    for row in restore.collect(root,core=True):
        name=row['path']
        p=root/name
        b=p.read_bytes()
        require(b,'空文件 '+name)
        if p.suffix=='.blend':
            require(b.startswith(b'BLENDER') and b'\\Users\\' not in b and b'AppData' not in b and b'.worktrees' not in b,'母件格式或路径残留')
            stats['Blender母件']+=1
        elif p.suffix=='.bin':
            with zipfile.ZipFile(p) as z:
                require(z.testzip() is None,'运行库读取错误')
                require(all(':' not in k and '..' not in k for k in z.namelist()),'压缩路径错误')
            stats['运行库']+=1
        else:
            text=b.decode('utf-8-sig')
            require(not re.search(r'(?i)\b[a-z]:[\\/]+(?:users|windows|program files)[\\/]+',text),'盘符或用户路径 '+name)
            require(not re.search(r'(?i)\b(?:access_token|api_key|password)\s*=',text),'发现不应交出的字段 '+name)
            if name.startswith('project/'):
                require('class_name ' not in text and '[autoload]' not in text,'共享全局名 '+name)
                for path in re.findall(r'res://([^"\'\s]+)',text):
                    require(path.startswith(('districts/glass_deep/26_saltchime/','demo/','tests/','.salt26/','.salt26_tests/')),'跨区路径 '+name+' '+path)
                if name.startswith(LOCAL+'/'):
                    require('res://demo' not in text and 'res://tests' not in text and 'user://' not in text,'模块反向依赖 '+name)
                if name.endswith('.gd'): stats['测试脚本' if name.startswith('project/tests/') else '运行与演示脚本']+=1
                if name.endswith('.gdshader'): stats['着色器']+=1
            stats['文本']+=1
    require(stats['Blender母件']==1 and stats['运行库']==2 and stats['着色器']==2 and stats['运行与演示脚本']==11,'文件组别缺失')
    return stats

def choose(root):
    for folder,extensions in [
            ('project',{'.gd','.uid','.tscn','.gdshader','.bin','.godot'}),
            ('sources',{'.blend','.py','.ps1','.md'}),
            ('licenses',{'.md','.json'}),
            ('proof',{'.md','.json','.txt'})]:
        source=HOME/folder
        for p in sorted(source.rglob('*')):
            if not p.is_file():continue
            name=p.relative_to(HOME)
            if any(k.startswith('.') or k=='__pycache__' for k in name.parts):continue
            if p.suffix not in extensions:continue
            if name.as_posix().startswith(('proof/分卷/','proof/复原实测/')):continue
            if p.suffix=='.godot' and p.name!='project.godot':continue
            transfer(p,root/name)
    transfer(HOME/'R5_START.md',root/'proof/26_开工页.md')
    transfer(HOME/'research/26_实作依据.md',root/'sources/资料/26_实作依据.md')

def evidence(root,proof):
    steps=read(proof/'26_执行记录.json')
    require(len(steps)==14 and all(r['退出码']==0 and (proof/r['记录']).is_file() for r in steps),'缺正式复跑')
    logs={}
    for title in ['主验收','同机位','跨页短程','无窗口量测','静默混音','独立启动','轻装启动','项目扫描','母件回读']:
        text=(proof/('26_'+title+'.txt')).read_text(encoding='utf-8-sig')
        require(not re.search('SCRIPT ERROR|ERROR:|WARNING:|WinError|Traceback',text),title+' 有警告或错误')
        logs[title]=text
    required=['盐灶 · 351 项断言','接口与边界 · 930 项断言','双槽与跨层 · 38 项断言','实走汇总 · 总 20578.43 m',
        '9690.89 m','晒池与工位 · 596 项断言','手札去重位图 4095','同一实例两次离树','0.001 m','ponds/0/mark',
        '演示、听音与输入 · 73 项断言，失败 0','26_saltchime 结束 · 失败 0 · 全量无窗口']
    for field in required:require(field in logs['主验收'],'未见本批标志 '+field)
    require('75 项断言，失败 0' in logs['静默混音'] and '静默设备混音进度' in logs['静默混音'],'混音记录缺失')
    require('入口来源 新旅' in logs['独立启动'] and '轻装 true' in logs['轻装启动'],'新档启动缺失')
    require('84 组 · 几何视线 226 · 照片 0 · 角色接地机位 0 · 失败 0' in logs['同机位'],'机位记录错误')
    require('跨页无窗口短程 · 5372 步 · 886.56 m · 地址 2 · 失败 0' in logs['跨页短程'],'跨页记录错误')
    require('无窗口量测结束 · 失败 0' in logs['无窗口量测'],'量测记录错误')
    for item in read(proof/'26_独立复建.json')['复建']:
        require(item['重建SHA256']==item['现用SHA256']==sha((root/LOCAL/item['库']).read_bytes()),'复建后库不匹配')
    require(read(root/'proof/26_Blender回读.json')['运行库摘要']==sha((root/LOCAL/'26_vault.bin').read_bytes()),'母件过时')
    require(read(proof/'26_运行库反读.json')['异常']==[] and read(proof/'26_承托接触.json')['异常']==[],'几何异常')
    return len(steps)

def volumes(root):
    payload=restore.collect(root)
    blob=io.BytesIO()
    with zipfile.ZipFile(blob,'w') as z:
        for row in payload:
            name=row['path']
            entry=zipfile.ZipInfo(name,(2026,12,27,0,0,0))
            entry.create_system=0
            method=zipfile.ZIP_STORED if name.endswith('.bin') else zipfile.ZIP_DEFLATED
            z.writestr(entry,(root/name).read_bytes(),compress_type=method,compresslevel=5 if method else None)
    index=root/restore.INDEX
    index.parent.mkdir(exist_ok=False,parents=True)
    full=blob.getbuffer()
    rows=[]
    for j,start in enumerate(range(0,len(full),PART_SIZE),1):
        path='proof/分卷/'+PREFIX+'%03d'%j
        chunk=full[start:start+PART_SIZE]
        with (root/path).open('xb') as f:f.write(chunk)
        rows.append({'path':path,'bytes':len(chunk),'sha256':sha(chunk)})
    save(index,{'contract':'GT-D1.0','version':VERSION,'owner':OWNER,'format':'ZIP 连续字节分卷','part_bytes':PART_SIZE,
        'bytes':len(full),'sha256':sha(full),'parts':rows,'payload':payload})

def prepare():
    tree_safety(SPOOL)
    SPOOL.mkdir(exist_ok=True,parents=True)
    candidate=Path(tempfile.mkdtemp(prefix='candidate26_',dir=SPOOL))
    root=candidate/VERSION
    choose(root)
    stats=scan(root)
    evidence(root,root/'proof/实测')
    volumes(root)
    replay=candidate/'replay'
    replay.mkdir()
    audit=restore.verify_volumes(root,replay,True)
    broken=candidate/'corrupt'
    transfer(root/restore.INDEX,broken/restore.INDEX)
    first=read(root/restore.INDEX)['parts'][0]['path']
    damage=bytearray((root/first).read_bytes())
    damage[len(damage)//2]^=1
    (broken/first).write_bytes(damage)
    try:
        restore.verify_volumes(broken)
    except ValueError as err:
        require('分卷损坏' in str(err),'损坏样本定位错误')
        audit['临时首卷中点一位翻转确认拒收']=str(err)
    else: raise ValueError('损坏样本未被拒绝')
    save(root/'proof/分卷/26_回读.json',{'检查':audit,'源文件扫描':stats})
    print(json.dumps({'候选':candidate.name,'扫描':stats,'还原':audit},ensure_ascii=False,indent=2))

def seal(token):
    require(re.fullmatch('candidate26_[a-zA-Z0-9_-]+',token) is not None,'目录标识无效')
    candidate=SPOOL/token
    tree_safety(candidate)
    root=candidate/VERSION
    replay=candidate/'replay'
    proof=replay/'proof/实测'
    volume_check=restore.verify_volumes(root,compare=True)
    scan(root)
    evidence(root,root/'proof/实测')
    checks=evidence(replay,proof)
    for entry in read(root/restore.INDEX)['payload']:
        if entry['path'].startswith(('project/','sources/','licenses/')):
            require(sha((replay/entry['path']).read_bytes())==entry['sha256'],'复跑改写核心文件 '+entry['path'])
    for p in sorted(proof.iterdir()):
        if p.is_file() and p.suffix in ('.txt','.json'):
            transfer(p,root/'proof/复原实测'/p.name)
    results=[
        {'name':'分卷回读与无缓存复原','status':'passed','parts':volume_check['分卷数'],'evidence':'proof/分卷/26_回读.json'},
        {'name':'复原副本独立复测','status':'passed','steps':checks,'evidence':'proof/复原实测/26_执行记录.json'},
        {'name':'双档启动和轻量项目扫描','status':'passed','evidence':'proof/实测/26_执行记录.json'},
        {'name':'接口、接缝注错与恢复、盐水账、仓满、读档、实走','status':'passed','unique_metres':9690.89,
         'total_metres':20578.43,'evidence':'proof/复原实测/26_主验收.txt'},
        {'name':'三档横屏布局与几何视线','status':'passed','scope':'无窗口几何','shots':0,'rays':226,'evidence':'proof/复原实测/26_同机位.json'},
        {'name':'无窗口 CPU 与静态内存','status':'passed','scope':'不含 GPU','evidence':'proof/复原实测/26_无窗口量测.json'},
        {'name':'两档跨地址桥头往返','status':'passed','scope':'无窗口短程','evidence':'proof/复原实测/26_跨页短程.json'},
        {'name':'输入与静默设备混音','status':'passed','evidence':'proof/复原实测/26_静默混音.txt'},
        {'name':'运行库与母件反读、空目录重建','status':'passed','evidence':'proof/复原实测/26_独立复建.json'},
        {'name':'物件承托与吃水','status':'passed','evidence':'proof/复原实测/26_承托接触.json'}]
    pending=['总控排期后实渲远中近、明暗、转角、昼夜和高低档对照，确认白盐亮度、着色器编译、帧时、显存及 GPU 长测',
        '缺获准人体与骨骼，第三人称人物外观、动作、逆光与接触对照待接验',
        '真机触控、手机外放、实际键鼠与手柄手感及长时试听待验',
        'Godot 4.7.2、导出包、宿主正式集成、邻区实接、总控收件和发布均未验']
    ready={'contract':'GT-D1.0','owner':OWNER,'version':VERSION,'entry':restore.ENTRY,'depends_on':[],
        'files':restore.collect(root),'tests':results,'pending':pending,'engine':'4.8.stable.official.6b1d9928d',
        'source_tool':'Blender 4.5.16 LTS 3f6797307da5','parts':restore.INDEX,'guide':'sources/26_试玩与接入.md',
        'stage':'独立无窗口复验完成，待总控图形与角色验证',
        'assets':{'original_form_groups':42,'mesh_payloads':168,'placements':1241,'audio_tracks':14,'shaders':2,'third_party_included':0}}
    for test in results:require((root/test['evidence']).is_file(),'缺证明 '+test['name'])
    tree_safety(TARGET)
    require(not TARGET.exists(),'固定版本已存在，禁止覆盖')
    for row in ready['files']:transfer(root/row['path'],TARGET/row['path'])
    require(restore.collect(TARGET)==ready['files'],'交件目录复读不一致')
    save(TARGET/'ready.json',ready)
    receipt=restore.validate_tree(TARGET)
    require(restore.verify_volumes(TARGET,compare=True)==volume_check,'末次分卷不一致')
    print(json.dumps({'交件':'handoff/'+VERSION,'核对':receipt,'分卷':volume_check},ensure_ascii=False,indent=2))

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--prepare',action='store_true')
    group.add_argument('--seal',metavar='候选编号')
    args=parser.parse_args()
    require(HOME.name==OWNER and (HOME/'R5_START.md').is_file(),'仅可在本组制作根归档')
    require(not TARGET.exists(),'固定版本已存在，禁止覆盖')
    if args.prepare:prepare()
    else:seal(args.seal)
