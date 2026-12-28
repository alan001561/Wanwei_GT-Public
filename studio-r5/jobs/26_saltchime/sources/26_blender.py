"""Blender 4.5 后台母件重建和回读。只建可编辑数据块，不触发渲染或烘焙。

运行文件与母件共用同一份 Python 几何定义。原点是入口，岛内偏移记录在场景属性。
Godot (X,Y,Z) -> Blender (X,-Z,Y)，绕 Y 的正转角对应绕 Z 的正转角。
"""
import bpy, sys, os, json, math, hashlib, time
from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from vault26 import BASE,ROOT,VAULT,arrays,archive,group_of

DEST=BASE/'sources'/'26_雪盐曲廊.blend'
AXIS=np.array([[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]],dtype='f4')
UV='26_展开'
COLOR='26_釉色'

def create_material(i,name):
    mat=bpy.data.materials.new('26_%02d_'%i+name)
    mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF')
    tones=mat.node_tree.nodes.new('ShaderNodeAttribute')
    tones.attribute_name=COLOR
    tones.location=(-555,204)
    mat.node_tree.links.new(tones.outputs['Color'],bs.inputs['Base Color'])
    rough={4:.34,5:.66,6:.32,7:.45,9:.42,13:.85,14:.57,17:.35,19:.43,20:.41,21:.37}.get(i,.79)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=.52 if i==7 else 0.
    if i in [9,14,24]:
        mat.node_tree.links.new(tones.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=.87
    mat['26_材质号']=i
    mat['26_原理']='本色按 sRGB 解码成线性，游戏纹理与风、水、火着色见 26_saltstone.gdshader'
    return mat

def mesh_for(name,raw,spec,materials):
    mesh=bpy.data.meshes.new(name)
    pos,norm,st,color,idx,groups=[],[],[],[],[],[]
    n=0
    for slot,(kind,v,no,uv,c,f) in enumerate(arrays(raw,spec)):
        pos.append(v @ AXIS)
        norm.append(no @ AXIS)
        st.append(uv)
        color.append(c)
        idx.append(f[:,[0,2,1]]+n)
        groups.extend([slot]*len(f))
        mesh.materials.append(materials[kind])
        n+=len(v)
    v=np.vstack(pos)
    f=np.vstack(idx)
    no=np.vstack(norm)
    uv=np.vstack(st)
    srgb=np.vstack(color)
    linear=np.where(srgb<=.04045,srgb/12.92,((srgb+.055)/1.055)**2.4)
    rgba=np.hstack((linear,np.ones((len(v),1),dtype='f4')))
    mesh.from_pydata(v.tolist(),[],f.tolist(),shade_flat=False)
    mesh.update()
    assert not mesh.validate(verbose=False),name+' 网格需修复'
    mesh.polygons.foreach_set('material_index',np.asarray(groups,dtype='i4'))
    tex=mesh.uv_layers.new(name=UV)
    tex.data.foreach_set('uv',np.ascontiguousarray(uv[f.reshape(-1)].reshape(-1),dtype='f4'))
    paint=mesh.color_attributes.new(name=COLOR,type='FLOAT_COLOR',domain='POINT')
    paint.data.foreach_set('color',np.ascontiguousarray(rgba.reshape(-1),dtype='f4'))
    mesh.normals_split_custom_set_from_vertices(no.tolist())
    mesh['26_采样摘要']=hashlib.sha256(raw).hexdigest()
    mesh['26_承托面顶点']=spec[1][0]
    mesh['26_阻挡面顶点']=spec[1][1]
    mesh.update()
    return mesh

def make():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # 出厂的着色工作区会预填用户文档目录，保存前从工作区中移除这条本机信息。
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='FILE_BROWSER' and space.params:
                    # 固定长字符数组短写只加 NUL，先清空原字符串占用的尾部。
                    space.params.directory=b'/'*max(128,len(space.params.directory))
                    space.params.directory=b'//'
    db,geo,_=archive()
    scene=bpy.context.scene
    scene.name='26_盐渡与曲廊'
    scene.unit_settings.system='METRIC'
    scene.unit_settings.scale_length=1.
    scene['26_原点_岛内米']=db['layout']['origin']
    scene['26_说明']='坐标以出生点为局部零点，X 东，Y 北，Z 上。联结实例共享网格，工序状态藏在各自集合内。'
    scene['26_契约']='GT-D1.0'
    scene['26_运行库校验']=hashlib.sha256(VAULT.read_bytes()).hexdigest()
    mats=[create_material(i,n) for i,n in enumerate(db['layout']['kinds'])]
    meshes={name:mesh_for(name,geo[name],spec,mats) for name,spec in db['surfaces'].items()}
    groups={}
    for i,record in enumerate(db['places']):
        key,x,y,z,rot,s,far,state,trim=record
        group=group_of(key)
        if group not in groups:
            groups[group]=bpy.data.collections.new('26_'+group)
            scene.collection.children.link(groups[group])
        obj=bpy.data.objects.new(key+'_%04d'%i,meshes[key])
        groups[group].objects.link(obj)
        obj.location=(x,-z,y)
        obj.rotation_euler[2]=rot
        obj.scale=(s,s,s)
        obj['26_状态']=state
        obj['26_可拆']=bool(trim)
        obj['26_视距米']=far
        if state and not state.startswith(('D','sluice','wheel','empty_')):
            obj.hide_viewport=True
            obj.hide_render=True
    bpy.context.view_layer.update()
    assert not bpy.data.images.keys() and not bpy.data.libraries.keys()
    # 文件以普通 Blender 原生格式保存，重组时由传输卷统一压缩。
    bpy.ops.wm.save_as_mainfile(filepath=str(DEST),check_existing=False,compress=False)

def inspect():
    db,geo,_=archive()
    scene=bpy.context.scene
    assert scene['26_运行库校验']==hashlib.sha256(VAULT.read_bytes()).hexdigest()
    assert len(bpy.data.objects)==len(db['places'])
    assert len(bpy.data.meshes)==len(db['surfaces'])
    assert scene.unit_settings.system=='METRIC' and scene.unit_settings.scale_length==1.
    assert all(obj.type=='MESH' for obj in bpy.data.objects)
    assert not bpy.data.libraries.keys() and not bpy.data.images.keys()
    triangles,vertices,loops=0,0,0
    max_shift=0.
    for mesh in bpy.data.meshes:
        key=mesh.name
        assert mesh['26_采样摘要']==hashlib.sha256(geo[key]).hexdigest(),key
        assert len(mesh.uv_layers)==1 and UV in mesh.uv_layers
        assert mesh.has_custom_normals and COLOR in mesh.color_attributes
        assert all(m is not None and m.use_nodes and m.name.startswith('26_') for m in mesh.materials)
        assert len(mesh.polygons)==sum(b[2]//3 for b in db['surfaces'][key][0]),key
        triangles+=len(mesh.polygons)
        vertices+=len(mesh.vertices)
        loops+=len(mesh.loops)
    for i,(key,x,y,z,rot,s,far,state,trim) in enumerate(db['places']):
        obj=bpy.data.objects.get(key+'_%04d'%i)
        assert obj.data.name==key
        err=max(abs(a-b) for a,b in zip(obj.location,[x,-z,y]))
        max_shift=max(max_shift,err)
        assert err<.0003 and abs(obj.rotation_euler[2]-rot)<.0001
        assert all(abs(k-s)<.00001 for k in obj.scale)
    result={'版本':bpy.app.version_string,'构建':bpy.app.build_hash.decode(),'米制':True,'网格':len(bpy.data.meshes),
        '实例':len(bpy.data.objects),'造型集合':len(bpy.data.collections),'材质':len(bpy.data.materials),
        '顶点':vertices,'三角面':triangles,'UV 面角':loops,'最大位置差米':max_shift,
        '外部图片':len(bpy.data.images),'外部库':len(bpy.data.libraries),'镜头':len(bpy.data.cameras),'渲染执行':False,
        '运行库摘要':scene['26_运行库校验']}
    print('26_母件回读 '+json.dumps(result,ensure_ascii=False))
    (BASE/'proof'/'26_Blender回读.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

if __name__=='__main__':
    if '--inspect26' in sys.argv: inspect()
    else: make()
