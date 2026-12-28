from __future__ import annotations

import hashlib
import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]

from audit_tool import expected_edge_id, expected_owner, validate_index
from build_ready import build_ready
from acceptance_batch import run_batch


class TerrainRegression(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=BASE)
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.index = self.root / "tiles/index.json"
        self.index.parent.mkdir()
        self.records = []

    def tile(self, x, z, *, depth=235, seabed=False):
        tile = f"x{x:03}_z{z:03}"
        folder = self.root / "tiles" / tile
        folder.mkdir()
        (folder / "height_mm.i32").write_bytes(struct.pack("<i", depth) * 257 ** 2)
        self.records.append({"tile_id": tile, "ix": x, "iz": z, "owner": expected_owner(x, z) + "_local",
                             "path": tile, "surface": "ground"})
        material = hashlib.sha256(struct.pack("<I", 1 if seabed else 15) * 257).hexdigest()
        normal = hashlib.sha256(struct.pack("<hhh", 0, 32767, 0) * 257).hexdigest()
        edges = {side: {
            "edge_id": expected_edge_id(x, z, side), "order": "+X" if side in "NS" else "positive_z",
            "material_sha256": material, "normal_sha256": normal, "roads": [], "waterways": []
        } for side in "NESW"}
        data = {"version": 1, "tile_id": tile, "has_ground": True, "edges": edges,
                "origin_xz_m": [x * 256 - 16384, z * 256 - 16384]}
        (folder / "edges.json").write_text(json.dumps(data), encoding="utf-8-sig")
        return folder

    def edge(self, folder, side, **fields):
        path = folder / "edges.json"
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        data["edges"][side].update(fields)
        path.write_text(json.dumps(data), encoding="utf-8-sig")

    def height(self, folder, x, z, value):
        with (folder / "height_mm.i32").open("r+b") as handle:
            handle.seek((257 * z + x) * 4)
            handle.write(struct.pack("<i", value))

    def inspect(self, *codes):
        self.index.write_text(json.dumps({"version": 1, "tile_bounds": self.records}), encoding="utf-8-sig")
        result = validate_index(self.root)
        if not codes:
            self.assertTrue(result.passed, result.errors[:3])
        for code in codes:
            self.assertIn(code, {e["code"] for e in result.errors}, result.errors[:3])
        return result

    def test_four_then_sixty_four_real_tiles(self):
        for z in (63, 64):
            for x in (63, 64):
                self.tile(x, z)
        first = self.inspect()
        self.assertEqual(first.stats["seam_comparisons"], 4)
        self.assertEqual(first.stats["cross_region_comparisons"], 0)
        self.assertEqual(first.stats["scope"], "partial")
        for z in range(60, 68):
            for x in range(60, 68):
                if x not in (63, 64) or z not in (63, 64):
                    self.tile(x, z)
        result = self.inspect()
        self.assertEqual(result.stats["ground_tiles"], 64)
        self.assertEqual(result.stats["seam_comparisons"], 112)

    def test_one_millimeter_edge_and_corner_both_axes(self):
        a = self.tile(63, 63)
        self.tile(64, 63)
        self.tile(63, 64)
        self.height(a, 256, 73, 236)
        error = self.inspect("seam_height_mismatch").errors[0]
        self.assertEqual((error["offset_mm"], error["expected_mm"], error["actual_mm"]), (73000, 236, 235))
        self.assertEqual(error["local_xz_m"], [0, -183])
        self.height(a, 256, 182, 223)
        error = self.inspect("seam_height_mismatch").errors[0]
        self.assertEqual((error["mismatch_count"], error["max_delta_mm"], error["last_offset_mm"]),
                         (2, 12, 182000))
        self.height(a, 256, 182, 235)
        self.height(a, 256, 73, 235)
        self.height(a, 256, 256, 234)
        result = self.inspect("seam_height_mismatch")
        self.assertEqual([e["offset_mm"] for e in result.errors], [256000, 256000])

    def test_diagonal_only_sample_cannot_hide_at_corner(self):
        self.tile(63, 63)
        b = self.tile(64, 64)
        self.inspect()
        self.height(b, 0, 0, 236)
        error = self.inspect("corner_height_mismatch").errors[0]
        self.assertEqual(error["local_xz_m"], [0, 0])
        self.assertEqual((error["expected_mm"], error["actual_mm"]), (235, 236))

    def test_west_outlet_without_neighbour_and_wrong_axis(self):
        gate = {"id": "gt_gate_W0", "width_mm": 64000, "offset_mm": 224000, "y_mm": 0}
        a = self.tile(0, 59, depth=-12000, seabed=True)
        b = self.tile(0, 60, depth=-12000, seabed=True)
        self.edge(a, "W", waterways=[gate])
        self.inspect("outer_gate_mismatch")
        self.edge(b, "W", waterways=[dict(gate, offset_mm=32000)])
        self.inspect()
        self.edge(a, "S", waterways=[dict(gate, offset_mm=32000)])
        self.edge(b, "N", waterways=[dict(gate, offset_mm=32000)])
        self.inspect("misplaced_gate")

    def test_matching_illegal_gate_does_not_hide_on_normal_edge(self):
        a = self.tile(63, 63)
        b = self.tile(64, 63)
        gate = {"id": "gt_gate_WC", "width_mm": 128000, "offset_mm": 128000, "y_mm": 0}
        self.edge(a, "E", waterways=[gate])
        self.edge(b, "W", waterways=[gate])
        self.inspect("misplaced_gate")

    def test_lane_ids_are_unique_per_edge_not_across_neighbors(self):
        a = self.tile(63, 63)
        b = self.tile(64, 63)
        lane = {"id": "bridge", "offset_mm": 1234, "width_mm": 8500, "y_mm": 4500}
        river = dict(lane, id="path", offset_mm=84500)
        self.edge(a, "E", roads=[lane, river], order="ascending")
        self.edge(b, "W", roads=[river, lane], order="increasing")
        self.records[0]["depends_on"] = [self.records[1]["tile_id"]]
        self.inspect()
        self.edge(a, "E", roads=[lane, lane], order="+X")
        self.inspect("duplicate_id", "edge_order_mismatch")
        self.edge(a, "E", roads=[lane], order="+Z")
        self.inspect("seam_mismatch")

    def test_cross_region_gate_clipped_at_block_boundary(self):
        # WC 在 z=-768 恰好跨两块，各取 64 米，不能各算一整个口。
        pairs = []
        for z, offset in ((60, 224000), (61, 32000)):
            a = self.tile(47, z, depth=-12000, seabed=True)
            b = self.tile(48, z, depth=-12000, seabed=True)
            gate = {"id": "gt_gate_WC", "offset_mm": offset, "width_mm": 64000, "y_mm": 0}
            self.edge(a, "E", waterways=[gate])
            self.edge(b, "W", waterways=[gate])
            pairs.append((a, b))
        self.assertEqual(self.inspect().stats["cross_region_comparisons"], 2)
        a, b = pairs[-1]
        self.height(a, 255, 60, -11999)
        self.height(b, 1, 60, -11999)
        for folder, side in ((a, "E"), (b, "W")):
            self.edge(folder, side, waterways=[dict(gate, width_mm=128000)], material_sha256="2" * 64)
        result = self.inspect("cross_gate_mismatch", "cross_seabed_height", "cross_seabed_digest")
        coords = [e["local_xz_m"] for e in result.errors if e["code"] == "cross_seabed_height"]
        self.assertEqual(coords, [[-4097, -708], [-4095, -708]])

    def test_two_individually_valid_receipts_break_only_when_joined(self):
        # 同一 GT-1.1 位置，两个独立交件。路由名和标高分别做错，哈希同步更新。
        for x, owner in ((47, "05_celadon"), (48, "02_harbor")):
            folder = self.tile(x, 61, depth=-12000, seabed=True)
            start = self.root / "jobs" / owner / "handoff"
            for version in ("R5a", "R5b"):
                if version == "R5b" and x == 48:
                    self.height(folder, 0, 73, -11999)
                gate = {"id":"gt_gate_WC", "offset_mm":32000, "width_mm":64000,
                        "y_mm":1 if version == "R5b" and x == 48 else 0}
                self.edge(folder, "E" if x == 47 else "W", waterways=[gate])
                target = start / version
                tile_dir = target / "tiles" / folder.name
                tile_dir.mkdir(parents=True)
                for file in folder.iterdir():
                    (tile_dir / file.name).write_bytes(file.read_bytes())
                index = target / "tiles/index.json"
                index.write_text(json.dumps([self.records[-1]]), encoding="utf-8")
                data = build_ready(target, owner, version) | {"pending":[]}
                (target / "ready.json").write_text(json.dumps(data), encoding="utf-8")
        individual = run_batch(self.root)
        self.assertEqual(individual["summary"]["pass"], 4)
        for version, status in (("R5a","pass"), ("R5b","fail"), ("absent","incomplete")):
            with self.subTest(version=version):
                result = run_batch(self.root, join_version=version)
                seam = result["joined_seams"]
                self.assertEqual(seam["status"], status)
                coverage = seam["gate_coverage"]
                self.assertFalse(coverage["complete"])
                self.assertEqual(coverage["expected_segments"], 21)
                self.assertEqual(coverage["matched_segments"], int(version == "R5a"))
                self.assertIn("WC", coverage["incomplete_gates"])
                self.assertEqual(coverage["complete_gates"], [])
                if version == "R5b":
                    self.assertEqual(result["status"], "fail")
                    self.assertEqual(seam["comparisons"], 1)
                    codes = {e["code"] for e in seam["errors"]}
                    self.assertTrue({"seam_height_mismatch", "cross_gate_mismatch"} <= codes)
                    print(json.dumps(seam, ensure_ascii=False))

    def test_north_south_cross_region_and_ocean_exclusion(self):
        a = self.tile(68, 47, depth=-12000, seabed=True)
        self.records.append({"id": "x068_z048", "ix": 68, "iz": 48, "terrain": "ocean"})
        self.assertEqual(self.inspect().stats["seam_comparisons"], 0)
        self.records.pop()
        b = self.tile(68, 48, depth=-12000, seabed=True)
        gate = {"id": "gt_gate_CN", "offset_mm": 128000, "width_mm": 128000, "y_mm": 0}
        self.edge(a, "S", waterways=[gate])
        self.edge(b, "N", waterways=[gate])
        self.inspect()
        self.height(a, 19, 255, -12001)
        error = self.inspect("cross_seabed_height").errors[0]
        self.assertEqual(error["local_xz_m"], [1043, -4097])

    def test_missing_corrupt_equal_length_and_malformed_edges(self):
        folder = self.tile(63, 63)
        path = folder / "height_mm.i32"
        self.records[0]["height_sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
        self.inspect()
        self.height(folder, 140, 140, 236)
        self.inspect("height_hash_mismatch")
        path.rename(folder / "held.i32")
        (folder / "edges.json").write_text("[]", encoding="utf-8")
        self.inspect("missing_height", "invalid_edges_json")
        self.records[0]["path"] = "tiles/absent"
        self.inspect("missing_tile_directory")

    def test_invalid_fields_dependencies_and_paths(self):
        self.tile(63, 63)
        self.records[0].update(path="../other", depends_on=["x000_z000", {}], owner="10_salt")
        self.records.append(dict(self.records[0]))
        self.records.append({"id": "x128_z063", "ix": 128, "iz": 63})
        self.inspect("unsafe_path", "duplicate_id", "duplicate_coordinate", "tile_coordinate_out_of_range",
                     "missing_dependency", "owner_mismatch")

    def test_module_relative_paths_and_bad_edge_object(self):
        folder = self.tile(63, 63)
        self.index = self.root / "module/data/tile_index.json"
        self.index.parent.mkdir(parents=True)
        (self.root / "tiles").rename(self.root / "module/tiles")
        self.records[0]["path"] = "tiles/" + folder.name
        self.inspect()
        path = self.root / "module/tiles" / folder.name / "edges.json"
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        data["edges"]["N"] = None
        path.write_text(json.dumps(data), encoding="utf-8")
        self.inspect("invalid_edge")

    def test_root_named_tiles_cannot_fall_back_to_parent(self):
        folder = self.tile(63, 63)
        folder.rename(self.root / folder.name)
        self.index.write_text(json.dumps(self.records), encoding="utf-8")
        report = validate_index(self.index.parent, self.index, scope="partial")
        self.assertIn("missing_tile_directory", {e["code"] for e in report.errors})

    def test_standalone_check_respects_snapshot_and_detects_internal_byte_change(self):
        folder = self.tile(63, 63)
        self.inspect()
        ready = self.root / "ready.json"
        data = build_ready(self.root, "02_port", "v1")
        ready.write_text(json.dumps(data), encoding="utf-8")
        self.assertTrue(validate_index(self.root).passed)
        missing = [e for e in data["files"] if not e["path"].endswith("height_mm.i32")]
        ready.write_text(json.dumps(data | {"files": missing}), encoding="utf-8")
        self.assertEqual(validate_index(self.root).errors[0]["code"], "unlisted_terrain")
        ready.write_text(json.dumps(data), encoding="utf-8")
        self.height(folder, 100, 100, 236)
        self.assertEqual(validate_index(self.root).errors[0]["code"], "invalid_ready")
