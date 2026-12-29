"""在不可复用的新副本中运行显卡基准，复算原始帧并生成本地中文报告。"""

import argparse
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import time
import uuid
from datetime import datetime, timezone

try:
    import psutil  # 可选，只用于采集实际 Godot 子进程的工作集。
except ImportError:
    psutil = None

TOOL = Path(__file__).resolve()
ROOT = TOOL.parents[1]
RUNS = Path(os.environ.get("WANWEI_EVIDENCE",ROOT/"build")).resolve() / "benchmark"
GODOT = ROOT.parents[1] / ".tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
NAMES = {"startup": "进场", "zones": "九区切换", "save_load": "存读档", "cruise": "平稳巡航"}
MIB = 1024**2


def check(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def write_json(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def snapshot(source, run):
    check((source / "project.godot").is_file() and (source / ".godot/imported").is_dir(),
          "请指定已经导入的 play 目录")
    check(not run.is_relative_to(source), "不能把运行目录复制到自身")
    play = run / "play"
    shutil.copytree(source, play)
    files = {p.relative_to(play).as_posix(): sha(p) for p in sorted(play.rglob("*")) if p.is_file()}
    write_json(run / "files.json", files)
    ready = json.loads((play / "ready.json").read_text(encoding="utf-8"))["files"]
    mismatches = [f["path"] for f in ready if files.get(f["path"]) != f["sha256"]]
    check(not mismatches, f"当前项目与清单不一致：{mismatches[:4]}")
    for tool in [TOOL, TOOL.with_suffix(".gd")]:
        shutil.copy2(tool, run / tool.name)
    return {"source": str(source), "files": len(files), "manifest": len(ready),
            "mismatches": mismatches, "ready_sha256": files["ready.json"],
            "files_sha256": sha(run / "files.json"), "tool_sha256": sha(run / "benchmark.gd"),
            "runner_sha256": sha(run / "benchmark.py")}


def launch(run, godot, info):
    command = [str(godot), "--path", str(run / "play"), "--script", str(TOOL.with_suffix(".gd")),
               "--position", "-1800,-1400", "--resolution", "1280x720", "--log-file", str(run / "godot.log")]
    info.update(command=command, run_id=run.name, console_sha256=sha(godot))
    write_json(run / "launch.json", info)
    marker = run / "evidence/pid.txt"
    process = None
    with (run / "console.log").open("xb") as log, (run / "memory.csv").open("x", newline="") as output:
        writer = csv.writer(output)
        writer.writerow(["unix_us", "pid", "rss_bytes"])
        user=run/"isolated_user"
        user.mkdir()
        env = dict(os.environ, GT_BENCHMARK_RUN=run.name, GT_BENCHMARK_ROOT=str(run.parent))
        for key in ("GODOT_USER_PATH","APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
            env[key]=str(user)
        started = time.monotonic()
        info["launch_us"] = time.time_ns() // 1000
        child = subprocess.Popen(command, cwd=run, env=env, stdout=log, stderr=subprocess.STDOUT)
        try:
            while child.poll() is None:
                if time.monotonic() - started > 240:
                    raise TimeoutError("240 秒超时")
                if psutil and process is None and marker.is_file():
                    pid = marker.read_text(encoding="ascii").strip()
                    if pid.isdecimal():
                        process = psutil.Process(int(pid))
                        check(process.pid == child.pid or process.ppid() == child.pid, "非本次渲染进程")
                if process is not None:
                    try:
                        writer.writerow([time.time_ns() // 1000, process.pid, process.memory_info().rss])
                    except psutil.NoSuchProcess:
                        break
                time.sleep(0.025)
            info["exit_code"] = child.wait(timeout=10)
        finally:
            if child.poll() is None:
                if os.name == "nt":
                    subprocess.run(["taskkill", "/T", "/F", "/PID", str(child.pid)], check=False)
                else:
                    child.kill()
                child.wait(timeout=10)
            info["duration_s"] = time.monotonic() - started
            write_json(run / "launch.json", info)
    text = (run / "console.log").read_text(encoding="utf-8", errors="replace")
    print(text, flush=True)
    logs = text + "\n" + (run / "godot.log").read_text(encoding="utf-8", errors="replace")
    diagnostics = [s for s in logs.splitlines() if re.search(
        r"ERROR:|WARNING:|SCRIPT ERROR|Failed to load|Cannot open|missing resource|BENCHMARK FAIL", s, re.I)]
    check(info["exit_code"] == 0 and f"BENCHMARK PASS {run.name}" in text, "进程失败或无本轮通过标志")
    check(not diagnostics, "运行日志异常 " + str(diagnostics[:5]))


def percentiles(values):
    ordered = sorted(values)
    return {"median_us": statistics.median(ordered), **{
        f"p{p}_us": ordered[math.ceil(len(ordered) * p / 100) - 1] for p in (95, 99, 100)}}


def verify(run, info):
    evidence = run / "evidence"
    result = json.loads((evidence / "result.json").read_text(encoding="utf-8"))
    device = result["device"]
    check(result["run_id"] == run.name and sha(TOOL.with_suffix(".gd")) == info["tool_sha256"],
          "批次或采样脚本不一致")
    check(device["position"] == device["end_position"] == "(-1800, -1400)"
          and device["resolution"] == "(1280, 720)", "实际窗口位置或尺寸不符")
    saves = list((run / "isolated_user").rglob("journey_test_benchmark.cfg"))
    check(len(saves)==1 and saves[0].resolve().is_relative_to((run/"isolated_user").resolve())
          and sha(saves[0]) == result["save_sha256"], "存档证据不符")
    images = [evidence / f"{name}.png" for name in ("harbor", "view", "cruise")]
    check(len({sha(p) for p in images}) == 3, "画面未变化")
    for image in images:
        with image.open("rb") as f:
            check(f.read(24).endswith(bytes.fromhex("4948445200000500000002d0")), "PNG 尺寸不符")

    first = result["first"]
    first_us = round(first["unix_s"] * 1_000_000)
    result["launch_to_frame_us"] = first_us - info["launch_us"]
    check(first["scene_us"] <= result["launch_to_frame_us"] <= info["duration_s"] * 1e6, "首帧时钟异常")
    memory = []
    with (run / "memory.csv").open() as f:
        for sample in csv.DictReader(f):
            check(int(sample["pid"]) == result["pid"], "采样 PID 不符")
            ticks = int(sample["unix_us"]) - first_us + first["ticks_us"]
            memory.append((ticks, int(sample["rss_bytes"])))
    check(not psutil or memory, "未采集到实际渲染进程工作集")
    startup = [v for t, v in memory if first["ticks_us"] - first["scene_us"] <= t <= first["ticks_us"]]
    if startup:
        first["rss"] = {"start": startup[0], "end": startup[-1], "peak": max(startup), "n": len(startup)}
    frames = {key: [] for key in NAMES}
    with (evidence / "frames.csv").open() as f:
        for row in csv.DictReader(f):
            key = row.pop("phase")
            frame = {k: int(v) for k, v in row.items()}
            items = frames[key]
            last = items[-1] if items else None
            anchor = last["ticks_us"] if last else result["phases"][key]["start_us"]
            check(frame["ticks_us"] - anchor == frame["interval_us"] > 0 and
                  (not last or frame["draw"] == last["draw"] + 1), f"{key} 帧序或计时断裂")
            check(min(frame["draw_calls"], frame["primitives"], frame["static_bytes"]) > 0, "空帧或内存缺失")
            items.append(frame)
    check(len(frames["startup"]) == 240 and frames["startup"][0]["draw"] == first["draw"] + 1
          and len({f["simulation_us"] for f in frames["startup"]}) > 1, "进场帧缺失或固定模拟步长")
    for key, items in frames.items():
        stats = result["phases"][key]
        check(len(items) == stats["frames"] and items[-1]["ticks_us"] == stats["end_us"]
              and items[-1]["static_bytes"] == stats["end_bytes"], f"{key} 分段数据不符")
        timings = [r["interval_us"] for r in items]
        check(all(stats[k] == v for k, v in percentiles(timings).items()), f"{key} 逐帧复算不符")
        stats["worst"] = max(items, key=lambda row: row["interval_us"])
        stats["over_60hz"] = sum(t > 1e6 / 60 for t in timings)
        stats["over_30hz"] = sum(t > 1e6 / 30 for t in timings)
        for field in ("draw_calls", "primitives"):
            values = [f[field] for f in items]
            stats[field] = [min(values), max(values)]
        rss = [value for t, value in memory if stats["start_us"] <= t <= stats["end_us"]]
        if memory:
            check(len(rss) >= 2, f"{key} 工作集采样不足")
            stats["rss"] = {"start": rss[0], "end": rss[-1], "peak": max(rss), "n": len(rss)}

    for key, expected in [("zones", 27), ("save_load", 12)]:
        events = [e for e in result["events"] if e["phase"] == key]
        check([e["action"] for e in events] == list(range(1, expected + 1)), f"{key} 动作数不符")
        for event in events:
            rows = [r for r in frames[key] if r["action"] == event["action"]]
            check(event["end_draw"] == rows[-1]["draw"] and any(r["traveling"] for r in rows)
                  and sum(r["interval_us"] for r in rows) == event["elapsed_us"], "缺少完整转场")
            event["worst"] = max(rows, key=lambda r: r["interval_us"])
            if key == "zones":
                check(event["site"] == rows[-1]["site"] == event["action"] % 9, "九区访问顺序错误")
            else:
                check(event["moved_m"] >= 1, "存读之间未移动")
                event["save_frame_us"] = next(r["interval_us"] for r in rows if r["draw"] == event["save_draw"])
        if key == "save_load":
            check(len({e["pos"] for e in events}) == expected, "存档位置未变化")
    cruise = result["phases"]["cruise"]
    check(cruise["end_us"] - cruise["start_us"] >= 15_000_000 and
          result["cruise"]["distance_m"] >= 180 and result["cruise"]["min_speed"] >= 13, "巡航不足")
    return result


def report(run, info, result, previous):
    first, device, world = result["first"], result["device"], result["world"]
    phases = result["phases"]
    zones = [e for e in result["events"] if e["phase"] == "zones"]
    saves = [e for e in result["events"] if e["phase"] == "save_load"]
    cruise = result["cruise"]
    rss = first.get("rss")
    startup_memory = (f"加载至首帧区间内工作集首末采样为 {rss['start']/MIB:.2f} → {rss['end']/MIB:.2f} MiB"
                      f"（{(rss['end']-rss['start'])/MIB:+.2f} MiB）。" if rss else "")
    lines = [
        "# 万味山海 · 实时显卡基准", "",
        f"批次 `{run.name}`，UTC。Godot 退出码 {info['exit_code']}，日志无错误、警告。"
        f"逐帧复算、渲染和动作校验通过。项目清单 {info['manifest']} 项，差异 {len(info['mismatches'])} 项。",
        "", f"{device['godot']} · {device['os']} · {device['cpu']} · {device['gpu']} · "
        f"{device['driver']} / {device['renderer']}。窗口 {device['resolution']}，实际位置 {device['position']}，"
        f"VSync 枚举 {device['vsync']}，引擎帧率上限 {device['max_fps']}，3D MSAA 枚举 {device['msaa_3d']}。",
        f"主场景 `{result['scene']}`，{world['modules']} 模块、{world['anchors']} 挂点，"
        f"天气 `{world['weather']}`，轻量画质开关 `{world['low']}`。",
        "", "## 启动和分段", "",
        f"启动控制台进程前至首个主场景绘制完成约 **{result['launch_to_frame_us']/1000:.1f} ms**。"
        f"从调用 load 起算，加载资源 {first['load_us']/1000:.3f} ms，"
        f"至场景就绪 {first['ready_us']/1000:.3f} ms，至首个 3D 帧 {first['scene_us']/1000:.3f} ms"
        f"（{first['draw_calls']} 次绘制）。这三个时间均从同一起点累计。"
        f"引擎静态内存从 {first['before_bytes']/MIB:.2f} 增至 {first['static_bytes']/MIB:.2f} MiB"
        f"（{(first['static_bytes']-first['before_bytes'])/MIB:+.2f} MiB）。{startup_memory}",
        "", "帧时单位为毫秒。末两列按 60 Hz 和 30 Hz 帧预算统计超时帧数。", "",
        "|阶段|帧数|秒|中位数|P95|P99|最大|峰值帧号|>16⅔|>33⅓|",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for key, name in NAMES.items():
        s = phases[key]
        lines.append(f"|{name}|{s['frames']}|{(s['end_us']-s['start_us'])/1e6:.3f}|"
                     f"{s['median_us']/1000:.3f}|{s['p95_us']/1000:.3f}|{s['p99_us']/1000:.3f}|"
                     f"{s['p100_us']/1000:.3f}|{s['worst']['draw']}|{s['over_60hz']}|{s['over_30hz']}|")
    lines += ["", "内存均为 MiB。起止与峰值只覆盖各段采样窗口。", "",
              "|阶段|引擎起→止|变化|峰值|进程工作集起→止|变化|峰值|绘制调用/帧|图元/帧|",
              "|---|---:|---:|---:|---:|---:|---:|---:|---:|"]
    for key, name in NAMES.items():
        s = phases[key]
        rss = s.get("rss")
        resident = (f"{rss['start']/MIB:.2f}→{rss['end']/MIB:.2f}|{(rss['end']-rss['start'])/MIB:+.2f}|"
                    f"{rss['peak']/MIB:.2f}" if rss else "未采集|—|—")
        lines.append(f"|{name}|{s['start_bytes']/MIB:.2f}→{s['end_bytes']/MIB:.2f}|"
                     f"{(s['end_bytes']-s['start_bytes'])/MIB:+.2f}|{s['peak_bytes']/MIB:.2f}|{resident}|"
                     f"{s['draw_calls'][0]}–{s['draw_calls'][1]}|{s['primitives'][0]}–{s['primitives'][1]}|")
    lines += ["", "## 切区和存读档", "",
              "下表为各次完整转场内的最大帧时（ms），括号为绘制帧号。", "",
              "|数字键目标|第 1 轮|第 2 轮|第 3 轮|", "|---|---:|---:|---:|"]
    for i in range(9):
        peaks = [f"{e['worst']['interval_us']/1000:.3f}（{e['worst']['draw']}）" for e in zones[i::9]]
        lines.append(f"|{zones[i]['name']}|" + "|".join(peaks) + "|")
    lines += ["", "以下为 12 次事件的耗时（ms）。F6 分发含界面反馈，F9 含转场和收尾帧。", "",
              "|事件|中位数|P95|P99|最大|", "|---|---:|---:|---:|"]
    for field, name in [("save_key_us", "F6 同步分发"), ("save_frame_us", "F6 所在帧"), ("restore_us", "F9 至还原")]:
        stats = percentiles([e[field] for e in saves])
        lines.append(f"|{name}|" + "|".join(f"{v/1000:.3f}" for v in stats.values()) + "|")
    if previous:
        same = all(previous["device"][k] == device[k] for k in (
            "gpu", "cpu", "driver", "renderer", "resolution", "vsync", "msaa_3d", "max_fps", "godot"))
        lines += ["", f"## 对照批次 `{previous['run_id']}`", "",
                  "以下是本次减对照的差值，单位 ms。正值表示变慢。"
                  + ("硬件和渲染配置相符。" if same else "**配置不同，不宜直接比较。**"),
                  f"主场景加载至首帧 {(first['scene_us']-previous['first']['scene_us'])/1000:+.3f} ms。",
                  "", "|阶段|中位数|P95|P99|最大|", "|---|---:|---:|---:|---:|"]
        for key, name in NAMES.items():
            old = previous["phases"][key]
            delta = [(phases[key][k] - old[k]) / 1000 for k in ("median_us", "p95_us", "p99_us", "p100_us")]
            lines.append(f"|{name}|" + "|".join(f"{d:+.3f}" for d in delta) + "|")
    lines += [
        "", "## 采样范围与限制", "",
        "- 已导入副本，每批启动一个新进程、使用全新独立存档。没有重启机器或清除系统与驱动缓存。"
        "进程首帧用系统时钟跨进程估算，加载至首帧使用单调时钟。启动延迟每批仅 1 次，单独报告。",
        "- 首个主场景 frame_post_draw 为锚点，进场取其后连续 240 个帧间隔。"
        "帧时用相邻绘制完成信号的单调微秒差，包含 CPU、渲染提交和同步等待，不能分离 GPU 耗时或证明实际屏幕呈现。"
        "中位数取中间值（偶数取均值），P95/P99 采用向上取整秩，不剔除长帧。",
        "- 晴昼默认精细画质，三轮按 2 至 9 再按 1。每次等转场结束再画 4 帧，立即进入下次切换。"
        "观景转场不验证航线可通行性。",
        "- 观景模式按 W 移动约 0.1 秒后 F6，继续移动至少 1 米再 F9，核对位置、模式与九区标记。"
        "12 个不同位置，含移动、实际存读和完整转场。存档在主场景进树前改至本批 isolated_user 下的专用 user:// 槽。",
        f"- R 回港、步行、F 登船后按 W 起步 3.5 秒，随后连续采样至少 15 秒。"
        f"从 {cruise['from']} 至 {cruise['to']}，位移 {cruise['distance_m']:.2f} 米，最低帧末船速 {cruise['min_speed']:.2f} 米/秒。",
        "- 截图、CSV 写出、段间准备和起步不计入。引擎内存用 OS.get_static_memory_usage 逐帧读取，"
        "含工具分配。工作集由可选 psutil 每约 25 ms 读取实际渲染进程，以首帧时钟对齐，取区间内首末与最高样本。"
        "两者均不等同于显存，短时增长不能单独证明泄漏。",
        "", "## 复核材料", "",
        f"来源 `{info['source']}`。ready.json SHA-256 `{info['ready_sha256']}`。",
        "运行参数和退出码见 [launch.json](launch.json)，[文件哈希](files.json) 保留运行前快照。"
        "[原始帧](evidence/frames.csv) · [工作集](memory.csv) · [原始结果](evidence/result.json) · "
        "[复算及事件](summary.json) · [控制台](console.log) · [引擎日志](godot.log)",
        "", "[港口](evidence/harbor.png) · [观景](evidence/view.png) · [巡航](evidence/cruise.png)", "",
        "从 gt2 根目录运行以下命令，新建独立批次并与本报告比较。", "",
        "```powershell",
        "python -B -X utf8 tools/benchmark.py --project '" + info["source"].replace("'", "''")
        + f"' --compare build/benchmark/{run.name}", "```", "",
    ]
    (run / "REPORT.md").write_text("\n".join(lines), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=ROOT / "play", help="已导入工程，仅读取")
    parser.add_argument("--godot", type=Path, default=GODOT)
    parser.add_argument("--compare", type=Path, help="先前成功批次目录，比较各段帧时")
    args = parser.parse_args()
    previous = None
    if args.compare:
        previous = json.loads((args.compare / "summary.json").read_text(encoding="utf-8"))
    run = RUNS / (datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ-") + uuid.uuid4().hex[:10])
    run.mkdir(parents=True)
    print("本次独立证据目录", run, flush=True)
    info = snapshot(args.project.resolve(strict=True), run)
    launch(run, args.godot.resolve(strict=True), info)
    result = verify(run, info)
    result["input"] = info
    write_json(run / "summary.json", result)
    report(run, info, result, previous)
    print("复算通过", run / "REPORT.md")


if __name__ == "__main__":
    main()
