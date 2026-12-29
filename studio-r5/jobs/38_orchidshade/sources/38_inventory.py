"""仅从本次可复核的本地输出编制原型去重表和验收指标。"""
from pathlib import Path
import json,hashlib
ROOT=Path(__file__).resolve().parents[1]
DIST=ROOT/"project/districts/glass_deep/38_orchidshade"
PROOF=ROOT/"proof"
def get(path):return json.loads(path.read_text(encoding="utf8"))
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def write(path,obj):path.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+"\n",encoding="utf8")

check=get(PROOF/"38_final_verify.json")
scene=get(PROOF/"38_final_structure.json")
views=get(PROOF/"38_final_views.json")
ma=get(PROOF/"38_mesh_audit.json")
blender=get(PROOF/"38_blender.json")
garden=get(PROOF/"38_horticulture.json")
audio=get(PROOF/"38_audio.json")
assert not check["失败"] and not scene["失败"] and not views["失败"] and not ma["异常"]
assert all(s["通过"] for s in check["测试"]) and check["单向去重米"]>=6000.
assert all(not s["shutter"] for s in views["机位"])
assert len(blender["母件"])==24 and len(garden["园艺册"])==24
models={}
for file in ("38_botany.json","38_craft.json"):
    models.update(get(DIST/"forms"/file))
assert len(models)==ma["网格数"]==scene["QA专用网格数"]
protos={}
for key,meta in models.items():
    name=key.rsplit("_",1)[0]
    origin=meta["label"].split(" · ")[0]
    if name.startswith("shop"):origin="四铺同源屋身"
    proto=protos.setdefault(origin,{"源键":[],"园内实例网格键":[],"QA实例网格键":[]})
    proto["源键"].append(key)
    if key in scene["园内实体网格键"]:
        proto["园内实例网格键"].append(key)
    proto["QA实例网格键"].append(key)
    model=DIST/"forms"/("38_"+key+".mesh38")
    assert sha(model)==ma["逐件"][key]["摘要"],key
assert len(protos)==31 and all(v["园内实例网格键"] for v in protos.values())
texture={}
for item in sorted((DIST/"tile").glob("38_*.png")):
    if item.stem.endswith("_n"):continue
    key=item.stem[3:]
    nor=item.with_name(item.stem+"_n.png")
    texture[key]={"基色摘要":sha(item),"法线摘要":sha(nor),"材质已指派":"38_"+key in scene["材质名"]}
assert len(texture)==14 and all(x["材质已指派"] for x in texture.values())
clips={}
for k,v in audio.items():
    clips[k]={"摘要":sha(ROOT/"project/demo/audio"/("38_"+k+".wav")),"源采样数":v["单声道采样"],"循环":v["循环"]}
assert len(clips)==15
inv={"口径":"手采、花期、挂果归入对应树种。幼老偏冠与多档归并，铺面四种配色按一套结构，法线和颜色为一套。程序、技术网页、QA摆放和重复引用不计。",
     "外部素材":{"核对候选":1,"取得原始文件":0,"引擎实例化":0,"正式集成":0,"公开观察":"Poly Haven / tree_small_02"},
     "本组":{"原型":len(protos),"纹理组":len(texture),"原创音频":len(clips),"合计":len(protos)+len(texture)+len(clips),
              "已在本组实例化模型原型":sum(bool(v["园内实例网格键"]) for v in protos.values()),"QA网格数":ma["网格数"],
              "本次结构扫描遇到的园内网格键数":len(scene["园内实体网格键"]),"正式总装验收":0,"获准人体":0,"随包字库":0},
     "模型":protos,"纹理":texture,"声音":clips}
write(PROOF/"38_inventory.json",inv)
print("原型归并",inv["本组"])
