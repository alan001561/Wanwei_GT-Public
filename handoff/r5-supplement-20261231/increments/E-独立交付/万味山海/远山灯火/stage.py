"""Assemble a local preview from a single, read-only upstream build. No network or personal save files."""
from pathlib import Path, PurePosixPath
from contextlib import contextmanager
import json, sys, hashlib, os, shutil, ctypes, time, subprocess, re
ROOT=Path(__file__).resolve().parent
D=Path('D:/AI项目工作区')
BASE=D/'万味山海-环境观察-53f7'/'play'
WORK=D/'万味山海-远山灯火-c0ed72'
PLAY=WORK/'play'
EG=Path('E:/AI总控中心/项目/ChatGPT/开放世界网站/.tools/godot-4.8/Godot_v4.8-stable_win64.exe')
PIN='c970dec7e3132047c9d6d32b17d04ab4d71e321529c4fbd3815cca19e5455753'
G=1024**3
M=1024**2
PREFIX='districts/glass_tide/modules/'

def check(c,msg):
 if not c:raise RuntimeError(msg)

def sha(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def mem():
 v=(ctypes.c_ulonglong*8)(); v[0]=64
 check(ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(v)),'No memory telemetry')
 return v[2]//M,v[4]//M

def guard(extra=0):
 for p,vid in ((ROOT,339602925422837890),(WORK,18358511434302266385)):
  check(p.resolve()==p and p.stat().st_dev==vid and ctypes.windll.kernel32.GetDriveTypeW(p.anchor)==3,'Unexpected volume '+str(p))
  disk=shutil.disk_usage(p)
  check(disk.free>(max(50*G,disk.total*.15)+32*M if p==ROOT else 72*G+extra),'Not enough space')
 check(PLAY.resolve()==PLAY and WORK.name=='万味山海-远山灯火-c0ed72','Wrong project')

def inside(p,rel):
 name=PurePosixPath(rel);f=p/name
 check(not name.is_absolute() and ':' not in rel and '\\' not in rel and '..' not in name.parts and f.resolve()==f and f.is_relative_to(p) and (not f.is_file() or f.stat().st_nlink==1),'Not a regular workspace file '+str(f))
 return f

def put(p,raw):
 if p.is_file() and p.read_bytes()==raw:return
 check(p.resolve()==p and (p.is_relative_to(WORK) or p.is_relative_to(ROOT)),'Outside candidate')
 p.parent.mkdir(parents=True,exist_ok=True)
 temp=p.with_name(p.name+'.c0ed72_tmp')
 with temp.open('xb') as t:t.write(raw)
 temp.replace(p)

@contextmanager
def exclusive():
 import msvcrt
 guard()
 with inside(WORK,'ridge.session').open('a+b') as f:
  f.seek(0)
  try:msvcrt.locking(f.fileno(),msvcrt.LK_NBLCK,1)
  except OSError:raise RuntimeError('远山灯火已经启动或正在更新。请查看游戏窗口或稍后重试。')
  try:yield
  finally:f.seek(0);msvcrt.locking(f.fileno(),msvcrt.LK_UNLCK,1)

def snapshot():
 guard(G)
 src=BASE/'ready.json';check(sha(src)==PIN,'Upstream changed')
 record=json.loads(src.read_text(encoding='utf-8'))
 items=[(r['path'],r['bytes'],r['sha256']) for r in record['files']]
 check(len(items)==1234 and record['version']=='2.2.0-listening-tide.1','Unexpected manifest')
 for p in (BASE/'.godot').rglob('*'):
  if p.is_file() and (p.suffix in ('.ctex','.scn','.sample','.md5','.oggvorbisstr','.fontdata') or p.name in ('global_script_class_cache.cfg','uid_cache.bin','.gdignore')):
   items.append((p.relative_to(BASE).as_posix(),p.stat().st_size,None))
 total=sum(i[1] for i in items);guard(total+G);print('batch / spare bytes',total,shutil.disk_usage(WORK).free-total,'memory MiB',mem(),flush=True)
 start=time.monotonic();size=0;copied=0
 for rel,n,h in items:
  r=inside(BASE,rel);p=inside(PLAY,rel);check(r.stat().st_size==n,'size '+rel)
  if p.is_file():check(sha(p)==(h or sha(r)),'existing changed '+rel);continue
  while min(mem())<1030:
   if time.monotonic()-start>180:raise RuntimeError('Memory wait timeout, safe to resume')
   time.sleep(4)
  p.parent.mkdir(exist_ok=True,parents=True)
  with r.open('rb') as s,p.open('xb') as dst:shutil.copyfileobj(s,dst,128*1024)
  check(sha(p)==(h or sha(r)),'copy '+rel);size+=n;copied+=1
  if size>3*M:
   time.sleep(max(0.,size/(12*M)-(time.monotonic()-start)));start=time.monotonic();size=0;guard(G)
 check(sha(src)==PIN,'source moved during copy')
 put(WORK/'source.json',src.read_bytes());put(PLAY/'ready.json',src.read_bytes())
 for job,f in [('01_assembly','project.godot'),('14_skyline',PREFIX+'14_skyline/module.gd'),('14_skyline',PREFIX+'14_skyline/relief.gd'),('02_harbor',PREFIX+'02_harbor/harbor_module.gd')]:
  p=ROOT/'jobs'/job/'project'/f
  if not p.exists():put(p,(PLAY/f).read_bytes())
 print('SNAPSHOT VERIFIED',len(items),'new',copied,flush=True)

def assemble():
 guard(160*M);manifest=WORK/'source.json';check(sha(manifest)==PIN,'invalid baseline')
 data=json.loads(manifest.read_text('utf-8'));rows={r['path']:r for r in data['files']};changed={}
 last=json.loads((PLAY/'ready.json').read_text('utf-8'));old={row['path']:row['sha256'] for row in last['files']}
 for root in sorted((ROOT/'jobs').glob('*/project')):
  for src in sorted(root.rglob('*')):
   if not src.is_file():continue
   rel=src.relative_to(root).as_posix();f=inside(PLAY,rel);digest=sha(src)
   check(src.resolve()==src and src.suffix in {'.gd','.gdshader','.gdshaderinc','.godot','.uid','.json','.bin','.i32','.tscn'},rel)
   check(not f.exists() or sha(f) in (old.get(rel),digest),'Untracked edit '+rel)
   put(f,src.read_bytes());check(sha(f)==digest,'overlay '+rel)
   if rows.get(rel,{}).get('sha256')!=digest:
    changed[rel]=digest;rows[rel]=dict(path=rel,owner=root.parent.name,sha256=digest,bytes=f.stat().st_size)
 check(set(old)<=set(rows),'Missing overlay source')
 data.update(version='2.2.0-ridge-lights.1',files=[rows[k] for k in sorted(rows)],ridge_source=PIN,ridge_files=changed,tests=[],pending=['local preview'])
 data['overlay'].update(changed)
 put(PLAY/'ready.json',json.dumps(data,indent=1,ensure_ascii=False).encode());print('ASSEMBLED',len(rows),len(changed),flush=True)

def verify(full):
 guard(180*M);data=json.loads((PLAY/'ready.json').read_text('utf-8'))
 for r in data['files']:
  if full or r['path'] in data['overlay']:
   f=inside(PLAY,r['path']);check(f.stat().st_size==r['bytes'] and sha(f)==r['sha256'],'Corrupt file '+str(f))
 print('VERIFIED',data['version'],len(data['files']) if full else len(data['overlay']),sha(PLAY/'ready.json')[:12],flush=True)

def run(mode,tag,args):
 check(re.fullmatch('[a-zA-Z0-9_-]+',tag),'Bad label');verify(False)
 check(EG.resolve()==EG and sha(EG)=='8c7728414c31641c0ce9411dc0e00f2f06915890d7fbf94e63b6592379ee491c','engine')
 out=inside(WORK,'evidence/'+tag);out.mkdir(exist_ok=True);home=inside(WORK,'save' if mode=='play' else 'qa')
 env=os.environ.copy()
 for k in ('HOME','USERPROFILE','APPDATA','LOCALAPPDATA','TEMP','TMP','GODOT_USER_PATH','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','__GL_SHADER_DISK_CACHE_PATH'):env[k]=str(home)
 env.update(__GL_SHADER_DISK_CACHE='0',RIDGE_EVIDENCE=str(out),RIDGE_HOME=str(home),RIDGE_MODE=mode)
 cmd=[str(EG),'--path',str(PLAY),'--log-file',str(out/'engine.log')]
 if mode=='play':return subprocess.call(cmd,env=env,cwd=WORK,creationflags=0x08000000)
 cmd+=['--audio-driver','Dummy'];vis=mode in ('snap','perf','sweep','start')
 if vis:
  cmd+=['--position','27000,27000','--resolution','1280x720','--disable-vsync','--rendering-method','gl_compatibility']
  if mode!='perf':cmd+=['--fixed-fps','60','--max-fps','12']
  if mode=='start':cmd+=['--quit-after','80']
  else:cmd+=['--script',str(ROOT/'核验'/'views.gd'),'--',*args]
 else:
  cmd+=['--headless','--fixed-fps','60']
  if mode in ('check','sea_trial','journey','doors_test','trail_test','neighbor_test','recovery_test','fair_test'):cmd+=['--script','res://voyage/'+mode+'.gd']
  elif mode in ('probe','ridge_test','light_test'):cmd+=['--script',str(ROOT/'核验'/(mode+'.gd')),'--',*args]
  else:raise ValueError(mode)
 until=time.monotonic()+360;first=True
 while True:
  ram,commit=mem();gpu,free=0,8000
  if vis:
   gpu,free=map(int,subprocess.check_output(['nvidia-smi','--query-gpu=utilization.gpu,memory.free','--format=csv,noheader,nounits'],text=True,creationflags=0x08000000).strip().splitlines()[0].split(','))
  if (ram>=(1800 if vis else 1450) and commit>=(2150 if vis else 1550) and free>=1550 and gpu<(55 if mode=='perf' else 83)):break
  if first:print('Wait for capacity',ram,commit,gpu,free,flush=True);first=False
  check(time.monotonic()<until,'capacity timeout');time.sleep(5)
 guard(180*M);print('START',mode,ram,commit,gpu,free,flush=True)
 with (out/'console.txt').open('wb') as log:
  result=subprocess.run(cmd,env=env,cwd=WORK,stdout=log,stderr=subprocess.STDOUT,creationflags=0x08000000,timeout=420)
 txt=(out/'console.txt').read_text('utf-8',errors='replace');print(txt[-1750:],flush=True)
 errors=[l for l in txt.splitlines() if re.search(r'(?:ERROR:|SCRIPT ERROR|Shader compilation failed|FAIL:|SHADER ERROR|WARNING:)',l)]
 if errors:print('Review:',*errors[:12],sep='\n');return 3
 return result.returncode

if __name__=='__main__':
 mode=sys.argv[1]
 if mode=='snapshot':snapshot()
 elif mode=='assemble':
  with exclusive():assemble()
 elif mode=='play':
  with exclusive():sys.exit(run('play','play',[]))
 elif mode=='verify':verify(True)
 else:sys.exit(run(mode,sys.argv[2] if len(sys.argv)>2 else mode,sys.argv[3:]))

