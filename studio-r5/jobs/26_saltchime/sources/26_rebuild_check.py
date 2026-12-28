"""独占临时目录内重建两个运行库，独立比对每项成员的解压后摘要。"""
from pathlib import Path
import hashlib, json, shutil, subprocess, sys, tempfile, zipfile

HOME=Path(__file__).resolve().parent.parent
LIB=Path('project/districts/glass_deep/26_saltchime')
def sha(b):
    return hashlib.sha256(b).hexdigest()

def summary(path):
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None
        assert len(z.namelist())==len(set(z.namelist()))
        entries={k:sha(z.read(k)) for k in sorted(z.namelist())}
    return sha(path.read_bytes()),entries

def run():
    check=HOME/'.local'/'validation'
    check.mkdir(parents=True,exist_ok=True)
    dst=Path(tempfile.mkdtemp(prefix='recreate26_',dir=check))
    (dst/'sources').mkdir()
    (dst/LIB).mkdir(parents=True)
    report={'方式':'仅在独立空目录复制本组生成器源码。顺次构造两个运行库，并与项目中现用字节比较。','复建':[]}
    for p in sorted((HOME/'sources').glob('*.py')):
        shutil.copyfile(p,dst/'sources'/p.name)
    for script,blob in [('26_build.py','26_vault.bin'),('audio26.py','26_music.bin')]:
        job=subprocess.run([sys.executable,'-B','sources/'+script],cwd=dst,check=True,stdout=subprocess.PIPE,encoding='utf-8')
        a,entries=summary(HOME/LIB/blob)
        b,again=summary(dst/LIB/blob)
        if script=='audio26.py':
            assert json.loads(job.stdout)==json.loads((HOME/'proof'/'26_声音量测.json').read_text(encoding='utf-8-sig'))
        assert a==b and entries==again,blob+' 复建与现用库不一致'
        report['复建'].append({'库':blob,'脚本':script,'现用SHA256':a,'重建SHA256':b,
            '成员':len(entries),'各成员摘要一致':entries==again,'整库字节一致':a==b})
    return report

if __name__=='__main__':
    print(json.dumps(run(),ensure_ascii=False,indent=2))
