"""在 Blender 后台建立可重排的母件库。只做数据装配和回读，不用相机、不渲染、不烘焙。"""
import bpy
import numpy as np
import json
from pathlib import Path
from collections import defaultdict
from mathutils import Vector, Matrix

base=Path(__file__).resolve().parents[2]
src=base/'.local'/'40_models'
fields=base/'.local'/'40_matdata'
out=base/'sources'/'masters'
out.mkdir(exist_ok=True)
dest=out/'40_靛雨灯街_工坊.blend'
index=json.loads((src/'40_models.json').read_text(encoding='utf8'))
meta=json.loads((fields/'40_fields.json').read_text(encoding='utf8'))
palette=json.loads((base/'sources'/'atelier'/'40_palette.json').read_text(encoding='utf8'))
buf=(src/'40_arrays.bin').read_bytes()
bpy.ops.wm.read_factory_settings(use_empty=True)
for screen in bpy.data.screens:
    for area in screen.areas:
        for space in area.spaces:
            if space.type=='FILE_BROWSER' and space.params:
                space.params.directory=b'//'
                space.params.filename=''
bpy.context.preferences.filepaths.save_version=0
if hasattr(bpy.context.preferences.filepaths,'file_preview_type'):
    bpy.context.preferences.filepaths.file_preview_type='NONE'
scene=bpy.context.scene
scene.name="40_器物工坊"
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=1.
scene.unit_settings.length_unit='METERS'
scene["轴向"]="工坊 +Z 朝上，+X 朝东，-Y 朝南。运行时 (x,z,-y)。每件底座或吊点在本件局部原点。"
scene["使用"]="每件以同名空物为根，整件导出时仅缩放 1。低档收藏夹默认关闭；挂点与高档共享。"
scene["伞帘预览"]="选择布、骨或镶边的网格，在形态键将收拢或承雨调到 1。承雨按完全展开标定，风与连续运动由运行时负责。"
def group(parent,name):
    c=bpy.data.collections.new(name)
    parent.children.link(c)
    return c
def point(xyz):return (xyz[0],-xyz[2],xyz[1])
def anchor(name,collection,p=(0.,0.,0.),parent=None,size=.05):
    obj=bpy.data.objects.new(name,None)
    collection.objects.link(obj)
    obj.parent=parent
    obj.location=point(p)
    obj.empty_display_type='PLAIN_AXES'
    obj.empty_display_size=size
    return obj
def linear(rgb):
    c=[int(rgb[i:i+2],16)/255. for i in (0,2,4)]
    return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in c)+(1.,)

texture={}
for name,entry in meta.items():
    raw=np.frombuffer((fields/entry['file']).read_bytes(),np.uint8).astype(np.float32).reshape((entry['height'],entry['width'],4))/255.
    data=bpy.data.images.new("40_参数_"+name,width=entry['width'],height=entry['height'],alpha=True,float_buffer=False)
    data.colorspace_settings.name='Non-Color'
    data.alpha_mode='CHANNEL_PACKED'
    data.pixels.foreach_set(raw[::-1,:,:].reshape(-1))
    data.update()
    data.filepath_raw="//40_"+name+"_field.png"
    data.pack()
    data.use_fake_user=True
    texture[name]=data

materials={}
def material(key,light=''):
    code=key+('_'+light.strip('#') if light else '')
    if code in materials:return materials[code]
    tag,basecolour,ink,rough,metal,wet,emission=palette[key]
    mat=bpy.data.materials.new('40_'+code)
    mat.use_nodes=True
    mat['材质场']=tag
    mat['承水系数']=wet
    mat['自发光基值']=emission
    mat.diffuse_color=linear(light.strip('#') if light else basecolour)
    tree=mat.node_tree
    nodes=tree.nodes
    shader=next(s for s in nodes if s.type=='BSDF_PRINCIPLED')
    shader.location=(425,210)
    nodes.get("Material Output").location=(730,210)
    shader.inputs["Roughness"].default_value=rough
    shader.inputs["Metallic"].default_value=metal
    tex=nodes.new("ShaderNodeTexImage")
    tex.image=texture[tag]
    tex.location=(-890,150)
    tex.label="强度 / U坡 / V坡 / 染色区"
    sep=nodes.new("ShaderNodeSeparateColor")
    sep.location=(-570,150)
    tree.links.new(tex.outputs[0],sep.inputs[0])
    dye=nodes.new("ShaderNodeMixRGB")
    dye.location=(-325,282)
    dye.label="原色与染印"
    dye.inputs[1].default_value=linear(basecolour)
    dye.inputs[2].default_value=linear(ink)
    tree.links.new(tex.outputs[1],dye.inputs[0])
    product=nodes.new("ShaderNodeMixRGB")
    product.blend_type='MULTIPLY'
    product.location=(-31,222)
    product.inputs[0].default_value=.94
    tree.links.new(dye.outputs[0],product.inputs[1])
    tree.links.new(sep.outputs[0],product.inputs[2])
    tree.links.new(product.outputs[0],shader.inputs["Base Color"])
    combined=nodes.new("ShaderNodeCombineColor")
    combined.location=(-330,-181)
    combined.inputs[2].default_value=1.
    tree.links.new(sep.outputs[1],combined.inputs[0])
    tree.links.new(sep.outputs[2],combined.inputs[1])
    normal=nodes.new("ShaderNodeNormalMap")
    normal.location=(-44,-128)
    normal.inputs["Strength"].default_value=.67
    tree.links.new(combined.outputs[0],normal.inputs['Color'])
    tree.links.new(normal.outputs[0],shader.inputs['Normal'])
    if emission:
        shader.inputs['Emission Color'].default_value=linear(light.strip('#') if light else basecolour)
        shader.inputs['Emission Strength'].default_value=emission
    materials[code]=mat
    return mat

titles={'lights':"四时灯谱",'silk':"伞帘挂样",'table':"提食茶器",'vessels':"接水与编篾",'wood':"木作窗案",'shore':"石隙蕨草"}
groups={k:group(scene.collection,"40_"+v) for k,v in titles.items()}
counts=defaultdict(int)
display={}
totals=defaultdict(int)
audit=[]
warning=[]
def fabric_keys(obj,part,item,raw):
    """原尺造型另留两个可雕刻端点。与运行库共用裁布和权重，横撑永远不动。"""
    if item['family']!='silk' or part['part']=='横撑':
        return
    props=item['traits']
    cut=props['cut']
    xyz=raw[:,:3]
    x,y,z=xyz.T
    wind,wet=raw[:,8],raw[:,9]
    closed,heavy=xyz.copy(),xyz.copy()
    if cut in ('roll','split','fringe'):
        if cut=='split':
            closed[:,0]=x*.11+np.sign(x)*props['width']*.434
        else:
            closed[:,1]=y*.11
        heavy[:,1]-=wet**2*.118*(.83+.17*np.cos(2*x))
    elif cut=='umbrella':
        w=np.clip((wind-.007)/.018,0.,1.)
        w=w*w*(3.-2.*w)
        closed[:,0]=x*(1.-.927*w)
        closed[:,2]=z*(1.-.927*w)
        closed[:,1]-=np.hypot(x,z)*.565*w
        heavy[:,1]-=wet**2*.021
    else:
        closed[:,2]*=.10
        closed[:,1]*=.36
        heavy[:,1]-=wet**2*.154
    for label,data in (('收拢',closed),('承雨',heavy)):
        if np.max(np.abs(data-xyz))<1.e-6:continue
        if obj.data.shape_keys is None:obj.shape_key_add(name="展开干绢",from_mix=False)
        key=obj.shape_key_add(name=label,from_mix=False)
        coords=np.ascontiguousarray(data[:,[0,2,1]])
        coords[:,1]*=-1.
        key.data.foreach_set("co",coords.reshape(-1))
        key.value=0.
        totals['伞帘形态键']+=1

def translation(family,i):
    if family=='lights':return ((i%5-2)*2.08,2.,-(i//5)*2.5)
    if family=='silk':return ((i%4-1.5)*7.,3.05,5.+(i//4)*5.)
    if family=='table':return (-5.3+i*.9,0.,-10.)
    if family=='vessels':return (1.+i*1.5,0.,-10.)
    if family=='wood':return ((i-1.5)*3.,0.,-12.4)
    return (5.,0.,-10.)

for item in index:
    key,family,low=item['key'],item['family'],item['low']
    if not low:
        p=translation(family,counts[family])
        counts[family]+=1
        collection=group(groups[family],"40_"+key+"_"+item['title'])
        root=anchor("40_"+key,collection,p,size=.12)
        root["原点"]="上悬" if family in ('lights','silk') else "底承"
        if key=='cloth02': root["原点"]="握处"
        root["可编辑参数"]=json.dumps(item['traits'],ensure_ascii=False)
        root["资源键"]=key
        if family=="lights":
            root["灯色_sRGB"]=item["traits"]["colour"]
            root["标定色温_K"]=item["traits"]["kelvin"]
            root["光强倍率"]=item["traits"]["energy"]
        for hook,v in item['hooks'].items():
            o=anchor("40_"+key+'_'+hook,collection,v,root,.046)
            o["挂点"]=hook
        display[key]=(collection,root)
    collection,root=display[key]
    lod=group(collection,'40_'+key+('_低档' if low else '_近景'))
    lod.hide_viewport=low
    lod.hide_render=low
    lo=np.full(3,np.inf)
    hi=np.full(3,-np.inf)
    for part in item['parts']:
        n,off=part['points'],part['offset']
        raw=np.frombuffer(buf,dtype='<f4',count=n*10,offset=off).reshape((n,10))
        triangles=np.frombuffer(buf,dtype='<i4',count=part['indices'],offset=off+n*40).reshape((-1,3))
        name="40_"+key+"_"+('低' if low else '高')+"_"+part['part']+"_"+part['mat']
        pts=raw[:,[0,2,1]].copy()
        pts[:,1]*=-1.
        normals=raw[:,[3,5,4]].copy()
        normals[:,1]*=-1.
        lo=np.minimum(lo,raw[:,:3].min(axis=0))
        hi=np.maximum(hi,raw[:,:3].max(axis=0))
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(pts.tolist(),[],triangles.tolist())
        if mesh.validate(verbose=False):warning.append(name)
        mesh.update()
        obj=bpy.data.objects.new(name,mesh)
        lod.objects.link(obj)
        obj.parent=root
        uv=mesh.uv_layers.new(name="40_经纬")
        tex=raw[triangles.reshape(-1),6:8].copy()
        tex[:,1]=1.-tex[:,1]
        uv.data.foreach_set("uv",tex.reshape(-1))
        motion=mesh.uv_layers.new(name="40_开合湿重")
        motion.data.foreach_set("uv",raw[triangles.reshape(-1),8:10].reshape(-1))
        mesh.uv_layers.active_index=0
        mesh.polygons.foreach_set("use_smooth",np.ones(len(triangles),dtype=np.bool_))
        mesh.normals_split_custom_set_from_vertices(normals.tolist())
        mesh.materials.append(material(part["mat"],item["traits"].get("colour","") if part["mat"]=="wick" else ""))
        fabric_keys(obj,part,item,raw)
        totals['网格分件']+=1
        totals['远档三角' if low else '近景三角']+=len(triangles)
    assert np.max(np.abs(np.stack((lo,hi))-np.asarray(item['bounds'])))<2e-6,key
    audit.append(dict(key=key,low=low,parts=len(item['parts']),triangles=item['triangles'],bounds=item['bounds']))
assert not warning,warning
assert len(display)==38
for area in bpy.context.screen.areas if bpy.context.screen else []:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_distance=24
        area.spaces.active.shading.color_type='MATERIAL'
        area.spaces.active.overlay.show_relationship_lines=False
bpy.ops.wm.save_as_mainfile(filepath=str(dest),check_existing=False,compress=True,relative_remap=False)
print("40 母件",len(display),dict(counts),dict(totals))
bpy.ops.wm.open_mainfile(filepath=str(dest),load_ui=False)
roots=[o for o in bpy.data.objects if "资源键" in o]
parts=[o for o in bpy.data.objects if o.type=='MESH']
hooks=[o for o in bpy.data.objects if "挂点" in o]
packed=[i for i in bpy.data.images if i.packed_file]
assert len(roots)==38 and len(packed)==14
assert all(tuple(o.scale)==(1.,1.,1.) and abs(o.rotation_euler.x)+abs(o.rotation_euler.y)+abs(o.rotation_euler.z)<1.e-6 for o in bpy.data.objects)
assert all(o.parent is not None and o.location.length<1.e-6 and len(o.data.uv_layers)==2 and len(o.material_slots)==1 and o.material_slots[0].material.use_nodes for o in parts)
assert all(i.packed_file and i.filepath.startswith('//') for i in bpy.data.images if i.name.startswith("40_"))
shapes=[o for o in parts if o.data.shape_keys is not None]
assert len({o.parent['资源键'] for o in shapes})==8
assert sum(len(o.data.shape_keys.key_blocks)-1 for o in shapes)==totals['伞帘形态键']
assert all(k.value==0. for o in shapes for k in o.data.shape_keys.key_blocks)
assert sum('灯色_sRGB' in o for o in roots)==20
print("40 八种伞帘形态键回读",totals['伞帘形态键'],"灯色标定 20")
extents={}
for root in roots:
    coords=[root.matrix_world.inverted()@child.matrix_world@Vector(p) for child in root.children if child.type=='MESH' and "_高_" in child.name for p in child.bound_box]
    v=np.asarray([list(p) for p in coords])
    extents[root["资源键"]]=dict(min=v.min(axis=0).round(5).tolist(),max=v.max(axis=0).round(5).tolist())
proof={"Blender":bpy.app.version_string,"根件":len(roots),"挂点":len(hooks),"嵌入贴图":len(packed),"独立材质":len(bpy.data.materials),"校正损坏网格":warning,
       "图层统计":dict(totals),"各档":audit,"本件空间包围_Blender_Z上":extents}
(base/'proof'/'40_blender_readback.json').write_text(json.dumps(proof,ensure_ascii=False,indent=2),encoding="utf8")
print("40 回读通过 母件",len(roots),"挂点",len(hooks),"嵌入贴图",len(packed),"材质",len(bpy.data.materials),"字节",dest.stat().st_size)
