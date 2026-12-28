"""海图算法隔离试验：共享只读内存剖面，不生成或修改任何地形文件。"""
import sys
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]
try:
    import numpy as np
except ModuleNotFoundError:
    raise unittest.SkipTest("独立航道检查需要本机 NumPy")
import waterways


class InterfaceTests(unittest.TestCase):
    def setUp(self):
        # 独立测试接口算法；完整生产海图另由 test_full_voyage 验收。
        chart = self.chart = waterways.Waterways.__new__(waterways.Waterways)
        chart.kind = {(i % 128, i // 128): k for i, k in enumerate(waterways.planned_sources())}
        chart.stats = {}
        chart.grid = np.full((513, 513), 12000, dtype="<i4")
        field = np.full((257, 257), -12000, dtype="<i4")
        field.flags.writeable = False
        chart.fields = {k: field for k, s in chart.kind.items() if s != "open"}
        chart.shallow = dict.fromkeys(chart.kind, 12000)

    def change(self, tile, row, column):
        field = self.chart.fields[tile].copy()
        field[row, column] += 1
        self.chart.fields[tile] = field

    def test_partition_not_a_receipt(self):
        self.chart.interfaces()
        self.assertEqual(self.chart.stats, dict(ground_edges=527, sea_edges=31605,
                         mixed_edges=380, outer_edges=512, cross_terrain=20))

    def test_measured_neighbour_rehashed_one_mm(self):
        self.change((63, 63), 73, 256)
        with self.assertRaisesRegex(ValueError, r"相邻实测.*\(0,-183\).*73000mm.*-11999mm.*-12000mm"):
            self.chart.interfaces()

    def test_south_edge_one_mm(self):
        self.change((63, 64), 0, 127)
        with self.assertRaisesRegex(ValueError, r"相邻实测.*\(-129,0\).*127000mm.*-12000mm.*-11999mm"):
            self.chart.interfaces()

    def test_cross_region_inner_metre(self):
        self.change((48, 61), 25, 1)
        with self.assertRaisesRegex(ValueError, r"跨区内侧一米.*\(-4095,-743\)"):
            self.chart.interfaces()

    def test_open_water_interface(self):
        self.change((59, 60), 37, 0)
        with self.assertRaisesRegex(ValueError, r"实测与开放海域.*37000mm"):
            self.chart.interfaces()

    def test_turnaround_exposes_same_shoal_but_different_first_failure(self):
        field = self.chart.fields[63, 63].copy()
        field[149, 106] = -2999
        field[130, 200] = -2998
        self.chart.fields[63, 63] = field
        a, b = [-240, -128], [-10, -128]
        outward = self.chart.segment(a, b, 48, 3, measured=True)
        inward = self.chart.segment(b, a, 48, 3, measured=True)
        self.assertEqual(outward["first_failure"]["point"], [-150, -107])
        self.assertEqual(inward["first_failure"]["point"], [-56, -126])
        for result in (outward, inward):
            self.assertEqual(result["min_depth_bound_mm"], 2998)
            self.assertEqual(result["bound_location"], [-56, -126])
