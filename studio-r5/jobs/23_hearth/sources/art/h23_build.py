"""本区静态网格与叙事索引的唯一编译入口。"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from h23_depth import *

if __name__=='__main__':
    start_feast()
    city_floor()
    houses()
    scenic()
    g.save()
