from prepare import ROOT,PLAY,STREET,ENGINE,M,guard,digest,check
from launch import sample
from compare import lock
import os,sys,subprocess,time,zipfile
from pathlib import Path

def launch(smoke=False):
    guard(512*M)
    pack=ROOT/'harbor_final.zip'
    runner=ROOT/'cape_start.gd'
    check(pack.resolve()==pack and runner.resolve()==runner and PLAY.resolve()==PLAY,'入口路径异常。')
    check(digest(pack)=='219e320b0134f6ae97991fd420a817840516dc8a75855494227d85a86a7dc46a' and digest(runner)=='afbd9902ae92d4e7e9581233cc7745eb28f72736533194b6f2ecce703bfa5230','覆盖文件不匹配。')
    check(ENGINE.resolve()==ENGINE and digest(ENGINE)=='8c7728414c31641c0ce9411dc0e00f2f06915890d7fbf94e63b6592379ee491c','缺少本机 Godot 4.8。')
    check(digest(PLAY/'project.godot')=='075c518da702bbac67763b39f646877ed134eabe3bf8990dbb500a6718ce7462' and digest(PLAY/STREET/'joinery.gd')=='3a47412e4a2ef2c85b28202b6c9db3476e9d1723faa2aa6c5a1e12cc000c841a' and digest(PLAY/STREET/'dockyard.gd')=='fa59079c545587513a2ad259b2c9cb28e867cfb4e3ad28993ad1e9f35d94a9da','近景源件已变化。')
    profile=ROOT/('testing' if smoke else 'player-far');out=ROOT/'evidence'/('far-launch-test' if smoke else 'far-play')
    for place in [profile,out]:
        check(place.resolve()==place,'目录有重定向。');place.mkdir(exist_ok=True,parents=True)
    env=os.environ.copy()
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP','GODOT_USER_PATH','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','USERPROFILE','HOME','__GL_SHADER_DISK_CACHE_PATH'):env[k]=str(profile)
    env.update(__GL_SHADER_DISK_CACHE='0',VISUAL_PRIVATE=str(profile),VISUAL_CASE='smoke' if smoke else 'play',DENGSUI_PACK=str(pack),DENGSUI_PROBE='')
    cmd=[str(ENGINE),'--path',str(PLAY),'--log-file',str(out/'godot.log'),'--script',str(runner)]
    if smoke:cmd+=['--audio-driver','Dummy','--quit-after','65','--max-fps','30']
    start=time.monotonic()
    while True:
        info=sample()
        if info['cpu']<86 and info['available_mib']>=1800 and info['commit_mib']>=2650 and max(info['gpu'])<70 and info['vram_mib']>=1650:break
        if time.monotonic()-start>(2400 if smoke else 60):raise SystemExit('显卡或内存正忙，暂缓启动。')
        print('当前有其他应用占用显卡或内存，正在等待。',flush=True);time.sleep(5)
    with lock():
        status=subprocess.call(cmd,cwd=ROOT,env=env,timeout=300 if smoke else None,creationflags=0x08000000 if smoke else 0)
    if smoke:
        text=(out/'godot.log').read_text('utf-8',errors='replace')
        check(not status and 'CAPE harbor_final.zip ca9ccbc934988f 6cb17e76cd5adb' in text and 'ERROR:' not in text,'启动试验未通过。')
        print('PLAY FAR SMOKE PASS')
    return status
if __name__=='__main__':sys.exit(launch(sys.argv[1:]==['--smoke']))