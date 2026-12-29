extends RefCounted

## 只按需打开本组的本地字节流。不依赖导入缓存、编辑器、全局类或外部脚本。
const ROOT := "res://districts/glass_deep/45_banquetware/art/"
var index: Dictionary = {}
var menus: Dictionary
var pickups: Array
var glaze: Dictionary
var banks: Dictionary = {}
var cache: Dictionary = {}
var library: Dictionary = {}
var opened: Dictionary = {}
var wet := 0.0
var night := 0.0
var failures: Array[String] = []

func _init():
	menus = data("45_courses")
	pickups = data("45_pickups").tips
	glaze = data("45_glaze")
	for stem in ["45_feast", "45_implements", "45_street", "45_entry", "45_valley","45_finish"]:
		if not FileAccess.file_exists(ROOT + stem + ".json"):
			continue
		var table: Dictionary = data(stem)
		var bank := FileAccess.open(ROOT + stem + ".bin", FileAccess.READ)
		if bank == null or bank.get_buffer(8).get_string_from_ascii() != "BW45.02\n":
			_problem("缺失或不兼容的本地模型库 " + stem)
			continue
		banks[stem] = bank
		for k in table:
			assert(not index.has(k), "模型重名 " + k)
			table[k].bank = stem
			index[k] = table[k]
	banks["glaze"] = FileAccess.open(ROOT + "45_glaze.bin", FileAccess.READ)

func _problem(text: String):
	failures.append(text)
	push_error("45 | " + text)

func data(stem: String) -> Dictionary:
	var v = JSON.parse_string(FileAccess.get_file_as_string(ROOT + stem + ".json"))
	return v if v is Dictionary else {}

func _image(raw: PackedByteArray, side: int, format: int) -> ImageTexture:
	var im := Image.create_from_data(side, side, false, format, raw)
	im.generate_mipmaps(format == Image.FORMAT_RGB8)
	return ImageTexture.create_from_image(im)

func material(id: String) -> StandardMaterial3D:
	if library.has(id):
		return library[id]
	var spec: Array = glaze[id]
	var pack: FileAccess = banks.glaze
	pack.seek(int(spec[0]))
	var side := int(spec[2])
	var n := side * side
	var raw := pack.get_buffer(int(spec[1])).decompress(n * 7, FileAccess.COMPRESSION_DEFLATE)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "45_" + spec[3] if id != "slate" else "deep_slate_01"
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = _image(raw.slice(0, n * 4), side, Image.FORMAT_RGBA8)
	mat.roughness_texture = mat.albedo_texture
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	mat.metallic = float(spec[5])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.normal_enabled = float(spec[8]) > 0.0
	if mat.normal_enabled:
		mat.normal_texture = _image(raw.slice(n * 4), side, Image.FORMAT_RGB8)
		mat.normal_scale = float(spec[8]) * 0.58
	if float(spec[7]) < 1.0:
		# 标准材质透明时会读出粗糙度 A，因此另给漫反射一张不带 A 的视图。
		var temp := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, raw.slice(0, n * 4))
		temp.convert(Image.FORMAT_RGB8)
		temp.generate_mipmaps()
		mat.albedo_texture = ImageTexture.create_from_image(temp)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1, 1, 1, float(spec[7]))
		mat.render_priority = 1 if id == "broth" else 2
	if id in ["leaf", "silk", "mist", "paper", "water", "grain", "skin"]:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if id in ["celadon", "syrup", "broth", "ink", "wet"]:
		mat.metallic_specular = 0.63
	if float(spec[6]) > 0:
		mat.emission_enabled = true
		mat.emission = Color("ff9b39") if id != "mist" else Color("fff1ce")
		mat.emission_texture = mat.albedo_texture
	library[id] = mat
	_light(id, mat)
	return mat

func _light(id: String, mat: StandardMaterial3D):
	if mat.emission_enabled:
		mat.emission_energy_multiplier = float(glaze[id][6]) * (0.76 + night * 0.66)
	mat.roughness = 1.0 - wet * 0.57 if id in ["slate", "stone", "tile", "wood", "wet"] else 1.0

func light(night_amount: float, rain: float):
	night = clampf(night_amount, 0, 1)
	wet = clampf(rain, 0, 1)
	for id in library:
		_light(id, library[id])

func _arrays(key: String, with_paint := true) -> Array:
	var info: Dictionary = index[key]
	var f: FileAccess = banks[info.bank]
	f.seek(int(info.at))
	var raw := f.get_buffer(int(info.size)).decompress(int(info.raw), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(info.raw):
		_problem("解压不完整 " + key)
		return []
	var at := 0
	var result := []
	for s in info.s:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var n := int(s[1])
		var ix := int(s[2])
		a[Mesh.ARRAY_VERTEX] = raw.slice(at, at + 12 * n).to_vector3_array()
		at += 12 * n
		a[Mesh.ARRAY_NORMAL] = raw.slice(at, at + 12 * n).to_vector3_array()
		at += 12 * n
		a[Mesh.ARRAY_TEX_UV] = raw.slice(at, at + 8 * n).to_vector2_array()
		at += 8 * n
		a[Mesh.ARRAY_TANGENT] = raw.slice(at, at + 16 * n).to_float32_array()
		at += 16 * n
		a[Mesh.ARRAY_INDEX] = raw.slice(at, at + ix * 4).to_int32_array()
		at += ix * 4
		if with_paint:
			var colors := PackedColorArray()
			colors.resize(n)
			var first := 0
			for run in s[3]:
				var end := int(run[0])
				var c := Color(String(run[1]))
				if first == 0 and end == n:
					colors.fill(c)
				else:
					for k in range(first, end):
						colors[k] = c
				first = end
			a[Mesh.ARRAY_COLOR] = colors
		result.append(a)
	assert(at == raw.size(), "45 | 分层偏移不符 " + key)
	return result

func mesh(key: String) -> ArrayMesh:
	if cache.has(key):
		return cache[key]
	if not index.has(key):
		_problem("模型不存在 " + key)
		return null
	var result := ArrayMesh.new()
	result.resource_name = key
	var initial := _arrays(key)
	var morph := key.begins_with("45_morph_") and key.ends_with("_0")
	var cooked := []
	if morph:
		result.add_blend_shape("Cooked")
		result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		cooked = _arrays(key.left(-1) + "1", false)
	for i in initial.size():
		var mat_id: String = index[key].s[i][0]
		var keys := []
		if morph:
			assert(initial[i][Mesh.ARRAY_INDEX] == cooked[i][Mesh.ARRAY_INDEX])
			for j in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
				cooked[i][j] = null
			keys.append(cooked[i])
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, initial[i], keys)
		result.surface_set_name(i, "45_" + mat_id)
		result.surface_set_material(i, material(mat_id))
	cache[key] = result
	opened[key] = true
	return result

func hook(key: String, id: String) -> Vector3:
	return vec(index[key].sockets[id])

func vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func show_piece(parent: Node3D, key: String, p := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = key
	obj.mesh = mesh(key)
	obj.position = p
	obj.rotation.y = yaw
	if key.contains("steam") or key.contains("spark") or key.contains("flame"):
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

func drop_large_meshes():
	# 实例仍持有正在显示的网格。清掉滚动加载时上一段的引用。
	for key in cache.keys():
		if index[key].bank == "45_valley" or key.begins_with("45_d"):
			cache.erase(key)
