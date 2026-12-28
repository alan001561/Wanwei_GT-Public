from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]

from audit_tool import (
    expected_owner,
    local_to_tile,
    validate_boundary_matrix,
    validate_coordinate_cases,
    validate_world_round_trip,
    validate_index,
)


def write_edges(path: Path, ix: int, iz: int) -> None:
    def edge(edge_name: str, edge_id: str, order: str) -> dict:
        return {
            "edge_id": edge_id,
            "order": order,
            "material_sha256": "0" * 64,
            "normal_sha256": "1" * 64,
            "roads": [],
            "waterways": [],
        }

    data = {
        "version": 1,
        "tile_id": f"x{ix:03d}_z{iz:03d}",
        "has_ground": True,
        "origin_xz_m": [ix * 256 - 16384, iz * 256 - 16384],
        "edges": {
            "N": edge("N", f"H{ix:03d}_{iz:03d}", "x"),
            "E": edge("E", f"V{ix + 1:03d}_{iz:03d}", "z"),
            "S": edge("S", f"H{ix:03d}_{iz + 1:03d}", "x"),
            "W": edge("W", f"V{ix:03d}_{iz:03d}", "z"),
        },
    }
    path.write_text(json.dumps(data), encoding="utf-8")


def make_index(root: Path, mutate: str | None = None) -> Path:
    tiles_root = root / "tiles"
    tiles_root.mkdir()
    records = []
    for iz in range(128):
        for ix in range(128):
            tile_id = f"x{ix:03d}_z{iz:03d}"
            terrain = "ocean"
            record = {
                "id": tile_id,
                "ix": ix,
                "iz": iz,
                "owner": expected_owner(ix, iz),
                "terrain": terrain,
                "path": f"tiles/{tile_id}",
                "depends_on": [],
            }
            if mutate == "wrong_coordinate" and ix == 63 and iz == 63:
                record["ix"] = 64
            if mutate == "duplicate_id" and ix == 1 and iz == 0:
                record["id"] = "x000_z000"
            if mutate == "corrupt_bytes" and ix == 63 and iz == 63:
                record["terrain"] = "ground"
                tile_path = tiles_root / tile_id
                tile_path.mkdir()
                (tile_path / "height_mm.i32").write_bytes(b"\0" * 4)
                write_edges(tile_path / "edges.json", ix, iz)
            if mutate != "missing_block" or not (ix == 63 and iz == 63):
                records.append(record)
    index = root / "tiles_index.json"
    index.write_text(json.dumps({"version": 1, "tiles": records}), encoding="utf-8")
    return index


class AuditToolTests(unittest.TestCase):
    def test_coordinate_positive_and_negative_floor_cases(self) -> None:
        result = validate_coordinate_cases()
        self.assertTrue(result["passed"])
        self.assertEqual(local_to_tile(-4096.001, -4096.001), (47, 47))
        self.assertEqual(local_to_tile(16384, 16384), (128, 128))

    def test_boundary_matrix_covers_requested_cells(self) -> None:
        result = validate_boundary_matrix()
        self.assertTrue(result["passed"])
        self.assertEqual(result["cross_boundary_count"], 4)
        self.assertEqual(result["window_count"], 64)

    def test_local_world_round_trip(self) -> None:
        self.assertTrue(validate_world_round_trip()["passed"])

    def test_valid_complete_ocean_index_passes(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            root = Path(directory)
            index = make_index(root)
            report = validate_index(root, index)
            self.assertTrue(report.passed, report.errors[:2])
            owner_errors = [error for error in report.errors if error["code"] == "owner_mismatch"]
            self.assertEqual(owner_errors, [])
            self.assertEqual(report.stats["actual_records"], 128 * 128)

    def test_wrong_coordinate_is_detected(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            root = Path(directory)
            index = make_index(root, "wrong_coordinate")
            report = validate_index(root, index)
            self.assertTrue(report.errors)
            self.assertTrue(any(error["code"] in {"tile_id_coordinate_mismatch", "duplicate_coordinate"} for error in report.errors))

    def test_missing_block_is_detected(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            root = Path(directory)
            index = make_index(root, "missing_block")
            report = validate_index(root, index)
            self.assertTrue(any(error["code"] == "missing_tiles" for error in report.errors))

    def test_corrupt_height_bytes_are_detected(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            root = Path(directory)
            index = make_index(root, "corrupt_bytes")
            report = validate_index(root, index)
            self.assertTrue(any(error["code"] == "height_size_mismatch" for error in report.errors))

    def test_duplicate_id_is_detected(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            root = Path(directory)
            index = make_index(root, "duplicate_id")
            report = validate_index(root, index)
            self.assertTrue(any(error["code"] == "duplicate_id" for error in report.errors))


if __name__ == "__main__":
    unittest.main()
