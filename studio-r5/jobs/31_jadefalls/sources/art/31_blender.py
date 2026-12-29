"""在空白后台会话生成可编辑总样。双击母件前不需要任何插件或联网。"""
import bpy
import sys
import json
from pathlib import Path
from math import radians
from mathutils import Vector
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
craft=__import__("31_houses")
root=Path(__file__).resolve().parents[2]
dest=root/"sources"/"art"/"31_workshop.blend"
models=craft.build()
materials=["青页岩","石灰华","杉木","藤麻","錾铜","开片釉","绢灯","织布",
           "苔","陶泥","豆凝","湿石","水晶","木漆","水生叶","岩阴"]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.name="31 玉乳飞瀑 · 工艺母件"
scene.unit_settings.system="METRIC"
scene.unit_settings.scale_length=1
scene.unit_settings.length_unit="METERS"
bpy.context.preferences.filepaths.save_version=0
def material(i,name):
    ma=bpy.data.materials.new("31 "+name)
    ma.use_nodes=True
    nodes=ma.node_tree.nodes
    link=ma.node_tree.links.new
    bs=nodes.get("Principled BSDF")
    attr=nodes.new("ShaderNodeVertexColor")
    attr.layer_name="31_pigment"
    attr.location=(-550,301)
    link(attr.outputs["Color"],bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value={5:.27,6:.26,7:.37,11:.42,12:.3,13:.23,14:.38}.get(i,.79)
    bs.inputs["Metallic"].default_value=.68 if i==5 else 0
    if i==7:
        link(attr.outputs["Color"],bs.inputs["Emission Color"])
        bs.inputs["Emission Strength"].default_value=1.75
    uv=nodes.new("ShaderNodeTexCoord")
    uv.location=(-1075,-175)
    scale=nodes.new("ShaderNodeVectorMath")
    scale.operation="MULTIPLY"
    scale.inputs[1].default_value=(68,3,1) if i in (3,4) else (16,16,16)
    scale.location=(-858,-175)
    link(uv.outputs["UV" if i in (3,4) else "Object"],scale.inputs[0])
    tex=nodes.new("ShaderNodeTexNoise")
    tex.location=(-637,-175)
    link(scale.outputs[0],tex.inputs["Vector"])
    tex.inputs["Scale"].default_value=1.3
    tex.inputs["Detail"].default_value=3.6
    bump=nodes.new("ShaderNodeBump")
    bump.location=(-383,-175)
    bump.inputs["Distance"].default_value=.014 if i in (1,2,9,12) else .0035
    bump.inputs["Strength"].default_value=.42
    link(tex.outputs["Fac"],bump.inputs["Height"])
    link(bump.outputs["Normal"],bs.inputs["Normal"])
    return ma
mm=[material(i,n) for i,n in enumerate(materials,1)]
table=[]
for index,(name,data) in enumerate(models.items()):
    v=data.v
    xyz=[(x,-z,y) for x,y,z in zip(v[0::3],v[1::3],v[2::3])]
    indices=data.indices
    triangles=list(zip(indices[0::3],indices[2::3],indices[1::3]))
    mesh=bpy.data.meshes.new("31 "+name+" · 网格")
    mesh.from_pydata(xyz,[],triangles)
    assert not mesh.validate(verbose=False),name
    mesh.update(calc_edges=True)
    cols=mesh.color_attributes.new(name="31_pigment",type="BYTE_COLOR",domain="POINT")
    rgba=[n/255.0 if i%4!=3 else 1.0 for i,n in enumerate(data.color)]
    cols.data.foreach_set("color_srgb",rgba)
    uv=mesh.uv_layers.new(name="31_纵纹")
    uv.data.foreach_set("uv",[data.uv[2*x+k] for f in triangles for x in f for k in range(2)])
    for ma in mm: mesh.materials.append(ma)
    mesh.polygons.foreach_set("material_index",[data.color[4*a+3]-1 for a,_,_ in triangles])
    mesh.calc_loop_triangles()
    assert len(mesh.loop_triangles)==len(triangles)
    obj=bpy.data.objects.new("31 "+name,mesh)
    obj["制作说明"]="物体原点为装配基准，单位米。Y 轴负向为游戏正 Z。"
    obj["运行标识"]=name
    scene.collection.objects.link(obj)
    if index<25: obj.location=((index%5)*4.32,(index//5)*4.59,0)
    elif index<31: obj.location=(((index-25)%3)*12,32+((index-25)//3)*12,0)
    else: obj.location=(23,4*(index-31),0)
    bpy.context.view_layer.update()
    for axis in range(3):
        bound=max(x[axis] for x in xyz)-min(x[axis] for x in xyz)
        assert abs(bound-obj.dimensions[axis])<.0001
    assert all(f.area>0 for f in mesh.polygons),name
    table.append(dict(name=name,triangles=len(triangles),vertices=len(xyz),uv=len(uv.data),
                      size_xyz=[round(x,6) for x in obj.dimensions],
                      floor_m=round(min(q[2] for q in xyz),6)))
scene["运行转换"]="Blender (x,y,z) → Godot (x,z,-y)；三角索引翻转。"
scene["许可"]="31_jadefalls 本组原创；无外链，无贴图依赖。"
bpy.ops.wm.save_as_mainfile(filepath=str(dest),copy=True,compress=True)
bpy.ops.wm.open_mainfile(filepath=str(dest),load_ui=False)
assert len(bpy.data.objects)==len(models)
assert not bpy.data.libraries
for item in table:
    m=bpy.data.objects["31 "+item["name"]].data
    assert len(m.uv_layers[0].data)==item["uv"]
    assert len(m.color_attributes["31_pigment"].data)==item["vertices"]
    assert len(m.polygons)==item["triangles"]
report=dict(blender=bpy.app.version_string,units="m",source="31_workshop.blend",
            external_libraries=0,readback=True,models=table)
(root/"proof"/"headless"/"31_blender.json").write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf8")
print("31 | 已核验母件",len(table),"三角形",sum(k["triangles"] for k in table))
