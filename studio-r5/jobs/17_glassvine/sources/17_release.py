"""17 组本地阶段交件。只读本组白名单，分卷重组后才写入版本目录。"""
import argparse
import hashlib
import io
import json
import os
import re
import subprocess
import uuid
import zipfile
from pathlib import Path, PurePosixPath

OWNER = "17_glassvine"
ROOT = Path(__file__).resolve().parent.parent
AREA = "project/districts/glass_deep/17_glassvine/"
ENTRY = "res://districts/glass_deep/17_glassvine/module.tscn"
PARTS = "proof/17_parts/"
SLICE = 2 * 1024 * 1024
MODES = ("smoke reject_capture reject_performance inputs demo_test guide lower loft detour "
         "resume_1 resume_2 resume_3 resume_4 qa views patterns lean verify").split()
BAD_LOG = re.compile(r"ERROR:|SCRIPT ERROR|WARNING:|leaked|parse error|Traceback \(", re.I)
PRIVATE = re.compile(r"(?i)(?:\b[a-z]:[\\/](?!/)|[\\/]users[\\/]|[.]codex[\\/])")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def records(files):
    return [{"path": p, "bytes": len(data), "sha256": digest(data)} for p, data in sorted(files.items())]


def as_json(obj):
    return (json.dumps(obj, indent=2, ensure_ascii=False, allow_nan=False) + "\n").encode("utf-8")


def check_path(path):
    """只接触本组真实目录。排除重解析点，即使它恰好仍在本组内。"""
    require(path.is_relative_to(ROOT) and path.resolve().is_relative_to(ROOT), "路径超出制作根")
    p = path
    while p != ROOT:
        if p.exists() or p.is_symlink():
            require(not p.is_symlink() and not getattr(p.lstat(), "st_file_attributes", 0) & 0x400,
                    "遇到链接或重解析点 " + p.name)
        p = p.parent
    return path


def safe_name(name):
    p = PurePosixPath(name)
    require(p.as_posix() == name and not p.is_absolute() and "\\" not in name and ":" not in name
            and ".." not in p.parts and name and name != ".", "非本组相对文件名")
    require(not any(part in {".godot", ".17_build", ".git", "__pycache__", "sandbox", "handoff"}
                    for part in p.parts), "缓存或测试目录混入 " + name)
    if "isolated_17" in p.parts:
        require(name == "project/isolated_17/.gdignore", "隔离档不得进入交件")


def save_new(folder, name, data):
    safe_name(name)
    p = check_path(folder / name)
    p.parent.mkdir(exist_ok=True, parents=True)
    with p.open("xb") as stream:
        stream.write(data)
    require(p.read_bytes() == data, "写入回读不一致 " + name)


def payload(version):
    paths = {"project/project.godot", "project/isolated_17/.gdignore", "tools/17_local.ps1",
             "R5_START.md", "R5_IMPROVEMENT_PROMPT.md", "R5_HANDOFF.md",
             "proof/17_shapes.json", "proof/17_pcm.json", "proof/17_approach_mesh.json"}
    folders = {
        "project/demo": {".gd", ".tscn"}, "project/tests": {".gd"},
        AREA: {".gd", ".json", ".tscn", ".gdshader"}, AREA+"assets": {".res"},
        AREA+"sound": {".res"}, "sources": {".py"}, "licenses": {".md", ".json"},
        "references": {".md"}, "proof/17_fixes": {".json", ".log"},
        "proof/17_versions": {".log", ".json"}, "proof/17_suite_"+version: {".json", ".log"}
    }
    for relative, allowed in folders.items():
        directory = check_path(ROOT / relative)
        require(directory.is_dir(), "缺目录 " + relative)
        for f in directory.iterdir():
            check_path(f)
            if not f.is_file() or f.suffix not in allowed:
                continue
            require(f.name.startswith("17_") or f.name in {"verify.gd", "module.tscn"}, "不明文件 " + f.name)
            paths.add(f.relative_to(ROOT).as_posix())
    items = {}
    for name in sorted(paths):
        safe_name(name)
        data = check_path(ROOT / name).read_bytes()
        if not name.endswith(".res"):
            text = data.decode("utf-8-sig")
            require(not PRIVATE.search(text), "发现本机绝对路径 " + name)
        items[name] = data
    return items


def audit(items, version):
    prefix = "proof/17_suite_" + version + "/"
    read = lambda name: json.loads(items[name])
    suite = read(prefix+"17_results.json")
    require(suite["mode"] == "suite" and suite["version"] == version, "复测版本不符")
    require([c["name"] for c in suite["commands"]] == MODES, "复测条目不完整")
    tests = []
    for job in suite["commands"]:
        name = job["name"]
        log = prefix + job["log"]
        output = items[log].decode("utf-8-sig")
        code = 2 if name.startswith("reject_") else 0
        require(job["passed"] and job["code"] == job["expected"] == code and "--headless" in job["arguments"]
                and job["marker"] in output and not BAD_LOG.search(output), "无窗口复测不符 " + name)
        t = {"name": name, "mode": "headless", "passed": True, "exit": code, "expected_exit": code, "log": log}
        if job["report"]:
            t["report"] = prefix + job["report"]
            result = read(t["report"])
            require(result["assertions"] > 0 and result["failures"] == [], "报告未通过 " + name)
            t["assertions"] = result["assertions"]
        tests.append(t)
    steps = [read(prefix+f"17_resume_{i}.json") for i in range(1,5)]
    require(len({s["pid"] for s in steps}) == 4 and all(a["end"] == b["begin"] for a,b in zip(steps,steps[1:])),
            "跨进程状态不一致")
    views = read(prefix+"17_views.json")
    require(views["mode"] == "projection_only" and views["frames_written"] == 0 and len(views["checks"]) == 48,
            "投影报告不符")
    require(read(prefix+"17_verify.json")["walk"]["primary"] >= 6000, "主路不足")
    require(read(prefix+"17_loop_report.json")["nodes"][-1]["servings"] == 2, "首圈成品未保留")
    inv = read(prefix+"17_sights_report.json")["inventory"]
    rights = read("licenses/17_rights.json")
    keys = []
    for group in rights["visual_sets"]:
        text = items["sources/"+group["source"]].decode("utf-8")
        require("def "+group["builder"]+"(" in text, "母件函数缺失 "+group["name"])
        keys.extend(group["keys"])
    require(len(keys) == len(set(keys)) == 46 and len(rights["audio_keys"]) == 13, "母件或声音清单有重号")
    sounds = {o["key"]:o for o in read("proof/17_pcm.json")}
    meshes = {o["key"]:o for o in read("proof/17_shapes.json")+read("proof/17_approach_mesh.json")}
    require(set(keys) == set(meshes) and set(rights["audio_keys"]) == set(sounds), "母件与授权登记不符")
    all_res = set()
    for key in keys:
        f = AREA+"assets/17_"+key+".res"
        row = inv["meshes"]["17_"+key]
        require(row["sha256"] == digest(items[f]) and row["instances"] > 0 and row["vertices"] == meshes[key]["verts"]
                and row["triangles"] == meshes[key]["faces"], "挂载网格不符 " + key)
        all_res.add(f)
    for key in sounds:
        f = AREA+"sound/17_"+key+".res"
        row = inv["audio"][key]
        require(row["sha256"] == digest(items[f]) and row["samples"] == sounds[key]["samples"]
                and row["loop"] == sounds[key]["loop"], "音频回读不符 " + key)
        all_res.add(f)
    require(all_res == {f for f in items if f.endswith(".res")}, "运行文件存在未登记的外部件")
    return tests


def to_zip(items):
    archive = io.BytesIO()
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for name, data in sorted(items.items()):
            z.writestr(name, data)
    return archive.getvalue()


def reassemble(pieces, index):
    blocks = []
    for row in index["parts"]:
        data = pieces[row["path"]]
        require(len(data) == row["bytes"] and digest(data) == row["sha256"], "分卷不符 " + row["path"])
        blocks.append(data)
    raw = b"".join(blocks)
    require(len(raw) == index["bytes"] and digest(raw) == index["sha256"], "重组摘要不符")
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        require(z.testzip() is None and len(z.namelist()) == len(set(z.namelist())) == index["file_count"], "压缩卷 CRC 或条目不符")
        result = {}
        for info in z.infolist():
            safe_name(info.filename)
            result[info.filename] = z.read(info)
    return result


def replay(items, exe):
    test = check_path(ROOT/"sandbox"/"tests"/("17_reassembled_"+uuid.uuid4().hex))
    test.mkdir(parents=True, exist_ok=False)
    for name, data in items.items():
        if name.startswith("project/"):
            save_new(test, name, data)
    env = os.environ.copy()
    for var, folder in [("APPDATA","home"),("LOCALAPPDATA","local"),("TEMP","temp"),("TMP","temp")]:
        path = test / folder
        path.mkdir(exist_ok=True)
        env[var] = str(path)
    outputs = {}
    checks = []
    for name, args, marker in [
        ("boot", ["--quit-after","15","--","--17-probe"], "17_GUEST_READY 主场景就绪，独立探针"),
        ("walk", ["--script","res://tests/17_wayfinder_test.gd"], "17_GUIDED_OK")]:
        cmd = ["--headless","--path","project","--max-fps","90"] + args
        proc = subprocess.run([exe]+cmd, cwd=test, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              timeout=150, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        log = proc.stdout.decode("utf-8-sig")
        entry = "17_replay_"+name+".log"
        save_new(test, entry, proc.stdout)
        require(proc.returncode == 0 and marker in log and not BAD_LOG.search(log) and not PRIVATE.search(log),
                "分卷还原项目的复跑未通过 " + name)
        outputs[PARTS+entry] = proc.stdout
        checks.append({"name":"reassembled_"+name,"mode":"headless","arguments":cmd,"passed":True,
                       "exit":proc.returncode,"marker":marker,"log":PARTS+entry})
    report = (test/"project/isolated_17/17_guided_0.json").read_bytes()
    r = json.loads(report)
    require(r["failures"] == [] and r["assertions"] > 0 and r["choice"] == 0, "还原后未走通")
    outputs[PARTS+"17_replay_walk.json"] = report
    checks[-1].update({"report":PARTS+"17_replay_walk.json","assertions":r["assertions"]})
    require(not any((test/"project/isolated_17").glob("17_guest_?.json")), "复测碰到普通档")
    print("分卷还原后独立启动和鲜饮首圈通过",r["assertions"],"项，实走",round(r["actual_planar_m"],3),"米")
    return outputs, checks


def check_release(target, version):
    meta = json.loads(check_path(target/"ready.json").read_bytes())
    require(meta["contract"] == "GT-D1.0" and meta["owner"] == OWNER and meta["version"] == version
            and meta["entry"] == ENTRY and meta["depends_on"] == [] and meta["pending"], "交件清单头不符")
    data = {}
    for row in meta["files"]:
        name = row["path"]
        safe_name(name)
        require(name != "ready.json" and name not in data, "清单自指或重复")
        content = check_path(target/name).read_bytes()
        require(digest(content) == row["sha256"] and len(content) == row["bytes"], "交件损坏 " + name)
        data[name] = content
    files = set()
    for base, dirs, names in os.walk(target):
        for name in dirs + names:
            check_path(Path(base)/name)
        files.update((Path(base)/name).relative_to(target).as_posix() for name in names)
    require(files == set(data) | {"ready.json"}, "清单以外存在文件")
    index = json.loads(data[PARTS+"17_index.json"])
    restored = reassemble(data,index)
    require(restored == {p:v for p,v in data.items() if not p.startswith(PARTS)}, "分卷内容不等于运行交件")
    tests = audit(restored, version)
    require(tests == meta["tests"][:len(tests)] and len(meta["tests"]) == len(tests)+2, "复测结果登记不符")
    for t in meta["tests"][len(tests):]:
        text = data[t["log"]].decode("utf-8-sig")
        require(t["exit"] == 0 and t["marker"] in text and not BAD_LOG.search(text), "还原复跑日志异常")
    print("17_READBACK_OK",version,"文件",len(data),"字节",sum(map(len,data.values())),
          "分卷",len(index["parts"]),"重组文件",len(restored),"压缩包 SHA-256",index["sha256"])


def package(target, version, exe):
    require(not target.exists(), "版本目录已经存在，保留旧交件")
    require(exe and Path(exe).is_file(), "需要本地 Godot 来复测分卷")
    items = payload(version)
    tests = audit(items,version)
    raw = to_zip(items)
    pieces = {PARTS+f"17_{version}.zip.{i//SLICE+1:03d}":raw[i:i+SLICE] for i in range(0,len(raw),SLICE)}
    index = {"name":f"17_{version}.zip","bytes":len(raw),"sha256":digest(raw),"file_count":len(items),
             "volume_bytes":SLICE,"parts":records(pieces),"scope":"首圈可独立重建的项目、源件、说明、许可与复测。分卷目录和 ready.json 另存。"}
    require(len(pieces)>1 and reassemble(pieces,index)==items, "分卷预检不符")
    # 仅在内存改一个字节，验证损坏能定位到具体卷。
    first = index["parts"][0]["path"]
    fault = dict(pieces)
    fault[first] = bytes([fault[first][0]^1])+fault[first][1:]
    try:
        reassemble(fault,index)
        raise ValueError("损坏分卷未被拒绝")
    except ValueError as err:
        require(first in str(err), "损坏定位不符")
        index["fault_in_memory"] = str(err)
    # 实际读盘验证放在隔离区，运行时不使用制作根的项目或缓存。
    staging = check_path(ROOT/"sandbox"/"tests"/("17_pieces_"+uuid.uuid4().hex))
    for name, data in pieces.items():
        save_new(staging,name,data)
    disk = {p:(staging/p).read_bytes() for p in pieces}
    restored = reassemble(disk,index)
    require(restored == items, "磁盘分卷逐文件回读不符")
    replay_files, extra_checks = replay(restored,exe)
    index["disk_readback"] = "逐卷摘要、重组摘要、ZIP CRC 和全部载荷字节均相符"
    require(payload(version) == items, "复跑期间源件有变化，停止交件")
    final = {**items, **disk, **replay_files, PARTS+"17_index.json":as_json(index)}
    meta = {
        "contract":"GT-D1.0","owner":OWNER,"version":version,"entry":ENTRY,"depends_on":[],
        "stage":"独立试玩首圈 · 无窗口阶段复验","main_scene":"res://demo/17_guest.tscn",
        "files":records(final),"tests":tests+extra_checks,
        "engine":items["proof/17_versions/17_version.log"].decode("utf-8-sig").strip(),
        "scope":"仅本组制作根，未向宿主写入，未发布。坐标为岛内米，未加主机偏移。",
        "parts":PARTS+"17_index.json","rights":"licenses/17_rights.json",
        "pending":[
            "主控排期后在真实兼容渲染器导入，检查明暗、逆光、贴藤和最差转角并采帧",
            "获准角色及骨骼接入，复验手、脚、衣摆、桌沿接触和完整动作",
            "真实手柄、手机多点触控、外放与循环听感，GPU 长测和整区性能",
            "首圈之外的连续景观与长路美术密度、全区同标准复验",
            "资料正文及开源工程具体提交版本的审读留证",
            "宿主总装、外部收件、正式游戏体验和发布均未执行"
        ]
    }
    target.mkdir(parents=True,exist_ok=False)
    for name, data in sorted(final.items()):
        save_new(target,name,data)
    save_new(target,"ready.json",as_json(meta))
    check_release(target,version)
    print("17_PACKAGE_OK","handoff/"+version+"/ready.json")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("version")
    parser.add_argument("--readback",action="store_true")
    parser.add_argument("--godot")
    args = parser.parse_args()
    require(re.fullmatch(r"R5\.17\.[1-9][0-9]{0,3}",args.version), "版本号错误")
    if args.readback and ROOT.name == args.version:
        target = ROOT
    else:
        require(ROOT.name == OWNER, "制作根错误")
        target = check_path(ROOT/"handoff"/args.version)
    if args.readback:
        check_release(target,args.version)
    else:
        package(target,args.version,args.godot)


if __name__ == "__main__":
    main()
