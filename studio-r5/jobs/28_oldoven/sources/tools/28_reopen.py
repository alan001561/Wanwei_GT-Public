"""在总控的隔离副本中只读核验清理过目录历史的母件，不渲染。"""
from pathlib import Path
import bpy
import json

studio=Path(__file__).resolve().parents[1]/"studio"
catalogue=json.loads((studio/"28_forms.json").read_text(encoding="utf-8"))
bpy.ops.wm.open_mainfile(filepath=str(studio/"28_oven.blend"),load_ui=False)
assert bpy.context.scene.unit_settings.system=="METRIC"
assert bpy.context.scene.unit_settings.scale_length==1.0
objects={obj["28 标识"]:obj for obj in bpy.data.objects}
assert len(objects)==len(catalogue)==69
for entry in catalogue:
    obj=objects["28_"+entry["key"]]
    mesh=obj.data
    assert obj["28 SHA256"]==entry["sha256"]
    assert len(mesh.polygons)==entry["triangles"]
    assert len(mesh.uv_layers)==2 and mesh.has_custom_normals
    assert mesh.color_attributes["28_sRGB"] and len(mesh.materials)>0
assert not bpy.data.libraries and not any(item.filepath for item in bpy.data.images)
print("28 交付母件回读通过",bpy.app.version_string,len(objects),"件")
