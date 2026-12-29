"""Blender 后台构建，禁止渲染。每件保持自身世界原点，排布仅用集合实例。"""
import sys, os, json, zlib, struct
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import bpy
import numpy as np
import mathutils
from paths37 import *

catalog=json.loads((SRC/'masters'/'37_catalog.json').read_text('utf-8'))
target=SRC/'masters'/'37_百榫木作.blend'
def to_blender(p):
    return p[0],-p[2],p[1]

def make_mat(i):
    mat=bpy.data.materials.new(f'37_{i:02}_{MATS[i]}')
    mat.use_nodes=True
    tree=mat.node_tree
    bs=tree.nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value=.68 if i==BRASS else 0.
    for j,(typ,pin) in enumerate([('color','Base Color'),('roughness','Roughness'),('normal','Normal')]):
        image=bpy.data.images.load(str(TEX/f'37_{i:02}_{typ}.png'))
        image.colorspace_settings.name='sRGB' if j==0 else 'Non-Color'
        image.filepath=f'//37_surfaces/37_{i:02}_{typ}.png'
        blob=(TEX/f'37_{i:02}_{typ}.png').read_bytes()
        image.pack(data=blob,data_len=len(blob))
        node=tree.nodes.new('ShaderNodeTexImage')
        node.image=image
        node.location=(-840,210-337*j)
        sock=node.outputs['Color']
        if j==2:
            normal=tree.nodes.new('ShaderNodeNormalMap')
            normal.location=(-334,-327)
            tree.links.new(sock,normal.inputs['Color'])
            sock=normal.outputs['Normal']
        if j==0:
            a=tree.nodes.new('ShaderNodeAttribute')
            a.attribute_name='37_patina'
            a.location=(-781,495)
            mix=tree.nodes.new('ShaderNodeMixRGB')
            mix.blend_type='MULTIPLY'
            mix.inputs[0].default_value=1
            mix.location=(-355,261)
            tree.links.new(a.outputs['Fac'],mix.inputs[2])
            tree.links.new(sock,mix.inputs[1])
            sock=mix.outputs[0]
            if i==LAMP:
                tree.links.new(sock,bs.inputs['Emission Color'])
                bs.inputs['Emission Strength'].default_value=.53
        tree.links.new(sock,bs.inputs[pin])
    return mat

def read_geo(path):
    d=path.read_bytes()
    total,vc,ic=struct.unpack('<III',d[:12])
    a=zlib.decompress(d[12:])
    assert len(a)==total and total==vc*40+ic*4
    p=np.frombuffer(a,'<f4',count=vc*10)
    xyz=p[:vc*3].reshape(-1,3)
    n=p[vc*3:vc*6].reshape(-1,3)
    uv=p[vc*6:vc*8].reshape(-1,2).copy()
    uv[:,1]=1-uv[:,1]
    mi=p[vc*8:].reshape(-1,2)
    tri=np.frombuffer(a,'<u4',offset=vc*40).reshape(-1,3)[:,::-1]
    assert np.isfinite(p).all() and np.max(tri)<vc
    return xyz,n,uv,mi,tri

def solid(key,title,desc,lod,coll):
    xyz,n,uv,mi,tri=read_geo(MESH/desc['file'])
    # 合并同一位置的面角，保留各自法线和 UV，可单独选中整块榫头。
    v,back=np.unique(np.round(xyz,6),axis=0,return_inverse=True)
    faces=back.ravel()[tri]
    assert not np.any(faces==np.roll(faces,1,axis=1)),key
    name=f'37_{key}_L{lod}_{title}'
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([to_blender(p) for p in v],[],faces.tolist())
    assert not mesh.validate(verbose=False),name
    uvlayer=mesh.uv_layers.new(name='37_grain')
    uvlayer.data.foreach_set('uv',uv[tri.ravel()].ravel())
    pat=mesh.attributes.new(name='37_patina',type='FLOAT',domain='CORNER')
    pat.data.foreach_set('value',mi[tri.ravel(),1].copy())
    mats=desc['materials']
    for j in mats: mesh.materials.append(materials[j])
    ids=[mats.index(int(a)) for a in mi[tri[:,0],0]]
    mesh.polygons.foreach_set('material_index',np.array(ids,dtype='i'))
    mesh.polygons.foreach_set('use_smooth',np.ones(len(ids),dtype=bool))
    mesh.normals_split_custom_set([to_blender(x) for x in n[tri.ravel()]])
    mesh.update()
    ob=bpy.data.objects.new(name,mesh)
    coll.objects.link(ob)
    ob['37_code']=key
    ob['37_lod']=lod
    ob['37_origin']='米制／本件安装面'
    ob['37_size_xyz']=[round(q-p,6) for p,q in zip(*desc['bounds'])]
    for k,(p,d) in desc['anchors'].items():
        obj=bpy.data.objects.new(f'37_{key}_L{lod}_{k}',None)
        coll.objects.link(obj)
        obj.empty_display_type='SINGLE_ARROW'
        obj.empty_display_size=.116
        obj.parent=ob
        obj.location=to_blender(p)
        obj.rotation_euler=mathutils.Vector(to_blender(d)).to_track_quat('Z','Y').to_euler()
        obj['37_anchor']=k
    return ob

def make():
    global materials
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.use_auto_save_temporary_files=False
    sc=bpy.context.scene
    sc.name='37_木作陈列'
    sc.unit_settings.system='METRIC'
    sc.unit_settings.scale_length=1.
    materials=[make_mat(i) for i in range(16)]
    for lod in range(3):
        collection=bpy.data.collections.new(f'37_档{lod}_集合实例')
        sc.collection.children.link(collection)
        collection.hide_viewport=lod>0
        collection.hide_render=lod>0
        for i,(key,spec) in enumerate(catalog.items()):
            coll=bpy.data.collections.new(f'37_{key}_L{lod}_{spec["title"]}')
            coll.use_fake_user=True
            coll.asset_mark()
            coll.asset_data.author='37_carvedbeam'
            coll.asset_data.description=f'{spec["title"]} · 米制原点 · L{lod}'
            solid(key,spec['title'],spec['lods'][lod],lod,coll)
            inst=bpy.data.objects.new('37_陈列_'+coll.name,None)
            collection.objects.link(inst)
            inst.instance_type='COLLECTION'
            inst.instance_collection=coll
            inst.empty_display_size=.18
            inst.location=((i%8-3.5)*4.55,(6-i//8)*3.33,0)
    note=bpy.data.texts.new('37_编辑说明')
    note.write('八列为各式构件。陈列仅用集合实例。每件几何自身平移、旋转为零，缩放为一。\n编辑原件可在大纲视图 Blender 文件 / 集合中将相应集合链接到新场景，改其网格及箭头挂点。\n每档可独立使用，Y 向上坐标转 Blender 为 (x,-z,y)。贴图均打包。')
    bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=False,relative_remap=False)
    # GLOB 自存文件名的固定长字串可能含有工作根。原位去除本机目录，随后独立重开检查。
    original=target.read_bytes()
    for path in (str(target),target.as_posix(),str(Path.home()/'Documents')):
        raw=path.encode()
        rel=target.name.encode() if path.endswith('.blend') else b'//'
        original=original.replace(raw+b'\0',rel.ljust(len(raw)+1,b'\0'))
    assert str(Path.home()).encode() not in original
    target.write_bytes(original)

def verify():
    bpy.ops.wm.open_mainfile(filepath=str(target),load_ui=False,use_scripts=False)
    actual=[]
    for obj in bpy.data.objects:
        if obj.type!='MESH': continue
        key=obj['37_code']
        lod=obj['37_lod']
        d=catalog[key]['lods'][lod]
        assert max(abs(e) for row in (obj.matrix_basis-mathutils.Matrix.Identity(4)) for e in row)<1e-6
        assert len(obj.data.uv_layers)==1 and len(obj.data.materials)==len(d['materials'])
        assert len(obj.data.polygons)==d['triangles']
        assert len(obj.children)==len(d['anchors'])
        for child in obj.children:
            p,q=d['anchors'][child['37_anchor']]
            assert (child.location-mathutils.Vector(to_blender(p))).length<1e-5
            assert (child.rotation_euler.to_matrix()@mathutils.Vector((0,0,1))).dot(mathutils.Vector(to_blender(q)))>.999
        bounds=np.array(list(obj.bound_box))
        size=np.ptp(bounds,axis=0)
        assert abs(size-np.array(list(obj['37_size_xyz']))[[0,2,1]]).max()<.00003
        actual.append([key,lod,len(obj.data.polygons),len(obj.children)])
    tex=[a for a in bpy.data.images if a.name.startswith('37_')]
    assert len(actual)==len(catalog)*3 and len(tex)==48
    assert all(img.packed_file and img.filepath.replace('\\','/').startswith('//37_surfaces/') for img in tex)
    assert all(p.filepath.startswith('//') for img in tex for p in img.packed_files)
    write_json(ROOT/'proof'/'37_blend_readback.json',dict(blender=bpy.app.version_string,source=target.name,
         objects=len(actual),packed=len(tex),meters=bpy.context.scene.unit_settings.scale_length,instances=sorted(actual)))
    print('37_READBACK',len(actual),'meshes',len(tex),'packed textures',sum(a[3] for a in actual),'mounts')

if '--check37' not in sys.argv: make()
verify()
