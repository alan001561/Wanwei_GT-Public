"""校验交付回执：仅有脚本、旧哈希或半次运行都不能关闭待办。"""
import sys
import unittest
from pathlib import Path
from copy import deepcopy

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"))
sys.path.insert(0,str(ROOT/"jobs/15_audit"))
import release_gate as gate


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.doc = {"files": [{"path": "voyage/"+name+".gd","owner":"01_assembly",
                               "sha256":"d"*64,"bytes":20} for name in gate.PROBES],
                    "version":"2.2.0","tests":["res://voyage/"+name+".gd" for name in gate.PROBES],
                    "coverage":{"segments":83},"hydrography":"O"*16384,"contract":"GT-1.1","owner":"01_assembly"}
        self.report = {"checks":[{"name":name,"status":"pass"} for name in
                           sorted(gate.REQUIRED - {"godot_headless_smoke"})]}
        self.report["checks"].append({"name":"godot_headless_smoke","status":"pass","returncode":0,
            "engine_errors":[],"probes":[dict(name=k,pass_line=v,status="pass",returncode=0,engine_errors=[])
                                         for k,v in gate.PROBES.items()]})

    def test_scripts_do_not_prove_success(self):
        self.assertTrue(gate.pending(self.doc,None))
        self.assertTrue(gate.pending(self.doc,{"status":"pass"}))

    def test_real_receipt_bound_to_files_and_coverage(self):
        receipt = gate.receipt(self.doc,self.report)
        self.assertFalse(gate.pending(self.doc,receipt))
        for key in ("hydrography","coverage","files","version","tests"):
            with self.subTest(key=key):
                changed = deepcopy(self.doc)
                if key=="files":
                    changed["files"][0]["sha256"]="c"*64
                else:
                    changed[key]=None
                self.assertTrue(gate.pending(changed,receipt))
        receipt["passed"].pop(next(iter(gate.PROBES)))
        self.assertTrue(gate.pending(self.doc,receipt))

    def test_any_missing_or_failed_probe_blocks(self):
        for k in gate.PROBES:
            for change in (None,{"returncode":1},{"pass_line":"wrong"},{"engine_errors":["WARNING: shader"]},
                           {"status":"fail"},{"pass_line":gate.PROBES[k]+"1"}):
                bad=deepcopy(self.report)
                probes=bad["checks"][-1]["probes"]
                target=next(p for p in probes if p["name"]==k)
                if change is None:
                    probes.remove(target)
                else:
                    target.update(change)
                with self.subTest(probe=k,change=change),self.assertRaises(ValueError):
                    gate.receipt(self.doc,bad)

    def test_missing_or_failed_recovery_blocks(self):
        for i in range(len(self.report["checks"])):
            with self.subTest(i=i),self.assertRaises(ValueError):
                bad=deepcopy(self.report)
                bad["checks"].pop(i)
                gate.receipt(self.doc,bad)

    def test_cannot_clear_an_unrelated_pending_or_accept_duplicate_results(self):
        self.doc["pending"]=gate.pending(self.doc,None)
        self.report["checks"].append({"name":"declared_pending","status":"pending"})
        gate.receipt(self.doc,self.report)
        self.doc["pending"].append("保留单独的验收任务")
        with self.assertRaises(ValueError):
            gate.receipt(self.doc,self.report)
        self.doc["pending"].pop()
        self.report["checks"].append(self.report["checks"][0].copy())
        with self.assertRaises(ValueError):
            gate.receipt(self.doc,self.report)
