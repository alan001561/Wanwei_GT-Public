"""从本组米制几何写出可拆、可重编的原件。无烘焙，无渲染，无外部脚本。"""
import bpy, os, json, math
from pathlib import Path
import numpy as np
from mathutils import Vector

root = Path(__file__).resolve().parent.parent
if root.parent.name == 'handoff':
    raise RuntimeError('固定版原件只读，请在独立工作版重制')
art = root / 'project/districts/glass_deep/43_hearthwheel/art43'
idx = json.loads((art / '43_models.json').read_text(encoding='utf-8'))
store = (art / '43_models.bin').read_bytes()
out = root / 'sources/43_masters.blend'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
if hasattr(bpy.context.preferences.filepaths,'file_preview_type'):
    bpy.context.preferences.filepaths.file_preview_type='NONE'
scene = bpy.context.scene
scene.name='43_千轮灶栈原件架'
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=1.0
scene.unit_settings.length_unit='METERS'
scene['交换坐标']='岛内 (x,y,z) 对应此处 (x,-z,y)，米。主件网格局部原点在安装心，父空物只供展架定位。'
scene['分组']='传动、悬运、食作、构筑。每个母件的高低档共享同一个安装心。'
def col(name,parent):
    c=bpy.data.collections.new(name)
    parent.children.link(c)
    return c
def tex(name,space):
    img=bpy.data.images.load(str(art/name))
    img.colorspace_settings.name=space
    img.pack()
    img.filepath_raw='//../project/districts/glass_deep/43_hearthwheel/art43/'+name
    for item in img.packed_files:
        item.filepath=img.filepath_raw
    return img
tone=tex('43_tones.png','sRGB')
grip=tex('43_grip.png','Non-Color')
materials=[]
for i,title in enumerate(idx['materials']):
    m=bpy.data.materials.new('43_%02d_%s'%(i,title)); m.use_nodes=True
    nodes=m.node_tree.nodes
    links=m.node_tree.links
    surf=nodes.get('Principled BSDF')
    surf.location=(80,100)
    nodes.get('Material Output').location=(480,100)
    def node(kind,x,y):
        n=nodes.new('ShaderNode'+kind); n.location=(x,y); return n
    coord=node('TexCoord',-1650,190)
    uv=node('VectorMath',-1410,190);uv.operation='FRACTION'
    links.new(coord.outputs['UV'],uv.inputs[0])
    scale=node('VectorMath',-1210,190);scale.operation='MULTIPLY_ADD'
    scale.inputs[1].default_value=(.247,.247,1)
    scale.inputs[2].default_value=(i%4*.25+.0015,(3-i//4)*.25+.0015,0)
    links.new(uv.outputs[0],scale.inputs[0])
    img=node('TexImage',-1000,440);img.image=tone
    phys=node('TexImage',-1000,-20);phys.image=grip
    for n in [img,phys]:links.new(scale.outputs[0],n.inputs[0])
    wear=node('Attribute',-855,699);wear.attribute_name='43_磨耗'
    mul=node('MixRGB',-425,423);mul.blend_type='MULTIPLY';mul.inputs['Fac'].default_value=1
    links.new(wear.outputs['Fac'],mul.inputs[2]);links.new(img.outputs['Color'],mul.inputs[1])
    links.new(mul.outputs[0],surf.inputs['Base Color'])
    sep=node('SeparateXYZ',-621,-27);links.new(phys.outputs[0],sep.inputs[0])
    links.new(sep.outputs[2],surf.inputs['Roughness'])
    inv=node('Math',-428,-264);inv.operation='SUBTRACT';inv.inputs[0].default_value=1
    links.new(sep.outputs[1],inv.inputs[1])
    merge=node('CombineXYZ',-371,-103);merge.inputs[2].default_value=1
    links.new(sep.outputs[0],merge.inputs[0]);links.new(inv.outputs[0],merge.inputs[1])
    normal=node('NormalMap',-161,-99);normal.inputs['Strength'].default_value=.74
    links.new(merge.outputs[0],normal.inputs['Color'])
    links.new(normal.outputs[0],surf.inputs['Normal'])
    surf.inputs['Metallic'].default_value=.66 if i in [3,4] else .04
    if i==15:
        links.new(img.outputs[0],surf.inputs['Emission Color'])
        surf.inputs['Emission Strength'].default_value=1.26
    materials.append(m)

def transform(v):return [v[0],-v[2],v[1]]
def translate(a):
    v=a[:,[0,2,1]].copy();v[:,1]*=-1
    return np.ascontiguousarray(v)

parents={k:col('43_'+k,scene.collection) for k in ['传动','悬运','食作','构筑']}
slots={k:0 for k in parents}
for key,row in idx['models'].items():
    name=key+'_'+row['title'];group=row['group']
    rack=col(name,parents[group])
    base=bpy.data.objects.new(key+'_安装心',None)
    rack.objects.link(base);base.empty_display_size=.16;base.empty_display_type='PLAIN_AXES'
    i=slots[group];slots[group]+=1
    space={'传动':6,'悬运':5,'食作':3,'构筑':14}[group]
    base.location=(i%7*space,{'传动':0,'悬运':-34,'食作':-41,'构筑':-63}[group]-space*(i//7),0)
    if key=='43_crown':base.location=(-23,0,0)
    base['原件编号']=key;base['用途']=row['title'];base['轴向']=row.get('axis','Y')
    for p in row['hooks']:
        e=bpy.data.objects.new(key+'_'+p['name'],None);rack.objects.link(e)
        e.parent=base;e.location=transform(p['p']);e.empty_display_type='SINGLE_ARROW'
        e.empty_display_size=.17;e.rotation_mode='QUATERNION'
        e.rotation_quaternion=Vector(transform(p['axis'])).to_track_quat('Z','Y')
        e['挂点']=p['name'];e['岛内方向']=p['axis']
    for quality in ['H','L']:
        desc=row[quality]
        v=np.frombuffer(store,'<f4',count=desc['n']*10,offset=desc['offset']).reshape((-1,10))
        ids=np.frombuffer(store,'<u4',count=desc['t']*3,offset=desc['offset']+desc['n']*40).reshape((-1,3))
        pts,src,weld=np.unique(translate(v[:,:3]).round(6),axis=0,return_index=True,return_inverse=True)
        faces=weld[ids]
        if (faces[:,0]==faces[:,1]).any() or (faces[:,1]==faces[:,2]).any() or (faces[:,0]==faces[:,2]).any():
            raise ValueError('合点后存在零长边 '+key+' '+quality)
        objname=key+'_'+quality
        me=bpy.data.meshes.new(objname)
        me.from_pydata(pts.tolist(),[],faces.tolist(),shade_flat=False)
        me.update()
        uv=me.uv_layers.new(name='43_米制展开')
        flat=ids.reshape(-1)
        uvs=np.ascontiguousarray(v[flat,6:8]);uvs[:,1]=1-uvs[:,1]
        uv.data.foreach_set('uv',uvs.ravel())
        att=me.attributes.new('43_磨耗','FLOAT','CORNER')
        att.data.foreach_set('value',np.ascontiguousarray(v[flat,9]))
        me.normals_split_custom_set(translate(v[flat,3:6]).tolist())
        fmat=v[ids[:,0],8].astype('int32')
        used,material_ids=np.unique(fmat,return_inverse=True)
        for mi in used:me.materials.append(materials[mi])
        me.polygons.foreach_set('material_index',material_ids.astype('int32'))
        for start,part in desc['parts']:me['分件_%06d'%start]=part
        obj=bpy.data.objects.new(objname,me);obj.parent=base;rack.objects.link(obj)
        obj['原件编号']=key;obj['细度']=quality;obj['安装原点']='本地 (0,0,0)'
        obj.hide_viewport=quality=='L';obj.hide_render=quality=='L'
        if quality=='H':obj.asset_mark()
bpy.ops.wm.save_as_mainfile(filepath=str(out),compress=True,copy=True,relative_remap=False)
print('写入本区原件',len(idx['models']),'双档，材质',len(materials),'字节',out.stat().st_size)
