from prepare import ROOT,PLAY,ENGINE,check,guard,mem,M,digest
from adapter import devices
from compare import lock,select
from launch import sample
import os,sys,subprocess,time,json
from pathlib import Path

def choose():
    chosen=[i for i,name,vendor,kind in devices() if vendor==0x8086 and kind==1]
    check(len(chosen)==1,'未找到独立空闲的集成适配器。')
    return chosen[0]

def render(index,action,variant):
    guard(512*M)
    mini=action=='device'
    case=action+'-'+variant if action!='capture' else variant
    out=ROOT/'evidence'/'intel'/case
    out.mkdir(parents=True,exist_ok=True)
    location=ROOT/'testing'
    check(location.resolve()==location and out.resolve()==out,'路径异常。')
    env=os.environ.copy()
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP','GODOT_USER_PATH','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','USERPROFILE','HOME','__GL_SHADER_DISK_CACHE_PATH'):
        env[k]=str(location)
    env['__GL_SHADER_DISK_CACHE']='0'
    env['VISUAL_OUTPUT']=str(out);env['VISUAL_PRIVATE']=str(location);env['VISUAL_CASE']=action
    script=ROOT/'device.gd' if mini else ROOT/'intel_probe.gd'
    args=[str(ENGINE),'--path',str(PLAY),'--log-file',str(out/'godot.log'),'--rendering-method','mobile','--rendering-driver','vulkan','--gpu-index',str(index),'--audio-driver','Dummy','--disable-vsync','--resolution','128x72' if mini else '1280x720' if action!='preview' else '800x450','--position','0,0','--script',str(script)]
    if action!='perf':args+=['--fixed-fps','60','--max-fps','15']
    info=sample()
    check(info['cpu']<70 and info['available_mib']>=(1460 if mini else 2780) and info['commit_mib']>=(1700 if mini else 3600),'物理或提交余量不足。')
    print('Integrated test',action,variant,flush=True)
    result=subprocess.run(args,cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,creationflags=0x08000000,timeout=200)
    (out/'console.log').write_bytes(result.stdout)
    log=(out/'godot.log').read_text(encoding='utf-8',errors='replace') if (out/'godot.log').is_file() else result.stdout.decode('utf-8','replace')
    print(log[:800],log[-1600:],flush=True)
    check(not result.returncode and 'ERROR:' not in log and 'FAIL ' not in log and 'Intel' in log, f'错误代码 {result.returncode}')
    (out/'headroom.json').write_text(json.dumps(info,indent=2),'utf-8')
    return result.returncode

def main():
    index=choose()
    source=(ROOT/'probe.gd').read_text('utf-8')
    source=source.replace('if DisplayServer.get_name() == "headless":','if DisplayServer.get_name() == "headless" or not RenderingServer.get_video_adapter_name().contains("Intel") or RenderingServer.get_current_rendering_method() != "mobile":')
    (ROOT/'intel_probe.gd').write_text(source,'utf-8',newline='\n')
    with lock():
        try:
            for entry in sys.argv[1:]:
                variant,action=entry.split('/')
                check(variant in ('before','after','material') and action in ('device','capture','perf','clay','move','preview'),'无效项目。')
                select(variant)
                render(index,action,variant)
        finally: select('after')
if __name__=='__main__':main()