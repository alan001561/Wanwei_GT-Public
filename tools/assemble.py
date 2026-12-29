"""Build a portable Godot project from 13 owned modules, without importing historical demos."""
import argparse
import hashlib
import json
import os
import shutil
import tempfile
import uuid
from pathlib import Path

import atlas
import release_gate as gate
from survey_input import ROUTES
import waterways

ROOT = Path(__file__).resolve().parents[1]
MODULES = "02_harbor 03_streets 04_rooms 05_celadon 06_terrace 07_glacier 08_kiln 09_arch 10_abyss 11_lagoon 12_salt 13_sailing 14_skyline".split()
CAST = {"a":("youtiao","hongshu","guokui","zongzi"),"b":("lvdou","taohua","ciba","guihua"),
        "c":("tangyuan","hetao","xueli","tuanzi","tangou"), "d":("tanghulu_spring","tanghulu_winter")}
DISTRICT = Path("districts/glass_tide")
OUT = ROOT / "play"
TEXT = {".godot", ".tscn", ".gd", ".gdshader", ".gdshaderinc", ".json", ".uid", ".md", ".txt", ".tres", ".import"}


def hydrography():
    """Explicit row-major map. Unknown is not an alias for open water."""
    codes = dict(open="O",site="S",apron="A",channel="C",gate="G")
    tiles = atlas.read(atlas.OUT/"tiles_index.json")["tiles"]
    return "".join(codes[r["source"]] for r in tiles)


def contents(file):
    raw = file.read_bytes()
    return raw.replace(b"\r\n", b"\n") if file.suffix in TEXT else raw


def sources():
    base = ROOT / "jobs/01_assembly/project"
    survey = base.parent / "survey"
    for file in survey.rglob("*"):
        if file.is_file():
            yield "01_assembly", file.relative_to(survey), file
    for file in [base / "project.godot", *(base / DISTRICT).glob("*"), *(base / "voyage").rglob("*")]:
        if file.is_file() and not file.name.startswith("glass_tide_demo"):
            yield "01_assembly", file.relative_to(base), file
    for name in MODULES:
        project = ROOT / "jobs" / name / "project"
        folder = project / DISTRICT / "modules" / name
        if not (folder / "module.tscn").is_file():
            raise RuntimeError(f"缺失入口 {name}")
        for file in folder.rglob("*"):
            if "tiles" in file.relative_to(folder).parts or file.name == "tile_index.json":
                continue  # Historical local surveys are retained only with their individual source modules.
            if file.is_file():
                yield name, file.relative_to(project), file
    # Only finished character meshes and their engine presets are distributable.
    for group,names in CAST.items():
        for name in names:
            glb=ROOT/"jobs/17_characters"/group/"models"/(name+".glb")
            if not glb.is_file():
                raise ValueError("缺少角色 "+name)
            for file in (glb,glb.with_suffix(".glb.import")):
                if file.is_file():
                    yield "17_characters",Path("voyage/characters")/file.name,file


def verified_copy(src, dest):
    shutil.copy2(src,dest)
    with src.open("rb") as original,dest.open("rb") as archived:
        if hashlib.file_digest(original,"sha256").digest()!=hashlib.file_digest(archived,"sha256").digest():
            raise OSError(f"备份校验失败 {src.name}")


def publish(changed, stale, manifest, data):
    """Keep the previous files until the new manifest commits the batch."""
    build = ROOT/"build"
    build.mkdir(exist_ok=True)
    backup = build/"assembly-backups"/uuid.uuid4().hex
    journal = []
    # Backups may be redirected to a separate volume. Stage next to play/ so
    # both installation and recovery can use same-volume atomic replacements.
    with tempfile.TemporaryDirectory(dir=OUT.parent,prefix=".assembly-") as tmp:
        pending = dict(changed)
        pending[manifest] = data
        for dest,raw in pending.items():
            staged = Path(tmp)/dest.relative_to(OUT)
            staged.parent.mkdir(exist_ok=True,parents=True)
            staged.write_bytes(raw)
            if staged.read_bytes()!=raw:
                raise OSError(f"临时文件写入错误 {staged.name}")
        try:
            for dest in [*stale,*pending]:
                relative = dest.relative_to(OUT)
                prior = backup/relative
                staged = Path(tmp)/relative
                dest.parent.mkdir(exist_ok=True,parents=True)
                exists = dest.exists()
                if exists:
                    prior.parent.mkdir(exist_ok=True,parents=True)
                    verified_copy(dest,prior)
                if dest in pending:
                    # The old file stays at its live path if replacement is
                    # denied (e.g. a Windows reader still holds ready.json).
                    os.replace(staged,dest)
                else:
                    dest.unlink()
                journal.append((dest,prior if exists else None))
        except BaseException as cause:
            errors = []
            for dest,prior in reversed(journal):
                try:
                    if prior:
                        restore=Path(tmp)/dest.relative_to(OUT)
                        restore.parent.mkdir(exist_ok=True,parents=True)
                        verified_copy(prior,restore)
                        os.replace(restore,dest)
                    elif dest.is_file():
                        dest.unlink()
                except OSError as err:
                    errors.append(str(err))
            if errors:
                raise OSError(f"回滚受阻，请从 {backup} 恢复：{errors}") from cause
            raise


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--certify", action="store_true",help="独立冷恢复并运行完整回归")
    parser.add_argument("--godot",type=Path)
    args=parser.parse_args()
    check=args.check
    if args.certify and (not args.godot or not args.godot.is_file()):
        parser.error("--certify 需要 --godot 指定引擎程序")
    if args.godot and not args.certify:
        parser.error("--godot 只适用于 --certify")
    index = []
    paths = set()
    changes = {}
    stale = []
    uids = {}
    report = atlas.verify(atlas.OUT)
    coverage = waterways.check(atlas.OUT,ROUTES,coast=ROOT/"jobs/01_assembly/project"/waterways.COAST_PATH)
    manifest = OUT/"ready.json"
    if OUT.is_symlink() or OUT.is_junction() or manifest.is_symlink():
        raise ValueError("不允许重定向发行路径")
    prior = json.loads(manifest.read_bytes()) if manifest.exists() else {}
    old = {r["path"]:r["sha256"] for r in prior.get("files",[])}
    files = sorted(sources())
    # Engine-generated metadata belongs to its adjacent source, never to the user's cache.
    for owner, relative, file in list(files):
        ext = ".uid" if file.suffix in {".gd", ".gdshader", ".gdshaderinc"} else ".import" if file.suffix in {".jpg", ".glb", ".png", ".wav", ".ogg", ".ttf", ".webp"} else None
        if not ext:
            continue
        sidecar = file.with_name(file.name + ext)
        generated = OUT / (relative.as_posix()+ext)
        if not sidecar.exists() and generated.is_file() and not generated.is_symlink():
            if check:
                raise ValueError(f"引擎新生成的元数据尚未同步 {relative}")
            sidecar.write_bytes(contents(generated))
            files.append((owner,relative.with_name(sidecar.name),sidecar))
        elif ext==".import" and sidecar.is_file() and generated.is_file() and not generated.is_symlink():
            # A newly authored import preset is completed by Godot with the
            # UID and platform cache locations. Accept only that first import.
            preset = contents(sidecar)
            result = contents(generated)
            if (b'uid="uid://' not in preset and b'uid="uid://' in result and
                    b'source_file="res://'+relative.as_posix().encode()+b'"' in result and
                    not check and all(line in result.splitlines() for line in preset.splitlines() if line)):
                sidecar.write_bytes(result)
    for owner, relative, file in sorted(files):
        if any(part.startswith(".") for part in relative.parts) or file.suffix in {".tmp", ".log", ".bak"}:
            continue
        if relative.as_posix().lower() in paths or file.is_symlink() or not file.resolve().is_relative_to(ROOT / "jobs" / owner):
            raise ValueError(f"路径冲突 {relative}")
        paths.add(relative.as_posix().lower())
        data = contents(file)
        if file.suffix==".uid":
            uid = data.strip()
            if not uid.startswith(b"uid://") or uid in uids or not file.with_suffix("").is_file():
                raise ValueError(f"孤立或重复的 UID {relative} {uids.get(uid)}")
            uids[uid] = relative
        if file.suffix in TEXT and (b":\\Users\\" in data or b":/Users/" in data):
            raise ValueError(f"绝对路径 {relative}")
        index.append(dict(owner=owner, path=relative.as_posix(), bytes=len(data), sha256=hashlib.sha256(data).hexdigest()))
        dest = OUT / relative
        if not dest.resolve().is_relative_to(OUT):
            raise ValueError(relative)
        if not dest.is_file() or contents(dest) != data:
            if check:
                raise ValueError(f"内容不同 {relative}")
            if dest.exists() and old.get(relative.as_posix())!=hashlib.sha256(contents(dest)).hexdigest():
                raise ValueError(f"保护 play 中未交接的改动 {relative}")
            changes[dest]=data
    for file in OUT.rglob("*"):
        if file.is_file() and file != manifest and ".godot" not in file.parts and file.relative_to(OUT).as_posix().lower() not in paths:
            if check or file.is_symlink() or not file.resolve().is_relative_to(OUT) or old.get(file.relative_to(OUT).as_posix())!=hashlib.sha256(contents(file)).hexdigest():
                raise ValueError(f"未登记或已改动的文件 {file}")
            stale.append(file)
    if not report.passed or set(coverage["routes"])!=set(atlas.read(atlas.PLAN_FILE)["required_routes"]):
        raise ValueError("海域规划尚未通过独立检查")
    tests = ["res://voyage/"+name+".gd" for name in gate.PROBES]
    if any(t[6:] not in paths for t in tests):
        raise ValueError("缺失必需的回归脚本")
    doc = dict(contract="GT-1.1", owner="01_assembly", version="2.2.0", files=index,
               tests=tests, coverage=coverage["stats"],hydrography=hydrography())
    evidence = None if args.certify else prior.get("verification")
    doc["pending"] = gate.pending(doc,evidence)
    if not doc["pending"]:
        doc["verification"] = evidence
    elif check:
        raise ValueError(doc["pending"][0])
    if not check and (changes or stale or prior!=doc):
        publish(changes,stale,manifest,(json.dumps(doc,indent=2)+"\n").encode())
    if args.certify:
        evidence = gate.certify(OUT,doc,args.godot.resolve())
        if gate.pending(doc,evidence):
            raise ValueError("回执与候选版本不一致")
        doc.update(verification=evidence,pending=[])
        publish({},[],manifest,(json.dumps(doc,indent=2)+"\n").encode())
    if json.loads(manifest.read_bytes())!=doc:
        raise ValueError("清单与源件不同")
    print(f"Verified {len(index)} files, {len(MODULES)} modules, {sum(f['bytes'] for f in index)} bytes")
    for reason in doc["pending"]:
        print("待验",reason)


if __name__ == "__main__":
    main()
