"""只读引擎导出的骨骼位移记录和两份游戏 GLB，比较闭眼的正交遮挡。"""
from blink_trial import BASE,DIST,KEYS,store,TMP
from watch46 import read,guard,resource
from lid_cover import geometry_at,project,LOOKS
from eye_depth_check import gl,mmap,geometry,digest,selftest
from pathlib import Path
import json,sys

def measure(row):
    key=row['key'];p=BASE/row['model'];rec=DIST/(key+'.json');q=read(rec)
    assert p.resolve().is_relative_to(BASE) and digest(p)==row['sha256']==q['model']['model']
    assert digest(DIST/q['output'])==q['log'] and all(digest(DIST/x)==s for x,s in q['scripts'].items())
    r=q['result'];assert r['actor']==key and r['samples']==9384 and not r['errors']
    observations=[]
    with p.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as source:
        g=gl.Binary(source);_,pts,centers=geometry(g)
        assert len(pts)==2796 and len(centers)==5048
        for clip,z in r['clips'].items():
            assert z['source_after_mm']==z['corrected_at_peak_mm']==0.
            assert len(z['eyes'])==10 and all(t[-2:]==[0.,0.] for t in z['eyes'])
            for label,t in [('source',z['source_time']),('peak',z['time'])]:
                pose=z[label+'_pose'];raw=geometry_at(g,pose)
                assert len(raw['eyelid'])==2392 and -pose['lidMask'][2]>47.
                # Fully engaged. The old and new controllers discard the authored XYZ and add a zero-Z offset.
                for angle in (0,-30,30):
                    rr=project(raw,dict(vert=pts,center=centers),angle,pose)
                    assert [(a['dx'],a['dy']) for a in rr]==LOOKS and all(not a['uncovered'] for a in rr)
                    observations.append(dict(clip=clip,at=label,time_s=t,depth_mm=-pose['lidMask'][2],angle=angle,baseline=rr,corrected_at_all_five=rr[0]))
                    print(key,clip,label,angle,[(sum(a['front'].values()),round(a['peak'],5)) for a in rr],flush=True)
    return dict(key=key,glb=row['sha256'],engine_json=digest(rec),samples_per_gaze=len(pts)+len(centers),scenes=observations)

def run():
    guard();selftest();rows=[r for r in read(BASE/'人物验收数据.json')['rows'] if r['key'] in KEYS]
    assert tuple(z['key'] for z in rows)==KEYS
    for r in rows:
        name='引擎闭眼遮挡-'+r['key']+'.json';dest=DIST/name
        meta={f:digest(TMP/f) for f in ('lid_cover.py','eye_depth_check.py','engine_cover46.py')}
        if dest.exists():
            old=read(dest);assert meta==old['algorithms'] and old['engine_json']==digest(DIST/(r['key']+'.json')) and old['glb']==r['sha256'];continue
        if min(resource.memory()[1:])<1100*2**20:print('内存余量低，保留进度');return
        a=measure(r);a['algorithms']=meta
        assert len(a['scenes'])==12
        store(name,(json.dumps(a,ensure_ascii=False,indent=1)+'\n').encode())
    store('engine_cover46.py',(TMP/'engine_cover46.py').read_bytes())
    rows=[z for key in KEYS for z in read(DIST/('引擎闭眼遮挡-'+key+'.json'))['scenes']]
    for label in ('source','peak'):
        v=[z for z in rows if z['at']==label]
        for version,x in [('原始',[a for z in v for a in z['baseline']]),('回中',[z['corrected_at_all_five'] for z in v for j in range(5)])]:
            print(label,version,len(x),sum(bool(a['front']) for a in x),max(a['peak'] for a in x),max(x,key=lambda a:a['peak'])['front'],{k:sum(a['parts'].get(k,0) for a in x) for k in ['colored','white','glint']})
if __name__=='__main__':run()
