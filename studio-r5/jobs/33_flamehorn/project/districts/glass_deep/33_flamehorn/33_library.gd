extends RefCounted
## 可编辑母件的紧凑流。每个网格只解一次，按需释放未显示的组件。
const DIR := "res://districts/glass_deep/33_flamehorn/"
const ENAMEL := preload("33_enamel.gdshader")
const LAND := preload("33_strata.gdshader")
var packed: PackedByteArray
var book: Dictionary = {}
var meshes: Dictionary = {}
var glazes: Dictionary = {}
var loaded := false

func _init() -> void:
	var f := FileAccess.open(DIR + "33_craft.bin", FileAccess.READ)
	# 正式运行时不会执行 assert。文件指针前移必须在通常路径中发生。
	if not f or f.get_buffer(4).get_string_from_ascii() != "F33M" or f.get_32() != 3:
		push_error("33_造物库缺失或格式不符")
		return
	var count := f.get_32()
	for i in count:
		var key := f.get_buffer(f.get_32()).get_string_from_ascii()
		var pivot := Vector3(f.get_float(), f.get_float(), f.get_float())
		var nv := f.get_32()
		var ni := f.get_32()
		book[key] = [f.get_position(), nv, ni, pivot]
		f.seek(f.get_position() + nv * 36 + ni * 4)
	assert(f.get_position() == f.get_length())
	f.seek(0)
	packed = f.get_buffer(f.get_length())
	f.close()
	for style in ["ware", "fire", "steam", "textile", "ram", "floor", "deep_slate_01", "vault"]:
		var m := ShaderMaterial.new()
		m.resource_name = "deep_slate_01" if style == "deep_slate_01" else "33_" + style
		if style in ["floor", "deep_slate_01", "vault"]:
			m.shader = LAND
			m.set_shader_parameter("rock", ["floor", "deep_slate_01", "vault"].find(style))
		else:
			m.shader = ENAMEL
			m.set_shader_parameter("surface_style", maxi(0,["ware", "fire", "steam", "textile"].find(style)))
		glazes[style] = m
	loaded = true

func paint(setting: StringName, value: Variant) -> void:
	for m in glazes.values():
		m.set_shader_parameter(setting, value)

func part(key: String) -> ArrayMesh:
	if meshes.has(key):
		return meshes[key]
	assert(book.has(key),"造物录未收录 " + key)
	var rec: Array = book[key]
	var offset: int = rec[0]
	var count: int = rec[1]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = packed.slice(offset, offset + count*12).to_vector3_array()
	offset += count*12
	a[Mesh.ARRAY_NORMAL] = packed.slice(offset,offset + count*12).to_vector3_array()
	offset += count*12
	a[Mesh.ARRAY_TEX_UV] = packed.slice(offset,offset + count*8).to_vector2_array()
	offset += count*8
	var colors := PackedColorArray()
	colors.resize(count)
	for i in count:
		colors[i] = Color8(packed[offset],packed[offset+1],packed[offset+2],packed[offset+3])
		offset += 4
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_INDEX] = packed.slice(offset,offset + rec[2]*4).to_int32_array()
	var m := ArrayMesh.new()
	m.resource_name = "33_" + key
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var style := "ware"
	if key.begins_with("ram_"): style = "ram"
	if key.begins_with("eaves_"): style = "textile"
	if key == "fire": style = "fire"
	if key == "vapor": style = "steam"
	m.surface_set_material(0,glazes[style])
	meshes[key] = m
	return m

func put(parent: Node3D, key: String, p:=Vector3.ZERO, yaw:=0.0, size:=Vector3.ONE) -> MeshInstance3D:
	var it := MeshInstance3D.new()
	it.name = "33_"+key
	it.mesh = part(key)
	it.transform = Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p)
	parent.add_child(it)
	return it

func batch(parent: Node3D, key: String, poses: Array, shadows:=false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = part(key)
	mm.instance_count = poses.size()
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	var node := MultiMeshInstance3D.new()
	node.name = "33_" + key + "_群"
	node.multimesh = mm
	if not shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
