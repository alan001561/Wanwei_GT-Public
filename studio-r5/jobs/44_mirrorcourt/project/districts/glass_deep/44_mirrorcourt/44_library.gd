extends RefCounted

const HERE := "res://districts/glass_deep/44_mirrorcourt/"
const DIR := HERE + "library/"
const CRAFT := preload("44_craft.gdshader")
const WATER := preload("44_water.gdshader")
var catalog: Dictionary
var terrain: Dictionary
var material: ShaderMaterial
var water: ShaderMaterial
var colors: Dictionary = {}
var meshes: Dictionary = {}
var _forms: FileAccess
var _land: FileAccess
var _finish: FileAccess
var _tide: FileAccess
var _contact:Array
var seen: Dictionary = {}

func load_all() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string(DIR+"44_catalog.json"))
	terrain = JSON.parse_string(FileAccess.get_file_as_string(DIR+"44_plan.json"))
	var fine:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR+"44_inlay.json"))
	# 只对同一测绘底本安置二次细作，避免更换底本后把挂饰装到其他模型上。
	for edit in fine.change:
		var base:Dictionary = terrain.props[int(edit.i)]
		if edit.m!=base.m or edit.was!=base.p:
			push_error("44_细作底本不一致，陈设序号 "+str(int(edit.i)))
			catalog.clear()
			return
		base.merge(edit.set,true)
	# 同步撤下拐角处相互穿插的旧廊节和原碰撞，保留其余陈设的相对顺序。
	for group in ["props","boxes"]:
		var indices:Array=fine.retire if group=="props" else fine.retireBoxes
		indices.sort()
		indices.reverse()
		for i in indices:terrain[group].remove_at(int(i))
	terrain.props.append_array(fine.add)
	terrain.boxes.append_array(fine.boxes)
	terrain.stories = fine.stories
	terrain.craft = fine.craft
	catalog.merge(fine.catalog)
	var edge:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+"44_tide.json"))
	terrain.chunks.append_array(edge.chunks)
	_contact=edge.contact
	_forms = FileAccess.open(DIR+"44_forms.m44", FileAccess.READ)
	_land = FileAccess.open(DIR+"44_ground.m44", FileAccess.READ)
	_finish = FileAccess.open(DIR+"44_inlay.m44", FileAccess.READ)
	_tide = FileAccess.open(DIR+"44_tide.m44",FileAccess.READ)
	var tex := FileAccess.open(DIR+"44_fields.m44", FileAccess.READ)
	# 发布构建可能移除 assert。头标读取必须始终执行，否则图集长度会误读为文件头。
	for item in [[_forms,"M44G"],[_finish,"M44G"],[_land,"M44T"],[_tide,"M44T"],[tex,"M44F"]]:
		if item[0]==null or item[0].get_buffer(4).get_string_from_ascii()!=item[1]:
			push_error("44_运行库无法读取 "+str(item[1]))
			catalog.clear()
			return
	material = ShaderMaterial.new()
	material.resource_name = "44_细作"
	material.shader = CRAFT
	water = ShaderMaterial.new()
	water.resource_name = "44_池水"
	water.shader = WATER
	for param in [&"pattern",&"micro"]:
		var img := Image.new()
		var result := img.load_png_from_buffer(tex.get_buffer(tex.get_32()))
		if result != OK:
			push_error("44_材质载入失败 "+str(result))
			continue
		img.generate_mipmaps()
		material.set_shader_parameter(param,ImageTexture.create_from_image(img))
	colors[0] = material
	for c in [Vector3(0.78,1.06,1.09),Vector3(1.11,0.92,0.83),Vector3(0.88,0.85,1.15),Vector3(0.9,1.1,0.77),Vector3(1.04,0.78,0.9),Vector3(1.08,1.02,0.8),Vector3(0.79,0.95,0.96)]:
		var clone := material.duplicate() as ShaderMaterial
		clone.resource_name = "44_园色_"+str(colors.size())
		clone.set_shader_parameter(&"stain",c)
		colors[colors.size()] = clone

func set_weather(t: float, night: float, wet: float, low: bool) -> void:
	for mat in colors.values()+[water]:
		mat.set_shader_parameter(&"wet",wet)
		mat.set_shader_parameter(&"night",night)
		mat.set_shader_parameter(&"economy",low)
		mat.set_shader_parameter(&"clock44",t)

func _decode(file: FileAccess, span: Dictionary, label: String) -> ArrayMesh:
	file.seek(int(span.offset))
	var buf := file.get_buffer(int(span.compressed)).decompress(int(span.bytes),FileAccess.COMPRESSION_DEFLATE)
	var cnt := int(span.vertices)
	var n := cnt*12
	var packed: Array = []
	packed.resize(Mesh.ARRAY_MAX)
	packed[Mesh.ARRAY_VERTEX] = buf.slice(0,n).to_vector3_array()
	packed[Mesh.ARRAY_NORMAL] = buf.slice(n,2*n).to_vector3_array()
	packed[Mesh.ARRAY_TEX_UV] = buf.slice(2*n,2*n+cnt*8).to_vector2_array()
	packed[Mesh.ARRAY_COLOR] = buf.slice(2*n+cnt*8,4*n).to_color_array()
	packed[Mesh.ARRAY_INDEX] = buf.slice(4*n).to_int32_array()
	var result := ArrayMesh.new()
	result.resource_name = label
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,packed)
	result.surface_set_material(0,water if span.get("water",false) else material)
	return result

func form(code: String, level: int) -> ArrayMesh:
	var key := code+"_"+str(level)
	if not meshes.has(key):
		var span: Dictionary = catalog[code].lod[level]
		meshes[key] = _decode(_finish if span.get("inlay",false) else _forms,span,key)
	seen[code] = int(seen.get(code,0)) | (1 << level)
	return meshes[key]

func ground(index: int) -> ArrayMesh:
	var span:Dictionary=terrain.chunks[index]
	return _decode(_tide if span.get("tide",false) else _land,span,"44_地景_"+str(index))

func collision(index: int) -> PackedVector3Array:
	var rec: Array = terrain.collision[index]
	_land.seek(int(rec[0]))
	var vertices:=_land.get_buffer(int(rec[2])).decompress(int(rec[1]),FileAccess.COMPRESSION_DEFLATE).to_vector3_array()
	if index==0:
		_tide.seek(int(_contact[0]))
		vertices.append_array(_tide.get_buffer(int(_contact[2])).decompress(int(_contact[1]),FileAccess.COMPRESSION_DEFLATE).to_vector3_array())
	return vertices
