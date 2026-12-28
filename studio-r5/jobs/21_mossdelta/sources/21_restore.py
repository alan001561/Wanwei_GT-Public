"""校验版本与分卷。只读为缺省行为。--restore 仅在本组 .run21 内建立新目录。"""
import io
import hashlib
import json
import sys
import zipfile
from pathlib import Path, PurePosixPath, PureWindowsPath
from datetime import datetime

ROOT=Path(__file__).resolve().parents[1]
OWNER="21_mossdelta"
VERSION="R5.1.0"
ENTRY="res://districts/glass_deep/21_mossdelta/module.tscn"
DIRS=("project","sources","proof","licenses")

def member(path):
    key=PurePosixPath(path)
    if not key.parts or key.is_absolute() or ':' in path or '\\' in path or '..' in key.parts or key.as_posix()!=path:
        raise ValueError("疑似越界路径")
    if len(key.parts)<2 or key.parts[0] not in DIRS or any(k.startswith(".") or k.rstrip(" .")!=k or PureWindowsPath(k).is_reserved() for k in key.parts):
        raise ValueError("路径不属于交付四目录")
    return key

def sha(data):
    return hashlib.sha256(data).hexdigest()

def check(payload,row):
    if len(payload)!=row["bytes"] or sha(payload)!=row["sha256"]:
        raise ValueError("回读长度或 SHA-256 不合 "+row["path"])

def index_of(entries):
    keys=[member(row["path"]).as_posix().casefold() for row in entries]
    if not keys or len(set(keys))!=len(entries):raise ValueError("空表或重复文件")
    return {row["path"]:row for row in entries}

def local(base,key):
    path=base/member(key)
    if not path.resolve().is_relative_to(base.resolve()):raise ValueError("路径越界")
    return path

def load_ready(base):
    ready=json.loads((base/"ready.json").read_text("utf8"))
    if ready["owner"]!=OWNER or ready["version"]!=VERSION or ready["depends_on"]!=[] or ready["contract"]!="GT-D1.0" or ready["entry"]!=ENTRY:raise ValueError("契约、归属、入口或版本不匹配")
    if not ready["tests"] or not ready["pending"]:raise ValueError("缺少已验与未验")
    return index_of(ready["files"])

def verify_ready(base):
    rows=load_ready(base)
    known=set(rows)
    for key,row in rows.items():
        check(local(base,key).read_bytes(),row)
    all_entries={f.relative_to(base).as_posix() for f in base.rglob("*") if f.is_file() and f!=base/"ready.json" and not any(p.startswith(".") for p in f.relative_to(base).parts)}
    if all_entries!=known:raise ValueError("目录与清单不一致 "+str(all_entries.symmetric_difference(known)))
    print("21_READY_OK | 文件",len(known),"| ready.json SHA-256",sha((base/"ready.json").read_bytes()))

def read_volumes(base,to=None):
    sidecar="proof/21_bundle.json"
    raw=local(base,sidecar).read_bytes()
    manifest=json.loads(raw.decode("utf8"))
    if manifest["owner"]!=OWNER or manifest["version"]!=VERSION:raise ValueError("分卷归属不符")
    parts=index_of(manifest["parts"])
    contents=index_of(manifest["contents"])
    if list(parts)!=[f"proof/volumes/21_{VERSION}.zip.{i:03d}" for i in range(1,len(parts)+1)]:raise ValueError("卷名或顺序异常")
    if any(k in parts or k==sidecar or k.startswith("proof/volumes/") for k in contents):raise ValueError("分卷存在递归依赖")
    if (base/"ready.json").is_file():
        master=load_ready(base)
        check(raw,master[sidecar])
        for key,record in {**contents,**parts}.items():
            if master.get(key)!=record:raise ValueError("主清单与卷记录不符 "+key)
    buffer=io.BytesIO()
    for name,row in parts.items():
        data=local(base,name).read_bytes()
        check(data,row)
        buffer.write(data)
    if buffer.tell()!=manifest["bytes"] or sha(buffer.getvalue())!=manifest["sha256"]:raise ValueError("整卷摘要不合")
    with zipfile.ZipFile(buffer,"r") as z:
        if z.namelist()!=list(contents):raise ValueError("卷内记录次序、文件名或数量不符")
        for info in z.infolist():
            if info.file_size!=contents[info.filename]["bytes"]:raise ValueError("压缩条目长度不合")
        if z.testzip()!=None:raise ValueError("压缩内容 CRC 异常")
        for key,row in contents.items():
            check(z.read(key),row)
            if to is None and local(base,key).is_file():check(local(base,key).read_bytes(),row)
        if to is not None:
            # 还原可用于源文件已损坏的情况，绝不覆盖现场。全部卷先通过校验再建目录。
            to.mkdir(exist_ok=False,parents=True)
            for key,row in contents.items():
                dst=local(to,key)
                dst.parent.mkdir(parents=True,exist_ok=True)
                with dst.open("xb") as f:f.write(z.read(key))
                check(dst.read_bytes(),row)
    print("21_PARTS_OK | 分卷",len(manifest["parts"]),"| 压缩字节",manifest["bytes"],"| 有效载荷",len(manifest["contents"]),"| SHA-256",manifest["sha256"])

if __name__=="__main__":
    base=ROOT if (ROOT/"proof/21_bundle.json").is_file() else ROOT/"handoff"/VERSION
    if (base/"ready.json").is_file() and "--restore" not in sys.argv:verify_ready(base)
    dest=None
    if "--restore" in sys.argv:
        root=next((k for k in (base,*base.parents) if k.name==OWNER),None)
        if root is None:raise ValueError("只允许在本组工作根还原")
        dest=root/".run21"/("return_"+datetime.now().strftime("%Y%m%d_%H%M%S_%f"))
        if not dest.resolve().is_relative_to(root.resolve()):raise ValueError("回读位置越界")
    read_volumes(base,dest)
    if dest is not None:print("已还原至本地 .run21/"+dest.name)
