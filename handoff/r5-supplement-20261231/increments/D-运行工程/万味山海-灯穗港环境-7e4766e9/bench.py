from compare import execute
from launch import sample
from prepare import ROOT,check,guard,M
import time,sys,json

def available():
    info=sample()
    return info, info['cpu']<75 and min(info['available_mib'],info['commit_mib'])>=1800 and info['commit_mib']>=2650 and max(info['gpu'])<60 and info['vram_mib']>=1600

start=time.monotonic()
for arg in sys.argv[1:]:
    variant,action=arg.split('/')
    dest=ROOT/'evidence'/((action+'-' if action in ('perf','clay','move','preview','pair') else '')+variant)
    dest.mkdir(exist_ok=True,parents=True)
    rec=[]
    while True:
        info,ok=available()
        rec.append({'time':time.strftime('%Y-%m-%d %H:%M:%S'),**info})
        if ok:
            try:
                execute([arg])
            except SystemExit as e:
                if not str(e).startswith(('显卡繁忙','当前内存')): raise
            else:
                (dest/'headroom.json').write_text(json.dumps(rec[-4:],indent=2),'utf-8')
                start=time.monotonic()
                break
        if time.monotonic()-start>1800: raise SystemExit('No safe sampling window')
        time.sleep(4)