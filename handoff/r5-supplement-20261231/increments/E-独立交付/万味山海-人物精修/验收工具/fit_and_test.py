from stage import *
from cycle import budget,sync,capture
import gc
ensure_root(650*1024**2);budget(False)
src=ROOT/'重制/成品/source';sys.path.insert(0,str(src))
from refit import fit,NICKS,HERE
for nick in NICKS:
    record=json.loads((HERE.parent/'proof'/(nick+'.json')).read_text('utf-8'))
    if record.get('proportion',{}).get('neck_mm')==9:
        fit(nick,True);gc.collect()
sync()
budget(False);run('viewer_test',['--position','31000,31000','--max-fps','20','--resolution','1280x720','--audio-driver','Dummy','--script',ROOT/'验收工具/viewer.gd','--','review',WORK/'probe'],timeout=95)
