"""Blender 4.5 -b --factory-startup --python-exit-code 1 -P tools/quayside.py"""
from pathlib import Path
import os
import bpy

ROOT = Path(__file__).resolve().parents[1]
LIB = ROOT/"build/poly"
OUTPUT = ROOT/"jobs/03_streets/project/districts/glass_tide/modules/03_streets/wharf"
if os.environ.get("WANWEI_WHARF_REVIEW"):
    OUTPUT = Path(os.environ["WANWEI_WHARF_REVIEW"]).resolve()
    OUTPUT.mkdir(parents=True,exist_ok=True)


def convert(source, label, keep, limit=None, process=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = LIB/source/(source+".gltf")
    bpy.ops.import_scene.gltf(filepath=str(model))
    bpy.ops.object.select_all(action="DESELECT")
    count = 0
    for obj in sorted(bpy.context.scene.objects,key=lambda ob:ob.name):
        if obj.type!="MESH" or not keep(obj.name):
            continue
        assert obj.data.materials and obj.data.uv_layers, obj.name
        obj.select_set(True)
        obj.location = (0,0,0)
        obj.name = label+str(count)
        if process:
            process(obj,model,label)
        if limit and len(obj.data.polygons)>limit:
            modifier = obj.modifiers.new("枝叶疏密","DECIMATE")
            modifier.ratio = limit / len(obj.data.polygons)
            modifier.use_collapse_triangulate = True
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        count += 1
        print("QUAY",obj.name,len(obj.data.polygons),list(obj.dimensions))
    assert count>0,source
    result = bpy.ops.export_scene.gltf(filepath=str(OUTPUT/(label+".glb")),
             export_format="GLB",use_selection=True,export_image_format="AUTO",
             export_animations=False,export_cameras=False,export_lights=False,
             export_extras=False,export_tangents=True,export_yup=True)
    assert result=={"FINISHED"}
    metadata = OUTPUT/(label+".glb.import")
    if not metadata.exists():
        metadata.write_text('[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[params]\n'
                            'gltf/embedded_image_handling=3\nanimation/import=false\n',encoding="utf-8")


if __name__=="__main__":
    assert bpy.app.background
    OUTPUT.mkdir(exist_ok=True)
    convert("barrel_03","Hoop",lambda _:True)
    convert("wooden_barrels_01","Cask",lambda s:s.endswith(("barrel01","barrel02")))
    convert("fern_02","Frond",lambda _:True)
    convert("rock_moss_set_01","Boulder",lambda _:True)
