"""只读核验卷表。传 --recover 将在本副本 work 下重组至全新的目录，不覆盖既有工程。"""
from pathlib import Path, PurePosixPath
import hashlib,json,io,sys,zipfile
from datetime import datetime

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def safe_path(root,name):
    p=PurePosixPath(name)
    if p.is_absolute() or ".." in p.parts or not p.parts or p.as_posix()!=name or p.parts[0] not in ("project","sources","proof","licenses") or "\\" in name or ":" in name:
        raise ValueError("卷内路径不属于本件 "+name)
    absolute=root.resolve().joinpath(*p.parts).resolve()
    if not absolute.is_relative_to(root.resolve()):raise ValueError(name)
    return absolute

def check_files(folder,record):
    for info in record:
        f=safe_path(folder,info["path"])
        if not f.is_file() or f.stat().st_size!=info["bytes"] or digest(f)!=info["sha256"]:
            raise ValueError("交件回读不符 "+info["path"])

def unpack(folder,recovered=None):
    payload=folder/"proof/38_volumes"
    table=json.loads((payload/"38_parts.json").read_text(encoding="utf8"))
    if table.get("owner")!="38_orchidshade" or table.get("version")!="R5.38.1.0" or not table.get("parts"):
        raise ValueError("分卷归属或版本不符")
    names=[v["path"].casefold() for v in table["source"]]
    if len(names)!=len(set(names)):
        raise ValueError("卷内同名文件重复")
    data=io.BytesIO()
    for i,block in enumerate(table["parts"],1):
        if block["path"]!="proof/38_volumes/38_"+table["version"]+".zip.%03d"%i:
            raise ValueError("分卷次序不符 "+block["path"])
        f=safe_path(folder,block["path"])
        if not f.is_file():raise ValueError("分卷缺失 "+block["path"])
        if f.stat().st_size!=block["bytes"] or digest(f)!=block["sha256"]:
            raise ValueError("分卷不符 "+block["path"])
        data.write(f.read_bytes())
    calculated=hashlib.sha256(data.getbuffer()).hexdigest()
    if data.tell()!=table["bytes"] or calculated!=table["sha256"]:
        raise ValueError("重组摘要不符")
    expected={v["path"]:v for v in table["source"]}
    with zipfile.ZipFile(data) as z:
        if len(z.namelist())!=len(expected) or set(z.namelist())!=set(expected):
            raise ValueError("卷内清单与归档不符")
        for name in expected:safe_path(recovered if recovered is not None else folder,name)
        if recovered is not None:
            recovered.mkdir(parents=True,exist_ok=False)
        for info in z.infolist():
            record=expected[info.filename]
            if info.file_size!=record["bytes"]:
                raise ValueError("卷内字节不符 "+info.filename)
            raw=z.read(info)
            if hashlib.sha256(raw).hexdigest()!=record["sha256"]:
                raise ValueError("卷内摘要不符 "+info.filename)
            if recovered is not None:
                f=safe_path(recovered,info.filename)
                f.parent.mkdir(parents=True,exist_ok=True)
                f.write_bytes(raw)
    if recovered is not None:
        check_files(recovered,table["source"])
    return {"版本":table["version"],"分卷数":len(table["parts"]),"卷内文件":len(expected),"重组字节":table["bytes"],"重组摘要":calculated,"逐件回读":True}

if __name__=="__main__":
    here=Path(__file__).resolve().parents[1]
    if not (here/"ready.json").exists() and (here/"handoff/R5.38.1.0/ready.json").exists():
        folder=here/"handoff/R5.38.1.0"
    else:folder=here
    dest=None
    if "--recover" in sys.argv:
        base=here
        if here.name=="R5.38.1.0" and here.parent.name=="handoff" and here.parent.parent.name=="38_orchidshade":
            base=here.parent.parent
        dest=base/"work"/("38_恢复_"+datetime.now().strftime("%Y%m%d_%H%M%S_%f"))
        if not dest.resolve().is_relative_to(base.resolve()):raise ValueError("恢复位置超出本件")
    result=unpack(folder,dest)
    print("分卷核对",result)
    if dest is not None:
        print("重组完成",dest.relative_to(base).as_posix())
    manifest=folder/"ready.json"
    if manifest.exists() and dest is None:
        ready=json.loads(manifest.read_text(encoding="utf8"))
        check_files(folder,ready["files"])
        print("固定版回读",len(ready["files"]),"项，全部一致")
