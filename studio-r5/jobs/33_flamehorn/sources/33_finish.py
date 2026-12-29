"""将编辑母件按顶点法线分片。坐标只作轴换算，不加任何世界偏移。"""
import numpy as np
import time
asset_notes=[]
bytes_written=0
bad=[]
packed=bytearray(b'F33M')+struct.pack('<II',3,len(catalog))
for ob in catalog:
    key=ob['33_key']; name=key.encode('ascii'); origin=ob['33_origin']
    me=ob.data; me.calc_loop_triangles()
    pts=[];norms=[];uvs=[];cols=[];indices=[];reindex={};miss=0
    materials33=[(tuple(round(linear(a)*255) for a in rgb(m.name[3:]))+(int(m['33_kind'])*16+4,)) for m in me.materials]
    for face in me.loop_triangles:
        if face.area<1e-11:
            miss+=1;continue
        # Godot 从正面看为顺时针，Blender 为逆时针。
        for j in (0,2,1):
            v=face.vertices[j]; smooth=me.polygons[face.polygon_index].use_smooth
            t=(v,-1 if smooth else face.polygon_index,face.material_index)
            if t not in reindex:
                n=me.vertices[v].normal if smooth else face.normal
                co=me.vertices[v].co
                reindex[t]=len(pts);pts.append((co.x,co.z,-co.y));norms.append((n.x,n.z,-n.y))
                uvs.append(tuple(me.uv_layers.active.data[face.loops[j]].uv));cols.append(materials33[face.material_index])
            indices.append(reindex[t])
    points=np.asarray(pts,dtype='<f4');normal=np.asarray(norms,dtype='<f4')
    smallest=np.min(np.linalg.norm(normal,axis=1))
    if not np.isfinite(points).all() or smallest < .96:bad.append((key,smallest))
    packed.extend(struct.pack('<I',len(name))+name+struct.pack('<3fII',*origin,len(pts),len(indices)))
    for buf in (points,normal,np.asarray(uvs,dtype='<f4'),np.asarray(cols,dtype='u1'),np.asarray(indices,dtype='<u4')):packed.extend(buf.tobytes())
    asset_notes.append(dict(id='33_'+key,origin=list(origin),vertices=len(pts),triangles=len(indices)//3,degenerate_skipped=miss,min=points.min(axis=0).round(5).tolist(),max=points.max(axis=0).round(5).tolist(),min_normal=float(smallest),colors=len(materials33)))
if bad:raise ValueError(bad)
assert len(set(o['33_key'] for o in catalog))==len(catalog)
(OUT/'33_craft.bin').write_bytes(packed)
# 母件按类分岛展示。运行时读取挂点，不读展示摆放坐标。
groups={};x=0;z=0
for coll in sets.values():
    for ob in coll.objects:
        key=ob['33_key']
        family=key.split('_')[0] if key.split('_')[0] in ('ram','fox','bird','tapir') else key
        if family not in groups:
            size=max(3.4,ob.dimensions.x+1.0,ob.dimensions.y+1)
            if x+size>56:x=0;z+=29
            groups[family]=(x+size/2,z);x+=size
        p=ob['33_origin'];a,b=groups[family];ob.location=(a+p[0],b-p[2],p[1])
sc['33_readme']='米制，Z 向上，朝 -Y。33_origin 为游戏轴关节，按组外移仅作编辑展示。'
bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'sources'/'33_石庭造物.blend'),compress=True,check_existing=False)
stats={'blender':bpy.app.version_string,'meshes':len(asset_notes),'vertices':sum(t['vertices'] for t in asset_notes),'triangles':sum(t['triangles'] for t in asset_notes),'skipped':sum(t['degenerate_skipped'] for t in asset_notes),'bytes':len(packed),'parts':asset_notes}
(BASE/'proof'/'33_mesh_audit.json').write_text(json.dumps(stats,ensure_ascii=False,indent=1),encoding='utf8')
print('33_MESH', {k:v for k,v in stats.items() if k!='parts'})
