from pathlib import Path
import sys, shutil, hashlib, json, math
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
HEAD=HERE.parents[1]/'头部'
JOBS=Path(r'E:\AI总控中心\项目\ChatGPT\开放世界网站\.worktrees\gt-candidate\jobs\17_characters')
DEST=HERE.parent/'overlay'/'voyage'
sys.path.insert(0,str(HEAD/'source'))
from glb import Model,islands,norm,srgb,linear,color,np
NICKS='youtiao hongshu guokui zongzi lvdou taohua ciba guihua tangyuan hetao xueli tuanzi tangou tanghulu_winter tanghulu_spring'.split()
A=NICKS[:4];B=NICKS[4:8];C=NICKS[8:13];D=NICKS[13:]
def get(nick):
    return Model(HEAD/'overlay'/'voyage'/'characters'/(nick+'.glb'))
def reserve():
    size,_,free=shutil.disk_usage(ROOT)
    assert size==379547807744 and free>max(size*.15,50*1024**3)+420*1024**2 and ROOT.stat().st_dev==339602925422837890 and DEST.resolve()==DEST

def components(m,si):
    a,f=m.attr(si);p=a['POSITION'];n=len(p); cc=islands(f,n);labels=np.empty(n,'i')
    for i,q in enumerate(cc):labels[q]=i
    fi=labels[f[:,0]]; spans=np.split(np.argsort(fi,kind='stable'),np.cumsum(np.bincount(fi,minlength=len(cc)))[:-1]);return a,f.astype('i'),list(zip(cc,spans))

def parts(m,i,limit=.16):
    a,f,chunks=components(m,i);v=a['POSITION'];co=srgb(a['COLOR_0'][:,:3]);print(m.name,i,m.mats[m.parts[i]['material']]['name'],len(chunks))
    for k,(q,ix) in enumerate(chunks):
        p=v[q];size=np.ptp(p,axis=0);c=(p.max(0)+p.min(0))/2
        if np.linalg.norm(size)<limit or c[0]<-.04:continue
        bones=np.bincount(a['JOINTS_0'][q,0]);bk=m.bones[bones.argmax()];rgb=bytes(np.rint(co[q].mean(0)*255).astype('u1')).hex();uv=a.get('TEXCOORD_1',a.get('TEXCOORD_0'));uvs='' if uv is None else str(np.round(np.ptp(uv[q],axis=0),2))
        print('%3d %4d %4d'%(k,len(q),len(ix)),*[' '.join('%3d'%round(z*100) for z in w) for w in (c,size)],bk,rgb,uvs)
if __name__=='__main__':
    for arg in sys.argv[1:]:
        nick,*args=arg.split(':');m=get(nick); parts(m,int(args[0]) if args else 0,float(args[1]) if len(args)>1 else .17)
