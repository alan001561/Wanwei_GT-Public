extends Node3D

## 动线：一道水脉穿过牧铃桥，暖汤码头上坡入窖，向北沿崖廊可选登冰槽。
## 视线：峡口双脊夹景，过桥让出雪盆与悬瀑的轮廓，琥珀灯向屋门收拢。
## 材质与光：湿岩暗带托干雪，晶脉透青，暖木刻纹。昼夜只响应总装。
## 反馈：同一桥位按脚底高度分层，低配保留路灯和通航净空，飞沫顺流减弱。

const Basin = preload("basin.gd")
const Carving = preload("carving.gd")
const Village = preload("village.gd")
const Fjord = preload("fjord.gd")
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

func _ready() -> void:
	solids.name = "WalkableSurfaces"
	add_child(solids)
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
	decks.append({"polygon":corners,"z":a.z,"y":a.y})
	collision_mesh.quad(a,b,c,d,Color.WHITE)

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
		if p.z < d.z or p.z > d.z+4:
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
		if p.y > y-(0.29 if d.has("polygon") else THICKNESS) and p.y < y-0.025:
			return true
	return false

func set_focus(p: Vector3) -> void:
	focus = p
	var close_by := p.distance_squared_to(Vector3(31,20,-9860)) < 420.0*420.0
	if spray:
		spray.visible = close_by
		set_process(close_by)
	if detail:
		detail.visible = not reduced and close_by
	for light in lamps:
		light.visible = p.distance_squared_to(light.position) < (65.0*65.0 if reduced else 160.0*160.0)

func set_night(amount: float) -> void:
	night = clampf(amount,0,1)
	if embers:
		embers.emission_energy_multiplier = 0.95 + 2.4*night
	for light in lamps:
		light.light_energy = 0.55 + 2.1*night

func set_low_detail(enabled: bool) -> void:
	reduced = enabled
	if spray:
		spray.multimesh.visible_instance_count = 30 if enabled else spray.multimesh.instance_count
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
