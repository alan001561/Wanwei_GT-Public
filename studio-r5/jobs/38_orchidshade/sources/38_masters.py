"""Blender 4.5 后台运行。按需在 sys.argv -- 之后指定母件，可从任意运行网格恢复可编辑母件。"""
import bpy,sys,os,json,math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from orchard_geometry import OUT,ROOT,decode
from mathutils import Vector

catalog={}
for name in ("38_botany.json","38_craft.json"):
    catalog.update(json.loads((OUT/name).read_text(encoding="utf8")))
masters=["tree02","fruit0","flower0","shop0","scaffold","wash","cut","knife","sun","plate","hamper","pouch"]
custom=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
garden=custom==["horticulture"]
if custom and not garden:masters=custom
assert all(label+"_0" in catalog for label in masters)
output=ROOT/"sources"/("38_果树园艺册.blend" if garden else "38_母件.blend" if not custom else "38_追加母件.blend")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.use_file_compression=True

def material(label):
    if "38_"+label in bpy.data.materials:return bpy.data.materials["38_"+label]
    mat=bpy.data.materials.new("38_"+label)
    mat.use_nodes=True
    nt=mat.node_tree
    bsdf=nt.nodes.get('Principled BSDF')
    def tex(key,normal=False):
        path=OUT.parent/"tile"/("38_"+key+("_n" if normal else "")+".png")
        node=nt.nodes.new('ShaderNodeTexImage')
        node.image=bpy.data.images.load(str(path),check_existing=True)
        node.image.filepath="//"+os.path.relpath(path,output.parent).replace("\\","/")
        node.image.colorspace_settings.name='Non-Color' if normal else 'sRGB'
        node.location=(-1050,160 if not normal else -350)
        return node
    kind="linen" if label=="wick" else label
    a=tex(kind);b=tex(kind,True)
    c=nt.nodes.new("ShaderNodeVertexColor");c.layer_name="38_固有色";c.location=(-765,427)
    mix=nt.nodes.new("ShaderNodeMixRGB");mix.blend_type="MULTIPLY";mix.inputs[0].default_value=1.;mix.location=(-533,320)
    nt.links.new(a.outputs[0],mix.inputs[1]);nt.links.new(c.outputs[0],mix.inputs[2])
    nt.links.new(mix.outputs[0],bsdf.inputs["Base Color"])
    nm=nt.nodes.new("ShaderNodeNormalMap");nm.location=(-448,-281);nm.inputs["Strength"].default_value=.47
    nt.links.new(b.outputs[0],nm.inputs["Color"]);nt.links.new(nm.outputs[0],bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value={"glaze":.27,"skin":.53,"alloy":.36,"brook":.21}.get(kind,.79)
    if label=="wick":
        nt.links.new(mix.outputs[0],bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value=.43
    if label=="alloy":bsdf.inputs["Metallic"].default_value=.6
    return mat

def place(obj,scene):scene.collection.objects.link(obj);return obj
def coords(v):return (v[0],-v[2],v[1])
def addmesh(scene,key,part="",mounts=True):
    meta=catalog[key]
    vs=[];ns=[];uv=[];colors=[];faces=[];mi=[];mats=[]
    for kind,(v,n,t,c,i) in decode(OUT/("38_"+key+".mesh38")):
        if (part=="树干" and kind=="leaf") or (part=="叶簇" and kind!="leaf"):continue
        start=len(vs)
        vs.extend(zip(v[0::3],(-z for z in v[2::3]),v[1::3]))
        ns.extend(zip(n[0::3],(-z for z in n[2::3]),n[1::3]))
        uv.extend(zip(t[0::2],(1-j for j in t[1::2])))
        colors.extend(c)
        faces.extend((start+i[f],start+i[f+1],start+i[f+2]) for f in range(0,len(i),3))
        mi.extend([len(mats)]*(len(i)//3));mats.append(material(kind))
    mesh=bpy.data.meshes.new("38_"+key)
    mesh.from_pydata(vs,[],faces,shade_flat=False)
    for m in mats:mesh.materials.append(m)
    mesh.polygons.foreach_set("material_index",mi)
    layer=mesh.uv_layers.new(name="38_展开")
    layer.data.foreach_set("uv",[q for tri in faces for vid in tri for q in uv[vid]])
    color=mesh.color_attributes.new("38_固有色",type="FLOAT_COLOR",domain="POINT")
    color.data.foreach_set("color_srgb",colors)
    assert not mesh.validate(verbose=False)
    mesh.normals_split_custom_set_from_vertices(ns)
    mesh.update()
    obj=place(bpy.data.objects.new("38_"+meta["label"]+"_"+key,mesh),scene)
    obj["38_源键"]=key
    obj["38_部件"]=part
    if part:
        obj.name="38_"+part+"_"+key
    if not mounts:return obj
    for name,p in meta["mounts"].items():
        hook=place(bpy.data.objects.new("38_"+name,None),scene)
        hook.empty_display_type="ARROWS"
        hook.empty_display_size=.13 if not name.startswith("结果枝") else .046
        hook.parent=obj
        hook.location=coords(p)
        hook["38_用途"]=name
    return obj

def save_garden():
    # 同源中档用于低负载编辑。用于贴脸的 _0 档和远端 _2 档保留在完整运行网格与重建脚本中。
    for j in range(24):
        spec=j//3
        key="%d%d_1"%(spec,j%3)
        trunk="tree"+key
        scene=bpy.context.scene if j==0 else bpy.data.scenes.new(key)
        scene.name="38_%02d_%s"%(j,catalog[trunk]["label"])
        scene.unit_settings.system="METRIC";scene.unit_settings.scale_length=1.0
        scene.unit_settings.length_unit="METERS"
        stem=addmesh(scene,trunk,"树干")
        leaf=addmesh(scene,trunk,"叶簇",False)
        fruit=addmesh(scene,"crop"+key,"挂果",False)
        bloom=addmesh(scene,"bloom"+key,"花期",False)
        isolated=addmesh(scene,"fruit%d_1"%spec,"手采果",False)
        bouquet=addmesh(scene,"flower%d_1"%spec,"枝头花",False)
        # 对应同一末端。用母件原点挂接，不修改枝杈或整株的变换。
        for obj in [leaf,fruit,bloom,isolated,bouquet]:
            obj.parent=stem
        for obj in [isolated,bouquet]:
            obj.location=coords(catalog[trunk]["mounts"]["采摘接枝"])
        for obj in (bloom,bouquet):
            obj.hide_viewport=True
            obj.hide_render=True
        if j==0:
            bpy.context.view_layer.objects.active=stem
            stem.select_set(True)
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            area.spaces.active.region_3d.view_distance=10.1
            area.spaces.active.region_3d.view_location=Vector((0.,0.,2.65))
            area.spaces.active.shading.color_type='VERTEX'
            area.spaces.active.overlay.show_extras=False
    bpy.ops.wm.save_as_mainfile(filepath=str(output),relative_remap=False,compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(output),load_ui=False)
    report=[]
    for scene in bpy.data.scenes:
        objs={o["38_部件"]:o for o in scene.objects if o.type=="MESH"}
        assert set(objs)=={"树干","叶簇","挂果","花期","手采果","枝头花"}
        stem=objs["树干"]
        key=stem["38_源键"]
        assert stem.matrix_local.is_identity
        assert len(stem.data.polygons)+len(objs["叶簇"].data.polygons)==catalog[key]["triangles"]
        assert all(len(o.data.uv_layers)>0 and o.data.has_custom_normals for o in objs.values())
        endpoint=Vector(coords(catalog[key]["mounts"]["采摘接枝"]))
        assert all((objs[part].location-endpoint).length<1e-5 for part in ["手采果","枝头花"])
        assert objs["花期"].hide_viewport and not objs["挂果"].hide_viewport
        report.append({"场景":scene.name,"源键":key,"枝头":list(endpoint),"挂点数":len(catalog[key]["mounts"]),
                         "各件面数":{name:len(o.data.polygons) for name,o in objs.items()}})
    assert len(report)==24
    for image in bpy.data.images:
        if image.filepath:
            assert image.filepath.startswith("//") and Path(bpy.path.abspath(image.filepath)).exists()
    (ROOT/"proof/38_horticulture.json").write_text(json.dumps({"版本":bpy.app.version_string,"园艺册":report},ensure_ascii=False,indent=2),encoding="utf8")
    print("已逐项回读 24 株、144 个可编辑对象、花果同枝挂点。")

if garden:
    save_garden()
    raise SystemExit(0)

for j,key in enumerate([master+"_"+str(low) for master in masters for low in (0,1)]):
    scene=bpy.context.scene if j==0 else bpy.data.scenes.new(key)
    scene.name="38_%02d_%s_%s"%(j,catalog[key]["label"],"近景" if j%2==0 else "低档")
    scene.unit_settings.system="METRIC";scene.unit_settings.scale_length=1.0
    scene.unit_settings.length_unit="METERS"
    obj=addmesh(scene,key)
    if j==0:
        bpy.context.view_layer.objects.active=obj
        obj.select_set(True)
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            area.spaces.active.region_3d.view_distance=9.
            area.spaces.active.region_3d.view_location=Vector((0.,0.,1.9))
            area.spaces.active.shading.color_type='VERTEX'
            area.spaces.active.overlay.show_extras=False
bpy.ops.wm.save_as_mainfile(filepath=str(output),relative_remap=False,compress=True)
bpy.ops.wm.open_mainfile(filepath=str(output),load_ui=False)
report=[]
for scene in bpy.data.scenes:
    obj=next(o for o in scene.objects if o.type=="MESH")
    mesh=obj.data
    key=obj["38_源键"];meta=catalog[key]
    assert len(mesh.polygons)==meta["triangles"] and len(mesh.uv_layers)==1
    assert len(obj.children)==len(meta["mounts"]) and len(obj.material_slots)==len(meta["materials"])
    assert obj.matrix_local.is_identity
    points=[Vector(corner) for corner in obj.bound_box]
    s=[round(max(p[i] for p in points)-min(p[i] for p in points),5) for i in range(3)]
    expected=[meta["max"][i]-meta["min"][i] for i in (0,2,1)]
    assert max(abs(a-b) for a,b in zip(s,expected))<.0001,(key,s,expected)
    r=obj.rotation_euler.copy();r.z=math.radians(37)
    rot=[r.to_matrix()@v.co for v in mesh.vertices]
    bb=[round(max(p[i] for p in rot)-min(p[i] for p in rot),5) for i in range(3)]
    report.append(dict(对象=key,米制尺寸=s,垂直轴旋转37度后实测尺寸=bb,三角面=len(mesh.polygons),
        变换归一=obj.matrix_local.is_identity,材质槽=len(mesh.materials),挂点数=len(obj.children),
        法线=mesh.has_custom_normals,UV=len(mesh.uv_layers)))
for image in bpy.data.images:
    if image.filepath:
        assert image.filepath.startswith("//") and Path(bpy.path.abspath(image.filepath)).exists(),image.filepath
if not custom:
    (ROOT/"proof/38_blender.json").write_text(json.dumps(dict(版本=bpy.app.version_string,单位="米",坐标="Blender Z 向上，(X,-Z,Y)",母件=report),ensure_ascii=False,indent=2),encoding="utf8")
print("38 母件保存后重新打开，已核对",len(report),"个独立场景，未渲染。")
