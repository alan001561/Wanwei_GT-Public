"""玉乳飞瀑本地静态核验。默认只读，--record 仅首次写入本组素材明细。"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import sys
import wave

ROOT = Path(__file__).resolve().parents[2]
PROOF = "proof/headless/"
ZONE = "project/districts/glass_deep/31_jadefalls/"
INVENTORY = "licenses/31_inventory.json"
ROUTE = "faff77d32dc89217a8aeda0852d66b1755dbba129abd13633b3d16be0d7624a8"
LOG = "bc812fd075090866a8d2e7cd885901c30210035b347273b4554e59f8c4709d40"
RESOURCE = "cd51fc0b1d95d5ac77809a9d1dc3decbbc4dc542a9403c7cd8f7bdda08184fde"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def local(rel):
    path = (ROOT / rel).resolve()
    require(path.is_relative_to(ROOT), "拒绝访问本组外文件")
    return path


def read(rel):
    return json.loads(local(rel).read_text(encoding="utf-8-sig"))


def sha(rel):
    with local(rel).open("rb") as stream:
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(262144), b""):
            digest.update(block)
        return digest.hexdigest()


def file_row(rel):
    return {"file": rel, "bytes": local(rel).stat().st_size, "sha256": sha(rel)}


def verify_route():
    require(sha(PROOF + "31_traverse.json") == ROUTE, "41 段原报告不符")
    require(sha(PROOF + "31_traverse.log") == LOG, "41 段原日志不符")
    require(sha(ZONE + "art/31_district.res") == RESOURCE, "编译资源已变")
    original = read(PROOF + "31_traverse.json")
    steps = [entry["leg"] for entry in original["completed"]]
    require(steps == list(range(41)) and original["steps"] == 117926, "路线分段或步数不符")
    require(original["issues"] == [] and original["recoveries"] == 0, "原长路存在异常")
    log = local(PROOF + "31_traverse.log").read_text(encoding="utf-8-sig")
    require([int(n) for n in re.findall(r"^31 实走 (\d+)", log, re.M)] == list(range(1, 42)),
            "路线日志编号不完整")
    return original


def verify_session():
    seal = read(PROOF + "31_safety.json")
    for group in ("sources", "outputs", "original_before_and_after"):
        for key, digest in seal[group].items():
            rel = PROOF + key if group == "outputs" else key
            if rel == "_local/31_godot.log" and not local(rel).exists():
                continue
            require(sha(rel) == digest, "已验文件有变化 " + rel)
    for step in ("smoke", "verify"):
        require(seal[step + "_exit"] == 0, "运行退出码异常 " + step)
        for suffix in (".log", ".console.txt"):
            log = local(PROOF + "31_" + step + suffix).read_text(encoding="utf-8-sig")
            require(not re.search(r"\b(ERROR|WARNING|FATAL|CRASH)\b|未通过\s*\|", log, re.I),
                    "检测到运行警告或错误 " + step)
            require("31 退出 | 播放器已停止 | 返回码 0" in log, "缺退出阶段记录 " + step)
    data = read(PROOF + "31_verify.json")
    require(data["run_id"] == seal["run_id"] and data["driver"] == "headless", "报告与运行编号不符")
    checks = data["tests"]
    require(len(checks) == data["count"] == seal["assertions"] and len(checks) >= 117,
            "安全检查数不符")
    require(data["failed"] == seal["failed"] == data["exit"] == 0 and all(t["pass"] is True for t in checks),
            "安全检查未通过")
    path = data["observations"]["short_trip"]
    require(path["ok"] and path["recoveries"] == 0 and len(path["operations"]) == 12,
            "短线没有连续完成")
    actions = data["observations"]["clearance"]
    require(len(actions) == 9 and all(not act["hits"] and act["sweeps"] > 450 for act in actions.values()),
            "动作碰撞检查不完整")
    return data


def verify_intermediate(masters):
    """只取几何和索引。跳过其余中间数据，不导入、转换或重建资源。"""
    path = local("_local/31_district.jdm")
    if not path.exists():
        return None
    with path.open("rb") as stream:
        def size():
            n, = struct.unpack("<I", stream.read(4))
            require(n <= 64 * 1024 * 1024, "制图流数据块长度异常")
            return n

        meta = json.loads(stream.read(size()))
        seen = set()
        for name, _ in meta["mesh_list"]:
            if name not in masters:
                for _ in range(5):
                    stream.seek(size(), 1)
                continue
            digest = hashlib.sha256(stream.read(size()))
            for _ in range(3):
                stream.seek(size(), 1)
            digest.update(stream.read(size()))
            require(digest.hexdigest() == masters[name]["sha256"], "制图流与编译网格不符 " + name)
            seen.add(name)
        require(seen == set(masters), "制图流缺母件")
    return len(seen)


def asset_records(assets):
    source = read(PROOF + "31_blender.json")
    sound_log = read(PROOF + "31_audio.json")
    build = read(PROOF + "31_construction.json")
    masters, clips = assets["masters"], assets["clips"]
    require(source["readback"] and source["external_libraries"] == 0, "原母件回读状态异常")
    require(len(source["models"]) == len(masters) == len({m["sha256"] for m in masters.values()}) == 36,
            "母件数或几何去重数异常")
    require({m["name"] for m in source["models"]} == set(masters), "母件名录不一致")
    for entry in source["models"]:
        name = entry["name"]
        require(all(masters[name][k] == entry[k] for k in ("vertices", "triangles")), "网格规模不符 " + name)
    require(assets["mesh_count"] == build["meshes"] and assets["instances"] == build["instances"],
            "装配清单与资源不符")
    require(set(clips) == set(sound_log) and len({s["pcm_sha256"] for s in clips.values()}) == 12,
            "独立采样数或音源名录异常")
    wavs = {}
    for key, clip in sorted(clips.items()):
        rel = "sources/audio/wav/31_" + key + ".wav"
        item = file_row(rel)
        require(item["sha256"] == sound_log[key]["sha256"], "原声文件摘要异常 " + key)
        with wave.open(str(local(rel)), "rb") as stream:
            require(stream.getframerate() == clip["rate"] == 24000 and stream.getsampwidth() == 2 and
                    stream.getnchannels() == clip["channels"] and stream.getnframes() == sound_log[key]["samples"],
                    "音频格式与源记录不符 " + key)
            samples = stream.readframes(stream.getnframes())
        require(hashlib.sha256(samples).hexdigest() == clip["pcm_sha256"], "运行音源与采样原件不符 " + key)
        wavs[key] = dict(item, **clip)
    shaders = [file_row(p.relative_to(ROOT).as_posix()) for p in sorted(local(ZONE + "shaders").glob("*.gdshader"))]
    require(len(shaders) == len({s["sha256"] for s in shaders}) == 5, "着色器数量异常")
    sources = [file_row(p.relative_to(ROOT).as_posix()) for folder in ("sources/art", "sources/audio")
               for p in sorted(local(folder).glob("31_*.py"))]
    return {
        "owner": "31_jadefalls",
        "scope": "本组既有原创素材回读。未纳入第三方原件、人物或字体文件。外部发行授权另行核定。",
        "master_source": file_row("sources/art/31_workshop.blend"),
        "runtime_archive": file_row(ZONE + "art/31_district.res"),
        "source_scripts": sources,
        "dedup": {"masters_by_vertex_and_index_bytes": len(masters), "clips_by_pcm": len(wavs),
                  "shaders_by_file": len(shaders), "third_party_original_files": 0},
        "assembly_not_additive": {"meshes_including_masters": build["meshes"], "instances": build["instances"]},
        "masters": masters, "audio": wavs, "shaders": shaders,
        "shader_include": file_row(ZONE + "shaders/31_grain.gdshaderinc"),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", action="store_true", help="首次留存来源明细，已有记录保持不变")
    args = parser.parse_args()
    require(ROOT.name == "31_jadefalls", "只允许本组根目录")
    original = verify_route()
    data = verify_session()
    assets = data["observations"]["assets"]
    count = verify_intermediate(assets["masters"])
    catalog = asset_records(assets)
    if args.record and not local(INVENTORY).exists():
        with local(INVENTORY).open("x", encoding="utf-8", newline="\n") as out:
            json.dump(catalog, out, ensure_ascii=False, indent=2, sort_keys=True)
            out.write("\n")
    require(read(INVENTORY) == catalog, "现有素材清单与源件不一致，需复核")
    motion = data["observations"]["clearance"].values()
    print(f"31 只读核对 | Python {sys.version.split()[0]} | 本次编号 {data['run_id']}")
    print(f"原路线 41 段 | {original['steps']} 步 | 分段单计 {original['unique_route_m']:.3f} 米 | 仅核对旧记录")
    print(f"安全复测 {data['count']} 项 | 胶囊采样 {sum(t['samples'] for t in motion)} | 扫掠 {sum(t['sweeps'] for t in motion)}")
    print("制图流与编译几何一致 " + str(count) if count is not None else "未携带可选制图流，仅复核已记录的编译几何")
    print("母件 36 | 采样原件 12 | 主着色器 5 | 素材明细回读一致")
    print("此核验不包含实绘、真机、人体接触、重建或总装。")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, struct.error, wave.Error) as exc:
        sys.exit("31 静态核验中止 · " + str(exc))
