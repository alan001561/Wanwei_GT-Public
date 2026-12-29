"""Rebuild whole leaf blades, keeping the original placement and texture islands."""
import bpy
import json
import numpy as np


def blades(model,close):
    data=json.loads(model.read_bytes())
    prim=data["meshes"][0]["primitives"][1]
    assert data["materials"][prim["material"]]["name"].endswith("_leaves")
    def read(name,n):
        a=data["accessors"][prim["attributes"][name]]
        view=data["bufferViews"][a["bufferView"]]
        path=model.parent/data["buffers"][view["buffer"]]["uri"]
        assert a["componentType"]==5126 and a["count"]%21==0 and "byteStride" not in view
        return np.memmap(path,dtype="<f4",mode="r",offset=view.get("byteOffset",0)+a.get("byteOffset",0),
                         shape=(a["count"]//21,21,n))
    pos=read("POSITION",3)
    tex=read("TEXCOORD_0",2)
    rng=np.random.default_rng(1729)
    selected=rng.choice(len(pos),7350 if close else 2110,replace=False)
    # The source is an opaque JPEG atlas with eight irregular silhouettes.
    # Sample the real contours instead of a rectangle around the UV islands.
    # Root -> left flank -> tip -> right flank. Near leaves retain a raised rib.
    p=pos[selected]
    samples=[17,2,8,20,9,3,15] if close else [17,2,20,9]
    center=(p[:,15:16]+p[:,18:19])*.5
    corners=center+(p[:,samples]-center)*(2.72 if close else 6.1)
    faces=[(i,(i+1)%6,6) for i in range(6)] if close else [(0,1,3),(1,2,3)]
    verts=corners.reshape(-1,3)[:,[0,2,1]]
    verts[:,1]*=-1
    indices=(np.arange(len(p))[:,None,None]*len(samples)+np.array(faces)).reshape(-1,3)
    u=tex[selected]
    rib=(u[:,15:16]+u[:,18:19])*.5
    uv=(rib+(u[:,samples]-rib)*(.65 if close else .58)).reshape(-1,2)
    uv[:,1]=1-uv[:,1]
    mesh=bpy.data.meshes.new("WholeBlades")
    mesh.from_pydata(verts.tolist(),[],indices.tolist())
    mesh.uv_layers.new(name="UVMap").data.foreach_set("uv",uv[indices.flat].ravel().astype("f"))
    mesh.update()
    return mesh


def crown(obj,model,label):
    close=label=="Canopy"
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts=list(bpy.context.selected_objects)
    assert len(parts)==3
    for part in parts:
        mat=part.data.materials[0]
        if mat.name.endswith("_leaves"):
            part.data=blades(model,close)
            part.data.materials.append(mat)
            mat.use_backface_culling=False
        else:
            limit=(3900 if close else 960) if mat.name.endswith("_branches") else (1900 if close else 480)
            dec=part.modifiers.new("疏枝","DECIMATE")
            dec.ratio=limit/len(part.data.polygons)
            dec.use_collapse_triangulate=True
            bpy.context.view_layer.objects.active=part
            bpy.ops.object.modifier_apply(modifier=dec.name)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.join()
    assert len(obj.data.materials)==3


if __name__=="__main__":
    import sys
    from pathlib import Path
    sys.path.insert(0,str(Path(__file__).resolve().parent))
    from quayside import convert
    for label in ("Copse","Canopy"):
        convert("island_tree_01",label,lambda name:name.endswith("_LOD0"),process=crown)
