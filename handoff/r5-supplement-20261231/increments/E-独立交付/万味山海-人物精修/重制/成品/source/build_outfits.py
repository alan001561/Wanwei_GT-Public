from localmodel import *
import os,ctypes,time,gc
from tailor import garment
from jewellery import accents
from contact import contact
sys.path.insert(0,str(ROOT/'验收工具'))
from cycle import budget
from stage import WORK,ensure_root,store,sha

def process(nick):
    reserve();budget(False);ensure_root(320*1024**2);assert nick in NICKS
    stamp=time.time();m=get(nick);before=m.faces_before;counts={}
    for i,part in enumerate(m.parts):
        material=m.mats[part['material']];label=material['name']
        if i in (1,2) or label.startswith('Iris_') or label.endswith(('Spark','Wisp','Catchlight','PorcelainInk','Eye_Paint')):continue
        counts[label]=garment(m,i)
    jewellery=accents(m);ao=contact(m,32)
    out=DEST/'characters'/(nick+'.glb');temp=out.with_suffix('.working');m.save(temp);test=Model(temp)
    assert test.bones==m.bones and test.doc['animations']==m.doc['animations'] and test.faces_before>before
    assert all(len(test.get(i))==test.access[i]['count'] for surf in test.parts for i in surf['attributes'].values())
    for i,part in enumerate(test.parts):
        a,f=test.attr(i);assert f.max()<len(a['POSITION']);assert np.isfinite(a['NORMAL']).all();assert max(abs(a['WEIGHTS_0'].sum(1)-1.))<.0001
    if out.exists(): assert out.stat().st_nlink==1 and out.resolve()==out
    temp.replace(out);print(nick,before,'->',test.faces_before,jewellery,round(time.time()-stamp,1),'s',flush=True)
    log=dict(base=sha(HEAD/'overlay/voyage/characters'/(nick+'.glb')),result=sha(out),skin_bones=len(m.joints),triangles_before=before,triangles_after=test.faces_before,details=counts,relief=jewellery,contact=ao)
    proof=HERE.parent/'proof';proof.mkdir(exist_ok=True);store(proof/(nick+'.json'),log)

if __name__=='__main__':
    os.environ['TMP']=os.environ['TEMP']=str(WORK/'temp')
    ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(),0x4000)
    for n in (NICKS if 'all' in sys.argv else sys.argv[1:]):
        process(n);gc.collect()
