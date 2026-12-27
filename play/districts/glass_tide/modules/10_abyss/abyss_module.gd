extends Node3D
class_name StarSaltAbyssModule

const L := preload("reef_layout.gd")
const Builder := preload("reef_mesh.gd")
const Coast := preload("reef_coast.gd")
const Garden := preload("salt_garden.gd")
const Landing := preload("tidal_landing.gd")
const STRATA := preload("strata.gdshader")
const TIDE := preload("tide.gdshader")
const CAVE_ROUTE := L.DRY
const CURVE := [Vector2(-18, -0.46), Vector2(0, -0.62), Vector2(32, -0.12),
	Vector2(64, 0), Vector2(96, 0.48), Vector2(128, 0.18), Vector2(160, -0.05)]

var _geometry := Builder.new()
var _materials: Array[ShaderMaterial] = []
var _water: MeshInstance3D
var _chips: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _focus := L.AIR2
var _night := 0.0
var _low := false
var _simple := false
var _tide := 0.0


func _ready() -> void:
	var rock := _finish(0)
	var mineral := _finish(1)
	var amber := _finish(2)
	var wood := _finish(3)
	var coast := Coast.new(_geometry)
	coast.seabed()
	# 水下单面床底没有接影的更低地面；细潮尺也不参与级联阴影。
	var bed := _geometry.flush(self, "Rift", rock)
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coast.roads()
	_geometry.flush(self, "ReefDecks", rock)
	coast.cliffs()
	_geometry.flush(self, "TideVault", rock)
	var garden := Garden.new(_geometry)
	garden.gardens(false)
	_geometry.flush(self, "CrownSalt", mineral)
	garden.gardens(true)
	_chips = _geometry.flush(self, "SaltChips", mineral)
	garden.timber()
	_geometry.flush(self, "Hearth", wood)
	var landings := Landing.new(_geometry)
	landings.build()
	_geometry.flush(self, "SaltLandings", rock)
	garden.lights()
	landings.guides()
	_geometry.flush(self, "GuideLanterns", amber)
	garden.gauges()
	var gauges := _geometry.flush(self, "TideMarks", _finish(4))
	gauges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geometry.begin_solid(false)
	_geometry.quad(Vector3(9096, 0, 9984), Vector3(9800, 0, 9984),
		Vector3(9800, 0, 10496), Vector3(9096, 0, 10496), Color.WHITE, Vector3.UP)
	_water = _geometry.flush(self, "Channel", _finish(-1))
	# 冷色天光和水下反照由材质承担。只让最近的返程琥珀灯参与逐像素照明。
	for p in L.AIR:
		_beacon(p - L.R * 3.6 - L.F * 1.4 + Vector3.UP * 1.98, Color("ffb453"), 7.5)
	set_night(_night)
	set_tide(_tide)
	set_low_detail(_low)


func _finish(kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TIDE if kind < 0 else STRATA
	material.set_shader_parameter("cheap", _simple)
	if kind >= 0:
		material.set_shader_parameter("finish", kind)
	_materials.append(material)
	return material


func _beacon(p: Vector3, tint: Color, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.omni_range = radius
	light.shadow_enabled = false
	_lights.append(light)
	add_child(light)


func set_focus(p: Vector3) -> void:
	_focus = p
	for light in _lights:
		var d2 := p.distance_squared_to(light.position)
		light.visible = not _low and d2 < 76.0 * 76.0
		if light.visible:
			light.light_energy = lerpf(0.8, 2.2, _night) * (1.0 - smoothstep(48.0 * 48.0, 76.0 * 76.0, d2))
	var simple := _low or p.distance_squared_to(L.AIR2) > 500.0 * 500.0
	if _simple != simple:
		_simple = simple
		for mat in _materials:
			mat.set_shader_parameter("cheap", _simple)
	if _chips:
		_chips.visible = not _simple


func set_night(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)
	for mat in _materials:
		mat.set_shader_parameter("night", _night)
	set_focus(_focus)


func set_low_detail(enabled: bool) -> void:
	_low = enabled
	set_focus(_focus)


func set_tide(y_m: float) -> void:
	_tide = clampf(y_m, -0.62, 0.48)
	if _water:
		_water.position.y = _tide
		for mat in _materials:
			mat.set_shader_parameter("tide", _tide)


func set_tide_minute(minute: float) -> void:
	for i in range(1, CURVE.size()):
		var a: Vector2 = CURVE[i - 1]
		var b: Vector2 = CURVE[i]
		if minute <= b.x:
			set_tide(lerpf(a.y, b.y, smoothstep(a.x, b.x, minute)))
			return
	set_tide(CURVE[-1].y)


func floor_height(p: Vector3) -> float:
	return _geometry.sample(p, false)


func blocked(p: Vector3) -> bool:
	if not _geometry.sample(p, true):
		return false
	# 顶灯尖边的同高交点可因单精度舍入交换先后，向下投出孤立的假阻挡。
	# 仅复核正命中；四邻中有一处仍在实体里就保留阻挡。地面采样不参与。
	const DX := Vector3(0.002, 0.0, 0.0)
	const DZ := Vector3(0.0, 0.0, 0.002)
	return _geometry.sample(p + DX, true) or _geometry.sample(p - DX, true) \
		or _geometry.sample(p + DZ, true) or _geometry.sample(p - DZ, true)


func anchors() -> Array:
	return L.anchor_list()


func recovery_position(p: Vector3) -> Vector3:
	var safe := L.PORT
	# 潮口、折返壁和通往渔舍的岔路本身就是满潮安全踏面。
	# 不把站在出口的人送回相邻气台，也不能从桥下误选桥面。
	for candidate in [L.AIR1, L.AIR2, L.AIR3, L.OUTLET, L.LOOKOUT, L.CROWN,
			L.MOUTH, L.BEND, L.SIDE_A]:
		if candidate == L.CROWN and p.y < L.CROWN.y - 0.4:
			continue
		if p.distance_squared_to(candidate) < p.distance_squared_to(safe):
			safe = candidate
	return safe + Vector3.UP * 0.12
