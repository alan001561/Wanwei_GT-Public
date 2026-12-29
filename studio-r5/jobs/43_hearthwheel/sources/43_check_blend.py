"""在第二次无窗口进程中回读独立可编辑母件、材质槽、单位和挂点。"""
from pathlib import Path
import bpy,json,math,hashlib
from mathutils import Vector
root=Path(__file__).resolve().parent.parent
bpy.ops.wm.open_mainfile(filepath=str(root/'sources/43_masters.blend'),load_ui=False,use_scripts=False)
db=json.loads((root/'project/districts/glass_deep/43_hearthwheel/art43/43_models.json').read_text(encoding='utf-8'))
assert bpy.context.scene.unit_settings.scale_length==1 and bpy.context.scene.unit_settings.system=='METRIC'
assert len([i for i in bpy.data.images if i.packed_file and i.name.startswith('43_')])==2
records=[]
for key,meta in db['models'].items():
    hooks=[o for o in bpy.data.objects[key+'_安装心'].children if '挂点' in o]
    assert len(hooks)==len(meta['hooks']),key
    for p in meta['hooks']:
        obj=next(o for o in hooks if o['挂点']==p['name'])
        x,y,z=p['p'];assert (obj.location-Vector((x,-z,y))).length<.00001,key
        x,y,z=p['axis'];assert (obj.rotation_quaternion@Vector((0,0,1))-Vector((x,-z,y))).length<.0001,key
    record={'id':key,'用途':meta['title'],'组':meta['group'],'挂点':len(hooks)}
    for lod in ['H','L']:
        ob=bpy.data.objects[key+'_'+lod]
        assert ob.scale[:]==(1,1,1) and ob.rotation_euler[:]==(0,0,0) and ob.location[:]==(0,0,0)
        assert ob.hide_render==(lod=='L') and ob.hide_viewport==(lod=='L')
        mesh=ob.data
        assert len(mesh.uv_layers)==1 and mesh.has_custom_normals
        assert mesh.attributes['43_磨耗'].domain=='CORNER'
        assert len(mesh.polygons)==meta[lod]['t']
        assert all(m.use_nodes and m.name.startswith('43_') for m in mesh.materials)
        dx,dy,dz=ob.dimensions
        dims=[dx,dz,dy]
        for i in range(3):assert abs(dims[i]-(meta[lod]['max'][i]-meta[lod]['min'][i]))<.00001,key
        record[lod]={'实尺XYZ米':[round(x,6) for x in dims],'面':len(mesh.polygons),'材质槽':len(mesh.materials),'顶点':len(mesh.vertices)}
    assert record['L']['面']<record['H']['面']
    records.append(record)
if root.parent.name=='handoff':
    expected=json.loads((root/'proof/43_blend_readback.json').read_text(encoding='utf-8'))
    assert expected==records,'固定版母件与原始核对记录不符'
    assert root.parent.parent.name=='43_hearthwheel'
    scratch=root.parent.parent/'work/43_receipt'
    scratch.mkdir(parents=True,exist_ok=True)
    receipt={'blender':bpy.app.version_string,'background':bpy.app.background,'same_as_original_readback':records==expected,
             'master_sha256':hashlib.sha256((root/'sources/43_masters.blend').read_bytes()).hexdigest(),
             'masters':len(records),'sockets':sum(r['挂点'] for r in records),'H':sum(r['H']['面'] for r in records),
             'L':sum(r['L']['面'] for r in records),'packed_textures':2,'unit_scale':bpy.context.scene.unit_settings.scale_length}
    (scratch/'43_native_read.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
else:
    (root/'work').mkdir(exist_ok=True)
    (root/'work/43_blend_readback.json').write_text(json.dumps(records,ensure_ascii=False,indent=2),encoding='utf-8')
print('回读合格',len(records),'组原件，',sum(r['挂点'] for r in records),'处挂点，',sum(r['H']['面'] for r in records),'高档面，',sum(r['L']['面'] for r in records),'低档面')
