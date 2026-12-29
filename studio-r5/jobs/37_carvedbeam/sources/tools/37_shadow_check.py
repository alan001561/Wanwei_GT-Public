"""只作方向射线测量。无光栅化、阴影贴图、截图或图形后端。"""
import numpy as np
import importlib.util,sys,math
from pathlib import Path

spec=importlib.util.spec_from_file_location('geometry37',Path(__file__).with_name('37_geometry_check.py'))
geo=importlib.util.module_from_spec(spec)
spec.loader.exec_module(geo)
layout=geo.data('layout')
district=geo.data('district')
receiver=-7.88
lower=(-7.891,.341,-23.222)
upper=(11.5,12.,-7.1)
window=np.array([-6.3975,1.044,-18.966])
plane=[]
items=[]
tags=[]
cache={}

def add(key,origin,angle,scale):
    if key not in cache:
        p,_,_,mi,idx=geo.form(key,layout['parts'].get(key,[0])[0])
        cache[key]=(p,idx,mi,p.min(0),p.max(0))
    p,idx,mi,lo,hi=cache[key]
    radius=max(np.linalg.norm(lo),np.linalg.norm(hi))*max(scale)
    if np.any(origin+radius<lower) or np.any(origin-radius>upper):return
    pts=geo.rotate(p*scale,angle)+origin
    if np.any(pts.max(0)<lower) or np.any(pts.min(0)>upper):return
    faces=pts[idx]
    keep=np.all((faces.max(1)>=lower)&(faces.min(1)<=upper),axis=1)
    faces=faces[keep]
    if key=='hall2':
        earth=(mi[idx[keep,0],0]==geo.EARTH)&np.all(abs(faces[:,:,0]-receiver)<.00005,1)
        plane.extend(faces[earth])
    tag=1 if key=='screen2' and np.linalg.norm(origin-window)<.001 else 0
    items.append(faces)
    tags.extend([tag]*len(faces))

def along(faces,points,ray,start=receiver):
    """用射线在两个正交坐标上的投影先排除三角形，再用重心坐标求深度。"""
    projected=faces[:,:,1:]-ray[None,None,1:]/ray[0]*(faces[:,:,:1]-start)
    low=projected.min(1)
    high=projected.max(1)
    q=np.all((low<=points.max(0))&(high>=points.min(0)),axis=1)
    a,b,c=[projected[q,i,:] for i in range(3)]
    b=b-a
    c=c-a
    depth=(faces[q,:,0]-start)/ray[0]
    det=b[:,0]*c[:,1]-b[:,1]*c[:,0]
    nonzero=abs(det)>1e-10
    lo,hi=low[q][nonzero],high[q][nonzero]
    a,b,c,det,depth=a[nonzero],b[nonzero],c[nonzero],det[nonzero],depth[nonzero]
    near=np.full(len(points),1e5)
    for j in range(len(a)):
        ok=(points[:,0]>=lo[j,0])&(points[:,0]<=hi[j,0])&(points[:,1]>=lo[j,1])&(points[:,1]<=hi[j,1])
        indices=np.flatnonzero(ok)
        if not len(indices):continue
        d=points[indices]-a[j]
        s=(d[:,0]*c[j,1]-d[:,1]*c[j,0])/det[j]
        t=(b[j,0]*d[:,1]-b[j,1]*d[:,0])/det[j]
        dist=depth[j,0]*(1.-s-t)+depth[j,1]*s+depth[j,2]*t
        use=(s>=-1e-7)&(t>=-1e-7)&(s+t<=1.0000001)&(dist>=.001)
        near[indices[use]]=np.minimum(near[indices[use]],dist[use])
    return near

def run():
    for key,o,a,s,t in layout['objects']:
        if key=='lamp' or t==4:continue
        add(key,np.array(o),a,s)
    for d in district['doors']:
        for side in (-1,1):
            point=np.array(d['p'])+geo.rotate(np.array([side*1.57,0,0]),d['angle'])
            for kind in ['leaf','pivot']:add(kind+str(d['style']),point,d['angle']+math.pi/2,[1,1,1])
    assert len(plane)>0
    mesh=np.concatenate(items,0)
    actual=np.array(tags)==1
    assert actual.sum()>0
    # 随机测点取自成品左壁下槛与侧缝泥金面。无固定像素阵列。
    rng=np.random.default_rng(37354)
    pts=rng.uniform([.388,-22.762],[2.688,-19.263],size=(16538,2))
    rx=np.array(plane)
    pts=pts[along(rx,pts,np.array([1.,0,0]),receiver-.03)<.07]
    assert len(pts)>1500
    out=[]
    shadows=[]
    for drift in (-.111,0.,.111):
        yaw=math.radians(39)+drift
        pitch=math.radians(36)
        direction=np.array([math.sin(yaw)*math.cos(pitch),math.sin(pitch),math.cos(yaw)*math.cos(pitch)])
        t=(window[2]-pts[:,1])/direction[2]
        u=receiver+direction[0]*t-window[0]
        v=pts[:,0]+direction[1]*t-window[1]
        on=(abs(u)<.862)&(v>.11)&(v<1.732)
        wall=along(mesh[~actual],pts,direction)
        window_hit=along(mesh[actual],pts,direction)
        through=on&(wall>11.0)
        shadow=through&(window_hit<11.0)
        lit=through&~shadow
        shadows.append(shadow)
        out.append(dict(yaw_degrees=round(math.degrees(yaw),4),unblocked_except_screen=int(through.sum()),
            blocked_by_grille=int(shadow.sum()),open_to_11m=int(lit.sum())))
        print('37 晴昼方位',out[-1]['yaw_degrees'],'度，花棂拦截',shadow.sum(),'，窗孔可通',lit.sum())
    changed=int(np.count_nonzero(shadows[0]^shadows[2]))
    report=dict(method='几何方向探针。只比较前十一米内的高档静态遮挡和打开的门扇，灯体与远壳不投影。未含 GPU、亮度和真实阴影质量。',
        window=window.tolist(),wall_x=receiver,receiver_surface='如合工坊西墙泥金层',pitch_degrees=-36,
        wall_samples=len(pts),triangle_candidates=len(mesh),results=out,changed_grille_hits=changed)
    geo.write_json(geo.ROOT/'proof'/'37_shadow_paths.json',report)
    if min(min(r['blocked_by_grille'],r['open_to_11m']) for r in out)<8 or changed<41:return 1
    print('37 墙面探针',len(pts),'，两个摆角间花棂拦截状态变化',changed,'。不计为真绘。')
    return 0

if __name__=='__main__':sys.exit(run())
