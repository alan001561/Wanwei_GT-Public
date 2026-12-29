"""仅凭实到轨迹复核去重里程。无需引擎、寻路目标、场景或其他区数据。"""
import json,csv,math,sys,hashlib
from itertools import groupby
from pathlib import Path

base=Path(__file__).resolve().parents[2]
evidence=base/'proof'
if '--fresh' in sys.argv:evidence=base/'project'/'tests'/'.37_output'
source=evidence/'37_path_trace.csv'
full=json.loads((evidence/'37_report.json').read_text('utf8'))
paths=full['details']['paths']
with source.open('r',encoding='utf-8-sig',newline='') as fp:
    points=list(csv.reader(fp))[1:]
seen=set()
legs=[]
main=0
worst=0
chord=0
travel=0
gates=['D36_37','D37_38','D37_42']
eligible=gates+['37_carvedbeam_westloop','37_carvedbeam_eastloop']
stamps=set()
for k,group in groupby(points,key=lambda a:(a[0],a[1])):
    saved=paths['runs'][len(legs)]
    rows=list(group)
    assert k==(saved['id'],saved['direction']) and len(rows)==saved['samples']
    include=k[0] in eligible and k[1]=='正向'
    assert k not in stamps and len(rows)>2
    stamps.add(k)
    initial=len(seen)
    last=None
    length=0
    for i,row in enumerate(rows):
        assert int(row[2])==i and len(row)==12
        step=int(row[3])
        cx,cy,cz,err,acc=map(float,row[4:9])
        x,z,keep=map(int,row[9:12])
        assert bool(keep)==include
        assert abs(cx+4096-x/4096)<.00013 and abs(cz+12288-z/4096)<.00013
        assert -6144<=cx< -2048 and -680<=cy< -96 and -14336<=cz< -10240
        assert 0<=err<=.315
        if last:
            prev_step,prev_x,prev_z,prev_h,prev_acc=last
            dx=x-prev_x
            dz=z-prev_z
            a=math.sqrt(dx*dx+dz*dz)/4096
            d=math.hypot(a,cy-prev_h)
            length+=a
            # 用相邻到点的步数、三维位移与引擎累计实走量排除跨点跳跃。
            assert 0<step-prev_step and 0<acc-prev_acc<=(step-prev_step)*.138+.005
            assert d<=acc-prev_acc+.007,(k,i,d,acc-prev_acc)
            worst=max(worst,d/(step-prev_step))
            if include:
                chord+=a
                for q in range(max(0,math.floor((a-.5)*2))):
                    t=(q+1)*.5/a
                    seen.add((math.floor((prev_x+dx*t)/2048),math.floor((prev_z+dz*t)/2048)))
        last=step,x,z,cy,acc
    net=(len(seen)-initial)*.5
    if k[0] in gates:main+=net
    walk=float(rows[-1][8])-float(rows[0][8])
    travel+=walk
    assert math.isclose(net,saved['unique']) and abs(walk-saved['actual'])<.002
    legs.append(dict(route=k[0],direction=k[1],reached=len(rows),eligible=include,
                arrived_chord_m=round(length,3),measured_3d_m=round(walk,3),distinct_m=net))
assert set(eligible)=={s['route'] for s in legs if s['eligible']}
assert all((k,'倒退') in stamps for k in gates)
assert len(legs)==len(paths['runs']) and len(seen)*.5==paths['distinct_m'] and len(seen)*.5>=6000
assert abs(travel-paths['outside_m'])<.01
result=dict(method='仅用实到坐标，4096 刻度每米。对每段水平弦按 0.5 米分箱，每端至少留半米，重复格只计一次。倒退与接入支线前后重复段不计。未计城内与接应段补走。',
            sha256=hashlib.sha256(source.read_bytes()).hexdigest(),actual_samples=len(points),runs=legs,
            selected_chord_m=round(chord,3),main_distinct_m=main,distinct_m=len(seen)*.5,
            outside_measured_m=round(travel,3),maximum_chord_metres_per_step=round(worst,6),agrees_with_engine=True)
print('37 实到轨迹复算',len(points),'点，三路首次',main,'米，含联络路去重',len(seen)*.5,'米，道路累计',round(travel,3),'米')
if '--read' not in sys.argv:
    (evidence/'37_track_readback.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n','utf8')
else:
    assert json.loads((evidence/'37_track_readback.json').read_text('utf8'))==result
