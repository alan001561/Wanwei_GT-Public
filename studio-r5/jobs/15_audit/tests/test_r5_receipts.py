"""仅用隔离协议样本验收 01–15 组的传输链，不计作任何组的正式收件。"""
import json
import random
import sys
import tempfile
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]

from acceptance_batch import run_batch
from acceptance_runner import copy_read_only
from build_ready import build_ready
from delivery_io import read_ready, sha256_file
from package_release import make_package
from restore_check import restore


def exercise(root: Path) -> dict:
    evidence = {"kind": "isolated_transport_fixture", "formal_receipts": 0, "groups": []}
    jobs = root / "source/jobs"
    for n in range(1, 16):
        owner = f"{n:02}_fixture"
        source = jobs / owner / "handoff/r5"
        source.mkdir(parents=True)
        # 同名、同版本、不同内容，不能靠文件名或同尺寸判断两份交件相同。
        payload = source / "receipt.txt"
        # 固定种子产生不可过度压缩的测试正文，强制清单与正文分卷。
        payload.write_bytes(f"{owner} GT-1.1\n{random.Random(n).randbytes(512).hex()}".encode())
        ready = build_ready(source, owner, "r5")
        (source / "ready.json").write_text(json.dumps(ready), encoding="utf-8")
        (source / "unlisted.tmp").write_bytes(b"not part of the receipt")
        package = make_package(source, root / "packages" / owner, "r5", max_bytes=1024)
        recovered = root / "restored" / owner / "handoff/r5"
        package_root = Path(package["package_root"])
        if n == 8:
            last = package_root / "volumes" / list(package["volume_files"])[-1]
            intact = last.read_bytes()
            last.write_bytes(intact[:-1] + bytes([intact[-1] ^ 1]))
            attempt = restore(package_root, recovered)
            evidence["damaged_final_volume"] = {
                "owner": owner, "volumes": [v["status"] for v in attempt["volumes"]],
                "restored": attempt["restored"], "committed": recovered.exists(),
            }
            last.write_bytes(intact)
        result = restore(package_root, recovered)
        if not result["restored"] or read_ready(recovered) != ready:
            raise AssertionError((owner, result))
        readonly = root / "readonly" / owner
        copy_read_only(recovered, readonly)
        if sorted(p.name for p in readonly.iterdir()) != ["receipt.txt"]:
            raise AssertionError(f"{owner} 出现清单外文件")
        evidence["groups"].append({"owner": owner, "volumes": len(result["volumes"]),
                                   "source": sha256_file(payload), "copy": sha256_file(readonly / payload.name)})
    batch = root / "restored"
    evidence["intact"] = run_batch(batch)["coverage"]
    broken = batch / "08_fixture/handoff/r5/receipt.txt"
    original = broken.read_bytes()
    broken.write_bytes(b"X" + original[1:])
    evidence["corrupt"] = run_batch(batch)["coverage"]
    broken.write_bytes(original)
    retry = run_batch(batch)
    evidence["retry"] = retry["coverage"]
    evidence["acceptance"] = retry["status"]
    return evidence


class ReceiptTests(unittest.TestCase):
    def test_independent_restore_and_retry(self):
        with tempfile.TemporaryDirectory(dir=BASE) as temp:
            evidence = exercise(Path(temp))
        self.assertEqual(len({p["source"] for p in evidence["groups"]}), 15)
        self.assertEqual([p["volumes"] for p in evidence["groups"]], [2] * 15)
        self.assertEqual(evidence["damaged_final_volume"], {
            "owner": "08_fixture", "volumes": ["pass", "fail"],
            "restored": False, "committed": False,
        })
        self.assertTrue(all(p["source"] == p["copy"] for p in evidence["groups"]))
        self.assertEqual(len(evidence["intact"]["recovered"]), 15)
        self.assertEqual(evidence["corrupt"]["unrecoverable"], ["08"])
        self.assertEqual(len(evidence["corrupt"]["recovered"]), 14)
        self.assertEqual(evidence["retry"], evidence["intact"])
        # 纯协议数据没有地形与总装入口，不能得到成品通过状态。
        self.assertEqual(evidence["acceptance"], "fail")
        print(json.dumps(evidence, ensure_ascii=False))
