extends RefCounted

const BASE := "res://districts/glass_deep/43_hearthwheel/art43/"
const MATERIAL := preload("res://districts/glass_deep/43_hearthwheel/43_surface.gdshader")
const WATER := preload("res://districts/glass_deep/43_hearthwheel/43_water.gdshader")
const AIR := preload("res://districts/glass_deep/43_hearthwheel/43_air.gdshader")
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
var surface := ShaderMaterial.new()
var slate := ShaderMaterial.new()
var water := ShaderMaterial.new()
var air := ShaderMaterial.new()
var models: Dictionary
var names: Array
var cache := {}
var history := {}
var low := false
var font := SystemFont.new()
var file: FileAccess

func texture(id: String) -> Texture2D:
	var path := BASE+"43_"+id+".png"
	if ResourceLoader.exists(path):
		var imported := ResourceLoader.load(path)
		if imported is Texture2D:
			return imported
	var img := Image.new()
	var result := img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	assert(result==OK)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _init() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans SC"])
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE+"43_models.json"))
	assert(index.schema=="43_mill_1" and index.units=="m")
	models = index.models
	names = index.materials
	file = FileAccess.open(BASE+"43_models.bin",FileAccess.READ)
	assert(file != null)
	surface.shader = MATERIAL
	surface.resource_name = "43_水磨木石"
	surface.set_shader_parameter("tones",texture("tones"))
	surface.set_shader_parameter("grip",texture("grip"))
	slate = surface.duplicate()
	slate.resource_name = "deep_slate_01"
	water.shader = WATER
	water.resource_name = "43_山涧"
	air.shader = AIR
	air.resource_name = "43_斜光与雾"

static func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func update_env(dusk: float,wet: float,seconds: float,flow: float) -> void:
	for mat in [surface,slate,water,air]:
		mat.set_shader_parameter("dusk",dusk)
		mat.set_shader_parameter("wet",wet)
		mat.set_shader_parameter("clock43",seconds)
	water.set_shader_parameter("flow",flow)
	air.set_shader_parameter("flow",flow)

func set_basis_origin(o: Vector3) -> void:
	for material in [surface,slate,air]:
		material.set_shader_parameter("origin43",o)

func mesh(key: String,coarse: bool) -> ArrayMesh:
	var lod := "L" if coarse else "H"
	var pair := key+lod
	if cache.has(pair):
		return cache[pair]
	var d: Dictionary = models[key][lod]
	file.seek(int(d.offset))
	var count := int(d.n)
	var floats := file.get_buffer(count*40).to_float32_array()
	var triangles := file.get_buffer(int(d.t)*12).to_int32_array()
	var b := Batch.new()
	b.vertices.resize(count)
	b.normals.resize(count)
	b.texels.resize(count)
	b.tags.resize(count)
	for i in count:
		var k := i*10
		b.vertices[i] = Vector3(floats[k],floats[k+1],floats[k+2])
		b.normals[i] = Vector3(floats[k+3],floats[k+4],floats[k+5])
		b.texels[i] = Vector2(floats[k+6],floats[k+7])
		b.tags[i] = Vector2(floats[k+8],floats[k+9])
	for j in range(0,triangles.size(),3):
		var x := triangles[j+1]
		triangles[j+1] = triangles[j+2]
		triangles[j+2] = x
	b.indices = triangles
	var m := b.finish(surface,pair)
	var res: ArrayMesh = m.mesh
	m.free()
	cache[pair] = res
	return res

func make(key: String,p: Vector3,yaw:=0.0,coarse:=false) -> MeshInstance3D:
	var id := "43_"+key
	assert(models.has(id),id)
	var item := MeshInstance3D.new()
	item.name = id
	item.set_meta("source43",id)
	item.mesh = mesh(id,coarse or low)
	item.position = p
	item.rotation.y = yaw
	history[id] = true
	return item

func hook(key: String, name: String) -> Vector3:
	for h in models["43_"+key].hooks:
		if h.name == name:
			return vec(h.p)
	push_error("无挂点 "+key+" "+name)
	return Vector3.ZERO

func label(text: String,p: Vector3,yaw:=0.0,pixel:=.008) -> Label3D:
	var node := Label3D.new()
	node.name = "43_题签"
	node.position = p
	node.rotation.y = yaw
	node.font = font
	node.text = text
	node.font_size = 46
	node.pixel_size = pixel
	node.outline_size = 7
	node.outline_modulate = Color("412116")
	node.modulate = Color("ffe2a5")
	node.double_sided = false
	node.visibility_range_end = 38.0
	node.visibility_range_end_margin = 4.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func detach() -> void:
	file.close()
	cache.clear()
