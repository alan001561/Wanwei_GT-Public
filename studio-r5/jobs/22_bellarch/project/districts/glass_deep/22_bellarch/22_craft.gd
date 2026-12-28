extends RefCounted

const Loft = preload("22_loft.gd")
const PATH := "res://districts/glass_deep/22_bellarch/22_craft.b22"
var mat := ShaderMaterial.new()
var objects: Dictionary = {}
var observed: Dictionary = {}
var triangles := 0
var last_low := false
var detail: Array[Node3D] = []
var local_lamps: Array[OmniLight3D] = []
var lod: Array[GeometryInstance3D] = []

func _init() -> void:
	mat.shader = preload("22_skin.gdshader")
	mat.resource_name = "22_磨铜与水木"
	var noise := FastNoiseLite.new()
	noise.seed = 220826
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.042
	noise.fractal_octaves = 4
	var paper := noise.get_seamless_image(256,256,false,false,.13)
	noise.seed = 221221
	noise.frequency = .37
	var grain := noise.get_seamless_image(256,256,false,false,.13)
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = .085
	var stone := noise.get_seamless_image(256,256,false,false,.13)
	var finish := Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			finish.set_pixel(x,y,Color(paper.get_pixel(x,y).r,grain.get_pixel(x,y).r,stone.get_pixel(x,y).r))
	finish.generate_mipmaps()
	mat.set_shader_parameter("handprint",ImageTexture.create_from_image(finish))
	var f := FileAccess.open(PATH,FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "BE22":
		push_error("22_手艺间母件缺失或格式错误")
		return
	var count := f.get_32()
	for i in count:
		var length := f.get_32()
		var n := f.get_32()
		var key := f.get_buffer(length).get_string_from_utf8()
		assert(key.begins_with("22_") and n < 200000 and n%3 == 0)
		var part := Loft.new()
		var raw := f.get_buffer(n*36)
		for offset in range(0,raw.size(),36):
			part.points.push_back(Vector3(raw.decode_float(offset),raw.decode_float(offset+4),raw.decode_float(offset+8)))
			part.normals.push_back(Vector3(raw.decode_float(offset+12),raw.decode_float(offset+16),raw.decode_float(offset+20)))
			part.tex.push_back(Vector2(raw.decode_float(offset+24),raw.decode_float(offset+28)))
			part.dyes.push_back(Color8(raw[offset+32],raw[offset+33],raw[offset+34],raw[offset+35]))
		objects[key] = part.assemble(mat,key)
		triangles += n/3
	assert(f.get_position()==f.get_length())
	f.close()

func mount(parent: Node3D, piece: String, p: Vector3, scale := 1.0, yaw := 0.0, reach := 82.0, optional := false) -> MeshInstance3D:
	var key := "22_"+piece
	var view := MeshInstance3D.new()
	view.mesh = objects[key]
	observed[key] = int(observed.get(key,0))+1
	view.name = key+"_"+str(observed[key])
	view.position = p
	view.rotation.y = yaw
	view.scale = Vector3.ONE*scale
	parent.add_child(view)
	if optional:
		detail.append(view)
		view.visible = not last_low
	if reach > 0.0:
		view.set_meta("d22_reach",reach)
		lod.append(view)
		view.visibility_range_end = reach*(.61 if last_low else 1.0)
		view.visibility_range_end_margin = minf(6.0,reach*.1)
	return view

func lantern(parent: Node3D, p: Vector3, size := 1.0, lit := false) -> Node3D:
	var shell := mount(parent,"鱼腹灯",p,size,0.0,158.0)
	if lit:
		var light := OmniLight3D.new()
		light.name = "22_灯芯"
		light.light_color = Color("ffb268")
		light.light_energy = 1.16
		light.omni_range = 7.6*size
		light.omni_attenuation = 1.38
		light.distance_fade_enabled = true
		light.distance_fade_begin = 22.0
		light.distance_fade_length = 13.0
		light.position = p-Vector3.UP*.63*size
		parent.add_child(light)
		local_lamps.append(light)
		light.visible = not last_low
	return shell

func low(enabled: bool) -> void:
	last_low = enabled
	mat.set_shader_parameter("spare",enabled)
	for child in detail:
		if is_instance_valid(child):
			child.visible = not enabled
	for light in local_lamps:
		if is_instance_valid(light):
			light.visible = not enabled
	for view in lod:
		if is_instance_valid(view):
			view.visibility_range_end = float(view.get_meta("d22_reach"))*(.61 if enabled else 1.0)
