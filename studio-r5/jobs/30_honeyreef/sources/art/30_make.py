"""从本组母件生成引擎轻量几何包。无联网、无烘焙、无窗口。"""
import sys
from h30_mesh import Library
import h30_orchard as flowers
import h30_craft as craft
import h30_shelter as shelter
import h30_reef as reef
import h30_land as land

def build(name, *methods):
    if len(sys.argv)>1 and name not in sys.argv: return
    lib=Library(name)
    for method in methods: method(lib)
    lib.close()

build("flora",flowers.make)
build("craft",craft.hive,craft.kitchen)
build("shelter",shelter.make)
build("reef",reef.make)
build("land",land.make)
if len(sys.argv)==1 or "music" in sys.argv:
    import h30_music
    h30_music.make()
