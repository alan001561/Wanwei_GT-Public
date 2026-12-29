"""Blender 后台。将可编辑集合反写为 Godot 可读的 m37，只写组内独立交换目录。"""
from pathlib import Path
import json,sys,zlib,struct,hashlib
import bpy,mathutils
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'craft'))
from paths37 import *

trial='--edit37' in sys.argv
source=ROOT/'_local'/'37_木作修订.blend' if trial else SRC/'masters'/'37_百榫木作.blend'
target=ROOT/'_local'/('37_exchange_edit' if trial else '37_exchange_check')
catalog=json.loads((SRC/'masters'/'37_catalog.json').read_text('utf-8'))
if (ROOT/'ready.json').exists():raise RuntimeError('请在独立还原的副本中操作')
assert source.is_file() and source.resolve().is_relative_to(ROOT.resolve())
target.mkdir(exist_ok=True,parents=True)
assert target.resolve().is_relative_to(ROOT.resolve())
bpy.ops.wm.open_mainfile(filepath=str(source),load_ui=False,use_scripts=False)
assert bpy.context.scene.unit_settings.scale_length==1.

def read_array(data,prop,n,dtype='f'):
    dest=np.empty(len(data)*n,dtype=dtype)
    data.foreach_get(prop,dest)
    return dest.reshape((-1,n))

def y_up(a):
    return np.stack([a[...,0],a[...,2],-a[...,1]],axis=-1)

def read_model(data):
    size,n,c=struct.unpack('<III',data[:12])
    raw=zlib.decompress(data[12:])
    assert len(raw)==size==n*40+c*4
    ix=np.frombuffer(raw,dtype='<u4',count=c,offset=n*40)
    q=np.frombuffer(raw,dtype='<f4',count=n*10)
    return tuple(q[a*n:b*n].reshape(n,b-a)[ix] for a,b in ((0,3),(3,6),(6,8),(8,10)))

total=0
mounts=0
rx={}
lowest=1.
point_error=uv_error=wear_error=0.
for obj in bpy.data.objects:
    if obj.type!='MESH':continue
    key=obj['37_code']
    lod=obj['37_lod']
    spec=catalog[key]['lods'][lod]
    assert len(obj.modifiers)==0 and obj.parent is None,'请先应用修改器和父变换'
    assert max(abs(n) for row in obj.matrix_basis-mathutils.Matrix.Identity(4) for n in row)<1e-6,key
    mesh=obj.data
    mesh.calc_loop_triangles()
    table=[]
    for m in mesh.materials:
        material=int(m.name.split('_')[1])
        assert m.name==f'37_{material:02}_{MATS[material]}'
        table.append(material)
    v=read_array(mesh.vertices,'co',3)
    ids=read_array(mesh.loops,'vertex_index',1,'i').ravel()
    corners=read_array(mesh.loop_triangles,'loops',3,'i')[:,::-1].ravel()
    p=y_up(v[ids[corners]])
    n=y_up(read_array(mesh.corner_normals,'vector',3)[corners])
    uv=read_array(mesh.uv_layers['37_grain'].data,'uv',2)[corners]
    uv[:,1]=1-uv[:,1]
    value=read_array(mesh.attributes['37_patina'].data,'value',1)[corners]
    mat=read_array(mesh.loop_triangles,'material_index',1,'i').ravel()
    layers=np.repeat(np.asarray(table)[mat],3)
    info=np.stack([layers,value.ravel()],axis=1).astype('f')
    assert np.isfinite(p).all() and np.isfinite(n).all() and np.isfinite(uv).all()
    assert np.isfinite(info).all() and value.min()>0 and np.abs(np.linalg.norm(n,axis=1)-1).max()<.001
    idx=np.arange(len(p),dtype='<u4')
    payload=b''.join(a.astype('<f4',copy=False).tobytes() for a in (p,n,uv,info))+idx.tobytes()
    binary=struct.pack('<III',len(payload),len(p),len(idx))+zlib.compress(payload,4)
    dest=target/spec['file']
    dest.write_bytes(binary)
    result=read_model(dest.read_bytes())
    assert all(np.array_equal(x,y) for x,y in zip(result,(p,n,uv,info)))
    if not trial:
        vp,vn,vu,vi=read_model((MESH/spec['file']).read_bytes())
        point_error=max(point_error,float(np.max(abs(p-vp))))
        uv_error=max(uv_error,float(np.max(abs(uv-vu))))
        wear_error=max(wear_error,float(np.max(abs(info[:,1]-vi[:,1]))))
        lowest=min(lowest,float(np.min(np.sum(n*vn,axis=1))))
        assert np.array_equal(info[:,0],vi[:,0]),key
    pins={}
    for node in obj.children:
        pos=y_up(np.asarray(node.location))
        axis=y_up(np.asarray(node.rotation_euler.to_matrix()@mathutils.Vector((0,0,1))))
        pins[node['37_anchor']]=[np.round(pos,5).tolist(),np.round(axis,5).tolist()]
    assert pins.keys()==spec['anchors'].keys()
    if not trial:assert np.max([0]+[np.max(abs(np.asarray(v)-spec['anchors'][k])) for k,v in pins.items()])<.00002
    total+=len(idx)//3
    mounts+=len(pins)
    rx[dest.name]=dict(key=key,lod=lod,vertices=len(p),triangles=len(idx)//3,sha256=hashlib.sha256(binary).hexdigest(),
        materials=sorted(set(table)),bounds=[p.min(0).tolist(),p.max(0).tolist()],anchors=pins)
assert len(rx)==len(catalog)*3
write_json(target/'37_交换记录.json',rx)
if not trial:
    report=dict(source=source.name,blender=bpy.app.version_string,files=len(rx),master_count=len(catalog),
        triangles=total,mounts=mounts,maximum_corner_xyz_m=point_error,maximum_uv_delta=uv_error,
        maximum_wear_delta=wear_error,minimum_normal_dot=lowest,all_material_indices_equal=True)
    print('37 回转比对',json.dumps(report,ensure_ascii=False))
    assert point_error<.000003 and uv_error<.000003 and wear_error<.000003 and lowest>.999
    write_json(ROOT/'proof'/'37_exchange.json',report)
else:
    print('37 已按修订副本导出',len(rx),'份网格到隔离目录，未替换项目资源')
