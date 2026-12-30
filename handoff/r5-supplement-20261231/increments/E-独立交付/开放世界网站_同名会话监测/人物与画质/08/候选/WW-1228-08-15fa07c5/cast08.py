"""只读 GLB 取样。模型米制 (x, 高, 前)，母网设计空间厘米 (x, 前, 高)。"""
from pathlib import Path
import hashlib
import json
import struct
import numpy as np

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parents[2] / "双装核验" / "hawthorn-1227"
ORIGINAL = {
    "winter": "d41448ef505bc699550144bcb3e446b7e22992250fd223890141b4112c8e4fa0",
    "spring": "9e9737d46259183ab023340dba3a62e733fcb5c9946b44b56e85745d5a3b241f",
}
LIDS = ("lidRise", "lidFall", "lidDepth")
EYES = ("lidMask", "iris.L", "iris.R")


class Cast:
    def __init__(self, style):
        self.style = style
        p = SOURCE / "studio" / "cast" / ("tanghulu_" + style + ".glb")
        data = p.read_bytes()
        self.sha = hashlib.sha256(data).hexdigest()
        assert self.sha == ORIGINAL[style] == p.with_suffix(".verified").read_text("ascii").strip()
        magic, ver, size, n, kind = struct.unpack_from("<4sIII4s", data)
        assert (magic, ver, size, kind) == (b"glTF", 2, len(data), b"JSON")
        self.doc = j = json.loads(data[20:20+n])
        length, kind = struct.unpack_from("<I4s", data, n+20)
        assert kind == b"BIN\0" and n+28+length == len(data)
        self.buffer = memoryview(data)[n+28:]
        self.bones = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]
        self.prims = {j["materials"][pr["material"]]["name"]: pr for pr in j["meshes"][0]["primitives"]}
        self.tris = sum(j["accessors"][pr["indices"]]["count"]//3 for pr in self.prims.values())

    def read(self, idx):
        a = self.doc["accessors"][idx]
        b = self.doc["bufferViews"][a["bufferView"]]
        assert "sparse" not in a and b.get("buffer", 0) == 0
        typ = np.dtype({5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]])
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        stride = b.get("byteStride", typ.itemsize*width)
        skip = a.get("byteOffset", 0)
        assert skip+(a["count"]-1)*stride+typ.itemsize*width <= b["byteLength"]
        v = np.ndarray((a["count"], width), typ, self.buffer,
                       offset=b.get("byteOffset", 0)+skip, strides=(stride, typ.itemsize))
        return v.astype(float)/np.iinfo(typ).max if a.get("normalized") else v

    def part(self, name):
        pr = self.prims[name]
        a = {k: self.read(idx) for k, idx in pr["attributes"].items()}
        a["tri"] = self.read(pr["indices"]).reshape(-1, 3).astype(np.int32)
        a["cm"] = a["POSITION"][:, (0, 2, 1)].astype(float)*100
        return a

    def translations(self, anim_name):
        """读取原动画中相对头骨的平移增量；不假设关键帧间隔或闭眼时刻。"""
        j = self.doc
        head = j["nodes"][j["skins"][0]["joints"][self.bones.index("head")]]
        act = next(a for a in j["animations"] if a["name"] == anim_name)
        tracks = {}
        for ch in act["channels"]:
            target = ch["target"]
            node = j["nodes"][target["node"]]
            if node["name"] not in LIDS+EYES:
                continue
            assert target["node"] in head["children"]
            s = act["samplers"][ch["sampler"]]
            if target["path"] != "translation":
                assert s.get("interpolation", "LINEAR") in ("STEP", "LINEAR")
                neutral = {"scale": [1,1,1], "rotation":[0,0,0,1]}[target["path"]]
                assert np.allclose(self.read(s["output"]), neutral, atol=1e-7)
                assert np.allclose(node.get(target["path"],neutral), neutral, atol=1e-7)
                continue
            assert s.get("interpolation", "LINEAR") == "LINEAR"
            times = self.read(s["input"]).ravel().astype(float)
            assert np.all(np.diff(times) > 0)
            v = self.read(s["output"]).astype(float)-node["translation"]
            tracks[node["name"]] = times, v[:, (0, 2, 1)]*100
        assert len(tracks) == 6
        t = np.unique(np.concatenate([k[0] for k in tracks.values()]))
        return t, {k: np.array([np.interp(t, times, axis) for axis in v.T]).T
                   for k, (times, v) in tracks.items()}


def components(xyz, tri):
    """先按米保留六位再合并同位点，返回每个顶点所属位置及其连通片。"""
    _, inv = np.unique(np.rint(xyz*10000).astype(np.int64), axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    root = list(range(int(inv.max())+1))
    def find(k):
        while root[k] != k:
            root[k] = root[root[k]]
            k = root[k]
        return k
    for a, b, c in inv[tri].tolist():
        r = find(a)
        root[find(b)] = r
        root[find(c)] = r
    return inv, np.array([find(k) for k in inv])


def inspect(cast, changed=None):
    changed = changed or {}
    parts = [changed[k] if k in changed else cast.part(k) for k in
             ("02_Peach", "06_PorcelainInk", "07_Spark", "08_IrisLight")]
    xyz, tri, labels = [], [], []
    start = 0
    for p in parts:
        xyz.append(p["cm"])
        tri.append(p["tri"]+start)
        start += len(p["cm"])
        labels.append(np.where(p["WEIGHTS_0"] > 0, p["JOINTS_0"].astype(int), -1))
    xyz, tri, labels = map(np.concatenate, (xyz, tri, labels))
    loc, part = components(xyz, tri)
    head = (labels == cast.bones.index("head")).any(axis=1) & ((labels >= 0).sum(axis=1) == 1)
    main = np.bincount(part[head]).argmax()
    lid = np.isin(labels, [cast.bones.index(k) for k in LIDS]).any(axis=1)
    eye = np.isin(labels, [cast.bones.index(k) for k in ("iris.L", "iris.R", "lidMask")]).any(axis=1)
    counts = lambda mask: int(len(np.unique(loc[mask])))
    total = cast.tris+sum(len(p["tri"])-len(cast.part(k)["tri"]) for k, p in changed.items())
    return dict(style=cast.style, input_sha256=cast.sha, triangles=total, bones=len(cast.bones),
                head_positions=counts(part == main), lid_positions=counts(lid),
                lids_connected=counts(lid & (part == main)), eye_positions=counts(eye),
                eyes_connected=counts(eye & (part == main)),
                lid_pieces=sorted(counts(lid & (part == p)) for p in np.unique(part[lid])))


def compact(part, remove):
    """只淘汰指定三角形，拒绝产生悬空索引或跨区丢点。"""
    tri = part["tri"][~remove]
    ids, inverse = np.unique(tri, return_inverse=True)
    out = {k: v[ids] for k, v in part.items() if k != "tri"}
    out["tri"] = inverse.reshape(-1, 3).astype(np.int32)
    return out, ids


def without_pipes(cast):
    """四条独立睑沿和两条头骨固定折痕退役，保留眉毛、睫毛与眼球层。"""
    p = cast.part("06_PorcelainInk")
    loc, root = components(p["cm"], p["tri"])
    moving = np.any(np.isin(p["JOINTS_0"], [cast.bones.index(k) for k in LIDS])
                    & (p["WEIGHTS_0"] > 0), axis=1)
    remove = np.zeros(len(root), bool)
    for k in np.unique(root[moving]):
        ids = root == k
        if len(np.unique(loc[ids])) == 232:
            assert moving[ids].all() and np.ptp(p["cm"][ids, 0]) > 5.
            remove |= ids
    assert remove.sum() == 928
    for side in (-1, 1):
        x, d, z = p["cm"].T
        where = ((side*x > 2.2) & (side*x < 6.7) & (d > 7.6) &
                 (z > 147.03) & (z < 147.78) &
                 (p["JOINTS_0"][:,0] == cast.bones.index("head")) &
                 (p["WEIGHTS_0"][:,0] == 1.))
        ids = np.isin(root, np.unique(root[where]))
        assert np.array_equal(ids, where) and ids.sum() == 96 and len(set(root[ids])) == 1
        remove |= ids
    assert remove.sum() == 1120
    tri = remove[p["tri"]]
    assert np.array_equal(tri.any(1), tri.all(1))
    result, keep = compact(p, tri.all(1))
    assert np.array_equal(np.flatnonzero(~remove), keep)
    return result


if __name__ == "__main__":
    for style in ORIGINAL:
        c = Cast(style)
        print(inspect(c))
        for anim in ("idle-loop", "greet"):
            t, v = c.translations(anim)
            at = v["lidRise"][:, 2].argmax()
            print(anim, len(t), round(t[at]*24, 4), {k: a[at].round(6).tolist() for k, a in v.items()})
