"""本组离线复验：分卷、独立还原、清洁进程回归和无窗口探针。"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import zlib
from importlib.metadata import version
from pathlib import Path

from delivery_io import check_file, checked_path, file_table, reject_link, safe_component, sha256_file, source_files
from package_release import make_package


BASE = Path(__file__).resolve().parent
if BASE.name == "runtime" and (BASE.parent / "tests").is_dir():
    BASE = BASE.parent


def execute(cwd, args, output, name):
    env = os.environ.copy()
    env.pop("GT15_PRODUCER_TESTS", None)
    env.pop("GT15_CHART_READY", None)
    for key in ("TEMP", "TMP", "TMPDIR"):
        env[key] = str(cwd)
    proc = subprocess.run([sys.executable, "-E", "-B", "-s", "-X", "utf8", *args],
                          cwd=cwd, env=env, capture_output=True, timeout=150,
                          creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    for stream in ("stdout", "stderr"):
        with (output / f"{name}.{stream}.txt").open("xb") as file:
            file.write(getattr(proc, stream))
    if proc.returncode:
        raise RuntimeError(f"{name} 失败，退出码 {proc.returncode}，查看记录目录")
    return proc.stdout.decode("utf-8")


def test_evidence(output):
    log = (output / "tests.stderr.txt").read_text(encoding="utf-8").splitlines()
    passed = [line for line in log if line.endswith(" ... ok")]
    skipped = [line for line in log if " ... skipped " in line]
    if not any(line.startswith("OK") for line in log) or not passed:
        raise RuntimeError("未读到有效的回归结果")
    required = ("AnalyticChartTests", "InterfaceTests", "ReceiptTests", "TerrainRegression",
                "ReadyChecks", "ArchiveChecks", "EngineTests")
    for case in required:
        if not any(f".{case}." in line for line in passed):
            raise RuntimeError(f"缺少必要测试组: {case}")
    if any("ChartTests)" not in line and "ModuleSkipped.test_survey_pipeline" not in line
           for line in skipped):
        raise RuntimeError("存在非预期的跳过项")
    rows = [json.loads(line) for line in (output / "tests.stdout.txt").read_text(encoding="utf-8").splitlines()
            if line.startswith("{")]
    delivery = next(row for row in rows if row.get("kind") == "isolated_transport_fixture")
    gates = next(row for row in rows if row.get("kind") == "gate_join_fixture")
    seam = next(row for row in rows if row.get("version") == "R5b")
    return {"python_passed": len(passed), "external_suites_not_run": skipped,
            "analytic_chart_tests": sum(".AnalyticChartTests." in line for line in passed),
            "transport_fixture_recovered": {key:len(delivery[key]["recovered"])
                                            for key in ("intact", "corrupt", "retry")},
            "rejected_fixture": delivery["corrupt"]["unrecoverable"],
            "fixture_volumes": sum(group["volumes"] for group in delivery["groups"]),
            "damaged_final_volume": delivery["damaged_final_volume"],
            "gate_join_fixture": {
                "regions": gates["regions"], "gates": len(gates["full"]["complete_gates"]),
                "segments": gates["full"]["matched_segments"],
                "after_loss": gates["missing_half"]["matched_segments"],
                "gaps": gates["missing_half"]["gaps"],
            },
            "joined_fixture_error": seam["errors"][0]}


def stage_sources(folder):
    # 只收本组代码、资料与复跑输入，不把历史报告、临时包或工作区其他交件带入。
    files = []
    for path in source_files(BASE):
        rel = path.relative_to(BASE)
        if rel.parts[0] in ("records", "reports") or path.name in {".gitignore", "ready.json", "R5_HANDOFF.md"}:
            continue
        files.append((path, rel))
    for path, rel in files:
        target = folder / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)


def verify_tree(target, entries):
    """不要用源件筛选器核对还原目录：缓存或未列入清单的文件同样需要报告。"""
    expected = file_table(entries)
    actual = set()
    for path in target.rglob("*"):
        reject_link(path)
        if path.is_dir():
            continue
        actual.add(path.relative_to(target).as_posix())
    if actual != expected.keys():
        raise ValueError(f"还原目录不符：多出 {sorted(actual - expected.keys())[:3]}，"
                         f"缺少 {sorted(expected.keys() - actual)[:3]}")
    for rel, entry in expected.items():
        check_file(checked_path(target, rel), entry, rel)
    return len(expected)


def verify(godot, tag):
    if not safe_component(tag):
        raise ValueError("记录批次名非法")
    output = checked_path(BASE, f"records/r5/{tag}")
    output.mkdir(parents=True, exist_ok=False)
    report = {"status": "fail", "kind": "tool_self_test", "python": sys.version.split()[0],
              "zlib": zlib.ZLIB_RUNTIME_VERSION, "formal_receipts": 0, "heavy_import": False}
    try:
        report["numpy"] = version("numpy")
        with tempfile.TemporaryDirectory(dir=BASE, prefix="gt15_acceptance_") as work:
            root = Path(work)
            src = root / "src"
            stage_sources(src)
            manifest = make_package(src, root, "R5", max_bytes=32 * 1024)
            package = Path(manifest.pop("package_root"))
            report["volumes"] = len(manifest["volumes"])
            report["members"] = len(manifest["files"])
            shutil.copyfile(package / "manifest.json", output / "volume_inventory.json")
            # 本次还原只可见独立包和随包自带的校验器。
            src.rename(root / "source_offline")
            target = root / "clean"
            result = execute(root, [str(package / "restore_check.py"), "--package", package.name,
                                    "--restore-to", target.name], output, "restore")
            if not json.loads(result)["restored"]:
                raise RuntimeError("独立还原没有提交结果")
            report["before_tests"] = verify_tree(target, manifest["files"])
            execute(target, ["-m", "unittest", "discover", "-s", "tests", "-v"], output, "tests")
            report.update(test_evidence(output))
            result = execute(target, ["tests/run_probe.py", "--godot", str(godot)], output, "godot")
            report["probe"] = json.loads(result)["marker"]
            report["after_tests"] = verify_tree(target, manifest["files"])
            report["post_run_hashes"] = "pass"
            report["status"] = "pass"
    finally:
        report["evidence"] = {p.name: sha256_file(p) for p in sorted(output.iterdir()) if p.is_file()}
        with (output / "result.json").open("x", encoding="utf-8") as f:
            json.dump(report, f, indent=2, ensure_ascii=False)
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--tag", required=True, help="新批次名；在本组 records/r5 下创建")
    args = parser.parse_args()
    print(json.dumps(verify(args.godot.resolve(strict=True), args.tag), indent=2, ensure_ascii=False))
