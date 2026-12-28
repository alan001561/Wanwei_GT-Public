"""Copy the exact non-release candidate to a NEW folder without starting the engine."""
from pathlib import Path
import hashlib, json, os, stat, sys

BASE="01c74f8b3c67f4f60d277f3b4776192cc45f0c0bedd18705a02b6c533656c897"
CURRENT="e7c27d6d326479ab85931f8fd9f9b3e2a7be9e16047ff7d0f6cd54b31e659c35"
PASSED="b6d3b3789768391de6224602b8270c89c6fefc7df288332972fc50a5f1a7ecdb"

def require(ok):
    if not ok:
        raise ValueError("Unexpected source, output or release; no overwrite permitted")

def sha(data):
    return hashlib.sha256(data).hexdigest()

def read(path):
    info=path.lstat()
    require(path.resolve()==path and stat.S_ISREG(info.st_mode) and info.st_nlink==1
            and not getattr(info,"st_file_attributes",0)&0x400 and info.st_size<=128*1024**2)
    return path.read_bytes()

def restore(root,out):
    play=root/"play"
    area=root/"studio-r5/candidates/realism"
    patch=area/"overlay"
    require(out.is_absolute() and out.parent.is_dir() and out.parent.resolve()==out.parent and
            not os.path.lexists(out) and not out.is_relative_to(root) and
            not any(x in ("..",".") for x in out.parts))
    original=read(play/"ready.json")
    manifest=read(patch/"ready.json")
    accepted=read(area/"acceptance.json")
    require(sha(original)==BASE and sha(manifest)==CURRENT and sha(accepted)==PASSED
            and json.loads(accepted)["manifest_sha256"]==CURRENT)
    base={x["path"]:x for x in json.loads(original)["files"]}
    final={x["path"]:x for x in json.loads(manifest)["files"]}
    require(len(final)==len(base)==1226 and set(final)==set(base) and
            len({k.casefold() for k in final})==len(final))
    changed={k for k in final if base[k]!=final[k]}
    require(len(changed)==12 and "project.godot" in changed)
    def load(key):
        require(not Path(key).drive and not Path(key).is_absolute() and ".." not in Path(key).parts)
        data=read((patch if key in changed else play)/key)
        require(sha(data)==final[key]["sha256"] and len(data)==final[key]["bytes"])
        return data
    for key in final:
        load(key)
    out.mkdir()
    for key in [*final,"ready.json"]:
        dest=out/key
        dest.parent.mkdir(exist_ok=True,parents=True)
        require(dest.parent.resolve()==dest.parent)
        data=manifest if key=="ready.json" else load(key)
        with dest.open("xb") as f:
            f.write(data)
        require(read(dest)==data)
    print("REALISM RESTORE PASS files=1226 changes=12 release=false")

if __name__=="__main__":
    require(len(sys.argv)==2)
    restore(Path(__file__).resolve().parents[3],Path(sys.argv[1]).absolute())
