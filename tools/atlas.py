"""Pack actual Godot base surfaces. Ocean-only addresses have no height or edge file."""
import argparse
import errno
import json
import math
import os
import shutil
import struct
import sys
import tempfile
import uuid
from pathlib import Path

from survey_input import ROOT, PLAN_FILE, SPEC, digest, owner, read, samples, signature
import bathymetry as ocean

sys.path.insert(0, str(ROOT/"jobs/15_audit"))
from terrain_seams import gate_segments
from audit_tool import validate_index

OUT = ROOT / "jobs/01_assembly/survey"


def edges(data, ix, iz):
    # Ground classification for the navigation atlas: deep bed, shoal, sand, slope, highlands.
    result = {}
    for side, x, z, horizontal in (("N",0,0,True),("S",0,256,True),("W",0,0,False),("E",256,0,False)):
        normals, soils = bytearray(), bytearray()
        for j in range(257):
            p = (z+1)*259+x+1+j*(1 if horizontal else 259)
            dx = data[p-1] - data[p+1]
            dz = data[p-259] - data[p+259]
            scale = 32767/math.hypot(dx,2000,dz)
            normals.extend(struct.pack("<hhh",*(round(v*scale) for v in (dx,2000,dz))))
            h = data[p]
            state = 1 if h <= -8000 else 2 if h < 0 else 3 if h < 1200 else 4 if h < 30000 else 5
            soils.extend(struct.pack("<I",state))
        key = ("H" if horizontal else "V")+f"{ix+x//256:03d}_{iz+z//256:03d}"
        fixed = (iz+z//256) if horizontal else (ix+x//256)
        gates = gate_segments(ix,iz,side,SPEC["gates"]) if fixed in (0,48,80,128) else []
        result[side] = dict(edge_id=key, order="+x" if horizontal else "+z",
                            normal_sha256=digest(normals), material_sha256=digest(soils),
                            roads=[], waterways=gates)
    return result


def backup_index(folder):
    table = {}
    for file in folder.rglob("*"):
        if file.is_symlink() or file.is_junction():
            raise ValueError(f"海图备份中不允许重定向 {file.name}")
        if file.is_file():
            table[file.relative_to(folder)] = digest(file.read_bytes())
    return table


def park_previous(live, archive, transaction):
    """Use a same-volume rollback when build/survey-backups is on another drive."""
    if not live.exists():
        return None
    try:
        return live.rename(archive)
    except OSError as error:
        if error.errno != errno.EXDEV and getattr(error,"winerror",None) != 17:
            raise
    # A cross-volume move is a copy + delete and cannot serve as a commit point.
    # Before touching live, verify the durable copy byte-for-byte, including membership.
    prior = backup_index(live)
    partial = archive.with_suffix(".partial")
    shutil.copytree(live,partial,symlinks=True)
    if not prior or backup_index(partial)!=prior or backup_index(live)!=prior:
        raise OSError("跨盘海图备份校验失败，原版未切换")
    partial.rename(archive)
    return live.rename(transaction/"previous")


def pack(folder, *, coastline=None):
    plan = read(PLAN_FILE)
    sources, info = samples(folder, plan)
    if OUT.is_symlink() or OUT.is_junction() or (OUT.exists() and not OUT.is_dir()):
        raise ValueError("不允许替换重定向的地形目录")
    if folder.resolve().is_relative_to(OUT.resolve()):
        raise ValueError("采样输入不得位于输出目录")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT.parent,prefix=".survey-") as tmp:
        stage = Path(tmp)/"candidate"
        stage.mkdir()
        write_tiles(stage, sources, info, plan)
        verify(stage)
        artifact = None
        if coastline is not None:
            target, blob = coastline(stage)
            if (target != ROOT/"jobs/01_assembly/project/voyage/coast/shoals.bin"
                    or target.is_symlink() or not target.resolve().is_relative_to(ROOT/"jobs/01_assembly/project")
                    or not blob.startswith(b"COA5")):
                raise ValueError("海岸缓存无效")
            artifact = Path(tmp)/"shoals.bin"
            artifact.write_bytes(blob)
            if artifact.read_bytes()!=blob:
                raise OSError("海岸缓存写入不完整")
        previous = ROOT/"build"/"survey-backups"/uuid.uuid4().hex
        previous.parent.mkdir(exist_ok=True,parents=True)
        if artifact and target.exists():
            shutil.copy2(target,previous.with_suffix(".bin"))
            if previous.with_suffix(".bin").read_bytes()!=target.read_bytes():
                raise OSError("旧海岸缓存备份不完整")
        rollback = park_previous(OUT,previous,Path(tmp))
        swapped = False
        try:
            stage.rename(OUT)
            swapped = True
            if artifact:
                os.replace(artifact,target)
        except BaseException:
            if swapped:
                OUT.rename(stage)
            if rollback:
                rollback.rename(OUT)
            raise
        print(f"Atlas verified, previous survey: {previous.name if previous.exists() else 'none'}")


def write_tiles(stage, sources, info, plan):
    grid = ocean.banks()
    grid_bytes = grid.tobytes()
    (stage/"sea_lattice.i32").write_bytes(grid_bytes)
    sources,kinds = ocean.terrain(plan, sources, grid)
    records = []
    for iz in range(128):
        for ix in range(128):
            name = f"x{ix:03d}_z{iz:03d}"
            record = dict(id=name,ix=ix,iz=iz,owner=owner(ix,iz),terrain="ocean",source="open")
            records.append(record)
            source = sources.get((ix,iz))
            if source is None:
                continue
            data = source.ravel().tolist()
            raw = source[1:-1,1:-1].tobytes()
            edge = dict(version=1, tile_id=name, has_ground=True, origin_xz_m=[(ix-64)*256,(iz-64)*256],
                        edges=edges(data,ix,iz))
            edge_bytes = (json.dumps(edge,indent=2)+"\n").encode()
            directory = stage / "tiles" / name
            directory.mkdir(parents=True,exist_ok=True)
            (directory/"height_mm.i32").write_bytes(raw)
            (directory/"edges.json").write_bytes(edge_bytes)
            record.update(terrain="ground",source=kinds[ix,iz],path="tiles/"+name,height_sha256=digest(raw),edges_sha256=digest(edge_bytes))
    atlas = dict(version=1, scope="full", tile_size_m=256, height_sampling_m=1,
                 layer="Base terrain only. Decks and bridges are separate. Open water uses a bounded depth field.",
                 sea=dict(model=ocean.MODEL,step_m=ocean.STEP,side=ocean.N,path="sea_lattice.i32",sha256=digest(grid_bytes)),
                 tiles=records)
    atlas["survey"] = info
    (stage/"tiles_index.json").write_text(json.dumps(atlas,separators=(",",":"))+"\n",encoding="utf-8",newline="\n")
    print(f"{len(records)} addresses, {sum(r['terrain']=='ground' for r in records)} terrain tiles")


def verify(folder):
    plan = read(PLAN_FILE)
    doc = read(folder/"tiles_index.json")
    receipt = doc["survey"]
    if any(receipt.get(k)!=v for k,v in signature(plan).items()):
        raise ValueError("采样源件已更改，需重新采样")
    model = ocean.banks().tobytes()
    fields = dict(model=ocean.MODEL, step_m=ocean.STEP, side=ocean.N,
                  path="sea_lattice.i32",sha256=digest(model))
    if doc["sea"]!=fields or (folder/fields["path"]).read_bytes()!=model:
        raise ValueError("外海基准网缺失或已变化")
    kinds = ocean.footprint(plan)
    if len(doc["tiles"])!=plan["grid_size"]**2:
        raise ValueError("地址数量错误")
    expected = {"tiles_index.json",fields["path"]}
    origin = set()
    for i,r in enumerate(doc["tiles"]):
        ix,iz = i%128,i//128
        key = f"x{ix:03d}_z{iz:03d}"
        kind = kinds.get((ix,iz),"open")
        if (r["id"],r["ix"],r["iz"],r["owner"],r["source"])!=(key,ix,iz,owner(ix,iz),kind):
            raise ValueError(f"索引坐标或来源不一致 {key}")
        if kind=="site":
            origin.add(r["owner"]+"_"+key+".bin")
        if kind=="open":
            if r["terrain"]!="ocean" or "path" in r:
                raise ValueError(f"开放海域规划不符 {key}")
            continue
        if r["terrain"]!="ground" or r["path"]!="tiles/"+key:
            raise ValueError(f"采样块缺失 {key}")
        for file in ("height_mm.i32","edges.json"):
            expected.add(r["path"]+"/"+file)
    if set(receipt["samples"])!=origin:
        raise ValueError("采样来源与规划范围不符")
    if {p.relative_to(folder).as_posix() for p in folder.rglob("*") if p.is_file()}!=expected:
        raise ValueError("地形目录漏件或夹带过期文件")
    report = validate_index(folder,scope="full")
    if not report.passed:
        raise ValueError(f"地形委托验收失败 {report.errors[:3]}")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder",type=Path)
    pack(parser.parse_args().folder)
