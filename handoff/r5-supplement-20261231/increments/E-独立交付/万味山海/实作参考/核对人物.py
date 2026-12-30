"""只读复核 2026-12-28 16:01 的人物候选。只读模型、清单和着色器，不启动游戏。"""
from collections import Counter, defaultdict
import hashlib
import json
import math
from pathlib import Path
import struct

ROOT = Path("D:/AI项目工作区/万味山海-人物精修-试玩")
SHOTS = ROOT.parent / "总控-人物对照验证" / "14509ab2aa96"
PLAY = ROOT / "play"
STREET = PLAY / "districts/glass_tide/modules/03_streets"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(p):
    with p.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def read_json(p):
    return json.loads(p.read_bytes())


def verify():
    require(digest(ROOT/"overlay.json") == "14509ab2aa9671ce3ef8ee9d2f0abed46abdfa9e17a56d4caf06bace1245cb8e", "人物候选已变，需重新对照")
    require(digest(PLAY/"ready.json") == "4ca5645c7f643e75811cdc879db0b96a4c810e8d4b0935bc632ec3b5919ea0c6", "试玩版本已变")
    changes = read_json(ROOT/"overlay.json")["files"]
    for rel, pair in changes.items():
        p = PLAY / rel
        require(p.resolve().is_relative_to(PLAY.resolve()) and digest(p) == pair["new"], "候选文件已变 " + rel)
    frames = read_json(SHOTS/"frames-all.json")
    require(len(frames) == len({i["image"] for i in frames}) == 69, "实拍清单已变")
    require(all(Path(f["image"]).name == f["image"] and (SHOTS/f["image"]).is_file() for f in frames), "缺少画面")
    print("覆盖文件摘要", len(changes), "项相符。画面清单", len(frames), "个独立文件存在")
    for key in ["zongzi", "tanghulu_winter"]:
        a, b = [next(i for i in frames if i["id"] == key and i["view"] == v) for v in ["day", "night"]]
        require(all(a[p] == b[p] for p in ("camera", "time", "fov", "pose", "size")), key+" 日夜同机位条件变化")
        print(key, "相机和姿态相同", a["pose"], a["time"], "秒，视野", a["fov"], "天气编号", a["weather"], b["weather"])


def check_lights():
    street = (STREET/"street_module.gd").read_text("utf8")
    dock = (STREET/"dockyard.gd").read_text("utf8")
    shop = (STREET/"shophouse.gd").read_text("utf8")
    for text, fragments in [
        (street, ["light.omni_range = 5.2", "light.position.distance_squared_to(_focus)<48.0**2", "_night_amount>.02"]),
        (dock, ["Vector3(-94,1.25,64+side*4.3)", "Vector3(-71.5,2.4,64+side*4.3)", "Vector3(0,4,-side*.83)", "hook-Vector3.UP*1.18"]),
        (shop, ["serial = int(spec.id.substr(1))", "if serial<=2:", "Vector3(s*(half-.32),storey-.06,1.37)", "site.position+hook-Vector3.UP*1.16"]) ]:
        require(all(i in text for i in fragments), "街灯算法变化，需要重新推导")
    houses = read_json(STREET/"buildings.json")["buildings"]
    lamps = [(x, 64+s*(4.3-.83)) for x in (-94, -71.5) for s in (-1, 1)]
    for h in houses:
        if int(h["id"][1:]) <= 2:
            require(h["yaw"] == 0, "建筑角度变化")
            x, z = h["position"]
            lamps.extend((x+s*(h["width"]/2-.32), z+1.37) for s in (-1, 1))
    require(len(lamps) == 8, "灯数变化")
    print("仅 03 常规街灯，平面坐标", lamps)
    for name, p in [("粽叶粽", (-53, 99)), ("糖葫芦", (-62, 64.82)), ("油条", (-71, 66.38))]:
        d, lamp = min((math.dist(p, l), l) for l in lamps)
        print(name, "站位至最近灯的水平距离", round(d, 4), "米，灯位", lamp,
              "超出半径，人物站位不在范围内" if d>5.2 else "还需核对高度和开关")


def read_model(p):
    with p.open("rb") as f:
        magic, ver, length, n, header = struct.unpack("<4sIII4s", f.read(20))
        require((magic, ver, length, header) == (b"glTF", 2, p.stat().st_size, b"JSON"), "GLB 结构变化")
        g = json.loads(f.read(n))
        size, tag = struct.unpack("<I4s", f.read(8))
        require(tag == b"BIN\x00", "未找到模型数据段")
        data = f.read(size)
        require(len(data) == size and not f.read(1), "模型长度异常")

    def accessor(k):
        a = g["accessors"][k]
        v = g["bufferViews"][a["bufferView"]]
        require("sparse" not in a and v["buffer"] == 0, "不支持的缓冲布局")
        dim = {"SCALAR":1, "VEC2":2, "VEC3":3, "VEC4":4}[a["type"]]
        fmt = struct.Struct("<" + str(dim) + {5121:"B", 5123:"H", 5125:"I", 5126:"f"}[a["componentType"]])
        step = v.get("byteStride", fmt.size)
        offset = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        require(offset+(a["count"]-1)*step+fmt.size <= v.get("byteOffset",0)+v["byteLength"] <= len(data), "超出缓冲区")
        return [fmt.unpack_from(data, offset+i*step) for i in range(a["count"])]

    return g, accessor


def check_candy():
    g, at = read_model(PLAY/"voyage/characters/tanghulu_winter.glb")
    require(len(g["skins"]) == 1, "皮肤数量变化")
    names = [g["nodes"][i]["name"] for i in g["skins"][0]["joints"]]
    for piece in (s for m in g["meshes"] for s in m["primitives"]):
        mat = g["materials"][piece["material"]]
        if mat["name"] not in ("05_HardCandy", "07_Spark"):
            continue
        attrs = piece["attributes"]
        require(piece.get("mode",4)==4 and "JOINTS_1" not in attrs, "蒙皮或图元格式变化")
        pos = at(attrs["POSITION"])
        js, ws = at(attrs["JOINTS_0"]), at(attrs["WEIGHTS_0"])
        tags = [names[j[w.index(max(w))]] for j,w in zip(js,ws,strict=True)]
        ids = {i for i,t in enumerate(tags) if t=="spear"}
        tri = [i for i, in at(piece["indices"])]
        faces = [tuple(tri[k:k+3]) for k in range(0,len(tri),3)]
        count = Counter(sum(i in ids for i in f) for f in faces)
        print(mat["name"], "道具主权重顶点", len(ids), "/", len(pos), "三点均属道具的三角面", count[3],
              "混合面",count[1]+count[2],"发光因子",mat.get("emissiveFactor", [0,0,0]))
        graph = defaultdict(set)
        for f in faces:
            if all(i in ids for i in f):
                for i in f:
                    graph[i].update(f)
        unseen, blocks = set(graph), []
        while unseen:
            group = set()
            todo = [unseen.pop()]
            while todo:
                i = todo.pop()
                group.add(i)
                extra = graph[i] & unseen
                unseen -= extra
                todo.extend(extra)
            axes = list(zip(*(pos[i] for i in group)))
            blocks.append((round(sum(axes[1])/len(group),4),len(group),[round(max(a)-min(a),4) for a in axes]))
        print("按原索引连通分块，依次为平均 y、顶点数和包围盒尺寸。尚未焊接 UV 接缝", sorted(blocks,reverse=True)[:16])


if __name__ == "__main__":
    verify()
    check_lights()
    check_candy()
