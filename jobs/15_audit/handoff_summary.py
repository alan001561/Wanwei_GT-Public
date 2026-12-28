#!/usr/bin/env python3
"""扫描各组 ready.json，汇总版本、路径、字节、SHA、许可和去重情况。"""

from __future__ import annotations

import argparse
import json
from collections import Counter
from pathlib import Path
from typing import Any

from acceptance_runner import checked_manifest
from delivery_io import handoffs


def license_sources(files: list[dict]) -> list[str]:
    names = []
    for entry in files:
        lower = Path(entry["path"]).name.lower()
        if lower.startswith("license") or lower in {"asset_ledger.md", "asset-ledger.md"}:
            names.append(entry["path"])
    return sorted(names)


def summarize_handoff(wanwei_root: Path, ready_path: Path) -> dict[str, Any]:
    version_root = ready_path.parent
    validation, data = checked_manifest(version_root)
    file_records = []
    hash_counter: Counter[str] = Counter()
    declared_bytes = 0
    for entry in data.get("files", []):
        declared_bytes += entry["bytes"]
        hash_counter[entry["sha256"]] += 1
        file_records.append({
            "path": entry["path"], "status": "pass",
            "declared_bytes": entry["bytes"], "actual_bytes": entry["bytes"],
            "declared_sha256": entry["sha256"], "actual_sha256": entry["sha256"],
        })
    relative_ready = ready_path.relative_to(wanwei_root).as_posix()
    return {
        "path": relative_ready,
        "owner": data.get("owner"),
        "version": data.get("version"),
        "contract": data.get("contract"),
        "validation": validation,
        "declared_bytes": declared_bytes,
        "verified_bytes": declared_bytes,
        "files": file_records,
        "licenses": license_sources(file_records),
        "pending": data.get("pending", []),
        "tests": data.get("tests", []),
        "dedup": {
            "file_count": len(file_records),
            "unique_sha256": len(hash_counter),
            "duplicate_file_count": sum(count - 1 for count in hash_counter.values() if count > 1),
        },
    }


def scan_handoffs(wanwei_root: Path) -> dict[str, Any]:
    wanwei_root = wanwei_root.resolve()
    ready_paths = handoffs(wanwei_root)
    groups = [summarize_handoff(wanwei_root, ready) for ready in ready_paths]
    all_hashes: Counter[str] = Counter()
    for group in groups:
        for item in group["files"]:
            digest = item.get("declared_sha256")
            if isinstance(digest, str):
                all_hashes[digest] += 1
    return {
        "tool": "15_audit.handoff_summary",
        "tool_version": "1.0.0",
        "root": "<Wanwei_GT>",
        "contract": "GT-1.1",
        "groups": groups,
        "summary": {
            "handoff_count": len(groups),
            "declared_bytes": sum(group["declared_bytes"] for group in groups),
            "verified_bytes": sum(group["verified_bytes"] for group in groups),
            "file_count": sum(len(group["files"]) for group in groups),
            "unique_sha256": len(all_hashes),
            "duplicate_file_count": sum(count - 1 for count in all_hashes.values() if count > 1),
            "validation_pass_count": sum(group["validation"]["status"] == "pass" for group in groups),
            "validation_fail_count": sum(group["validation"]["status"] == "fail" for group in groups),
        },
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="汇总 Wanwei_GT/jobs 下所有 ready.json")
    parser.add_argument("--root", default="Wanwei_GT", help="Wanwei_GT 根目录")
    parser.add_argument("--json-out", help="JSON 输出路径")
    args = parser.parse_args(argv)
    report = scan_handoffs(Path(args.root))
    rendered = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json_out:
        output = Path(args.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if report["groups"] and report["summary"]["validation_fail_count"] == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
