from pathlib import Path
import ctypes,hashlib,json,os,shutil,stat,time,sys
ROOT=Path(__file__).absolute().parent
SOURCE=Path(r'E:\AI总控中心\项目\画质实验\万味山海-写实版\play')
PLAY=ROOT/'play'
ENGINE=Path(r'E:\AI总控中心\项目\ChatGPT\开放世界网站\.tools\godot-4.8\Godot_v4.8-stable_win64.exe')
MANIFEST='e7c27d6d326479ab85931f8fd9f9b3e2a7be9e16047ff7d0f6cd54b31e659c35'
STREET='districts/glass_tide/modules/03_streets/'
CHANGED={'project.godot',STREET+'joinery.gd',STREET+'dockyard.gd'}
G=1024**3
M=1024**2
k=ctypes.windll.kernel32
def check(cond,msg):
    if not cond: raise SystemExit(msg)
def guard(extra=0):
    serial=ctypes.c_ulong()
    check(k.GetVolumeInformationW('D:\\',None,0,ctypes.byref(serial),None,None,None,0) and serial.value==0xC6889C11 and k.GetDriveTypeW('D:\\')==3,'请核对 D 盘卷标和固定盘身份。')
    check(ROOT==Path(r'D:\AI项目工作区\万味山海-灯穗港环境-7e4766e9') and ROOT.resolve()==ROOT and PLAY.resolve()==PLAY,'请核对工程路径。')
    free=shutil.disk_usage('D:\\').free
    check(free>72*G+extra,'D 盘空间不足。')
    print('D: C6889C11 %.2f GiB free; %.2f GiB after budget' % (free/G,(free-extra)/G),flush=True)
def mem():
    m=(ctypes.c_uint64*8)(); m[0]=64
    check(k.GlobalMemoryStatusEx(ctypes.byref(m)), '无法读取内存余量。')
    return (m[2]//M,m[4]//M)
def digest(p):
    with p.open('rb') as f: return hashlib.file_digest(f,'sha256').hexdigest()
def files():
    r=SOURCE/'ready.json'
    check(SOURCE==SOURCE.resolve() and r.resolve()==r and digest(r)==MANIFEST,'原版清单不匹配。')
    meta={row['path']:(row['bytes'],row['sha256']) for row in json.loads(r.read_text('utf-8'))['files']}
    check(len(meta)==1226,'清单数目有误。')
    meta['ready.json']=(r.stat().st_size,MANIFEST)
    for section in ['imported','global_script_class_cache.cfg','uid_cache.bin','.gdignore']:
        folder=SOURCE/'.godot'/section
        for p in (folder.iterdir() if folder.is_dir() else [folder]):
            if p.is_file() and (section!='imported' or p.suffix in ['.scn','.ctex','.res','.fontdata','.sample','.oggvorbisstr','.md5']):
                meta[p.relative_to(SOURCE).as_posix()]=(p.stat().st_size,None)
    return meta
def copy(light):
    meta=files(); needed=sum(s[0] for s in meta.values())
    guard(needed+G)
    print('Files',len(meta),'total',needed,'bytes. Available MiB',mem(),flush=True)
    selected=sorted(CHANGED) if light else list(meta)
    copied=0; tick=time.monotonic()
    for rel in selected:
        p=SOURCE/rel; target=PLAY/rel; size,sha=meta[rel]
        check(p.is_relative_to(SOURCE) and p.resolve()==p and target.resolve()==target and target.is_relative_to(PLAY) and p.stat().st_size==size,'Unsafe file '+rel)
        if target.exists() and rel in CHANGED:
            check((ROOT/'source'/rel).exists() and digest(ROOT/'source'/rel)==sha,'Missing baseline '+rel)
            continue
        if target.exists():
            check(target.stat().st_nlink==1 and digest(target)==(sha or digest(p)), 'Changed or incomplete file '+rel)
            continue
        if not light and (copied==0 or copied>=4*M):
            elapsed=time.monotonic()-tick
            if copied>0 and elapsed<copied/(9*M): time.sleep(copied/(9*M)-elapsed)
            if min(mem())<1024:
                print('Pause: low memory',mem(),flush=True); return 3
            tick=time.monotonic();copied=0
        target.parent.mkdir(parents=True,exist_ok=True)
        h=hashlib.sha256()
        with p.open('rb') as src,target.open('xb') as out:
            while b:=src.read(256*1024):
                h.update(b);out.write(b)
        check((not sha or h.hexdigest()==sha) and target.stat().st_nlink==1 and digest(target)==h.hexdigest(),'Copy mismatch '+rel)
        if rel in CHANGED:
            old=ROOT/'source'/rel;old.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(target,old)
        copied+=size
    print('Verified',len(selected),'files.',flush=True)
    return 0
if __name__=='__main__': sys.exit(copy('--light' in sys.argv))