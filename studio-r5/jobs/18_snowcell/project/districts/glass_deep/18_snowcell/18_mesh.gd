extends RefCounted

const ART := "res://districts/glass_deep/18_snowcell/18_art/18_"
const MINERAL = preload("res://districts/glass_deep/18_snowcell/18_mineral.gdshader")
const CRAFT = preload("res://districts/glass_deep/18_snowcell/18_craft.gdshader")
const TYPES := [
	"18_rime_062", "18_lamina_245", "18_blue_570", "deep_slate_01",
	"18_bedrock", "18_cedar", "18_bronze", "18_porcelain", "18_linen",
	"18_paper_lamp", "18_hoar", "18_meltwater", "18_flame", "18_ink",
	"18_sherbet", "18_tile", "18_hemp", "18_paper_window", "18_ember", "18_copper", "18_powder"
]
var materials: Array[ShaderMaterial] = []
var active := {}
var issues: Array[String] = []
var surfaces_read := 0

func _init() -> void:
	for k in TYPES.size():
		var mat := ShaderMaterial.new()
		mat.resource_name = TYPES[k]
		mat.shader = MINERAL if k in [0, 1, 2, 3, 4, 10, 11, 20] else CRAFT
		mat.set_shader_parameter("kind", k)
		if k < 3:
			mat.set_shader_parameter("ice_depth", [0.62, 2.45, 5.70][k])
		materials.append(mat)

func _bad(msg: String) -> ArrayMesh:
	issues.append(msg)
	push_error("白绒冰坊·网格读取失败 " + msg)
	return null

func read(tag: String) -> ArrayMesh:
	if active.has(tag):
		return active[tag]
	if tag.contains("/") or tag.contains(".."):
		return _bad(tag)
	var file := FileAccess.open(ART + tag + ".s18", FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "S18G" or file.get_32() != 2:
		return _bad(tag + " 文件头")
	var n := file.get_32()
	var total := file.get_32()
	if n < 1 or n > TYPES.size() or total < 12 or total > 128*1024*1024:
		return _bad(tag + " 长度")
	var bytes := file.get_buffer(file.get_length() - 16).decompress(total, FileAccess.COMPRESSION_DEFLATE)
	file.close()
	if bytes.size() != total:
		return _bad(tag + " 解压")
	var mesh := ArrayMesh.new()
	mesh.resource_name = "18_" + tag
	var off := 0
	for i in n:
		if off + 12 > total:
			return _bad(tag + " 分面头")
		var k := bytes.decode_u32(off)
		var v := bytes.decode_u32(off + 4)
		var idx := bytes.decode_u32(off + 8)
		off += 12
		if k >= TYPES.size() or idx % 3 != 0 or v < 3 or off + v*48 + idx*4 > total:
			return _bad(tag + " 顶点或材质索引")
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = bytes.slice(off,off+v*12).to_vector3_array()
		off += v*12
		a[Mesh.ARRAY_NORMAL] = bytes.slice(off,off+v*12).to_vector3_array()
		off += v*12
		a[Mesh.ARRAY_TEX_UV] = bytes.slice(off,off+v*8).to_vector2_array()
		off += v*8
		a[Mesh.ARRAY_COLOR] = bytes.slice(off,off+v*16).to_color_array()
		off += v*16
		a[Mesh.ARRAY_INDEX] = bytes.slice(off,off+idx*4).to_int32_array()
		off += idx*4
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_material(i,materials[k])
		mesh.surface_set_name(i,TYPES[k])
		surfaces_read += 1
	if off != total:
		return _bad(tag + " 尾部字节")
	active[tag] = mesh
	return mesh

func instance(parent: Node3D, tag: String, label: String = "") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "18_" + (tag if label.is_empty() else label)
	node.mesh = read(tag)
	parent.add_child(node)
	return node

func params(night: float, low: bool) -> void:
	for mat in materials:
		mat.set_shader_parameter("dusk",night)
		mat.set_shader_parameter("lean",low)

func wet(p: Vector3, condensation: float, melting: float) -> void:
	for k in [0,1,2,3]:
		materials[k].set_shader_parameter("focus",p)
		materials[k].set_shader_parameter("runoff",melting)
	materials[7].set_shader_parameter("beads",condensation)
