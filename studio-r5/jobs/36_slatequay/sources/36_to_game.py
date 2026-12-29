"""把选中的本组 Blender 母件回送至本组独立试玩副本。不会覆盖本组工作工程或原件。"""
import sys,time,argparse,importlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from quay36_geometry import *
import bpy
import numpy as np

def read(name):
    return json.loads((DATA/("36_"+name+".json")).read_text(encoding="utf-8"))

def instances(key,low):
    name="36_"+key+("_low" if low else "_hero")
    obj=bpy.data.objects.get(name)
    if not obj or obj.type!="MESH" or obj.get("本区编号")!=KEY+key:
        raise ValueError("未找到母件 "+name)
    if obj.parent or obj.modifiers or not np.allclose(np.array(obj.matrix_world),np.eye(4),atol=1e-7):
        raise ValueError(name+" 请先应用变换与所需修改器")
    return obj

def convert(obj):
    geo=obj.data
    geo.calc_loop_triangles()
    count=len(geo.loop_triangles)
    if count==0:raise ValueError("没有三角面 "+obj.name)
    def column(records,key,dim,dtype):
        values=np.empty(len(records)*dim,dtype=dtype)
        records.foreach_get(key,values)
        return values.reshape(-1,dim)
    def axis36(coords):
        values=coords[:,[0,2,1]].copy()
        values[:,2]*=-1.
        return values
    table=column(geo.loop_triangles,"loops",3,np.int32).reshape(-1)
    verts=column(geo.loops,"vertex_index",1,np.int32).reshape(-1)[table]
    material=np.array([mat["运行采样索引"] for mat in geo.materials])
    poly=column(geo.loop_triangles,"polygon_index",1,np.int32).ravel()
    slots=column(geo.polygons,"material_index",1,np.int32).ravel()[poly]
    used=material[slots]
    if used.min()<0 or used.max()>=len(MATS):raise ValueError("材质越界 "+obj.name)
    positions=axis36(column(geo.vertices,"co",3,np.float32))[verts]
    raw=positions.astype(np.float64).reshape(-1,3,3)
    cross_n=np.cross(raw[:,1]-raw[:,0],raw[:,2]-raw[:,0])
    lengths=np.linalg.norm(cross_n,axis=1,keepdims=True)
    if np.any(lengths<1.e-11):raise ValueError("退化面 "+obj.name)
    normal=np.repeat(cross_n/lengths,3,axis=0)
    uv=column(geo.uv_layers["36_UV米制"].data,"uv",2,np.float32)[table]
    uvs=uv.astype(float).reshape(-1,3,2)
    u=uvs[:,1]-uvs[:,0];v=uvs[:,2]-uvs[:,0]
    if np.min(np.abs(u[:,0]*v[:,1]-u[:,1]*v[:,0]))<1.e-13:raise ValueError("缺少UV展开 "+obj.name)
    colors=np.empty((len(verts),4),np.float32)
    colors[:,0]=np.repeat(used,3)/255.
    for i,label in enumerate(("36_面角明度","36_纹理扰动","36_铺装方式"),1):
        if label not in geo.attributes:raise ValueError("缺少面角属性 "+label)
        colors[:,i]=column(geo.attributes[label].data,"value",1,np.float32).ravel()[table]
    mesh=Mesh36()
    for data,target in [(positions,mesh.p),(normal,mesh.n),(uv,mesh.uv),(colors,mesh.c)]:
        if not np.isfinite(data).all():raise ValueError("非有限数据 "+obj.name)
        target.frombytes(data.astype("<f4").tobytes())
    mesh.f.frombytes(np.arange(len(verts),dtype="<u4").tobytes())
    return mesh,sorted(MATS[i][0] for i in set(used))

def write_preview(opts):
    if Path(opts.source).name!=opts.source or not opts.source.startswith("36_") or not opts.source.endswith(".blend"):
        raise ValueError("只读 sources 下的本组 blend 副本名")
    source=(ROOT/"sources"/opts.source).resolve(strict=True)
    if source.parent!=ROOT/"sources":raise ValueError("拒绝外部链接")
    if not opts.session.isdigit() or not 1<=len(opts.session)<=22:raise ValueError("试编编号无效")
    folder=ROOT/".local"/("36_edit_"+opts.session)
    if not folder.resolve().is_relative_to(ROOT):raise ValueError("试编目录越界")
    items=read("catalog")
    keys=list(dict.fromkeys(opts.pieces.split(",")))
    if not keys or not all(k in items for k in keys):raise ValueError("只选 36_catalog.json 中已有本组键")
    if opts.verify and keys!=["stair_03","creel","kitchen"]:raise ValueError("核验件不符")
    bpy.ops.wm.open_mainfile(filepath=str(source),load_ui=False,use_scripts=False)
    if bpy.data.libraries or any(img.source=="FILE" and not img.packed_file for img in bpy.data.images):
        raise ValueError("试编母件需自包含")
    changes={}
    for k in keys:
        record=items[k]
        for lod in [False,True]:
            ob=instances(k,lod)
            if opts.verify and k=="creel" and not lod:
                # 内存内抬起一枚笋尖，确认 Godot 能读到有别于原件的坐标。不会另存 Blender 文件。
                tip=max(ob.data.vertices,key=lambda v:v.co.z)
                tip.co.z+=.00125
                ob.data.update()
            part,materials=convert(ob)
            changes[k+("~" if lod else "")]=part
            record["triangles"][int(lod)]=len(part.f)//3
            if lod:continue
            lo,hi=part.bounds()
            record["size_m"]=[round(hi[j]-lo[j],5) for j in range(3)]
            record["bounds_m"]=[lo,hi]
            record["materials"]=materials
            for tag in record["hooks"]:
                hook=bpy.data.objects.get("36_"+k+"_"+tag.removeprefix(KEY))
                if not hook or hook.parent!=ob:raise ValueError(k+" 挂点未随母件 "+tag)
                x,y,z=hook.location
                record["hooks"][tag]=[round(t,7) for t in (x,z,-y)]
        if record["triangles"][1]>=record["triangles"][0]:raise ValueError(k+" 简化件面数未降低")
    folder.mkdir(parents=True,exist_ok=False)
    importlib.import_module("36_check").copy_project(ROOT/"project",folder/"project")
    stage=folder/DATA.relative_to(ROOT)
    index=read("kit")
    original=(DATA/"36_kit.w36").read_bytes()
    with (stage/"36_kit.w36").open("wb") as out:
        out.write(original[:8])
        for k,(offset,size,n,fc,bounds) in index.items():
            data=original[offset:offset+size]
            if k in changes:
                mesh=changes[k]
                data=zlib.compress(mesh.encode(),3)
                n=len(mesh.p)//3;fc=len(mesh.f);bounds=mesh.bounds()
            index[k]=[out.tell(),len(data),n,fc,bounds]
            out.write(data)
    json_write(stage/"36_kit.json",index)
    json_write(stage/"36_catalog.json",items,2)
    print("试编副本",folder.relative_to(ROOT),"母件",keys,"高低档",len(changes))
    if opts.verify:print("只在内存试编笋尖 +1.25 毫米，未回写工作工程。")

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--source",default="36_青砖万阶埠_米制母件.blend")
    parser.add_argument("--pieces",default="stair_03,creel,kitchen")
    parser.add_argument("--session",default=str(time.time_ns()))
    parser.add_argument("--verify",action="store_true")
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    write_preview(parser.parse_args(args))
