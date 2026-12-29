"""对运行网格逐件回读，检查朝向、尺寸、挂点实体距离和低档预算。仅作几何审计。"""
from orchard_geometry import ROOT,OUT,decode
import numpy as np
import json, hashlib

ledger={}
for source in ("38_botany.json","38_craft.json"):
    ledger.update(json.loads((OUT/source).read_text(encoding="utf8")))
summary={}
bad=[]
tiny=0
norm_err=0.
support=0
worst=0.
uses=set()
def check(ok,why):
    if not ok:
        bad.append(why)
for key,entry in sorted(ledger.items()):
    path=OUT/("38_"+key+".mesh38")
    vtx=[]
    count=0
    inverted=0
    slivers=0
    tree=key.startswith("tree")
    crop=key.startswith("crop")
    for m,(v,n,uv,c,indices) in decode(path):
        uses.add(m)
        pos=np.frombuffer(v,dtype='<f4').reshape(-1,3).astype('f8')
        nor=np.frombuffer(n,dtype='<f4').reshape(-1,3).astype('f8')
        coords=np.frombuffer(uv,dtype='<f4').reshape(-1,2)
        colors=np.frombuffer(c,dtype='<f4').reshape(-1,4)
        ids=np.frombuffer(indices,dtype='<u4').reshape(-1,3)
        check(len(pos)==len(coords)==len(nor)==len(colors),key+" /顶点属性 "+m)
        check(all(np.all(np.isfinite(arr)) for arr in (pos,nor,coords,colors)),key+" /非有限数 "+m)
        check(int(np.max(ids))<len(pos),key+" /索引越界 "+m)
        check(entry["materials"].get(m)==len(ids),key+" /材质表 "+m)
        delta=np.max(abs(np.linalg.norm(nor,axis=1)-1.))
        norm_err=max(norm_err,float(delta))
        check(delta<.00001,key+" /法线 "+m)
        tris=pos[ids]
        cr=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0])
        norm=np.linalg.norm(cr,axis=1)
        flip=np.sum(cr*nor[ids].sum(axis=1),axis=1)
        inverted+=int(np.sum(flip< -1e-11))
        slivers+=int(np.sum(norm<1e-13))
        count+=len(ids)
        if m=="bark" and (tree or crop):
            for name,hook in entry["mounts"].items():
                if name=="根领":continue
                d=float(np.sqrt(np.min(np.sum((pos-np.array(hook))**2,axis=1))))
                worst=max(worst,d)
                support+=1
                check(d<=.0091,key+"/"+name+" 梗离实体过远 "+str(d))
        vtx.append(pos)
    vtx=np.concatenate(vtx)
    minimum=vtx.min(axis=0)
    maximum=vtx.max(axis=0)
    check(np.max(abs(minimum-entry["min"]))<.000006,key+"/负向边界")
    check(np.max(abs(maximum-entry["max"]))<.000006,key+"/正向边界")
    check(count==entry["triangles"],key+" /面数")
    check(slivers==0,key+" /零面积 "+str(slivers))
    check(inverted==0,key+" /顶点法线与面方向相反 "+str(inverted))
    if key.endswith("_0"):
        check(ledger[key[:-1]+"1"]["triangles"]<count,key+" /低档面数未减")
    if tree and key.endswith("_1"):
        check(ledger[key[:-1]+"2"]["triangles"]<count,key+" /远档面数反增")
    tiny+=slivers
    summary[key]={"名称":entry["label"],"三角面":count,"零面积":slivers,"面向复核":inverted,"尺寸":list(np.round(maximum-minimum,5)),
                  "挂点":len(entry["mounts"]),"摘要":hashlib.sha256(path.read_bytes()).hexdigest()}
for label in uses:
    texture="linen" if label=="wick" else label
    for suf in ("","_n"):
        check((OUT.parent/"tile"/("38_"+texture+suf+".png")).exists(),label+" 缺材质")
for name in ("wash","cut","table","sun","scaffold","shop0","shop1","shop2","shop3","lantern"):
    for lod in (0,1):
        key=name+"_"+str(lod)
        check(-.10<=ledger[key]["min"][1]<=.0001,key+" /地面原点")
for name in ("tree02","tree11","shop0","wash","cut","sun","scaffold","pouch"):
    check(ledger[name+"_0"]["mounts"]==ledger[name+"_1"]["mounts"] or name.startswith("tree"),name+" /低档挂点漂移")
vr=sum(a["三角面"] for a in summary.values())
orient=sum(a["面向复核"] for a in summary.values())
report={"网格数":len(summary),"不同字节":len({a["摘要"] for a in summary.values()}),"三角面":vr,
        "法线长度最大误差":norm_err,"零面积":tiny,"面与顶点法线反向":orient,
        "梗实体顶点核验数":support,"最大距离米":worst,"材质键":sorted(uses),"异常":bad,"逐件":summary}
(ROOT/"proof/38_mesh_audit.json").write_text(json.dumps(report,ensure_ascii=False,indent=1),encoding="utf8")
print({k:v for k,v in report.items() if k not in ("逐件","异常")})
print("异常",len(bad),bad[:10])
print("反向占比最高的对象",sorted([(k,kd["面向复核"],kd["三角面"]) for k,kd in summary.items() if kd["面向复核"]],key=lambda t:-t[1]/t[2])[:10])
if bad:raise SystemExit(1)
