"""逐米核对 GT-1.1 高程边界。只保留边带，不把全岛高程载入内存。"""

from __future__ import annotations

import hashlib
import struct
from dataclasses import dataclass


SIDE = 257
STRIDE = SIDE * 4
SEABED = struct.pack("<i", -12000) * SIDE
DEEP_MATERIAL = hashlib.sha256(struct.pack("<I", 1) * SIDE).hexdigest()
UP_NORMAL = hashlib.sha256(struct.pack("<hhh", 0, 32767, 0) * SIDE).hexdigest()


@dataclass
class Surface:
    tile: str
    owner: str
    edges: dict
    border: dict[str, bytes]
    inner: dict[str, bytes]


def bands(raw: bytes, inset: int) -> dict[str, bytes]:
    """N/S 从西向东，W/E 从北向南，含两个角点。"""
    def row(z: int) -> bytes:
        return raw[z * STRIDE:(z + 1) * STRIDE]

    def column(x: int) -> bytes:
        return b"".join(raw[p:p + 4] for p in range(x * 4, len(raw), STRIDE))

    last = SIDE - 1 - inset
    return {"N": row(inset), "S": row(last), "W": column(inset), "E": column(last)}


def gate_segments(ix: int, iz: int, edge: str, gates: dict) -> list[dict]:
    """将 128 米通水口投到当前边。端点相触时段长为零。"""
    x, z = (ix - 64) * 256, (iz - 64) * 256
    vertical = edge in ("E", "W")
    start = z if vertical else x
    fixed = (x if vertical else z) + (256 if edge in ("E", "S") else 0)
    result = []
    for name, (gx, gz) in gates.items():
        if (gx if vertical else gz) != fixed:
            continue
        center = (gz if vertical else gx) - start
        lo, hi = max(0, center - 64), min(256, center + 64)
        if lo < hi:
            result.append({"id": "gt_gate_" + name, "offset_mm": (lo + hi) * 500,
                           "width_mm": (hi - lo) * 1000, "y_mm": 0})
    return result


def _compare_height(report, expected: bytes, actual: bytes, code: str, **context) -> None:
    if expected == actual:
        return
    offset = next(i // 4 for i, (a, b) in enumerate(zip(expected, actual)) if a != b)
    report.add_error(code, "高程不一致", offset_mm=offset * 1000,
                     expected_mm=struct.unpack_from("<i", expected, offset * 4)[0],
                     actual_mm=struct.unpack_from("<i", actual, offset * 4)[0], **context)


def _lane_values(items: list) -> list:
    return sorted((v["id"], v["offset_mm"], v["width_mm"], v["y_mm"]) for v in items)


def validate_seams(surfaces: dict[tuple[int, int], Surface], gates: dict, report) -> int:
    comparisons = cross = 0
    for (ix, iz), a in surfaces.items():
        for side, key, opposite in (("E", (ix + 1, iz), "W"), ("S", (ix, iz + 1), "N")):
            b = surfaces.get(key)
            if b is None:
                continue
            comparisons += 1
            context = {"a": f"{a.tile}:{side}", "b": f"{b.tile}:{opposite}", "owners": [a.owner, b.owner]}
            _compare_height(report, a.border[side], b.border[opposite], "seam_height_mismatch", **context)
            left, right = a.edges[side], b.edges[opposite]
            for field in ("edge_id", "material_sha256", "normal_sha256", "roads", "waterways"):
                expected, actual = left[field], right[field]
                if field in ("roads", "waterways"):
                    expected, actual = _lane_values(expected), _lane_values(actual)
                if expected != actual:
                    report.add_error("seam_mismatch", f"相邻块 {field} 不一致", field=field,
                                     expected=expected, actual=actual, **context)
            if a.owner == b.owner:
                continue
            cross += 1
            gates_here = gate_segments(ix, iz, side, gates)
            for surface, edge in ((a, side), (b, opposite)):
                info = {"tile": surface.tile, "owner": surface.owner, "edge": edge}
                for inset, strip in enumerate((surface.border, surface.inner)):
                    _compare_height(report, SEABED, strip[edge], "cross_seabed_height", inset_m=inset, **info)
                values = surface.edges[edge]
                for field, required in (("material_sha256", DEEP_MATERIAL), ("normal_sha256", UP_NORMAL)):
                    if values[field] != required:
                        report.add_error("cross_seabed_digest", "跨区深海底质或法线错误", field=field,
                                         expected=required, actual=values[field], **info)
                actual = [v for v in values["waterways"] if v["id"].startswith("gt_gate_")]
                if _lane_values(actual) != _lane_values(gates_here):
                    report.add_error("cross_gate_mismatch", "通水口裁切段不符", expected=gates_here,
                                     actual=actual, **info)
    report.stats["cross_region_comparisons"] = cross
    return comparisons
