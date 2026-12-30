from prepare import ROOT,PLAY,STREET,ENGINE,M,check,guard,mem,digest
import sys,os,subprocess,ctypes,time,statistics,json,shutil
from pathlib import Path

def cpu():
    idle=ctypes.c_uint64(); kernel=ctypes.c_uint64();user=ctypes.c_uint64()
    ctypes.windll.kernel32.GetSystemTimes(ctypes.byref(idle),ctypes.byref(kernel),ctypes.byref(user))
    return idle.value,kernel.value+user.value

def sample():
    a=cpu(); gpu=[]; free=[]
    for n in range(3):
        data=subprocess.check_output(['nvidia-smi','--query-gpu=utilization.gpu,memory.free','--format=csv,noheader,nounits'],text=True,creationflags=0x8000000).strip().splitlines()[0]
        util,vram=map(int,data.split(','));gpu.append(util);free.append(vram)
        if n<2: time.sleep(.48)
    b=cpu(); busy=round(100*(1-(b[0]-a[0])/max(1,b[1]-a[1])))
    ram,commit=mem()
    info=dict(cpu=busy,gpu=gpu,vram_mib=min(free),available_mib=ram,commit_mib=commit)
    print(info,flush=True);return info

def run(action,case):
    guard(512*M)
    check(ENGINE.is_file() and ENGINE.resolve()==ENGINE and ENGINE.stat().st_size==159709848,'请核对原有 Godot 4.8 引擎。')
    check((PLAY/'voyage/harbor.tscn').is_file(), '工程未就绪。')
    game=action=='play'; test=action in ('check','journey','geometry','lint')
    check(action in ('play','check','journey','geometry','lint','capture','perf','sample','clay','move','preview','pair'),'Unknown action')
    check(case in ['before','after','geometry','check','journey','lint','material','play','test','sample','final','verify','after2','before2'],'Unknown case')
    location=ROOT/('player' if game else 'testing')
    dst=ROOT/'evidence'/((action+'-' if action in ('perf','clay','move','preview','pair') else '')+case)
    for place in [location,dst]:
        check(place.resolve()==place,'路径异常')
        place.mkdir(parents=True,exist_ok=True)
    env=os.environ.copy()
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP','GODOT_USER_PATH','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','USERPROFILE','HOME','__GL_SHADER_DISK_CACHE_PATH'):
        env[k]=str(location)
    env['__GL_SHADER_DISK_CACHE']='0'
    env['VISUAL_OUTPUT']=str(dst);env['VISUAL_PRIVATE']=str(location);env['VISUAL_CASE']=action
    args=[str(ENGINE),'--path',str(PLAY),'--log-file',str(dst/'godot.log')]
    if test:
        args+=['--headless','--fixed-fps','60','--audio-driver','Dummy']
        if action=='lint': args+=['--check-only','--script',str(ROOT/'pair.gd')]
        else: args+=['--script',str(ROOT/'geometry.gd') if action=='geometry' else 'res://voyage/'+action+'.gd']
    elif not game:
        args+=['--rendering-method','gl_compatibility','--audio-driver','Dummy','--disable-vsync','--resolution','1280x720' if action!='preview' else '800x450','--position','0,0','--script',str(ROOT/('pair.gd' if action=='pair' else 'probe.gd'))]
        if action not in ('perf','pair'):args+=['--fixed-fps','60','--max-fps','30']
    if action=='lint':
        check(min(mem())>=1024,'内存余量不足。')
    else:
        info=sample()
        if action=='sample': return 0
        low_budget=(action=='geometry')
        check(info['cpu']<86 and info['available_mib']>=(1200 if low_budget else 1800) and info['commit_mib']>=(1300 if low_budget else 2120 if test else 2600),'当前内存、提交余量或 CPU 紧张，本次不增加负担。')
        if not test:check(max(info['gpu'])<70 and info['vram_mib']>=1600,'显卡繁忙，请稍后再试。')
    if game:return subprocess.call(args,cwd=ROOT,env=env)
    print('Running',action,case,flush=True)
    result=subprocess.run(args,cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,creationflags=0x08000000,timeout=240)
    (dst/'console.log').write_bytes(result.stdout)
    log=(dst/'godot.log').read_text(encoding='utf-8',errors='replace') if (dst/'godot.log').is_file() else result.stdout.decode('utf-8','replace')
    print(log[-2100:],flush=True)
    check(not result.returncode and 'ERROR:' not in log and 'FAIL ' not in log, f'错误代码 {result.returncode}')
    return result.returncode
if __name__=='__main__':
    a=sys.argv[1] if len(sys.argv)>1 else 'play'
    sys.exit(run(a,sys.argv[2] if len(sys.argv)>2 else a))