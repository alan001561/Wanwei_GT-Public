"""用 Blender 后台生成米制工作母件，无灯、无相机、无烘焙。"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from kiln import *
import bpy

bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.name='45｜瓷宴造物台'
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=1.
scene.unit_settings.length_unit='METERS'
scene.render.image_settings.file_format='PNG'
scene['说明']='金葱清汤面朝向 -Y；Z 向上。开关「粗胎」集合看低档，不要与细胎重叠。'
scene['转轴']='游戏 (x,y,z) → 工坊 (x,-z,y)。每件原点为桌面、地面或悬点。'
scene['供给']='只包含本地创作的曲面、材质与挂点；不含演员、外部链接或移植脚本。'
# 重建时写在独立工作副本中。拒绝覆盖首席母件和已经存在的重建结果。
dst=SRC/'masters'/'45_rebuilt'
file=dst/'45_瓷宴造物台.blend'
if file.exists() or (SRC.parent/'ready.json').exists():
    raise RuntimeError('请在未冻结且没有重建文件的新副本中执行')
(dst/'textures').mkdir(parents=True,exist_ok=True)
images={}
def texture(name,a,cs):
    n=a.shape[0]
    im=bpy.data.images.new(name,width=n,height=n,alpha=True,float_buffer=False)
    im.alpha_mode='CHANNEL_PACKED'
    im.colorspace_settings.name=cs
    pixels=np.ones((n,n,4),dtype=np.float32)
    pixels[:,:,:a.shape[2]]=a[::-1].astype(np.float32)*(1./255.)
    im.pixels.foreach_set(pixels.ravel())
    im.update()
    path=dst/'textures'/(name+'.png')
    im.filepath_raw=str(path)
    im.file_format='PNG'
    im.save()
    im.filepath_raw='//textures/'+name+'.png'
    packed=path.read_bytes()
    im.pack(data=packed,data_len=len(packed))
    images[name]=im
    return im

lib={}
catalog=json.loads((ART/'45_glaze.json').read_text('utf-8'))
with (ART/'45_glaze.bin').open('rb') as f:
    for key,(offset,size,n,title,rough,metal,emit,alpha,amplitude) in catalog.items():
        f.seek(offset)
        a=np.frombuffer(zlib.decompress(f.read(size)),dtype='u1')
        rgba=a[:4*n*n].reshape(n,n,4)
        nm=a[4*n*n:].reshape(n,n,3).copy()
        nm[:,:,1]=255-nm[:,:,1]
        al=texture('45_'+key+'_colorR',rgba,'sRGB')
        no=texture('45_'+key+'_normal',nm,'Non-Color')
        mat=bpy.data.materials.new('45_'+key+'｜'+title)
        mat.use_nodes=True
        mat['编目']=key
        mat['通道']='色彩 sRGB，A 粗糙度；另图切线空间法线'
        tree=mat.node_tree;link=tree.links.new
        def node(t,x,y):
            o=tree.nodes.new(t);o.location=(x,y);return o
        bs=next(o for o in tree.nodes if o.type=='BSDF_PRINCIPLED')
        tex=node('ShaderNodeTexImage',-990,151);tex.image=al
        normal=node('ShaderNodeTexImage',-990,-259);normal.image=no
        col=node('ShaderNodeVertexColor',-680,495);col.layer_name='45_pigment'
        mix=node('ShaderNodeMixRGB',-400,248)
        mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1
        link(col.outputs[0],mix.inputs[1]);link(tex.outputs[0],mix.inputs[2])
        link(mix.outputs[0],bs.inputs['Base Color']);link(tex.outputs[1],bs.inputs['Roughness'])
        nmnode=node('ShaderNodeNormalMap',-409,-211)
        nmnode.inputs[0].default_value=min(1.,amplitude*.55)
        link(normal.outputs[0],nmnode.inputs[1]);link(nmnode.outputs[0],bs.inputs['Normal'])
        bs.inputs['Metallic'].default_value=metal
        bs.inputs['Alpha'].default_value=alpha
        if emit:
            link(mix.outputs[0],bs.inputs['Emission Color'])
            bs.inputs['Emission Strength'].default_value=emit
        lib[key]=mat

def collection(name,parent=None,hidden=False):
    c=bpy.data.collections.new(name)
    (parent or scene.collection).children.link(c)
    c.hide_viewport=hidden;c.hide_render=hidden
    return c
def empty(name,col,location,parent=None,size=.022):
    e=bpy.data.objects.new(name,None)
    col.objects.link(e)
    e.parent=parent;e.location=location
    e.empty_display_type='PLAIN_AXES';e.empty_display_size=size
    return e
def coord(p):return (p[0],-p[2],p[1])
def orient(v):return v[:,[0,2,1]]*np.asarray([1,-1,1],dtype=np.float32)
def meshdata(file,info):
    file.seek(info['at'])
    raw=zlib.decompress(file.read(info['size']))
    verts=[];normals=[];uvs=[];faces=[];colors=[];ids=[];mats=[]
    start=0;pos=0
    for idx,(mat,n,ni,run) in enumerate(info['s']):
        a,b,uv,ii,start=load_part(raw,start,n,ni)
        verts.append(orient(a));normals.append(orient(b))
        t=uv.copy();t[:,1]=1-t[:,1];uvs.append(t)
        faces.append(ii+pos);pos+=n
        ids.append(np.full(ni//3,idx,dtype=np.int32));mats.append(lib[mat])
        c=np.ones((n,4),np.float32);old=0
        for end,tint in run:
            c[old:end,:3]=np.asarray(rgb(tint))/255.
            old=end
        colors.append(c)
    return tuple(map(np.concatenate,[verts,normals,uvs,faces,colors,ids]))+(mats,)
def insert(c,parent,key,info,file):
    v,n,uv,f,tint,mi,mats=meshdata(file,info)
    mesh=bpy.data.meshes.new(key)
    mesh.from_pydata(v.tolist(),[],f.tolist())
    if mesh.validate(verbose=False): raise ValueError('网格被修复 '+key)
    for mat in mats:mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index',mi)
    mesh.polygons.foreach_set('use_smooth',np.ones(len(f),dtype=bool))
    mesh.uv_layers.new(name='45_kiln').data.foreach_set('uv',uv[f].ravel())
    att=mesh.color_attributes.new(name='45_pigment',type='BYTE_COLOR',domain='POINT')
    att.data.foreach_set('color_srgb',tint.ravel())
    mesh.normals_split_custom_set_from_vertices(n.tolist())
    mesh.update()
    obj=bpy.data.objects.new(key,mesh)
    c.objects.link(obj);obj.parent=parent
    obj['键']=key;obj['单位']='米'
    for sid,p in info['sockets'].items():
        hook=empty(sid,c,coord(p),obj,.012)
        hook['挂点']=sid
    return obj

def read(name):
    return json.loads((ART/(name+'.json')).read_text(encoding='utf-8'))
menu=read('45_courses')
foods=read('45_feast')
tools=read('45_implements')
with (ART/'45_feast.bin').open('rb') as fb,(ART/'45_implements.bin').open('rb') as tb:
    for tier in (0,1):
        master=collection('45_细胎｜近摄' if not tier else '45_粗胎｜低档',hidden=bool(tier))
        category=collection('45_宴｜分层成品',master)
        for i,d in enumerate(menu['menu']):
            name='45_%02d｜%s'%(i,d['name'])
            sub=collection(name,category)
            parent=empty(name,sub,(.476*(i%6),.413*(i//6),0))
            for k in (['45_v%02d_%d'%(d['vessel'],tier)]+['45_d%02d_%s_%d'%(i,x,tier) for x in d['layers']]):
                insert(sub,parent,k,foods[k],fb)
        ware=collection('45_器｜十二式单件',master)
        for i,spec in enumerate(menu['vessels']):
            key='45_v%02d_%d'%(i,tier)
            parent=empty('45_'+spec[0],ware,(.476*(i%6),2.01+.49*(i//6),0))
            insert(ware,parent,key,foods[key],fb)
        counter=collection('45_用｜厨具与家具',master)
        items=['board','hearth','plate','table','stool','kettle','urn','lamp','wok','ladle','sticks','blade']
        points=[(0,4,0),(2,4,0),(4,4,0),(2,6.5,0),(5.1,6.5,0),(3.61,.14,0),(4.11,.12,0),
                (4.89,.42,.84),(3.52,1.13,0),(3.46,1.85,0),(4.11,1.77,0),(4.67,1.81,0)]
        for name,p in zip(items,points):
            key='45_%s_%d'%(name,tier)
            parent=empty('45_'+name,counter,p)
            insert(counter,parent,key,tools[key],tb)
    action=collection('45_火候｜八项可编辑形态键')
    for i,title in enumerate(menu['moves']):
        key='45_morph_%d_0'%i;end='45_morph_%d_1'%i
        part=empty('45_'+title,action,(-1.7+.538*(i%2),.565*(i//2),0))
        obj=insert(action,part,key,tools[key],tb)
        obj.shape_key_add(name='备料')
        target=obj.shape_key_add(name='出锅')
        cooked=meshdata(tb,tools[end])
        assert np.array_equal(meshdata(tb,tools[key])[3],cooked[3]),key
        target.data.foreach_set('co',cooked[0].astype(np.float32).ravel())
        target.value=0
        target.keyframe_insert(data_path='value',frame=1)
        target.value=1
        target.keyframe_insert(data_path='value',frame=60)
scene.frame_start=1;scene.frame_end=74;scene.frame_set(1)
scene.render.fps=30
bpy.ops.wm.save_as_mainfile(filepath=str(file),compress=True,relative_remap=False)
bpy.ops.wm.open_mainfile(filepath=str(file),load_ui=False,use_scripts=False)
meshes=[o for o in bpy.data.objects if o.type=='MESH']
assert all(o.scale[:]==(1.,1.,1.) and o.rotation_euler[:]==(0.,0.,0.) and o.location[:]==(0.,0.,0.) for o in meshes)
assert all(o.data.uv_layers and len(o.data.materials)>0 for o in meshes)
assert all(i.packed_file for i in bpy.data.images if i.type=='IMAGE')
assert all(i.filepath.startswith('//textures/45_') for i in bpy.data.images if i.type=='IMAGE')
assert len([o for o in meshes if o.data.shape_keys])==8
report={'Blender':bpy.app.version_string,'文件':file.name,'已保存并重新打开':True,
        '单位':bpy.context.scene.unit_settings.system,'网格':len(meshes),'非归一化变换':0,
        '材质':len(bpy.data.materials),'内嵌纹理':len([i for i in bpy.data.images if i.packed_file]),
        '带夹点的空物体':len([o for o in bpy.data.objects if '挂点' in o]),'形态键组':8,
        '实测局部直径或长宽高米':{k:list(bpy.data.objects[k].dimensions) for k in
                   ('45_v00_0','45_d00_heart_0','45_sticks_0','45_board_0','45_hearth_0','45_lamp_0','45_table_0')}}
out_json(PROOF/'45_blender_rebuilt.json',report,2)
print(json.dumps(report,ensure_ascii=False))
