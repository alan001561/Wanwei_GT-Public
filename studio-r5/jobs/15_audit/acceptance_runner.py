#!/usr/bin/env python3
"""从 ready.json 开始做只读恢复、入口契约与可选 Godot 冒烟验收。"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any

from delivery_io import check_file, checked_path, read_json, read_ready, separate_output

MODULE_DIR = Path(__file__).resolve().parent
ENTRY_SCENE = Path("districts/glass_tide/island.tscn")
REQUIRED_METHODS = (
    "set_focus",
    "set_night",
    "set_low_detail",
    "floor_height",
    "blocked",
    "anchors",
)
REQUIRED_MARKERS = ("Dock", "Spawn", "Summit")
# Executable paths and success markers belong to the verifier, never ready.tests.
VOYAGE_PROBES = {
    "check": "VOYAGE PASS failures=0",
    "recovery_test": "RECOVERY PASS",
    "journey": "JOURNEY PASS failures=0",
    "sea_trial": "SEA TRIAL PASS",
    "sound_check": "SOUND PASS failures=0",
}
DIAGNOSTIC = re.compile(
    r"\b(?:ERROR|WARNING)\s*:|\bSCRIPT ERROR\b|Failed to load|Shader compilation failed"
    r"|\bFAIL(?:ED)?\b|\bfailures\s*=\s*(?!0\b)\d+", re.I
)


def checked_manifest(version_root: Path) -> tuple[dict, dict]:
    """只把完成路径、结构、大小和内容校验的同一份清单交给后续步骤。"""
    result: dict[str, Any] = {
        "name": "ready_manifest",
        "status": "pass",
        "path": "ready.json",
        "errors": [],
        "files": 0,
    }
    try:
        data = read_ready(version_root)
    except (OSError, ValueError, RecursionError) as exc:
        result["status"] = "fail"
        result["errors"].append(str(exc))
        return result, {}
    result.update(files=len(data["files"]), version=data["version"], owner=data["owner"], pending=data["pending"])
    return result, data


def validate_ready_manifest(version_root: Path) -> dict[str, Any]:
    return checked_manifest(version_root)[0]


def _copy_verified(source: Path, destination: Path, data: dict) -> None:
    separate_output(source, destination)
    if destination.exists():
        raise FileExistsError(f"恢复目标已存在，为防止覆盖而停止: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as scratch:
        stage = Path(scratch) / "verified"
        for entry in data["files"]:
            rel = entry["path"]
            src = checked_path(source, rel)
            target = checked_path(stage, rel)
            target.parent.mkdir(parents=True, exist_ok=True)
            with src.open("rb") as reader, target.open("xb") as writer:
                shutil.copyfileobj(reader, writer)
            check_file(target, entry, rel)
            target.chmod(target.stat().st_mode & ~0o222)
        stage.rename(destination)


def copy_read_only(source: Path, destination: Path) -> None:
    result, data = checked_manifest(source)
    if not data:
        raise ValueError(result["errors"][0])
    _copy_verified(source, destination, data)


def _attrs(header: str) -> dict[str, str]:
    return dict(re.findall(r'(\w+)="([^"]*)"', header))


def _root_script(root: Path, scene: str) -> str:
    node = re.search(r"(?ms)^\[node\s+[^]]+\](.*?)(?=^\[|\Z)", scene)
    if not node:
        return ""
    ref = re.search(r'(?m)^script\s*=\s*ExtResource\(\s*"([^"]+)"\s*\)', node[1])
    if not ref:
        return ""
    for header in re.findall(r"(?m)^\[ext_resource\s+([^]]+)\]", scene):
        attrs = _attrs(header)
        path = attrs.get("path", "")
        if attrs.get("id") != ref[1] or not path.startswith("res://") or not path.endswith(".gd"):
            continue
        try:
            return checked_path(root, path[6:]).read_text(encoding="utf-8-sig")
        except (OSError, ValueError):
            return ""
    return ""


def _matches_method(text: str, method: str) -> bool:
    match = re.search(rf"(?m)^func\s+{method}\s*\(([^)]*)\)\s*(?:->\s*([\w\[\]]+))?\s*:", text)
    if not match:
        return False
    args = match[1].strip()
    expected_return = {"floor_height": "float", "blocked": "bool", "anchors": "Array"}.get(method, "void")
    if match[2] and match[2].split("[")[0] != expected_return:
        return False
    if method == "anchors":
        return not args
    expected = {"set_night": "float", "set_low_detail": "bool"}.get(method, "Vector3")
    return bool(re.fullmatch(rf"\w+\s*(?::\s*{expected})?", args))


def inspect_contract(root: Path) -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    scene_path = root / ENTRY_SCENE
    if not scene_path.is_file():
        results.append({
            "name": "entry_scene",
            "status": "fail",
            "message": f"缺少 {ENTRY_SCENE.as_posix()}",
            "expected": "res://districts/glass_tide/island.tscn",
        })
        return results
    scene_text = scene_path.read_text(encoding="utf-8-sig", errors="replace")
    results.append({"name": "entry_scene", "status": "pass", "path": ENTRY_SCENE.as_posix()})

    nodes = [_attrs(header) for header in re.findall(r"(?m)^\[node\s+([^]]+)\]", scene_text)]
    for marker in REQUIRED_MARKERS:
        direct = [n for n in nodes if n.get("name") == marker and n.get("parent") == "."]
        matched = len(direct) == 1 and direct[0].get("type") == "Marker3D"
        results.append({
            "name": f"marker_{marker}",
            "status": "pass" if matched else "fail",
            "message": "直接 Marker3D 节点" if matched else "未找到直接 Marker3D 节点",
        })

    gd_text = _root_script(root, scene_text)
    for method in REQUIRED_METHODS:
        matched = _matches_method(gd_text, method)
        results.append({
            "name": f"method_{method}",
            "status": "pass" if matched else "fail",
            "message": "根脚本方法签名匹配" if matched else "未在入口根脚本中确认方法签名",
        })
    return results


def _anchor_check(root: Path, paths: list[str], export: dict[str, str] | None = None) -> dict:
    """同一版本的挂点全局唯一，独立于每条接缝的路、水道标识。"""
    seen = {}
    errors = []
    for rel in paths:
        try:
            data = read_json(checked_path(root, rel))
            anchors = data.get("anchors") if isinstance(data, dict) else data
            if not isinstance(anchors, list):
                raise ValueError("挂点表必须是数组")
            for i, anchor in enumerate(anchors):
                where = f"{rel}#{i}"
                if not isinstance(anchor, dict) or not all(
                    isinstance(anchor.get(key), str) and anchor[key].strip() for key in ("id", "kind")
                ):
                    errors.append({"code": "invalid_anchor", "path": where})
                    continue
                name = anchor["id"].strip()
                if name in seen:
                    errors.append({"code": "duplicate_id", "id": name, "first": seen[name], "second": where})
                seen.setdefault(name, where)
                pos = anchor.get("position")
                if isinstance(pos, dict):
                    pos = [pos.get(key) for key in "xyz"]
                if (not isinstance(pos, list) or len(pos) != 3
                        or not all(type(v) in (int, float) and math.isfinite(v) for v in pos)
                        or not all(-16384 <= pos[axis] < 16384 for axis in (0, 2))):
                    errors.append({"code": "invalid_anchor_position", "path": where, "id": name})
        except (ValueError, OSError, RecursionError, OverflowError) as exc:
            errors.append({"code": "invalid_anchors", "path": rel, "message": str(exc)})
    if not errors and export is not None:
        export.update(seen)
    return {"name": "anchor_ids", "status": "fail" if errors else "pass", "unique_ids": len(seen), "errors": errors}


def _is_voyage(data: dict) -> bool:
    # Removing a mask, changing the reported owner or using --module must not
    # turn a shipped voyage into a collection of individually valid tiles.
    paths = {entry["path"].removeprefix("project/") for entry in data["files"]}
    return data["owner"].split("_")[0] == "01" or (
        ("project.godot" in paths or "tiles_index.json" in paths)
        and ("hydrography" in data or "sea_lattice.i32" in paths or "voyage/harbor.tscn" in paths)
    )


def _project_ready(data: dict, project: Path, recovered: Path) -> dict:
    """Translate a wrapped project/ delivery to the exact res:// keys used at runtime."""
    if project == recovered:
        return data
    return dict(data, files=[dict(f, path=f["path"][8:]) for f in data["files"]
                             if f["path"].startswith("project/")])


def _inspect_data(root: Path, data: dict, require_entry: bool, shared_borders=None, shared_anchors=None) -> list[dict]:
    from audit_tool import SPEC, find_default_index, normalize_owner, validate_index

    checks = []
    paths = [entry["path"] for entry in data["files"]]
    anchors = [p for p in paths if Path(p).name in {"anchors.json", "anchor_index.json"}]
    if anchors:
        checks.append(_anchor_check(root, anchors, shared_anchors))
    owner = normalize_owner(data["owner"])
    voyage = _is_voyage(data)
    require_entry = require_entry or voyage
    surface_owner = owner in {r["id"] for r in SPEC["owners"]}
    index = find_default_index(root)
    if not index.is_file() and not require_entry:
        candidates = [p for p in paths if p.endswith(("/tile_index.json", "/tiles_index.json", "/tiles/index.json"))]
        if len(candidates) == 1:
            index = checked_path(root, candidates[0])
        elif candidates:
            return checks + [{"name": "terrain", "status": "fail", "message": "存在多个局部索引，无法确定验收范围"}]
    if index.is_file() or require_entry or surface_owner or any(
        Path(rel).name in {"height_mm.i32", "edges.json"} for rel in paths
    ):
        export = shared_borders if surface_owner and not require_entry else None
        audit = validate_index(root, index, scope="full" if require_entry else "partial", shared_borders=export)
        if surface_owner and not require_entry:
            if set(audit.stats.get("owner_counts", {})) - {owner}:
                audit.add_error("handoff_owner_mismatch", "地表交件包含其他组的地块", owner=owner)
        if (surface_owner or require_entry) and not audit.stats.get("ground_tiles"):
            audit.add_error("missing_ground", "交件没有可验证的实测地形", owner=owner)
        checks.append({"name": "terrain", "status": "pass" if audit.passed else "fail", "result": audit.as_dict()})
        if voyage and audit.passed:
            try:
                from waterways import ROUTE_PATH, check
                if owner != "01":
                    raise ValueError("完整航行工程必须由 01 总装交付")
                project = root / "project" if (root / "project" / ENTRY_SCENE).is_file() else root
                prefix = "project/" if project != root else ""
                required = {"project.godot", "voyage/harbor.tscn", ROUTE_PATH, "tiles_index.json", "sea_lattice.i32"}
                required.update(f"voyage/{name}.gd" for name in VOYAGE_PROBES)
                missing = {prefix + path for path in required} - set(paths)
                if missing:
                    raise ValueError(f"清单缺少航行文件: {sorted(missing)}")
                if index != project / "tiles_index.json":
                    raise ValueError("地形验收与航行工程使用的索引不同")
                result = check(project, ready=_project_ready(data, project, root))
                checks.append({"name": "waterways", "status": "pass", "result": result})
            except (ImportError, OSError, ValueError, KeyError, TypeError, IndexError, OverflowError, RecursionError) as exc:
                checks.append({"name": "waterways", "status": "fail", "message": str(exc)})
    return checks


def find_godot(explicit: str | None) -> str | None:
    if explicit:
        return explicit
    for candidate in ("godot", "godot4", "Godot_v4.7.2-stable_win64_console.exe", "Godot_v4.8-stable_win64_console.exe"):
        found = shutil.which(candidate)
        if found:
            return found
    local = MODULE_DIR.parents[2] / ".tools" / "godot-4.8" / "Godot_v4.8-stable_win64_console.exe"
    return str(local) if local.is_file() else None


def _godot_step(executable, project, logs, env, name, args, timeout, marker=None):
    command = [executable, "--headless", "--path", str(project), *args]
    result = {
        "name": name, "status": "fail", "timeout_s": timeout, "returncode": None,
        "command": ["<godot>", "--headless", "--path", "<writable_import_copy>", *args],
        "log": f"{logs.name}/{name}.log",
    }
    start = time.monotonic()
    try:
        proc = subprocess.run(command, capture_output=True, text=True, encoding="utf-8",
                              errors="replace", timeout=timeout, env=env, check=False)
        stdout, stderr = proc.stdout, proc.stderr
        result["returncode"] = proc.returncode
    except subprocess.TimeoutExpired as exc:
        result.update(timed_out=True, message=f"{name} 超时 ({timeout}s)")
        # TimeoutExpired can carry bytes even when text=True.
        stdout, stderr = (s.decode("utf-8", "replace") if isinstance(s, bytes) else s or ""
                          for s in (exc.stdout, exc.stderr))
    except (OSError, subprocess.SubprocessError) as exc:
        result["message"] = str(exc)
        stdout, stderr = "", str(exc)
    result["elapsed_s"] = round(time.monotonic() - start, 3)
    log = stdout + "\n" + stderr
    (logs / f"{name}.log").write_text(log, encoding="utf-8")
    errors = [line for line in log.splitlines() if DIAGNOSTIC.search(line)]
    result.update(engine_errors=errors[:12], stdout_tail=stdout[-2000:], stderr_tail=stderr[-2000:])
    if marker:
        passed = re.search(r"^" + re.escape(marker) + r"(?=[ \t\r]|$).*", stdout, re.M)
        result.update(expected=marker, pass_line=passed[0].strip() if passed else None)
        if not passed:
            result.setdefault("message", f"未输出 {marker}")
    if result["returncode"] == 0 and not errors and (not marker or result["pass_line"]):
        result["status"] = "pass"
    return result


def godot_smoke(root: Path, output_root: Path, explicit_godot: str | None, *, ready=None) -> dict[str, Any]:
    executable = find_godot(explicit_godot)
    if not executable:
        return {"name": "godot_headless_smoke", "status": "pending", "message": "未找到 Godot 可执行程序"}
    result = {"name": "godot_headless_smoke", "status": "fail"}
    try:
        output_root = output_root.resolve()
        output_root.mkdir(parents=True, exist_ok=True)
        logs = Path(tempfile.mkdtemp(dir=output_root, prefix="godot-"))
        user_path = logs / "isolated_user"
        user_path.mkdir()
        env = os.environ.copy()
        for key in ("GODOT_USER_PATH", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            env[key] = str(user_path)
        with tempfile.TemporaryDirectory(dir=output_root) as temp:
            project = Path(temp) / "import"
            shutil.copytree(root, project, copy_function=shutil.copyfile,
                            ignore=shutil.ignore_patterns(".godot"))
            if ready is not None:
                # soundings.gd reads res://ready.json. Never reopen the mutable source.
                with (project / "ready.json").open("x", encoding="utf-8") as handle:
                    json.dump(ready, handle, ensure_ascii=False, allow_nan=False)
            result = _godot_step(executable, project, logs, env, "godot_headless_smoke", ["--import"], 300)
            if ready is not None and result["status"] == "pass":
                probes = result["probes"] = []
                for name, marker in VOYAGE_PROBES.items():
                    timing = ["--max-fps", "120"] if name == "sound_check" else ["--fixed-fps", "60"]
                    args = [*timing, "--quit-after", "40000", "--script", f"res://voyage/{name}.gd"]
                    probes.append(_godot_step(executable, project, logs, env, name, args, 1200, marker))
                if any(probe["status"] != "pass" for probe in probes):
                    result["status"] = "fail"
    except (OSError, ValueError) as exc:
        result.update(status="fail", message=str(exc))
    return result


def run_acceptance(
    source: Path,
    output: Path,
    godot: str | None = None,
    require_entry: bool = True,
    *,
    shared_borders: dict | None = None,
    shared_anchors: dict[str, str] | None = None,
) -> dict[str, Any]:
    manifest, data = checked_manifest(source)
    voyage = bool(data) and _is_voyage(data)
    require_entry = require_entry or voyage
    report: dict[str, Any] = {
        "tool": "15_audit.acceptance_runner",
        "tool_version": "1.0.0",
        "source": "<source_root>",
        "output": "<audit_output>",
        "status": "pending",
        "entry_required": require_entry,
        "checks": [manifest],
        "missing": [],
        "notes": [
            "本报告只记录本机实际检查结果；没有 ready.json 或入口场景时不会虚报验收完成。",
            "恢复目录与用户目录分离，未使用旧导入缓存。",
        ],
    }
    if manifest["status"] != "pass":
        report["missing"].append("带哈希且可恢复的 ready.json 交件")
        report["status"] = "fail"
    else:
        version = data["version"]
        try:
            recovered = checked_path(output, f"recovered/{version}")
            _copy_verified(source, recovered, data)
            report["recovered_root"] = f"recovered/{version}"
            report["checks"].append({"name": "independent_read_only_copy", "status": "pass", "path": f"recovered/{version}"})
        except (OSError, ValueError) as exc:
            report["checks"].append({"name": "independent_read_only_copy", "status": "fail", "message": str(exc)})
        else:
            report["checks"].extend(_inspect_data(recovered, data, require_entry, shared_borders, shared_anchors))
            if data["pending"]:
                report["checks"].append({"name": "declared_pending", "status": "pending"})
            if require_entry:
                project = recovered / "project" if (recovered / "project" / ENTRY_SCENE).is_file() else recovered
                report["checks"].extend(inspect_contract(project))
                if godot and all(item["status"] != "fail" for item in report["checks"]):
                    ready = _project_ready(data, project, recovered) if voyage else None
                    report["checks"].append(godot_smoke(project, output, godot, ready=ready))
                else:
                    report["checks"].append({
                        "name": "godot_headless_smoke",
                        "status": "pending",
                        "message": "前置检查未通过或未指定 --godot，未启动引擎",
                    })
            else:
                report["checks"].append({
                    "name": "module_entry_contract",
                    "status": "skipped",
                    "message": "该交件不是 01 总装版本，入口场景由总装交件单独验收",
                })

    statuses = [item.get("status") for item in report["checks"]]
    report["status"] = "fail" if "fail" in statuses else "incomplete" if "pending" in statuses else "pass"
    report["summary"] = {
        "pass": statuses.count("pass"),
        "fail": statuses.count("fail"),
        "pending": statuses.count("pending"),
        "skipped": statuses.count("skipped"),
        "total": len(statuses),
    }
    return report


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="GT-1.1 独立恢复与验收运行器")
    parser.add_argument("--source", required=True, help="ready.json 所在的版本根目录")
    parser.add_argument("--output", required=True, help="新的验收输出目录")
    parser.add_argument("--godot", help="可选 Godot 可执行程序路径")
    parser.add_argument("--module", "--skip-entry", action="store_true", help="局部交件，不要求总装入口")
    parser.add_argument("--json-out", help="报告输出路径")
    args = parser.parse_args(argv)
    report = run_acceptance(Path(args.source), Path(args.output), args.godot, require_entry=not args.module)
    rendered = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json_out:
        target = Path(args.json_out)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if report["status"] == "pass" else 1


if __name__ == "__main__":
    raise SystemExit(main())
