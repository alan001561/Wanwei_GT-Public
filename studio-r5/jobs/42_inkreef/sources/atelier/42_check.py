"""打开已保存的 .blend 后校验几何与归档，不能依赖制件过程内存。"""
from pathlib import Path
import json, hashlib, zipfile
import bpy, numpy as np
from mathutils import Vector, Euler, Matrix

root=Path(__file__).resolve().parents[2]
file=Path(bpy.data.filepath).resolve()
work=file.parents[2]
assert work==root or work.is_relative_to(root/'.local')
assert file.parent==work/'sources/atelier'
external=file.name=='42_editable.blend'
catalog=json.loads((work/'sources/atelier/42_catalog.json').read_text('utf-8'))
kit=zipfile.ZipFile(work/'project/districts/glass_deep/42_inkreef/art/42_atelier.reef')
assert kit.testzip() is None
assert json.loads(kit.read('42_catalog.json'))==catalog
assert bpy.context.scene.unit_settings.scale_length==1.0
report=[]
for mat,reg in catalog['materials'].items():
    for i,ch in enumerate(('base','detail')):
        name=reg[ch]
        im=bpy.data.images.get(name)
        assert im and im.filepath.replace('\\','/')=='//42_maps/'+name, name
        if external:
            assert not im.packed_file and len(im.packed_files)==0
            assert Path(bpy.path.abspath(im.filepath)).resolve()==work/'sources/atelier/42_maps'/name
            assert im.size[0]>0 and im.size[1]>0
        else:
            assert im.packed_file
            assert im.packed_files[0].filepath.replace('\\','/')=='//42_maps/'+name, im.packed_files[0].filepath
        assert im.colorspace_settings.name==('sRGB' if i==0 else 'Non-Color')
        assert hashlib.sha256(kit.read(name)).hexdigest()==reg['sha256'][i]
        assert kit.read(name)==(work/'sources/atelier/42_maps'/name).read_bytes()
for name,reg in catalog['models'].items():
    for lod in ('high','low'):
        m=reg[lod]
        assert hashlib.sha256(kit.read(m['file'])).hexdigest()==m['sha256']
        ob=bpy.data.objects[m['name']]
        assert ob.matrix_basis==Matrix.Identity(4)
        assert len(ob.children)==len(m['sockets'])
        assert len(ob.data.polygons)==m['triangles']
        assert len(ob.data.vertices)==m['vertices']
        assert ob.data.uv_layers.active.name=='42_uv0'
        assert len(ob.data.uv_layers.active.data)==len(ob.data.loops)
        assert len(ob.data.color_attributes['42_tint'].data)==m['vertices']
        assert set(t.material_index for t in ob.data.polygons)==set(range(len(m['surfaces'])))
        assert [ma.name for ma in ob.data.materials]==['42_'+s[0] for s in m['surfaces']]
        assert all(v.normal.length>.9 for v in ob.data.polygons)
        vertices=np.array([v.co[:] for v in ob.data.vertices])
        dim=np.ptp(vertices,axis=0)[[0,2,1]]
        assert max(abs(dim-m['dimensions_m']))<.00002
        assert abs(vertices[:,2].min())<.00001
        rotated=vertices@np.array(Euler((0,0,.731)).to_matrix()).T
        report.append(dict(id=m['name'],title=reg['title'],triangles=m['triangles'],min_y=float(vertices[:,2].min()),
                  rotated_x_y_z=np.ptp(rotated,axis=0)[[0,2,1]].round(5).tolist(),
                  slots=[s[0] for s in m['surfaces']],pins=list(m['sockets'].keys()),status='ok'))
kit.close()
output=dict(version=bpy.app.version_string,unit='m',models=len(catalog['models']),packed_maps=0 if external else 22,
            external_maps=22 if external else 0,source=file.name,
            checks=report,rotation_radians=.731)
(root/'.local').mkdir(exist_ok=True)
(root/'.local/42_blender_recheck.json').write_text(json.dumps(output,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
print('42 BLENDER READBACK',output['version'],output['models'],output['packed_maps'],output['external_maps'],len(report),'OK')
