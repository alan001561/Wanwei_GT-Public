"""Blender 后台制作与回读，内嵌节点材质。无外部链接、无贴图烘焙或渲染。"""
import bpy,sys,json,os
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from quay36_masters import *
import numpy as np
import bmesh
import hashlib
blend_file=ROOT/"sources/36_青砖万阶埠_米制母件.blend"
audit_file=ROOT/"proof/36_blender_check.json"

def linear(v):
    x=v/255
    return x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4
def rgba(h):return tuple(linear(c) for c in bytes.fromhex(h))+(1,)
def raw_field(slot):
    x=(slot%8)*256;y=(slot//8)*256
    atlas=np.memmap(DATA/"36_pbr.w36",dtype=np.uint8,mode="r",shape=(1024,2048,4))
    return atlas[y:y+256,x:x+256].copy().reshape(-1)
def attach_field(slot):
    name="36_物性_%02d"%slot
    img=bpy.data.images.new(name,width=256,height=256,alpha=True,float_buffer=False,is_data=True)
    img.colorspace_settings.name="Non-Color"
    img.alpha_mode='CHANNEL_PACKED'
    img.pixels.foreach_set(raw_field(slot).astype(np.float32)/255.)
    img.update()
    img.pack()
    img["来源"]="36_pbr.w36"
    img["通道"]="R 色阶参数，GB 微坡，A 粗糙度"
    return img
def tex(slot):
    code,start,end,meters,roughness,relief,kind=MATS[slot]
    mat=bpy.data.materials.new(code)
    mat.use_nodes=True
    mat.diffuse_color=tuple((a+b)*.5 for a,b in zip(rgba(start),rgba(end)))
    tree=mat.node_tree
    tree.nodes.clear()
    def node(what,x,y,label):
        obj=tree.nodes.new('ShaderNode'+what)
        obj.location=(x,y);obj.label=label
        return obj
    link=tree.links.new
    out=node('OutputMaterial',610,90,'着色输出')
    bsdf=node('BsdfPrincipled',312,90,'物理表面')
    link(bsdf.outputs['BSDF'],out.inputs['Surface'])
    bsdf.inputs['Roughness'].default_value=roughness
    bsdf.inputs['Metallic'].default_value=.71 if kind=='metal' else .0
    uv=node('TexCoord',-1350,0,"米制展开")
    scale=node('VectorMath',-956,0,'层理比例')
    scale.operation='MULTIPLY'
    scale.inputs[1].default_value={'wood':(7,.65,1),'end':(2,2,1),'rock':(1,3,1),'slate':(1,2.2,1)}.get(kind,(1,1,1))
    link(uv.outputs['UV'],scale.inputs[0])
    coarse=node('TexNoise',-738,94,'底色沉积')
    coarse.inputs['Scale'].default_value=5.35
    coarse.inputs['Detail'].default_value=6.25
    coarse.inputs['Roughness'].default_value=.63
    link(scale.outputs[0],coarse.inputs['Vector'])
    # 直接内嵌运行容器的四通道数据。非颜色模式下逐通道读取，避免把粗糙度乘进色阶。
    sample=node('TexImage',-1110,635,"物性原片 · 数据")
    sample.image=attach_field(slot)
    sample.extension="REPEAT"
    link(uv.outputs['UV'],sample.inputs['Vector'])
    unpack=node('SeparateColor',-758,601,"色阶和两轴斜率")
    link(sample.outputs["Color"],unpack.inputs[0])
    link(sample.outputs["Alpha"],bsdf.inputs['Roughness'])
    slope=node('CombineColor',-528,792,"GB → 切线斜率")
    link(unpack.outputs[1],slope.inputs[0])
    link(unpack.outputs[2],slope.inputs[1])
    slope.inputs[2].default_value=1.
    normal=node('NormalMap',-316,774,'基底法线')
    normal.uv_map='36_UV米制'
    normal.inputs["Strength"].default_value=.807
    link(slope.outputs[0],normal.inputs["Color"])
    ramp=node('ValToRGB',-266,286,'分区色阶')
    ramp.color_ramp.elements[0].position=.0
    ramp.color_ramp.elements[1].position=1.
    ramp.color_ramp.elements[0].color=rgba(start)
    ramp.color_ramp.elements[1].color=rgba(end)
    link(unpack.outputs[0],ramp.inputs[0])
    link(ramp.outputs[0],bsdf.inputs['Base Color'])
    if slot in (14,27):
        link(ramp.outputs[0],bsdf.inputs['Emission Color'])
        bsdf.inputs['Emission Strength'].default_value=1.1
    fine=node('TexNoise',-738,-253,'颗粒和纤维')
    fine.inputs['Scale'].default_value=76.0
    fine.inputs['Detail'].default_value=3
    link(scale.outputs[0],fine.inputs['Vector'])
    add_noise=node('Math',-436,-211,'颗粒叠加')
    add_noise.operation="ADD"
    link(coarse.outputs[0],add_noise.inputs[0]);link(fine.outputs[0],add_noise.inputs[1])
    bump=node('Bump',-103,-230,'细小斜率')
    bump.inputs['Strength'].default_value=relief
    bump.inputs['Distance'].default_value=.021
    link(add_noise.outputs[0],bump.inputs['Height'])
    link(normal.outputs[0],bump.inputs['Normal'])
    link(bump.outputs[0],bsdf.inputs['Normal'])
    mat['运行采样索引']=slot
    mat['纹理周期米']=meters
    mat['物性表']='36_materials.json'
    mat.use_fake_user=True
    return mat

def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name="36_青砖万阶埠_单件原点"
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1.0
    scene.unit_settings.length_unit='METERS'
    mats=[tex(i) for i in range(len(MATS))]
    groups={}
    for key,(group,title,*rest) in BUILDERS.items():
        if group not in groups:
            col=bpy.data.collections.new("36_"+group)
            scene.collection.children.link(col)
            groups[group]=col
        col=bpy.data.collections.new("36_"+key+"_"+title)
        groups[group].children.link(col)
        col.hide_viewport=key!="creel"
        col.hide_render=key!="creel"
        col.asset_mark()
        col.asset_data.description="青砖万阶埠 / "+group+" / "+title+"。原点在底座，按需切换低模。"
        for low in (False,True):
            obj=make(key,low)
            name='36_'+key+('_low' if low else '_hero')
            geo=bpy.data.meshes.new(name)
            pts=np.array(obj.p).reshape(-1,3)[:,[0,2,1]]
            pts[:,1]*=-1
            faces=np.array(obj.f).reshape(-1,3)
            geo.from_pydata(pts.tolist(),[],faces.tolist())
            uv=geo.uv_layers.new(name='36_UV米制')
            uv_data=np.array(obj.uv).reshape(-1,2)[faces].ravel()
            uv.data.foreach_set('uv',uv_data)
            colors=np.array(obj.c).reshape(-1,4)
            indices=np.rint(colors[faces[:,0],0]*255).astype(np.int32)
            used=sorted(set(indices.tolist()))
            for i in used:geo.materials.append(mats[i])
            ix=np.array([used.index(int(k)) for k in indices],np.int32)
            geo.polygons.foreach_set('material_index',ix)
            ao=geo.attributes.new(name="36_接触明度",type="FLOAT",domain="POINT")
            ao.data.foreach_set("value",colors[:,1].copy())
            # 同位置的硬边在焊接后仍可能分属不同材质，保留原始面角数据可回写。
            for label,channel in [("36_面角明度",1),("36_纹理扰动",2),("36_铺装方式",3)]:
                field=geo.attributes.new(name=label,type="FLOAT",domain="CORNER")
                field.data.foreach_set("value",colors[faces,channel].ravel())
            # 同一部件顶点合并，UV 保存在面角域，保留硬边。
            bm=bmesh.new()
            bm.from_mesh(geo)
            bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.000001)
            bm.to_mesh(geo);bm.free()
            geo.update()
            inst=bpy.data.objects.new(name,geo)
            col.objects.link(inst)
            inst.hide_viewport=low
            inst.hide_render=low
            inst["本区编号"]=KEY+key
            inst["级别"]="简化" if low else "精细"
            inst["分组"]=group
            if low: continue
            for hook,(x,y,z) in obj.hooks.items():
                h=bpy.data.objects.new("36_"+key+"_"+hook.removeprefix(KEY),None)
                h.empty_display_size=.089
                h.empty_display_type="ARROWS"
                h.parent=inst
                h.location=(x,-z,y)
                col.objects.link(h)
    page=bpy.data.texts.new("36_使用说明")
    page.write("每个集合一件原尺寸母件，均在原点。默认显示满筐春笋。请在大纲单独开启所需集合，高低模二选一。\n")
    page.write("Blender 坐标为 (X, -Z, Y)，Godot 坐标为 (X, Y, Z)。单位为米。空物体标注装配位置。材质节点可直接编辑，运行时改用独立四通道物性表。\n")
    page.write("36_物性_00 至 31 为内嵌数据。R 表示色阶插值，G 和 B 为切线斜率，A 为粗糙度。所有原片按非颜色读取。\n")
    # 保存副本而不更改工作文件路径。用未压缩源件使归档器可以检查外链和路径残留。
    out=ROOT/".local/36_original.blend"
    out.parent.mkdir(exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(out),compress=False,copy=True)
    raw=out.read_bytes()
    assert raw.startswith(b"BLENDER")
    assert str(ROOT).encode('utf-8') not in raw and str(ROOT).encode('utf-16-le') not in raw
    blend_file.write_bytes(raw)

def check():
    bpy.ops.wm.open_mainfile(filepath=str(blend_file),load_ui=False,use_scripts=False)
    items={}; count=0; hooks=0; failures=[]
    catalog36=json.loads((DATA/"36_catalog.json").read_text(encoding="utf-8"))
    idx36=json.loads((DATA/"36_kit.json").read_text(encoding="utf-8"))
    err_m=0.
    textures=[]
    for i,material in enumerate(MATS):
        img=bpy.data.images.get("36_物性_%02d"%i)
        if not img or not img.packed_file or list(img.size)!=[256,256] or img.colorspace_settings.name!="Non-Color":
            failures.append(["物性",i,"缺少内嵌原片"])
            continue
        field=np.empty(256*256*4,dtype=np.float32)
        img.pixels.foreach_get(field)
        field=np.rint(field*255.).astype(np.uint8)
        expected=raw_field(i)
        mismatch=int((field!=expected).sum())
        mat=bpy.data.materials[material[0]]
        if mismatch or not any(getattr(n,"image",None)==img for n in mat.node_tree.nodes):
            failures.append(["物性",i,"数据或引用差异",mismatch])
        textures.append({"slot":i,"material":material[0],"sha256":hashlib.sha256(field.tobytes()).hexdigest(),
                         "colorspace":img.colorspace_settings.name,"mismatched_channels":mismatch})
    triangle_count=0
    max_loop_error=0.
    max_uv_error=0.
    raw=(DATA/"36_kit.w36").read_bytes()
    api36={"Mesh.from_pydata":bool(bpy.types.Mesh.from_pydata.__doc__),
           "bmesh.ops.remove_doubles":bool(bmesh.ops.remove_doubles.__doc__)}
    for obj in bpy.data.objects:
        if obj.type=="EMPTY":
            hooks+=1
            continue
        if obj.type!="MESH": continue
        count+=1
        mesh=obj.data
        bad=[]
        if mesh.validate(verbose=False,clean_customdata=False):bad.append("校验需修网格")
        if tuple(obj.scale)!=(1.,1.,1.) or sum(abs(x) for x in tuple(obj.location)+tuple(obj.rotation_euler))>.00001:bad.append("变换")
        if not mesh.uv_layers or not mesh.materials:bad.append("通道")
        if not mesh.polygons or any(p.area<1e-12 for p in mesh.polygons):bad.append("零面积面")
        if any(i.material_index>=len(mesh.materials) for i in mesh.polygons):bad.append("材质")
        key=obj["本区编号"].removeprefix(KEY)
        low=obj["级别"]=="简化"
        offset,size,n,idxcount,refbox=idx36[key+("~" if low else "")]
        target=np.array(refbox)
        if len(mesh.loops)!=idxcount:
            bad.append("面角数量")
        else:
            stream=zlib.decompress(raw[offset:offset+size])
            expected=np.frombuffer(stream,"<f4",count=3*n).reshape(-1,3)
            expected_uv=np.frombuffer(stream,"<f4",count=2*n,offset=24*n).reshape(-1,2)
            expected_c=np.frombuffer(stream,"<f4",count=4*n,offset=32*n).reshape(-1,4)
            order=np.frombuffer(stream,"<u4",offset=48*n).reshape(-1,3)[:,[0,2,1]].ravel()
            table=np.empty(len(mesh.vertices)*3,dtype=np.float32)
            mesh.vertices.foreach_get("co",table)
            sculpt=table.reshape(-1,3)[:,[0,2,1]]
            sculpt[:,2]*=-1
            cooked=np.empty(len(mesh.loops),dtype=np.int32)
            mesh.loops.foreach_get("vertex_index",cooked)
            uv=np.empty(len(mesh.loops)*2,dtype=np.float32)
            mesh.uv_layers.active.data.foreach_get("uv",uv)
            gap=float(np.max(np.abs(sculpt[cooked]-expected[order])))
            uv_gap=float(np.max(np.abs(uv.reshape(-1,2)-expected_uv[order])))
            max_loop_error=max(max_loop_error,gap)
            max_uv_error=max(max_uv_error,uv_gap)
            if gap>.000002 or uv_gap>.000002:bad.append(["面角坐标或UV",gap,uv_gap])
            mats=np.empty(len(mesh.polygons),dtype=np.int32)
            mesh.polygons.foreach_get("material_index",mats)
            table=np.array([m["运行采样索引"] for m in mesh.materials])
            if not np.array_equal(table[mats],np.rint(expected_c[order[::3],0]*255).astype(int)):bad.append("面材质索引")
            for label,channel in [("36_面角明度",1),("36_纹理扰动",2),("36_铺装方式",3)]:
                actual=np.empty(len(mesh.loops),dtype=np.float32)
                mesh.attributes[label].data.foreach_get("value",actual)
                if not np.array_equal(actual,expected_c[order,channel]):bad.append(label+" 差异")
            triangle_count+=idxcount//3
        points=np.array([(v[0],v[2],-v[1]) for v in obj.bound_box])
        diff=float(np.max(np.abs(target-np.array([points.min(0),points.max(0)]))))
        err_m=max(err_m,diff)
        if diff>.00002:bad.append("与运行模型包围不符")
        if not low:
            if set(x.name for x in mesh.materials)!=set(catalog36[key]["materials"]):bad.append("指派差异")
            for tag,location in catalog36[key]["hooks"].items():
                marker=bpy.data.objects.get("36_"+key+"_"+tag.removeprefix(KEY))
                if not marker or marker.parent!=obj:bad.append("挂点缺失 "+tag)
                else:
                    pos=marker.location
                    if np.linalg.norm(np.array((pos[0],pos[2],-pos[1]))-np.array(location))>.00001:bad.append("挂点偏移 "+tag)
        if bad:failures.append([obj.name,bad])
        items[obj.name]=[len(mesh.vertices),len(mesh.polygons),len(mesh.materials)]
    report={"tool":bpy.app.version_string,"build":bpy.app.build_hash.decode(),"api":api36,
            "packed_fields":textures,"runtime_triangles":triangle_count,"max_loop_delta_m":max_loop_error,"max_uv_delta":max_uv_error,
            "sha256":hashlib.sha256(blend_file.read_bytes()).hexdigest(),
            "metres":bpy.context.scene.unit_settings.scale_length,"mesh_count":count,"max_bounds_delta_m":err_m,
            "hook_count":hooks,"library_links":len(bpy.data.libraries),"materials":len(bpy.data.materials),"errors":failures,"objects":items}
    json_write(audit_file,report,2)
    print("回读母件",count,"挂点",hooks,"最大包围偏差",err_m,"外链",len(bpy.data.libraries),"异常",failures[:6])
    print("内嵌物性",len(textures),"对照运行三角",triangle_count,"面角偏差米",max_loop_error,"UV 偏差",max_uv_error)
    assert count==2*len(BUILDERS) and not failures and len(bpy.data.libraries)==0
if "--only-check" not in sys.argv:setup()
check()
