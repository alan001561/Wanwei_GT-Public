from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
import warnings
import zipfile
from pathlib import Path
from unittest.mock import patch

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]

import audit_tool
from acceptance_batch import run_batch
from acceptance_runner import ENTRY_SCENE, godot_smoke, inspect_contract, run_acceptance, validate_ready_manifest
from build_ready import build_ready
from handoff_summary import scan_handoffs
from package_release import make_package
from restore_check import restore, verify
from r5_verify import verify_tree


def write_json(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8-sig")


class Scratch(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=BASE)
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.output = self.root / "out"


class ReadyChecks(Scratch):
    def test_engine_error_overrides_zero_exit(self):
        result = subprocess.CompletedProcess([],0,"中文场景","SCRIPT ERROR: 未加载脚本")
        with patch("acceptance_runner.subprocess.run",return_value=result) as run:
            check = godot_smoke(self.source,self.output,"godot")
        self.assertEqual(run.call_args.kwargs["encoding"],"utf-8")
        self.assertEqual(check["status"],"fail")
        self.assertEqual(check["engine_errors"],[result.stderr])

    def setUp(self):
        super().setUp()
        self.source = self.root / "jobs/03_homes/handoff/v2"
        self.source.mkdir(parents=True)
        self.ready = self.source / "ready.json"
        self.payload = self.source / "实际.txt"
        self.payload.write_bytes(b"approved")
        self.data = build_ready(self.source, "03_homes", "v2")
        self.data["pending"] = []
        write_json(self.ready, self.data)

    def test_only_declared_files_restored_and_no_overwrite(self):
        (self.source / "LICENSE-secret.md").write_bytes(b"not listed")
        result = run_acceptance(self.source, self.output, require_entry=False)
        self.assertEqual(result["status"], "pass", result)
        recovered = self.output / result["recovered_root"]
        self.assertEqual(list(recovered.iterdir()), [recovered / self.payload.name])
        self.assertEqual((recovered / self.payload.name).read_bytes(), b"approved")
        self.assertEqual(run_acceptance(self.source, self.output, require_entry=False)["status"], "fail")
        summary = scan_handoffs(self.root)
        self.assertEqual(summary["groups"][0]["licenses"], [])
        self.assertEqual(summary["summary"]["verified_bytes"], 8)

    def test_invalid_manifests_cannot_trigger_recovery_or_source_inspection(self):
        entry = self.data["files"][0]
        changes = [{"files": [dict(entry, path=path)]} for path in (
            "", ".", "..", "../x", "a/../b", "a//b", r"..\x", "C:local", "C:/outside",
            r"\\server\share", "/unix", "dir/CON.txt", "x:stream", "a./file", "READY.JSON",
            "x/.GODOT/a", "Cache/path", "dir/../bad", "tmp.log",
        )]
        changes += [{"contract": "GT-1.0"}, {"version": ".."}, {"owner": "../x"}, {"version": "X:/out"},
                    {"files": []}, {"files": [entry, entry]}, {"files": [entry, dict(entry, path="实际.TXT")]},
                    {"files": [dict(entry, bytes=True)]}, {"files": [dict(entry, sha256="0" * 64)]}]
        with patch("acceptance_runner.inspect_contract", side_effect=AssertionError("读取未通过的源件")):
            for change in changes:
                with self.subTest(change=change):
                    write_json(self.ready, self.data | change)
                    result = run_acceptance(self.source, self.output)
                    self.assertEqual(result["checks"][0]["status"], "fail")
                    self.assertFalse(self.output.exists())
        for invalid in ("[]", "{", '{"files": [], "files": []}'):
            self.ready.write_text(invalid, encoding="utf-8")
            self.assertEqual(validate_ready_manifest(self.source)["status"], "fail")

    def test_ready_same_length_corruption_and_post_copy_recheck(self):
        self.payload.write_bytes(b"corrupt!")
        self.assertEqual(scan_handoffs(self.root)["summary"]["verified_bytes"], 0)
        self.assertEqual(validate_ready_manifest(self.source)["status"], "fail")
        self.payload.write_bytes(b"approved")
        with patch("acceptance_runner.shutil.copyfileobj", side_effect=lambda src, dst: dst.write(b"corrupt!")):
            self.assertEqual(run_acceptance(self.source, self.output, require_entry=False)["status"], "fail")
        self.assertFalse((self.output / "recovered/v2").exists())

    def test_ready_package_preserves_paths_and_excludes_unlisted_files(self):
        for name in ("runtime/a.txt", "tests/note.md", "nested/manifest.json"):
            path = self.source / name
            path.parent.mkdir()
            path.write_bytes(b"data")
        write_json(self.ready, build_ready(self.source, "03_homes", "v2") | {"pending": []})
        (self.source / "unlisted.txt").write_bytes(b"hidden")
        manifest = make_package(self.source, self.output, "v2")
        restored = self.root / "recovered"
        result = restore(Path(manifest["package_root"]), restored)
        self.assertTrue(result["restored"], result)
        self.assertEqual(validate_ready_manifest(restored)["status"], "pass")
        self.assertEqual((restored / "ready.json").read_bytes(), self.ready.read_bytes())
        self.assertFalse((restored / "unlisted.txt").exists())
        self.payload.write_bytes(b"corrupt!")
        with self.assertRaises(ValueError):
            make_package(self.source, self.output, "bad")

    def test_link_outside_version_is_rejected(self):
        # 保持夹具在本测试目录，模拟跳出版本根。
        target = self.root / "other"
        target.mkdir()
        self.payload.rename(target / self.payload.name)
        link = self.source / "linked"
        try:
            link.symlink_to(target, target_is_directory=True)
        except OSError:
            if sys.platform != "win32":
                raise
            import _winapi
            _winapi.CreateJunction(str(target), str(link))
        self.data["files"][0]["path"] = f"linked/{self.payload.name}"
        write_json(self.ready, self.data)
        self.assertEqual((link / self.payload.name).read_bytes(), b"approved")
        self.assertEqual(validate_ready_manifest(self.source)["status"], "fail")
        self.assertEqual(scan_handoffs(self.root)["summary"]["verified_bytes"], 0)
        with self.assertRaises(ValueError):
            make_package(self.source, self.output, "v1")

    def test_pending_and_batch_scope(self):
        write_json(self.root / "ready.json", {})
        self.data["pending"] = ["尚待联测"]
        write_json(self.ready, self.data)
        report = run_batch(self.root)
        self.assertEqual(report["status"], "incomplete")
        self.assertEqual(report["summary"]["handoff_count"], 1)
        write_json(self.ready, self.data | {"owner": "../escape"})
        self.assertEqual(run_batch(self.root)["status"], "fail")

    def test_partial_receipt_is_not_fifteen_groups(self):
        other = self.root / "jobs/16_deep/handoff/v1"
        other.mkdir(parents=True)
        write_json(other / "ready.json", {})
        report = run_batch(self.root)
        self.assertEqual(report["status"], "incomplete")
        self.assertEqual(report["summary"]["handoff_count"], 1)
        self.assertEqual(report["coverage"]["recovered"], ["03"])
        self.assertEqual(len(report["coverage"]["missing"]), 14)
        self.assertEqual(scan_handoffs(self.root)["summary"]["handoff_count"], 1)

    def test_old_version_cannot_supply_a_broken_new_receipt(self):
        newer = self.source.parent / "v3"
        shutil.copytree(self.source, newer)
        write_json(newer / "ready.json", self.data | {"version": "v3"})
        (newer / self.payload.name).write_bytes(b"corrupt!")
        report = run_batch(self.root, join_version="v3")
        self.assertEqual(report["status"], "fail")
        self.assertEqual(report["coverage"]["recovered"], [])
        self.assertEqual(report["coverage"]["unrecoverable"], ["03"])
        self.assertEqual(report["coverage_by_version"]["v2"]["recovered"], ["03"])
        self.assertEqual(report["coverage_by_version"]["v3"]["unrecoverable"], ["03"])
        self.assertEqual(report["summary"]["handoff_count"], 2)

    def test_assembly_cannot_disable_its_entry_by_requesting_module_mode(self):
        target = self.root / "jobs/01_assembly/handoff/v2"
        target.mkdir(parents=True)
        (target / "note.md").write_bytes(b"no project")
        write_json(target / "ready.json", build_ready(target, "01_assembly", "v2") | {"pending": []})
        result = run_acceptance(target, self.output, require_entry=False)
        self.assertEqual(result["status"], "fail")
        self.assertTrue(result["entry_required"])
        self.assertIn("entry_scene", [c["name"] for c in result["checks"] if c["status"] == "fail"])

    def test_undeclared_ground_data_cannot_mask_missing_tile(self):
        write_json(self.source / "tiles_index.json", {"tiles": [
            {"id": "x063_z063", "ix": 63, "iz": 63, "terrain": "ground"}
        ]})
        data = build_ready(self.source, "03_homes", "v2")
        write_json(self.ready, data)
        hidden = self.source / "tiles/x063_z063"
        hidden.mkdir(parents=True)
        (hidden / "height_mm.i32").write_bytes(bytes(264196))
        result = run_acceptance(self.source, self.output, require_entry=False)
        self.assertEqual(result["status"], "fail")
        terrain = next(c for c in result["checks"] if c["name"] == "terrain")
        self.assertIn("missing_tile_directory", [e["code"] for e in terrain["result"]["errors"]])

    def test_surface_owner_without_index_or_ground_fails(self):
        source = self.root / "owner"
        source.mkdir()
        (source / "note.md").write_bytes(b"no ground")
        for version in ("missing", "ocean"):
            if version == "ocean":
                write_json(source / "tiles_index.json", {"tiles": [
                    {"id": "x063_z063", "ix": 63, "iz": 63, "terrain": "ocean"}
                ]})
            write_json(source / "ready.json", build_ready(source, "02_port", version))
            result = run_acceptance(source, self.output, require_entry=False)
            self.assertEqual(result["status"], "fail")
            terrain = next(c for c in result["checks"] if c["name"] == "terrain")
            self.assertIn("missing_ground", {e["code"] for e in terrain["result"]["errors"]})

    def test_anchor_duplicates_within_one_version_and_local_bounds(self):
        anchor = {"id": "gt_home", "kind": "door", "position": [-16384, 12.5, 16383.999]}
        write_json(self.source / "anchors.json", [anchor])
        for output, position in (("first", None), ("second", [0, 0, 16384])):
            if position is not None:
                write_json(self.source / "anchor_index.json", {"anchors": [dict(anchor, position=position)]})
            write_json(self.ready, build_ready(self.source, "03_homes", "v2") | {"pending": []})
            result = run_acceptance(self.source, self.output / output, require_entry=False)
            check = next(c for c in result["checks"] if c["name"] == "anchor_ids")
            if position is None:
                self.assertEqual(result["status"], "pass")
            else:
                self.assertEqual(result["status"], "fail")
                self.assertEqual({e["code"] for e in check["errors"]}, {"duplicate_id", "invalid_anchor_position"})

    def test_only_verified_same_version_module_anchors_are_joined(self):
        for owner in ("03_homes", "04_market"):
            for version in ("v2", "v3"):
                root = self.root / "jobs" / owner / "handoff" / version
                root.mkdir(parents=True, exist_ok=True)
                key = "dock" if owner == "03_homes" or version == "v3" else "stove"
                write_json(root / "anchors.json", [{"id": key, "kind": "dock", "position": [-96, 5, 64]}])
                write_json(root / "ready.json", build_ready(root, owner, version) | {"pending": []})
        self.assertNotIn("joined_anchors", run_batch(self.root))
        stable = run_batch(self.root, join_version="v2")["joined_anchors"]
        self.assertEqual((stable["status"], stable["unique_ids"]), ("pass", 2))
        collision = run_batch(self.root, join_version="v3")
        self.assertEqual(collision["status"], "fail")
        self.assertEqual(collision["summary"]["pass"], 4)
        error = collision["joined_anchors"]["errors"][0]
        self.assertEqual((error["code"], error["id"]), ("duplicate_id", "dock"))
        self.assertEqual(error["first"], "03_homes/anchors.json#0")
        self.assertEqual(error["second"], "04_market/anchors.json#0")
        (self.root / "jobs/04_market/handoff/v3/anchors.json").write_bytes(b"[]")
        rejected = run_batch(self.root, join_version="v3")["joined_anchors"]
        self.assertEqual(rejected["status"], "incomplete")
        self.assertEqual(rejected["errors"], [])

    def test_root_methods_and_direct_markers_only(self):
        project = audit_tool.MODULE_DIR / "project"
        module = project / "districts/glass_tide/modules/15_audit"
        entry = self.source / ENTRY_SCENE
        entry.parent.mkdir(parents=True)
        shutil.copytree(module, entry.parent / "modules/15_audit")
        scene = (module / "module.tscn").read_text(encoding="utf-8")
        scene += "".join(f'\n[node name="{name}" type="Marker3D" parent="."]\n'
                         for name in ("Dock", "Spawn", "Summit"))
        entry.write_text(scene, encoding="utf-8")
        checks = inspect_contract(self.source)
        self.assertEqual(len(checks), 10)
        self.assertTrue(all(c["status"] == "pass" for c in checks), checks)
        scene = scene.replace('parent="."', 'parent="Child"', 1)
        entry.write_text(scene.replace("module.gd", "missing.gd"), encoding="utf-8")
        failures = [c["name"] for c in inspect_contract(self.source) if c["status"] == "fail"]
        self.assertIn("marker_Dock", failures)
        self.assertEqual(len(failures), 7)


class ArchiveChecks(Scratch):
    def setUp(self):
        super().setUp()
        self.source = self.root / "src"
        self.source.mkdir()
        self.target = self.root / "restored"
        self.data = b"checked"
        (self.source / "run.py").write_bytes(self.data)

    def package(self, limit=1024 * 1024):
        manifest = make_package(self.source, self.output, "v1", max_bytes=limit)
        folder = Path(manifest.pop("package_root"))
        return folder, manifest

    def test_complete_tree_detects_extra_cache_missing_and_changed_members(self):
        folder, manifest = self.package()
        self.assertTrue(restore(folder, self.target)["restored"])
        self.assertEqual(verify_tree(self.target, manifest["files"]), 1)
        item = self.target / "source/run.py"
        extra = self.target / "unlisted.tmp"
        extra.write_bytes(self.data)
        with self.assertRaisesRegex(ValueError, "多出.*unlisted.tmp"):
            verify_tree(self.target, manifest["files"])
        extra.rename(self.root / "cache.tmp")
        item.write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            verify_tree(self.target, manifest["files"])
        item.rename(self.root / "held.py")
        with self.assertRaisesRegex(ValueError, "缺少.*run.py"):
            verify_tree(self.target, manifest["files"])

    def test_isolated_restore_and_coordinate_command(self):
        # 不依赖源码、当前工作目录、用户 site 或 PYTHONPATH。
        for path in audit_tool.MODULE_DIR.iterdir():
            if path.suffix == ".py" or path.name in ("world_spec.json", "LICENSES.md"):
                shutil.copyfile(path, self.source / path.name)
        folder, manifest = self.package()
        self.assertIn("runtime/world_spec.json", {e["path"] for e in manifest["files"]})
        self.source.rename(self.root / "unavailable")
        for script, args in (
            (folder / "restore_check.py", ["--package", folder, "--restore-to", self.target]),
            (self.target / "runtime/seam_check.py", ["coordinates"]),
        ):
            proc = subprocess.run([sys.executable, "-B", "-E", "-s", script, *args], cwd=self.root,
                                  capture_output=True, timeout=20)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            report = json.loads(proc.stdout)
            self.assertTrue(report.get("passed", report.get("restored")))
        with self.assertRaises(FileExistsError):
            restore(folder, self.target)
        self.assertTrue((self.target / "runtime/waterways.py").is_file())

    def test_verified_outer_zip_cannot_hide_stale_inner_ready(self):
        write_json(self.source / "ready.json", build_ready(self.source, "15_audit", "v1"))
        folder, manifest = self.package()
        name, meta = next(iter(manifest["volume_files"].items()))
        volume = folder / "volumes" / name
        with zipfile.ZipFile(volume) as archive:
            payloads = {p: archive.read(p) for p in archive.namelist()}
        payloads["source/run.py"] = b"changed"
        with zipfile.ZipFile(volume, "w") as archive:
            for entry in manifest["files"]:
                payload = payloads[entry["path"]]
                archive.writestr(entry["path"], payload)
                entry.update(bytes=len(payload), sha256=hashlib.sha256(payload).hexdigest())
        meta.update(bytes=volume.stat().st_size, sha256=hashlib.sha256(volume.read_bytes()).hexdigest())
        write_json(folder / "manifest.json", manifest)
        self.assertFalse(restore(folder, self.target)["restored"])
        self.assertFalse(self.target.exists())
        self.assertEqual(verify(folder)["status"], "fail")

    def test_snapshot_cannot_be_relabelled_as_plain_source(self):
        write_json(self.source / "ready.json", build_ready(self.source, "15_audit", "v1"))
        folder, manifest = self.package()
        for flag in (False, None):
            with self.subTest(flag=flag):
                altered = dict(manifest)
                if flag is None:
                    del altered["ready_snapshot"]
                else:
                    altered["ready_snapshot"] = flag
                write_json(folder / "manifest.json", altered)
                self.assertEqual(verify(folder)["status"], "fail")
                self.assertFalse(restore(folder, self.target)["restored"])
                self.assertFalse(self.target.exists())

    def test_restoring_to_foreign_handoff_does_not_commit(self):
        write_json(self.source / "ready.json", build_ready(self.source, "15_audit", "v1"))
        folder, _ = self.package()
        for owner, version in (("14_other", "v1"), ("15_audit", "v2")):
            with self.subTest(owner=owner, version=version):
                target = self.root / owner / "handoff" / version
                self.assertFalse(restore(folder, target)["restored"])
                self.assertFalse(target.exists())
        target = self.root / "15_audit/handoff/v1"
        self.assertTrue(restore(folder, target)["restored"])
        self.assertEqual(validate_ready_manifest(target)["status"], "pass")

    def test_split_reproducible_and_filtered(self):
        for name in ("run2.py", "说明.md", "tests/a.txt", ".GoDoT/cache", "handoff/v/file", "photos/a"):
            path = self.source / name
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes(self.data)
        folder, manifest = self.package(190)
        self.assertEqual(len(manifest["volume_files"]), 4)
        self.assertTrue(all(v["bytes"] <= 190 for v in manifest["volumes"]))
        other = make_package(self.source, self.root / "out2", "v1", max_bytes=190)
        self.assertEqual(other["volume_files"], manifest["volume_files"])
        self.assertTrue(restore(folder, self.target)["restored"])
        self.assertEqual((self.target / "source/说明.md").read_bytes(), self.data)
        with self.assertRaises(FileExistsError):
            self.package()

    def test_invalid_version_collision_and_too_small_do_not_publish(self):
        with self.assertRaises(ValueError):
            make_package(self.source, self.output, "../v2")
        with self.assertRaises(ValueError):
            self.package(40)
        (self.source / "source").mkdir()
        (self.source / "source/run.py").write_bytes(b"different")
        with self.assertRaises(ValueError):
            self.package()
        self.assertFalse((self.output / "15_audit_v1").exists())

    def test_empty_manifest_unlisted_volume_missing_volume_and_corruption(self):
        folder, manifest = self.package()
        name = next(iter(manifest["volume_files"]))
        volume = folder / "volumes" / name
        path = folder / "manifest.json"
        for broken in ({}, [], manifest | {"files": []}, manifest | {"volume_files": {}, "volumes": []},
                       manifest | {"volume_files": {"../outside.zip": manifest["volumes"][0]}},
                       manifest | {"files": manifest["files"] * 2}):
            write_json(path, broken)
            self.assertEqual(verify(folder)["status"], "fail")
        write_json(path, manifest)
        extra = volume.with_name("extra.zip")
        shutil.copyfile(volume, extra)
        self.assertFalse(restore(folder, self.target)["restored"])
        extra.rename(self.root / "saved.zip")
        volume.rename(self.root / "held.zip")
        self.assertEqual(verify(folder)["status"], "fail")
        volume.write_bytes(b"not a zip")
        self.assertFalse(restore(folder, self.target)["restored"])
        self.assertFalse(self.target.exists())

    def test_rehashed_zip_with_extra_duplicate_unsafe_or_changed_members(self):
        folder, manifest = self.package()
        name, meta = next(iter(manifest["volume_files"].items()))
        volume = folder / "volumes" / name
        expected = meta["files"][0]
        for members in ([], [expected, expected], ["../escape"], [expected, "source/extra"], [expected]):
            with self.subTest(members=members), warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                with zipfile.ZipFile(volume, "w") as archive:
                    for member in members:
                        archive.writestr(member, b"changed" if members == [expected] else self.data)
                meta.update(bytes=volume.stat().st_size, sha256=hashlib.sha256(volume.read_bytes()).hexdigest())
                write_json(folder / "manifest.json", manifest)
                self.assertEqual(verify(folder)["status"], "fail")
                self.assertFalse(restore(folder, self.target)["restored"])
                self.assertFalse(self.target.exists())
                self.assertFalse((self.root / "escape").exists())
