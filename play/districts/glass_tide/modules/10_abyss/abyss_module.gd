extends Node3D
class_name StarSaltAbyssModule

const L := preload("reef_layout.gd")
const Builder := preload("reef_mesh.gd")
const Coast := preload("reef_coast.gd")
const Garden := preload("salt_garden.gd")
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
var _tide := 0.0


func _ready() -> void:
	var rock := _finish(0)
	var mineral := _finish(1)
	var amber := _finish(2)
	var wood := _finish(3)
	var coast := Coast.new(_geometry)
	coast.seabed()
	_geometry.flush(self, "Rift", rock)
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
	garden.lights()
	_geometry.flush(self, "GuideLanterns", amber)
	garden.gauges()
	_geometry.flush(self, "TideMarks", mineral)
	_geometry.begin_solid(false)
	_geometry.quad(Vector3(9096, 0, 9984), Vector3(9800, 0, 9984),
		Vector3(9800, 0, 10496), Vector3(9096, 0, 10496), Color.WHITE, Vector3.UP)
	_water = _geometry.flush(self, "Channel", _finish(-1))
	for p in L.AIR:
		_beacon(p + L.R * 3.6 + Vector3.UP * 3.4, Color("60e4e9"), 12.0)
		_beacon(p - L.R * 3.6 - L.F * 1.4 + Vector3.UP * 1.98, Color("ffb453"), 7.5)
	_beacon(L.AIR2 - L.F * 22 + Vector3.UP * 5.0, Color("92eafd"), 16.0)
	set_night(_night)
	set_tide(_tide)
	set_low_detail(_low)


func _finish(kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TIDE if kind < 0 else STRATA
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
		light.visible = not _low and p.distance_squared_to(light.position) < 110.0 * 110.0
	if _chips:
		_chips.visible = not _low and p.distance_squared_to(L.AIR2) < 500.0 * 500.0


func set_night(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)
	for mat in _materials:
		mat.set_shader_parameter("night", _night)
	for light in _lights:
		light.light_energy = lerpf(0.8, 2.2, _night)


func set_low_detail(enabled: bool) -> void:
	_low = enabled
	for mat in _materials:
		mat.set_shader_parameter("cheap", enabled)
	set_focus(_focus)


func set_tide(y_m: float) -> void:
	_tide = clampf(y_m, -0.62, 0.48)
	if _water:
		_water.position.y = _tide
		_materials[0].set_shader_parameter("tide", _tide)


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
	return _geometry.sample(p, true)


func anchors() -> Array:
	return L.anchor_list()


func recovery_position(p: Vector3) -> Vector3:
	var safe := L.PORT
	for candidate in [L.AIR1, L.AIR2, L.AIR3, L.OUTLET, L.LOOKOUT, L.CROWN]:
		if candidate == L.CROWN and p.y < L.CROWN.y - 0.4:
			continue
		if p.distance_squared_to(candidate) < p.distance_squared_to(safe):
			safe = candidate
	return safe + Vector3.UP * 0.12
