from prepare import ROOT,PLAY,ENGINE,check,guard,mem,M,digest
from compare import lock
from launch import sample
import os,sys,subprocess,time,json,shutil,statistics
from pathlib import Path
S=ROOT/'farsource';W=ROOT/'farwork'; MOD=Path('districts/glass_tide/modules/02_harbor')
FILES=[MOD/p for p in ['terrain_profile.gd','harbor_module.gd','tidal_stone.gdshader']]
NEW=MOD/'headland.gd'
T=ROOT/'testing';E=ROOT/'evidence'
def probe():
    s=(ROOT/'probe.gd').read_text('utf-8')
    s=s.replace('"landing","night_port"]','"landing","night_port","headland","ridge","channel","channel_low","view"]')
    s=s.replace('if mode=="perf": looks=["harbor","dock","low"]','if mode=="perf": looks=["harbor","dock","low","waterfront","channel"]')
    s=s.replace('if mode=="preview": looks=["harbor","dock","landing"]','if mode=="preview": looks=["harbor","dock","waterfront","headland","ridge"]')
    s=s.replace('game.low=label.begins_with("low")','game.low=label.begins_with("low") or label.ends_with("_low")')
    s=s.replace('\t\t"landing":','''\t\t"view":
			game.view(0)
		"headland":
			game._place(Vector3(-112.0,4.0,64.0),game.VIEW,1.145,-.055)
		"ridge":
			game._place(Vector3(-170.0,14.5,67.0),game.VIEW,-.805,-.010)
		"channel","channel_low":
			game._place(Vector3(-234.,5.5,53.5),game.VIEW,1.318,-.062)
		"landing":''')
    s=s.replace('sample := PackedFloat64Array()', 'sample := PackedFloat64Array()')
    path=ROOT/'far_probe.gd';path.write_text(s,'utf-8',newline='\n');return path

ROPE=Path('districts/glass_tide/modules/03_streets/dockyard.gd')
def pieces(variant):
    x={p:W/p for p in FILES+[NEW]} if variant!='before' else {}
    if variant=='candidate':x[ROPE]=ROOT/'ropework'/ROPE
    return x

def select(variant):
    import zipfile
    guard(380*M)
    check(variant in ('before','after','candidate'),'阶段错误')
    check(all(digest(PLAY/p)==digest(S/p) for p in FILES) and not (PLAY/NEW).exists(),'近景上游发生变化')
    check(digest(PLAY/ROPE)=='fa59079c545587513a2ad259b2c9cb28e867cfb4e3ad28993ad1e9f35d94a9da','上游盘绳发生变化')
    if variant=='before':return ''
    path=ROOT/('cape.zip' if variant=='after' else 'harbor_final.zip')
    stage=path.with_suffix('.part')
    check(not stage.exists() and path.resolve()==path,'请检查资源包')
    with zipfile.ZipFile(stage,'x') as z:
        for rel,src in pieces(variant).items():
            item=zipfile.ZipInfo(rel.as_posix(),date_time=(2026,12,28,0,0,0));item.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(item,src.read_bytes())
    with zipfile.ZipFile(stage,'r') as z:
        check(all(z.read(rel.as_posix())==src.read_bytes() for rel,src in pieces(variant).items()),'覆盖包损坏')
    os.replace(stage,path)
    print('Mounted resources ready',variant,digest(path)[:12],flush=True)
    return str(path)

def ready(mode,waiting):
    start=time.monotonic();tries=0
    while True:
        a=sample();tries+=1
        if a['cpu']<82 and a['available_mib']>=(1800 if mode!='lint' else 1200) and a['commit_mib']>=(2100 if mode in ('check','sea_trial','land','orientation') else 1500 if mode=='lint' else 2650) and (mode in ('check','sea_trial','land','lint','orientation') or (max(a['gpu'])<60 and a['vram_mib']>1650)):
            return a
        if time.monotonic()-start>waiting:raise SystemExit('No safe sampling window')
        time.sleep(5)

def run(variant,mode,tag,waiting=1400):
    check(variant in ('before','after','candidate') and mode in ('capture','preview','perf','check','sea_trial','land','lint','move','clay','smoke','only','rope','orientation') and all(c.isalnum() or c in '-_' for c in tag),'不能识别该测试。')
    if mode=='only':
        with lock():select(variant)
        return
    output=E/('far-'+tag)
    output.mkdir(exist_ok=True,parents=True)
    check(output.resolve()==output and T.resolve()==T,'测试目录异常。')
    env=os.environ.copy()
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP','GODOT_USER_PATH','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','USERPROFILE','HOME','__GL_SHADER_DISK_CACHE_PATH'):env[k]=str(T)
    env['__GL_SHADER_DISK_CACHE']='0';env['VISUAL_OUTPUT']=str(output);env['VISUAL_PRIVATE']=str(T);env['VISUAL_CASE']=mode
    args=[str(ENGINE),'--path',str(PLAY),'--log-file',str(output/'godot.log'),'--audio-driver','Dummy']
    if mode in ('check','sea_trial','land','lint','orientation'):
        args+=['--headless','--fixed-fps','60']
        if mode=='lint': args+=['--check-only','--script',str(probe())]
        elif mode=='orientation':args+=['--script',str(ROOT/'winding.gd')]
        elif mode=='land':args+=['--script',str(ROOT/'land_test.gd')]
        else:args+=['--script','res://voyage/'+mode+'.gd']
    else:
        args+=['--rendering-method','gl_compatibility','--disable-vsync','--resolution','1280x720' if mode!='preview' else '800x450','--position','0,0']
        if mode=='smoke':args+=['--quit-after','30','--max-fps','24']
        else:args+=['--script',str(ROOT/'rope_probe.gd' if mode=='rope' else probe())]
        if mode not in ('perf','smoke'):args+=['--fixed-fps','60','--max-fps','30']
    info=ready(mode,waiting)
    with lock():
        try:
            env['DENGSUI_PACK']=select(variant)
            env['DENGSUI_PROBE']=''
            if mode!='lint':
                if '--script' in args:
                    pos=args.index('--script');env['DENGSUI_PROBE']=args.pop(pos+1);args.pop(pos)
                args+=['--script',str(ROOT/'cape_start.gd')]
            print('Far test',variant,mode,tag,flush=True)
            (output/'headroom.json').write_text(json.dumps(dict(start=time.strftime('%Y-%m-%d %H:%M:%S'),**info),indent=2),'utf-8')
            proc=subprocess.run(args,cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,creationflags=0x08000000,timeout=320)
            (output/'console.log').write_bytes(proc.stdout)
            log=(output/'godot.log').read_text(encoding='utf-8',errors='replace') if (output/'godot.log').is_file() else proc.stdout.decode('utf-8','replace')
            print(log[-1700:],flush=True)
            check(mode in ('lint','smoke') or 'PASS' in log,'没有验收标记')
            check(not proc.returncode and 'ERROR:' not in log and 'FAIL ' not in log, f'错误代码 {proc.returncode}')
            (output/'variant.json').write_text(json.dumps({str(p):digest(x) for p,x in (pieces(variant) or {p:PLAY/p for p in FILES}).items()},indent=2),'utf-8')
        finally:
            check(all(digest(PLAY/p)==digest(S/p) for p in FILES),'上游发生变化')
if __name__=='__main__':
    for arg in sys.argv[1:]:
        a,b,c,*d=arg.split('/')
        run(a,b,c,int(d[0]) if d else 1400)