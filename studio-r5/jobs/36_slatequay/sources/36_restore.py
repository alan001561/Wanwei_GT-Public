"""36 独立交件回读。只依赖 Python 标准库，不执行卷内代码，不覆盖已有文件。"""
from pathlib import Path,PurePosixPath,PureWindowsPath
from hashlib import sha256
import argparse,io,json,stat,time,zipfile,re

ROOT=Path(__file__).resolve().parents[1]
ROOTS=("project","sources","proof","licenses")
OWNER="36_slatequay"
CONTRACT="GT-D1.1-N"
ENTRY="res://districts/glass_deep/36_slatequay/module.tscn"
MANIFEST="ready.json"
PARTS=Path("proof/volumes")
INDEX="36_index.json"
LIMIT=384*1024*1024

def require(ok,message):
    if not ok:raise ValueError(message)

def sha(data):return sha256(data).hexdigest()

def safe(name):
    path=PurePosixPath(name)
    require(path.as_posix()==name and len(path.parts)>=2 and path.parts[0] in ROOTS,"文件范围异常 "+name)
    for piece in path.parts:
        require(not piece.startswith(".") and not piece.endswith((" ",".")) and not PureWindowsPath(piece).is_reserved()
                and not re.search(r'[\x00-\x1f\\:<>|?*"]',piece),"路径异常 "+name)
    return path

def verify_bytes(data,record):
    require(len(data)==record["bytes"],record["path"]+" 字节数错误")
    require(sha(data)==record["sha256"],record["path"]+" 摘要不一致")

def listing(records):
    result={}
    names=set()
    for item in records:
        name=item["path"]
        safe(name)
        require(name.casefold() not in names,"路径重复 "+name)
        names.add(name.casefold())
        require(isinstance(item["bytes"],int) and 0<=item["bytes"]<=LIMIT and re.fullmatch("[a-f0-9]{64}",item["sha256"]),
                "文件清单字段异常 "+name)
        result[name]=item
    require(sum(t["bytes"] for t in records)<=LIMIT,"交件体量超过本版上界")
    return result

def read(path):
    require(not path.is_symlink() and path.is_file() and path.stat().st_size<=LIMIT,"不是可读交件 "+path.name)
    return json.loads(path.read_text(encoding="utf-8"))

def plain_tree(base):
    paths=[]
    for f in base.rglob("*"):
        require(not f.is_symlink() and not (getattr(f.lstat(),"st_file_attributes",0)&0x400),"不收链接 "+f.name)
        require(f.resolve().is_relative_to(base.resolve()),"交件越界")
        if f.is_file():paths.append(f.relative_to(base).as_posix())
    return sorted(paths)

def check_ready(base):
    base=base.resolve(strict=True)
    doc=read(base/MANIFEST)
    require(doc["owner"]==OWNER and doc["contract"]==CONTRACT and doc["entry"]==ENTRY and
            doc["depends_on"]==[] and doc["tests"] and doc["pending"],"交件契约不符")
    listed=listing(doc["files"])
    meta=doc["integrity"]
    require(doc["version"]==base.name and meta["algorithm"]=="SHA-256" and meta["count"]==len(listed) and
            meta["bytes"]==sum(r["bytes"] for r in listed.values()),"目录版本或总计不符")
    require(meta["volumes"]==(PARTS/INDEX).as_posix() and meta["volume_count"]==len(read(base/PARTS/INDEX)["parts"]),
            "分卷清单不符")
    require(all(test["evidence"] in listed and test["status"]=="pass" and test["exit"]==0 for test in doc["tests"]),
            "清单未附完整实测依据")
    require(set(plain_tree(base))==set(listed)|{MANIFEST},"定版目录存在漏件或额外文件")
    for name,row in listed.items():
        target=base/name
        require(target.stat().st_size==row["bytes"],name+" 字节数错误")
        verify_bytes(target.read_bytes(),row)
    return doc

def combine(folder,index):
    folder=folder.resolve(strict=True)
    require(index["contract"]==CONTRACT and index["owner"]==OWNER and
            re.fullmatch(r"R5\.\d+\.\d+",index["version"]),"分卷契约不符")
    parts=index["parts"]
    require(0<len(parts)<128 and sum(x["bytes"] for x in parts)==index["archive"]["bytes"]<=LIMIT,"分卷总长异常")
    data=io.BytesIO()
    for j,row in enumerate(parts,1):
        name="36_slatequay."+index["version"]+(".zip.%03d"%j)
        require(row["path"]==name,"分卷顺序错误 "+name)
        f=folder/name
        require(f.is_file() and not f.is_symlink() and f.resolve().parent==folder,"分卷缺失或链接 "+name)
        require(f.stat().st_size==row["bytes"],"分卷长度不符 "+name)
        raw=f.read_bytes()
        verify_bytes(raw,row)
        data.write(raw)
    verify_bytes(data.getbuffer(),index["archive"])
    data.seek(0)
    return data

def unpack(folder,output=None,doc=None):
    index=read(folder/INDEX)
    listing36=listing(index["payload"])
    require(set(p.split("/")[0] for p in listing36)==set(ROOTS),"正文目录不全")
    if doc is not None:
        expected={r["path"]:r for r in doc["files"] if not r["path"].startswith("proof/volumes/")}
        require(doc["version"]==index["version"] and listing36==expected,"分卷与定版正文不一致")
    require("project/"+ENTRY.removeprefix("res://") in listing36 and "project/project.godot" in listing36,"缺少入口")
    with combine(folder,index) as blob,zipfile.ZipFile(blob,"r") as archive:
        names=archive.namelist()
        require(len(names)==len(listing36) and set(names)==set(listing36),"压缩包成员不符")
        for info in archive.infolist():
            row=listing36[info.filename]
            require(info.file_size==row["bytes"] and not info.is_dir() and not stat.S_ISLNK(info.external_attr>>16)
                    and info.compress_type in (zipfile.ZIP_DEFLATED,zipfile.ZIP_STORED),"卷内成员类型或长度不符 "+info.filename)
        # 读取到末尾时 zipfile 同时核对 CRC。全件通过后才创建独立还原树。
        for name,record in listing36.items():verify_bytes(archive.read(name),record)
        if output is not None:
            owner=ROOT.parent.parent if ROOT.parent.name=="handoff" else ROOT
            require(owner.name==OWNER and output.resolve().is_relative_to(owner) and output.resolve().parent==(owner/".local").resolve(),
                    "还原只允许本组隔离目录")
            require(not output.exists() and not output.is_symlink(),"还原树已存在")
            output.mkdir(parents=True,exist_ok=False)
            for name,record in listing36.items():
                f=output/name
                require(f.resolve().is_relative_to(output.resolve()),"还原路径异常 "+name)
                f.parent.mkdir(parents=True,exist_ok=True)
                with f.open("xb") as out:out.write(archive.read(name))
                verify_bytes(f.read_bytes(),record)
            require(plain_tree(output)==sorted(listing36),"还原树逐件回读不符")
    return {"version":index["version"],"parts":len(index["parts"]),"payload_count":len(listing36),
            "payload_bytes":sum(x["bytes"] for x in listing36.values()),"zip_sha256":index["archive"]["sha256"],
            "zip_bytes":index["archive"]["bytes"],"crc":"通过","disk_readback":output is not None}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--restore",action="store_true",help="还原到本组新建的 .local 子目录")
    parser.add_argument("--parts-only",action="store_true",help="只有卷和索引时使用，不校验外层定版清单")
    opts=parser.parse_args()
    doc=None
    if not opts.parts_only:
        doc=check_ready(ROOT)
        print("外层清单逐项一致",len(doc["files"]),"份，清单 SHA-256",sha((ROOT/MANIFEST).read_bytes()))
    else:print("仅验分卷与索引。外层清单未核。")
    out=None
    if opts.restore:
        # 固定目录在本组 handoff 下。缺少完整包时也可将 sources 脚本与 proof/volumes 放在本组根。
        owner=ROOT.parent.parent if ROOT.parent.name=="handoff" else ROOT
        require(owner.name==OWNER and not (owner/MANIFEST).exists(),"请在 36_slatequay 的定版结构下还原")
        out=owner/".local"/("restore36_"+str(time.time_ns()))
        require(out.resolve().is_relative_to(owner.resolve()) and not out.exists(),"还原位置超出本组或已经存在")
    result=unpack(ROOT/PARTS,out,doc)
    print(json.dumps(result,ensure_ascii=False,indent=2))
    if out:print("本组还原工作副本",out.relative_to(owner))
if __name__=="__main__":main()
