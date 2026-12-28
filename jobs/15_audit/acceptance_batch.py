#!/usr/bin/env python3
"""批量对 Wanwei_GT/jobs 下每份 ready.json 做独立恢复和入口契约验收。"""

from __future__ import annotations

import argparse
import json
import tempfile
from pathlib import Path
from typing import Any

from acceptance_runner import run_acceptance
from delivery_io import handoffs


def run_batch(wanwei_root: Path) -> dict[str, Any]:
    wanwei_root = wanwei_root.resolve()
    ready_paths = handoffs(wanwei_root)
    results = []
    with tempfile.TemporaryDirectory(prefix="gt15_acceptance_", dir=Path(__file__).parent) as runtime_root:
        runtime = Path(runtime_root)
        for index, ready_path in enumerate(ready_paths):
            owner = ready_path.parents[2].name
            version = ready_path.parent.name
            output = runtime / str(index)
            result = run_acceptance(
                ready_path.parent,
                output,
                require_entry=owner.split("_")[0] == "01",
            )
            result["handoff"] = ready_path.relative_to(wanwei_root).as_posix()
            result["owner"] = owner
            result["version"] = version
            results.append(result)
    return {
        "tool": "15_audit.acceptance_batch",
        "tool_version": "1.0.0",
        "root": "<Wanwei_GT>",
        "status": ("fail" if not results or any(item["status"] == "fail" for item in results)
                   else "pass" if all(item["status"] == "pass" for item in results) else "incomplete"),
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


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="批量验收 Wanwei_GT 下所有 ready.json")
    parser.add_argument("--root", default="Wanwei_GT", help="Wanwei_GT 根目录")
    parser.add_argument("--json-out", help="JSON 输出路径")
    args = parser.parse_args(argv)
    report = run_batch(Path(args.root))
    rendered = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json_out:
        output = Path(args.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if report["status"] == "pass" else 1


if __name__ == "__main__":
    raise SystemExit(main())
