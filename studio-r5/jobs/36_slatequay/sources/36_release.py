"""36 本组定版。独立新目录，经分卷还原和无窗口复跑之后才封清单。无网络操作。"""
import argparse,csv,importlib,json,re,shutil,subprocess,sys,time,zipfile
from pathlib import Path
from datetime import datetime,timezone

restore=importlib.import_module("36_restore")
checks=importlib.import_module("36_check")
ledger=importlib.import_module("36_index")
ROOT=Path(__file__).resolve().parents[1]
require=restore.require
PART=8*1024*1024
REQUIRED={"import","rebuild","blender","edit","port","inspect","fit","sight","clearance","channels",
          "mount","verify","probe","input","reenter","touch","notes","wayfinding","assets","stream","ui","camera","soak_logic","guest"}
EXTRA_PROOF={"36_geometry_check.json","36_fit.json","36_clearance.json","36_channels.json","36_sightlines.json",
             "36_blender_check.json","36_run.json","36_travel.csv","36_验收对照.md","36_持物修正前.txt"}
PENDING=[
    "总控 Compatibility 图形时段。真实远中近、同位明暗晴雨、镜面与错缝、最差转角、HUD 像素、着色器显卡编译和图形帧时。",
    "获准角色尚未接入。人物脚底、脸部与持物接触、骨骼动作、逆光及 20、47、48 号对照待核。",
    "真机手柄、手机触屏与外放、左右声像与混音听感、长测热稳定性未验。无窗口事件和数值不能替代这些结果。",
    "未找到 Godot 4.7.2，本版仅在 4.8 稳定版实测。只读封包、平台导出与运行环境的中文字体覆盖待验。",
    "重型导入、烘焙、显卡短长程采样保留总控独占排期。本区不依赖烘焙文件。",
    "两口仅核本侧冻结值。相邻区、总装、正式游戏集成、收件和发布未执行。无多人或外部服务依赖。"]

def save(path,obj):
    with path.open("x",encoding="utf-8",newline="\n") as f:json.dump(obj,f,ensure_ascii=False,indent=2);f.write("\n")

def record(path,name):
    data=path.read_bytes()
    return {"path":name,"bytes":len(data),"sha256":restore.sha(data)}

def files(folder):
    return [record(folder/name,name) for name in restore.plain_tree(folder)]

def within(target):
    require(target.resolve().is_relative_to(ROOT) and not target.is_symlink(),"越出本组 "+target.name)

def privacy(base):
    # 二进制文件检测个人目录片段与制作绝对路径。文本再筛盘符、密钥头、脚本全局注册等。
    probes=[str(ROOT),ROOT.as_posix(),str(ROOT.parent.parent),ROOT.parent.parent.as_posix()]
    for obj in ROOT.parents:
        if obj.parent.name.lower()=="users":probes.extend([str(obj),obj.as_posix()])
    forbidden=[s.encode(encoding).lower() for s in probes for encoding in ["utf-8","utf-16-le"]]
    for name in restore.plain_tree(base):
        restore.safe(name)
        p=base/name
        data=p.read_bytes()
        low=data.lower()
        require(not any(q in low for q in forbidden),"本机路径残留 "+name)
        if p.suffix in {".w36",".blend"}:continue
        text=data.decode("utf-8-sig")
        require(not re.search(r"(?i)(?<![a-z_])[a-z]:[\\/](?!/)|[/\\]users[/\\][^/\\\s]+[/\\]|-----BEGIN [A-Z ]*PRIVATE KEY-----",text),"疑似绝对路径或私密内容 "+name)
        if name.startswith("project/"):
            require(not re.search(r"(?m)^\s*class_name\s+|^\[autoload\]",text),"全局注册 "+name)
            if name.startswith("project/districts/"):
                for ref in re.findall(r"""res://([^"'\s]*)""",text):
                    require(ref.startswith("districts/glass_deep/36_slatequay/") and ".." not in ref,"运行模块越界 "+name)

def tests(base):
    doc=restore.read(base/"proof/36_run.json")
    require(doc["contract"]==restore.CONTRACT and doc["owner"]==restore.OWNER,"测试归属")
    records=doc["tests"]
    require(len(records)==len(REQUIRED) and {r["name"] for r in records}==REQUIRED,"请先运行 36_check.ps1 -Rebuild")
    for row in records:
        require(row["exit"]==0 and row["verdict"]=="通过","未通过 "+row["name"])
        path=row["log"]
        require(path.startswith("proof/36_") and len(restore.safe(path).parts)==2 and checks.sha(base/path)==row["log_sha256"],"原始记录差异 "+path)
    require(checks.sha(base/"proof/36_travel.csv")==doc["travel_sha256"],"轨迹差异")
    require(doc["tests"][0]["converted"]==0,"出现需要总控导入的内容")
    require("4.8.stable.official.6b1d9928d" in (base/"proof/36_verify.log").read_text(encoding="utf-8")
            and "gl_compatibility" in (base/"proof/36_verify.log").read_text(encoding="utf-8")
            and "Blender 4.5.16 LTS (hash 3f6797307da5" in (base/"proof/36_blender.log").read_text(encoding="utf-8"),
            "本版工具版本与实测不符")
    for path,digest in doc["project"].items():
        require(checks.sha(base/restore.safe("project/"+path))==digest,"工程变更 "+path)
    blend=restore.read(base/"proof/36_blender_check.json")
    require(blend["sha256"]==checks.sha(base/"sources/36_青砖万阶埠_米制母件.blend") and
            not blend["errors"] and len(blend["packed_fields"])==32,"源件需要回读")
    return doc

def prepare(stage):
    stage.mkdir(parents=True,exist_ok=False)
    doc=tests(ROOT)
    checks.copy_project(ROOT/"project",stage/"project")
    require(set(doc["project"])==set(restore.plain_tree(stage/"project")),"与已验证项目数量不同")
    expected=EXTRA_PROOF|{Path(t["log"]).name for t in doc["tests"]}
    for k in ["sources","proof","licenses"]:
        where=ROOT/k
        within(where)
        if k=="proof":names=sorted(expected)
        elif k=="licenses":names=["36_方法来源.md","36_授权去重.md","36_原件清册.csv"]
        else:
            names=sorted(p.name for p in where.iterdir() if p.is_file() and p.suffix in (".py",".ps1",".md",".blend") and p.name.startswith(("36_","quay36_")))
            require("36_使用说明.md" in names and len([p for p in names if p.endswith(".blend")])==1,"制作说明或源件不齐")
        (stage/k).mkdir()
        for n in names:
            src=where/n
            within(src)
            shutil.copyfile(src,stage/k/n)
            require(checks.sha(src)==checks.sha(stage/k/n),"暂存内容不符 "+n)
    with (stage/"licenses/36_原件清册.csv").open(encoding="utf-8-sig",newline="") as h:
        current=list(csv.reader(h))[1:]
    expected_rows=[[str(z) for z in r] for r in ledger.rows()]
    require(current==[r+[restore.OWNER,"本轮原创","1","1","0","36_授权去重.md"] for r in expected_rows]
            and len(current)==140,"请重建原件索引")
    source_note=ROOT/"R5_START.md"
    within(source_note)
    shutil.copyfile(source_note,stage/"proof/36_开工记录.md")
    require(checks.sha(source_note)==checks.sha(stage/"proof/36_开工记录.md"),"开工记录差异")
    tests(stage)
    privacy(stage)
    return doc

def volumes(stage,scratch,version):
    target="36_slatequay."+version+".zip"
    archive=scratch/target
    entries=files(stage)
    with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for item in entries:
            name=item["path"]
            info=zipfile.ZipInfo(name,date_time=(2026,12,27,0,0,0))
            info.create_system=3
            info.external_attr=0o100644<<16
            z.writestr(info,(stage/name).read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    folder=stage/restore.PARTS
    folder.mkdir()
    parts=[]
    with archive.open("rb") as f:
        while True:
            data=f.read(PART)
            if not data:break
            name=target+(".%03d"%(len(parts)+1))
            with (folder/name).open("xb") as out:out.write(data)
            parts.append(record(folder/name,name))
    index={"owner":restore.OWNER,"contract":restore.CONTRACT,"version":version,
           "format":"按 .001 至末卷逐字节拼合成单一 ZIP，文件名按 UTF-8，时间戳统一为版日。",
           "scope":"四目录正文。分卷目录、校验回读记录与 ready.json 置于压缩流外，避免自引用。",
           "part_bytes":PART,"archive":record(archive,target),"parts":parts,"payload":entries}
    save(folder/restore.INDEX,index)
    return index

def negative(folder,index,scratch):
    # 在隔离副本中分别去掉首卷、改一字节。只记录确实捕获的故障。
    root=scratch/"damaged"
    root.mkdir()
    first=index["parts"][0]["path"]
    outcomes=[]
    for kind,needle in [("缺少首卷","分卷缺失"),("首卷第 128 字节变化","摘要不一致")]:
        if kind.startswith("首卷"):
            raw=bytearray((folder/first).read_bytes())
            raw[127]^=1
            with (root/first).open("xb") as f:f.write(raw)
        try:restore.combine(root,index)
        except ValueError as e:
            require(needle in str(e) and first in str(e),"未定位到首卷")
            outcomes.append({"case":kind,"rejected":str(e)})
        else:raise ValueError("未拒绝损卷 "+kind)
    return outcomes

def replay(out,stage,opts):
    args=[sys.executable,"-B","sources/36_check.py","--rebuild","--godot",opts.godot,"--blender",opts.blender]
    print("开始在分卷还原树上独立复跑",len(REQUIRED),"项",flush=True)
    proc=subprocess.run([str(v) for v in args],cwd=out,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                        timeout=550,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    text=proc.stdout.decode("utf-8","replace").replace("\r\n","\n")
    if proc.returncode or checks.BAD.search(text):
        print(text[-2100:])
        raise RuntimeError("从还原副本复跑失败")
    after=tests(out)
    before=tests(stage)
    require(after["project"]==before["project"] and after["travel_sha256"]==before["travel_sha256"],"还原树项目或实际轨迹不一致")
    folder=stage/restore.PARTS/"repeat"
    folder.mkdir()
    (folder/"36_repeat.log").write_text(text,encoding="utf-8",newline="\n")
    for f in (out/"proof").iterdir():
        if f.is_file() and f.suffix in {".log",".json",".csv"}:shutil.copyfile(f,folder/f.name)
    for f in folder.iterdir():
        text=f.read_text(encoding="utf-8")
        require(str(ROOT) not in text and not re.search(r"(?i)(?<![a-z_])[a-z]:[\\/](?!/)",text),"复跑日志包含个人路径 "+f.name)
    return {"tests":len(after["tests"]),"exit":proc.returncode,"same_project_hashes":True,"same_travel_hash":True,
            "evidence":"proof/volumes/repeat/36_run.json"}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version",required=True)
    parser.add_argument("--godot",required=True,type=Path)
    parser.add_argument("--blender",required=True,type=Path)
    opts=parser.parse_args()
    require(ROOT.name==restore.OWNER and (ROOT/"R5_START.md").is_file() and not (ROOT/restore.MANIFEST).exists(),"仅允许本组工作根定版")
    require(re.fullmatch(r"R5\.[0-9]{1,3}\.[0-9]{1,3}",opts.version),"版本号格式错误")
    opts.godot=opts.godot.resolve(strict=True)
    opts.blender=opts.blender.resolve(strict=True)
    dest=ROOT/"handoff"/opts.version
    within(dest.parent);within(dest)
    require(not dest.exists(),"已有定版，禁止覆盖")
    token=str(time.time_ns())
    scratch=ROOT/".local"/("pack36_"+token)
    out=ROOT/".local"/("rec36_"+token)
    stage=scratch/opts.version
    for target in [scratch,out,stage]:within(target)
    doc=prepare(stage)
    print("正文核对完成，开始压缩分卷",flush=True)
    index=volumes(stage,scratch,opts.version)
    folder=stage/restore.PARTS
    receipt=restore.unpack(folder,out)
    receipt["rejection_tests"]=negative(folder,index,scratch)
    print("还原与反例复核完成",receipt["parts"],"卷",receipt["payload_count"],"份正文",flush=True)
    receipt["replay"]=replay(out,stage,opts)
    receipt["scope"]="同机还原与无窗口回读，未执行渲染、对外收件或正式集成。"
    save(folder/"36_receipt.json",receipt)
    all_entries=files(stage)
    restore.listing(all_entries)
    raw_results=[{"id":row["name"],"status":"pass","evidence":row["log"],"exit":row["exit"]} for row in doc["tests"]]
    raw_results.append({"id":"restore","status":"pass","evidence":"proof/volumes/36_receipt.json","exit":0})
    ready={"contract":restore.CONTRACT,"owner":restore.OWNER,"version":opts.version,"entry":restore.ENTRY,
           "depends_on":[],"title":"千灶地海·北庭 · 青砖万阶埠","demo":"res://demo/36_guest.tscn",
           "engine":"4.8.stable.official.6b1d9928d","renderer":"gl_compatibility","blender":"4.5.16 LTS 3f6797307da5",
           "issued_utc":datetime.now(timezone.utc).isoformat(timespec="seconds"),
           "scope":"本组独立源工程，无窗口测试与分卷还原已核。图形、角色与总装待验。",
           "integrity":{"algorithm":"SHA-256","count":len(all_entries),"bytes":sum(x["bytes"] for x in all_entries),
                        "volumes":"proof/volumes/36_index.json","volume_count":len(index["parts"])},
           "unique":{"original_models":87,"ground_and_bridge_subset":46,"material_fields":32,"audio":21,
                     "external_acquired":0,"external_instantiated":0,"integrated_confirmed":0},
           "files":all_entries,"tests":raw_results,"pending":PENDING}
    # 在未公开的暂存树最后一次写入。随后验证整树并在同一卷原子改名。
    save(stage/restore.MANIFEST,ready)
    restore.check_ready(stage)
    restore.unpack(folder,None,ready)
    for src in (stage,dest.parent,dest):within(src)
    require(not dest.exists() and stage.resolve().parent==scratch.resolve() and
            dest.resolve().parent==(ROOT/"handoff").resolve(),"定版路径异常或已存在")
    dest.parent.mkdir(exist_ok=True)
    stage.rename(dest)
    result=restore.check_ready(dest)
    print("定版完成",dest.relative_to(ROOT),result["integrity"])
    print("清单 SHA-256",checks.sha(dest/restore.MANIFEST))
if __name__=="__main__":main()
