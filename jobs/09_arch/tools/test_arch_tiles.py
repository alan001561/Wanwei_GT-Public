"""Run from the gt2 root with python -B -X utf8 jobs/09_arch/tools/test_arch_tiles.py -v."""
import io
import json
import shutil
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

import arch_tiles as arch


class ArchTilesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        arch.WORK.mkdir(parents=True, exist_ok=True)
        scratch = tempfile.TemporaryDirectory(dir=arch.WORK)
        cls.addClassCleanup(scratch.cleanup)
        cls.root = Path(scratch.name)
        cls.good = cls.root / "good"
        arch.generate(cls.good, arch.find_godot())

    def setUp(self):
        self.tiles = self.root / self._testMethodName
        shutil.copytree(self.good, self.tiles)

    def test_all_bytes_against_assembly(self):
        reference = Path(__file__).resolve().parents[2] / "01_assembly/survey/tiles"
        names = {"x103_z065", "x103_z066", "x104_z065", "x104_z066"}
        self.assertEqual({p.name for p in self.tiles.iterdir()}, names)
        for name in sorted(names):
            for filename in ("height_mm.i32", "edges.json"):
                with self.subTest(tile=name, file=filename):
                    actual = (self.tiles / name / filename).read_bytes()
                    expected = (reference / name / filename).read_bytes()
                    self.assertTrue(actual == expected, f"{name}/{filename} differs")

    def test_wrong_coordinate_same_count(self):
        (self.tiles / "x103_z065").rename(self.tiles / "x102_z065")
        with self.assertRaisesRegex(ValueError, "x102_z065"):
            arch.verify(self.tiles, self.good)

    def test_missing_tile(self):
        (self.tiles / "x104_z066").rename(self.root / "missing")
        with self.assertRaisesRegex(ValueError, "x104_z066"):
            arch.verify(self.tiles, self.good)

    def test_old_world_offset_in_actual_sampler(self):
        shifted = {(ix, iz): (ix * 256, iz * 256) for ix, iz in arch.ORIGINS}
        destination = self.root / "shifted"
        with patch.dict(arch.ORIGINS, shifted), redirect_stdout(io.StringIO()) as log:
            with self.assertRaisesRegex(RuntimeError, "check_arch.gd"):
                arch.generate(destination, arch.find_godot())
        self.assertIn("09_arch survey: PASS", log.getvalue())
        self.assertRegex(log.getvalue(), r"09_x\d+_z\d+\.bin local .* mm=-?\d+ expected=-?\d+")
        self.assertFalse(destination.exists())

    def test_wrong_metadata_origin(self):
        path = self.tiles / "x103_z065/edges.json"
        record = json.loads(path.read_bytes())
        record["origin_xz_m"] = [103 * 256, 65 * 256]
        path.write_text(json.dumps(record), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "origin_xz_m"):
            arch.verify(self.tiles, self.good)

    def test_wrong_tile_under_correct_name(self):
        shutil.copyfile(self.tiles / "x104_z066/height_mm.i32", self.tiles / "x103_z065/height_mm.i32")
        with self.assertRaisesRegex(ValueError, "x103_z065"):
            arch.verify(self.tiles, self.good)

    def test_height_corruption(self):
        path = self.tiles / "x104_z066/height_mm.i32"
        original = path.read_bytes()
        for offset in (0, (93 * 257 + 71) * 4, len(original) - 1):
            with self.subTest(offset=offset):
                data = bytearray(original)
                data[offset] ^= 1
                path.write_bytes(data)
                with self.assertRaisesRegex(ValueError, "x104_z066"):
                    arch.verify(self.tiles, self.good)
        path.write_bytes(original[:-1])
        with self.assertRaisesRegex(ValueError, "x104_z066"):
            arch.verify(self.tiles, self.good)

    def test_damaged_shared_edge(self):
        path = self.tiles / "x103_z065/edges.json"
        record = json.loads(path.read_bytes())
        record["edges"]["E"]["normal_sha256"] = "0" * 64
        path.write_text(json.dumps(record), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "x103_z065"):
            arch.verify(self.tiles)

    def test_missing_outer_edge(self):
        path = self.tiles / "x104_z066/edges.json"
        record = json.loads(path.read_bytes())
        del record["edges"]["S"]
        path.write_text(json.dumps(record), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "x104_z066"):
            arch.verify(self.tiles)

    def test_one_mm_seam_break_without_reference(self):
        path = self.tiles / "x104_z065/height_mm.i32"
        data = bytearray(path.read_bytes())
        data[127 * 257 * 4] ^= 1
        path.write_bytes(data)
        with self.assertRaisesRegex(ValueError, "x103_z065 E / x104_z065 W"):
            arch.verify(self.tiles)

    def test_duplicate_or_wrong_raw_source(self):
        samples = self.root / "raw"
        samples.mkdir()
        for tile in self.tiles.iterdir():
            (samples / f"09_{tile.name}.bin").touch()
        (samples / "10_x104_z065.bin").touch()
        with self.assertRaisesRegex(ValueError, "10_x104_z065.bin"):
            arch.pack(samples, self.tiles)
        (samples / "09_x104_z065.bin").rename(self.root / "omitted.bin")
        with self.assertRaisesRegex(ValueError, "09_x104_z065.bin"):
            arch.pack(samples, self.tiles)

    def test_output_must_be_isolated(self):
        with self.assertRaisesRegex(ValueError, "new directory"):
            arch.generate(arch.JOB / "tiles" / "should-not-exist", "unused")

    def test_failed_export_preserves_previous(self):
        def interrupted(project, godot):
            (project / "09_x103_z065.bin").write_bytes(b"incomplete")
            raise RuntimeError("interrupted")

        out = self.root / "partial"
        with patch.object(arch, "sample", interrupted):
            with self.assertRaisesRegex(RuntimeError, "interrupted"):
                arch.generate(out, "unused")
            with self.assertRaises(FileExistsError):
                arch.generate(self.tiles, "unused")
        self.assertFalse(out.exists())
        arch.verify(self.tiles, self.good)


if __name__ == "__main__":
    unittest.main()
