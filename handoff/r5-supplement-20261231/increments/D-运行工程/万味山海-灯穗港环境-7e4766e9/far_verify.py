from far import *
from prepare import SOURCE, MANIFEST, CHANGED, files
from PIL import Image
import numpy as np, zipfile,hashlib
from statistics import median

guard(128*M)
def data(p):return json.loads(p.read_text('utf-8'))
def ev(tag,p='views.json'):return E/('far-'+tag)/p
def load(tag,p='views.json'):return data(ev(tag,p))

def px(shot):
    with Image.open(ev('rope-locked',shot+'.png')) as im:return np.array(im)[395:450,651:766,:3].astype('float64')
for tag in ('before','refined','final','rope-locked','orientation','land-final','check-final','sea-final','smoke-final','launch-test','compare-a1','compare-a2','compare-b1','compare-b2'):
    log=ev(tag,'godot.log').read_text('utf-8',errors='replace')
    assert 'ERROR:' not in log and 'FAIL ' not in log and ('PASS' in log or 'CAPE harbor_final.zip' in log),tag
for t in ['candidate','after']:
    path=ROOT/('harbor_final.zip' if t=='candidate' else 'cape.zip')
    with zipfile.ZipFile(path) as z:assert sorted(z.namelist())==sorted(p.as_posix() for p in pieces(t)) and all(z.read(p.as_posix())==src.read_bytes() for p,src in pieces(t).items())
    expect={str(p):digest(src) for p,src in pieces(t).items()}
    tags=['final','compare-b1','compare-b2','orientation','land-final','check-final','sea-final','smoke-final'] if t=='candidate' else ['refined','rope-locked']
    for tag in tags:assert load(tag,'variant.json')==expect,tag
pinned=('view','position','rotation','fov','weather','weather_name','low','sun','resolution','method','gpu','godot','msaa','warmup')
views=load('before');assert len(views)==14
for tag in ['refined','final']:
    v=load(tag);assert len(v)==len(views)
    for old,new in zip(views,v):
        assert not [k for k in pinned if old[k]!=new[k]],(tag,old['view'],[(k,old[k],new[k]) for k in pinned if old[k]!=new[k]])
        for f in ('before',tag):
            with Image.open(ev(f,old['view']+'.png')) as im:assert im.size==(1280,720);im.verify()
source=load('rope-locked');assert len(source)==6
for a,b in zip(source[::2],source[1::2]):
    assert all(a[k]==b[k] for k in a if k not in ('shot','flipped_faces')) and a['flipped_faces']==0 and b['flipped_faces']==1500
geo=load('orientation','geometry-after.json');assert geo['winding']['same_attributes_and_triangle_members'] and geo['winding']['after']['negative']==1500 and geo['rope']['degenerate']==0 and len(geo['collision'])==20
before,after=px('faces-before'),px('faces-after')
front=(after[:,:,1]>=221)&(after[:,:,0]<146)&(after[:,:,0]>121)
back=(before[:,:,0]>=200)&(before[:,:,1]<158)&(before[:,:,0]>before[:,:,1]+62)
rope=front&back
print('roi',front.sum(),back.sum(),rope.sum(),np.percentile(after[:,:,2][rope],[10,20,50,80,90]) if rope.any() else None)
print('before',before[front][:10])
assert rope.sum()>1200
up=rope&(after[:,:,2]>=208);rim=rope&(after[:,:,2]<145)
assert up.sum()>300 and rim.sum()>48
visual={}
for weather in ['clear','rain']:
    arr={}
    for side in ['before','after']:
        luma=px(weather+'-'+side)@[.2126,.7152,.0722]
        arr[side]={'upper':round(float(luma[up].mean()),2),'lower':round(float(luma[rim].mean()),2)}
    visual[weather]=arr
    print(weather,arr)
    assert arr['after']['upper']>arr['before']['upper'] and arr['after']['lower']<arr['before']['lower']
rope_report={'roi_xyxy_exclusive':[651,395,766,450],'method':'Matched red-to-green FRONT_FACING pixels in diagnostic pair. UV2 linen ID, blue channel encodes vertex NORMAL.y. B>=208 upper, B<145 lower. Original material snapshots, mean 8-bit display Y prime, 0.2126R+0.7152G+0.0722B. No linear light assumption.','matched':int(rope.sum()),'upper_count':int(up.sum()),'lower_count':int(rim.sum()),'luma':visual,'geometry':geo['rope'],'orientation':geo['winding']}
(E/'rope-validation.json').write_text(json.dumps(rope_report,ensure_ascii=False,indent=2),'utf-8')
blocks={k:load('compare-'+k) for k in ['a1','b1','b2','a2']};timing={}
for i,rec in enumerate(blocks['a1']):
    stats={};label=rec['view']
    for variant in ['a','b']:
        rows=[blocks[variant+k][i] for k in ['1','2']]
        assert all(all(row[k]==rec[k] for k in pinned) for row in rows) and all(row['warmup']==48 and len(row['frames'])==240 for row in rows)
        frames=sorted(f for row in rows for f in row['frames']);assert len(frames)==480
        stats['before' if variant=='a' else 'final']={'median_ms':round(median(frames),5),'p95_ms':frames[455],'p99_ms':frames[475],'draw_calls':[r['draws'] for r in rows],'primitives':[r['triangles'] for r in rows]}
    timing[label]=stats;print(label,stats)
assert len(timing)==5
out={'before':'近景里程碑','after':'半月湾远景与盘绳修复','matching_views':[r['view'] for r in views],'view_keys':list(pinned),'ground':load('land-final','ground.json'),'sea_trial':ev('sea-final','godot.log').read_text('utf-8').strip().splitlines()[-1],'play':'VOYAGE PASS failures=0','smoke':'65 frames in independent test profile','rope':rope_report,'timing_ms':timing,'timing_order':['far-compare-'+k for k in blocks],'timing_reference':'4 separate processes A B B A, 5 camera positions per run, warmup 48 + 240 frame_post_draw intervals each. 480 per variant/view. Nearest-rank P95. Earlier far-timing captures use terrain only, independent of final measurement.','launch':'play-far.cmd','overlay_sha256':digest(ROOT/'harbor_final.zip'),'overlay_files':load('final','variant.json')}
(E/'far-validation.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),'utf-8')
print('Verifying full manifest...',flush=True)
meta=files();assert len(meta)==1376
count=0;total=0
for rel,(sz,sha) in meta.items():
    old=SOURCE/rel;current=PLAY/rel
    assert old.resolve()==old and current.resolve()==current and current.stat().st_nlink==1
    if sha is None:sha=digest(old)
    else:assert digest(old)==sha and old.stat().st_size==sz,rel
    expected=digest(ROOT/'edited'/rel) if rel in CHANGED else sha
    assert digest(current)==expected,rel
    count+=1;total+=sz
assert not (PLAY/NEW).exists() and digest(PLAY/'ready.json')==MANIFEST
out['source_files_checked']=count;out['source_bytes_checked']=total;out['near_milestone_files']=sorted(CHANGED);out['source_manifest_sha256']=MANIFEST
(E/'far-validation.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),'utf-8')
print('FULL PASS',count,total)