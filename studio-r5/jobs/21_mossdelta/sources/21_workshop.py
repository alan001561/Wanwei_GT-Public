"""在空的 Blender 数据库内重建碧苔洄泽的可编辑工坊。不导入外部库或联网，不启动渲染。
Godot 顺时针右手 Y 上转 Blender 逆时针 Z 上，(x,y,z) -> (x,-z,y)。
"""
import bpy
import sys
import json
import math
import struct
import hashlib
import re
from pathlib import Path
from mathutils import Vector

HERE=Path(__file__).resolve().parent
ART=HERE.parent/"project/districts/glass_deep/21_mossdelta/craft"
LIB=HERE/"21_workshop.blend"
INDEX=json.loads((HERE/"21_models.json").read_text(encoding="utf8"))
CHANNELS=["湿木","竹篾","片岩","水叶","铜扣","灯纸","釉陶","布","鳞","炭火","亮苔"]

def redact_workshop(file):
    # 仅处理本脚本生成、未压缩的副本。Blender 文件浏览器会保存一个不影响模型的默认目录。
    # 路径是定长、以零结尾的字段，保持块长不变，回读校验材质和几何。
    blob=file.read_bytes()
    assert blob.startswith(b'BLENDER')
    pattern=rb'(?i)[A-Z]:[\\/]Users[\\/][^\\/\x00\r\n]{1,100}[\\/]Documents[\\/]?(?=\x00)'
    clean,count=re.subn(pattern,lambda match:b"//"+bytes(len(match[0])-2),blob)
    assert len(clean)==len(blob) and not re.search(rb'(?i)[a-z]:[\\/]Users[\\/]',clean)
    if count:file.write_bytes(clean)
    print("21_WORKSHOP | 已清理本机浏览路径字段",count)

def setup():
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1.
    scene.unit_settings.length_unit='METERS'
    scene.name="21_泽上百工"
    mat_list=[]
    for i,label in enumerate(CHANNELS):
        mat=bpy.data.materials.new('21_'+label)
        mat.use_nodes=True
        nd=mat.node_tree
        shader=nd.nodes.get("Principled BSDF")
        use=nd.nodes.new("ShaderNodeVertexColor")
        use.layer_name="21_srgb"
        use.location=(-430,250)
        nd.links.new(use.outputs["Color"],shader.inputs["Base Color"])
        shader.inputs["Metallic"].default_value=.66 if i==4 else .035
        shader.inputs["Roughness"].default_value=[.55,.59,.79,.38,.31,.68,.23,.91,.24,.81,.51][i]
        if i in [5,9,10]:
            nd.links.new(use.outputs["Color"],shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value=1.17
        mat["21_material"]=i
        mat_list.append(mat)
    folders={}
    for name in ["笼虾","蒸灶","器用","泽生","精简网格"]:
        folder=bpy.data.collections.new("21_"+name)
        scene.collection.children.link(folder)
        folders[name]=folder
    folders["精简网格"].hide_viewport=True
    folders["精简网格"].hide_render=True
    return scene,mat_list,folders

def unpack(key,entry):
    buf=(ART/f"21_{key}.m21").read_bytes()
    assert hashlib.sha256(buf).hexdigest()==entry["sha256"]
    magic,n,k=struct.unpack_from("<4sII",buf,0)
    assert magic==b"Z21B" and len(buf)==12+n*48+4*k and n==entry["vertices"]
    def split(o,fmt):
        return list(struct.iter_unpack(fmt,buf[o:o+n*struct.calcsize(fmt)]))
    v=split(12,"<fff")
    normal=split(12+n*12,"<fff")
    uv=split(12+n*24,"<ff")
    srgb=split(12+n*32,"<ffff")
    faces=[(x,z,y) for x,y,z in struct.iter_unpack("<III",buf[12+48*n:])]
    return [(x,-z,y) for x,y,z in v],[(x,-z,y) for x,y,z in normal],uv,srgb,faces

def collection(key):
    if key.endswith("_lo"):return "精简网格"
    if key in ["trap","shrimp","fry","rod"]:return "笼虾"
    if key in ["lid","prawn","steamer","plate","desk","kettle"]:return "蒸灶"
    if key.startswith(("leaf","rock","reeds","lotus")):return "泽生"
    return "器用"

def make():
    scene,materials,folders=setup()
    print("21_WORKSHOP | Blender",bpy.app.version_string,"| 1 m，+Z 朝上，无渲染")
    total=0
    indices={}
    for record in INDEX:
        key=record["key"]
        name="21_"+key+"_"+record["title"]
        coords,normals,uv,rgba,faces=unpack(key,record)
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(coords,[],faces)
        mesh.update()
        assert not mesh.validate(clean_customdata=False),key
        assert len(mesh.polygons)==record["triangles"],key
        tx=mesh.uv_layers.new(name="21_uv")
        tx.data.foreach_set("uv",[f for loop in mesh.loops for f in uv[loop.vertex_index]])
        col=mesh.color_attributes.new(name="21_srgb",type="FLOAT_COLOR",domain="POINT")
        for i,c in enumerate(rgba):
            col.data[i].color_srgb=(c[0],c[1],c[2],1.)
        channels=sorted(set(round(c[3]*15) for c in rgba))
        for ch in channels:mesh.materials.append(materials[ch])
        face_mat=[]
        invalid=0
        for a,b,c in faces:
            tag=round(rgba[a][3]*15)
            face_mat.append(channels.index(tag))
            assert tag==round(rgba[b][3]*15)==round(rgba[c][3]*15),key
            n=(Vector(coords[b])-Vector(coords[a])).cross(Vector(coords[c])-Vector(coords[a]))
            if n.dot(Vector(normals[a])+Vector(normals[b])+Vector(normals[c]))< -1.e-7:invalid+=1
        assert invalid==0,(key,invalid)
        mesh.polygons.foreach_set("material_index",face_mat)
        mesh.polygons.foreach_set("use_smooth",[True]*len(faces))
        mesh.normals_split_custom_set_from_vertices(normals)
        ob=bpy.data.objects.new(name,mesh)
        ob["21_source"]=key
        ob["21_origin"]="局部米制原点；位置只用于工坊展示，导出使用网格局部坐标。"
        ob["21_sha256"]=record["sha256"]
        folder=collection(key)
        folders[folder].objects.link(ob)
        if key.endswith("_lo"):
            ob.location=indices[key.removesuffix("_lo")]
        else:
            i=len(indices)
            ob.location=((i%5-2)*2.7,(i//5-2)*2.45,0.)
            indices[key]=tuple(ob.location)
        # 实际变换每个顶点计算旋转包围盒，并检查引擎方向变换的尺寸。
        sizes=[max(q[i] for q in coords)-min(q[i] for q in coords) for i in range(3)]
        for i,k in enumerate((0,2,1)):
            assert abs(sizes[i]-(record["max"][k]-record["min"][k]))<.000025,(key,i,sizes)
        yaw=math.radians(37)
        rot=[(x*math.cos(yaw)-y*math.sin(yaw),x*math.sin(yaw)+y*math.cos(yaw),z) for x,y,z in coords]
        box=[max(q[i] for q in rot)-min(q[i] for q in rot) for i in range(3)]
        assert all(math.isfinite(s) and s>0.0005 for s in box)
        total+=len(faces)
        print("21_WORKSHOP | %-9s Z底 %.4f m | 37° 包围 %.4f × %.4f × %.4f | %d 面 | 法线反向 %d"%(key,min(x[2] for x in coords),*box,len(faces),invalid))
    assert len(indices)==23 and total==57160
    assert not any(ob.type in ['CAMERA','ARMATURE','LIGHT'] for ob in scene.objects)
    print("21_WORKSHOP | 去重",len(indices),"含低档",len(scene.objects),"总面数",total,"无骨架和外部贴图依赖。")
    if '--save21' in sys.argv:
        if LIB.exists():raise FileExistsError("同名母件已存在，默认保留")
        bpy.ops.wm.save_as_mainfile(filepath=str(LIB),check_existing=False,compress=False,relative_remap=False)
        redact_workshop(LIB)
        bpy.ops.wm.open_mainfile(filepath=str(LIB),load_ui=False,use_scripts=False)
        obset=[ob for ob in bpy.context.scene.objects if ob.type=="MESH"]
        assert sum(len(ob.data.polygons) for ob in obset)==total
        assert len(obset)==len(INDEX)
        for ob in obset:
            assert ob.data.uv_layers.get("21_uv") and ob.data.color_attributes.get("21_srgb")
            assert len(ob.data.materials)>0
        print("21_WORKSHOP | 母件已保存并重新打开，面数、UV、顶点色、材质均在。")
    print("21_WORKSHOP_OK")

if __name__=="__main__":
    if not bpy.app.background or "--factory-startup" not in sys.argv:
        raise RuntimeError("只允许在单独的后台出厂空场景进程启动，避免改动已有工作。")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make()
