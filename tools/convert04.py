"""Blender 4.5.16。读原始 glTF 和配套 bin/JPEG，写入测试副本。长度为米。"""
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

BASE = Path(__file__).resolve().parents[1] / "build" / "interior-r4"
SRC = BASE.parent / "poly"
OUT = BASE / "play/districts/glass_tide/modules/04_rooms/tableware"
TEMP = BASE / "state" / "maps"
ALL = "chinese_tea_table tea_set_01 ceramic_vase_03 antique_ceramic_vase_01 wooden_bowl_01 carved_wooden_plate yellow_onion brass_pot_01 ceramic_pot brass_diya_lantern".split()
# 各源件三角面上限、贴图边长。茶具按子件单独限面。
USE = dict(tea_set_01=(0,1024), antique_ceramic_vase_01=(2800,512),
           wooden_bowl_01=(2550,512), carved_wooden_plate=(2112,512),
           yellow_onion=(820,256), brass_pot_01=(3100,512), ceramic_pot=(3592,512))
assert bpy.app.version[:3] == (4,5,16), bpy.app.version
print("Blender",bpy.app.version_string)
OUT.mkdir(exist_ok=True, parents=True)
TEMP.mkdir(exist_ok=True, parents=True)


def verify(name):
    meta = json.loads((SRC/"meta"/(name+".json")).read_bytes())["gltf"]["1k"]["gltf"]
    files = {name+".gltf":meta, **meta["include"]}
    verified = {}
    for rel, record in files.items():
        p = (SRC/name/rel).resolve()
        assert p.is_relative_to(SRC/name) and p.stat().st_size == record["size"], p
        data = p.read_bytes()
        assert hashlib.md5(data).hexdigest() == record["md5"], p
        verified[rel] = hashlib.sha256(data).hexdigest()
    return verified


def faces(obj):
    return sum(len(p.vertices)-2 for p in obj.data.polygons)


def reduce_mesh(obj, limit):
    if faces(obj) <= limit:
        return
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new("轮廓简化","DECIMATE")
    mod.ratio = limit/faces(obj)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.update()


def verts(obj):
    return [obj.matrix_world @ v.co for v in obj.data.vertices]


def floor(obj):
    return min(v.z for v in verts(obj))


def bounds(objects):
    points = [v for o in objects for v in verts(o)]
    return [[round(func(v[i] for v in points),7) for i in range(3)] for func in [min,max]]


def support(base, other):
    """承托面朝上射线的上包络，与上层器物下包络在采样顶点的最小法向间距。"""
    samples = []
    for lower,upper,sign in [(base,other,-1),(other,base,1)]:
        tree = BVHTree.FromPolygons(verts(lower),[list(p.vertices) for p in lower.data.polygons])
        for v in verts(upper):
            hit = tree.ray_cast((v.x,v.y,-sign),(0,0,sign))[0]
            if hit is not None:
                samples.append(sign*(v.z-hit.z))
    return max(samples)


def make_tea(objects):
    # 原件为平铺的十块样品，杯、托本来不对齐。以杯底吻合托面，两只杯耳朝外。
    pieces = {o.name.removeprefix("tea_set_01_"):o for o in objects}
    for name in list(pieces):
        if name.startswith(("plate_", "sugar_")):
            bpy.data.objects.remove(pieces.pop(name),do_unlink=True)
    for key,obj in pieces.items():
        reduce_mesh(obj,1050 if "lid" in key else 3000 if "pot" in key else 1250 if "cup" in key else 600)
    pot, lid = pieces["teapot_01"],pieces["teapot_01_lid"]
    spin = Matrix.Rotation(math.radians(71),4,"Z")
    move = Matrix.Translation((0.015,0.083,0)) @ spin @ Matrix.Translation((-pot.location.x,-pot.location.y,-floor(pot)))
    for o in (pot,lid):
        o.matrix_world = move @ o.matrix_world
    for i,sign in enumerate([-1,1]):
        saucer = pieces[f"saucer_circular_0{4-i}"]
        cup = pieces[f"cup_small_0{i+1}"]
        saucer.location = (sign*.167,-.092,-floor(saucer))
        cup.location = (saucer.location.x,saucer.location.y,0)
        cup.rotation_euler.z = math.radians(-118*sign)
        bpy.context.view_layer.update()
        cup.location.z += support(saucer,cup)
        bpy.context.view_layer.update()
        print("杯托接触",sign,round(support(saucer,cup),7))
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = pot
    bpy.ops.object.join()
    pot.name = "tea_set_01"
    return pot


def remap_textures(name, size):
    # 保留原始 glTF 的图像与通道绑定。较小道具仅缩短边长，法线、ARM 不作显示色变换。
    for image in list(bpy.data.images):
        if image.source != "FILE" or image.type != "IMAGE":
            continue
        if not image.has_data:
            image.pixels[0]
        assert image.size[0] and image.size[1]
        if image.size[0] <= size:
            continue
        target = TEMP / (name+"_"+image.name+".jpg")
        image.scale(size,size)
        image.file_format = "JPEG"
        image.filepath_raw = str(target)
        image.save(quality=94)
        image.reload()


def export_glb(obj,name):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    obj.data.name = name
    dest = OUT/(name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format="GLB",use_selection=True,export_yup=True,
                              export_image_format="AUTO",export_materials="EXPORT",export_normals=True,
                              export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)
    raw = dest.read_bytes()
    fields = struct.unpack_from("<4sIIII",raw)
    info = json.loads(raw[20:20+fields[3]])
    assert fields[0]==b"glTF" and fields[2]==len(raw) and len(raw)<3_000_000
    assert len(info["images"])==3 and all("bufferView" in img and "uri" not in img for img in info["images"])
    mat = info["materials"][0]
    pbr = mat["pbrMetallicRoughness"]
    assert "normalTexture" in mat and "baseColorTexture" in pbr and "metallicRoughnessTexture" in pbr
    assert len(info["meshes"])==1 and len(info["meshes"][0]["primitives"])==1
    prim = info["meshes"][0]["primitives"][0]
    assert "TEXCOORD_0" in prim["attributes"]
    box = info["accessors"][prim["attributes"]["POSITION"]]
    assert abs(box["min"][1]) < .00001
    tri = info["accessors"][prim["indices"]]["count"]//3
    print("输出",name,len(raw),tri,box["min"],box["max"])
    return dict(bytes=len(raw),triangles=tri,sha256=hashlib.sha256(raw).hexdigest(),
                min=box["min"],max=box["max"],maps=[i["name"] for i in info["images"]])


def convert(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src = SRC/name/(name+".gltf")
    bpy.ops.import_scene.gltf(filepath=str(src),import_pack_images=False,merge_vertices=True)
    objects = [o for o in bpy.context.scene.objects if o.type=="MESH"]
    stats = {"input_triangles":sum(faces(o) for o in objects),"bounds_blender":bounds(objects)}
    limit, size = USE[name]
    if name == "tea_set_01":
        obj = make_tea(objects)
    else:
        assert len(objects)==1
        obj = objects[0]
        reduce_mesh(obj,limit)
    bpy.context.view_layer.update()
    lo,hi = bounds([obj])
    obj.location += Vector((-(lo[0]+hi[0])*.5,-(lo[1]+hi[1])*.5,-lo[2]))
    bpy.context.view_layer.update()
    remap_textures(name,size)
    stats.update(export_glb(obj,name))
    stats["texture_size"] = size
    return stats


def onion_bowl():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in ("wooden_bowl_01","yellow_onion"):
        bpy.ops.import_scene.gltf(filepath=str(OUT/(name+".glb")))
    bowl = bpy.data.objects["wooden_bowl_01"]
    bulb = bpy.data.objects["yellow_onion"]
    places = []
    for i in range(7):
        phi = (i-1)*math.tau/6 + .4
        r = .084 if i else 0
        bulb.location = (math.cos(phi)*r,math.sin(phi)*r,0)
        bulb.rotation_euler.z = i*1.744
        bpy.context.view_layer.update()
        z = support(bowl,bulb)
        places.append([round(f,6) for f in (bulb.location.x,z,-bulb.location.y,bulb.rotation_euler.z)])
    print("木碗内食材支承点",places)
    return places


if __name__=="__main__":
    catalog = json.loads((BASE.parent/"polyhaven-source-r3.json").read_bytes())
    data = {}
    for name in ALL:
        data[name] = dict(authors=catalog[name]["authors"],asset="https://polyhaven.com/a/"+name,
                          source_sha256=verify(name))
    for name in USE:
        data[name]["output"] = convert(name)
    data["wooden_bowl_01"]["support"] = onion_bowl()
    (BASE/"poly04.json").write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding="utf8")
