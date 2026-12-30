from prepare import ROOT,PLAY,STREET,CHANGED,check,digest,guard,M,mem
import os,sys,subprocess,shutil,time,json,ctypes,contextlib
from pathlib import Path
from launch import run

@contextlib.contextmanager
def lock():
    h=ctypes.windll.kernel32.CreateMutexW(None,False,'Local\\WanweiHarbor7e4766e9')
    check(h and ctypes.windll.kernel32.GetLastError()!=183,'另一个运行实例持有副本。')
    try: yield
    finally: ctypes.windll.kernel32.CloseHandle(h)

def select(which):
    guard(M)
    check(which in ('before','after','material'),'非法版本名')
    for rel in sorted(CHANGED):
        old=ROOT/'source'/rel;new=ROOT/'edited'/rel;path=PLAY/rel
        check(path.resolve()==path and path.stat().st_nlink==1 and digest(path) in {digest(old),digest(new)},'请检查手动更改 '+rel)
        desired=new if rel=='project.godot' or which=='after' or (which=='material' and rel.endswith('joinery.gd')) else old
        if digest(path)!=digest(desired):
            tmp=path.with_suffix('.switch');check(not tmp.exists(),'上次切换未完成')
            with tmp.open('xb') as f:f.write(desired.read_bytes())
            os.replace(tmp,path)
        check(digest(path)==digest(desired),'源件校验失败')
    print('Verified variant',which,flush=True)

def execute(tasks):
    with lock():
        try:
            for entry in tasks:
                which,action=entry.split('/')
                select(which)
                if action=='only':continue
                case=which if action not in ('check','journey','lint','geometry') else action
                run(action,case)
        finally:select('after')
if __name__=='__main__': execute(sys.argv[1:])