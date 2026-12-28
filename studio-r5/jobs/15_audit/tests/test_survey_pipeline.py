"""总控可选的生产端联测。独立收件端不导入其他工作目录下的脚本。"""
import json
import os
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

BASE = Path(__file__).resolve().parents[1]
if os.environ.get("GT15_PRODUCER_TESTS") != "1":
    raise unittest.SkipTest("生产端联测未启用：仅总控在具备原 tools 和冻结测绘输入时运行")
ROOT = BASE.parents[1]
tools = ROOT / "tools"
if not all((tools / name).is_file() for name in ("atlas.py", "assemble.py", "survey_input.py")):
    raise ImportError("已请求生产端联测，但缺少 atlas.py、assemble.py 或 survey_input.py")
sys.path.insert(0, str(tools))
import atlas
import survey_input as si
import assemble
import numpy as np


class SurveyInputTests(unittest.TestCase):
    def setUp(self):
        work = TemporaryDirectory(dir=BASE)
        self.addCleanup(work.cleanup)
        self.samples = Path(work.name) / "samples"
        self.samples.mkdir()
        self.output = Path(work.name) / "survey"
        self.output.mkdir()
        (self.output / "last-good").write_bytes(b"previous build")
        self.out = patch.object(atlas, "OUT", self.output)
        self.out.start()
        self.addCleanup(self.out.stop)

    def pair(self):
        # A sloping two-tile test fixture; not part of the shipping chart.
        site_patch = patch.object(si, "sites", return_value={(60,60):"02",(61,60):"02"})
        site_patch.start()
        self.addCleanup(site_patch.stop)
        self.receipt = dict(si.signature(si.read(si.PLAN_FILE)), engine="4.8-stable (official)",samples={})
        self.field = np.arange(259, dtype="<i4")[:,None]*2+np.arange(259,dtype="<i4")[None,:]-5000
        self.record(60,self.field)
        self.record(61,self.field+256)

    def record(self,x,field):
        file = self.samples / f"02_x{x:03d}_z060.bin"
        raw = field.tobytes()
        file.write_bytes(raw)
        self.receipt["samples"][file.name] = si.digest(raw)
        (self.samples/"complete.json").write_text(json.dumps(self.receipt), encoding="utf-8")

    def rejected(self, expected):
        with self.assertRaisesRegex(ValueError,expected):
            atlas.pack(self.samples)
        self.assertEqual(list(self.output.iterdir()), [self.output/"last-good"])
        self.assertEqual((self.output/"last-good").read_bytes(),b"previous build")

    def test_missing(self):
        self.pair()
        (self.samples/"02_x061_z060.bin").unlink()
        self.rejected("缺.*x061_z060")

    def test_duplicate(self):
        self.pair()
        (self.samples/"03_x060_z060.bin").write_bytes(self.field.tobytes())
        self.rejected("重复|错误归属")

    def test_bounds(self):
        self.pair()
        self.record(128,self.field)
        self.rejected("越界")

    def test_stale(self):
        self.pair()
        self.receipt["plan"]="0"*64
        self.record(61,self.field+256)
        self.rejected("过期")

    def test_stale_extra(self):
        self.pair()
        (self.samples/"old.bin").write_bytes(self.field.tobytes())
        self.rejected("旧文件")

    def test_interrupted_sampling(self):
        self.pair()
        (self.samples/"complete.json").unlink()
        self.rejected("采样未完成")

    def test_truncated(self):
        self.pair()
        self.record(60,self.field[1:,:])
        self.rejected("字节数")

    def test_inside_corruption(self):
        self.pair()
        self.field[42,52] += 1
        (self.samples/"02_x060_z060.bin").write_bytes(self.field.tobytes())
        self.rejected("哈希")

    def test_seam_even_with_fresh_digest(self):
        self.pair()
        self.field[117,257] -= 1
        self.record(60,self.field)
        self.rejected("接缝")

    def test_halo_even_with_fresh_digest(self):
        self.pair()
        self.field[29,258] += 7
        self.record(60,self.field)
        self.rejected("接缝")

    def test_pack_write_error_preserves_old_folder(self):
        self.pair()
        def fail(stage,*_):
            (stage/"partial").write_bytes(b"incomplete")
            raise OSError("no space")
        with patch.object(atlas,"write_tiles",fail),self.assertRaisesRegex(OSError,"no space"):
            atlas.pack(self.samples)
        self.assertEqual([f.name for f in self.output.iterdir()],["last-good"])

    def test_swap_failure_restores_previous(self):
        self.pair()
        rename = Path.rename
        def fail(p,dest):
            if p.name=="candidate":
                raise OSError("locked file")
            return rename(p,dest)
        with patch.object(atlas,"ROOT",self.output.parent),patch.object(atlas,"write_tiles"),\
             patch.object(atlas,"verify"),patch.object(Path,"rename",fail),\
             self.assertRaisesRegex(OSError,"locked file"):
            atlas.pack(self.samples)
        self.assertEqual((self.output/"last-good").read_bytes(),b"previous build")

    def test_partial_assembly_rolls_back_to_previous(self):
        old = self.output/"last-good"
        created = self.output/"new"
        stale = self.output/"obsolete"
        stale.write_bytes(b"old")
        manifest = self.output/"ready.json"
        manifest.write_bytes(b"original")
        replace = assemble.os.replace
        def fail(p,dest):
            if dest==manifest:
                raise OSError("interrupted")
            return replace(p,dest)
        with patch.object(assemble,"OUT",self.output),patch.object(assemble,"ROOT",self.output.parent),\
             patch.object(assemble.os,"replace",fail),self.assertRaisesRegex(OSError,"interrupted"):
            assemble.publish({old:b"new",created:b"new"},[stale],manifest,b"changed")
        self.assertEqual(old.read_bytes(),b"previous build")
        self.assertEqual(stale.read_bytes(),b"old")
        self.assertEqual(manifest.read_bytes(),b"original")
        self.assertFalse(created.exists())

    def test_same_count_wrong_coordinates_must_fail_before_writing(self):
        # 2.0 accepted this swap because both addresses belonged to the same region.
        survey = ROOT / "jobs/01_assembly/survey"
        index = json.loads((survey / "tiles_index.json").read_bytes())
        for tile in index["tiles"]:
            if tile["terrain"] != "ground" or tile.get("source", "site") != "site":
                continue
            data = (survey / tile["path"] / "height_mm.i32").read_bytes()
            rows = [data[i:i+1028] for i in range(0, len(data), 1028)]
            raw = b"".join(r[:4] + r + r[-4:] for r in [rows[0], *rows, rows[-1]])
            (self.samples / f"{tile['owner']}_{tile['id']}.bin").write_bytes(raw)
        before = len(list(self.samples.glob("*.bin")))
        (self.samples / "02_x060_z060.bin").rename(self.samples / "02_x059_z060.bin")
        self.assertEqual(before, len(list(self.samples.glob("*.bin"))))
        with self.assertRaisesRegex(ValueError, "x059_z060|x060_z060"):
            atlas.pack(self.samples)
        self.assertEqual([p.name for p in self.output.iterdir()], ["last-good"])
