"""本地读写与分卷还原共用的格式。标准库即可，不访问远端。"""
from pathlib import Path, PurePosixPath
import hashlib
import json
import os
import re
import shutil
import time
import zipfile

OWNER = "27_rootvault"
CONTRACT = "GT-D1.0"
VERSION = "R5.27.1"
ENTRY = "res://districts/glass_deep/27_rootvault/module.tscn"
GROUPS = ("project", "sources", "proof", "licenses")
PART_DIR = "proof/volumes"
CATALOG = "proof/27_archive.json"
RECOVERY = "proof/27_restore.json"
SPLIT = 8 * 1024 * 1024
HERE = Path(__file__).resolve().parents[1]
IN_HANDOFF = HERE.name == VERSION and HERE.parent.name == "handoff" and HERE.parent.parent.name == OWNER
ROOT = HERE.parent.parent if IN_HANDOFF else HERE
HANDOFF = ROOT / "handoff" / VERSION
LOCAL = ROOT / "local"
RUNS = ("scene", "verify", "walk", "input", "journey", "outing", "effects", "contract", "cavity", "lens", "cost", "stocktake")
SUFFIXES = {
    "project": (".godot", ".gd", ".tres", ".tscn", ".res", ".gdshader", ".json"),
    "sources": (".md", ".py", ".ps1", ".gd", ".blend"),
    "licenses": (".md", ".json"),
    "proof": (".json", ".csv", ".log", ".md")
}

def require(test, reason):
    if not test:
        raise ValueError(reason)

def safe_path(root, target):
    base = root.resolve()
    path = target.resolve()
    require(path != base and path.is_relative_to(base), "目标越出本地工作路径")
    return path

def new_local(tag):
    require(re.fullmatch(r"[A-Za-z0-9_\-\u4e00-\u9fff]{1,40}", tag), "请输入简短的本地副本名")
    place = safe_path(ROOT, LOCAL / tag)
    require(place.parent == LOCAL.resolve(), "副本目标应在 local 内")
    place.mkdir(parents=True, exist_ok=False)
    return place

def stamp():
    return f"{time.time_ns():x}"

def filehash(src):
    with src.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def digest(rows):
    return hashlib.sha256(json.dumps(rows, sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode("utf-8")).hexdigest()

def row(base, target):
    name = target.relative_to(base).as_posix()
    return dict(path=name, bytes=target.stat().st_size, sha256=filehash(target))

def validate_name(name):
    require(isinstance(name,str) and "\\" not in name and ":" not in name and "\0" not in name, "非法相对路径")
    k = PurePosixPath(name)
    require(name == k.as_posix() and len(k.parts)>=2 and k.parts[0] in GROUPS, "不在交付目录内")
    require(all(not p.startswith(".") and p!="__pycache__" and p==p.strip(" .") and not PurePosixPath(p).is_absolute() for p in k.parts),
            "不允许隐藏目录、相对跳转或缓存")
    if name.startswith(PART_DIR+"/"):
        require(re.fullmatch(r"proof/volumes/27_R5\.27\.1\.zip\.[0-9]{3}", name), "不匹配的分卷名")
    else:
        require(k.suffix in SUFFIXES[k.parts[0]], "未识别的扩展名 " + name)
    return k

def validated_rows(rows):
    lookup={}
    seen=set()
    for r in rows:
        name=r["path"]
        validate_name(name)
        require(name.casefold() not in seen, "文件名重复 "+name)
        seen.add(name.casefold())
        require(isinstance(r["bytes"],int) and 0 < r["bytes"] < 268435456, "清单字节不正确 "+name)
        require(re.fullmatch("[0-9a-f]{64}", r["sha256"]), "摘要格式不正确 "+name)
        lookup[name]=r
    return lookup

def collect(base, author=False):
    output=[]
    for family in GROUPS:
        sub=safe_path(base,base/family)
        require(sub.is_dir(), "少交目录 "+family)
        for directory, dirs, files in os.walk(sub):
            at=Path(directory)
            if author:
                dirs[:]=[d for d in dirs if not d.startswith(".") and d not in ("__pycache__","volumes")]
            for path in [at/d for d in dirs]:
                safe_path(base,path)
                require(path.resolve()==path.absolute() and not path.is_symlink(), "不接受目录链接")
                require(not path.name.startswith(".") and path.name!="__pycache__","交件中含隐藏目录或缓存")
            for name in files:
                if author and (name.startswith(".") or name.endswith((".uid",".blend1",".blend2",".pyc",".tmp",".import"))):
                    continue
                item = at/name
                rel=item.relative_to(base).as_posix()
                if author and rel in (RECOVERY,CATALOG,"proof/27_clean.json","proof/27_clean.log"):
                    continue
                require(safe_path(base,item)==item.absolute() and not item.is_symlink(),"不接受文件链接")
                validate_name(rel)
                output.append(row(base,item))
    rows=sorted(output,key=lambda r:r["path"])
    validated_rows(rows)
    return rows

def read_json(src):
    return json.loads(src.read_text(encoding="utf-8-sig"))

def write_new(dst, payload):
    dst.parent.mkdir(parents=True, exist_ok=True)
    with dst.open("x",encoding="utf8",newline="\n") as out:
        if isinstance(payload, str):
            out.write(payload)
        else:
            json.dump(payload,out,indent=2,ensure_ascii=False,allow_nan=False)
            out.write("\n")

def copy_rows(src, dst, rows):
    for record in rows:
        name=record["path"]
        validate_name(name)
        target=safe_path(dst,dst/name)
        target.parent.mkdir(parents=True,exist_ok=True)
        require(not target.exists(),"不覆盖已有文件 "+name)
        shutil.copyfile(safe_path(src,src/name),target)
        require(row(dst,target)==record,"复制后不一致 "+name)

def inspect_bytes(base, rows):
    user = str(Path.home()).encode("utf8").lower()
    private=[b"-----begin "+b"private key-----",
             str(ROOT).encode("utf8").lower(),str(ROOT).encode("utf-16le").lower(),user]
    for r in rows:
        rel=r["path"]
        data=(base/rel).read_bytes()
        lower=data.lower()
        require(not any(x in lower for x in private if len(x)>5)
                and not re.search(rb"(?:[a-z]:[/\\]+users[/\\]+|/(?:home|users)/)[^/\\\0\s\"']{1,80}[/\\]",lower),
                "含有本机路径或私密信息 "+rel)
        if rel.endswith((".blend",".res")):
            continue
        text=data.decode("utf-8-sig")
        require(not re.search(r"(?i)(?:^|[ \t\"'(])(?:[a-z]:[\\/]|\\\\[A-Za-z0-9_-]+\\)",text), "存在绝对外部路径 "+rel)
        if rel.startswith("project/") and rel.endswith((".tscn",".gd",".tres",".godot",".json")):
            require(not re.search(r"(?m)^\s*(?:class_name\s|\[autoload\])",text),"不允许全局类或共享单例 "+rel)
            if rel.startswith("project/districts/"):
                refs=re.findall(r"res://[^\s\"')]+",text)
                require(all(ref.startswith("res://districts/glass_deep/27_rootvault/") for ref in refs),"跨目录依赖 "+rel)

def write_archive(base, rows, work):
    bundle=work/("27_"+VERSION+".zip")
    with zipfile.ZipFile(bundle,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as archive:
        for r in rows:
            archive.write(base/r["path"],r["path"])
    parts=[]
    with bundle.open("rb") as stream:
        while block:=stream.read(SPLIT):
            target=base/PART_DIR/(bundle.name+f".{len(parts)+1:03d}")
            target.parent.mkdir(parents=True,exist_ok=True)
            with target.open("xb") as destination:
                destination.write(block)
            parts.append(dict(index=len(parts)+1,**row(base,target)))
    require(len(parts)>1,"没有生成可分发的分卷")
    index=dict(owner=OWNER,version=VERSION,contract=CONTRACT,format="ZIP",order="index",
               part_capacity=SPLIT,archive_bytes=bundle.stat().st_size,archive_sha256=filehash(bundle),
               snapshot_digest=digest(rows),parts=parts,files=rows,
               note="快照含四目录正文。分卷、分卷索引、回读记录、还原后启动记录和 ready.json 在快照外，避免自包含。")
    write_new(base/CATALOG,index)
    return index

def restore_snapshot(source,work):
    """逐卷校验后在新目录内重组、测试 CRC，按相对路径逐个释放并比对。"""
    index=read_json(source/CATALOG)
    require((index["owner"],index["version"],index["contract"])==(OWNER,VERSION,CONTRACT),"卷索引版本不符")
    require(index["snapshot_digest"]==digest(index["files"]),"快照清单不一致")
    table=validated_rows(index["files"])
    require(0<len(table)<5000 and sum(r["bytes"] for r in table.values())<536870912, "快照总量异常")
    require(1<=len(index["parts"])<100,"分卷数异常")
    bundle=work/"27_重组.zip"
    root=work/"snapshot"
    root.mkdir(exist_ok=False)
    with bundle.open("xb") as dest:
        for i,part in enumerate(index["parts"],1):
            name=f"{PART_DIR}/27_{VERSION}.zip.{i:03d}"
            require(part["index"]==i and part["path"]==name,"分卷顺序不一致")
            src=safe_path(source,source/name)
            require(0<src.stat().st_size<=SPLIT and {"index":i,**row(source,src)}==part,"分卷摘要不符 "+name)
            with src.open("rb") as f:
                shutil.copyfileobj(f,dest)
    require(bundle.stat().st_size==index["archive_bytes"] and filehash(bundle)==index["archive_sha256"],"重组 ZIP 校验失败")
    with zipfile.ZipFile(bundle) as z:
        require(z.namelist()==list(table), "ZIP 文件顺序或条目与清单不同")
        for info in z.infolist():
            name=info.filename
            require(info.file_size==table[name]["bytes"] and not info.is_dir(), "ZIP 大小异常 "+name)
            dst=safe_path(root,root/name)
            dst.parent.mkdir(parents=True,exist_ok=True)
            with z.open(info) as f, dst.open("xb") as out:
                shutil.copyfileobj(f,out)
            require(row(root,dst)==table[name],"复原文件不一致 "+name)
        require(z.testzip() is None, "ZIP CRC 不一致")
    require(collect(root)==index["files"],"复原目录存在缺件或额外文件")
    report={"owner":OWNER,"version":VERSION,"volumes":len(index["parts"]),"files":len(table),
            "bytes":sum(s["bytes"] for s in table.values()),"archive_sha256":filehash(bundle),"archive_bytes":bundle.stat().st_size,
            "snapshot_digest":index["snapshot_digest"],"crc_errors":0,"byte_or_hash_mismatches":0,
            "method":"逐卷回读与 SHA-256，按序拼接，ZIP 逐项解压和 CRC，全部路径、字节及 SHA-256 与正文逐项比对。"}
    return root,report

def audit(base, trial=None):
    manifest=read_json(base/"ready.json") if trial is None else trial
    require((manifest["contract"],manifest["owner"],manifest["version"],manifest["entry"],manifest["depends_on"])==
            (CONTRACT,OWNER,VERSION,ENTRY,[]),"交付契约不一致")
    expected=set(GROUPS)
    if trial is None:
        expected.add("ready.json")
    require(set(p.name for p in base.iterdir())==expected,"交件根目录内容异常")
    rows=collect(base)
    require(rows==manifest["files"],"交付清单和文件不一致")
    require(digest(rows)==manifest["files_digest"],"总目录摘要不一致")
    require(digest([r for r in rows if r["path"].startswith("project/")])==manifest["project_digest"],"工程摘要不一致")
    require(manifest["tests"] and manifest["pending"],"遗漏测试或待验记录")
    require(all(t.get("failures")==0 for t in manifest["tests"]),"清单记录有失败用例")
    catalog=read_json(base/CATALOG)
    proof=read_json(base/RECOVERY)
    body=[r for r in rows if r["path"] not in (CATALOG,RECOVERY,"proof/27_clean.json","proof/27_clean.log") and not r["path"].startswith(PART_DIR+"/")]
    require(catalog["files"]==body and digest(body)==catalog["snapshot_digest"]==proof["snapshot_digest"],"卷内清单与交件不一致")
    require(proof["files"]==len(body) and proof["byte_or_hash_mismatches"]==proof["crc_errors"]==0,"回读记录不完整")
    require(len(catalog["parts"])==proof["volumes"]==manifest["recovery"]["volumes"]==
            sum(r["path"].startswith(PART_DIR+"/") for r in rows),"卷数不符")
    require(sum(r["bytes"] for r in catalog["parts"])==catalog["archive_bytes"]==proof["archive_bytes"],"卷总长度不符")
    clean=read_json(base/"proof/27_clean.json")
    require(clean["project_digest"]==manifest["project_digest"] and clean["log_sha256"]==filehash(base/"proof/27_clean.log")
            and clean["failures"]==0 and clean["checks"]==read_json(base/"proof/27_verify.json")["checks"],
            "复原启动记录不一致")
    fullhash=hashlib.sha256()
    for i,r in enumerate(catalog["parts"],1):
        src=base/PART_DIR/f"27_{VERSION}.zip.{i:03d}"
        require(r==dict(index=i,**row(base,src)), "卷信息有误")
        fullhash.update(src.read_bytes())
    require(fullhash.hexdigest()==catalog["archive_sha256"]==proof["archive_sha256"],"分卷内容摘要不符")
    require((base/"project"/ENTRY[6:]).is_file(),"无可移植入口")
    names={r["path"] for r in rows}
    for r in manifest["tests"]:
        require(r["evidence"] in names,"缺少证据 "+r["evidence"])
    inspect_bytes(base,[r for r in rows if not r["path"].startswith(PART_DIR+"/")])
    print("交件核对",len(rows),"份，",sum(r["bytes"] for r in rows),"字节，分卷",proof["volumes"],"份，差异 0")
    if trial is None:
        print("ready.json  SHA-256",filehash(base/"ready.json"))
    return manifest
