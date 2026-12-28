"""GT-1.1 总装回归。只写临时副本，不读取正在发布的 play。"""
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from copy import deepcopy
from pathlib import Path
from unittest.mock import patch

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]

import acceptance_runner as runner
import audit_tool
from delivery_io import read_ready


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False), encoding="utf-8")


class _ChartCases:
    @classmethod
    def setUpClass(cls):
        global waterways
        try:
            import waterways
        except ModuleNotFoundError as exc:
            if exc.name == "numpy":
                raise unittest.SkipTest("航图算法回归依赖 NumPy") from exc
            raise
        work = tempfile.TemporaryDirectory(dir=BASE)
        cls.addClassCleanup(work.cleanup)
        cls.chart = Path(work.name) / "chart"
        cls.prepare()
        cls.index = cls.chart / "tiles_index.json"
        cls.original = cls.index.read_bytes()
        cls.routes = json.loads((cls.chart / waterways.ROUTE_PATH).read_bytes())
        cls.coverage = dict(ground=359, analytic=16025, ground_edges=527, sea_edges=31605,
                            mixed_edges=380, outer_edges=512, cross_terrain=20,
                            gates=sorted(waterways.SPEC["gates"]), segments=83, approaches=57)
        codes = dict(open="O", site="S", apron="A", channel="C", gate="G")
        cls.mask = "".join(codes[t["source"]] for t in json.loads(cls.original)["tiles"])

    @classmethod
    def prepare(cls):
        frozen = os.environ.get("GT15_CHART_READY")
        if not frozen:
            raise unittest.SkipTest("整岛航图联测待提供 GT15_CHART_READY 指向冻结的 01 版本根")
        source = Path(frozen)
        ready = read_ready(source)
        if ready["owner"].split("_")[0] != "01":
            raise ValueError("航图必须来自 01 冻结快照")
        prefix = "project/" if any(f["path"] == "project/tiles_index.json" for f in ready["files"]) else ""
        selected = []
        for f in ready["files"]:
            if not f["path"].startswith(prefix):
                continue
            rel = f["path"][len(prefix):]
            if rel.startswith("tiles/") or rel in {"tiles_index.json", "sea_lattice.i32", waterways.ROUTE_PATH}:
                selected.append(f)
        runner._copy_verified(source, cls.chart.parent / "receipt", {"files": selected})
        original = cls.chart.parent / "receipt" / prefix
        shutil.copytree(original, cls.chart, copy_function=shutil.copyfile)
        if read_ready(source) != ready:
            raise ValueError("复制期间冻结快照发生变化")
        waterways.check(cls.chart, ready=runner._project_ready(ready, source / prefix, source))

    def setUp(self):
        self.ready = self.chart / "ready.json"
        write_json(self.ready, {"coverage": self.coverage, "hydrography": self.mask})
        self.addCleanup(self.index.write_bytes, self.original)

    def test_full_chart(self):
        report = waterways.check(self.chart)
        self.assertEqual(report["stats"], self.coverage)
        self.assertEqual(set(report["routes"]), waterways.MANDATORY)
        self.assertEqual(len(report["excursions"]), 10)
        self.assertEqual(report["hydrography"]["counts"], {"O":16025,"S":96,"A":132,"C":89,"G":42})

    def test_recovered_project_cannot_downgrade_or_omit_runtime_inventory(self):
        # Recovery does not carry a physical ready.json. The in-memory, verified
        # snapshot, not a different copy on disk, must reach the waterways check.
        paths = ["project.godot", "voyage/harbor.tscn", "tiles_index.json", "sea_lattice.i32",
                 waterways.ROUTE_PATH, *(f"voyage/{name}.gd" for name in runner.VOYAGE_PROBES)]
        data = dict(owner="01_assembly", files=[{"path": p, "sha256": "0"*64} for p in paths],
                    coverage=self.coverage)
        terrain = audit_tool.AuditReport("fixture", None, stats={"ground_tiles":359})
        for change,expected in (
            ({}, "hydrography"),
            ({"owner":"13_sailing"}, "总装"),
            ({"files":data["files"][:-1]}, "sound_check.gd"),
            ({"hydrography":self.mask}, "ready.files"),
        ):
            with self.subTest(expected=expected), patch.object(audit_tool, "validate_index", return_value=terrain):
                results = runner._inspect_data(self.chart, data | change, require_entry=False)
                check = next(c for c in results if c["name"] == "waterways")
                self.assertEqual(check["status"], "fail")
                self.assertIn(expected, check["message"])

    def test_bare_survey_compatible_but_project_requires_ready(self):
        self.ready.unlink()
        self.assertEqual(waterways.check(self.chart, self.chart / waterways.ROUTE_PATH)["stats"], self.coverage)
        voyage = self.chart / "voyage"
        voyage.mkdir()
        self.addCleanup(voyage.rmdir)
        with self.assertRaisesRegex(ValueError, "ready.json"):
            waterways.check(self.chart)

    def test_ready_mask_required_and_row_major(self):
        for mask in (None, self.mask[:-1], "?" + self.mask[1:], "S" + self.mask[1:]):
            with self.subTest(mask=mask and mask[:1]):
                doc = {"coverage": self.coverage}
                if mask is not None:
                    doc["hydrography"] = mask
                write_json(self.ready, doc)
                with self.assertRaisesRegex(ValueError, "hydrography"):
                    waterways.check(self.chart)

    def test_same_count_wrong_address_order(self):
        doc = json.loads(self.original)
        tiles = doc["tiles"]
        tiles[1], tiles[2] = tiles[2], tiles[1]  # 两块均为同区开放海域
        write_json(self.index, doc)
        with self.assertRaisesRegex(ValueError, "x001_z000"):
            waterways.check(self.chart)

    def test_forged_source_even_with_matching_ready_and_unchanged_counts(self):
        doc = json.loads(self.original)
        tiles = doc["tiles"]
        a, b = [next(i for i, t in enumerate(tiles) if t["source"] == s and t["owner"] == "05")
                for s in ("channel", "apron")]
        tiles[a]["source"], tiles[b]["source"] = tiles[b]["source"], tiles[a]["source"]
        mask = list(self.mask)
        mask[a], mask[b] = mask[b], mask[a]
        write_json(self.ready, {"coverage": self.coverage, "hydrography": "".join(mask)})
        write_json(self.index, doc)
        with self.assertRaisesRegex(ValueError, "来源"):
            waterways.check(self.chart)

    def test_coverage_not_self_reported(self):
        write_json(self.ready, {"hydrography": self.mask, "coverage": dict(self.coverage, approaches=56)})
        with self.assertRaisesRegex(ValueError, "coverage"):
            waterways.check(self.chart)

    def test_missing_wrong_type_and_replaced_coverage(self):
        for coverage in (None, {}, dict(self.coverage, ground=359.0),
                         dict(self.coverage, gates=["CE"] * 13), dict(self.coverage, extra=0)):
            with self.subTest(coverage=coverage), self.assertRaisesRegex(ValueError, "coverage"):
                waterways.check_coverage({"coverage": coverage}, self.coverage)

    def test_disconnected_routes_ports_and_gates(self):
        chart = waterways.Waterways(self.chart)
        for error, change in (
            ("通水口", lambda m: m["gates"].pop()),
            ("通水口", lambda m: m["gates"][0].update(width_m=127)),
            ("航线缺失", lambda m: m["routes"].pop()),
            ("主线断开", lambda m: m["routes"][1]["points"].__setitem__(-1, [-4095,-768])),
            ("环岛行程", lambda m: m["excursions"].pop()),
            ("支线断开", lambda m: m["excursions"][1]["approach"].pop()),
            ("支线断开", lambda m: m["excursions"][5].update(trunk="CN_main")),
            ("支线断开", lambda m: m["excursions"][3].update(loop="outer_ring")),
            ("宽度不符", lambda m: m["excursions"][9].update(width_m=127)),
        ):
            manifest = deepcopy(self.routes)
            change(manifest)
            with self.subTest(error=error), self.assertRaisesRegex(ValueError, error):
                chart.routes(manifest)

    def test_site_receipt_verifies_original_samples(self):
        doc = json.loads(self.original)
        doc["survey"]["samples"]["02_x060_z060.bin"] = "0" * 64
        write_json(self.index, doc)
        with self.assertRaisesRegex(ValueError, "来源摘要.*x060_z060"):
            waterways.check(self.chart)

    def test_external_gate_half_missing(self):
        path = self.chart / "tiles/x000_z059/edges.json"
        self.addCleanup(path.write_bytes, path.read_bytes())
        edges = json.loads(path.read_bytes())
        edges["edges"]["W"]["waterways"] = []
        write_json(path, edges)
        doc = json.loads(self.original)
        doc["tiles"][59*128]["edges_sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
        write_json(self.index, doc)
        with self.assertRaisesRegex(ValueError, "通水口边记录.*W0"):
            waterways.check(self.chart)

    def test_rehashed_shoal_off_center_in_west_channel(self):
        self.shoal(-15001, -1001, 2999, "净深不足 W0_arrival.*2999")

    def test_rehashed_mainline_shoal(self):
        self.shoal(-4000, -755, 11999, "净深不足 WC_main.*11999")

    def test_rehashed_branch_shoal(self):
        self.shoal(10246, 449, 2999, "arch 近岸净深不足.*2999")

    def shoal(self, x, z, depth, expected):
        # Change an interior vertex; keep the length, index hash and edge strips valid.
        doc = json.loads(self.original)
        tile = doc["tiles"][(z // 256 + 64) * 128 + (x // 256 + 64)]
        path = self.chart / tile["path"] / "height_mm.i32"
        raw = path.read_bytes()
        self.addCleanup(path.write_bytes, raw)
        changed = bytearray(raw)
        struct.pack_into("<i", changed, 4 * ((z % 256) * 257 + x % 256), -depth)
        path.write_bytes(changed)
        tile["height_sha256"] = hashlib.sha256(changed).hexdigest()
        write_json(self.index, doc)
        with self.assertRaisesRegex(ValueError, expected):
            waterways.check(self.chart)


class ChartTests(_ChartCases, unittest.TestCase):
    """仅在指定已验证 01 快照时运行；与协议样本的结果分开记录。"""


class AnalyticChartTests(_ChartCases, unittest.TestCase):
    """解析试验场，只验证算法，不能计入真实地形和收件。"""
    @classmethod
    def prepare(cls):
        from tests.chart_fixture import make_chart
        make_chart(cls.chart)

    def test_nine_regions_all_gate_segments_then_missing_half(self):
        from acceptance_batch import run_batch
        from build_ready import build_ready
        with tempfile.TemporaryDirectory(dir=BASE) as scratch:
            jobs = Path(scratch) / "jobs"
            groups = {}
            for tile in json.loads(self.original)["tiles"]:
                if tile["source"] != "gate":
                    continue
                owner = tile["owner"] + "_fixture"
                target = jobs / owner / "handoff" / "gate_test"
                groups.setdefault(target, []).append(tile)
                shutil.copytree(self.chart / tile["path"], target / tile["path"])

            def freeze(target):
                write_json(target / "tiles_index.json", {"tiles": groups[target]})
                ready = build_ready(target, target.parents[1].name, "gate_test")
                write_json(target / "ready.json", ready | {"pending": []})

            for target in groups:
                freeze(target)
            report = run_batch(jobs, join_version="gate_test")
            self.assertEqual(report["summary"]["pass"], 9)
            self.assertEqual(report["status"], "incomplete")  # 仅九区口门数据
            joined = report["joined_seams"]
            self.assertEqual(joined["status"], "pass", joined["errors"])
            coverage = joined["gate_coverage"]
            self.assertEqual(coverage["complete_gates"], self.coverage["gates"])
            self.assertEqual(coverage["matched_segments"], 21)
            self.assertTrue(coverage["complete"])
            self.assertEqual(coverage["gaps"], [])
            target = jobs / "05_fixture/handoff/gate_test"
            groups[target] = [tile for tile in groups[target] if tile["id"] != "x000_z059"]
            (target / "tiles/x000_z059").rename(Path(scratch) / "offline")
            freeze(target)
            partial = run_batch(jobs, join_version="gate_test")["joined_seams"]
            self.assertEqual(partial["status"], "pass")  # 其余相邻边仍然一致
            loss = partial["gate_coverage"]
            self.assertEqual(loss["matched_segments"], 20)
            self.assertFalse(loss["complete"])
            self.assertEqual(loss["incomplete_gates"], ["W0"])
            self.assertEqual(loss["gaps"][0]["missing_sides"], ["x000_z059:W"])
            print(json.dumps({"kind": "gate_join_fixture", "regions": len(groups),
                              "full": coverage, "missing_half": loss}, ensure_ascii=False))


class EngineTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=BASE)
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "recovered"
        self.output = Path(temp.name) / "audit"
        (self.root / ".godot").mkdir(parents=True)
        (self.root / ".godot/old").write_bytes(b"stale")
        self.ready = {"tests": ["res://voyage/untrusted.gd", "--script", "untrusted.bat"]}
        self.passes = {
            "check": "VOYAGE PASS failures=0",
            "recovery_test": "RECOVERY PASS cases=43 failures=0",
            "journey": "JOURNEY PASS failures=0 checks=99",
            "sea_trial": "SEA TRIAL PASS metres=35000",
            "sound_check": "SOUND PASS failures=0 peak=0.55",
        }

    def test_only_fixed_scripts_after_cold_import(self):
        commands = []

        def run(command, **options):
            project = Path(command[command.index("--path") + 1])
            self.assertNotEqual(project, self.root)
            self.assertTrue(project.is_relative_to(self.output))
            self.assertFalse((project / ".godot/old").exists())
            self.assertEqual(json.loads((project / "ready.json").read_bytes()), self.ready)
            self.assertGreater(options["timeout"], 0)
            self.assertIn("--headless", command)
            if not commands:
                self.assertIn("--import", command)
                self.assertNotIn("--script", command)
                (project / ".godot").mkdir()
                commands.append("import")
                return subprocess.CompletedProcess(command, 0, "imported", "")
            self.assertTrue((project / ".godot").is_dir())
            script = command[command.index("--script") + 1]
            name = Path(script).stem
            self.assertEqual(script, f"res://voyage/{name}.gd")
            self.assertIn("--max-fps" if name == "sound_check" else "--fixed-fps", command)
            commands.append(name)
            return subprocess.CompletedProcess(command, 0, self.passes[name], "")

        with patch.object(runner.subprocess, "run", side_effect=run):
            result = runner.godot_smoke(self.root, self.output, "godot", ready=self.ready)
        self.assertEqual(commands, ["import", *self.passes])
        self.assertEqual(result["status"], "pass", result)
        self.assertFalse((self.root / "ready.json").exists())
        self.assertEqual((self.root / ".godot/old").read_bytes(), b"stale")

    def test_import_warning_stops_execution(self):
        with patch.object(runner.subprocess, "run",
                          return_value=subprocess.CompletedProcess([], 0, "WARNING: stale import", "")) as run:
            result = runner.godot_smoke(self.root, self.output, "godot", ready=self.ready)
        self.assertEqual(result["status"], "fail")
        self.assertEqual(run.call_count, 1)

    def test_missing_or_fake_pass_warning_nonzero_timeout(self):
        ok = self.passes["check"]
        for reason, failed in (
            ("missing", subprocess.CompletedProcess([], 0, "done", "")),
            ("wrong probe", subprocess.CompletedProcess([], 0, self.passes["journey"], "")),
            ("embedded", subprocess.CompletedProcess([], 0, "expected " + ok, "")),
            ("wrong count", subprocess.CompletedProcess([], 0, ok + "1", "")),
            ("warning", subprocess.CompletedProcess([], 0, ok, "WARNING: failed resource")),
            ("error", subprocess.CompletedProcess([], 0, ok, "SCRIPT ERROR: boom")),
            ("exit", subprocess.CompletedProcess([], 1, ok, "")),
            ("timeout", subprocess.TimeoutExpired(["godot"], 1, output=ok.encode())),
        ):
            calls = [subprocess.CompletedProcess([], 0, "imported", ""), failed]
            calls.extend(subprocess.CompletedProcess([], 0, line, "") for line in list(self.passes.values())[1:])
            with self.subTest(reason=reason), patch.object(runner.subprocess, "run", side_effect=calls):
                result = runner.godot_smoke(self.root, self.output, "godot", ready=self.ready)
                self.assertEqual(result["status"], "fail")
                self.assertEqual([p["status"] for p in result["probes"]], ["fail"] + ["pass"] * 4)
                if reason == "timeout":
                    self.assertTrue(result["probes"][0]["timed_out"])
