# 无需编辑器缓存。只读本区导出的米制网格，通道与 Blender 母件共源。
extends RefCounted

const BASE := "res://districts/glass_deep/41_cedarpiazza/"
const BridgeFit = preload("41_bridge_fit.gd")
var stone: ShaderMaterial
var objects := {}
var failures: Array[String] = []

func prepare() -> void:
	stone = ShaderMaterial.new()
	stone.shader = load(BASE+"41_earth.gdshader")
	for pic in ["earth","relief"]:
		var bytes := FileAccess.get_file_as_bytes(BASE+"materials/41_"+pic+".p41")
		var image := Image.new()
		if image.load_png_from_buffer(bytes) != OK or image.get_width()!=1680 or image.get_height()!=1680:
			failures.append(pic+" 图集异常")
			continue
		image.generate_mipmaps(pic=="relief")
		stone.set_shader_parameter(pic,ImageTexture.create_from_image(image))

func _invalid(key: String) -> ArrayMesh:
	failures.append(key)
	push_error("41 资源校验失败 "+key)
	return null

func read(key: String) -> ArrayMesh:
	if objects.has(key): return objects[key]
	var buffer := FileAccess.get_file_as_bytes(BASE+"meshes/41_"+key+".m41")
	if buffer.size()<16 or buffer.slice(0,4).get_string_from_ascii()!="CP41": return _invalid(key)
	var n := buffer.decode_u32(4)
	var size := buffer.decode_u32(8)
	var total := buffer.decode_u32(12)
	if n==0 or size%3 or total>32000000 or total!=n*48+size*4: return _invalid(key)
	var raw := buffer.slice(16).decompress(total,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=total: return _invalid(key)
	var vertices := PackedVector3Array()
	vertices.resize(n)
	var normals := PackedVector3Array()
	normals.resize(n)
	var tex := PackedVector2Array()
	tex.resize(n)
	var tint := PackedColorArray()
	tint.resize(n)
	var block := raw.slice(0,n*48).to_float32_array()
	for i in n:
		var j := i*3
		vertices[i] = Vector3(block[j],block[j+1],block[j+2])
		j += n*3
		normals[i] = Vector3(block[j],block[j+1],block[j+2])
		j = n*6+i*2
		tex[i] = Vector2(block[j],block[j+1])
		j = n*8+i*4
		tint[i] = Color(block[j],block[j+1],block[j+2],block[j+3])
	var indices := raw.slice(n*48).to_int32_array()
	BridgeFit.fit(key,vertices,normals,tex,tint,indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = tex
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_INDEX] = indices
	var model := ArrayMesh.new()
	model.resource_name = "41_"+key
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	model.surface_set_material(0,stone)
	objects[key]=model
	return model

func single(key: String, parent: Node3D, p: Vector3, yaw := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "41_"+key
	node.mesh = read(key)
	node.position = p
	node.rotation.y = yaw
	parent.add_child(node)
	return node
