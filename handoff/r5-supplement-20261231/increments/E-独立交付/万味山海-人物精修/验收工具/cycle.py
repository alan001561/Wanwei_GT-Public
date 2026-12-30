"""Integrate changed artwork, check all imports, and run only the requested local QA steps."""
from stage import *
from ctypes import wintypes

class Memory(ctypes.Structure):
    _fields_=[('dwLength',wintypes.DWORD),('dwMemoryLoad',wintypes.DWORD)]+[(f,ctypes.c_ulonglong) for f in ('total','avail','commit','freecommit','vsize','vfree','unused')]

def budget(heavy=True):
    info=Memory(); info.dwLength=ctypes.sizeof(info)
    check(ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(info)),'无法取得本机资源余量')
    print('AVAILABLE RAM',round(info.avail/GB,3),'GiB, commit',round(info.freecommit/GB,3),'GiB',flush=True)
    check(info.avail>GB and info.freecommit>(1100 if heavy else 390)*1024**2,'当前可用内存偏低，保留断点')

def sync():
    ensure_root(GB); budget(False)
    assets=list((PATCH/'voyage/characters').glob('*.glb'))
    check(len(assets)==15,'人物尚未交齐')
    dirty=[]
    for p in assets:
        target=PLAY/'voyage/characters'/p.name
        if sha(p)!=sha(target) or not any(('source_md5="'+sha(p,'md5')+'"') in stamp.read_text(encoding='utf-8') for stamp in (PLAY/'.godot/imported').glob(p.name+'-*.md5')): dirty.append(p.name)
    print('MODELS FOR REIMPORT',len(dirty),dirty,flush=True)
    apply_overlay()
    if dirty:
        run('import',['--headless','--import','--single-threaded-scene','--max-fps','20'])
    seal(); verify(True)
    current=json.loads((WORK/'overlay.json').read_text(encoding='utf-8'))
    check(len([k for k in current['files'] if k.endswith('.glb')])==15,'15套人物未能全部更新')
    print('OVERLAY SHA',sha(WORK/'overlay.json')[:12],flush=True)

def capture(folder,mode):
    check(re.fullmatch('[a-z0-9_-]+',folder) and folder!='baseline','检查输出目录')
    budget(); out=WORK/folder; out.mkdir(exist_ok=True)
    check(out.resolve()==out,'输出目录不符')
    run(folder,['--audio-driver','Dummy','--resolution','1280x720','--position','31000,31000','--max-fps','26','--disable-vsync','--script',ROOT/'验收工具/harbor_review.gd','--',out,mode])
    baseline={r['image']:r for r in json.loads((WORK/'baseline/frames-all.json').read_text(encoding='utf-8'))}
    rows=json.loads((out/('frames-'+mode+'.json')).read_text(encoding='utf-8'))
    for row in rows:
        source=baseline[row['image']]
        for field in ['camera','fov','size','pose','time','weather']:
            check(row[field]==source[field],row['image']+' '+field+' 机位不一致 '+str([source[field],row[field]]))
    store(out/'version.json',{'stage':sha(WORK/'overlay.json'),'manifest':sha(PLAY/'ready.json'),'shots':len(rows),'match':True})
    print('MATCHED CAMERAS',len(rows),flush=True)

if __name__=='__main__':
    for action in sys.argv[1:]:
        if action=='sync': sync()
        elif action.startswith('frames='):
            output,scope=action[7:].split(','); capture(output,scope)
        elif action in ('neighbor_test','check','journey'):
            budget(False)
            run(action,['--headless','--fixed-fps','60','--script','res://voyage/'+action+'.gd'])
            log=(WORK/'logs'/(action+'.log')).read_text(encoding='utf-8')
            expected={'check':'VOYAGE PASS failures=0','neighbor_test':'GUESTS PASS met=14 styles=15','journey':'JOURNEY PASS failures=0'}[action]
            check(expected in log,'验收缺少结论 '+expected)
            store(WORK/'logs'/(action+'.json'),{'tag':action,'stage':sha(WORK/'overlay.json'),'result':expected,'actual':log.splitlines()[-3:]})
        else: raise ValueError(action)
