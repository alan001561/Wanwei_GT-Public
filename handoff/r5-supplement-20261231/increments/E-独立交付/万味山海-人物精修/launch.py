"""Open only the local preview, with its own settings and saves."""
from pathlib import Path
import ctypes, os, sys
sys.dont_write_bytecode=True
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE/'验收工具'))

def start():
    import stage
    mode=sys.argv[1] if len(sys.argv)>1 else 'viewer'
    if mode not in ('viewer','play','check','profile','review','launchtest'): return 2
    stage.verify(False)
    if mode=='check':
        assert (BASE/'验收工具'/'viewer.gd').is_file()
        return 0
    if mode=='profile':
        return stage.run('player_profile',['--headless','--script',BASE/'验收工具'/'paths.gd'],player=True)
    if mode in ('viewer','review'):
        flags=['--audio-driver','Dummy','--script',BASE/'验收工具'/'viewer.gd']
        if mode=='review':
            flags=['--position','31000,31000','--max-fps','20','--resolution','1280x720']+flags+['--','review',stage.WORK/'probe']
            return stage.run('viewer_test',flags)
        return stage.run('portrait',['--max-fps','60']+flags,player=True)
    if mode=='launchtest':
        return stage.run('game_smoke',['--position','31000,31000','--resolution','1280x720','--audio-driver','Dummy','--max-fps','25','--quit-after','90'])
    return stage.run('play',[],player=True)

if __name__=='__main__':
    try:
        code=start()
        if code: raise RuntimeError('启动未完成，返回值 '+str(code))
    except Exception as exc:
        if sys.stderr: print('未能打开本机试玩版。',exc,file=sys.stderr)
        else: ctypes.windll.user32.MessageBoxW(None,'未能打开本机试玩版。\n'+str(exc)+'\n请确认本机 D 盘和 E 盘都可用。','万味山海 · 人物精修',0x10)
        raise SystemExit(1)
