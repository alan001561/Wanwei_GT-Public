#!/usr/bin/env python3
"""在新目录内逐卷、逐成员校验 GT-1.1 归档，全部通过后再交付。"""

from __future__ import annotations

import argparse
import hashlib
import json
import stat
import tempfile
import zipfile
import zlib
from contextlib import nullcontext
from pathlib import Path
from typing import Any

from delivery_io import (
    check_file, checked_path, decode_json, file_table, path_key, read_json, read_ready, ready_table, safe_component,
    safe_relative_path, separate_output, validate_record,
)

LAYOUT = ("runtime", "source", "tests", "records")
MAX_BYTES = 256 * 1024 * 1024


def safe_archive_name(name: str) -> bool:
    return safe_relative_path(name) and "/" in name and name.split("/", 1)[0] in LAYOUT


def load_manifest(package_root: Path) -> dict[str, Any]:
    data = read_json(checked_path(package_root, "manifest.json"))
    if not isinstance(data, dict) or data.get("contract") != "GT-1.1" or not safe_component(data.get("version")):
        raise ValueError("清单契约或版本错误")
    return data


def _inventory(root: Path, manifest: dict) -> tuple[dict, dict]:
    files = file_table(manifest.get("files"))
    if any(not safe_archive_name(name) for name in files):
        raise ValueError("归档文件不在四类交付目录内")
    volumes = manifest.get("volume_files")
    if not isinstance(volumes, dict) or not volumes:
        raise ValueError("缺少分卷")
    limit = manifest.get("volume_limit_bytes")
    if type(limit) is not int or not 0 < limit <= MAX_BYTES:
        raise ValueError("分卷上限无效")
    if manifest.get("volumes") != list(volumes.values()):
        raise ValueError("两处分卷记录不一致")
    names, seen = set(), set()
    for name, volume in volumes.items():
        if not safe_component(name) or not name.endswith(".zip") or path_key(name) in names:
            raise ValueError("卷名非法或重复")
        names.add(path_key(name))
        validate_record(volume)
        if not 0 < volume["bytes"] <= limit:
            raise ValueError(f"卷大小越界: {name}")
        members = volume.get("files")
        if not isinstance(members, list) or not members:
            raise ValueError(f"卷成员表为空: {name}")
        for member in members:
            if not isinstance(member, str) or member not in files or member in seen:
                raise ValueError(f"未声明或重复成员: {member}")
            seen.add(member)
    if seen != files.keys():
        raise ValueError("存在未分卷的文件")
    folder = checked_path(root, "volumes")
    if {item.name for item in folder.iterdir()} != volumes.keys():
        raise ValueError("卷目录有多余或缺失的文件")
    return files, volumes


def _read_member(archive: zipfile.ZipFile, member: zipfile.ZipInfo, record: dict,
                 stage: Path | None, relative: str):
    name = member.filename
    mode = stat.S_IFMT(member.external_attr >> 16)
    if (member.orig_filename != name or mode not in (0, stat.S_IFREG)
            or member.is_dir() or member.external_attr & 0x410 or member.flag_bits & 1
            or member.compress_type not in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED)
            or member.file_size != record["bytes"]):
        raise ValueError(f"成员类型或长度错误: {name}")
    digest = hashlib.sha256()
    size = 0
    if stage is not None:
        target = checked_path(stage, relative)
        target.parent.mkdir(parents=True, exist_ok=True)
    with archive.open(member) as reader, (target.open("xb") if stage else nullcontext()) as writer:
        for chunk in iter(lambda: reader.read(1024 * 1024), b""):
            size += len(chunk)
            if size > record["bytes"]:
                raise ValueError(f"成员超长: {name}")
            digest.update(chunk)
            if writer is not None:
                writer.write(chunk)
    if size != record["bytes"] or digest.hexdigest() != record["sha256"]:
        raise ValueError(f"成员内容不符: {name}")
    if stage is not None:
        check_file(target, record, name)


def _check(root: Path, stage: Path | None = None, destination: Path | None = None) -> dict:
    results = []
    report = {"status": "fail", "volumes": results, "manifest_files": 0}
    current = "manifest.json"
    try:
        manifest = load_manifest(root)
        files, volumes = _inventory(root, manifest)
        snapshot = manifest.get("ready_snapshot", False)
        if type(snapshot) is not bool:
            raise ValueError("快照标志非法")
        # 四类分层只占首段；有版本根清单时，外层标志不能跳过内层闭包校验。
        has_ready = any(path_key(name.split("/", 1)[1]) == "ready.json" for name in files)
        if snapshot != has_ready:
            raise ValueError("快照标志与版本根清单不一致")
        if destination and destination.parent.name.casefold() == "handoff" and not snapshot:
            raise ValueError("普通源件包不是可交付的冻结快照")
        relative = {name: name.split("/", 1)[1] if snapshot else name for name in files}
        if snapshot:
            published = file_table([dict(record, path=relative[name]) for name, record in files.items()])
            if "ready.json" not in published:
                raise ValueError("缺少快照清单")
        report["manifest_files"] = len(files)
        for current, volume in volumes.items():
            path = checked_path(root, f"volumes/{current}")
            check_file(path, volume, current)
            with zipfile.ZipFile(path) as archive:
                members = archive.infolist()
                if sorted(m.filename for m in members) != sorted(volume["files"]):
                    raise ValueError("压缩包成员与清单不一致")
                for member in members:
                    _read_member(archive, member, files[member.filename], stage, relative[member.filename])
                    if snapshot and relative[member.filename] == "ready.json":
                        if member.file_size > 64 * 1024 * 1024:
                            raise ValueError("快照清单超过 64 MiB")
                        frozen = ready_table(decode_json(archive.read(member)), destination)
                        if published.keys() != frozen.keys() | {"ready.json"}:
                            raise ValueError("快照文件集合与分卷不符")
                        for rel, entry in frozen.items():
                            if any(entry[k] != published[rel][k] for k in ("bytes", "sha256")):
                                raise ValueError(f"内外清单内容不符: {rel}")
            results.append({"volume": current, "status": "pass", "bytes": volume["bytes"],
                            "sha256": volume["sha256"]})
        if snapshot and stage is not None:
            current = "ready.json"
            data = read_ready(stage)
            if set(relative.values()) != {"ready.json", *(entry["path"] for entry in data["files"])}:
                raise ValueError("还原文件与快照清单不一致")
        report["status"] = "pass"
    except (OSError, ValueError, RuntimeError, EOFError, zipfile.BadZipFile, zlib.error) as exc:
        results.append({"volume": current, "status": "fail", "message": str(exc)})
    return report


def verify(package_root: Path) -> dict[str, Any]:
    return _check(package_root)


def restore(package_root: Path, destination: Path) -> dict[str, Any]:
    if destination.exists():
        raise FileExistsError(f"还原目标已存在，为防止覆盖而停止: {destination}")
    separate_output(package_root, destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as scratch:
        stage = Path(scratch) / "verified"
        report = _check(package_root, stage, destination.absolute())
        if report["status"] != "pass":
            return report | {"restored": False}
        stage.rename(destination)
    return report | {"restored": True, "destination": str(destination), "mismatches": []}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="验证或还原 15_audit 离线归档")
    parser.add_argument("--package", required=True, type=Path)
    parser.add_argument("--restore-to", type=Path)
    parser.add_argument("--json-out", type=Path)
    args = parser.parse_args(argv)
    try:
        result = restore(args.package, args.restore_to) if args.restore_to else verify(args.package)
    except (OSError, ValueError) as exc:
        result = {"status": "fail", "restored": False, "message": str(exc)}
    if "destination" in result:
        result["destination"] = "<restore_destination>"
    rendered = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if result["status"] == "pass" else 1


if __name__ == "__main__":
    raise SystemExit(main())
