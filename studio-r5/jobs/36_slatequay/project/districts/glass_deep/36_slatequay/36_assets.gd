extends RefCounted

## 按字节偏移展开近景。原始顶点、法线、米制 UV、材质属性与 Blender 使用相同母件。
const ROOT := "res://districts/glass_deep/36_slatequay/"
const DIR := ROOT+"data/"
const STONE := preload("res://districts/glass_deep/36_slatequay/36_surface.gdshader")
const WATER := preload("res://districts/glass_deep/36_slatequay/36_water.gdshader")
var kit: Dictionary
var land: Dictionary
var models: Dictionary
var materials: Array
var clusters: Array
var cached := {}
var files := {}
var shaders: Array[ShaderMaterial] = []
var loaded_ids := {}
var faults := PackedStringArray()
var opened := false
var bytes_loaded := 0

static func read_json(name: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR+"36_"+name+".json"))

func install() -> void:
	if opened:
		return
	kit=read_json("kit")
	land=read_json("land")
	models=read_json("catalog")
	materials=read_json("materials")
	clusters=read_json("arrange")
	for id in ["kit","land"]:
		var f:=FileAccess.open(DIR+"36_"+id+".w36",FileAccess.READ)
		if f==null or f.get_buffer(8).get_string_from_ascii()!="SQ36M01\n":
			faults.append("网格容器头 "+id)
			continue
		files[id]=f
	var stone:=ShaderMaterial.new()
	stone.shader=STONE
	stone.resource_name="deep_slate_01"
	var bytes:=FileAccess.get_file_as_bytes(DIR+"36_pbr.w36")
	var field:=Image.create_from_data(2048,1024,false,Image.FORMAT_RGBA8,bytes)
	field.generate_mipmaps()
	stone.set_shader_parameter("substance",ImageTexture.create_from_image(field))
	var colors:=PackedByteArray()
	for part in ["lo","hi"]:
		for band in materials:
			colors.append_array(String(band[part]).hex_decode())
			colors.append(255)
	var table:=Image.create_from_data(32,2,false,Image.FORMAT_RGBA8,colors)
	stone.set_shader_parameter("pigment",ImageTexture.create_from_image(table))
	shaders.append(stone)
	for i in range(3):
		var water:=ShaderMaterial.new()
		water.shader=WATER
		water.set_shader_parameter("mode",i)
		water.resource_name=["36_暗河水","36_石上积水","36_漫流"][i]
		shaders.append(water)
	opened=true

func _decode(file: String, key: String, row: Array, shader_index: int) -> ArrayMesh:
	var f: FileAccess=files[file]
	var count:=int(row[2])
	var indices:=int(row[3])
	var size:=count*48+indices*4
	f.seek(int(row[0]))
	var packed:=f.get_buffer(int(row[1]))
	var bin:=packed.decompress(size,FileAccess.COMPRESSION_DEFLATE)
	if bin.size()!=size:
		faults.append("网格长度 "+key)
		return null
	bytes_loaded+=size
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=bin.slice(0,count*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=bin.slice(count*12,count*24).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV]=bin.slice(count*24,count*32).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR]=bin.slice(count*32,count*48).to_color_array()
	arrays[Mesh.ARRAY_INDEX]=bin.slice(count*48).to_int32_array()
	var mesh:=ArrayMesh.new()
	mesh.resource_name="36_"+key
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,shaders[shader_index])
	return mesh

func model(id: String, low := false) -> ArrayMesh:
	var key:=id+("~" if low else "")
	if not kit.has(key):
		faults.append("未知母件 "+id)
		return null
	if not cached.has(key):
		cached[key]=_decode("kit",key,kit[key],0)
	loaded_ids[id]=true
	return cached[key]

func piece(id: String, p: Vector3, low := false) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.name="36_"+id
	obj.mesh=model(id,low)
	obj.position=p
	return obj

func patch(id: String) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name="36_"+id
	var kind:=id.get_slice("_",0)
	var index:=int({"river":1,"pool":2,"flow":3}.get(kind,0))
	node.mesh=_decode("land",id,land[id],index)
	if index!=0 or kind in ["far","edge","fine"]:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func item_transform(data: Array) -> Transform3D:
	var b:=Basis(Vector3.UP,data[4])
	if data.size()>10:b=b*Basis(Vector3.RIGHT,data[10])
	b.x=(b.x+Vector3.UP*data[9])*data[5]
	b.y*=data[6]
	b.z=(b.z+Vector3.UP*data[8])*data[7]
	return Transform3D(b,Vector3(data[1],data[2],data[3]))

func batch(list: Array, low: bool, tier: int) -> Node3D:
	var group:=Node3D.new()
	var buckets:={}
	for data in list:
		var id: String=data[0]
		if not buckets.has(id):
			buckets[id]=[]
		buckets[id].append(data)
	for id in buckets:
		var items: Array=buckets[id]
		var inst:=MultiMeshInstance3D.new()
		inst.name="36_"+id
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=model(id,low)
		multi.instance_count=items.size()
		for i in range(items.size()):
			multi.set_instance_transform(i,item_transform(items[i]))
		inst.multimesh=multi
		if tier==0 or tier==3 or low:
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(inst)
	return group

func update_weather(night: float,wet: float,reduced: bool) -> void:
	for sh in shaders:
		sh.set_shader_parameter("night",night)
		sh.set_shader_parameter("damp",wet)
	shaders[0].set_shader_parameter("reduced",reduced)

func update_lamps(lights: Array) -> void:
	var keys:=["lamp_a","lamp_b","lamp_c","lamp_d"]
	for j in range(4):
		var p: Vector3=lights[j] if j<lights.size() else Vector3(0,-600,0)
		for sh in shaders:
			sh.set_shader_parameter(keys[j],p)
