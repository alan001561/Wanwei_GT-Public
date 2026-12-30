"""Local build of the harbor study. A read-only upstream, one writable play tree."""
from pathlib import Path, PurePosixPath
import ctypes, hashlib, json, os, shutil, subprocess, sys, time
sys.dont_write_bytecode = True
HOME = Path(__file__).resolve().parent
WORK = Path(r'D:\AI项目工作区\万味山海-环境观察-53f7')
BASE = WORK.parent/'万味山海-灯穗港环境-7e4766e9'/'play'
PLAY = WORK/'play'
ENGINE = Path(r'E:\AI总控中心\项目\ChatGPT\开放世界网站\.tools\godot-4.8\Godot_v4.8-stable_win64.exe')
STREET = 'districts/glass_tide/modules/03_streets/'
OCEAN = 'districts/glass_tide/modules/13_sailing/shaders/'
PINS = {'project.godot':'075c518da702bbac67763b39f646877ed134eabe3bf8990dbb500a6718ce7462',
    STREET+'joinery.gd':'3a47412e4a2ef2c85b28202b6c9db3476e9d1723faa2aa6c5a1e12cc000c841a',
    STREET+'dockyard.gd':'fa59079c545587513a2ad259b2c9cb28e867cfb4e3ad28993ad1e9f35d94a9da'}
M = 1024**2
G = 1024**3

def check(condition,msg):
    if not condition: raise RuntimeError(msg)

def sha(p):
    with p.open('rb') as stream: return hashlib.file_digest(stream,'sha256').hexdigest()

def budget():
    status=(ctypes.c_uint64*8)(); status[0]=64
    check(ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)), '无法核对可用内存')
    return status[2]//M,status[4]//M

def guard(extra=0):
    for root,dev in [(HOME,339602925422837890),(WORK,18358511434302266385)]:
        check(root.resolve()==root and root.stat().st_dev==dev and ctypes.windll.kernel32.GetDriveTypeW(root.anchor)==3,'工作卷已更换，请检查 '+str(root))
    total,_,free=shutil.disk_usage(WORK)
    check(total==321056141312 and free>72*G+extra,'D 盘空间不足')
    check(PLAY.resolve()==PLAY and WORK.name=='万味山海-环境观察-53f7','试玩目录有重定向')

def safe(root,rel):
    name=PurePosixPath(rel)
    check(':' not in rel and '\\' not in rel and '..' not in name.parts and not name.is_absolute(),'文件名异常 '+rel)
    item=root.joinpath(*name.parts)
    check(item.resolve()==item and item.is_relative_to(root),'文件重定向 '+rel)
    return item

def write(dst,data):
    if dst.exists():
        check(dst.stat().st_nlink==1,'不替换链接 '+str(dst))
        if dst.read_bytes()==data:return
    dst.parent.mkdir(parents=True,exist_ok=True)
    temp=dst.with_name(dst.name+'.part53f7')
    check(not temp.exists(),'临时文件被占用 '+str(temp))
    with temp.open('xb') as f:f.write(data)
    temp.replace(dst)

def index():
    raw=BASE/'ready.json'
    check(raw.resolve()==raw and sha(raw)=='e7c27d6d326479ab85931f8fd9f9b3e2a7be9e16047ff7d0f6cd54b31e659c35','上游素材清单不匹配')
    table=json.loads(raw.read_text('utf-8'))
    check(len(table['files'])==1226 and table['version']=='2.2.0-realism.1','版本不符')
    for rec in table['files']:
        if rec['path'] in PINS:
            rec['sha256']=PINS[rec['path']]; rec['bytes']=(BASE/rec['path']).stat().st_size
    return table

def prepare():
    guard(G); table=index()
    todo=[(row['path'],row['bytes'],row['sha256']) for row in table['files']]
    for name in ['imported','global_script_class_cache.cfg','uid_cache.bin','.gdignore']:
        p=BASE/'.godot'/name
        for f in (p.iterdir() if p.is_dir() else [p]):
            if f.is_file() and (name!='imported' or f.suffix in {'.scn','.ctex','.res','.fontdata','.sample','.oggvorbisstr','.md5'}):
                todo.append((f.relative_to(BASE).as_posix(),f.stat().st_size,None))
    amount=sum(rec[1] for rec in todo)
    guard(amount+G);print('Checked capacity, copy budget',amount,'+1 GiB',budget(),flush=True)
    tick=time.monotonic();count=0
    for rel,size,expected in todo:
        if count>=3*M:
            time.sleep(max(0.,count/(12*M)-(time.monotonic()-tick)))
            if min(budget())<1024:
                print('Low memory, stopped after last verified file',flush=True);return 3
            tick=time.monotonic();count=0
        f=safe(BASE,rel); dest=safe(PLAY,rel)
        check(f.stat().st_size==size,'尺寸有变化 '+rel)
        if dest.exists():
            check(dest.stat().st_nlink==1 and sha(dest)==(expected or sha(f)), '目标已变更 '+rel)
            continue
        dest.parent.mkdir(parents=True,exist_ok=True)
        with f.open('rb') as src,dest.open('xb') as out: shutil.copyfileobj(src,out,256*1024)
        check(sha(dest)==(expected or sha(f)),'复制校验不符 '+rel);count+=size
    for rel,job in [('project.godot','01_assembly'),(STREET+'street_module.gd','03_streets'),(STREET+'dockyard.gd','03_streets'),(STREET+'shophouse.gd','03_streets'),(STREET+'joinery.gd','03_streets'),(OCEAN+'ocean_depth.gdshader','13_sailing')]:
        target=HOME/'jobs'/job/'project'/rel
        if not target.exists():write(target,(PLAY/rel).read_bytes())
    print('Verified',len(todo),'files including runtime imports',sha(ENGINE),flush=True)
    return assemble(True)

def assemble(baseline=False):
    guard(128*M);table=index();lookup={r['path']:r for r in table['files']}
    changed={}
    for layer in sorted((HOME/'jobs').glob('*/project')):
        for file in sorted(layer.rglob('*')):
            if not file.is_file():continue
            rel=file.relative_to(layer).as_posix();dest=safe(PLAY,rel)
            check(file.resolve()==file and file.suffix in ('.gd','.gdshader','.gdshaderinc','.godot','.uid'),'非法源件 '+rel)
            raw=file.read_bytes();digest=hashlib.sha256(raw).hexdigest()
            if baseline:
                check(digest==lookup[rel]['sha256'],'底稿异常 '+rel)
            else:
                write(dest,raw)
                if rel not in lookup or lookup[rel]['sha256']!=digest:
                    changed[rel]=digest
                    lookup[rel]=dict(owner=layer.parent.name,path=rel,bytes=len(raw),sha256=digest)
    table.update(version='2.2.0-harbor-baseline' if baseline else '2.2.0-listening-tide.1',files=[lookup[k] for k in sorted(lookup)],tests=[],pending=['local preview'],overlay=changed)
    write(PLAY/'ready.json',json.dumps(table,ensure_ascii=False,indent=1).encode('utf-8'))
    print('Local stage',table['version'],len(lookup),len(changed),list(changed),flush=True)
    return 0

def verify(full=False):
    guard(160*M)
    check(ENGINE.is_file() and ENGINE.resolve()==ENGINE and sha(ENGINE)=='8c7728414c31641c0ce9411dc0e00f2f06915890d7fbf94e63b6592379ee491c','请核对本机 Godot 4.8')
    data=json.loads((PLAY/'ready.json').read_text('utf-8'))
    check(data['version'].startswith('2.2.0-') and len(data['files'])>=1226,'缺少游戏文件')
    for row in data['files']:
        rel=row['path']
        if full or rel in data['overlay'] or rel in PINS:
            f=safe(PLAY,rel)
            check(f.stat().st_size==row['bytes'] and sha(f)==row['sha256'],'游戏文件有变化 '+rel)
    return data

def start(action, label='check', rest=()):
    data=verify(action=='verify')
    if action=='verify':
        print('All files',len(data['files']),'verified');return 0
    game=action=='play'
    if game:check('listening-tide' in data['version'],'当前只存有对照版')
    if game and os.environ.get('TIDE_ENTRY_CHECK')=='53f7':label='entry-check'
    check(label.isascii() and label.replace('-','').replace('_','').isalnum(),'输出名异常')
    profile=WORK/('own-save' if game and os.environ.get('TIDE_ENTRY_CHECK')!='53f7' else 'qa-profile');output=WORK/'evidence'/label
    for folder in (profile,output):
        check(folder.resolve()==folder,'请核对临时目录');folder.mkdir(exist_ok=True,parents=True)
    env=os.environ.copy()
    for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP','GODOT_USER_PATH','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','USERPROFILE','HOME','__GL_SHADER_DISK_CACHE_PATH']:
        env[key]=str(profile)
    env.update(__GL_SHADER_DISK_CACHE='0',TIDE_OUTPUT=str(output),TIDE_MODE=action,TIDE_PROFILE=str(profile))
    cmd=[str(ENGINE),'--path',str(PLAY),'--log-file',str(output/'godot.log')]
    if game:
        if os.environ.get('TIDE_ENTRY_CHECK')=='53f7':
            cmd+=['--position','28000,28000','--resolution','1280x720','--quit-after','80','--audio-driver','Dummy']
        return subprocess.call(cmd,cwd=WORK,env=env)
    cmd+=['--audio-driver','Dummy']
    if action in ('snap','sweep','frames','playtest','look'):
        cmd+=['--position','28000,28000','--resolution','1280x720','--disable-vsync','--rendering-method','gl_compatibility']
        if action!='frames':cmd+=['--fixed-fps','60','--max-fps','9']
        if action=='playtest': cmd+=['--quit-after','100']
        else:cmd+=['--script',str(HOME/'核验'/'observe.gd'),'--',*rest]
    else:
        cmd+=['--headless','--fixed-fps','60']
        if action=='syntax':cmd+=['--check-only','--script',str(rest[0])]
        elif action in ('survey','test','measure'):cmd+=['--script',str(HOME/'核验'/(action+'.gd'))]
        elif action in ('check','journey','sea_trial','doors_test'):cmd+=['--script','res://voyage/'+action+'.gd']
        else:raise ValueError(action)
    # Stage only a single engine process when the running applications leave enough headroom.
    if action in ('snap','sweep','frames','playtest','look','check','journey','sea_trial','doors_test','test'):
        visual='--headless' not in cmd
        t0=time.monotonic()
        while True:
            ram,commit=budget(); gpu=0; vram=8192
            if visual:
                probe=subprocess.check_output(['nvidia-smi','--query-gpu=utilization.gpu,memory.free','--format=csv,noheader,nounits'],text=True,creationflags=0x08000000)
                gpu,vram=map(int,probe.strip().splitlines()[0].split(','))
            if ram>=(1800 if visual else 1450) and commit>=(2120 if visual else 1550) and gpu < (65 if action=='frames' else 101) and vram>=1250:break
            if time.monotonic()-t0>420: raise RuntimeError('当前运行资源不足，请稍后重试。')
            time.sleep(4)
        print('Capacity MiB',ram,commit,'GPU',gpu,vram,flush=True)
    print('Starting',action,label,budget(),flush=True)
    with (output/'console.txt').open('wb') as log:
        result=subprocess.run(cmd,cwd=WORK,env=env,stdout=log,stderr=subprocess.STDOUT,creationflags=0x08000000,timeout=360)
    f=output/'godot.log'; text=(f if f.is_file() else output/'console.txt').read_text('utf-8',errors='replace')
    print(text[-1650:],flush=True)
    check(result.returncode==0 and not any(t in text for t in ['ERROR:','SCRIPT ERROR','SHADER ERROR','FAIL ']),'请检查运行记录 '+str(output))
    return 0

if __name__=='__main__':
    mode=sys.argv[1] if len(sys.argv)>1 else 'play'
    try:
        if mode=='prepare':code=prepare()
        elif mode=='assemble':code=assemble()
        else:code=start(mode,sys.argv[2] if len(sys.argv)>2 else mode,sys.argv[3:])
        sys.exit(code)
    except Exception as exc:
        if mode=='play' and not sys.stderr:ctypes.windll.user32.MessageBoxW(None,str(exc),'万味山海 · 听潮灯楼',0x10)
        else:print(exc,file=sys.stderr)
        sys.exit(1)

