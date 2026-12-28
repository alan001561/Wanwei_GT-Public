#!/usr/bin/env python3
"""为 15_audit 回传目录生成不含自身的 ready.json 清单。"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from delivery_io import file_table, safe_component, sha256_file, source_files


def build_ready(root: Path, owner: str, version: str) -> dict:
    if not safe_component(owner) or not safe_component(version):
        raise ValueError("owner 或 version 非法")
    files = []
    for path in sorted(source_files(root)):
        if path.parent == root and path.name.casefold() == "ready.json":
            continue
        relative = path.relative_to(root)
        files.append({
            "path": relative.as_posix(),
            "bytes": path.stat().st_size,
            "sha256": sha256_file(path),
        })
    file_table(files)
    return {
        "contract": "GT-1.1",
        "owner": owner,
        "version": version,
        "files": files,
        "tests": [
            "python -m unittest discover -s jobs/15_audit/tests -v",
            "python jobs/15_audit/handoff_summary.py --root Wanwei_GT",
            "python jobs/15_audit/acceptance_batch.py --root Wanwei_GT",
            "python jobs/15_audit/restore_check.py --package candidate_archive/15_audit_1.0.0",
        ],
        "pending": [
            "局部工具自测不等于全岛 128×128 地块与接缝验收。",
            "总装后续仍需由 01_assembly 完成全边界遍历、保存/重进和并发内存基准。",
        ],
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="生成 GT-1.1 ready.json")
    parser.add_argument("--root", required=True, help="回传版本根目录")
    parser.add_argument("--owner", default="15_audit")
    parser.add_argument("--version", default="1.0.0")
    args = parser.parse_args(argv)
    root = Path(args.root)
    ready = build_ready(root, args.owner, args.version)
    with (root / "ready.json").open("x", encoding="utf-8") as handle:
        json.dump(ready, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    print(json.dumps({
        "path": "ready.json",
        "owner": args.owner,
        "version": args.version,
        "files": len(ready["files"]),
        "pending": len(ready["pending"]),
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
