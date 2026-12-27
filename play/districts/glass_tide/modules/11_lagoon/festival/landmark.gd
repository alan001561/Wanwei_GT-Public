extends Node3D

## The festival shares the island's frame, ocean, sunlight and player.
const Crossing := preload("crossing.gd")
const Garden := preload("willows.gd")
const Water := preload("nectar.gdshader")
const Snow := preload("snow.gdshader")
const Mist := preload("vapour.gdshader")
const Hearth := preload("hearth.gdshader")

var _way := Crossing.new()
var _focus := Crossing.TEA
var _night := 0.0
var _low := false
var _near: Node3D
var _paper := ShaderMaterial.new()
var _lacquer := ShaderMaterial.new()
var _bank := ShaderMaterial.new()
var _pond := ShaderMaterial.new()
var _rill := ShaderMaterial.new()
var _silver := ShaderMaterial.new()
var _steam := ShaderMaterial.new()

func floor_height(p: Vector3) -> float:
	if p.x < -508.0 or p.x > -464.0 or p.z < 9946.0 or p.z > 9990.41:
		return -INF
	return _way.height(p)

func blocked(p: Vector3) -> bool:
	return _way.obstructed(p)

func trail() -> PackedVector3Array:
	return _way.trail()

func vista() -> PackedVector3Array:
	return _way.vista()

func anchors() -> Array:
	return []

func set_focus(p: Vector3) -> void:
	_focus = p
	_refresh()

func set_low_detail(low: bool) -> void:
	_low = low
	_refresh()

func _refresh() -> void:
	if not _near:
		return
	var fine := not _low and _focus.distance_squared_to(Crossing.TEA) < 142.0*142.0
	if _near.visible != fine:
		_near.visible = fine
		_pond.set_shader_parameter("close_detail",fine)
		_rill.set_shader_parameter("close_detail",fine)
		_lacquer.set_shader_parameter("fine",fine)
		_bank.set_shader_parameter("fine",fine)

func set_night(t: float) -> void:
	_night = clampf(t,0.0,1.0)
	if not _near:
		return
	for surface in [_pond,_rill,_silver,_steam,_paper,_lacquer,_bank]:
		surface.set_shader_parameter("night",_night)

func _finish(m: StandardMaterial3D, rough: float) -> StandardMaterial3D:
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = rough
	return m

func _ready() -> void:
	_near = Node3D.new()
	_near.name = "近景"
	add_child(_near)
	var art := Garden.new()
	art.crossing(_way)
	art.tea_service()
	art.basin()
	art.grove()
	_way.outcrops = art.outcrops
	_pond.shader = Water
	_rill.shader = Water
	_rill.set_shader_parameter("falling",true)
	_silver.shader = Snow
	_steam.shader = Mist
	_steam.render_priority = 3
	_paper.shader = Hearth
	_paper.set_shader_parameter("is_paper",true)
	_lacquer.shader = Hearth
	_bank.shader = Hearth
	_bank.set_shader_parameter("is_stone",true)
	_lacquer.set_shader_parameter("fine",true)
	_bank.set_shader_parameter("fine",true)
	var willow := _finish(StandardMaterial3D.new(),0.84)
	willow.albedo_color = Color("d1ddcc")
	art.timber.mount(self,"月桥水亭",_lacquer)
	art.rocks.mount(self,"青苔叠岸",_bank)
	art.enamel.mount(self,"枣蜜与琉璃瓦",_finish(StandardMaterial3D.new(),0.30))
	art.lanterns.mount(self,"莲灯引路",_paper,false)
	art.soup.mount(self,"银汤湾",_pond,false)
	art.streams.mount(self,"蜜涧双瀑",_rill,false)
	art.petals.mount(self,"银耳薄瓣",_silver,false)
	art.leaves.mount(self,"竹影柳丝",willow)
	art.foam.mount(self,"泉眼白沫",_finish(StandardMaterial3D.new(),0.41),false)
	art.detail.mount(_near,"木纹灯骨",_lacquer,false)
	art.lace.mount(_near,"柳梢",willow,false)
	art.ruffles.mount(_near,"银耳重褶",_silver,false)
	art.vapour.mount(_near,"氤氲",_steam,false).extra_cull_margin = 1.0
	_collision()
	set_night(_night)
	_refresh()

func _collision() -> void:
	var body := StaticBody3D.new()
	body.name = "桥面与栏边"
	add_child(body)
	var tris := PackedVector3Array()
	for q in _way.panels:
		tris.append_array(PackedVector3Array([q[0],q[1],q[2],q[0],q[2],q[3]]))
	for center: Vector3 in [Crossing.HUB,Crossing.TEA]:
		var radius := (Crossing.TEA_HALF if center == Crossing.TEA else Crossing.HUB_HALF)/cos(PI/8)
		for i in 8:
			var s := Crossing.radial(i*PI/4-PI/8)*radius
			var t := Crossing.radial(i*PI/4+PI/8)*radius
			tris.append_array(PackedVector3Array([center,center+s,center+t]))
	for r in _way.edge:
		var a := Vector3(r.x,0,r.y)
		var b := Vector3(r.z,0,r.w)
		a.y = _way.height(a)
		b.y = _way.height(b)
		var h := Vector3.UP*1.02
		tris.append_array(PackedVector3Array([a,b,b+h,a,b+h,a+h]))
	var face := ConcavePolygonShape3D.new()
	face.backface_collision = true
	face.set_faces(tris)
	var hull := CollisionShape3D.new()
	hull.shape = face
	body.add_child(hull)
	for column in _way.piers:
		_cylinder(body,column,0.36,4.77)
	_cylinder(body,Crossing.TEA+Vector3.BACK*4.36,1.07,1.65)

func _cylinder(parent: StaticBody3D, base: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var item := CollisionShape3D.new()
	item.shape = shape
	item.position = base+Vector3.UP*height*0.5
	parent.add_child(item)
