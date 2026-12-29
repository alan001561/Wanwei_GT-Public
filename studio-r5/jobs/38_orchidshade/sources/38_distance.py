"""独立核对逐步坐标。只用标准库，不调用 Godot 的高程、曲线或移动函数。"""
from pathlib import Path
from struct import iter_unpack,pack,unpack
from math import floor,dist,isfinite
from collections import defaultdict
import json,hashlib
PROOF=Path(__file__).resolve().parents[1]/"proof"
report=json.loads((PROOF/"38_final_verify.json").read_text(encoding="utf8"))
trace=report["原始轨迹"]
raw=(PROOF/"38_walk_trace.f32").read_bytes()
assert len(raw)%12==0 and hashlib.sha256(raw).hexdigest()==trace["摘要"]
pos=list(iter_unpack("<fff",raw))
assert len(pos)==trace["移动点数"] and all(isfinite(n) for p in pos for n in p)
def as_f32(f):
    return unpack("<f",pack("<f",f))[0]

credit=defaultdict(float)
segments=[]
distances={}
longest=0.
def span(item,inverse=False):
    global longest
    i,j=item["首点"],item["末点"]
    assert 0<=i<j<len(pos)
    points=pos[i:j+1]
    unique=length=0.
    worst_y=0.
    for a,b in zip(points,points[1:]):
        mid=(floor(as_f32(a[0]+(b[0]-a[0])*.5)),floor(as_f32(a[2]+(b[2]-a[2])*.5)))
        step=dist(a,b)
        length+=step
        longest=max(longest,step)
        worst_y=max(worst_y,abs(a[1]-b[1]))
        assert step<.27
        assert worst_y<.05
        if not inverse:
            got=min(step,max(0.,1.-credit[mid]))
            credit[mid]+=got
            unique+=got
    info={"路线":item["路线"],"起止索引":[i,j],"局部起点":points[0],"局部终点":points[-1],"步数":j-i,"三维行走米":length,"最大单步高差":worst_y}
    if inverse:
        assert abs(length-item["实走米"])<.004
        assert abs(length-distances[item["路线"]])<1.
        assert dist(points[-1],(0,0,0))<.22
        info["计量"]="回程排除"
    else:
        assert abs(unique-item["限额米"])<.004,(unique,item)
        info["按投影格限额后米"]=unique
        distances[item["路线"]]=length
    segments.append(info)

for part in trace["单向计量区间"]:span(part)
for part in trace["主线逆向区间"]:span(part,True)
assert len(segments)==9 and len(distances)==6
assert sum(credit.values())>=6000. and abs(sum(credit.values())-report["单向去重米"])<.01
answer={"文件摘要":trace["摘要"],"位置数":len(pos),"单向最高步长含逆走":longest,
        "单向投影格":len(credit),"独立复算米":sum(credit.values()),"与引擎米差":sum(credit.values())-report["单向去重米"],
        "规则":"逐步欧氏距离。按步中点 XZ 向下取整归入一米投影格，各格累计最多一米。只计三主路去程和三条支路，重复走动和回程不算。",
        "逐段":segments}
(PROOF/"38_distance.json").write_text(json.dumps(answer,ensure_ascii=False,indent=1)+"\n",encoding="utf8")
print("独立复算　%d 个移动点，%d 个投影格，%.4f 米，米差 %.6f"%(len(pos),len(credit),sum(credit.values()),answer["与引擎米差"]))
