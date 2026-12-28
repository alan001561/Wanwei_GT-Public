extends Node3D

const Walk := preload("walk.gd")
const Forge := preload("pantry.gd")
const CENTER := Walk.CENTER
var _path := Walk.new()
var _local := Node3D.new()
var _night := 0.0
var _cheap := false
var _focus := CENTER
var _tier := -1
var _near := []
var _medium := []
var _lamps: StandardMaterial3D
var _red: StandardMaterial3D
var _stream: StandardMaterial3D
var _steam: MeshInstance3D
var _surge: MeshInstance3D
var _foam: MeshInstance3D
var _phase := 0.0

func trail() -> PackedVector3Array:
	var result := PackedVector3Array()
	for point in Walk.PATH: result.append(CENTER+point)
	return result

func vista() -> PackedVector3Array:
	return PackedVector3Array([CENTER+Vector3(-3,53,70),CENTER+Vector3(0,31.8,-1)])

func anchors() -> Array:
	var path := trail()
	return [{"id":"08_kiln_festival_gate","kind":"trail_start","position":path[0]},
		{"id":"08_kiln_festival_seal","kind":"lookout","position":path[-1]}]

func floor_height(p: Vector3) -> float:
	return _path.height(Walk.flat(p-CENTER))

func blocked(p: Vector3) -> bool:
	var q := Walk.flat(p-CENTER)
	if q.length_squared()>138*138: return false
	if _path.fenced(q): return true
	if _path.height(q)!=-INF: return false
	if q.length_squared()<=24.9*24.9: return true
	for angle in Forge.SPILLS:
		if q.distance_squared_to(Vector2.from_angle(angle)*29)<30: return true
	for row in Forge.PEAKS:
		if q.distance_to(Walk.flat(row[0]))<row[1]*1.13: return true
	return false

func set_focus(p: Vector3) -> void:
	if p.is_finite(): _focus=p
	_update_detail()

func set_low_detail(low: bool) -> void:
	_cheap=low
	_update_detail()

func set_night(t: float) -> void:
	_night=clampf(t,0,1)
	if _lamps:
		_lamps.albedo_color=Color("#eca764").lerp(Color("#fff5db"),_night)
		for mat in [_red,_stream]:
			mat.emission_energy_multiplier=0.015+0.13*_night
		_steam.get_active_material(0).albedo_color=Color.WHITE.lerp(Color("#99c6cd"),_night)

func _process(delta: float) -> void:
	_phase+=delta
	_stream.uv1_offset=Vector3(-fposmod(_phase*0.73,1),0,0)
	_surge.scale.y=0.98+0.33*sin(_phase*3.8)
	_surge.rotation.y=0.022*sin(_phase*1.3)
	_steam.position=Vector3(sin(_phase*0.85)*0.57,0.26*sin(_phase*0.7),0)
	if _tier==2:
		_foam.scale.y=1.03+0.45*sin(_phase*3.19+1.6)
		_foam.rotation.y=0.032*sin(_phase*0.93)

func _update_detail() -> void:
	if not _lamps: return
	var distance := _focus.distance_to(CENTER+Vector3.UP*30)
	var level := 0 if _cheap or distance>360 else (1 if distance>155 else 2)
	if _tier==level: return
	_tier=level
	for node in _near: node.visible=level==2
	for node in _medium: node.visible=level>0
	set_process(level>0)

func _paint(roughness: float,metalness:=0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=roughness
	mat.metallic=metalness
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

func _ready() -> void:
	_local.name="PepperBasin"
	_local.position=CENTER
	add_child(_local)
	var art := Forge.new()
	art.vessel()
	art.broth()
	art.simmer()
	art.vapour()
	art.garden()
	art.boardwalk(_path)
	art.baskets(_path)
	art.metal.surface(_local,"ChasedBronze",_paint(0.35,0.34))
	art.matte.surface(_local,"TerracesAndCedar",_paint(0.88))
	var deck:=ShaderMaterial.new()
	deck.shader=preload("cedar.gdshader")
	var wood:="res://districts/glass_tide/modules/03_streets/surfaces/dark_wooden_planks/"
	if ResourceLoader.exists(wood+"Diffuse.jpg"):
		deck.set_shader_parameter("bark",load(wood+"Diffuse.jpg"))
		deck.set_shader_parameter("cuts",load(wood+"nor_gl.jpg"))
		deck.set_shader_parameter("varnish",load(wood+"Rough.jpg"))
		deck.set_shader_parameter("textured",true)
	art.timber.surface(_local,"CedarPlanks",deck)
	art.food.surface(_local,"GlazedPeppersAndCaps",_paint(0.3))
	_near.append(art.trim.surface(_local,"Inlays",_paint(0.44,0.21)))
	_medium.append(art.fittings.surface(_local,"KnockersAndBands",_paint(0.38,0.24)))
	_lamps=_paint(1)
	_lamps.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	art.glow.surface(_local,"AmberBeacons",_lamps).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_red=_paint(0.33)
	_stream=_paint(0.3)
	for mat in [_red,_stream]:
		mat.emission_enabled=true
		mat.emission=Color("#df4e16")
	var oil := GradientTexture1D.new()
	oil.width=128
	oil.gradient=Gradient.new()
	oil.gradient.offsets=PackedFloat32Array([0,0.28,0.43,0.48,0.76,0.82,1])
	oil.gradient.colors=PackedColorArray([Color("#ffab76"),Color("#ffe3b6"),Color.WHITE,
		Color("#f5aa6b"),Color("#ffdca8"),Color.WHITE,Color("#ffab76")])
	_stream.albedo_texture=oil
	_stream.texture_repeat=true
	art.soup.surface(_local,"PepperOil",_red)
	art.falls.surface(_local,"Cascades",_stream)
	_surge=art.boil.surface(_local,"RollingBoil",_red)
	_foam=art.froth.surface(_local,"BurstingBubbles",_red)
	var fog := _paint(1)
	fog.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fog.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_steam=art.mist.surface(_local,"Steam",fog)
	for node in [_steam,_foam,_surge]:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foam.position.y=Forge.LEVEL
	_surge.position.y=Forge.LEVEL
	_medium.append_array([_steam,_surge])
	_near.append(_foam)
	var body := StaticBody3D.new()
	body.name="WalkingSurface"
	_local.add_child(body)
	var collider := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_path.faces)
	collider.shape=shape
	body.add_child(collider)
	var walls := CollisionShape3D.new()
	var fence := ConcavePolygonShape3D.new()
	fence.backface_collision=true
	fence.set_faces(_path.barriers)
	walls.shape=fence
	body.add_child(walls)
	set_night(_night)
	_update_detail()
