"""Blender 4.5 后台建档和回读，零渲染。"""
import bpy,json,sys,os
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
if (ROOT/'ready.json').exists() and '--verify-only' not in sys.argv:
    raise RuntimeError('固定版只支持后台回读。请在独立编辑目录中重新建档。')
S=ROOT/'sources'; TEMP=ROOT/'scratch/mesh'
read=lambda path:json.loads(path.read_text(encoding='utf8'))
kit=read(S/'masters/41_母件尺寸与锚点.json');names=kit['names'];meta=kit['models']
tiles=read(S/'surfaces/41_工艺.json')['names']
file=S/'masters/41_桂柱白石城.blend'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.file_preview_type='NONE'
materials={}

def surface(index):
    if index in materials:return materials[index]
    tile=tiles[index];mat=bpy.data.materials.new('41_'+tile[1]);mat.use_nodes=True
    nodes=mat.node_tree.nodes;link=mat.node_tree.links.new
    bsdf=nodes.get('Principled BSDF');bsdf.location=(215,30);nodes.get('Material Output').location=(540,30)
    for slot in ('base','nrm'):
        path=S/f'surfaces/41_{tile[0]}_{slot}.png';image=bpy.data.images.load(str(path),check_existing=True)
        image.colorspace_settings.name='sRGB' if slot=='base' else 'Non-Color';image.alpha_mode='CHANNEL_PACKED'
        image.pack();image.filepath_raw='//../surfaces/'+path.name
        tex=nodes.new('ShaderNodeTexImage');tex.image=image;tex.location=(-727,377 if slot=='base' else -37);tex.extension='REPEAT'
        if slot=='base':
            mask=nodes.new('ShaderNodeVertexColor');mask.layer_name='手工染色';mask.location=(-403,580)
            mix=nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1.;mix.location=(-135,356)
            link(tex.outputs['Color'],mix.inputs[1]);link(mask.outputs['Color'],mix.inputs[2]);link(mix.outputs['Color'],bsdf.inputs['Base Color'])
            if tile[0]=='light':link(mix.outputs['Color'],bsdf.inputs['Emission Color']);bsdf.inputs['Emission Strength'].default_value=1.4
        else:
            normal=nodes.new('ShaderNodeNormalMap');normal.location=(-162,-238);normal.inputs['Strength'].default_value=.69
            link(tex.outputs['Color'],normal.inputs['Color']);link(normal.outputs['Normal'],bsdf.inputs['Normal']);link(tex.outputs['Alpha'],bsdf.inputs['Roughness'])
    bsdf.inputs['Metallic'].default_value=.54 if tile[0]=='gold' else 0.
    mat.diffuse_color=tuple((int(tile[2][i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    materials[index]=mat;return mat

def convert(x):return (float(x[0]),float(-x[2]),float(x[1]))

def makepart(key,section,arr,collection,root):
    co=arr[:,[0,2,1]].copy();co[:,1]*=-1
    vertices,ind=np.unique(np.round(co,6),axis=0,return_inverse=True);ind=ind.reshape(-1,3)
    valid=(ind[:,0]!=ind[:,1])&(ind[:,1]!=ind[:,2])&(ind[:,2]!=ind[:,0]);ind=ind[valid];arr=arr.reshape(-1,3,12)[valid].reshape(-1,12)
    label='41_'+key+'_'+section
    me=bpy.data.meshes.new(label);me.from_pydata(vertices.tolist(),[],ind.tolist());me.update()
    ms,mi=np.unique(arr[::3,11].astype('int32'),return_inverse=True)
    for i in ms:me.materials.append(surface(int(i)))
    me.polygons.foreach_set('material_index',mi.reshape(-1).astype(np.int32));me.polygons.foreach_set('use_smooth',np.ones(len(ind),dtype=np.bool_))
    uv=me.uv_layers.new(name='实尺纹理');tc=arr[:,6:8].copy();tc[:,1]=1-tc[:,1];uv.data.foreach_set('uv',tc.ravel())
    tint=me.color_attributes.new(name='手工染色',type='FLOAT_COLOR',domain='CORNER');rgb=np.ones((len(arr),4),np.float32);rgb[:,:3]=arr[:,8:11];tint.data.foreach_set('color',rgb.ravel())
    normal=arr[:,[3,5,4]].copy();normal[:,1]*=-1;me.normals_split_custom_set(normal.tolist())
    obj=bpy.data.objects.new(label,me);collection.objects.link(obj);obj.parent=root;return obj

def collection(scene,name):
    group=bpy.data.collections.new(name);scene.collection.children.link(group);return group

def build():
    for num,(name,title) in enumerate(names.items()):
        sc=bpy.context.scene if num==0 else bpy.data.scenes.new('41_'+title)
        sc.name='41_'+title;sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1;sc.unit_settings.length_unit='METERS'
        root=bpy.data.objects.new('41_'+title+'_原尺寸',None);sc.collection.objects.link(root);root.empty_display_type='PLAIN_AXES';root.empty_display_size=.2
        root['单位']='米';root['方向']='运行时 X,Y,Z 映射为 Blender X,-Z,Y';root['运行标识']='41_'+name
        for lo in (False,True):
            key=name+('_lo' if lo else '');data=read(TEMP/(key+'.json'));verts=np.fromfile(TEMP/(key+'.bin'),dtype=np.float32).reshape(-1,12)
            group=collection(sc,'41_'+title+('_低档' if lo else '_近景'));sections=data['sections']+[['结束',len(verts)]]
            for (part,a),(_,b) in zip(sections,sections[1:]):
                if a<b:makepart(key,part,verts[a:b],group,root)
            group.hide_viewport=lo;group.hide_render=lo
        group=collection(sc,'41_'+title+'_挂点')
        for tag,pos in meta[name]['pins'].items():
            marker=bpy.data.objects.new('41_'+title+'_'+tag,None);marker.empty_display_type='ARROWS';marker.empty_display_size=.155;marker.location=convert(pos);marker.parent=root;group.objects.link(marker)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active;space.overlay.show_extras=False;space.shading.color_type='MATERIAL';space.region_3d.view_distance=10;space.region_3d.view_location=(0,0,2.4)
    bpy.ops.wm.save_as_mainfile(filepath=str(file),compress=True,relative_remap=False)

def verify():
    bpy.ops.wm.open_mainfile(filepath=str(file),load_ui=False)
    stats={};assert len(bpy.data.scenes)==len(names)
    for key,name in names.items():
        sc=bpy.data.scenes['41_'+name];assert sc.unit_settings.scale_length==1
        stats[key]={}
        for lo in (False,True):
            ident=key+('_lo' if lo else '');group=sc.collection.children['41_'+name+('_低档' if lo else '_近景')]
            lo3=np.array([1e6]*3);hi3=-lo3;faces=0;count=0;slot=set();norm_min=1.
            for obj in group.objects:
                assert all(abs(v-1)<1.e-6 for v in obj.scale) and obj.location.length<1.e-6 and sum(abs(v) for v in obj.rotation_euler)<1.e-6
                me=obj.data;assert me.uv_layers and me.materials;count+=1;faces+=len(me.polygons)
                pos=np.empty(len(me.vertices)*3,dtype=np.float32);me.vertices.foreach_get('co',pos);pos=pos.reshape(-1,3)[:,[0,2,1]];pos[:,2]*=-1
                norm=np.empty(len(me.polygons)*3,dtype=np.float32);me.polygons.foreach_get('normal',norm);norm_min=min(norm_min,float(np.min(np.linalg.norm(norm.reshape(-1,3),axis=1))))
                assert np.isfinite(pos).all() and norm_min>.98,(ident,obj.name,norm_min)
                lo3=np.minimum(lo3,pos.min(axis=0));hi3=np.maximum(hi3,pos.max(axis=0));slot.update(m.name for m in me.materials)
            assert np.max(np.abs(np.stack((lo3,hi3))-meta[ident]['bounds']))<.00002
            assert faces==meta[ident]['triangles'],(key,faces,meta[ident]['triangles'])
            stats[key]['低档' if lo else '近景']=dict(meshes=count,triangles=faces,size_m=np.round(hi3-lo3,6).tolist(),materials=sorted(slot),normal_min=round(norm_min,6))
        tags=sc.collection.children['41_'+name+'_挂点'].objects
        assert len(tags)==len(meta[key]['pins']);stats[key]['挂点']=list(meta[key]['pins'])
        for tag,p in meta[key]['pins'].items():assert np.max(np.abs(np.array(tags['41_'+name+'_'+tag].location)-convert(p)))<.00001
        print('母件回读',key,stats[key]['近景']['triangles'],stats[key]['低档']['triangles'],stats[key]['近景']['size_m'])
    images=[i for i in bpy.data.images if i.source=='FILE'];assert images and all(i.packed_file is not None and i.filepath.startswith('//') for i in images)
    destination=ROOT/'proof/41_blender.json'
    if '--verify-only' in sys.argv:
        home=ROOT
        if ROOT.name=='R5.41.2' and ROOT.parent.name=='handoff' and ROOT.parent.parent.name=='41_cedarpiazza':
            home=ROOT.parent.parent
        destination=home/'scratch/reports'/('41_blender_read_'+str(os.getpid())+'.json')
        destination.parent.mkdir(parents=True,exist_ok=True)
    destination.write_text(json.dumps(dict(version=bpy.app.version_string,images=len(images),scenes=stats),ensure_ascii=False,indent=2),encoding='utf8')
    print('已回读场景',len(stats),'内嵌贴图',len(images),'无渲染')
if '--verify-only' not in sys.argv:build()
verify()
