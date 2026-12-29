# -*- coding: utf-8 -*-
"""仅操作 Blender 后台工厂场景。生成项目内米制可编辑源文件，不启动渲染或烘焙。"""
from pathlib import Path
import sys, struct, json, zlib
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from q39_geometry import JOB, ART, MATERIALS, read_mesh

BASE=JOB/'sources/masters'
catalog=json.loads((BASE/'39_catalog.json').read_text(encoding='utf-8'))
families={'39_01_vessels':list(catalog)[:12],
          '39_02_bronzes':list(catalog)[12:24],
          '39_03_courts':list(catalog)[24:33],
          '39_04_tableland':list(catalog)[33:]}
cache={}
def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.use_auto_save_temporary_files=False
    # Shading 界面的文件浏览器会记住本机文档目录。先覆盖原字段有效长度，再只保留相对目录。
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='FILE_BROWSER' and space.params is not None:
                    space.params.directory=b'/'*max(2,len(space.params.directory))
                    space.params.directory=b'//'
                    assert space.params.directory==b'//'
    scene=bpy.context.scene
    scene.unit_settings.system='METRIC'
    scene.unit_settings.scale_length=1.
    scene.unit_settings.length_unit='METERS'
    scene.name='39_泉宫器作坊'
    cache.clear()

def colors(hexcolor):
    return np.power(np.asarray(tuple(bytes.fromhex(hexcolor)))/255,2.2)

def field(name):
    if name in cache:return cache[name]
    raw=(ART/('39_'+name+'.39map')).read_bytes()
    tag,n,size=struct.unpack_from('<4sII',raw)
    data=zlib.decompress(raw[12:])
    assert tag==b'Q39T' and len(data)==size
    c=np.frombuffer(data[:n*n*4],dtype='u1').reshape(n,n,4).astype('f4')[::-1]/255
    normal=np.ones_like(c)
    normal[:,:,:3]=np.frombuffer(data[n*n*4:],dtype='u1').reshape(n,n,3)[::-1]/255
    textures=[]
    # 色值与粗糙度同图四通道，禁止预乘。通过颜色节点手动解码 RGB。
    for suffix,values in (('_PBR',c),('_NORMAL',normal)):
        image=bpy.data.images.new('39_'+name+suffix,n,n,alpha=True,float_buffer=False)
        image.colorspace_settings.name='Non-Color'
        image.alpha_mode='CHANNEL_PACKED'
        image.pixels.foreach_set(values.flatten())
        image.update()
        image.pack()
        image.filepath_raw='//39_'+name+suffix+'.png'
        assert image.packed_file is not None
        textures.append(image)
    cache[name]=textures
    return textures

def material(key):
    title='39_'+key
    if bpy.data.materials.get(title):return bpy.data.materials[title]
    tex,mask,metal,rough,strength,light=MATERIALS[key]
    m=bpy.data.materials.new(title)
    m.use_nodes=True
    m.diffuse_color=(*colors(mask),1.)
    nodes=m.node_tree.nodes
    links=m.node_tree.links
    shader=nodes.get('Principled BSDF')
    shader.inputs['Metallic'].default_value=metal
    if light>0:
        shader.inputs['Emission Color'].default_value=(*colors(mask),1)
        shader.inputs['Emission Strength'].default_value=light
    def node(what,px,py):
        target=nodes.new(what)
        target.location=(px,py)
        return target
    c,n=field(tex)
    t=node('ShaderNodeTexImage',-1130,300);t.image=c
    z=node('ShaderNodeTexImage',-920,-270);z.image=n
    gamma=node('ShaderNodeGamma',-788,327)
    gamma.inputs[1].default_value=2.2
    links.new(t.outputs[0],gamma.inputs[0])
    multiply=node('ShaderNodeMixRGB',-536,303)
    multiply.blend_type='MULTIPLY'
    multiply.inputs[0].default_value=1.
    multiply.inputs[2].default_value=(*colors(mask),1.)
    links.new(gamma.outputs[0],multiply.inputs[1])
    links.new(multiply.outputs[0],shader.inputs['Base Color'])
    adjust=node('ShaderNodeMath',-742,50);adjust.operation='MULTIPLY'
    adjust.inputs[1].default_value=rough
    links.new(t.outputs[1],adjust.inputs[0]);links.new(adjust.outputs[0],shader.inputs['Roughness'])
    nm=node('ShaderNodeNormalMap',-513,-163)
    nm.inputs['Strength'].default_value=strength
    links.new(z.outputs[0],nm.inputs['Color']);links.new(nm.outputs[0],shader.inputs['Normal'])
    return m

def blender_axis(arr):
    a=arr[:,[0,2,1]].copy()
    a[:,1]*=-1
    return a

def make_one(key,low,parent):
    title='39_'+key+('_low' if low else '')
    info,parts=read_mesh(ART/(title+'.39mesh'))
    mesh=bpy.data.meshes.new(title)
    vertices=[]
    normals=[]
    uvs=[]
    faces=[]
    mats=[]
    idx=0
    for m,(p,n,t,uv,f) in parts.items():
        mesh.materials.append(material(m))
        vertices.append(blender_axis(p))
        normals.append(blender_axis(n))
        uv=uv.copy()
        uv[:,1]=1-uv[:,1]
        uvs.append(uv)
        faces.append(f[:,[0,2,1]]+idx)
        mats.append(np.full(len(f),len(mats),dtype='i4'))
        idx+=len(p)
    vertices=np.vstack(vertices)
    normals=np.vstack(normals)
    triangles=np.vstack(faces)
    mesh.from_pydata(vertices.tolist(),[],triangles.tolist(),shade_flat=False)
    changed=mesh.validate(verbose=False)
    assert not changed,(title,'网格被修正')
    mesh.polygons.foreach_set('material_index',np.concatenate(mats))
    layer=mesh.uv_layers.new(name='39_工艺UV',do_init=False)
    layer.data.foreach_set('uv',np.vstack(uvs)[triangles.flatten()].flatten())
    mesh.update()
    mesh.normals_split_custom_set_from_vertices(normals.tolist())
    obj=bpy.data.objects.new(title,mesh)
    parent.objects.link(obj)
    obj['原件']=catalog[key]['title']
    obj['运行轴']='(Blender x, Blender z, -Blender y)'
    obj['运行尺寸（米）']=info['size']
    obj['简化档']=bool(low)
    obj.hide_set(low)
    obj.hide_render=low
    if not low:
        for name,pos in info['hooks'].items():
            mark=bpy.data.objects.new(title+'_'+name,None)
            mark.empty_display_type='ARROWS'
            mark.empty_display_size=.045 if key.startswith('bowl') else .16
            mark.location=(pos[0],-pos[2],pos[1])
            mark.parent=obj
            mark['运行挂点']=name
            parent.objects.link(mark)
    return obj

def make_family(title,keys):
    clear()
    root=bpy.context.scene.collection
    helper=bpy.data.texts.new('39_打开说明')
    helper.write('每件一组，首组可见。切换集合的眼睛图标，在组内选择原件或 _low。全部以米为单位，模型原点重合，按装配点建模。位移、旋转均为零，缩放均为一。没有外部人物与链接，贴图均打包。可按材质或松散块分离网格。\n')
    for i,key in enumerate(keys):
        parent=bpy.data.collections.new('39_'+key+'_'+catalog[key]['title'])
        root.children.link(parent)
        hi=make_one(key,False,parent)
        make_one(key,True,parent)
        bpy.context.view_layer.layer_collection.children[parent.name].hide_viewport=i!=0
        parent.hide_render=i!=0
        if i==0:
            hi.select_set(True)
            bpy.context.view_layer.objects.active=hi
            for screen in bpy.data.screens:
                for a in screen.areas:
                    if a.type=='VIEW_3D':
                        r=a.spaces.active.region_3d
                        r.view_distance=max(.48,max(hi.dimensions)*1.83)
                        r.view_location=hi.dimensions*0
                        r.view_location.z=hi.dimensions.z*.46
                        a.spaces.active.clip_start=.001
                        a.spaces.active.shading.color_type='MATERIAL'
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE/(title+'.blend')),compress=True,relative_remap=False)

def check_family(title,keys):
    bpy.ops.wm.open_mainfile(filepath=str(BASE/(title+'.blend')),load_ui=False,use_scripts=False)
    assert bpy.context.scene.unit_settings.scale_length==1.
    assert not bpy.data.libraries
    for im in bpy.data.images:
        assert im.packed_file is not None,(title,im.name)
        assert tuple(im.size)==(512,512)
        assert im.filepath.startswith('//39_')
        assert any(im.pixels[i]>.04 for i in range(0,64,4))
    for key in keys:
        for ver in ('high','low'):
            meta=catalog[key][ver]
            obj=bpy.data.objects[meta['key']]
            assert obj.matrix_local.is_identity
            assert len(obj.data.uv_layers)==1 and len(obj.data.polygons)==meta['triangles']
            assert all(m.name.startswith('39_') for m in obj.data.materials)
            assert max(abs(u-v) for u,v in zip(meta['size'],(obj.dimensions.x,obj.dimensions.z,obj.dimensions.y)))<.000004
            if ver=='high':
                assert len(obj.children)==len(meta['hooks'])
                for mark in obj.children:
                    p=mark.location
                    expect=meta['hooks'][mark['运行挂点']]
                    assert max(abs(u-v) for u,v in zip(expect,(p.x,p.z,-p.y)))<.000003
    print('母件复开',title,'原件',len(keys),'网格',len(bpy.data.meshes),'打包纹理',len(bpy.data.images),'挂点',sum(len(catalog[k]['high']['hooks']) for k in keys),'通过',flush=True)

args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for title,keys in families.items():
    if args and title not in args and 'check' not in args:continue
    if 'check' not in args:make_family(title,keys)
    check_family(title,keys)
print('工坊检查结束')
