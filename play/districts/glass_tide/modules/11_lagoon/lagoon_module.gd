extends Node3D
class_name Lagoon11Module

## 岛内米制坐标。高程块记录海床，架空结构单独供行人与物理查询。
const Art := preload("reeds.gd")
const PATHS := preload("data/routes.json")
const LAYOUT := preload("data/layout.json")
const ANCHORS := preload("data/anchors.json")
const TIDES := preload("data/tide_states.json")
const FOCUS := Vector3(-512,0,9984)
const AREA := Rect2(-768,9728,512,512)
const U := Vector3.UP
const Z := Vector3.BACK
var _focus := FOCUS
var _night := 0.0
var _low_detail := false
var _tide_level := 0.0
var _walks: Array[Dictionary] = []
var _obstacles: Array[Rect2] = []
var _tide := Node3D.new()
var _detail := Node3D.new()
var _afloat_detail: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _paper := StandardMaterial3D.new()
var _stain := StandardMaterial3D.new()
var _cabin := StandardMaterial3D.new()
var _water := ShaderMaterial.new()
var _wood := ShaderMaterial.new()
var _lace := ShaderMaterial.new()
var _shared_ocean := false
var _ripples := StandardMaterial3D.new()
var _solid := StaticBody3D.new()

func _ready() -> void:
	_tide.name = "潮面"
	_detail.name = "近景"
	_solid.name = "桥面与障碍"
	add_child(_tide)
	add_child(_detail)
	add_child(_solid)
	var art := Art.new()
	_village(art)
	_landscape(art)
	_finish(art)
	use_shared_ocean(_shared_ocean)
	set_night(_night)
	set_tide(_tide_level)
	_quality()

func set_focus(p: Vector3) -> void:
	_focus = p
	_quality()

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	_quality()

func _quality() -> void:
	_detail.visible = not _low_detail and _focus.distance_squared_to(FOCUS) < 410.0*410.0
	if _afloat_detail:
		_afloat_detail.visible = _detail.visible
	for light in _lights:
		light.visible = not _low_detail and light.position.distance_squared_to(_focus) < 140.0*140.0
	if _water.shader:
		_water.set_shader_parameter("moving",not _low_detail)
	if _wood.shader:
		_wood.set_shader_parameter("fine",_detail.visible)
	if _lace.shader:
		_lace.set_shader_parameter("moving",_detail.visible)
		if _detail.visible:
			_lace.set_shader_parameter("focus_local",_focus)

func set_night(amount: float) -> void:
	_night = clampf(amount,0,1)
	_stain.albedo_color = Color.WHITE.lerp(Color("a5bcd2"),_night)
	_cabin.albedo_color = _stain.albedo_color
	_paper.emission_energy_multiplier = lerpf(0.35,2.05,_night)
	_ripples.albedo_color = Color(1,1,1,lerpf(0.22,0.97,_night))
	for lamp in _lights:
		lamp.light_energy = lerpf(0.28,2.4,_night)
	if _water.shader:
		_water.set_shader_parameter("night",_night)
	if _wood.shader:
		_wood.set_shader_parameter("night",_night)
	if _lace.shader:
		_lace.set_shader_parameter("night",_night)

func set_tide(level: float) -> void:
	_tide_level = clampf(level,TIDES.data.water_level_m.ebb,TIDES.data.water_level_m.flood)
	_tide.position.y = _tide_level
	if _wood.shader:
		_wood.set_shader_parameter("tide_height",_tide_level)
	if _lace.shader:
		_lace.set_shader_parameter("tide_height",_tide_level)

func tide_level() -> float:
	return _tide_level

func water_surface_height() -> float:
	return _tide_level

func use_shared_ocean(shared: bool) -> void:
	_shared_ocean = shared
	var water := _tide.get_node_or_null("浅海潟湖") as Node3D
	if water:
		water.visible = not shared

func anchors() -> Array:
	var result: Array = ANCHORS.data.anchors.duplicate(true)
	for record in result:
		record.position = _point(record.position)
		if record.kind == "water_meeting":
			record.position.y = _tide_level
	return result

func _point(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func blocked(p: Vector3) -> bool:
	for rect in _obstacles:
		if rect.has_point(Vector2(p.x,p.z)):
			return true
	return false

func _terrain_height(x: float, z: float) -> float:
	var village := exp(-((x+520)**2/26000+(z-10025)**2/22000))*7.0
	var roots := exp(-((x+245)**2/18000+(z-10110)**2/30000))*4.6
	var sand := exp(-((x+405)**2/9000+(z-9970)**2/3000))*3.2
	return -12.0+village+roots+sand

# 仅供木脚、树根收底。与 _landscape 的 8 m a–c 对角一致，不重写 GT 高程或航深。
func _bed_face(p: Vector3) -> float:
	var x := floorf(p.x/8.0)*8.0
	var z := floorf(p.z/8.0)*8.0
	var s := (p.x-x)/8.0
	var t := (p.z-z)/8.0
	var a := _terrain_height(x,z)
	var c := _terrain_height(x+8.0,z+8.0)
	if t <= s:
		return a*(1.0-s)+_terrain_height(x+8.0,z)*(s-t)+c*t
	return a*(1.0-t)+_terrain_height(x,z+8.0)*(t-s)+c*s

func floor_height(p: Vector3) -> float:
	var xz := Vector2(p.x,p.z)
	if not AREA.has_point(xz):
		return -INF
	var height := _terrain_height(p.x,p.z)
	for w in _walks:
		var d: Vector2 = xz-w.origin
		var distance: float = d.dot(w.direction)
		if distance >= -0.003 and distance <= w.length+0.003 and absf(d.cross(w.direction)) <= w.half+0.003:
			height = maxf(height,w.y+w.grade*distance)
	return height

func boat_depth(p: Vector3, draft_m: float = 0.8) -> float:
	if not AREA.has_point(Vector2(p.x,p.z)):
		return -INF
	return _tide_level-_terrain_height(p.x,p.z)-draft_m

func route_diagnostic(route_id: String, actor_radius_m: float = 0.45, shoulder_clearance_m: float = 0.35, draft_m: float = 0.8) -> Dictionary:
	for route in PATHS.data.routes:
		if route.id != route_id:
			continue
		if actor_radius_m <= 0 or shoulder_clearance_m < 0 or draft_m < 0:
			return {"route_id":route_id,"ok":false,"reason":"invalid_dimensions"}
		var width: float = route.width_m
		var required := actor_radius_m*4.0+shoulder_clearance_m
		var depth := INF
		var freeboard := INF
		for probe in route.boat_probe_points:
			depth = minf(depth,boat_depth(Vector3(probe[0],0,probe[1]),draft_m))
		for point in route.points:
			freeboard = minf(freeboard,point[1]-_tide_level)
		var deep: bool = depth >= TIDES.data.minimum_safe_depth_m
		return {"route_id":route_id,"ok":deep and width >= required and freeboard > 0,
			"width_m":width,"two_person_required_m":required,"two_person_ok":width >= required,
			"min_boat_depth_m":depth,"boat_draft_m":draft_m,"boat_depth_ok":deep,
			"tide_level_m":_tide_level,"min_freeboard_m":freeboard,"low_detail":_low_detail}
	return {"route_id":route_id,"ok":false,"reason":"unknown_route"}

func _collider(p: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.transform = Transform3D(axes,p)
	_solid.add_child(node)

func _walk(a: Vector3, b: Vector3, width: float) -> void:
	var line := b-a
	var axis := line.normalized()
	var side := U.cross(axis).normalized()
	var up := axis.cross(side)
	var flat := Vector2(line.x,line.z)
	_walks.append({"origin":Vector2(a.x,a.z),"direction":flat.normalized(),"length":flat.length(),
		"half":width*0.5,"grade":line.y/flat.length(),"y":a.y})
	_collider((a+b)*0.5-up*0.135,Vector3(width,0.27,line.length()),Basis(side,up,axis))

func _gap(p: Vector3) -> float:
	for d in LAYOUT.data.decks_xz_width_length:
		if absf(p.x-d[0]) <= d[2]*0.5 and absf(p.z-d[1]) <= d[3]*0.5:
			return 0.58*maxf(d[2],d[3])
	return 2.85

func _village(art: Art) -> void:
	art.bed_face = _bed_face
	for deck in LAYOUT.data.decks_xz_width_length:
		var center := Vector3(deck[0],1.7,deck[1])
		var end: Vector3 = Z*deck[3]*0.5
		_walk(center-end,center+end,deck[2])
		art.planks(center-end-U*0.018,center+end-U*0.018,deck[2],true)
		for i in [-0.45,0.0,0.45]:
			for j in [-0.45,0.45]:
				art.pile(center+Vector3(deck[2]*i,0,deck[3]*j),-0.1,0.29)
	var joints := {}
	for route in PATHS.data.routes+PATHS.data.spurs:
		for j in range(1,route.points.size()):
			var a := _point(route.points[j-1])
			var b := _point(route.points[j])
			_walk(a,b,route.width_m)
			art.span(a,b,route.width_m,_gap(a),_gap(b),route.id.contains("root"),route.id.ends_with("return"))
			for pivot in [a,b]:
				if _gap(pivot) > 2.86 or joints.has(pivot):
					continue
				joints[pivot] = true
				# 根林两侧留足 0.625 m 偏移加 0.45 m 肩宽，板与碰撞采用同一尺寸。
				var reach := 0.82
				if route.id.contains("root") and pivot==b and j+1<route.points.size():
					var approach := (b-a).slide(U).normalized()
					var exit := (_point(route.points[j+1])-b).slide(U).normalized()
					# 仅补前后两段外侧的空扇区；直坡平榫不遮住最后一段斜板。
					if not approach.is_equal_approx(exit):
						var outer_z := maxf(absf(approach.x),absf(exit.x))
						if approach.z*exit.z <= 0:
							outer_z = 1.0
						reach = maxf(reach,outer_z*route.width_m*0.5)
				_walk(pivot-Z*reach,pivot+Z*reach,route.width_m)
				art.planks(pivot-Z*reach-U*0.012,pivot+Z*reach-U*0.012,route.width_m,false,3)
	for item in LAYOUT.data.obstacles_xz_width_length_height.values():
		var size := Vector2(item[2],item[3])
		_obstacles.append(Rect2(Vector2(item[0],item[1])-size*0.5,size))
		_collider(Vector3(item[0],1.7+item[4]*0.5,item[1]),Vector3(item[2],item[4],item[3]))
	art.settlement()
	for post in art.columns:
		_obstacles.append(Rect2(post.x-0.22,post.z-0.22,0.44,0.44))
		_collider(post+U*1.8,Vector3(0.44,3.6,0.44))
	for rect in art.footprints:
		_obstacles.append(rect)
		_collider(Vector3(rect.get_center().x,2.2,rect.get_center().y),Vector3(rect.size.x,4.5,rect.size.y))
	for post in art.rail_posts:
		_collider(post+U*0.5,Vector3(0.27,1,0.27))

func _landscape(art: Art) -> void:
	var bed := Art.Batch.new()
	for z in range(9728,10240,8):
		for x in range(-768,-256,8):
			var a := Vector3(x,_terrain_height(x,z),z)
			var b := Vector3(x+8,_terrain_height(x+8,z),z)
			var c := Vector3(x+8,_terrain_height(x+8,z+8),z+8)
			var d := Vector3(x,_terrain_height(x,z+8),z+8)
			bed.face(a,b,c,d,Art.INK.lerp(Art.REED,(a.y+12)*0.1),Art.INK.lerp(Art.REED,(d.y+12)*0.1))
	bed.commit(self,"浅滩与海床",_stain)
	art.tarn(Vector3(-624,0.98,10001),Vector3(22,1,16),_walks)
	art.tarn(Vector3(-669,1.08,10054),Vector3(17,1,14),_walks)
	# 村心塘仅收束水缘以外的东西岸坡，给两侧筏底留出水缝。
	art.tarn(Vector3(-514,0.94,10022),Vector3(15,1,11),_walks,0.16)
	for p in [Vector3(-321,0,10077),Vector3(-332,0,10054),Vector3(-316,0,10090),
			Vector3(-287,0,10097),Vector3(-287,0,10108),Vector3(-311,0,10109),
			Vector3(-333,0,10109),Vector3(-350,0,10121),Vector3(-371,0,10093),
			Vector3(-294,0,10145),Vector3(-277,0,10134),Vector3(-274,0,10143)]:
		art.mangrove(p,art.rng.randf_range(5.2,9.1))
	art.mangrove(Vector3(-487,1.7,10100),8.8,true)

func _surface(mat: StandardMaterial3D, rough: float) -> void:
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = rough

func _finish(art: Art) -> void:
	_surface(_stain,0.78)
	_surface(_cabin,0.69)
	_surface(_paper,0.38)
	# 只在镜头贴近浮屋与灯罩时逐像素退隐，栈道与可行走地面始终实绘。
	for mat in [_cabin,_paper]:
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		mat.distance_fade_min_distance = 0.42
		mat.distance_fade_max_distance = 1.32
	_paper.emission_enabled = true
	_paper.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_paper.emission = Color.WHITE
	_surface(_ripples,0.21)
	_ripples.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripples.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripples.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ripples.render_priority = 3
	_wood.shader = preload("soaked_wood.gdshader")
	art.timber.commit(self,"栈道与瓦作",_wood)
	art.glow.commit(self,"灯笼与灶火",_paper)
	art.floating.commit(_tide,"浮屋船舫与浮环",_cabin)
	art.afloat_glow.commit(_tide,"舷窗与水标",_paper)
	art.gleam.commit(_tide,"碎金灯影",_ripples).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.fine.commit(_detail,"木纹与绳结",_stain)
	_afloat_detail = art.afloat_fine.commit(_tide,"瓦垄与灯骨",_cabin)
	art.veins.commit(_detail,"叶脉与细根",_stain)
	art.garden.commit(self,"泉岸莲荷与根林",_stain)
	var spring := StandardMaterial3D.new()
	_surface(spring,0.25)
	spring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spring.albedo_color = Color(1,1,1,0.84)
	art.pond_water.commit(self,"淡水泉眼",spring)
	_lace.shader = preload("water_lace.gdshader")
	_lace.render_priority = 2
	var contacts := art.lace.commit(_detail,"叶沿与舷边水迹",_lace)
	contacts.extra_cull_margin = 0.55
	contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.shader = preload("lagoon_water.gdshader")
	_water.render_priority = -8
	var surface := Art.Batch.new()
	surface.face(Vector3(-768,0,9728),Vector3(-256,0,9728),Vector3(-256,0,10240),Vector3(-768,0,10240),Color.WHITE,Color.WHITE)
	surface.commit(_tide,"浅海潟湖",_water).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in [Vector3(-514,3.65,10072),Vector3(-481,4.72,10098),Vector3(-479,4.35,10032),
			Vector3(-467,4.7,9995),Vector3(-423,3.7,9954)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color("ffbc78")
		lamp.omni_range = 8.5
		lamp.shadow_enabled = false
		_lights.append(lamp)
		add_child(lamp)
