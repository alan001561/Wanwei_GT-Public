"""Local working set for the current cast. All distances in the guide editor are cm from eye level."""
from pathlib import Path
import sys, json, shutil
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2];TOOLS=ROOT/'验收工具';OUT=HERE.parent/'overlay/voyage'
sys.path[:0]=[str(TOOLS),str(HERE.parents[1]/'成品/source'),str(HERE.parents[1]/'头部/source')]
import stage,cycle
from stage import store,sha,check,ensure_root,WORK,PLAY,GB
from localmodel import Model,islands,norm,srgb,linear,color,np,components
from face import Surface,SKINS,ROSTER,LOOK,sm,sat,seq,lerp,rgbmix,bell,ramp
OLD=stage.PATCH/'voyage';WORKING=WORK/'hair';TABLE=stage.PATCH.parent/'proof'
CAST='zongzi guihua tanghulu_winter tanghulu_spring youtiao hongshu guokui lvdou taohua ciba tangyuan hetao xueli tuanzi tangou'.split()
def guard(mb=25):
    ensure_root(4*GB)
    total,_,free=shutil.disk_usage(ROOT)
    check(total==379547807744 and free>max(.15*total,50*GB)+mb*1024**2,'E 盘保护线')
    for p in (WORKING,OUT):check(p.resolve()==p,'工作路径无效')
def base(n):
    assert n in CAST
    row=json.loads((TABLE/(n+'.json')).read_text('utf-8'));p=OLD/'characters'/(n+'.glb');assert sha(p)==row['result']
    m=Model(p);m.eye=row['proportion']['eye_y'];m.zero=np.array([0,m.eye,0.]);m.source=row['result']
    return m

def describe(n):
    m=base(n);a,f,cc=components(m,2);v=(a['POSITION']-m.zero)*100;rgb=srgb(a['COLOR_0'][:,:3]);uv=a['TEXCOORD_0'];bones=a['JOINTS_0'];ww=a['WEIGHTS_0']
    print(n,len(cc),len(v),np.round(v.min(0),2),np.round(v.max(0),2),[m.bones[i] for i in np.unique(bones[ww>.0003])]);rows=[]
    for k,(q,fi) in enumerate(cc):
        q=np.sort(q);pts=v[q];j=bones[q];w=ww[q]; names=[m.bones[h] for h in np.unique(j[w>.0001])];typ=np.bincount(np.abs(np.diff(f[fi],axis=1)).ravel().astype(int));typ[:2]=0
        rows.append('%3d %4d %2d '%(k,len(q),typ.argmax())+' '.join(' '.join('%4.1f'%x for x in u) for u in (pts.min(0),pts.max(0)))+' '+bytes(np.rint(rgb[q].mean(0)*255).astype('u1')).hex()+' '+' '.join('%.2f'%x for x in np.r_[uv[q].min(0),uv[q].max(0)])+' '+','.join(names))
    (WORKING/'study'/(n+'.txt')).write_text('\n'.join(rows),'utf-8')
if __name__=='__main__':
    guard();cycle.budget(False)
    for name in sys.argv[1:] or CAST:describe(name)
