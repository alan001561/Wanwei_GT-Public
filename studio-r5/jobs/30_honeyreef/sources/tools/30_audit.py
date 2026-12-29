"""本轮只读核对。按原件合并拆件，以主场景日志中的实际挂载作交叉检查。"""
import hashlib
import json
import re
import struct
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "project"
ART = PROJECT / "districts/glass_deep/30_honeyreef/art"
PROOF = ROOT / "proof"
MANIFEST = PROOF / "30_本轮校验.json"
PACKS = ("flora", "craft", "shelter", "reef", "land")
PARTS = {
    "hive": ["comb0", "comb1", "comb2"],
    "warden": ["nose"],
    "hall": [f"roof{i}" for i in range(6)],
    "wheel": ["rotor"],
    "crown": ["glints"],
    "rock": [f"rock{i}" for i in range(4)],
    "wax": [f"wax{i}" for i in range(3)],
}
PARENT = {piece: root for root, names in PARTS.items() for piece in names}


def require(flag, reason):
    if not flag:
        raise ValueError(reason)


def source_id(pack, name):
    if pack == "land":
        return "land"
    return PARENT.get(name, name.removesuffix("_far"))


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def evidence():
    def lines(name):
        raw = (PROOF / name).read_text(encoding="utf-8-sig")
        require(not re.search(r"^(ERROR|SCRIPT ERROR|WARNING):", raw, re.M), name)
        return raw

    report = lines("30_本轮综合复测.log")
    require(re.search(r"30_验收结束  检查 \d+  历时 \d+ 毫秒  失败 0", report), "未完成综合复测")
    processes = []
    for phase, file in [("write", "30_正常时钟提箱.log"), ("read", "30_正常时钟重开.log")]:
        log = lines(file)
        match = re.search(r"真实分册重启  " + phase + r"  进程 (\d+)  测试册 (t[\d_]+)", log)
        require(match and re.search(r"本进程实走 [\d.]+ 米  检查 \d+  失败 0", log), file)
        processes.append(match.groups())
    require(processes[0][1] == processes[1][1] and processes[0][0] != processes[1][0], "跨进程分册不符")
    print("同一测试册跨进程", processes[0][1], processes[0][0], processes[1][0])
    live = lines("30_正常时钟按键搬巢.log")
    require(re.search(r"30_连贯操控结束  物理帧 \d+  毫秒 \d+  检查 \d+  失败 0", live), "按键实测未完成")

    def keys(label):
        rows = [line.removeprefix(label) for line in report.splitlines() if line.startswith(label)]
        require(len(rows) == 1, "缺唯一挂载记录 " + label)
        return set(rows[0].split(","))

    return keys("入口挂载曲面  "), keys("入口声音资源  ")


def saved_books():
    """独立解析无窗口测试的两份原始卷，完全不打开正式档或运行缓存。"""
    records = []
    for part in ("01", "02"):
        outer = read_json(PROOF / f"30_测试卷{part}.json")
        raw = outer["payload"]
        computed = hashlib.sha256(raw.encode("utf-8")).hexdigest()
        require(computed == outer["sha256"], "测试卷文本摘要不一致")
        record = json.loads(raw)
        require(record["format"] == 1 and record["district"]["owner"] == "30_honeyreef", "卷首错误")
        state = record["district"]["ecology"]
        families = state["colonies"]
        require(len(families) == 3 and len({g["uid"] for g in families}) == 3, "群号异常")
        require(all(4 <= g["stock"] <= g["stock"] + g["pending"] <= 18 for g in families), "巢容量异常")
        require(sum(g["stock"] for g in families) + state["gathered"] == 12 + state["made"], "封蜜账不平")
        require(state["honey"] + state["batch"] * 2 == state["gathered"], "收取账不平")
        require(state["shared"] + state["sweet"] == state["batch"] * 2, "分食账不平")
        print(f"测试卷 {part}  载荷摘要 {computed}  封蜜累计 {state['made']}  收取 {state['gathered']}")
        records.append(state)
    old, new = records
    a, b = old["colonies"][0], new["colonies"][0]
    require(a["uid"] == b["uid"] == old["carrying"] == "30_honeyreef/colony_00", "携带群号不符")
    require((a["site"], a["stock"], a["pending"], a["tick"]) == ("30_honeyreef/arch", 4, 3, 21), "提箱记录错误")
    require((b["site"], b["stock"], b["pending"], new["carrying"]) == ("30_honeyreef/lean", 4, 0, ""), "安放记录错误")
    require(new["migrations"] == 1 and new["made"] - old["made"] == new["gathered"] == 3, "迁移收支异常")
    require(old["bed"] == new["bed"] and new["sweet"] == new["honey"] == new["shared"] == 1, "花畦或餐桌状态错误")
    print("两卷复核  原群从檐下巢迁至修箱台  只收三份  两卷花畦相同  随身蜜、糖、桌上糖各一份")


def geometry(instances):
    require(sys.byteorder == "little", "本机索引字节序不符")
    originals = {}
    raw_hashes = set()
    for pack in PACKS:
        meta = read_json(ART / f"30_{pack}.json")
        packed = ART / f"30_{pack}.h30"
        groups = defaultdict(list)
        with packed.open("rb") as stream:
            require(stream.read(8) == b"HONEY30\x01", pack + " 卷首")
            for name, (offset, n, indices, caption) in meta.items():
                require(name not in originals and offset == stream.tell(), name + " 名称或偏移")
                require(n > 2 and indices > 0 and indices % 3 == 0 and caption, name + " 描述")
                size = n * 56 + indices * 4
                block = stream.read(size)
                require(len(block) == size, name + " 数据不全")
                require(max(memoryview(block)[n * 56:].cast("I")) < n, name + " 索引越界")
                raw_hashes.add(hashlib.sha256(block).digest())
                root = source_id(pack, name)
                originals[name] = (pack, root)
                groups[root].append(name)
            require(stream.read(1) == b"", pack + " 包尾异常")
        present = {groups_key for groups_key, parts in groups.items() if instances.intersection(parts)}
        print(f"{pack}  曲面件 {len(meta)}  按原件合并 {len(groups)}  入口挂载 {len(present)}")
        print("  合并后 " + " ".join(sorted(groups)))
    require(instances <= originals.keys(), "挂载件中有未知编号")
    families = set(originals.values())
    seen = {originals[name] for name in instances}
    print(f"曲面件 {len(originals)}  内容摘要去重 {len(raw_hashes)}  合并后原件 {len(families)}")
    print(f"入口挂载曲面件 {len(instances)}  按原件合并 {len(seen)}  含隐藏节点与低档件")
    print("未见于入口 " + (str(sorted(families - seen)) if families - seen else "无"))
    country = read_json(ART / "30_country.json")
    require(all(item[0] in originals for item in country["objects"]), "环境引用缺件")
    walk = ART / "30_walk.h30"
    with walk.open("rb") as stream:
        require(stream.read(8) == b"WALK30\x00\x01", "走面卷首错误")
        floors, walls = struct.unpack("<II", stream.read(8))
    require(walk.stat().st_size == 16 + 36 * (floors + walls), "走面包大小不符")
    print("环境摆放", len(country["objects"]), "走面三角形", floors, "墙面及桥底三角形", walls)


def audio(instances):
    meta = read_json(ART / "30_tones.json")
    require(instances == meta.keys(), "样本目录与引擎记录不符")
    unique = set()
    with (ART / "30_tones.h30").open("rb") as stream:
        require(stream.read(8) == b"SONG30\x00\x01", "声音卷首")
        for name, (offset, size, rate, loop) in meta.items():
            require(offset == stream.tell() and rate == 24000, name + " 音频目录异常")
            data = stream.read(2 * size)
            require(len(data) == size * 2 and size > 0, name + " 样本不全")
            code = hashlib.sha256(data).hexdigest()
            unique.add(code)
            description = ""
            if loop:
                first, last = struct.unpack_from("<h", data)[0], struct.unpack_from("<h", data, -2)[0]
                description = f"循环 {size / rate:g} 秒 首尾样本差 {abs(last - first)}"
            print(name, code, description)
        require(stream.read(1) == b"", "声音包尾异常")
    print(f"单声道声音 {len(meta)}  PCM 摘要去重 {len(unique)}  引擎读取 {len(instances)}")


def files():
    for item in ("R5_START.md", "R5_IMPROVEMENT.md", "R5_HANDOFF.md"):
        yield ROOT / item
    for folder in ("sources", "references", "licenses", "proof", "project"):
        for path in (ROOT / folder).rglob("*"):
            if path == MANIFEST or not path.is_file():
                continue
            if any(p.startswith(".") or p == "__pycache__" for p in path.relative_to(ROOT).parts):
                continue
            require(path.resolve().is_relative_to(ROOT), "拒绝工作目录以外的文件")
            yield path


def check_manifest():
    if not MANIFEST.exists():
        print("尚未封存阶段清单，仅核对素材和实测记录")
        return
    data = read_json(MANIFEST)
    require(data["owner"] == "30_honeyreef" and data["contract"] == "GT-D1.0", "清单归属不符")
    saved = {row["path"]: row for row in data["files"]}
    current = {p.relative_to(ROOT).as_posix(): p for p in files()}
    require(len(saved) == len(data["files"]) and saved.keys() == current.keys(), "清单与制作文件列表不符")
    for name, path in current.items():
        require(path.stat().st_size == saved[name]["bytes"] and digest(path) == saved[name]["sha256"], name + " 校验不符")
    print(f"本轮清单相对路径、字节、SHA-256 回读一致  {len(current)} 份")


if __name__ == "__main__":
    meshes, clips = evidence()
    saved_books()
    geometry(meshes)
    audio(clips)
    check_manifest()
