extends Node3D

## 动线：一道水脉穿过牧铃桥，暖汤码头上坡入窖，向北沿崖廊可选登冰槽。
## 视线：峡口双脊夹景，过桥让出雪盆与悬瀑的轮廓，琥珀灯向屋门收拢。
## 材质与光：湿岩暗带托干雪，晶脉透青，暖木刻纹。昼夜只响应总装。
## 反馈：同一桥位按脚底高度分层，低配保留路灯和通航净空，飞沫顺流减弱。

const Basin = preload("basin.gd")
const Carving = preload("carving.gd")
const Village = preload("village.gd")
const Fjord = preload("fjord.gd")
const SnowShader = preload("snowpack.gdshader")
const WaterShader = preload("melt.gdshader")
const STEP_UP := 0.48
const THICKNESS := 0.42

var decks: Array[Dictionary] = []
var barriers: Array[AABB] = []
var lamps: Array[OmniLight3D] = []
var solids := StaticBody3D.new()
var collision_mesh := Carving.new()
var night := 0.0
var reduced := false
var focus := Basin.VIEW
var embers: StandardMaterial3D
var spray: MultiMeshInstance3D
var detail: MeshInstance3D
var flow_time := 0.0
var snow_mat := ShaderMaterial.new()
var water_mat := ShaderMaterial.new()
var crystal_mat := ShaderMaterial.new()
var surfaces: Array[ShaderMaterial] = [snow_mat,water_mat,crystal_mat]

func _ready() -> void:
	solids.name = "WalkableSurfaces"
	add_child(solids)
	snow_mat.shader = SnowShader
	water_mat.shader = WaterShader
	crystal_mat.shader = WaterShader
	crystal_mat.set_shader_parameter("glacier",true)
	Fjord.new().build(self)
	Village.new().build(self)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(collision_mesh.points)
	attach_shape(shape)
	collision_mesh = null
	set_night(night)
	set_low_detail(reduced)

func attach_shape(shape: Shape3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	solids.add_child(collider)

func register_deck(a: Vector3, b: Vector3, half: float) -> void:
	var delta := Vector2(b.x-a.x,b.z-a.z)
	decks.append({"a":a, "b":b, "axis":delta.normalized(), "length":delta.length(), "half":half})
	collision_mesh.plate(a,b,half,THICKNESS,Color.WHITE)

func register_ice(a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	var corners := PackedVector2Array([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z),Vector2(d.x,d.z)])
	decks.append({"polygon":corners,"z":a.z,"end_z":a.z+4,"y":a.y,"depth":0.29})
	collision_mesh.quad(a,b,c,d,Color.WHITE)

func register_landing(vertices: PackedVector3Array) -> void:
	# 扇形平台与外侧包边共用一圈顶点。扇内不叠小碰撞墙，避免脚尖卡住。
	var corners := PackedVector2Array()
	var low := INF
	var high := -INF
	var down := Vector3.DOWN*THICKNESS
	for v in vertices:
		corners.append(Vector2(v.x,v.z))
		low = minf(low,v.z)
		high = maxf(high,v.z)
	for i in range(2,vertices.size()):
		var a := vertices[i-1]
		var b := vertices[i]
		collision_mesh.tri(vertices[0],a,b,Color.WHITE)
		collision_mesh.tri(vertices[0]+down,b+down,a+down,Color.WHITE)
		collision_mesh.quad(a,a+down,b+down,b,Color.WHITE)
	decks.append({"polygon":corners,"z":low,"end_z":high,"y":vertices[0].y,"depth":THICKNESS})

func wall(center: Vector3, size: Vector3) -> void:
	barriers.append(AABB(center-size*0.5,size))
	var shape := BoxShape3D.new()
	shape.size = size
	var piece := CollisionShape3D.new()
	piece.position = center
	piece.shape = shape
	solids.add_child(piece)

func _height_on(d: Dictionary, p: Vector3) -> float:
	if d.has("polygon"):
		if p.z < d.z or p.z > d.end_z:
			return -INF
		return d.y if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),d.polygon) else -INF
	var a: Vector3 = d.a
	var r := Vector2(p.x-a.x,p.z-a.z)
	var t := r.dot(d.axis)
	if t < -0.001 or t > d.length+0.001 or absf(r.cross(d.axis)) > d.half:
		return -INF
	return lerpf(a.y,d.b.y,t/d.length)

func floor_height(p: Vector3) -> float:
	if not Basin.inside(p):
		return -INF
	var result := Basin.ground(p.x,p.z)
	for d in decks:
		var y := _height_on(d,p)
		if y <= p.y + STEP_UP:
			result = maxf(result,y)
	return result

func blocked(p: Vector3) -> bool:
	if not Basin.inside(p):
		return false
	if p.y < Basin.ground(p.x,p.z)-STEP_UP:
		return true
	for box in barriers:
		if box.has_point(p):
			return true
	for d in decks:
		var y := _height_on(d,p)
		if p.y > y-(d.depth if d.has("polygon") else THICKNESS) and p.y < y-0.025:
			return true
	return false

func set_focus(p: Vector3) -> void:
	focus = p
	var distance := p.distance_to(Vector3(31,20,-9860))
	var close_by := distance < 420.0
	if spray:
		spray.visible = close_by
		var amount := 1.0-smoothstep(225,420,distance)
		spray.multimesh.visible_instance_count = ceili((30 if reduced else 144)*amount)
		set_process(close_by)
	if detail:
		var fade := 1.0-smoothstep(255,360,distance)
		detail.visible = not reduced and fade>0
		var line_mat: StandardMaterial3D = detail.get_active_material(0)
		line_mat.albedo_color.a = 0.85*fade
	_update_lamps()

func _update_lamps() -> void:
	var falloff := 65.0 if reduced else 160.0
	for light in lamps:
		var f := 1.0-smoothstep(0.72*falloff,falloff,focus.distance_to(light.position))
		light.visible = f>0.0
		light.light_energy = (0.55+2.1*night)*f

func set_night(amount: float) -> void:
	night = clampf(amount,0,1)
	if embers:
		embers.emission_energy_multiplier = 0.95 + 2.4*night
	for mat in surfaces:
		if mat.shader:
			mat.set_shader_parameter("night",night)
	_update_lamps()

func set_low_detail(enabled: bool) -> void:
	reduced = enabled
	for mat in surfaces:
		if mat.shader:
			mat.set_shader_parameter("reduced",reduced)
	set_focus(focus)

func _process(delta: float) -> void:
	flow_time = fmod(flow_time+delta,120.0)
	Fjord.animate(spray.multimesh,flow_time)

func anchors() -> Array:
	var entries := [
		["warm_soup_dock","safe_port",Basin.DOCK[0]], ["bell_bridge","bridge",Basin.CROSSING[2]],
		["cheese_cellar","interior",Basin.ROOMS[0]], ["backwind_corridor","safe_route",Basin.GALLERY[3]],
		["icefall_foot","high_route",Basin.ASCENT[0]], ["ice_trough","high_route",Basin.ASCENT[3]],
		["snow_eye_platform","high_route",Basin.ASCENT[6]], ["cable_return_slope","high_route",Basin.ASCENT[8]],
		["warm_respawn","respawn",Basin.GALLERY[2]], ["room_shelter","safe_room",Basin.ROOMS[1]],
		["spring","hot_spring",Basin.SPRING], ["channel","waterway",Vector3(6,0,-9706)],
		["overlook","viewpoint",Basin.VIEW]]
	var result := []
	for e in entries:
		var record := {"id":"07_glacier_"+e[0],"kind":e[1],"position":e[2]}
		if e[1] in ["safe_port","respawn","safe_room","interior","hot_spring","safe_route"]:
			record.merge({"safe":true,"cold":0.0,"allow_spawn":false,"warmth":1.0})
		if e[1] == "high_route":
			record.merge({"cold":0.8,"recovery":Basin.GALLERY[2]})
		if e[1] == "viewpoint":
			record["target"] = Basin.LOOK
		result.append(record)
	for gate in [["NN",-4096,-8704],["NE",4096,-9600],["CN",1152,-4096]]:
		result.append({"id":"07_glacier_gate_"+gate[0].to_lower(),"kind":"water_gate",
			"interface_id":"gt_gate_"+gate[0],"position":Vector3(gate[1],0,gate[2]),"width_m":128.0,"water_level_m":0.0})
	return result
