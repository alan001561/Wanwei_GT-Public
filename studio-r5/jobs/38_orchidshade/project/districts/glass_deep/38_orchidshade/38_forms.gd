extends RefCounted

const DIR:="res://districts/glass_deep/38_orchidshade/"
const GROVE=preload("38_grove.gdshader")
var catalog:Dictionary={}
var meshes:Dictionary={}
var materials:Dictionary={}
var used:Dictionary={}
var rain:=0.
var night:=0.
var wind:=.44
var pages:={}
var visible_pages:={}

func _init():
	for group in ["botany","craft"]:
		var text:=FileAccess.get_file_as_string(DIR+"forms/38_"+group+".json")
		catalog.merge(JSON.parse_string(text))

func apply_weather(n:float,r:float,f:float):
	night=clampf(n,0,1)
	rain=clampf(r,0,1)
	wind=clampf(f,0,1.8)
	for m in materials.values():
		m.set_shader_parameter("dusk",night)
		m.set_shader_parameter("dew",rain)
		m.set_shader_parameter("draft",wind)

func material(label:String) -> ShaderMaterial:
	if materials.has(label):
		return materials[label]
	var m:=ShaderMaterial.new()
	m.resource_name="38_"+label if label!="deep_slate_01" else label
	m.shader=GROVE
	var key:String={"deep_slate_01":"gneiss","wick":"linen","fall":"brook","chasm":"gneiss","step":"gneiss","veil":"lime"}.get(label,label)
	m.set_shader_parameter("albedo_sheet",load(DIR+"tile/38_"+key+".png"))
	m.set_shader_parameter("grain_sheet",load(DIR+"tile/38_"+key+"_n.png"))
	m.set_shader_parameter("surface_roughness",{"glaze":.29,"alloy":.31,"brook":.2,"leaf":.59,"skin":.49,"moss":.92}.get(key,.79))
	m.set_shader_parameter("tooth",{"leaf":.51,"skin":.31,"glaze":.25,"petal":.21,"bark":.81,"gneiss":.68,"brook":.89}.get(key,.47))
	m.set_shader_parameter("metal",.68 if key=="alloy" else .0)
	m.set_shader_parameter("leaf",1. if key=="leaf" else 0.)
	m.set_shader_parameter("flower",1. if key=="petal" else 0.)
	m.set_shader_parameter("water",1. if key=="brook" else 0.)
	m.set_shader_parameter("syrup",1. if key=="skin" else 0.)
	m.set_shader_parameter("flame",1. if label=="wick" else .0)
	m.set_shader_parameter("porous",1. if key in ["gneiss","flagstone","loam","moss","cedar","bark"] else 0.)
	if label=="deep_slate_01":
		m.set_shader_parameter("tint",Color(.68,.81,.85))
	m.set_shader_parameter("dusk",night)
	m.set_shader_parameter("dew",rain)
	m.set_shader_parameter("draft",wind)
	materials[label]=m
	return m

func hook(key:String,id:String) -> Vector3:
	var v=catalog[key].mounts[id]
	return Vector3(v[0],v[1],v[2])

func _unreadable(key:String,detail:String) -> ArrayMesh:
	push_error("38_花阴百果园 / "+key+" / "+detail)
	return null

func mesh(key:String) -> ArrayMesh:
	if meshes.has(key):
		return meshes[key]
	if not catalog.has(key):
		return _unreadable(key,"没有对应的模型记录")
	var path:=DIR+"forms/38_"+key+".mesh38"
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<12:
		return _unreadable(key,"模型文件缺失或不完整")
	# 文件指针在所有构建中都要前进，读取不能放在仅调试构建运行的断言里。
	var header:=f.get_buffer(4).get_string_from_ascii()
	if header!="O38M":
		return _unreadable(key,"模型标记错误")
	var length:=f.get_32()
	if length<28 or length>=67108864:
		return _unreadable(key,"模型长度越界")
	var raw:=f.get_buffer(f.get_length()-8).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	f.close()
	if raw.size()!=length:
		return _unreadable(key,"解压长度不符")
	var model:=ArrayMesh.new()
	model.resource_name="38_"+key
	var offset:=4
	var sections:=raw.decode_u32(0)
	var total:=0
	if sections<1 or sections>64:
		return _unreadable(key,"材质面组数量异常")
	for s in sections:
		if offset+24>length:
			return _unreadable(key,"面组缺少记录头")
		var mat:=raw.slice(offset,offset+16).get_string_from_ascii()
		var n:=raw.decode_u32(offset+16)
		var count:=raw.decode_u32(offset+20)
		offset+=24
		if n<3 or count<3 or count%3!=0 or offset+48*n+4*count>length:
			return _unreadable(key,"面组顶点或索引长度不符")
		total+=count
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=raw.slice(offset,offset+12*n).to_vector3_array()
		offset+=12*n
		arrays[Mesh.ARRAY_NORMAL]=raw.slice(offset,offset+12*n).to_vector3_array()
		offset+=12*n
		arrays[Mesh.ARRAY_TEX_UV]=raw.slice(offset,offset+8*n).to_vector2_array()
		offset+=8*n
		arrays[Mesh.ARRAY_COLOR]=raw.slice(offset,offset+16*n).to_color_array()
		offset+=16*n
		var indices:=raw.slice(offset,offset+4*count).to_int32_array()
		offset+=4*count
		# 源母件逆时针，Godot 正面顺时针。整体倒序保留每个三角的顶点组。
		indices.reverse()
		arrays[Mesh.ARRAY_INDEX]=indices
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		model.surface_set_material(s,material(mat))
		model.surface_set_name(s,mat)
	if offset!=raw.size() or total!=int(catalog[key].triangles)*3:
		return _unreadable(key,"网格尾或三角面数不符")
	meshes[key]=model
	used[key]=true
	return model

func make(key:String,parent:Node3D,p:Vector3,angle:float=0.,size:float=1.) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.name="38_"+key
	obj.mesh=mesh(key)
	obj.position=p
	obj.rotation.y=angle
	obj.scale=Vector3.ONE*size
	parent.add_child(obj,true)
	return obj

func make_geo(surfaces:Dictionary,parent:Node3D):
	for k in surfaces:
		var mat:String=k.get_slice("__",0)
		var item=surfaces[k]
		if item[0].size()==0:
			continue
		var m:=ArrayMesh.new()
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=item[0]
		arrays[Mesh.ARRAY_NORMAL]=item[1]
		arrays[Mesh.ARRAY_TEX_UV]=item[2]
		arrays[Mesh.ARRAY_COLOR]=item[3]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		m.surface_set_material(0,material(mat))
		m.surface_set_name(0,mat)
		var obj:=MeshInstance3D.new()
		obj.mesh=m
		obj.name="38_层理_"+k
		if mat in ["brook","fall","chasm","veil"]:
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "__" in k:
			var suffix:String=k.get_slice("__",1)
			var cell:=Vector2i(int(suffix.get_slice("_",0)),int(suffix.get_slice("_",1)))
			if not pages.has(cell):
				var tile:=Node3D.new()
				tile.name="38_地址_"+suffix
				parent.add_child(tile)
				pages[cell]=tile
			pages[cell].add_child(obj)
		else:
			parent.add_child(obj)

func focus_pages(p:Vector3,low:bool):
	var point:=Vector2(p.x,p.z)
	# 低档简化树木和照明。承担遮挡的地貌须覆盖试玩镜头 389 米远裁面及焦点更新余量。
	var limit:=396. if low else 421.
	for key in pages:
		var lo:=Vector2(key.x*256.-16384.,key.y*256.-4096.)
		var closest:=point.clamp(lo,lo+Vector2(256.,256.))
		var show:bool=point.distance_squared_to(closest)<limit*limit
		if visible_pages.get(key)!=show:
			visible_pages[key]=show
			pages[key].visible=show

func batch(key:String,items:Array,parent:Node3D,far:float=0.) -> MultiMeshInstance3D:
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=mesh(key)
	multi.instance_count=items.size()
	for i in items.size():
		multi.set_instance_transform(i,items[i])
	var obj:=MultiMeshInstance3D.new()
	obj.name="38_群_"+key
	obj.multimesh=multi
	obj.visibility_range_end=far
	obj.visibility_range_end_margin=5. if far>0 else .0
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj,true)
	return obj
