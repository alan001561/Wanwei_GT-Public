"""Prepare near and distant vegetation from the verified Poly Haven workspace."""
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
from quayside import convert
from crown import crown


def key(*ends):
    return lambda name:name.endswith(ends)


convert("shrub_03","Shrub",key("_a","_b"),1900)
convert("shrub_sorrel_01","Sorrel",key("_a","_c"))
convert("flower_empodium","Sunray",key("_a_LOD0","_e_LOD0"),760)
convert("flower_gazania","Treasure",key("_a_LOD0","_d_LOD0"),780)
convert("grass_bermuda_01","Tuft",key("_medium_a","_medium_e","_small_b"),340)
convert("pine_sapling_small","Pine",key("_b"),7800)
convert("fir_sapling","Fir",key("_a"),7200)
convert("island_tree_01","Canopy",key("_LOD0"),process=crown)
convert("island_tree_01","Copse",key("_LOD0"),process=crown)
