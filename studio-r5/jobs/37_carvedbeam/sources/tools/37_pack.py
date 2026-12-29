"""固定版本备卷与交付。先复原到空目录，再用主控脚本验证，最后一次写入 ready.json。"""
import importlib.util,sys,os,re,json
from pathlib import Path
from zipfile import ZipFile,ZipInfo,ZIP_DEFLATED,ZIP_STORED

spec=importlib.util.spec_from_file_location('readback37',Path(__file__).with_name('37_restore.py'))
r=importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)
root=r.HERE
require=r.require
require(root.name==r.OWNER and (root/'R5_START.md').is_file(),'仅限本组开工目录')
destination=root/'handoff'/r.VERSION
private=root/'_local'
for p in (destination,private):
    require(p.resolve().is_relative_to(root.resolve()),'工作目录越界')
require(not destination.exists(),'本版本已存在，禁止覆盖')
MARKER=private/'37_delivery_stage.json'
SIZE=24*1024*1024
ALLOWED={'.gd','.gdshader','.uid','.tscn','.godot','.json','.tex37','.m37','.pcm37','.md','.csv','.log',
    '.txt','.png','.py','.ps1','.blend'}
privacy=[str(root).encode(),root.as_posix().encode(),str(Path.home()).encode(),str(root).encode('utf-16le'),
         str(Path.home()).encode('utf-16le'),str(Path.home()).replace('\\','/').encode()]

def audit(path,b):
    r.validate_path(path)
    require(b and not any(p in b for p in privacy if len(p)>8),'空文件或本机路径 '+path)
    ext=Path(path).suffix
    require(ext in ALLOWED,'未登记扩展名 '+path)
    if ext in ('.png','.tex37','.m37','.pcm37','.blend'):return
    text=b.decode('utf-8-sig')
    require(not re.search(r'(?<![A-Za-z])[a-zA-Z]:[\\/](?!/)|[\\/]Users[\\/][^\\/]+[\\/]',text),'本机路径 '+path)
    if path.startswith('project/'):
        require('user:/' not in text and 'class_name ' not in text and 'autoload]' not in text,'项目全局依赖 '+path)
        for resource in re.findall(r'res://([^"\s]+)',text):
            require(resource.startswith(('districts/glass_deep/37_carvedbeam/','demo/','tests/')),'其他区域依赖 '+path)
    if ext in ('.log','.txt'):
        require(not re.search(r'SCRIPT ERROR|Traceback|ERROR:|✘',text),path+' 存在错误')

def scan():
    payload=[]
    for folder in r.FOLDERS:
        require((root/folder).is_dir(),folder)
        for current,subdirs,files in os.walk(root/folder,followlinks=False):
            current=Path(current)
            subdirs[:]=sorted(k for k in subdirs if k not in ['__pycache__','.godot'] and not k.startswith('.37_'))
            for k in subdirs:
                q=current/k
                require(not q.is_symlink() and q.resolve().is_relative_to(root),'目录越界')
            for f in sorted(files):
                if f.endswith(('.pyc','.blend1','.tmp')) or f.startswith('.'):continue
                q=current/f
                require(q.resolve().is_relative_to(root) and not q.is_symlink(),'文件越界')
                name=q.relative_to(root).as_posix()
                data=q.read_bytes()
                audit(name,data)
                payload.append(r.row(name,data))
    require('project/project.godot' in {q['path'] for q in payload},'项目入口缺失')
    return sorted(payload,key=lambda k:k['path'])

def results():
    report=lambda name:r.js(root/'proof'/('37_'+name+'.json'))
    core=report('report')
    live=report('live')
    edges=report('edges')
    walk=report('track_readback')
    cams=report('cameras')
    runs=report('retest')
    craft=report('assembly')
    g=report('geometry')
    exchange=report('exchange')
    light=report('shadow_paths')
    require(core['owner']==r.OWNER and not core['failures'] and len(core['checks'])==30,'主验收未通过')
    require(core['mode']=='gl_compatibility' and core['display']=='headless' and not core['floor_mismatch'],'模式或地面异常')
    require(len(edges['checks'])==15 and not edges['errors'] and live['ok'] and live['stage']==4,'临界与实走失败')
    require(walk['distinct_m']>=6000 and walk['agrees_with_engine'] and walk['sha256']==r.digest((root/'proof'/'37_path_trace.csv').read_bytes()),'轨迹证据失败')
    require(not cams['errors'] and len(cams['positions'])==24 and cams['pictures']==0,'机位或取证范围错误')
    require(not craft['errors'] and exchange['files']==294 and g['forms']['masters']==98,'装配或母版回转问题')
    require(runs['source_checks'] and len(runs['tests'])==18 and all(not t['exit'] for t in runs['tests']),'缺正式复跑记录')
    return {'engine':core['engine'],'mode':core['mode'],'headless':True,'commands_passed':len(runs['tests']),
        'verify':len(core['checks']),'edges':len(edges['checks']),'physics_events':core['input_events'],
        'fixed_steps':core['fixed_steps'],'physical_floor_samples':core['floor_ray_samples'],'floor_mismatch':core['floor_mismatch'],
        'doorways':len(core['details']['rooms']['doors']),'enterable_buildings':core['details']['rooms']['stories'],
        'three_floor_houses':core['details']['rooms']['flights']//2,'studios':len(core['details']['studios']['visits']),
        'main_distinct_m':walk['main_distinct_m'],'all_routes_distinct_m':walk['distinct_m'],
        'actual_path_samples':walk['actual_samples'],'continuous_input_m':round(live['travel_metres'],3),
        'live_callbacks':live['physics_callbacks'],'seam_fault':core['details']['seams']['counterexample'],
        'repaired':core['details']['seams']['restored'],'bad_save':core['details']['save']['schema_failure'],
        'wall_probes':light['wall_samples'],'assembly_probes':sum(craft['checks'].values()),
        'camera_positions':len(cams['positions']),'actual_pictures':0,'blender_version':exchange['blender'],
        'master_exchange_files':exchange['files'],'source_log':'proof/37_retest.json','walk_report':'proof/37_report.json'}

def prepare():
    files=scan()
    tests=results()
    group=r.new_restore(root,'37_work')
    pieces=group/'parts'
    pieces.mkdir(parents=True)
    archive=group/'37_body.zip'
    with ZipFile(archive,'x',allowZip64=True) as writer:
        for item in files:
            path=item['path']
            source=(root/path).read_bytes()
            require(r.row(path,source)==item,'备卷期间变动 '+path)
            entry=ZipInfo(path,date_time=(2026,12,27,0,0,0))
            entry.create_system=3
            entry.external_attr=0o100644<<16
            method=ZIP_STORED if Path(path).suffix in ('.tex37','.png','.m37') else ZIP_DEFLATED
            writer.writestr(entry,source,compress_type=method,compresslevel=5 if method==ZIP_DEFLATED else None)
    chunks=[]
    with archive.open('rb') as fp:
        while data:=fp.read(SIZE):
            name=f'37_{r.VERSION}.zip.{len(chunks)+1:03d}'
            r.write(pieces/name,data)
            chunks.append(r.row(name,data))
    index=dict(owner=r.OWNER,version=r.VERSION,contract=r.CONTRACT,format='ZIP 二进制顺序分卷，逐卷合并后按 CRC32 和 SHA-256 复核',
               zip_sha256=r.digest(archive.read_bytes()),zip_bytes=archive.stat().st_size,part_bytes=SIZE,parts=chunks,payload=files)
    r.write(pieces/r.INDEX,r.as_json(index))
    evidence=r.from_parts(pieces,r.js(pieces/r.INDEX),group/'copy',True)
    r.write(pieces/'37_readback.json',r.as_json(evidence))
    MARKER.write_bytes(r.as_json({'group':group.name,'tests':tests,'index_sha256':r.digest((pieces/r.INDEX).read_bytes())}))
    print('37 已完成备卷、重组及单字节损坏反例',evidence)
    print('37 复跑副本位于 _local/'+group.name+'/copy')

def seal():
    pending=r.js(MARKER)
    group=private/pending['group']
    require(group.resolve().is_relative_to(private.resolve()) and group.name.startswith('37_work_'),'暂存目录异常')
    pieces=group/'parts'
    require(r.digest((pieces/r.INDEX).read_bytes())==pending['index_sha256'],'分卷目录已变更')
    index=r.js(pieces/r.INDEX)
    files=scan()
    require(files==index['payload'] and results()==pending['tests'],'备卷后存在修改，请重新备卷')
    repeated=r.from_parts(pieces,index,None,True)
    require(repeated['checked_files']==len(files),'分卷回读不完整')
    copy=group/'copy'
    for item in files:
        path=item['path']
        require(r.row(path,(copy/path).read_bytes())==item,'复跑改写了有效载荷 '+path)
    output=copy/'project'/'tests'/'.37_output'
    clean=r.js(output/'37_report.json')
    edges=r.js(output/'37_edges.json')
    live=r.js(output/'37_live.json')
    cameras=r.js(output/'37_cameras.json')
    require(len(clean['checks'])==30 and not clean['failures'] and not clean['floor_mismatch'] and not edges['errors'],'还原验证失败')
    require(live['ok'] and not cameras['errors'] and cameras['pictures']==0,'还原原生回调或机位失败')
    require(clean['details']['paths']['distinct_m']==pending['tests']['all_routes_distinct_m'],'还原后去重里程不符')
    meta=r.js(pieces/'37_clean.json')
    require(len(meta['runs'])==6 and all(c['exit']==0 for c in meta['runs']),'还原命令未完成')
    for path in sorted(pieces.iterdir()):
        name=r.VOLUME_ROOT+'/'+path.name
        data=path.read_bytes()
        if not re.match(r'^37_R5\.37\.1\.zip\.\d{3}$',path.name):audit(name,data)
        files.append(r.row(name,data))
    files.sort(key=lambda a:a['path'])
    r.checked_files(files)
    manifest=dict(contract=r.CONTRACT,owner=r.OWNER,version=r.VERSION,entry=r.ENTRY,depends_on=[],
        independent_run='res://demo/37_guest.tscn',status='独立制作与无窗口复测完成，待总控实机验收',
        files=files,tests={**pending['tests'],'restored_copy_commands':len(meta['runs']),
            'restored_copy_log':'proof/volumes/37_clean.json','archive_readback':'proof/volumes/37_readback.json'},
        assets=r.js(root/'licenses'/'37_assets.json')['counts'],
        volumes={'index':'proof/volumes/37_index.json','parts':len(index['parts']),'archive_sha256':index['zip_sha256']},
        pending=['总控按排期用 Compatibility 实际编译、手玩、采集对照图和帧时间，检查墙面高光、漏光、遮脸与栏杆闪烁。',
                 '接获已授权角色后复核骨骼、脚底与掌心、饭匣接触、表情、昼夜及逆光。未含人体。',
                 '实体手柄、移动真机多指、系统中文字形与手机外放待验。未实测 4.7.2。',
                 '重型导入、烘焙、总装、邻区互接、收件、正式存档接线、导出和发布均未执行。'])
    require(not destination.exists(),'版本冲突')
    destination.mkdir(parents=True)
    for item in files:
        name=item['path']
        source=pieces/Path(name).name if name.startswith(r.VOLUME_ROOT+'/') else root/name
        data=source.read_bytes()
        require(r.row(name,data)==item,'写入前变化 '+name)
        r.write(destination/name,data)
        require(r.row(name,(destination/name).read_bytes())==item,'写入后变化 '+name)
    # ready.json 是版本目录中的最后一次写入。之后只读复核。
    r.write(destination/'ready.json',r.as_json(manifest))
    n,count=r.verify_directory(destination,r.js(destination/'ready.json'))
    print('37 版本已封存',r.VERSION,n,'项，共',count,'字节。清单 SHA-256',r.digest((destination/'ready.json').read_bytes()))

if __name__=='__main__':
    if sys.argv[1:]==['--prepare']:prepare()
    elif sys.argv[1:]==['--seal']:seal()
    elif sys.argv[1:]==['--audit']:print('37 候选文件',len(scan()),'，主验收',results()['verify'])
    else:raise SystemExit('参数为 --audit、--prepare 或 --seal')
