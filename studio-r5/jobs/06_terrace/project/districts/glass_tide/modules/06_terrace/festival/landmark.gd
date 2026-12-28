extends Node3D

const P = preload("plan.gd")
const Footing = preload("footing.gd")
const UP := Vector3.UP
var _deck := Footing.new()
var _court: Node3D
var _detail: MeshInstance3D
var _cloud: MeshInstance3D
var _heat: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _paints: Array[ShaderMaterial] = []
var _focus := P.ORIGIN
var _low := false
var _night := 0.0
var _painted := false
var _art_dir: String

func _ready() -> void:
	_court = Node3D.new()
	_court.name = "云笋岫·百味蒸街"
	_court.position = P.ORIGIN
	add_child(_court)
	_deck.mount(_court)
	_art_dir = get_script().resource_path.get_base_dir()+"/"
	set_focus(_focus)

func _open_street() -> void:
	# 远海预建的实例先保留地面与坐标。进入岛区后再读入焙制网格。
	var noise_map: Texture2D = load(_art_dir+"grain.res")
	for key in ["kiln","vapor","embers"]:
		var paint := ShaderMaterial.new()
		paint.shader = load(_art_dir+key+".gdshader")
		paint.set_shader_parameter("grain",noise_map)
		_paints.append(paint)
	_mesh("hearth.res","笼屉锅庐与廊桥",0)
	_detail = _mesh("","绳结穗饰与百味摊",0)
	_cloud = _mesh("vapor.res","出笼云气",1)
	_heat = _mesh("embers.res","焰心与飞星",2)
	_lamp(P.MASTER+P.direction(0.78)*4.83+UP*1.01,6.4)
	_lamp(P.PIT+UP*1.55,6.1)
	_lamp(P.STOVE+UP*1.52,4.8)
	_lamp(Vector3(0,9.75,-48.4),7.5)
	_lamp(Vector3(-29.6,11.5,-46.4),5.1)
	_lamp(Vector3(-25,2.48,0),6.7)
	_lamp(Vector3(0,5.4,-19.15),6.1)
	set_night(_night)
	_paints[1].set_shader_parameter("thin",_low)

func _mesh(path: String, label: String, mat: int) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	if path!="":
		item.mesh = load(_art_dir+path)
	item.material_override = _paints[mat]
	if mat!=0:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_court.add_child(item)
	return item

func _lamp(p: Vector3, distance: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.omni_range = distance
	light.omni_attenuation = 1.42
	light.light_color = Color("#ff923b")
	_court.add_child(light)
	_lights.append(light)

func set_night(t: float) -> void:
	var amount := clampf(t,0.0,1.0)
	if _night == amount and _painted:
		return
	_night = amount
	for mat in _paints:
		mat.set_shader_parameter("night",amount)
	for i in _lights.size():
		_lights[i].light_energy = lerpf(0.57,3.15,amount) if i<3 else lerpf(0.07,2.05,amount)
	_painted = not _paints.is_empty()

func set_low_detail(low: bool) -> void:
	if _low == low:
		return
	_low = low
	if _cloud:
		_paints[1].set_shader_parameter("thin",_low)
	set_focus(_focus)

func set_focus(p: Vector3) -> void:
	_focus = p
	if not _court:
		return
	var r2 := p.distance_squared_to(P.ORIGIN+Vector3(0,7,-24))
	_court.visible = r2<880.0*880.0
	if not _court.visible and not _detail:
		return
	if not _detail:
		_open_street()
	var close := not _low and r2<172.0*172.0
	if close and not _detail.mesh:
		_detail.mesh = load(_art_dir+"filigree.res")
	elif r2>410.0*410.0 and _detail.mesh:
		_detail.mesh = null
	_detail.visible = close
	_cloud.visible = r2 < (155.0*155.0 if _low else 300.0*300.0)
	_heat.visible = r2 < 230.0*230.0
	for i in _lights.size():
		_lights[i].visible = (_lights[i].position+P.ORIGIN).distance_squared_to(p) < (19*19 if _low else 56*56)

func floor_height(p: Vector3) -> float:
	var q := p-P.ORIGIN
	if q.x < -52 or q.x>22 or q.z < -58 or q.z > 8:
		return -INF
	return _deck.height(q)+P.ORIGIN.y

func blocked(p: Vector3) -> bool:
	var q := p-P.ORIGIN
	if q.x < -52 or q.x>44 or q.z < -84 or q.z>21:
		return false
	return _deck.obstructed(q)

func anchors() -> Array:
	return []

func trail() -> PackedVector3Array:
	var route := P.route()
	for i in route.size():
		route[i] += P.ORIGIN
	return route

func vista() -> PackedVector3Array:
	return PackedVector3Array([P.ORIGIN+Vector3(1.6,6.45,18.2),P.ORIGIN+Vector3(-0.9,7.55,-9.0)])
