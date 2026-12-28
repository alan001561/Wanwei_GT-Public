#!/usr/bin/env python3
"""制作可重跑、可分卷、含哈希清单的离线候选归档。"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import tempfile
import zipfile
import zlib
from collections import Counter
from pathlib import Path
from typing import Any


from delivery_io import (
    checked_path, file_table, read_ready, safe_component, separate_output, sha256_file, source_files,
)
from restore_check import LAYOUT, MAX_BYTES, verify

MAX_DEFAULT_BYTES = MAX_BYTES


def classify(path: Path) -> str:
    parts = set(path.parts)
    if "tests" in parts or path.name.startswith("test_"):
        return "tests"
    if "records" in parts or "reports" in parts:
        return "records"
    if path.parts[0] in {"project", "districts", "tiles"} or path.name == "project.godot":
        return "runtime"
    if path.name in {
        "world_spec.json",
        "delivery_io.py",
        "terrain_seams.py",
        "waterways.py",
        "r5_verify.py",
        "build_ready.py",
        "audit_tool.py",
        "seam_check.py",
        "acceptance_runner.py",
        "acceptance_batch.py",
        "handoff_summary.py",
        "package_release.py",
        "restore_check.py",
    }:
        return "runtime"
    if path.suffix in {".gd", ".gdshader", ".tscn", ".json", ".md", ".py", ".ps1"}:
        return "source"
    return "runtime"


def collect_files(source: Path) -> list[tuple[Path, str]]:
    ready = checked_path(source, "ready.json")
    if ready.exists():
        # 冻结交件只收录清单与已验证的条目。首级为分层标签，还原时去掉。
        data = read_ready(source)
        paths = ["ready.json", *(entry["path"] for entry in data["files"])]
        files = []
        for rel in paths:
            first = rel.split("/")[0]
            category = first if first in LAYOUT else classify(Path(rel))
            files.append((checked_path(source, rel), f"{category}/{rel}"))
        return sorted(files, key=lambda item: item[1])
    files = []
    for path in source_files(source):
        relative = path.relative_to(source)
        if relative.as_posix() in {"package_release_output.json", "restore_output.json", ".gitignore"}:
            continue
        category = classify(relative)
        if relative.parts[0] in LAYOUT:
            archive_name = relative.as_posix()
        else:
            archive_name = f"{category}/{relative.as_posix()}"
        files.append((path, archive_name))
    return sorted(files, key=lambda item: item[1])


def write_volume(
    volume_path: Path,
    entries: list[tuple[Path, str]],
    manifest_lookup: dict[str, dict[str, Any]],
) -> None:
    volume_path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(volume_path, "x", allowZip64=False) as archive:
        for source_path, archive_name in entries:
            info = zipfile.ZipInfo(archive_name, (1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            with source_path.open("rb") as reader, archive.open(info, "w") as writer:
                shutil.copyfileobj(reader, writer)
    manifest_lookup[volume_path.name] = {
        "bytes": volume_path.stat().st_size,
        "sha256": sha256_file(volume_path),
        "files": [archive_name for _, archive_name in entries],
    }


def _measure(path: Path, name: str) -> tuple[str, int]:
    """ZIP32 固定头与中央目录共 76 字节，文件名出现两次。每文件只预量一次。"""
    digest = hashlib.sha256()
    encoder = zlib.compressobj(wbits=-15)
    size = 76 + len(name.encode("utf-8")) * 2
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
            size += len(encoder.compress(chunk))
    return digest.hexdigest(), size + len(encoder.flush())


def make_package(source: Path, output: Path, version: str, max_bytes: int = MAX_DEFAULT_BYTES) -> dict[str, Any]:
    if not safe_component(version) or type(max_bytes) is not int or not 0 < max_bytes <= MAX_DEFAULT_BYTES:
        raise ValueError("版本号非法或分卷上限不在 1…256 MiB 字节范围")
    package_root = output / f"15_audit_{version}"
    separate_output(source, package_root)
    if package_root.exists():
        raise FileExistsError(package_root)
    entries = collect_files(source)
    if not entries:
        raise ValueError("没有可打包文件")
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as scratch:
        stage = Path(scratch) / "package"
        manifest = _build(source, entries, stage, version, max_bytes)
        result = verify(stage)
        if result["status"] != "pass":
            raise ValueError(f"归档自检失败: {result['volumes'][-1]}")
        stage.rename(package_root)
    return manifest | {"package_root": str(package_root)}


def _build(source: Path, entries: list[tuple[Path, str]], package_root: Path,
           version: str, max_bytes: int) -> dict:
    volumes_dir = package_root / "volumes"
    file_records = []
    hashes = Counter()
    snapshot = any(path == source / "ready.json" for path, _ in entries)
    root_names = {path.name for path, _ in entries if path.parent == source}
    label = next((name for name in ("LICENSE", "LICENSE.txt", "LICENSE.md", "LICENSES.md")
                  if name in root_names), "NOT_PROVIDED")
    sizes = {}
    for source_path, archive_name in entries:
        digest, size = _measure(source_path, archive_name)
        if size + 22 > max_bytes:
            raise ValueError(f"单个文件压缩后超过分卷上限: {archive_name}")
        sizes[archive_name] = size
        record = {
            "path": archive_name,
            "bytes": source_path.stat().st_size,
            "sha256": digest,
            "license": label,
        }
        file_records.append(record)
        hashes[digest] += 1

    file_table(file_records)
    volume_records: dict[str, dict[str, Any]] = {}
    volume_index = 1
    current: list[tuple[Path, str]] = []

    def flush() -> None:
        nonlocal volume_index, current
        if not current:
            return
        volume_name = f"15_audit_{version}.part{volume_index:03d}.zip"
        volume_path = volumes_dir / volume_name
        write_volume(volume_path, current, volume_records)
        if volume_path.stat().st_size > max_bytes:
            raise ValueError(f"单个归档卷超过限制 {max_bytes} 字节: {volume_name}")
        volume_index += 1
        current = []

    used = 22
    for source_path, archive_name in entries:
        if used + sizes[archive_name] > max_bytes or len(current) == 65535:
            flush()
            used = 22
        current.append((source_path, archive_name))
        used += sizes[archive_name]
    flush()

    manifest = {
        "contract": "GT-1.1",
        "tool": "15_audit.package_release",
        "version": version,
        "source_root": "<source_root>",
        "layout": list(LAYOUT),
        "ready_snapshot": snapshot,
        "volume_limit_bytes": max_bytes,
        "files": file_records,
        "volumes": list(volume_records.values()),
        "volume_files": volume_records,
        "dedup": {
            "file_count": len(file_records),
            "unique_sha256": len(hashes),
            "duplicate_file_count": sum(count - 1 for count in hashes.values() if count > 1),
        },
        "licenses": {
            "default_label": label,
            "counted_files": len(file_records),
        },
    }
    (package_root / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for name in ("restore_check.py", "delivery_io.py"):
        shutil.copyfile(Path(__file__).with_name(name), package_root / name)
    return manifest


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="生成 15_audit 离线候选归档")
    parser.add_argument("--source", required=True, help="需要打包的目录")
    parser.add_argument("--output", required=True, help="归档输出目录")
    parser.add_argument("--version", default="1.0.0")
    parser.add_argument("--max-mib", type=int, default=256)
    parser.add_argument("--json-out", help="同时写出不含绝对路径的 JSON 报告")
    args = parser.parse_args(argv)
    manifest = make_package(Path(args.source), Path(args.output), args.version, args.max_mib * 1024 * 1024)
    manifest["package_root"] = "<package_root>"
    rendered = json.dumps(manifest, ensure_ascii=False, indent=2) + "\n"
    if args.json_out:
        output = Path(args.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
