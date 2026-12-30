from pathlib import Path
from localmodel import *
import subprocess
import ctypes
sys.path.insert(0,str(ROOT/'验收工具'))
from cycle import budget
from stage import ensure_root
assert __name__=='__main__'
ensure_root(330*1024**2); reserve()
for nick in ['guihua','tanghulu_winter','tanghulu_spring','xueli']+[x for x in NICKS if x not in ('guihua','tanghulu_winter','tanghulu_spring','xueli')]:
    p=DEST/'characters'/(nick+'.glb');log=HERE.parent/'proof'/(nick+'.json')
    if p.exists() and log.exists() and hashlib.sha256(p.read_bytes()).hexdigest()==json.loads(log.read_text('utf-8'))['result']:continue
    budget(True)
    subprocess.run([sys.executable,'-B','-X','utf8',str(HERE/'build_outfits.py'),nick],check=True,creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS|subprocess.CREATE_NO_WINDOW)
