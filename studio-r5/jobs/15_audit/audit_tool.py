#!/usr/bin/env python3
"""离线地块、坐标、接缝与交付索引检查器。

该脚本只使用 Python 标准库，可在没有 Godot、Blender 或网络的环境运行。
地块索引格式：

{
  "version": 1,
  "tiles": [
    {
      "id": "x048_z048",
      "ix": 48,
      "iz": 48,
      "owner": "02",
      "terrain": "ground",
      "path": "tiles/x048_z048",
      "depends_on": []
    }
  ]
}
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable

from delivery_io import checked_path, read_json, read_ready, reject_link, safe_relative_path, sha256_file
from terrain_seams import Surface, bands, validate_seams

MODULE_DIR = Path(__file__).resolve().parent
SPEC_PATH = MODULE_DIR / "world_spec.json"
TILE_ID_RE = re.compile(r"^x(?P<ix>\d{3})_z(?P<iz>\d{3})$")
SHA256_RE = re.compile(r"^[0-9a-f]{64}$")


def load_spec(path: Path = SPEC_PATH) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


SPEC = load_spec()
GRID_SIZE = int(SPEC["grid_size"])
TILE_SIZE_M = float(SPEC["tile_size_m"])
ISLAND_HALF_EXTENT_M = float(SPEC["island_extent_m"])
WORLD_OFFSET = tuple(float(v) for v in SPEC["world_offset_xyz_m"])
HEIGHT_BYTES = int(SPEC["height_file"]["bytes"])


@dataclass
class AuditReport:
    root: str
    index: str | None
    errors: list[dict[str, Any]] = field(default_factory=list)
    warnings: list[dict[str, Any]] = field(default_factory=list)
    checks: list[dict[str, Any]] = field(default_factory=list)
    stats: dict[str, Any] = field(default_factory=dict)

    def add_error(self, code: str, message: str, **context: Any) -> None:
        self.errors.append({"code": code, "message": message, **context})

    def add_warning(self, code: str, message: str, **context: Any) -> None:
        self.warnings.append({"code": code, "message": message, **context})

    def add_check(self, name: str, status: str, **context: Any) -> None:
        self.checks.append({"name": name, "status": status, **context})

    @property
    def passed(self) -> bool:
        return not self.errors

    def as_dict(self) -> dict[str, Any]:
        root_text = self.root.replace("\\", "/")

        def redact(value: Any) -> Any:
            if isinstance(value, dict):
                return {key: redact(item) for key, item in value.items()}
            if isinstance(value, list):
                return [redact(item) for item in value]
            if isinstance(value, str):
                normalized = value.replace("\\", "/")
                if normalized == root_text:
                    return "<root>"
                if normalized.startswith(root_text.rstrip("/") + "/"):
                    return "<root>/" + normalized[len(root_text.rstrip("/") + "/"):]
                if re.match(r"^[A-Za-z]:/", normalized):
                    return "<absolute-path>"
            return value

        return {
            "tool": "15_audit.audit_tool",
            "tool_version": "1.0.0",
            "contract": SPEC["contract"],
            "passed": self.passed,
            "root": "<root>",
            "index": redact(self.index),
            "errors": redact(self.errors),
            "warnings": redact(self.warnings),
            "checks": redact(self.checks),
            "stats": redact(self.stats),
        }


def parse_tile_id(tile_id: str) -> tuple[int, int] | None:
    match = TILE_ID_RE.fullmatch(tile_id)
    if not match:
        return None
    return int(match.group("ix")), int(match.group("iz"))


def local_to_tile(x_m: float, z_m: float) -> tuple[int, int]:
    """把岛内坐标换成块号；必须使用 floor，不能截断。"""
    return (
        math.floor((float(x_m) + ISLAND_HALF_EXTENT_M) / TILE_SIZE_M),
        math.floor((float(z_m) + ISLAND_HALF_EXTENT_M) / TILE_SIZE_M),
    )


def tile_to_local_origin(ix: int, iz: int) -> tuple[float, float]:
    return (
        ix * TILE_SIZE_M - ISLAND_HALF_EXTENT_M,
        iz * TILE_SIZE_M - ISLAND_HALF_EXTENT_M,
    )


def local_to_world(x_m: float, y_m: float, z_m: float) -> tuple[float, float, float]:
    return (
        float(x_m) + WORLD_OFFSET[0],
        float(y_m) + WORLD_OFFSET[1],
        float(z_m) + WORLD_OFFSET[2],
    )


def world_to_local(x_m: float, y_m: float, z_m: float) -> tuple[float, float, float]:
    return (
        float(x_m) - WORLD_OFFSET[0],
        float(y_m) - WORLD_OFFSET[1],
        float(z_m) - WORLD_OFFSET[2],
    )


def expected_owner(ix: int, iz: int) -> str | None:
    matches = []
    for owner in SPEC["owners"]:
        ix_min, ix_max = owner["ix"]
        iz_min, iz_max = owner["iz"]
        if ix_min <= ix <= ix_max and iz_min <= iz <= iz_max:
            matches.append(str(owner["id"]))
    if len(matches) != 1:
        return None
    return matches[0]


def normalize_owner(value: Any) -> Any:
    if isinstance(value, str) and re.fullmatch(r"\d{2}_.+", value):
        return value.split("_", 1)[0]
    return value


def expected_edge_id(ix: int, iz: int, edge: str) -> str:
    if edge == "N":
        return f"H{ix:03d}_{iz:03d}"
    if edge == "S":
        return f"H{ix:03d}_{iz + 1:03d}"
    if edge == "W":
        return f"V{ix:03d}_{iz:03d}"
    if edge == "E":
        return f"V{ix + 1:03d}_{iz:03d}"
    raise ValueError(f"未知边方向: {edge}")


def is_safe_relative_path(value: str) -> bool:
    return safe_relative_path(value)


def _load_index(index_path: Path) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    data = read_json(index_path)
    if isinstance(data, list):
        return data, {}
    if not isinstance(data, dict):
        raise ValueError("索引必须是数组，或包含 tiles/tile_bounds 数组的 JSON 对象")
    if "version" in data and (type(data["version"]) is not int or data["version"] != 1):
        raise ValueError(f"不支持的索引版本: {data.get('version')}")
    records = data.get("tiles", data.get("tile_bounds"))
    if not isinstance(records, list) or not records:
        raise ValueError("索引必须是数组，或包含 tiles/tile_bounds 数组的 JSON 对象")
    return records, {key: value for key, value in data.items() if key not in {"tiles", "tile_bounds"}}


def find_default_index(root: Path) -> Path:
    candidates = (
        root / "tiles_index.json",
        root / "tile_index.json",
        root / "tiles" / "index.json",
        root / "module" / "data" / "tile_index.json",
        root / "module" / "data" / "tiles_index.json",
        root / "data" / "tile_index.json",
        root / "project" / "tiles_index.json",
        root / "project" / "districts" / "glass_tide" / "tiles_index.json",
    )
    for candidate in candidates:
        if checked_path(root, candidate.relative_to(root).as_posix()).is_file():
            return candidate
    return candidates[0]


def _validate_hash(value: Any, label: str, report: AuditReport, **context: Any) -> None:
    if not isinstance(value, str) or not SHA256_RE.fullmatch(value):
        report.add_error("invalid_sha256", f"{label} 不是小写 SHA-256", **context)


def _validate_edge(edge: str, value: Any, ix: int, iz: int, report: AuditReport) -> None:
    if not isinstance(value, dict):
        report.add_error("invalid_edge", "边记录必须是对象", tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
        return
    expected_id = expected_edge_id(ix, iz, edge)
    if value.get("edge_id") != expected_id:
        report.add_error(
            "edge_id_mismatch",
            f"{edge} 边 ID 应为 {expected_id}",
            tile=f"x{ix:03d}_z{iz:03d}",
            edge=edge,
            actual=value.get("edge_id"),
        )
    order = value.get("order")
    axis = "x" if edge in ("N", "S") else "z"
    if not isinstance(order, str) or not order.strip():
        report.add_error("edge_order_missing", "边记录缺少非空 order", tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
    elif order.lower().strip().replace(" ", "_") not in {
        axis, "+" + axis, axis + "+", "positive_" + axis, "increasing", "ascending",
        axis + "_increasing", axis + "_ascending", "increasing_" + axis, "ascending_" + axis,
        "west_to_east" if axis == "x" else "north_to_south",
    }:
        report.add_error("edge_order_mismatch", f"边应沿 +{axis.upper()} 递增", actual=order,
                         tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
    for field_name in ("material_sha256", "normal_sha256"):
        _validate_hash(value.get(field_name), field_name, report, tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
    seen = set()
    for lane in ("roads", "waterways"):
        values = value.get(lane)
        if not isinstance(values, list):
            report.add_error("invalid_edge_lane", f"{lane} 必须是数组", tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
            continue
        for entry in values:
            if not isinstance(entry, dict) or not isinstance(entry.get("id"), str) or not entry["id"].strip():
                report.add_error("invalid_edge_lane_entry", "道路/水道记录缺少 id", tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
                continue
            if entry["id"] in seen:
                report.add_error("duplicate_id", "同一边道路或水道 ID 重复", id=entry["id"],
                                 tile=f"x{ix:03d}_z{iz:03d}", edge=edge)
            seen.add(entry["id"])
            for number in ("offset_mm", "width_mm", "y_mm"):
                v = entry.get(number)
                if type(v) is not int or (number == "offset_mm" and not 0 <= v <= 256000) or (
                    number == "width_mm" and v <= 0
                ):
                    report.add_error(
                        "invalid_edge_number",
                        f"{lane}.{number} 必须是整数毫米",
                        tile=f"x{ix:03d}_z{iz:03d}",
                        edge=edge,
                        id=entry.get("id"),
                    )


def _validate_edges(tile_root: Path, ix: int, iz: int, report: AuditReport) -> dict[str, Any] | None:
    path = checked_path(tile_root, "edges.json")
    if not path.is_file():
        report.add_error("missing_edges", "地形块缺少 edges.json", tile=f"x{ix:03d}_z{iz:03d}", path=str(path))
        return None
    try:
        data = read_json(path)
        if not isinstance(data, dict):
            raise ValueError("edges.json 顶层必须为对象")
    except (OSError, ValueError, RecursionError) as exc:
        report.add_error("invalid_edges_json", f"edges.json 无法读取: {exc}", tile=f"x{ix:03d}_z{iz:03d}")
        return None
    if type(data.get("version")) is not int or data["version"] != 1:
        report.add_error("invalid_edges_version", "edges.json 顶层 version 必须为 1", tile=f"x{ix:03d}_z{iz:03d}")
    if data.get("tile_id") != f"x{ix:03d}_z{iz:03d}":
        report.add_error("edges_tile_id_mismatch", "edges.json tile_id 与目录不符", tile=f"x{ix:03d}_z{iz:03d}")
    if data.get("has_ground") is not True:
        report.add_error("edges_has_ground_false", "实际地形块 edges.json 的 has_ground 必须为 true", tile=f"x{ix:03d}_z{iz:03d}")
    if data.get("origin_xz_m") != list(tile_to_local_origin(ix, iz)):
        report.add_error("edges_origin_mismatch", "edges.json origin_xz_m 不匹配块原点", tile=f"x{ix:03d}_z{iz:03d}")
    edges = data.get("edges")
    if not isinstance(edges, dict):
        report.add_error("missing_edges_object", "edges.json 缺少 edges 对象", tile=f"x{ix:03d}_z{iz:03d}")
        return data
    for edge in ("N", "E", "S", "W"):
        if edge not in edges:
            report.add_error("missing_edge", f"缺少 {edge} 边", tile=f"x{ix:03d}_z{iz:03d}")
        else:
            _validate_edge(edge, edges[edge], ix, iz, report)
    return data


def _tile_directory(root: Path, index: Path, rel: str) -> Path:
    """兼容版本根相对路径以及 tiles/index.json 同级的 xNNN_zNNN。"""
    bases = [root, index.parent]
    if index.parent != root and index.parent.name in ("data", "tiles"):
        bases.append(index.parent.parent)
    matches = set()
    for base in dict.fromkeys(bases):
        candidate = checked_path(base, rel)
        if candidate.is_dir():
            matches.add(candidate)
    if len(matches) > 1:
        raise ValueError("地块路径有多个候选目录")
    return next(iter(matches), root / rel)


def _validate_tile_file(
    record: dict[str, Any],
    tile_root: Path,
    ix: int,
    iz: int,
    report: AuditReport,
) -> Surface | None:
    terrain = record.get("terrain", "ground")
    if terrain not in ("ground", "ocean"):
        report.add_error("invalid_terrain", "terrain 只能是 ground 或 ocean", tile=record.get("id"))
        return
    height_path = checked_path(tile_root, SPEC["height_file"]["name"])
    edges_path = checked_path(tile_root, "edges.json")
    if terrain == "ground":
        previous = len(report.errors)
        if not height_path.is_file():
            report.add_error("missing_height", "地形块缺少 height_mm.i32", tile=record.get("id"), path=str(height_path))
        elif height_path.stat().st_size != HEIGHT_BYTES:
            report.add_error(
                "height_size_mismatch",
                f"height_mm.i32 应为 {HEIGHT_BYTES} 字节",
                tile=record.get("id"),
                actual_bytes=height_path.stat().st_size,
                expected_bytes=HEIGHT_BYTES,
            )
        data = _validate_edges(tile_root, ix, iz, report)
        if len(report.errors) != previous:
            return None
        raw = height_path.read_bytes()
        if len(raw) != HEIGHT_BYTES:
            report.add_error("height_size_mismatch", "读取过程中高程长度变化", tile=record["id"])
            return None
        for field_name in ("height_sha256", "height_mm_sha256"):
            if field_name in record and hashlib.sha256(raw).hexdigest() != record[field_name]:
                report.add_error("height_hash_mismatch", "高程摘要不符", tile=record["id"])
        if "edges_sha256" in record and sha256_file(edges_path) != record["edges_sha256"]:
            report.add_error("edges_hash_mismatch", "边记录摘要不符", tile=record["id"])
        return Surface(record["id"], expected_owner(ix, iz), data["edges"], bands(raw, 0), bands(raw, 1))
    else:
        if height_path.exists():
            report.add_error("ocean_has_height", "纯海块不应生成 height_mm.i32", tile=record.get("id"))
        if edges_path.exists():
            report.add_error("ocean_has_edges", "纯海块不应生成 edges.json", tile=record.get("id"))


def validate_index(root: Path, index_path: Path | None = None, *, scope: str = "auto",
                   shared_borders: dict[tuple[int, int], Surface] | None = None) -> AuditReport:
    root = root.absolute()
    report = AuditReport(root=str(root), index=None)
    allowed = None
    try:
        reject_link(root)
        if checked_path(root, "ready.json").exists():
            try:
                snapshot = read_ready(root)
            except (OSError, ValueError, RecursionError) as exc:
                report.add_error("invalid_ready", str(exc))
                return report
            allowed = {entry["path"] for entry in snapshot["files"]}
            if scope == "auto" and normalize_owner(snapshot["owner"]) != "01":
                scope = "partial"
        if index_path is None:
            index_path = find_default_index(root)
        elif not index_path.is_absolute() and not index_path.absolute().is_relative_to(root):
            index_path = root / index_path
        index_path = checked_path(root, index_path.absolute().relative_to(root).as_posix())
        if allowed is not None and index_path.relative_to(root).as_posix() not in allowed:
            report.add_error("unlisted_index", "ready.json 未列入地块索引")
            return report
        report.index = str(index_path)
    except (OSError, ValueError):
        report.add_error("unsafe_path", "索引必须在交件内且不得使用链接")
        return report
    if not index_path.is_file():
        report.add_error("missing_index", "缺少全岛 128×128 地块索引", path=str(index_path))
        report.stats = {"expected_tiles": GRID_SIZE * GRID_SIZE, "actual_records": 0}
        return report
    try:
        records, index_metadata = _load_index(index_path)
        if not records or scope not in {"auto", "full", "partial"}:
            raise ValueError("空索引或未知检查范围")
    except (OSError, ValueError, RecursionError) as exc:
        report.add_error("invalid_index", f"无法读取地块索引: {exc}", path=str(index_path))
        return report

    by_coord: dict[tuple[int, int], dict[str, Any]] = {}
    by_id: dict[str, dict[str, Any]] = {}
    surfaces: dict[tuple[int, int], Surface] = {}
    owner_counts: dict[str, int] = {}
    if scope == "auto":
        scope = "full" if (index_path == root / "tiles_index.json"
                           or index_metadata.get("scope") in ("full", "island")
                           or len(records) >= GRID_SIZE ** 2) else "partial"
    dependencies_to_check = []
    tile_dirs = {}
    ocean_count = 0

    for position, raw_record in enumerate(records):
        if not isinstance(raw_record, dict):
            report.add_error("invalid_record", "索引条目必须是对象", position=position)
            continue
        record = dict(raw_record)
        if "id" not in record and "tile_id" in record:
            record["id"] = record["tile_id"]
        if "tile_id" in record and record["tile_id"] != record.get("id"):
            report.add_error("conflicting_tile_id", "id 与 tile_id 冲突", position=position)
        if "terrain" not in record:
            record["terrain"] = "ocean" if record.get("surface") == "ocean" or record.get("has_ground") is False else "ground"
        if "path" not in record:
            record["path"] = f"tiles/{record.get('id', '')}"
        tile_id = record.get("id")
        if not isinstance(tile_id, str):
            report.add_error("missing_tile_id", "索引条目缺少字符串 id", position=position)
            continue
        if tile_id in by_id:
            report.add_error("duplicate_id", "发现重复地块 ID", tile_id=tile_id, first=by_id[tile_id].get("_position"), second=position)
        record["_position"] = position
        by_id.setdefault(tile_id, record)
        parsed_id = parse_tile_id(tile_id)
        ix, iz = record.get("ix"), record.get("iz")
        if parsed_id is None:
            report.add_error("invalid_tile_id", "地块 ID 必须为 xNNN_zNNN", tile_id=tile_id)
        elif (ix, iz) != parsed_id:
            report.add_error("tile_id_coordinate_mismatch", "id 与 ix/iz 不一致", tile_id=tile_id, ix=ix, iz=iz)
        if type(ix) is not int or type(iz) is not int or not (0 <= ix < GRID_SIZE and 0 <= iz < GRID_SIZE):
            report.add_error("tile_coordinate_out_of_range", "ix/iz 必须位于 0…127", tile_id=tile_id, ix=ix, iz=iz)
            continue
        key = (ix, iz)
        if key in by_coord:
            report.add_error("duplicate_coordinate", "发现重复 ix/iz 地址", ix=ix, iz=iz, first=by_coord[key].get("_position"), second=position)
            continue
        if parsed_id != key or by_id[tile_id] is not record:
            continue
        by_coord[key] = record
        expected = expected_owner(ix, iz)
        owner = normalize_owner(record.get("owner", index_metadata.get("owner", expected)))
        if expected is None:
            report.add_error("owner_partition_error", "规范所有者分区没有唯一归属", ix=ix, iz=iz)
        elif owner != expected:
            report.add_error("owner_mismatch", f"块应归属 {expected}，实际为 {owner}", tile_id=tile_id, ix=ix, iz=iz)
        elif "owner" not in raw_record and "owner" not in index_metadata:
            report.add_warning("owner_inferred", "索引未写 owner，按规范坐标分区推导", tile_id=tile_id, owner=expected)
        if isinstance(owner, str):
            owner_counts[owner] = owner_counts.get(owner, 0) + 1

        dependencies = record.get("depends_on", [])
        if not isinstance(dependencies, list):
            report.add_error("invalid_dependencies", "depends_on 必须是数组", tile_id=tile_id)
        else:
            dependencies_to_check.extend((tile_id, dep) for dep in dependencies)

        ground = record["terrain"] == "ground"
        if record["terrain"] not in ("ground", "ocean") or (
            "has_ground" in record and record["has_ground"] is not ground
        ) or ("surface" in record and (record["surface"] == "ocean") == ground):
            report.add_error("invalid_terrain", "地形类型错误或相互矛盾", tile=tile_id)
            continue
        rel_path = record["path"]
        if not ground:
            ocean_count += 1
            if rel_path is None:
                rel_path = f"tiles/{tile_id}"
        try:
            tile_root = _tile_directory(root, index_path, rel_path)
            if not tile_root.is_dir():
                if ground:
                    report.add_error("missing_tile_directory", "地块目录不存在", tile_id=tile_id, path=rel_path)
                continue
            if tile_root in tile_dirs:
                report.add_error("duplicate_tile_path", "地块目录重复", tile_id=tile_id, first=tile_dirs[tile_root])
                continue
            tile_dirs[tile_root] = tile_id
            if ground and allowed is not None:
                required = {(tile_root / name).relative_to(root).as_posix()
                            for name in (SPEC["height_file"]["name"], "edges.json")}
                if required - allowed:
                    report.add_error("unlisted_terrain", "ready.json 未列入全部地形文件",
                                     tile_id=tile_id, missing=sorted(required - allowed))
                    continue
            surface = _validate_tile_file(record, tile_root, ix, iz, report)
            if surface:
                surfaces[key] = surface
        except (ValueError, OSError) as exc:
            report.add_error("unsafe_path" if isinstance(exc, ValueError) else "unreadable_tile",
                             str(exc), tile_id=tile_id, path=rel_path)

    for tile_id, dependency in dependencies_to_check:
        if not isinstance(dependency, str) or dependency not in by_id or dependency == tile_id:
            report.add_error("missing_dependency", "地块依赖不存在或自引用", tile_id=tile_id, dependency=dependency)

    missing = [] if scope == "partial" else [
        f"x{ix:03d}_z{iz:03d}"
        for iz in range(GRID_SIZE)
        for ix in range(GRID_SIZE)
        if (ix, iz) not in by_coord
    ]
    if missing:
        report.add_error("missing_tiles", "全岛索引存在漏块", count=len(missing), sample=missing[:16])

    seam_comparisons = validate_seams(surfaces, SPEC["gates"], report)
    report.stats.update({
        "scope": scope,
        "expected_tiles": GRID_SIZE * GRID_SIZE if scope == "full" else None,
        "ground_tiles": len(surfaces),
        "ocean_tiles": ocean_count,
        "actual_records": len(records),
        "unique_ids": len(by_id),
        "unique_coordinates": len(by_coord),
        "missing_tiles": len(missing),
        "owner_counts": owner_counts,
        "seam_comparisons": seam_comparisons,
        "height_bytes_per_tile": HEIGHT_BYTES,
    })
    coverage = "skipped" if scope == "partial" else "fail" if missing else "pass"
    report.add_check("full_grid_128x128", coverage, missing=len(missing))
    report.add_check("duplicate_ids", "pass" if not any(e["code"] == "duplicate_id" for e in report.errors) else "fail")
    report.add_check("coordinate_partition", "pass" if not any(e["code"] in {"owner_mismatch", "owner_partition_error"} for e in report.errors) else "fail")
    report.add_check("negative_floor", "pass" if local_to_tile(-4096.001, -4096.001) == (47, 47) else "fail")
    report.add_check("max_boundary_exclusion", "pass" if local_to_tile(16384, 16384) == (128, 128) else "fail")
    # 跨交件复验只保留分区边带，绝不共享一整份地形、目录或可写文件。
    if report.passed and shared_borders is not None:
        for (x, z), surface in surfaces.items():
            if x in (0, 47, 48, 79, 80) or z in (47, 48, 79, 80):
                shared_borders[x,z] = surface
    return report


def validate_coordinate_cases() -> dict[str, Any]:
    cases = [
        {"name": "southwest_inclusive", "input_xz": [-16384, -16384], "expected": [0, 0]},
        {"name": "boundary_4096", "input_xz": [-4096, -4096], "expected": [48, 48]},
        {"name": "negative_floor_1mm", "input_xz": [-4096.001, -4096.001], "expected": [47, 47]},
        {"name": "northeast_excluded", "input_xz": [16384, 16384], "expected": [128, 128]},
        {"name": "ix_iz_63", "input_xz": [63 * 256 - 16384 + 1, 63 * 256 - 16384 + 1], "expected": [63, 63]},
        {"name": "ix_iz_64", "input_xz": [64 * 256 - 16384, 64 * 256 - 16384], "expected": [64, 64]},
    ]
    results = []
    for case in cases:
        actual = list(local_to_tile(*case["input_xz"]))
        results.append({**case, "actual": actual, "passed": actual == case["expected"]})
    matrix = validate_boundary_matrix()
    round_trip = validate_world_round_trip()
    return {
        "passed": all(item["passed"] for item in results) and matrix["passed"] and round_trip["passed"],
        "cases": results,
        "boundary_matrix": matrix,
        "world_round_trip": round_trip,
    }


def validate_boundary_matrix() -> dict[str, Any]:
    """验证 63/64 交界四块，以及 60…67 的 64 块原点映射。"""
    cross_boundary = []
    for iz in (63, 64):
        for ix in (63, 64):
            x_m, z_m = tile_to_local_origin(ix, iz)
            actual = list(local_to_tile(x_m, z_m))
            cross_boundary.append({
                "ix": ix,
                "iz": iz,
                "input_xz": [x_m, z_m],
                "expected": [ix, iz],
                "actual": actual,
                "passed": actual == [ix, iz],
            })

    window = []
    for iz in range(60, 68):
        for ix in range(60, 68):
            x_m, z_m = tile_to_local_origin(ix, iz)
            actual = list(local_to_tile(x_m, z_m))
            window.append({
                "ix": ix,
                "iz": iz,
                "input_xz": [x_m, z_m],
                "expected": [ix, iz],
                "actual": actual,
                "passed": actual == [ix, iz],
            })
    return {
        "passed": all(item["passed"] for item in cross_boundary + window),
        "cross_boundary_count": len(cross_boundary),
        "window_count": len(window),
        "cross_boundary": cross_boundary,
        "window": window,
    }


def validate_world_round_trip() -> dict[str, Any]:
    """验证岛内坐标经过单次世界偏移后可以无损回到局部坐标。"""
    samples = (
        (-16384.0, -12.0, -16384.0),
        (-4096.001, 0.0, 4095.999),
        (-96.0, 64.0, 64.0),
        (0.125, 18.5, -0.875),
        (16383.999, 256.0, 16383.999),
    )
    results = []
    for sample in samples:
        world = local_to_world(*sample)
        recovered = world_to_local(*world)
        passed = all(math.isclose(a, b, rel_tol=0.0, abs_tol=1e-9) for a, b in zip(sample, recovered))
        results.append({
            "local": list(sample),
            "world": list(world),
            "recovered": list(recovered),
            "passed": passed,
        })
    return {"passed": all(item["passed"] for item in results), "samples": results}


def validate_route(points: Iterable[Iterable[float]]) -> list[dict[str, Any]]:
    results = []
    for index, point in enumerate(points):
        values = list(point)
        passed = len(values) >= 2 and all(-ISLAND_HALF_EXTENT_M <= float(value) < ISLAND_HALF_EXTENT_M for value in values[:2])
        results.append({"index": index, "point": values, "passed": passed})
    return results


def _command_validate(args: argparse.Namespace) -> int:
    report = validate_index(Path(args.root), Path(args.index) if args.index else None, scope=args.scope)
    if args.json_out:
        output = Path(args.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(report.as_dict(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report.as_dict(), ensure_ascii=False, indent=2))
    return 0 if report.passed else 1


def _command_coordinates(_: argparse.Namespace) -> int:
    result = validate_coordinate_cases()
    if getattr(_, "json_out", None):
        output = Path(_.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result["passed"] else 1


def _command_boundary_matrix(_: argparse.Namespace) -> int:
    result = {
        "boundary_matrix": validate_boundary_matrix(),
        "world_round_trip": validate_world_round_trip(),
    }
    result["passed"] = result["boundary_matrix"]["passed"] and result["world_round_trip"]["passed"]
    if getattr(_, "json_out", None):
        output = Path(_.json_out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result["passed"] else 1


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="GT-1.1 琉璃潮洲离线验收检查器")
    subparsers = parser.add_subparsers(dest="command", required=True)

    validate_parser = subparsers.add_parser("validate", help="验证全岛索引、地块文件和相邻接缝")
    validate_parser.add_argument("--root", default=".", help="交付包根目录")
    validate_parser.add_argument("--index", help="地块索引 JSON，默认 <root>/tiles_index.json")
    validate_parser.add_argument("--scope", choices=("auto", "full", "partial"), default="auto",
                                 help="全岛要求 128×128，局部只核实已声明地块")
    validate_parser.add_argument("--json-out", help="同时写出 JSON 报告")
    validate_parser.set_defaults(func=_command_validate)

    coordinates_parser = subparsers.add_parser("coordinates", help="运行坐标边界和负数 floor 正反例")
    coordinates_parser.add_argument("--json-out", help="同时写出 JSON 报告")
    coordinates_parser.set_defaults(func=_command_coordinates)
    boundary_parser = subparsers.add_parser("boundary_matrix", help="运行 63/64 四块、60…67 矩阵和世界坐标往返")
    boundary_parser.add_argument("--json-out", help="同时写出 JSON 报告")
    boundary_parser.set_defaults(func=_command_boundary_matrix)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        return int(args.func(args))
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"错误: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
