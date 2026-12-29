"""Single, versioned contract between the Godot sampler and the atlas compiler."""
import hashlib
import json
import re
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
PLAN_FILE = ROOT / "tools/survey_plan.json"
SPEC = json.loads((ROOT / "jobs/15_audit/world_spec.json").read_bytes())
MODULES = Path("districts/glass_tide/modules")
ROUTES = ROOT / "jobs/13_sailing/project" / MODULES / "13_sailing/route_manifest.json"
SAMPLE = re.compile(r"^([0-9]{2})_x([0-9]{3})_z([0-9]{3})\.bin$")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def unique(fields):
    values = {}
    for key, value in fields:
        if key in values:
            raise ValueError(f"重复键 {key}")
        values[key] = value
    return values


def read(path):
    return json.loads(path.read_bytes(), object_pairs_hook=unique)


def owner(ix, iz):
    found = [s["id"] for s in SPEC["owners"]
             if s["ix"][0] <= ix <= s["ix"][1] and s["iz"][0] <= iz <= s["iz"][1]]
    if len(found) != 1:
        raise ValueError(f"归属不明或越界 x{ix:03d}_z{iz:03d}")
    return found[0]


def name(ix, iz):
    return f"x{ix:03d}_z{iz:03d}"


def sites(plan):
    if (plan["schema"], plan["contract"], plan["tile_size_m"], plan["grid_size"], plan["halo_m"]) != (
            1, SPEC["contract"], SPEC["tile_size_m"], SPEC["grid_size"], 1):
        raise ValueError("规划与 GT-1.1 不一致")
    if sorted(plan["required_gates"]) != sorted(SPEC["gates"]):
        raise ValueError("通水口规划不完整")
    if sorted(s["id"] for s in plan["sites"]) != sorted(s["id"] for s in SPEC["owners"]):
        raise ValueError("区域规划不完整或重复")
    result = {}
    for site in plan["sites"]:
        x, z, w, h = site["rect"]
        if any(type(v) is not int for v in (x,z,w,h)) or min(w,h) <= 0 or max(x+w,z+h)>128 or min(x,z)<0:
            raise ValueError(f"区域范围无效 {site}")
        for iz in range(z,z+h):
            for ix in range(x,x+w):
                if (ix,iz) in result or owner(ix,iz) != site["id"]:
                    raise ValueError(f"重复或错误归属 {name(ix,iz)}")
                result[ix,iz] = site["id"]
    return result


def signature(plan):
    sources = {}
    for site in plan["sites"]:
        if not site["source"]:
            raise ValueError("缺少采样源")
        for rel in site["source"]:
            if not re.fullmatch(site["id"] + r"_[a-z]+/[a-z_]+\.gd", rel) or rel in sources:
                raise ValueError(f"无效源件 {rel}")
            file = ROOT / "jobs" / rel.split("/")[0] / "project" / MODULES / rel
            sources[rel] = digest(file.read_bytes().replace(b"\r\n",b"\n"))
    return dict(schema=1, plan=digest(PLAN_FILE.read_bytes()),
                sampler=digest((ROOT/"tools/survey.gd").read_bytes()), sources=sources)


def samples(folder, plan):
    required = sites(plan)
    actual = {}
    for path in folder.iterdir():
        if not path.is_file() or path.is_symlink():
            raise ValueError(f"采样目录夹杂其他文件 {path.name}")
        if path.name == "complete.json":
            continue
        match = SAMPLE.fullmatch(path.name)
        if not match:
            raise ValueError(f"未登记的旧文件 {path.name}")
        code, x, z = match.groups()
        key = int(x),int(z)
        if key in actual:
            raise ValueError(f"重复采样 {path.name}")
        if owner(*key) != code:
            raise ValueError(f"错误归属 {path.name}")
        actual[key] = path
    if required.keys() != actual.keys():
        raise ValueError(f"坐标不符，缺 {sorted(name(*p) for p in required.keys()-actual.keys())}，"
                         f"多 {sorted(name(*p) for p in actual.keys()-required.keys())}")
    receipt = folder/"complete.json"
    if not receipt.is_file():
        raise ValueError("采样未完成，缺少完整凭据")
    info = read(receipt)
    if not re.match(r"^4\.8(?:\.\d+)?-stable\b",info.get("engine","")) or any(info.get(k)!=v for k,v in signature(plan).items()):
        raise ValueError("引擎、采样源件或规划已过期，请重新采样")
    if set(info["samples"]) != {f.name for f in actual.values()}:
        raise ValueError("采样凭据文件集合不符")
    data = {}
    for key,path in actual.items():
        raw = path.read_bytes()
        if len(raw)!=259*259*4:
            raise ValueError(f"字节数错误 {path.name}")
        if digest(raw)!=info["samples"][path.name]:
            raise ValueError(f"样本哈希不符 {path.name}")
        field = np.frombuffer(raw,dtype="<i4").reshape(259,259)
        if field.min() < -1000000 or field.max() > 1000000:
            raise ValueError(f"超出地形高度范围 {path.name}")
        data[key] = field
    # The three overlapping strips include the adjacent inner samples for normals.
    for (x,z), field in data.items():
        for key, a, b in [((x+1,z),field[:, -3:],(slice(None),slice(3))),
                          ((x,z+1),field[-3:, :],(slice(3),slice(None)))]:
            if key in data and not np.array_equal(a,data[key][b]):
                raise ValueError(f"采样接缝不一致 {name(x,z)} ↔ {name(*key)}")
    return data,info
