from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]

from acceptance_runner import run_acceptance
from package_release import make_package
from restore_check import restore, verify


class AcceptanceAndPackageTests(unittest.TestCase):
    def test_missing_ready_and_entry_are_not_reported_as_pass(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            root = Path(directory) / "source"
            output = Path(directory) / "audit"
            root.mkdir()
            (root / "readme.txt").write_text("fixture", encoding="utf-8")
            report = run_acceptance(root, output)
            self.assertEqual(report["status"], "fail")
            self.assertTrue(any(item.get("name") == "ready_manifest" and item.get("status") == "fail" for item in report["checks"]))

    def test_package_and_restore_verify_hashes(self) -> None:
        with tempfile.TemporaryDirectory(dir=BASE) as directory:
            source = Path(directory) / "source"
            output = Path(directory) / "package"
            restored = Path(directory) / "restored"
            (source / "tests").mkdir(parents=True)
            (source / "runtime").mkdir()
            (source / "runtime" / "run.py").write_text("print('ok')\n", encoding="utf-8")
            (source / "tests" / "test.txt").write_text("test\n", encoding="utf-8")
            manifest = make_package(source, output, "test", max_bytes=1024 * 1024)
            package_root = Path(manifest["package_root"])
            self.assertEqual(verify(package_root)["status"], "pass")
            restored_result = restore(package_root, restored)
            self.assertTrue(restored_result["restored"])
            self.assertEqual((restored / "runtime/run.py").read_text(encoding="utf-8"), "print('ok')\n")


if __name__ == "__main__":
    unittest.main()
