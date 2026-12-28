"""Mutate only the in-memory stored shoreline, preserving the survey."""
import json
import struct
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"jobs/15_audit"))
import waterways


class CoastTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        survey=ROOT/"jobs/01_assembly/survey"
        cls.original=(survey.parent/"project/voyage/coast/shoals.bin").read_bytes()
        cls.chart=waterways.Waterways(survey)
        cls.cut=8+struct.unpack_from("<I",cls.original,4)[0]

    def test_real_coast(self):
        self.assertEqual(self.chart.check_coast(self.original)["aprons"],132)

    def test_bad_size_header_checksum_truncation_or_tail(self):
        b=self.original
        for bad in [b"",b"COA4"+b[4:], b"COA5"+b"\xff"*4, b[:-3], b+b".",
                    b[:self.cut]+bytes([b[self.cut]^1])+b[self.cut+1:]]:
            with self.subTest(size=len(bad)),self.assertRaises(ValueError):
                self.chart.check_coast(bad)

    def test_stale_index_misplaced_cells_and_wrong_ranges(self):
        for change in ("index","duplicate","x","region","source","offset","size","raw","missing"):
            meta=json.loads(self.original[8:self.cut])
            cells=meta["cells"]
            entry=next(c for c in cells if "offset" in c)
            if change=="index":
                meta["index"]="0"*64
            elif change=="duplicate":
                cells[-1]=cells[0]
            elif change=="missing":
                cells.remove(entry)
            elif change=="source":
                entry["source"]="1"*64
            else:
                entry[change]+=1
            raw=json.dumps(meta).encode()
            bad=b"COA5"+struct.pack("<I",len(raw))+raw+self.original[self.cut:]
            with self.subTest(change=change),self.assertRaises(ValueError):
                self.chart.check_coast(bad)
