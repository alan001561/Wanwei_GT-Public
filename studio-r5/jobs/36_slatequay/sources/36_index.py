"""以本区运行数据与实测日志生成原件唯一清册，不把摆放数、简化档或贴图通道加到原件数中。"""
from pathlib import Path
import csv,json
from hashlib import sha256

ROOT=Path(__file__).resolve().parents[1]
DATA=ROOT/"project/districts/glass_deep/36_slatequay/data"
SOUND={"river":"暗河","drizzle":"洞雨","wheel":"水轮","steam":"笼汽","fire":"窑火","quay":"埠口短调",
       "slate0":"左踏石","slate1":"右踏石","wood0":"左踏木","wood1":"右踏木","wet0":"左踏湿","wet1":"右踏湿",
       "creel":"背起竹筐","lid":"揭盖","dish":"置碗","home":"归灯","note":"揭纸","beads":"算珠","bamboo":"竹篾","rowlock":"桨架","pour":"倒茶"}
def data(name):return json.loads((DATA/("36_"+name+".json")).read_text(encoding="utf-8"))
def read(name):return json.loads((ROOT/"proof"/("36_"+name+".json")).read_text(encoding="utf-8"))
def rows():
    audit=read("channels")
    status=read("run")
    for name,digest in status["project"].items():
        if sha256((ROOT/"project"/name).read_bytes()).hexdigest()!=digest:raise ValueError("运行工程已变更，请先复跑")
    cases={t["name"] for t in status["tests"] if t["exit"]==0}
    if not {"assets","stream","input","channels","blender"}.issubset(cases):raise ValueError("缺少实载检查")
    meshes=audit["model_geometry_sha256"]
    fields=audit["fields"]
    waves=audit["waves"]
    packed=read("blender_check")["packed_fields"]
    assert not audit["issues"] and {x["material"]:x["sha256"] for x in packed}=={k:v["sha256"] for k,v in fields.items()}
    assert set(SOUND)==set(waves) and len(meshes)==87 and len(fields)==32 and len(waves)==21
    for k,v in sorted(data("catalog").items()):
        d=" × ".join(str(x) for x in v["size_m"])+" 米"
        yield ["模型",v["family"],v["id"],v["title"],meshes[k],"36_kit.w36",d,
               " / ".join(map(str,v["triangles"])),len(v["hooks"]),"proof/36_assets.log"]
    for item in data("materials"):
        k=item["key"]
        yield ["物性","分区石材" if item["index"]<6 else "其余物性",k,item["type"],fields[k]["sha256"],
               "36_pbr.w36","256 × 256，数据 RGBA8","索引 "+str(item["index"]),"","proof/36_blender_check.json"]
    for k,v in data("sound").items():
        title={"air":"环境","touch":"动作","tune":"音乐"}[v["route"]]
        yield ["声音",title,"36_slatequay_"+k,SOUND[k],waves[k]["sha256"],"36_sound.w36",
               "单声道 24000 Hz，"+str(v["seconds"])+" 秒","循环" if v["loop"] else "单发","","proof/36_input.log"]

def main():
    if (ROOT/"ready.json").exists():raise ValueError("请先解包制作副本")
    items=list(rows())
    if len({item[4] for item in items})!=len(items):raise ValueError("清册重复")
    target=ROOT/"licenses/36_原件清册.csv"
    with target.open("w",encoding="utf-8-sig",newline="") as handle:
        w=csv.writer(handle,lineterminator="\n")
        w.writerow(["门类","用途","标识","名目","独立内容 SHA-256","运行载体","规格","原模与低模三角或说明","挂点数","实测依据",
                    "作者","来源","本区持有","本区实载","正式集成确认","授权说明"])
        for row in items:w.writerow(row+["36_slatequay","本轮原创",1,1,0,"36_授权去重.md"])
    print("三类原件清册",len(items),"条，模型 87，物性 32，声音 21。")
if __name__=="__main__":main()
