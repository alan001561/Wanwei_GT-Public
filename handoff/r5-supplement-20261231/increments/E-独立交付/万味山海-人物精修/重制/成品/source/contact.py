"""Ray-traced short-range occlusion with per-material color bleed. Lids and iris excluded."""
from tailor import *
import os
os.environ['OPENBLAS_NUM_THREADS']='1';os.environ['OMP_NUM_THREADS']='2'

def contact(m,samples=28):
    import open3d as o3d
    scene=o3d.t.geometry.RaycastingScene(nthreads=2);parts=[]
    for i,s in enumerate(m.parts):
        mat=m.mats[s['material']];name=mat['name'];a,f=m.attr(i)
        if mat.get('alphaMode')=='BLEND' or name.startswith('Iris_') or name.endswith(('Eye_Paint','PorcelainInk','Spark','Catchlight')): continue
        p,n=a['POSITION'],a['NORMAL'];fn=f.astype('i');scene.add_triangles(np.ascontiguousarray(p,'f'),fn.astype('uint32'));parts.append((i,a,fn))
    stats={};ids=np.arange(samples,dtype='f');r=np.sqrt((ids+.5)/samples);u=r*np.cos(ids*2.39996323);v=r*np.sin(ids*2.39996323);z=np.sqrt(1-r*r)
    for i,a,f in parts:
        p,n=a['POSITION'],a['NORMAL'];n=norm(n);a0=np.zeros(len(n),'f');axis=np.eye(3,dtype='f')[np.argmin(abs(n),axis=1)]
        t=norm(np.cross(n,axis));b=norm(np.cross(n,t));limit=.065 if i==1 else .083
        for start in range(0,len(p),4096):
            q=slice(start,start+4096);directions=t[q,None]*u[None,:,None]+b[q,None]*v[None,:,None]+n[q,None]*z[None,:,None]
            rays=np.empty((*directions.shape[:2],6),'f');rays[:,:,:3]=(p[q]+n[q]*.00123)[:,None,:];rays[:,:,3:]=directions
            hit=scene.cast_rays(o3d.core.Tensor.from_numpy(rays),nthreads=2)['t_hit'].numpy()
            a0[q]=np.mean(smooth((limit-np.minimum(hit,limit))/limit),axis=1)
        # Suppress hits on nearly coincident seams and blend the result along real surface adjacency.
        for _ in range(3):
            sums=np.zeros(len(n),'f');cnt=np.zeros(len(n),'f');means=np.mean(a0[f],axis=1)
            for j in f.T: np.add.at(sums,j,means);np.add.at(cnt,j,1.)
            a0=avg(a0,sums/np.maximum(cnt,1.),.66)
        access=m.parts[i]['attributes']['COLOR_0'];arr=a['COLOR_0'].copy();c=srgb(arr[:,:3]);warm=np.array([.22,.295,.277]);magnitude=1.
        if i==1:
            warm=np.array([.146,.221,.214]);magnitude=.79
            # Leave animated mouth, eyelid and the painted socket rim free of static occlusion shapes.
            moving=[k for k,bone in enumerate(m.bones) if bone.startswith(('Lid','Grin','WarmBrow'))]
            a0[np.any(np.isin(a['JOINTS_0'],moving)&(a['WEIGHTS_0']>.028),axis=1)]*=.18
        elif i==2:warm=np.array([.256,.265,.209]);magnitude=.85
        elif i==3:warm=np.array([.151,.19,.194]);magnitude=.93
        else:warm=np.array([.235,.242,.195])
        a0=sat((a0-.024)*1.14)*magnitude;final=c*(1.-a0[:,None]*warm);arr[:,:3]=linear(sat(final));m.put(access,arr)
        stats[str(i)]=[round(float(a0.mean()),4),round(float(a0.max()),4)]
    return stats
