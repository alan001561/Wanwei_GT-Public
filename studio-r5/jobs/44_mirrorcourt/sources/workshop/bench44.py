"""Blender 4.5 后台建模。只读同目录自制参数，打包纹理，逐件回读。"""
import bpy
import math
from pathlib import Path
import sys
import json
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from garden44 import Geo,items,FIELDS,SRC
from field44 import require_working_files,OUT
DEST=HERE.parent/'masters'

def native(p):
    return (float(p[0]),-float(p[2]),float(p[1]))
def linear(b):
    v=b/255
    return ((v+.055)/1.055)**2.4 if v>.04045 else v/12.92
def picture(i,kind):
    p=SRC/f'44_{FIELDS[i][0]}_{kind}.png'
    old=bpy.data.images.get(p.name)
    if old:return old
    image=bpy.data.images.load(str(p),check_existing=False)
    image.colorspace_settings.name='sRGB' if kind=='base' else 'Non-Color'
    image.pack()
    image.filepath_raw='//../workshop/maps/'+p.name
    for packed in image.packed_files:packed.filepath=image.filepath_raw
    return image
def material(m):
    i,c=m
    name='44_'+FIELDS[i][1]+'_'+c
    if bpy.data.materials.get(name):return bpy.data.materials[name]
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    tint=tuple(linear(n) for n in bytes.fromhex(c))+(1.,)
    mat.diffuse_color=tint;mat.metallic=FIELDS[i][5];mat.roughness=FIELDS[i][4]
    tree=mat.node_tree
    bs=tree.nodes.get('Principled BSDF'); link=tree.links.new
    bs.inputs['Metallic'].default_value=mat.metallic
    bs.inputs['Roughness'].default_value=mat.roughness
    def node(t,pos,name):
        new=tree.nodes.new(t);new.location=pos;new.label=name
        return new
    img=node('ShaderNodeTexImage',(-1011,506),'中性色场')
    img.image=picture(i,'base')
    tintnode=node('ShaderNodeMixRGB',(-585,526),'材料本色 × 细纹')
    tintnode.blend_type='MULTIPLY';tintnode.inputs[0].default_value=1.
    tintnode.inputs[2].default_value=tuple(v/.587 for v in tint[:3])+(1.,)
    link(img.outputs['Color'],tintnode.inputs[1]);link(tintnode.outputs[0],bs.inputs['Base Color'])
    normal=node('ShaderNodeTexImage',(-1011,-226),'切线法线')
    normal.image=picture(i,'nrm')
    n=node('ShaderNodeNormalMap',(-553,-255),'浅浮雕')
    n.inputs['Strength'].default_value=.56
    link(normal.outputs[0],n.inputs['Color']);link(n.outputs[0],bs.inputs['Normal'])
    packed=node('ShaderNodeTexImage',(-1011,129),'蓝通道粗糙度')
    packed.image=picture(i,'rm'); packed.image.alpha_mode='CHANNEL_PACKED'
    separate=node('ShaderNodeSeparateColor',(-592,147),'粗糙度')
    link(packed.outputs[0],separate.inputs[0]);link(separate.outputs[2],bs.inputs['Roughness'])
    return mat
def make_lod(code,lod,func):
    geo=Geo(lod);func(geo)
    v,n,tri,mask=geo.arrays()
    keys=np.array(geo.g)[mask]
    col=bpy.data.collections.new(code+'_'+('近','中','远')[lod])
    bpy.context.scene.collection.children.link(col)
    col.hide_viewport=col.hide_render=bool(lod)
    count=0
    for k in dict.fromkeys(keys):
        f=tri[keys==k]
        idx,rev=np.unique(f,return_inverse=True)
        pts=[native(v[i]) for i in idx]
        name=code+'_'+str(lod)+'_'+k
        data=bpy.data.meshes.new(name)
        data.from_pydata(pts,[],rev.reshape((-1,3)).tolist(),shade_flat=False)
        assert not data.validate(verbose=False),name
        data.update()
        ob=bpy.data.objects.new(name,data)
        col.objects.link(ob)
        uv=data.uv_layers.new(name='44_米制展开')
        uvdata=v[f.reshape(-1),3:5].copy()
        uvdata[:,1]=1.-uvdata[:,1]
        uv.data.foreach_set('uv',uvdata.ravel())
        refs=list(dict.fromkeys(geo.t[a] for a in f[:,0]))
        for m in refs:data.materials.append(material(m))
        data.polygons.foreach_set('material_index',np.array([refs.index(geo.t[a]) for a in f[:,0]],dtype='i'))
        data.normals_split_custom_set_from_vertices([native(n[i]) for i in idx])
        ob['44_米制']=True
        ob['44_作用']=items[code][1]
        count+=len(data.polygons)
    if lod==0:
        pins=bpy.data.collections.new('44_挂点')
        bpy.context.scene.collection.children.link(pins)
        for key,(pos,axis) in geo.socket.items():
            pin=bpy.data.objects.new('44_'+key,None)
            pins.objects.link(pin)
            pin.location=native(pos)
            pin.empty_display_type='ARROWS';pin.empty_display_size=.065
            pin['44_朝向']=native(axis)
    return count
def verify(code,counts):
    bpy.ops.wm.open_mainfile(filepath=str(DEST/(code+'.blend')),load_ui=False,use_scripts=False)
    counts2=[0,0,0]
    for ob in bpy.context.scene.objects:
        if ob.type!='MESH':continue
        assert all(abs(s-1.)<1.e-6 for s in ob.scale) and ob.location.length==0 and sum(abs(s) for s in ob.rotation_euler)==0
        assert len(ob.data.uv_layers)==1 and ob.data.materials
        assert not ob.data.validate(verbose=False)
        for mat in ob.data.materials:assert mat.use_nodes and mat.name.startswith('44_')
        idx=int(ob.name.split('_')[2])
        counts2[idx]+=len(ob.data.polygons)
    assert counts==counts2 and counts[0]>counts[1]>counts[2]
    assert len(bpy.data.collections['44_挂点'].objects)>0
    imgs=[img for img in bpy.data.images if img.name.startswith('44_')]
    assert imgs and all(img.packed_file and img.filepath_raw.startswith('//') for img in imgs)
    print('回读',code,'分件',len(bpy.data.objects),'三角面',counts2,'已嵌纹理',len(imgs),'挂点',len(bpy.data.collections['44_挂点'].objects),'变换=单位')
def one(code):
    require_working_files(DEST/(code+'.blend'))
    DEST.mkdir(exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name=code+'_'+items[code][0]
    sc.unit_settings.system='METRIC'
    sc.unit_settings.length_unit='METERS'
    sc.unit_settings.scale_length=1.
    sc['44_转换']='Godot (X,Y,Z) → Blender (X,-Z,Y)，米制，原点为接触点或铰链'
    counts=[make_lod(code,lod,items[code][2]) for lod in range(3)]
    bpy.context.view_layer.update()
    objs=[obj for obj in bpy.context.view_layer.objects if obj.type=='MESH' and not obj.hide_get()]
    if objs:
        pts=np.array([list(pt) for ob in objs for pt in ob.bound_box])
        mn=pts.min(axis=0);mx=pts.max(axis=0)
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type=='VIEW_3D':
                    reg=area.spaces.active.region_3d
                    reg.view_distance=float(max(mx-mn)*1.916)
                    reg.view_location=(mx+mn)*.5
                    area.spaces.active.shading.color_type='MATERIAL'
                    area.spaces.active.overlay.show_extras=False
    bpy.ops.wm.save_as_mainfile(filepath=str(DEST/(code+'.blend')),compress=True,relative_remap=False)
    verify(code,counts)
argv=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
masters=['44_casement','44_pod','44_cake']
if argv==['--check-only']:
    catalog=json.loads((OUT/'44_catalog.json').read_text(encoding='utf8'))
    for code in masters:
        verify(code,[lod['triangles'] for lod in catalog[code]['lod']])
    print('44_BLENDER_READ_PASS')
else:
    for code in argv or masters:
        if code not in masters:raise ValueError("请指定本组已有母件")
        one(code)
