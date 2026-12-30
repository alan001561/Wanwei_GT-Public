"""Build and verify the stand-alone character preview from the user's local 2.2.0 installation."""
from pathlib import Path, PurePosixPath
import ctypes, hashlib, shutil, sys, os, json, subprocess, time, re
ROOT=Path(__file__).resolve().parents[1]
WORK=Path(r'D:\AI项目工作区\万味山海-人物精修-试玩')
SOURCE=WORK.parent/'万味山海-本机试玩-2.2.0'
PLAY=WORK/'play'
PATCH=ROOT/'重制'/'成品'/'overlay'
GODOT='Godot_v4.8-stable_win64.exe'
ENGINE=WORK/'engine'/GODOT
ENGINE_SHA='8c7728414c31641c0ce9411dc0e00f2f06915890d7fbf94e63b6592379ee491c'
D_DEV=18358511434302266385
GB=1024**3

def check(condition,msg):
    if not condition: raise RuntimeError(msg)

def sha(p,algorithm='sha256'):
    with p.open('rb') as f: return hashlib.file_digest(f,algorithm).hexdigest()

def store(path,obj):
    path.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

def ensure_root(budget=0):
    check(WORK.is_dir() and WORK.resolve()==WORK and WORK.stat().st_dev==D_DEV,'D 盘工作目录不匹配')
    check(ctypes.windll.kernel32.GetDriveTypeW('D:\\')==3,'当前路径不在固定卷')
    check(ROOT.is_dir() and ROOT.stat().st_dev==339602925422837890 and ROOT.resolve()==ROOT,'请核对 E 盘交付位置')
    total,_,free=shutil.disk_usage(WORK)
    check(total==321056141312 and free>72*GB+budget,'D 盘身份或可用空间不符')
    if SOURCE.exists(): check(SOURCE.resolve()==SOURCE and SOURCE.stat().st_dev==D_DEV,'原始目录已变更')

def safe(base,rel):
    p=PurePosixPath(rel)
    check(bool(p.parts) and not p.is_absolute() and '..' not in p.parts and ':' not in rel and '\\' not in rel,'无效文件名 '+rel)
    f=base.joinpath(*p.parts)
    check(f.resolve()==f and f.is_relative_to(base),'外部重定向 '+str(f))
    return f

def source_table():
    table=json.loads((SOURCE/'play/ready.json').read_text(encoding='utf-8'))
    check(table['version']=='2.2.0' and len(table['files'])==1226,'请核对本机 2.2 试玩版')
    return table

def copy_exact(a,b):
    check(a.is_file() and a.resolve()==a and b.resolve()==b,'源或输出不是正常路径')
    if b.exists() and sha(a)==sha(b): return
    if b.exists(): check(b.is_file() and b.stat().st_nlink==1,'不覆盖链接')
    b.parent.mkdir(parents=True,exist_ok=True)
    with a.open('rb') as src,b.open('wb') as dst: shutil.copyfileobj(src,dst,512*1024)
    check(sha(b)==sha(a),'复制失败 '+str(b))

def stage():
    ensure_root(3*GB)
    check(not (WORK/'overlay.json').exists(),'本机已安装候选，不允许直接回退覆盖')
    raw=SOURCE/'play'
    table=source_table()
    check(sha(SOURCE/'engine'/GODOT)==ENGINE_SHA,'原引擎校验失败')
    copy_exact(SOURCE/'engine'/GODOT,ENGINE)
    (WORK/'engine'/'_sc_').touch()
    total=0
    for item in table['files']:
        src=safe(raw,item['path']); tgt=safe(PLAY,item['path'])
        check(src.stat().st_size==item['bytes'] and sha(src)==item['sha256'],'原件不匹配 '+item['path'])
        copy_exact(src,tgt)
        total+=item['bytes']
    copy_exact(raw/'ready.json',PLAY/'ready.json')
    for p in (raw/'.godot').rglob('*'):
        if not p.is_file() or 'editor' in p.relative_to(raw).parts: continue
        dst=safe(PLAY,p.relative_to(raw).as_posix()); copy_exact(p,dst); total+=p.stat().st_size
    print('BASE verified',len(table['files']),'sources,',total,'bytes including imported resources, engine hash ok',flush=True)
    store(WORK/'base.json',{'version':table['version'],'index':sha(raw/'ready.json'),'engine':ENGINE_SHA,'count':len(table['files']),'size':total})

def apply_overlay():
    ensure_root(GB)
    check(PATCH.is_dir() and PATCH.resolve()==PATCH,'没有可接入的角色目录')
    baseline=source_table(); index={x['path']:x for x in baseline['files']}
    check((WORK/'base.json').is_file() and sha(SOURCE/'play'/'ready.json')==json.loads((WORK/'base.json').read_text(encoding='utf-8'))['index'],'对照版本发生变化')
    inputs={}
    for p in sorted(PATCH.rglob('*')):
        if not p.is_file(): continue
        rel=p.relative_to(PATCH).as_posix()
        check(p.resolve()==p and rel.startswith('voyage/') and p.suffix.lower() in {'.glb','.gd','.gdshader','.tres','.uid','.import','.png','.webp','.res','.jpg'},'非角色内容 '+rel)
        check(not p.suffix.lower()=='.glb' or rel in index,'原清单不存在该人物 '+rel)
        inputs[rel]=p
    check('voyage/characters/zongzi.glb' in inputs or 'voyage/neighbors.gd' in inputs,'尚未获得本轮角色改动')
    changed={}
    prev=WORK/'overlay.json'
    if prev.exists():
        for rel in json.loads(prev.read_text(encoding='utf-8'))['files']:
            if rel not in inputs:
                check(rel in index,'前版自定义文件需要先核对 '+rel)
                copy_exact(safe(SOURCE/'play',rel),safe(PLAY,rel))
    for rel,p in inputs.items():
        target=safe(PLAY,rel); copy_exact(p,target)
        before=index.get(rel,{}).get('sha256'); after=sha(target)
        if before==after: continue
        changed[rel]={'old':before,'new':after}
    store(prev,{'base':'2.2.0','files':changed})
    print('OVERLAY',len(changed),'changed files')

def seal():
    ensure_root(100*1024**2)
    base=source_table(); before={x['path']:x for x in base['files']}
    patch=json.loads((WORK/'overlay.json').read_text(encoding='utf-8'))['files']
    for rel,record in patch.items(): check(sha(safe(PLAY,rel))==record['new'],'接入后内容异常 '+rel)
    records=[]; changed=[]
    for p in sorted(PLAY.rglob('*')):
        if not p.is_file(): continue
        rel=p.relative_to(PLAY).as_posix()
        if rel.startswith('.godot/') or rel=='ready.json': continue
        check(p.resolve()==p,'存在链接')
        row=dict(before.get(rel,{'owner':'17_characters','path':rel}))
        current=sha(p)
        if row.get('sha256')!=current:
            check(rel in patch or rel.endswith(('.import','.uid')),'未授权的内容变更 '+rel)
            changed.append(rel)
        row.update(bytes=p.stat().st_size,sha256=current)
        records.append(row)
    check(set(before)<=set(r['path'] for r in records),'项目文件有缺失')
    base['files']=records
    base['version']='2.2.0+local.character'
    base.pop('verification',None)
    base['local_preview']={'based_on':'2.2.0','changed':changed,'verification':'见独立实测记录'}
    store(PLAY/'ready.json',base)
    print('SEALED',len(records),'files,',len(changed),'differences')

def verify(complete=False):
    ensure_root()
    check(ENGINE.is_file() and ENGINE.resolve()==ENGINE and sha(ENGINE)==ENGINE_SHA,'引擎不匹配')
    meta=json.loads((PLAY/'ready.json').read_text(encoding='utf-8'))
    ids=[]; n=0
    for item in meta['files']:
        rel=item['path']
        if not complete and not rel.startswith('voyage/') and rel!='project.godot': continue
        p=safe(PLAY,rel)
        check(p.is_file() and p.stat().st_size==item['bytes'] and sha(p)==item['sha256'],'校验未通过 '+rel)
        n+=1
        if not rel.startswith('voyage/characters/') or not rel.endswith('.glb'): continue
        ids.append(p.stem)
        scn=re.search(r'^path="res://([^"\r\n]+)"',Path(str(p)+'.import').read_text(encoding='utf-8'),re.M)
        check(scn,'缺少导入记录 '+rel)
        dest=safe(PLAY,scn[1]); stamp=dest.with_suffix('.md5').read_text(encoding='utf-8')
        check('source_md5="'+sha(p,'md5')+'"' in stamp and 'dest_md5="'+sha(dest,'md5')+'"' in stamp,'导入缓存与角色源件不匹配 '+rel)
    check(len(ids)==15,'需确认 15 套角色是否全部到齐')
    print('VERIFIED',n,'files, imported',len(ids),'characters',meta['version'])

def game_env(player=False):
    env=os.environ.copy(); profile=WORK/('player' if player else 'qa')
    for d in (profile,WORK/'temp',WORK/'logs',WORK/'engine',PLAY):
        check(d.is_dir() and d.resolve()==d and d.stat().st_dev==D_DEV,'目录异常 '+str(d))
    for k in ('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','GODOT_USER_PATH'):
        env[k]=str(profile)
    env['TEMP']=env['TMP']=str(WORK/'temp')
    return env

def run(tag,args,timeout=600,player=False):
    ensure_root(120*1024**2)
    check(re.fullmatch('[a-z0-9_-]+',tag) and sha(ENGINE)==ENGINE_SHA,'验收入口或引擎不匹配')
    log=WORK/'logs'/(tag+'.log')
    env=game_env(player)
    flags=[str(ENGINE),'--path',str(PLAY),'--log-file',str(log)]+[str(s) for s in args]
    if player:
        return subprocess.call(flags,env=env,cwd=WORK)
    si=subprocess.STARTUPINFO();si.dwFlags|=subprocess.STARTF_USESHOWWINDOW;si.wShowWindow=subprocess.SW_HIDE
    with (WORK/'logs'/(tag+'.out')).open('w',encoding='utf-8') as out:
        proc=subprocess.run(flags,env=env,cwd=WORK,stdout=out,stderr=subprocess.STDOUT,timeout=timeout,startupinfo=si,creationflags=subprocess.CREATE_NO_WINDOW|subprocess.BELOW_NORMAL_PRIORITY_CLASS)
    text=log.read_text(encoding='utf-8',errors='replace') if log.is_file() else ''
    print(text[-1700:]); print('EXIT',proc.returncode)
    check(proc.returncode==0 and text.strip() and not re.search('^((SCRIPT )?ERROR|FATAL):',text,re.M),'请核对引擎日志 '+str(log))
    return 0

if __name__=='__main__':
    mode=sys.argv[1]
    if mode=='stage': stage()
    elif mode=='apply': apply_overlay()
    elif mode=='seal': seal()
    elif mode=='verify': verify(True)
    elif mode=='import': run('import',['--headless','--import','--single-threaded-scene','--max-fps','20'])
    elif mode=='test':
        name=sys.argv[2]; check(name in ('check','neighbor_test','journey','recovery_test'),'未知验收')
        run(name,['--headless','--fixed-fps','60','--script','res://voyage/'+name+'.gd'])
    elif mode=='script': run(sys.argv[2],sys.argv[3:])
    else: raise SystemExit(2)
