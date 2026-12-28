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
        # WC、W0 等恰好落在块角上。口的宽度沿区界展开，不能投影到垂直的普通边。
        if vertical != (gx in (-16384, -4096, 4096)):
            continue
        if (gx if vertical else gz) != fixed:
            continue
        center = (gz if vertical else gx) - start
        lo, hi = max(0, center - 64), min(256, center + 64)
        if lo < hi:
            result.append({"id": "gt_gate_" + name, "offset_mm": (lo + hi) * 500,
                           "width_mm": (hi - lo) * 1000, "y_mm": 0})
    return result


def _compare_height(report, expected: bytes, actual: bytes, code: str, address, **context) -> None:
    if expected == actual:
        return
    ix, iz, edge = address
    reference = struct.unpack("<257i", expected)
    measured = struct.unpack("<257i", actual)
    faults = [i for i in range(SIDE) if reference[i] != measured[i]]
    offset = faults[0]
    inset = context.get("inset_m", 0)
    x = (ix - 64) * 256 + {"N":offset, "S":offset, "W":inset, "E":256-inset}[edge]
    z = (iz - 64) * 256 + {"W":offset, "E":offset, "N":inset, "S":256-inset}[edge]
    report.add_error(code, "高程不一致", offset_mm=offset * 1000,
                     local_xz_m=[x,z], mismatch_count=len(faults), last_offset_mm=faults[-1]*1000,
                     max_delta_mm=max(abs(reference[i]-measured[i]) for i in faults),
                     expected_mm=reference[offset], actual_mm=measured[offset], **context)


def _lane_values(items: list) -> list:
    return sorted((v["id"], v["offset_mm"], v["width_mm"], v["y_mm"]) for v in items)


def gate_coverage(surfaces: dict[tuple[int, int], Surface], gates: dict) -> dict:
    """逐裁切段核对口门记录覆盖；只收到一侧或只找到半口，不算整口到齐。"""
    expected = {name: 0 for name in gates}
    matched = expected.copy()
    gaps = []
    for name, (gx, gz) in sorted(gates.items()):
        vertical = gx in (-16384, -4096, 4096)
        fixed, center = (gx, gz) if vertical else (gz, gx)
        line = fixed // 256 + 64
        # 右端取半开区间，恰好只碰到端点的块不计入。
        for block in range((center - 64) // 256 + 64, (center + 63) // 256 + 65):
            if vertical:
                sides = [(line, block, "W")]
                if line != 0:
                    sides.append((line - 1, block, "E"))
            else:
                sides = [(block, line, "N"), (block, line - 1, "S")]
            expected[name] += 1
            missing, wrong = [], []
            for x, z, edge in sides:
                surface = surfaces.get((x, z))
                key = f"x{x:03}_z{z:03}:{edge}"
                if surface is None:
                    missing.append(key)
                    continue
                lanes = [v for v in surface.edges[edge]["waterways"] if v["id"].startswith("gt_gate_")]
                if _lane_values(lanes) != _lane_values(gate_segments(x, z, edge, gates)):
                    wrong.append(key)
            if missing or wrong:
                gaps.append({"gate": name, "missing_sides": missing, "wrong_segments": wrong})
            else:
                matched[name] += 1
    return {
        "expected_segments": sum(expected.values()), "matched_segments": sum(matched.values()),
        "complete_gates": sorted(k for k in gates if matched[k] == expected[k]),
        "incomplete_gates": sorted(k for k in gates if matched[k] != expected[k]),
        "complete": not gaps, "gaps": gaps,
    }


def _check_outlets(ix, iz, surface, gates, report):
    for side, edge in surface.edges.items():
        if side not in ("N", "E", "S", "W"):
            continue
        outer = ix == 0 and side == "W"
        actual = [v for v in edge["waterways"] if v["id"].startswith("gt_gate_")]
        reserved = [v["id"] for v in edge["roads"] if v["id"].startswith("gt_gate_")]
        info = dict(tile=surface.tile, owner=surface.owner, edge=side)
        if reserved:
            report.add_error("misplaced_gate", "通水口标识不能标在道路上", actual=reserved, **info)
        if not outer and not actual:
            continue
        expected = gate_segments(ix, iz, side, gates)
        if outer and _lane_values(actual) != _lane_values(expected):
            report.add_error("outer_gate_mismatch", "W0 单边裁切段不符", expected=expected, actual=actual, **info)
        elif not outer and (not expected or {v["id"] for v in actual} != {v["id"] for v in expected}):
            report.add_error("misplaced_gate", "通水口所在边或轴向错误", expected=expected, actual=actual, **info)


def validate_seams(surfaces: dict[tuple[int, int], Surface], gates: dict, report, *, cross_only=False) -> int:
    comparisons = cross = diagonals = 0
    for ix, iz in sorted(surfaces):
        a = surfaces[ix, iz]
        if not cross_only:
            _check_outlets(ix, iz, a, gates, report)
        # 有任一正交邻块时，共角已由两条共享边传递比较，避免同一错点报三次。
        for dx, end, start in ((1, -1, 0), (-1, 0, -1)):
            b = surfaces.get((ix + dx, iz + 1))
            if not b or (cross_only and a.owner == b.owner) or (ix + dx, iz) in surfaces or (ix, iz + 1) in surfaces:
                continue
            diagonals += 1
            expected = struct.unpack_from("<i", a.border["S"], end * 4)[0]
            actual = struct.unpack_from("<i", b.border["N"], start * 4)[0]
            if expected != actual:
                report.add_error("corner_height_mismatch", "对角地块共角高程不一致",
                                 a=a.tile, b=b.tile, owners=[a.owner, b.owner],
                                 local_xz_m=[(ix + (dx == 1) - 64) * 256, (iz - 63) * 256],
                                 expected_mm=expected, actual_mm=actual)
        for side, key, opposite in (("E", (ix + 1, iz), "W"), ("S", (ix, iz + 1), "N")):
            b = surfaces.get(key)
            if b is None or (cross_only and a.owner == b.owner):
                continue
            comparisons += 1
            context = {"a": f"{a.tile}:{side}", "b": f"{b.tile}:{opposite}", "owners": [a.owner, b.owner]}
            _compare_height(report, a.border[side], b.border[opposite], "seam_height_mismatch",
                            (ix, iz, side), **context)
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
            for surface, edge, coords in ((a, side, (ix, iz)), (b, opposite, key)):
                info = {"tile": surface.tile, "owner": surface.owner, "edge": edge}
                for inset, strip in enumerate((surface.border, surface.inner)):
                    _compare_height(report, SEABED, strip[edge], "cross_seabed_height",
                                    (*coords, edge), inset_m=inset, **info)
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
    report.stats["diagonal_only_comparisons"] = diagonals
    return comparisons
