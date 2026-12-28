"""白绒冰坊本轮交接的只读校验，含分卷重组、归档逐项比对与运行引用审计。

在交接目录运行 python -B sources/author/s18_delivery_check.py 即可。
工作根内仅在显式指定 --stage 时新建本批版本，已存在的交接目录拒绝覆盖。
"""
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from io import BytesIO
import sys
import json
import re
import os

BASE = Path(__file__).resolve().parents[2]
VERSION = "R5.18.1-visit"
ENTRY = "res://districts/glass_deep/18_snowcell/module.tscn"
FOLDER = "proof/18_parts/"
SECTIONS = ("project","sources","proof","licenses")
REFERENCE = {
    "18_chart.json":"4f1058b4bafd29c2b6d0ed7eb8249f208ac67165a0cb9c9fafcca54e9e5a1c32",
    "18_floor.s18":"59ae9a8cb93956eb92cfaf9cb61bf6e5c36673fc70492c0a917f7ba33bd6ccbe",
    "18_path.s18":"4342733e4d10f1694774795949f0255726a26495b0780f370af550595382c461",
}
LOGS = {
    "18_版本.log","18_地层.log","18_核图_geometry_01.log",
    "18_试玩_visit_final.log","18_复验_reach_01.log"
}

def demand(ok, message):
    if not ok:
        raise ValueError(message)

def digest(raw):
    return sha256(raw).hexdigest()

def json_bytes(doc):
    return (json.dumps(doc,ensure_ascii=False,indent=2)+"\n").encode()

def is_safe(path, base):
    return path.resolve().is_relative_to(base) and not path.is_symlink() and not (getattr(path.lstat(),"st_file_attributes",0)&0x400)

def collect(base, stage=False):
    result={}
    for section in SECTIONS:
        source=base/section
        demand(is_safe(source,base),"非法目录 "+section)
        for folder, dirs, files in os.walk(source, followlinks=False):
            here=Path(folder)
            dirs[:]=sorted(d for d in dirs if not d.startswith(".") and d!="__pycache__" and is_safe(here/d,base))
            for file in sorted(files):
                name=here/file
                rel=name.relative_to(base).as_posix()
                if file.startswith(".") or file.endswith((".import",".pyc",".bak",".tmp")):
                    continue
                if stage and section=="proof" and file not in LOGS:
                    continue
                demand(is_safe(name,base),"越界或连接 "+rel)
                demand(name.stat().st_size < 3*1024*1024,"文件大小需复审 "+rel)
                value=name.read_bytes()
                if name.suffix in {".log",".ps1",".gd",".tscn",".md",".py",".json",".godot",".gdshader"}:
                    text=value.decode("utf-8-sig")
                    demand(not re.search(r"(?i)(?<![\w])[a-z]:[\\/]",text),"绝对路径 "+rel)
                result[rel]=value
    if stage:
        for note in ["R5_改进提示词.md","R5_HANDOFF.md"]:
            result["sources/"+note]=(base/note).read_bytes()
    return result

def audit(data):
    prefix="project/districts/glass_deep/18_snowcell/18_art/"
    for name, expected in REFERENCE.items():
        demand(digest(data[prefix+name])==expected,"原地层发生变更 "+name)
    refs=set()
    for name,value in data.items():
        if name.startswith("project/") and name.endswith((".gd",".tscn",".godot",".gdshader")):
            text=value.decode("utf-8-sig")
            refs.update(re.findall(r"res://[a-zA-Z0-9_./-]+\.(?:gdshader|gd|tscn|s18)\b",text))
            demand("user:/" not in text and "class_name " not in text,"发现全局引用 "+name)
    for path in refs:
        demand("project/"+path[6:] in data,"缺少运行引用 "+path)
    service=json.loads(data[prefix+"18_service.json"])
    models=[prefix+"18_"+part["name"]+".s18" for part in service["parts"]]+[prefix+"18_path.s18"]
    demand(len(set(digest(data[x]) for x in models))==13,"源网格数量异常")
    for name in LOGS:
        text=data["proof/"+name].decode("utf-8-sig")
        demand(not re.search(r"(?mi)^\s*(?:script error:|error:|warning:|shader error:)",text),"验收日志出现错误 "+name)
    demand("无窗口试玩一秒" in data["proof/18_试玩_visit_final.log"].decode(),"主场景未运行")
    log=data["proof/18_复验_reach_01.log"].decode()
    demand(all(s in log for s in ["重载后","缺字段 warmth","挡路实体 0 个","检查 1708 | 失败 0 | 通过"]),"未取得本轮完整结果")
    print("地层原件 3 份未变 | 静态运行引用",len(refs),"个均存在 | 去重源网格",len(models),"件")

def inventory(data):
    return [{"path":k,"bytes":len(v),"sha256":digest(v)} for k,v in sorted(data.items())]

def parts(data):
    body=BytesIO()
    with ZipFile(body,"w",compression=ZIP_DEFLATED,compresslevel=3) as archive:
        for name,raw in sorted(data.items()):
            info=ZipInfo(name,(2026,12,27,0,0,0))
            info.compress_type=ZIP_DEFLATED
            info.external_attr=0o100644<<16
            archive.writestr(info,raw)
    block=body.getvalue()
    size=512*1024
    split={FOLDER+f"18_visit.zip.{1+i//size:03d}":block[i:i+size] for i in range(0,len(block),size)}
    split[FOLDER+"18_volumes.json"]=json_bytes({"version":VERSION,"sha256":digest(block),"bytes":len(block),
        "parts":inventory(split),"rebuild":"按序号拼接各卷，校验整体 SHA-256，离线解压至本组空目录。归档含工程、源码、验收记录和授权说明，不嵌套分卷或根清单。"})
    return split

def check_parts(data):
    meta=json.loads(data[FOLDER+"18_volumes.json"])
    blocks={k:v for k,v in data.items() if k.startswith(FOLDER) and not k.endswith(".json")}
    demand(meta["parts"]==inventory(blocks),"分卷缺失或摘要不符")
    raw=b"".join(blocks[item["path"]] for item in meta["parts"])
    demand(len(raw)==meta["bytes"] and digest(raw)==meta["sha256"],"分卷回读失败")
    payload={k:v for k,v in data.items() if not k.startswith(FOLDER)}
    with ZipFile(BytesIO(raw),"r") as z:
        demand(sorted(z.namelist())==sorted(payload),"重组条目不符")
        for key in z.namelist():
            demand(z.read(key)==payload[key],"重组内容不同 "+key)
    print("分卷回读",len(blocks),"卷 | 还原",len(payload),"份原件与说明逐字节相同 | 归档 SHA-256",digest(raw))

def inspect(base):
    doc=json.loads((base/"ready.json").read_text(encoding="utf-8"))
    demand(doc["owner"]=="18_snowcell" and doc["contract"]=="GT-D1.0" and doc["entry"]==ENTRY and doc["depends_on"]==[],"合同字段不符")
    data=collect(base)
    demand(inventory(data)==doc["files"],"交接清单比对失败，请在未改动的固定版本上检查")
    audit(data)
    check_parts(data)
    print("通过 |",doc["version"],"| 清单",len(data),"项 |",sum(map(len,data.values())),"字节 | 交付阶段",doc["status"])

def stage():
    demand(BASE.name=="18_snowcell","只能在制作根新建交接版")
    target=BASE/"handoff"/VERSION
    demand(target.resolve().is_relative_to(BASE) and not target.exists(),"目标已存在或超出本组，禁止覆盖")
    payload=collect(BASE,True)
    audit(payload)
    payload.update(parts(payload))
    target.mkdir(parents=True,exist_ok=False)
    for name,raw in sorted(payload.items()):
        dst=target/name
        dst.parent.mkdir(parents=True,exist_ok=True)
        with dst.open("xb") as f:
            f.write(raw)
    readback=collect(target)
    demand(readback==payload,"写入后回读不同，未写根清单")
    check_parts(readback)
    ready={"contract":"GT-D1.0","owner":"18_snowcell","version":VERSION,"entry":ENTRY,"depends_on":[],
        "status":"送乳往返阶段交件，待全区验收","integration_ready":False,"files":inventory(readback),
        "tests":[
            {"name":"Godot 4.8 无窗口主场景启动","status":"通过","proof":"proof/18_试玩_visit_final.log"},
            {"name":"窗口事件、真实地坪走测、取乳制酪、异常回退、新实例读档","status":"通过","proof":"proof/18_复验_reach_01.log"},
            {"name":"网格属性与材质引用","status":"结构通过","proof":"proof/18_核图_geometry_01.log"},
            {"name":"分卷重组与逐文件回读","status":"通过","proof":"proof/18_parts/18_volumes.json"}
        ],
        "pending":["总控图形复拍、帧时间和真机测试","合规外部人物、动作、手脚接触及听感",
                   "全区八处避寒空间、十二处叙事等余项","全路去重六公里和三口出入长测","正式集成、许可复核与发布由总控独占"]}
    with (target/"ready.json").open("xb") as f:
        f.write(json_bytes(ready))
    inspect(target)

if __name__=="__main__":
    if sys.argv[1:]==["--stage"]:
        stage()
    elif sys.argv[1:]==["--audit"]:
        audit(collect(BASE,True))
    elif not sys.argv[1:]:
        inspect(BASE if (BASE/"ready.json").is_file() else BASE/"handoff"/VERSION)
    else:
        raise SystemExit("用法：无参数核验本版本，--audit 核对源件，--stage 只新建一次固定版本。")
