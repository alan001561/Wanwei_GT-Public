"""单线程、无窗口生成并回读本组 .blend 母版。无插件、无联网、无外链。"""
import bpy,sys,os,struct,json,math,time,re,hashlib
from pathlib import Path
import numpy as np
base=Path(__file__).resolve().parents[1]
raw=base/'local/scratch/raw'
output=base/'sources/27_百草母本.blend'
catalog=json.loads((base/'project/districts/glass_deep/27_rootvault/data/27_flora.json').read_text(encoding='utf8'))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.name='27_百草母本'
scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1
def material(name,rough,metal=0.0):
    mat=bpy.data.materials.new('27_'+name)
    mat.use_nodes=True
    tree=mat.node_tree
    node=tree.nodes.new('ShaderNodeVertexColor')
    node.layer_name='27_染色';node.location=(-520,100)
    shader=tree.nodes.get('Principled BSDF')
    tree.links.new(node.outputs['Color'],shader.inputs['Base Color'])
    shader.inputs['Roughness'].default_value=rough
    shader.inputs['Metallic'].default_value=metal
    if name=='花心':
        tree.links.new(node.outputs['Color'],shader.inputs['Emission Color'])
        shader.inputs['Emission Strength'].default_value=.24
    return mat
materials={5:material('卷叶',.49),4:material('果蜡',.26),6:material('花心',.48),12:material('花绡',.42),13:material('丝脉',.59)}
stages=['初芽','展叶','母株','阴干','远观']
reports=[]
for i,plant in enumerate(catalog):
    coll=bpy.data.collections.new(f'27_{i:02}_'+plant['name'])
    scene.collection.children.link(coll)
    for k,info in enumerate(plant['meshes']):
        path=raw/('27_'+info['key']+'.rvmesh')
        with path.open('rb') as file:
            sig,N,I=struct.unpack('<4sII',file.read(12))
            assert sig==b'RV27'
            p,n,c,uv,kind=[np.fromfile(file,dtype='<f4',count=N*d).reshape(-1,d) for d in (3,3,4,2,2)]
            f=np.fromfile(file,dtype='<i4',count=I).reshape(-1,3)[:,::-1]
        def axes(v):return np.column_stack((v[:,0],-v[:,2],v[:,1]))
        label=coll.name+'_'+stages[k]
        mesh=bpy.data.meshes.new(label)
        mesh.from_pydata(axes(p).tolist(),[],f.tolist())
        failed=mesh.validate(verbose=False)
        assert not failed and len(mesh.polygons)==I//3
        mesh.update()
        vertex=mesh.color_attributes.new(name='27_染色',type='BYTE_COLOR',domain='POINT')
        vertex.data.foreach_set('color_srgb',c.ravel())
        layer=mesh.uv_layers.new(name='27_纹理')
        layer.data.foreach_set('uv',uv[f.ravel()].ravel())
        w=mesh.attributes.new(name='27_风权重',type='FLOAT',domain='POINT')
        w.data.foreach_set('value',kind[:,1].copy())
        table=np.zeros(16,dtype=np.int32)
        for j,id_ in enumerate(sorted(set(kind[:,0].astype(int)))):
            table[id_]=j
            mesh.materials.append(materials[id_])
        mesh.polygons.foreach_set('material_index',table[kind[f[:,0],0].astype(int)])
        mesh.polygons.foreach_set('use_smooth',np.ones(I//3,dtype=np.bool_))
        mesh.normals_split_custom_set_from_vertices(axes(n).tolist())
        ob=bpy.data.objects.new(label,mesh);coll.objects.link(ob)
        ob.location=(i*2.1,-k*2.3,0)
        ob['27_物种']=plant['id'];ob['27_根颈']='物件原点，局部 Z = 0 米'
        ob['27_阶段']=k;ob['27_辨识']=plant['hint']
        reports.append([label,N,I//3,float(p[:,1].min()),float(p[:,1].max())])
scene['27_说明']='各列自上而下为初芽、展叶、母株、阴干、远观。+Z 向上，Godot 坐标为 (X, Z, -Y)。叶脉可按材质选择。'
bpy.context.view_layer.update()
for screen in bpy.data.screens:
    for area in screen.areas:
        # 工厂启动文件也可能保存文件浏览器的上次目录，连非活动页一起清空。
        for space in area.spaces:
            if space.type=='FILE_BROWSER' and space.params is not None:
                space.params.directory=b'//'
        if area.type!='VIEW_3D':continue
        view=area.spaces.active
        view.shading.type='SOLID'
        view.shading.color_type='VERTEX'
        view.region_3d.view_location=(11.55,-4.6,.52)
        view.region_3d.view_distance=23.4
# 保存完整工作台而非依赖外链的库。空白工厂场景另存副本，不带编辑历史。
tmp=base/('local/scratch/27_library_%d.blend'%time.time_ns())
bpy.ops.wm.save_as_mainfile(filepath=str(tmp),check_existing=False,copy=True,relative_remap=True,compress=False)
content=tmp.read_bytes()
private_count=len(re.findall(rb'(?:[a-z]:[/\\]+users[/\\]+|/(?:home|users)/)[^/\\\0\s"\']{1,80}[/\\]',content.lower()))
print('原件内绝对用户路径计数',private_count)
if private_count:
    raise RuntimeError('母件存在本机路径，未交入')
bpy.ops.wm.open_mainfile(filepath=str(tmp),load_ui=False,use_scripts=False)
objs=list(bpy.context.scene.objects)
assert len(objs)==60 and len(bpy.data.libraries)==0
assert all(len(o.data.uv_layers)>0 and len(o.data.materials)>0 and len(o.data.color_attributes)>0 for o in objs)
assert all(abs(min(pt[2] for pt in o.bound_box))<.0001 for o in objs)
assert all(not image.filepath for image in bpy.data.images)
by_name={o.name:o for o in objs}
for label,vertices,triangles,base_z,top_z in reports:
    item=by_name[label]
    assert len(item.data.vertices)==vertices and len(item.data.polygons)==triangles
    assert abs(max(pt[2] for pt in item.bound_box)-top_z)<.0001
    assert item.data.uv_layers.get('27_纹理') and item.data.color_attributes.get('27_染色') and item.data.attributes.get('27_风权重')
    assert item.data.has_custom_normals and all(m.use_nodes and m.name.startswith('27_') for m in item.data.materials)
output.write_bytes(content)
sha=hashlib.sha256(content).hexdigest()
assert sha==hashlib.sha256(output.read_bytes()).hexdigest()
report=dict(version=bpy.app.version_string,unit='m',source='27_百草母本.blend',objects=reports,readback=len(objs),libraries=0,triangles=sum(r[2] for r in reports),
            sha256=sha,bytes=len(content),absolute_user_paths=private_count,attributes_verified=len(objs))
(base/'proof/27_blend.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
print('回读母本',len(objs),'三角面',report['triangles'],'外链',len(bpy.data.libraries),'字节',output.stat().st_size)
