extends Node3D
class_name WhaleGateModule

const CONTRACT := "GT-1.1"
const MODULE_ID := "09_arch"
const ARCH_CENTER := Vector3(10240, 0, 512)
const FOCUS := ARCH_CENTER
const ARCH_CLEAR_WIDTH := 36.0
const ARCH_CLEAR_HEIGHT := 24.0
const CHANNEL_DEPTH := 8.0
const VIEW := Vector3(-26, 11, -141)
const TARGET := Vector3(-6, 21, -16)

var focus_point := FOCUS
var night_amount := 0.0
var low_detail := false
var cliff := preload("headland.gd").new()
var harbor := preload("harbor.gd").new()
var water := preload("falls.gd").new()
var _anchors: Array[Dictionary] = []
var _lod := -1


func _ready() -> void:
	add_to_group("wanwei_gt_module")
	set_meta("contract", CONTRACT)
	set_meta("module_id", MODULE_ID)
	set_meta("island_origin", Vector3.ZERO)
	var site := Node3D.new()
	site.name = "WhaleGate"
	site.position = ARCH_CENTER
	add_child(site)
	_build_shelf(site)
	cliff.build(site)
	harbor.build(site)
	water.build(site, cliff.sections)
	cliff.dress(site, water)
	_register_anchors()
	set_night(night_amount)
	set_low_detail(low_detail)


## 拱门下层是海床，步行接口只报告桥面。中央航槽保持至少八米水深。
static func seabed(x: float, z: float) -> float:
	var shelf := exp(-pow((absf(x)-43.0)/34.0, 2) - pow((z+12.0)/62.0, 2))
	var cut := smoothstep(18.0, 30.0, absf(x))
	var folds := sin(.13*x+.08*z) + .5*cos(.19*z-.04*x)
	var rim := 1.0-smoothstep(170.0, 248.0, maxf(absf(x),absf(z)))
	return -12.0 + rim*(.45*folds + shelf*(2.6+cut*(6.8+.73*folds)))


func _build_shelf(site: Node3D) -> void:
	var shelf := preload("carving.gd").new()
	for z in range(-256, 256, 4):
		for x in range(-256, 256, 4):
			var a := Vector3(x, seabed(x,z), z)
			var b := Vector3(x+4, seabed(x+4,z), z)
			var c := Vector3(x+4, seabed(x+4,z+4), z+4)
			var d := Vector3(x, seabed(x,z+4), z+4)
			var tint := Color("103341").lerp(Color("58a59a"), smoothstep(-11.5,-.4,a.y))
			shelf.quad(a,b,c,d,tint)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .84
	shelf.bake(site,"潮蚀岩床",mat)


func set_focus(p: Vector3) -> void:
	focus_point = p
	set_meta("focus_point", p)
	_refresh()


func set_night(amount: float) -> void:
	night_amount = clampf(amount, 0.0, 1.0)
	if cliff.rock_material:
		cliff.rock_material.set_shader_parameter("night", night_amount)
	for light in harbor.lights:
		light.light_energy = lerpf(0.36, 3.2, night_amount)
	if harbor.lamp_material:
		harbor.lamp_material.set_shader_parameter("glow", lerpf(0.64, 2.7, night_amount))
	for material in water.materials:
		material.set_shader_parameter("night", night_amount)


func set_low_detail(enabled: bool) -> void:
	low_detail = enabled
	_refresh()


func _refresh() -> void:
	if not water.spray:
		return
	# 焦点可能是船、相机或人物。分界留回差，传送可一次跨两档。
	var distance := focus_point.distance_to(ARCH_CENTER)
	var level := 0
	if distance >= (226.0 if _lod == 2 else 248.0):
		level = 2
	elif low_detail or distance >= (133.0 if _lod == 0 else 117.0):
		level = 1
	if level == _lod:
		return
	_lod = level
	water.detail(level)
	cliff.grass_mesh.visible = level == 0
	harbor.detail(level)
	for light in harbor.lights:
		light.visible = level == 0


func floor_height(p: Vector3) -> float:
	var q := p - ARCH_CENTER
	if absf(q.x) > 70 or absf(q.z) > 85:
		return -INF
	var floor_y := harbor.floor_at(q)
	if q.y >= 42.65 and cliff.contains(Vector3(q.x, 43.099, q.z)):
		floor_y = maxf(floor_y, 43.1)
	return floor_y


func blocked(p: Vector3) -> bool:
	var q := p - ARCH_CENTER
	if absf(q.x) > 70 or absf(q.z) > 85:
		return false
	if cliff.contains(q):
		return true
	if not harbor.hull or absf(q.x) <= 18 and q.y < 25:
		return false
	for shape in harbor.hull.get_children():
		var delta: Vector3 = (shape.transform.affine_inverse() * q).abs()
		var half: Vector3 = shape.shape.size * 0.5
		if delta.x < half.x and delta.z < half.z and delta.y < half.y - 0.001:
			return true
	return false


func anchors() -> Array:
	return _anchors.duplicate(true)


func _mark(key: String, kind: String, pos: Vector3, extra := {}) -> void:
	var point := pos + ARCH_CENTER
	var tile := Vector2i(floori((point.x + 16384) / 256), floori((point.z + 16384) / 256))
	var data := {"id": MODULE_ID + "_" + key, "kind": kind, "position": point,
		"tile_id": "x%03d_z%03d" % [tile.x, tile.y]}
	data.merge(extra)
	_anchors.append(data)


func _register_anchors() -> void:
	_mark("nav_gate_center", "water_gate", Vector3(0, 0, -17))
	_mark("torch_port", "torch", Vector3(-24, 1.5, -59.6))
	_mark("cook_fish_soup", "cook_station", Vector3(-53, 1.5, -54))
	_mark("cargo_winch", "cargo_winch", Vector3(-30, 1.5, -51))
	_mark("navigation_beacon", "navigation_beacon", Vector3(-25.42, 3.9, -81.55))
	_mark("waterfall_view", "viewpoint", VIEW, {"look_at": ARCH_CENTER + TARGET})
	_mark("east_spray", "viewpoint", Vector3(15, 5, -58), {"look_at": ARCH_CENTER + Vector3(34, 14, -27)})
	_mark("pier_view", "viewpoint", Vector3(-34.5, 3.8, -76), {"look_at": ARCH_CENTER + Vector3(-43, 4, -53)})
	_mark("upper_gallery", "viewpoint", Vector3(0, 43.5, 0))
	_mark("return_corridor", "rescue_point", Vector3(-18, 43.5, 0))
	_mark("pier_rescue", "rescue_point", Vector3(-42, 1.5, -58))
	for i in harbor.PIERS.size():
		_mark("berth_%02d" % (i + 1), "berth", Vector3(harbor.PIERS[i], 0, -71),
			{"width_m": 10.0, "length_m": 19.0})
	for i in 3:
		_mark("three_layer_door_%02d" % (i + 1), "door", Vector3(-24 if i != 1 else -52, 12 + i * 10.5, -40 + i * 6))
	_mark("bell_tower", "bell_tower", Vector3(50, 43.5, 0))
	_mark("white_lookout", "viewpoint", Vector3(50, 43.5, -4))
	_mark("route_low_risk", "route", Vector3(-52, 22.5, -34))
	_mark("route_high_risk", "route", Vector3(-20.6, 12.5, -25.8))
	_mark("climb", "climb", Vector3(-20.6, 12.5, -24.7), {"end": ARCH_CENTER + Vector3(-20.6, 43.5, -24)})
	var gates := {"EN": Vector3(10496, 0, -4096), "CE": Vector3(4096, 0, 896), "ES": Vector3(10496, 0, 4096)}
	for key in gates:
		_mark("gate_" + key, "water_gate", gates[key] - ARCH_CENTER,
			{"gate_id": "gt_gate_" + key, "width_m": 128, "bidirectional": true})
