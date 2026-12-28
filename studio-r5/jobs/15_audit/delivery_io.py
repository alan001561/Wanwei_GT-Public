"""GT-1.1 清单、地块和分卷公用的可移植文件边界。"""

from __future__ import annotations

import hashlib
import json
import os
import re
import stat
import unicodedata
from pathlib import Path
from typing import Any


FORBIDDEN_PARTS = {
    ".git", ".godot", ".import", ".tools", ".cache", "__pycache__", ".pytest_cache",
    ".venv", ".env", "cache", "accounts", "photos", "candidate_archive", "handoff",
}
FORBIDDEN_SUFFIXES = {".tmp", ".log", ".pyc", ".pyo"}
DEVICE = re.compile(r"(?i)(?:con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³]|conin\$|conout\$)")
SHA256 = re.compile(r"[0-9a-f]{64}")
SURFACE_GROUPS = tuple(f"{i:02d}" for i in range(1, 16))


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _unique_object(pairs: list[tuple[str, Any]]) -> dict:
    data = {}
    for key, value in pairs:
        if key in data:
            raise ValueError(f"JSON 键重复: {key}")
        data[key] = value
    return data


def _invalid_number(token: str):
    raise ValueError(f"JSON 不允许非有限数值: {token}")


def decode_json(raw: bytes) -> Any:
    return json.loads(raw.decode("utf-8-sig"), object_pairs_hook=_unique_object, parse_constant=_invalid_number)


def read_json(path: Path) -> Any:
    return decode_json(path.read_bytes())


def path_key(name: str) -> str:
    return unicodedata.normalize("NFC", name).casefold()


def safe_component(part: Any) -> bool:
    return (
        isinstance(part, str) and bool(part) and part == part.strip()
        and not part.endswith(".") and not re.search(r'[\\/:*?"<>|\x00-\x1f\ud800-\udfff]', part)
        and not DEVICE.fullmatch(part.split(".", 1)[0].rstrip())
        and path_key(part) not in FORBIDDEN_PARTS
    )


def safe_relative_path(value: Any) -> bool:
    # 即使在非 Windows 主机执行，也拒绝盘符、UNC、ADS、混合分隔符与设备别名。
    return (
        isinstance(value, str) and all(safe_component(part) for part in value.split("/"))
        and not value.lower().endswith(tuple(FORBIDDEN_SUFFIXES))
    )


def reject_link(path: Path) -> None:
    try:
        info = path.lstat()
    except FileNotFoundError:
        return
    if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
        raise ValueError(f"禁止链接或重解析点: {path.name}")


def checked_path(root: Path, rel: str) -> Path:
    if not safe_relative_path(rel):
        raise ValueError(f"非法相对路径: {rel}")
    reject_link(root)
    current = root
    for part in rel.split("/"):
        current = current / part
        reject_link(current)
    return current


def validate_record(entry: Any) -> None:
    if not isinstance(entry, dict) or type(entry.get("bytes")) is not int or entry["bytes"] < 0:
        raise ValueError("清单条目或字节数无效")
    if not isinstance(entry.get("sha256"), str) or not SHA256.fullmatch(entry["sha256"]):
        raise ValueError("清单 SHA-256 格式错误")


def file_table(entries: Any) -> dict[str, dict]:
    if not isinstance(entries, list) or not entries:
        raise ValueError("files 必须是非空数组")
    files = {}
    leaves, parents = set(), set()
    for entry in entries:
        validate_record(entry)
        rel = entry.get("path")
        if not safe_relative_path(rel):
            raise ValueError(f"非法清单路径: {rel}")
        key = path_key(rel)
        ancestors = {key[:i] for i, char in enumerate(key) if char == "/"}
        if key in leaves or key in parents or ancestors & leaves:
            raise ValueError(f"清单路径重复或文件与目录冲突: {rel}")
        leaves.add(key)
        parents.update(ancestors)
        files[rel] = entry
    return files


def check_file(path: Path, entry: dict, label: str) -> None:
    if not path.is_file():
        raise ValueError(f"清单文件不存在: {label}")
    if path.stat().st_size != entry["bytes"]:
        raise ValueError(f"字节数不匹配: {label}")
    if sha256_file(path) != entry["sha256"]:
        raise ValueError(f"SHA-256 不匹配: {label}")


def ready_table(data: Any, version_root: Path | None = None) -> dict[str, dict]:
    if not isinstance(data, dict) or data.get("contract") != "GT-1.1":
        raise ValueError("清单必须是 GT-1.1 对象")
    for field in ("owner", "version"):
        if not safe_component(data.get(field)):
            raise ValueError(f"非法 {field}")
    if version_root is not None and version_root.parent.name.casefold() == "handoff":
        group = version_root.parent.parent.name.split("_")[0]
        if data["owner"].split("_")[0] != group or data["version"] != version_root.name:
            raise ValueError("快照归属或版本与目录不符")
    if not isinstance(data.get("tests"), (list, dict)) or not isinstance(data.get("pending"), list):
        raise ValueError("清单 tests 或 pending 字段缺失或类型错误")
    files = file_table(data.get("files"))
    if any(path_key(rel.split("/")[0]) == "ready.json" for rel in files):
        raise ValueError("清单不得包含自身")
    return files


def read_ready(version_root: Path) -> dict:
    ready = checked_path(version_root, "ready.json")
    if not ready.is_file():
        raise ValueError("缺少 ready.json")
    data = read_json(ready)
    for rel, entry in ready_table(data, version_root).items():
        check_file(checked_path(version_root, rel), entry, rel)
    return data


def separate_output(source: Path, destination: Path) -> None:
    if ".." in destination.parts:
        destination = Path(os.path.abspath(destination))
    reject_link(destination)
    source, destination = source.resolve(), destination.resolve()
    if destination.is_relative_to(source) or source.is_relative_to(destination):
        raise ValueError("源目录与输出目标不能重叠")


def handoffs(root: Path) -> list[Path]:
    """只发现 jobs/<组>/handoff/<版本>/ready.json，不递归跟进其他快照。"""
    jobs = root / "jobs" if (root / "jobs").is_dir() else root
    reject_link(jobs)
    ready = []
    for group in sorted(jobs.iterdir()):
        if group.name.split("_", 1)[0] not in SURFACE_GROUPS:
            continue
        reject_link(group)
        snapshots = group / "handoff"
        reject_link(snapshots)
        if not snapshots.is_dir():
            continue
        for version in sorted(snapshots.iterdir()):
            reject_link(version)
            if version.is_dir() and (version / "ready.json").is_file():
                ready.append(version / "ready.json")
    return ready


def source_files(root: Path):
    """按目录剪枝，拒绝隐式引入外部文件。"""
    reject_link(root)
    if not root.is_dir():
        raise FileNotFoundError(root)
    for current, dirs, files in os.walk(root, onerror=_raise_io):
        parent = Path(current)
        dirs[:] = sorted(d for d in dirs if path_key(d) not in FORBIDDEN_PARTS
                         and not d.lower().startswith(("recovered_", "acceptance_", "gt15_acceptance_")))
        for name in dirs:
            reject_link(parent / name)
        for name in sorted(files):
            if path_key(name) in FORBIDDEN_PARTS or name.lower().endswith(tuple(FORBIDDEN_SUFFIXES)):
                continue
            path = parent / name
            reject_link(path)
            if not path.is_file() or not safe_relative_path(path.relative_to(root).as_posix()):
                raise ValueError(f"不支持的交付文件: {name}")
            yield path


def _raise_io(exc: OSError):
    raise exc
