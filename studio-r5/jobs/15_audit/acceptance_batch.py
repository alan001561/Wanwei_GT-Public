#!/usr/bin/env python3
"""批量对 Wanwei_GT/jobs 下每份 ready.json 做独立恢复和入口契约验收。"""

from __future__ import annotations

import argparse
import json
import tempfile
from pathlib import Path
from typing import Any

from acceptance_runner import run_acceptance
from audit_tool import AuditReport, SPEC
from delivery_io import SURFACE_GROUPS, handoffs, safe_component
from terrain_seams import gate_coverage, validate_seams


def _coverage(results: list[dict]) -> dict:
    """恢复只反映传输完整性；同组任一交件损坏，就不能计作该组全部恢复。"""
    received = {row["owner"].split("_", 1)[0] for row in results}
    failed = {row["owner"].split("_", 1)[0] for row in results if "recovered_root" not in row}
    return {
        "expected": list(SURFACE_GROUPS),
        "received": sorted(received),
        "recovered": sorted(received - failed),
        "missing": sorted(set(SURFACE_GROUPS) - received),
        "unrecoverable": sorted(failed),
    }


def run_batch(wanwei_root: Path, *, join_version: str | None = None) -> dict[str, Any]:
    if join_version is not None and not safe_component(join_version):
        raise ValueError("对拼版本号非法")
    wanwei_root = wanwei_root.resolve()
    ready_paths = handoffs(wanwei_root)
    results = []
    by_version: dict[str, list[dict]] = {}
    borders, contributors = {}, {}
    anchor_ids, anchor_sources, anchor_errors = {}, {}, []
    joined = AuditReport("<verified>", None)
    with tempfile.TemporaryDirectory(prefix="gt15_acceptance_", dir=Path(__file__).parent) as runtime_root:
        runtime = Path(runtime_root)
        for index, ready_path in enumerate(ready_paths):
            owner = ready_path.parents[2].name
            group = owner.split("_", 1)[0]
            version = ready_path.parent.name
            output = runtime / str(index)
            strips = {} if version == join_version else None
            # 01 内已汇集各模块，在本次跨组比对中再加入一遍会制造重复。
            anchors = {} if version == join_version and group != "01" else None
            result = run_acceptance(
                ready_path.parent,
                output,
                require_entry=group == "01",
                shared_borders=strips,
                shared_anchors=anchors,
            )
            if anchors and result["status"] != "fail":
                anchor_sources[owner] = len(anchors)
                for key, location in anchors.items():
                    where = f"{owner}/{location}"
                    if key in anchor_ids:
                        anchor_errors.append({"code": "duplicate_id", "id": key,
                                              "first": anchor_ids[key], "second": where})
                    anchor_ids.setdefault(key, where)
            if strips and result["status"] != "fail":
                if group in contributors:
                    joined.add_error("duplicate_group", "同组同版存在多份地表来源", owner=group)
                else:
                    contributors[group] = ready_path.relative_to(wanwei_root).as_posix()
                    borders.update(strips)
            result["handoff"] = ready_path.relative_to(wanwei_root).as_posix()
            result["owner"] = owner
            result["version"] = version
            results.append(result)
            by_version.setdefault(version, []).append(result)
    coverage = _coverage(results)
    batch = {
        "tool": "15_audit.acceptance_batch",
        "tool_version": "1.0.0",
        "root": "<Wanwei_GT>",
        "coverage": coverage,
        "coverage_by_version": {v: _coverage(rows) for v, rows in sorted(by_version.items())},
        "status": ("fail" if not results or any(item["status"] == "fail" for item in results)
                   else "pass" if len(coverage["recovered"]) == len(SURFACE_GROUPS)
                   and all(item["status"] == "pass" for item in results) else "incomplete"),
        "results": results,
        "summary": {
            "handoff_count": len(results),
            "pass": sum(item["status"] == "pass" for item in results),
            "fail": sum(item["status"] == "fail" for item in results),
            "pending": sum(
                sum(check.get("status") == "pending" for check in item.get("checks", []))
                for item in results
            ),
        },
    }
    if join_version is not None:
        batch["joined_anchors"] = {
            "version": join_version, "sources": anchor_sources, "unique_ids": len(anchor_ids),
            "errors": anchor_errors,
            "status": "fail" if anchor_errors else "pass" if len(anchor_sources) >= 2 else "incomplete",
        }
        if anchor_errors:
            batch["status"] = "fail"
        pairs = validate_seams(borders, SPEC["gates"], joined, cross_only=True)
        gates = gate_coverage(borders, SPEC["gates"])
        status = "fail" if joined.errors else "pass" if pairs else "incomplete"
        batch["joined_seams"] = {
            "version": join_version, "status": status, "sources": contributors,
            "comparisons": pairs, "diagonal_only": joined.stats["diagonal_only_comparisons"],
            "gate_coverage": gates,
            "errors": joined.errors,
        }
        if status == "fail":
            batch["status"] = "fail"
        elif batch["status"] == "pass" and (status == "incomplete" or not gates["complete"]):
            batch["status"] = "incomplete"
    return batch


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="批量验收 Wanwei_GT 下所有 ready.json")
    parser.add_argument("--root", default="Wanwei_GT", help="Wanwei_GT 根目录")
    parser.add_argument("--json-out", help="JSON 输出路径")
    parser.add_argument("--join-version", help="仅对拼明确指定的同版地表交件，未形成真实相邻边时标记未完成")
    args = parser.parse_args(argv)
    report = run_batch(Path(args.root), join_version=args.join_version)
    rendered = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json_out:
        output = Path(args.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if report["status"] == "pass" else 1


if __name__ == "__main__":
    raise SystemExit(main())
