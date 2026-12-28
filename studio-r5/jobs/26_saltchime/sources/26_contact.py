"""反读实物顶点，按承托面的三角形竖向求交，检查可疑间隙。不会渲染。"""
import json, math
from collections import defaultdict
import numpy as np
from vault26 import archive,arrays,placed


def hits(tri,p):
    """返回穿过给定 XZ 位置的各个三角面的高程。"""
    v=tri[:,0]
    u=tri[:,1]-v
    w=tri[:,2]-v
    det=u[:,0]*w[:,2]-w[:,0]*u[:,2]
    ok=abs(det)>1e-10
    x=p[0]-v[:,0]
    z=p[2]-v[:,2]
    a=(x*w[:,2]-z*w[:,0])/np.where(ok,det,1.)
    b=(z*u[:,0]-x*u[:,2])/np.where(ok,det,1.)
    ok&=(a>=-1e-5)&(b>=-1e-5)&(a+b<=1.00001)
    return (v[:,1]+a*u[:,1]+b*w[:,1])[ok]

def audit():
    db,geo,solid=archive()
    places=defaultdict(list)
    for row in db['places']: places[row[0]].append(row)
    specs=db['surfaces']
    def vertices(name,material):
        return np.concatenate([v for k,v,n,t,c,f in arrays(geo[name],specs[name]) if k in material])
    def triangles(name,material):
        return np.concatenate([v[f] for k,v,n,t,c,f in arrays(geo[name],specs[name]) if k in material]).astype('f8')
    def placed_tri(name,material):
        return placed(triangles(name,material),places[name][0])
    floors={}
    for name,raw in solid.items():
        count=specs[name][1][0]
        if not count: continue
        tri=np.frombuffer(raw,'<f4',count*3).reshape((-1,3,3))
        for loc in places[name]:
            mesh=placed(tri,loc)
            floors[name]=(mesh,mesh.min(axis=(0,1)),mesh.max(axis=(0,1)))
    def ground(p):
        ys=[]
        for mesh,a,b in floors.values():
            if a[0]-.001<=p[0]<=b[0]+.001 and a[2]-.001<=p[2]<=b[2]+.001:
                ys.extend(hits(mesh,p))
        return min(ys,key=lambda y:abs(y-p[1])) if ys else None
    counts=defaultdict(list)
    failed=[]
    def test(tag,name,error,tol):
        if error is None or not math.isfinite(error) or abs(error)>tol:
            failed.append([tag,name,error,tol])
        if error is not None: counts[tag].append(float(error))
    def at_floor(tag,key,v):
        h=ground(v)
        test(tag,key,None if h is None else v[1]-h,.001)
    for i,room in enumerate(db['layout']['rooms']):
        name='26_house'+str(i)
        loc=places[name][0]
        vv=vertices(name,{5})
        for idx,v in enumerate(specs[name][3]):
            if abs(v[1])>.002:continue
            tag='檐柱' if abs(v[3]-.205)<1e-4 else ('桌脚' if abs(v[3]-.071)<1e-4 else '')
            if not tag:continue
            close=np.sum((vv[:,[0,2]]-np.array(v[:3])[None,[0,2]])**2,axis=1)<(v[3]*1.09)**2
            foot=vv[close]
            if not len(foot):
                failed.append([tag,name,'无可见承托顶点'])
                continue
            at_floor(tag,name+'/'+str(idx),placed(foot[foot[:,1].argmin()],loc))
        opening=room['approach'][1]
        for j in [-1.,0.,1.]:
            mouth=placed(np.array([j,0.,room['depth']*.5]),loc)
            at_floor('平门槛',name,mouth)
            over=hits(placed_tri(name,{5,6,8}),mouth)
            if not len(over[over>1.72]) or float(over[over>1.72].min())<2.15: failed.append([name,'门楣或屋檐过低'])
    for key in ['26_memory02','26_memory03']:
        for i,v in enumerate(specs[key][3]):
            if abs(v[3]-.071)<1e-4: at_floor('旧事桌脚',key+'/'+str(i),placed(np.array(v[:3]),places[key][0]))
    tables=np.vstack([placed_tri('26_house'+str(i),{5,8}) for i in range(7)])
    for name,items in places.items():
        if not name.startswith(('26_dish','26_basket','26_jar','26_pail')): continue
        for row in items:
            at=np.array(row[1:4])
            if at[1]<.02:
                at_floor('落地器物',name,at)
            else:
                y=hits(tables,at)
                below=y[(y>=at[1]-.4)&(y<=at[1]+.003)]
                test('瓷盘与摊布' if name.startswith('26_dish') else '桌面陶器与果篮',name,
                     None if not len(below) else at[1]-below.max(),.003)
    bridge=placed_tri('26_stone_span',{5})
    for idx,row in enumerate(places['26_beacon']):
        base=np.array(row[1:4])
        if base[1]>=1. and abs(base[0])<5. and -181.<=base[2]<=-55.:
            # 桥灯基座落进木栏柱的榫窝。木柱高出安装标高约 13.5 厘米。
            top=hits(bridge,base)
            test('桥柱入榫深度与图样差',idx,None if not len(top) else top.max()-base[1]-.135,.003)
        else:
            at_floor('路灯基座中心',str(idx),base)
    river=placed_tri('26_river_cellar',{4})
    hull=vertices('26_salt_scow',{5})
    draughts=[]
    for loc in places['26_salt_scow']:
        keel=placed(hull[hull[:,1].argmin()],loc)
        levels=hits(river,keel)
        draft=None if not len(levels) else float(levels.max()-keel[1])
        draughts.append(draft)
        if draft is None or draft<.12 or draft>.39: failed.append(['船底吃水',draft])
    for g in db['layout']['gates']:
        p=np.array(g['p'])
        for side in [-5.99,-3,0,3,5.99]:
            for depth in [0.,.25,8.,15.9,16.]:
                q=p+np.asarray(g['side'])*side-np.asarray(g['axis'])*depth
                at_floor('接应石坪',g['id'],q)
    report={'接触抽查':{k:{'数目':len(v),'绝对偏差峰值米':max(map(abs,v))} for k,v in counts.items()},
            '静态船底吃水米':draughts,'异常':failed,
            '口径':'抽测各承托处的三维几何，水面未计约 0.047 米的着色波幅。未验证人物蒙皮、动态画面或真机。'}
    return report

if __name__=='__main__':
    result=audit()
    print(json.dumps(result,ensure_ascii=False,indent=2))
    if result['异常']: raise SystemExit(1)
