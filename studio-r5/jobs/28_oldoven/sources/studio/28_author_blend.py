"""只建立数据块和本地材质，不导入其他工程，不渲染，不更改启动配置。"""
import bpy, sys, numpy as np, json, struct
from pathlib import Path
from mathutils import Vector
from collections import Counter

home=Path(__file__).resolve().parents[2]
studio=home/'sources/studio'
catalogue=json.loads((studio/'28_forms.json').read_text(encoding='utf8'))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.name='28 麦轮窑乡 · 米制母件'
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=1.0
scene.unit_settings.length_unit='METERS'
scene['28 轴向']='网格局部 (X,-Z,Y)，Godot 为 (X,Y,Z)；陈列平移不入运行件。'
groups={}
count=Counter()
palette=[]
names=['穿斗松木','赭陶','断页岩','织布','锻铜','生铁','熟麦','炉饼','灯芯','泉','青釉','青叶','土','纸','粉','炭']
for i,label in enumerate(names):
    m=bpy.data.materials.new('28_'+label)
    m.use_nodes=True
    ns=m.node_tree.nodes
    base=next(node for node in ns if node.type=='BSDF_PRINCIPLED')
    base.inputs['Roughness'].default_value=.319 if i in (4,5,10) else .807
    base.inputs['Metallic'].default_value=.64 if i in (4,5) else 0
    ca=ns.new('ShaderNodeVertexColor')
    ca.layer_name='28_sRGB'
    ca.location=(-387,272)
    m.node_tree.links.new(ca.outputs['Color'],base.inputs['Base Color'])
    if i==8:
        m.node_tree.links.new(ca.outputs['Color'],base.inputs['Emission Color'])
        base.inputs['Emission Strength'].default_value=1.32
    palette.append(m)
for row in catalogue:
    name='28_'+row['key']
    data=(home/f'project/districts/glass_deep/28_oldoven/forms/{name}.m28').read_bytes()
    tag,n,i=struct.unpack('<4sII',data[:12])
    def buf(a,b):
        return np.frombuffer(data,dtype='<f',count=n*b,offset=12+4*a*n).reshape(-1,b)
    def convert(raw):
        result=raw[:,[0,2,1]].copy()
        result[:,1]*=-1
        return result
    pts,normals,uv,tags,rgb=convert(buf(0,3)),convert(buf(3,3)),buf(6,2),buf(8,2),buf(10,4)
    tri=np.frombuffer(data,'<i',i,12+56*n).reshape(-1,3)[:,[0,2,1]]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(pts.tolist(),[],tri.tolist(),shade_flat=False)
    assert not mesh.validate(verbose=False),name
    mesh.update()
    mesh.normals_split_custom_set_from_vertices(normals.tolist())
    for layer,array in (('28_纹理米制',uv),('28_胎色与风',tags)):
        value=mesh.uv_layers.new(name=layer)
        value.data.foreach_set('uv',array[tri.flatten()].astype('f').ravel())
    ca=mesh.color_attributes.new(name='28_sRGB',type='FLOAT_COLOR',domain='POINT')
    ca.data.foreach_set('color_srgb',np.ascontiguousarray(rgb).ravel())
    keys,ids=np.unique(tags[tri[:,0],0].astype('i'),return_inverse=True)
    for key in keys:mesh.materials.append(palette[key])
    mesh.polygons.foreach_set('material_index',ids.astype('i'))
    obj=bpy.data.objects.new(name+' · '+row['title'],mesh)
    group=row['group']
    if group not in groups:
        groups[group]=bpy.data.collections.new('28_'+group)
        scene.collection.children.link(groups[group])
    groups[group].objects.link(obj)
    if group=='奇观':obj.location=(count[group]*47-35,-39,22 if name=='28_sails' else 0)
    else:
        spacing=12 if group=='窑居' else 5.95
        obj.location=(count[group]%7*spacing,list(groups).index(group)*37+count[group]//7*spacing,0)
    count[group]+=1
    obj['28 标识']=name
    obj['28 SHA256']=row['sha256']
    obj['28 运行原点']='保持物体局部原点，忽略陈列平移'
    b=np.array(obj.bound_box)
    assert np.allclose(b.ptp(axis=0),(pts.max(axis=0)-pts.min(axis=0)),atol=.00002),name
    print(name,len(mesh.vertices),len(mesh.polygons),len(mesh.materials))
bpy.context.view_layer.update()
target=studio/'28_oven.blend'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=True,relative_remap=False)
bpy.ops.wm.open_mainfile(filepath=str(target),load_ui=False)
assert len(bpy.data.objects)==len(catalogue)
for obj in bpy.data.objects:
    assert len(obj.data.uv_layers)==2 and obj.data.color_attributes['28_sRGB'] and obj.data.has_custom_normals
    assert obj.data.materials and obj.get('28 标识','').startswith('28_')
assert not bpy.data.libraries and not any(t.filepath for t in bpy.data.images)
print('28 母件回读通过',len(bpy.data.objects),'件',sum(len(a.data.polygons) for a in bpy.data.objects),'三角面',bpy.app.version_string)
