"""Blender 后台制件。仅写本组。无需插件、渲染、烘焙或外来脚本。"""
from pathlib import Path
import sys, json, struct, hashlib, zipfile, importlib
import bpy
import numpy as np

HERE=Path(__file__).resolve().parent
WORK=HERE.parent.parent
sys.path.insert(0,str(HERE))
sys.dont_write_bytecode=True
artisan=importlib.import_module('42_curves').Artisan
bank=importlib.import_module('42_littoral').catalogue()+importlib.import_module('42_craft').catalogue()
textures=importlib.import_module('42_materials').make_textures()
# 重制只落到单独的本组临时目录，重复运行不覆盖工作原件、硬链接或已封版证据。
import tempfile
temp_root=WORK/'.local'
temp_root.mkdir(exist_ok=True)
stage=Path(tempfile.mkdtemp(prefix='42_rebuild_',dir=temp_root))
ART=stage/'project/districts/glass_deep/42_inkreef/art'
output=stage/'sources/atelier'
MAPS=output/'42_maps'
ART.mkdir(parents=True)
MAPS.mkdir(parents=True)
scene=bpy.context.scene
scene.name='42_珊庭工坊'
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=1.
bpy.context.preferences.filepaths.save_version=0
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob,do_unlink=True)
for collection in list(bpy.data.collections):
    bpy.data.collections.remove(collection)
for mat in list(bpy.data.materials):
    bpy.data.materials.remove(mat)


def blob(data):
    return hashlib.sha256(data).hexdigest()


def kit(path):
    return zipfile.ZipFile(path,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=3)


def add(z,key,data,compress=True):
    h=zipfile.ZipInfo(key,(2026,12,27,0,0,0))
    z.writestr(h,data,compress_type=zipfile.ZIP_DEFLATED if compress else zipfile.ZIP_STORED,compresslevel=3 if compress else None)


def mkmat(name,ap,rp,metal,rough):
    mat=bpy.data.materials.new('42_'+name)
    mat.use_nodes=True
    mat.roughness=rough
    mat.metallic=metal
    ns=mat.node_tree.nodes
    link=mat.node_tree.links.new
    p=ns.get('Principled BSDF')
    p.location=(340,10)
    ns.get('Material Output').location=(680,10)
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    def pic(path,x,y,raw):
        im=bpy.data.images.load(str(path))
        im.colorspace_settings.name='Non-Color' if raw else 'sRGB'
        im.filepath='//42_maps/'+path.name
        buf=path.read_bytes()
        im.pack(data=buf,data_len=len(buf))
        node=ns.new('ShaderNodeTexImage')
        node.image=im
        node.location=(x,y)
        return node
    a=pic(ap,-790,430,False)
    r=pic(rp,-790,-230,True)
    col=ns.new('ShaderNodeVertexColor')
    col.layer_name='42_tint'
    col.location=(-765,105)
    mix=ns.new('ShaderNodeMixRGB')
    mix.blend_type='MULTIPLY'
    mix.inputs[0].default_value=1.
    mix.location=(-270,308)
    link(a.outputs[0],mix.inputs[1])
    link(col.outputs[0],mix.inputs[2])
    link(mix.outputs[0],p.inputs['Base Color'])
    if name=='paper':
        link(mix.outputs[0],p.inputs['Emission Color'])
        p.inputs['Emission Strength'].default_value=1.27
    split=ns.new('ShaderNodeSeparateXYZ')
    split.location=(-476,-140)
    link(r.outputs[0],split.inputs[0])
    link(split.outputs[2],p.inputs['Roughness'])
    cmb=ns.new('ShaderNodeCombineXYZ')
    cmb.location=(-245,-220)
    link(split.outputs[0],cmb.inputs[0])
    link(split.outputs[1],cmb.inputs[1])
    cmb.inputs[2].default_value=1.
    normal=ns.new('ShaderNodeNormalMap')
    normal.location=(2,-209)
    link(cmb.outputs[0],normal.inputs['Color'])
    link(normal.outputs[0],p.inputs['Normal'])
    return mat


def axis(p):
    return [float(p[0]),-float(p[2]),float(p[1])]


def save_object(key,label,role,m,low,pack,catalog):
    name='42_'+key+('_L' if low else '_H')
    col=bpy.data.collections.new(name+'_'+label)
    scene.collection.children.link(col)
    vertices=[]
    faces=[]
    data=[]
    mats=[]
    slots=[]
    chunks=bytearray()
    surfaces=[]
    for i,(mat,part) in enumerate(m.parts.items()):
        d,n,f=part.finish()
        surfaces.append([mat,len(d),len(f)*3])
        # 文件块是米制顶点、单位法线、UV、线性颜色和 Godot 顺时针三角形。
        for stream in [d[:,:3],n,d[:,3:5],d[:,5:8],f[:,[0,2,1]]]:
            chunks.extend(np.ascontiguousarray(stream).tobytes())
        faces.extend((f+len(vertices)).tolist())
        vertices.extend([axis(p) for p in d])
        data.append(d)
        slots.extend([i]*len(f))
        mats.append(materials[mat])
    msh=bpy.data.meshes.new(name)
    msh.from_pydata(vertices,[],faces)
    for mat in mats: msh.materials.append(mat)
    msh.polygons.foreach_set('material_index',np.array(slots,'i'))
    msh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    d=np.vstack(data)
    uv=msh.uv_layers.new(name='42_uv0')
    uv_data=d[np.asarray(faces).reshape(-1),3:5].copy()
    uv_data[:,1]=1.-uv_data[:,1]
    uv.data.foreach_set('uv',np.ascontiguousarray(uv_data).ravel())
    tint=msh.color_attributes.new(name='42_tint',type='FLOAT_COLOR',domain='POINT')
    tint.data.foreach_set('color',np.column_stack([d[:,5:8],np.ones(len(d),'f')]).astype('f').ravel())
    msh.update()
    assert not msh.validate(verbose=False,clean_customdata=False), name
    ob=bpy.data.objects.new(name,msh)
    col.objects.link(ob)
    ob['原名']=label
    ob['用途']=role
    ob['单位']='1 m'
    ob['档位']='低' if low else '近'
    ob['原件']='42_inkreef/'+key
    ob.asset_mark()
    ob.asset_data.author='42_inkreef'
    ob.asset_data.description=label+' · '+role+' · 米制归一'
    for pin,xyz in m.sockets.items():
        hook=bpy.data.objects.new(name+'_'+pin,None)
        hook.empty_display_type='ARROWS'
        hook.empty_display_size=.067
        hook.parent=ob
        hook.location=axis(xyz)
        col.objects.link(hook)
    # 独件都在自身原点。打开文件切换集合可逐一检查，无需反向应用展台变换。
    col.hide_viewport = name!='42_stove_H'
    col.hide_render = col.hide_viewport
    bound_min=d[:,:3].min(0)
    bound_max=d[:,:3].max(0)
    info=dict(name=name,file=name+'.bin',surfaces=surfaces,sha256=blob(chunks),
              dimensions_m=np.round(bound_max-bound_min,5).astype(float).tolist(),
              min_xyz=bound_min.tolist(),max_xyz=bound_max.tolist(),
              vertices=len(vertices),triangles=len(faces),sockets=m.sockets)
    assert abs(float(bound_min[1]))<.00001 and m.sockets
    add(pack,info['file'],chunks)
    catalog['models'][key]['low' if low else 'high']=info


with kit(ART/'42_atelier.reef') as pack:
    catalog=dict(owner='42_inkreef',revision=1,unit='m',basis='X,Y,Z',materials={},models={})
    materials={}
    for name,(base,detail,metal,rough) in textures.items():
        paths=[]
        for ch,buf in [('color',base),('rg_rough',detail)]:
            path=MAPS/('42_'+name+'_'+ch+'.png')
            path.write_bytes(buf)
            add(pack,path.name,buf,False)
            paths.append(path)
        materials[name]=mkmat(name,*paths,metal,rough)
        catalog['materials'][name]=dict(base=paths[0].name,detail=paths[1].name,
            metal=metal,rough=rough,sha256=[blob(base),blob(detail)])
    for key,label,role,fn in bank:
        catalog['models'][key]=dict(title=label,role=role)
        for low in [False,True]:
            m=artisan(low)
            fn(m)
            m.sit()
            save_object(key,label,role,m,low,pack,catalog)
        hi,lo=[catalog['models'][key][s] for s in ('high','low')]
        print(key,label,'H/L',hi['triangles'],lo['triangles'])
        assert lo['triangles']<hi['triangles'],key
    add(pack,'42_catalog.json',json.dumps(catalog,ensure_ascii=False,separators=(',',':')).encode())
(output/'42_catalog.json').write_text(json.dumps(catalog,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(output/'42_atelier.blend'),compress=True,relative_remap=False)
print('42 REBUILD',stage.relative_to(WORK).as_posix())
print('42 ORIGINALS',len(bank),'VARIANTS',2*len(bank),'MAPS',len(textures)*2)
