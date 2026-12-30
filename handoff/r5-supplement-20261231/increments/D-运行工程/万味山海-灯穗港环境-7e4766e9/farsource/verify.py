from prepare import ROOT,PLAY,CHANGED,check,guard,M,digest,mem
from pathlib import Path
import json,statistics,math,struct,datetime,sys,difflib,os
E=ROOT/'evidence'
MATCH=['view','position','rotation','fov','resolution','godot','gpu','method','msaa','sun','weather','low']
def read(name):return json.loads((E/name/'views.json').read_text('utf-8'))
def assert_same(a,b):
    for key in MATCH:check(a[key]==b[key],str((key,a.get(key),b.get(key))))
def frame(x):
    f=sorted(x)
    return dict(count=len(f),median_ms=round(statistics.median(f),6),p95_ms=round(f[math.ceil(len(f)*.95)-1],6),p99_ms=round(f[math.ceil(len(f)*.99)-1],6),max_ms=max(f),over_16_67=sum(t>16.67 for t in f))
def stats(x):
    r=frame(x['frames']);check(len(x['frames'])==240 and all(abs(x[key]-r[key])<1e-5 for key in ['median_ms','p95_ms','p99_ms']), '帧时校验失败')
    return r
def audit():
    guard(16*M)
    check(min(mem())>650,'资源不足')
    out={'as_of':datetime.datetime.now().astimezone().isoformat(),'sources':{},'captures':{},'separate_runs':{},'paired_runs':{},'additional':{}}
    for p in sorted(CHANGED):
        out['sources'][p]={'before':digest(ROOT/'source'/p),'after':digest(ROOT/'edited'/p)}
    baseline={};perf={}
    for side in ['before','after']:
        baseline[side]={x['view']:x for x in read(side)}
        perf[side]={x['view']:x for x in read('perf-'+side)}
        out['separate_runs'][side]={x['view']:stats(x) for x in perf[side].values()}
    for k,x in baseline['before'].items():
        y=baseline['after'][k];assert_same(x,y)
        imgs={}
        for side in ['before','after']:
            p=E/side/(k+'.png')
            with p.open('rb') as f:
                header=f.read(24)
            check(header[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',header[16:24])==(1280,720),str(p))
            imgs[side]=digest(p)
        out['captures'][k]={**imgs,'draws':[x['draws'],y['draws']],'triangles':[x['triangles'],y['triangles']], 'same_camera_light_quality':True}
        if k in perf['before']:
            for side in ['before','after']:
                assert_same(baseline[side][k],perf[side][k])
    geom=[json.loads((E/'geometry'/('geometry-'+v+'.json')).read_text('utf-8')) for v in ('before','after')]
    check(geom[0]['collision']==geom[1]['collision'],'碰撞发生变化')
    out['geometry']={'unchanged_collisions':len(geom[0]['collision']),'rope':geom[1]['rope'],'triangles':[g['triangles'] for g in geom]}
    out['voyage']='VOYAGE PASS failures=0' in (E/'check/godot.log').read_text('utf-8')
    for key in ['move-after','clay-before','clay-after']:
        if (E/key/'views.json').is_file():
            out['additional'][key]=[v['view'] for v in read(key)]
    if (E/'pair-after/views.json').is_file():
        rows=read('pair-after')
        print('Pair records',len(rows))
        if len(rows)==12:
            for name in ('harbor','dock','low'):
                xx=[x for x in rows if x['view']==name]
                check([x['variant'] for x in xx]==['before','after','after','before'],'交替顺序异常')
                merged={}
                checks=[]
                for x in xx:
                    ref=perf[x['variant']][name];assert_same(ref,x)
                    checks.append(dict(variant=x['variant'],draws=x['draws'],triangles=x['triangles'],expected_draws=ref['draws'],expected_triangles=ref['triangles'],**stats(x)))
                    print(name,x['variant'],x['draws'],ref['draws'],x['triangles'],ref['triangles'],x['median_ms'],x['p95_ms'])
                    merged.setdefault(x['variant'],[]).extend(x['frames'])
                out['paired_runs'][name]={'runs':checks,**{k:frame(v) for k,v in merged.items()}}
                print(name,frame(merged['before']),frame(merged['after']))
    (E/'validation.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),'utf-8')
    print('Camera matches',len(out['captures']),'route',out['voyage'],'geometry',out['geometry'],'additional',out['additional'])
if __name__=='__main__':audit()