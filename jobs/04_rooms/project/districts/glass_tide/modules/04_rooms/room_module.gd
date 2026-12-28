extends Node3D
class_name GlassTideRooms04

## GT-1.1。全部坐标相对岛内原点，03 持有外墙、门框和楼板。
const OWNER := "04_rooms"
const CONTRACT := "GT-1.1"
const ROOM_DATA_PATH := "res://districts/glass_tide/modules/04_rooms/rooms.json"
const Furnish := preload("furnish.gd")
const HINGE := Vector3(-1.2,0,0)
const WIDTH := 2.4
const HEIGHT := 3.2
const OPEN := PI/2
const REACH := 3.0
const DURATION := 0.68

var room_specs: Array[Dictionary] = []
var room_nodes: Dictionary = {}
var door_nodes: Dictionary = {}
var runtime_state: Dictionary = {}
var _rooms: Dictionary = {}
var _anchors: Array = []
var _motion: Dictionary = {}
var _focus := Vector3.INF
var _night := 0.0
var _low := false
var _time := 0.0

func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(ROOM_DATA_PATH))
	if not data is Dictionary or data.get("contract") != CONTRACT or data.get("owner") != OWNER:
		push_error("04_rooms 房屋清单读取失败")
		return
	var art := Furnish.new()
	for spec: Dictionary in data.rooms:
		room_specs.append(spec)
		_build(spec,art)
	_refresh()

func _build(s: Dictionary, art: Furnish) -> void:
	var node := Node3D.new()
	node.name = s.id+"_"+s.name
	node.position = Vector3(s.threshold[0],s.floor_y,s.threshold[1])
	add_child(node)
	var prefix: String = OWNER+"/"+s.id+"/"
	var key := prefix+"door"
	var half := float(s.size[0])/2
	var depth := float(s.size[1])
	var side := 1.0 if s.window_side == "right" else -1.0
	var sill := clampf(float(s.height)*0.45,1.15,2)
	var window := Vector3(side*half,sill+float(s.window_height)/2,float(s.window_center_z)-depth/2)
	var room := {"spec":s,"origin":node.position,"node":node,"key":key,"half":half,"depth":depth,
		"obstacles":[],"lights":[],"window":window,"fire":null,"trim":null,"lamp":null}
	_rooms[key] = room
	room_nodes[s.id] = node
	node.set_meta("interior_id",OWNER+"/"+s.id)
	node.set_meta("door_id",key)
	var door := AnimatableBody3D.new()
	door.name = "Door_"+s.id
	door.sync_to_physics = false
	door.position = HINGE
	door.set_meta("door_id",key)
	node.add_child(door)
	door_nodes[key] = door
	_shape(door,Vector3(WIDTH/2,HEIGHT/2,0),Vector3(WIDTH-0.025,HEIGHT-0.04,0.14))
	runtime_state[key] = {"open":false,"angle":0.0,"lamp_state":"on","fire_state":"hot" if "cook" in s.facilities else "cold"}
	art.begin(door)
	art.door(s.id=="H02",WIDTH,HEIGHT)
	art.finish("铜扣透花门")
	art.begin(node)
	art.frame(s,sill,0.12)
	var hooks: Dictionary = art.arrange(room)
	art.finish("室内木作")
	var fittings := StaticBody3D.new()
	fittings.name = "Furniture"
	node.add_child(fittings)
	for bounds: AABB in room.obstacles:
		_shape(fittings,bounds.get_center(),bounds.size)
	for item: Dictionary in room.lights:
		var light := OmniLight3D.new()
		light.position = item.p
		light.light_color = Color("#ff994e") if item.fire else Color(s.accent_color).lerp(Color("#ffad57"),0.6)
		light.omni_range = 3.8 if item.fire else 6.4
		node.add_child(light)
		item.light = light
	hooks.merge({"door":Vector3.ZERO,"safe_enter":Vector3(0,0,-2.85),"safe_exit":Vector3(0,0,1.6),
		"camera_limit":Vector3(0,2.15,-3),"room_center":Vector3(0,0,-depth/2),"focus":Vector3(0,1.6,-depth/2),
		"save_hook":Vector3(0,0,-3),"window":window})
	for kind: String in hooks:
		_anchors.append({"id":prefix+kind,"kind":kind,"position":node.position+hooks[kind],
			"interior_id":OWNER+"/"+s.id,"door_id":key})

func _shape(body: PhysicsBody3D, center: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.position = center
	collision.shape = shape
	body.add_child(collision)

func anchors() -> Array:
	return _anchors.duplicate(true)

func interior_manifest() -> Array:
	var result := []
	for r: Dictionary in _rooms.values():
		var s: Dictionary = r.spec
		var prefix: String = OWNER+"/"+s.id
		result.append({"interior_id":prefix,"door_id":r.key,"threshold":r.origin,"window_side":s.window_side,
			"safe_enter":prefix+"/safe_enter","safe_exit":prefix+"/safe_exit","camera_limit":prefix+"/camera_limit",
			"camera_bounds":AABB(r.origin+Vector3(-r.half+0.65,0.2,-r.depth+0.65),Vector3(2*r.half-1.3,s.height-0.78,r.depth-0.65)),
			"route":s.route,"facilities":s.facilities.duplicate()})
	return result

func floor_height(p: Vector3) -> float:
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		if q.z > 0 or q.z < -room.depth or absf(q.x)>room.half:
			continue
		return room.origin.y
	return -INF

func blocked(p: Vector3) -> bool:
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		if q.y < -0.35 or q.y > room.spec.height or q.z > 0.35 or q.z < -room.depth-0.2 or absf(q.x)>room.half+0.2:
			continue
		if q.z <= 0.17:
			if absf(q.x)>=room.half-0.18 or q.z<=-room.depth+0.18:
				return true
			if q.z>=-0.18 and (absf(q.x)>=WIDTH/2-0.18 or q.y>=HEIGHT):
				return true
		if q.y<HEIGHT and _touches(q,runtime_state[room.key].angle,0.25):
			return true
		for box: AABB in room.obstacles:
			if box.grow(0.21).has_point(q):
				return true
	return false

func _touches(q: Vector3, angle: float, margin: float) -> bool:
	var v := (q-HINGE).rotated(Vector3.UP,-angle)
	return absf(v.z)<=margin and v.x>=-margin and v.x<=WIDTH+margin

func nearest_door(p: Vector3) -> String:
	if not p.is_finite():
		return ""
	var nearest := ""
	var best := REACH*REACH
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		var dist := q.x*q.x+q.z*q.z
		if q.y>=-0.75 and q.y<=2.35 and dist<=best and absf(q.x)<=1.7:
			best = dist
			nearest = room.key
	return nearest

func interact_nearest(p: Vector3) -> bool:
	var nearest := nearest_door(p)
	if nearest.is_empty() or _motion.has(nearest):
		return false
	return toggle_door(nearest)

func toggle_door(key: String) -> bool:
	return door_nodes.has(key) and set_door_open(key,not runtime_state[key].open)

func set_door_open(key: String, opened: bool, duration := DURATION) -> bool:
	if not door_nodes.has(key):
		return false
	var state: Dictionary = runtime_state[key]
	var end := OPEN if opened else 0.0
	state.open = opened
	if duration<=0.0 or is_equal_approx(state.angle,end):
		_motion.erase(key)
		_rotate(key,end)
	else:
		_motion[key] = {"from":state.angle,"to":end,"elapsed":0.0,"duration":duration*absf(end-state.angle)/OPEN}
	return true

func _rotate(key: String, angle: float) -> void:
	runtime_state[key].angle = angle
	door_nodes[key].rotation.y = angle

# 物理角色由空间查询发现，纯坐标控制器则用 set_focus 上报脚底位置。
func _occupied(key: String, a: float, b: float) -> bool:
	var room: Dictionary = _rooms[key]
	var mid := (a+b)*0.5
	var padding := WIDTH*sin(absf(b-a)*0.5)
	if _focus.is_finite():
		var q: Vector3 = _focus-room.origin
		if q.y>-1.75 and q.y<HEIGHT and _touches(q,mid,0.42+padding):
			return true
	var query := PhysicsShapeQueryParameters3D.new()
	var sweep := BoxShape3D.new()
	sweep.size = Vector3(WIDTH+0.04,HEIGHT-0.06,0.24+padding*2)
	query.shape = sweep
	var basis := Basis(Vector3.UP,mid)
	query.transform = global_transform*Transform3D(basis,room.origin+HINGE+basis*Vector3(WIDTH/2,HEIGHT/2,0))
	query.exclude = [door_nodes[key].get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(query,32):
		if hit.collider is CharacterBody3D or hit.collider is RigidBody3D or hit.collider is AnimatableBody3D:
			return true
	return false

func _physics_process(delta: float) -> void:
	for key: String in _motion.keys():
		var move: Dictionary = _motion[key]
		var elapsed := minf(move.duration,move.elapsed+minf(delta,0.05))
		var angle := lerpf(move.from,move.to,smoothstep(0.0,move.duration,elapsed))
		if _occupied(key,runtime_state[key].angle,angle):
			if move.to==0.0:
				set_door_open(key,true)
			continue
		move.elapsed = elapsed
		_rotate(key,angle)
		if elapsed >= move.duration:
			_motion.erase(key)

func set_focus(p: Vector3) -> void:
	_focus = p
	_refresh()

func set_low_detail(enabled: bool) -> void:
	_low = enabled
	_refresh()

func set_night(amount: float) -> void:
	_night = clampf(amount,0.0,1.0)
	_refresh()

func _refresh() -> void:
	for r: Dictionary in _rooms.values():
		var distance := _focus.distance_to(r.origin) if _focus.is_finite() else 0.0
		r.node.visible = distance < (48.0 if _low else 86.0)
		var state: Dictionary = runtime_state[r.key]
		var burn: bool = state.fire_state!="cold" and state.fire_state!="off"
		if r.fire != null:
			r.fire.visible = burn
		r.lamp.visible = state.lamp_state!="off"
		if r.trim != null:
			r.trim.visible = not _low and distance<28.0
		for item: Dictionary in r.lights:
			var light: OmniLight3D = item.light
			light.visible = distance<28.0 and (burn if item.fire else r.lamp.visible)
			light.shadow_enabled = not _low and item.main and distance<16.0 and r.spec.id in ["H01","H02"]
			light.light_energy = (1.3 if item.fire else 1.7)*lerpf(0.68,1.3,_night)

func _process(delta: float) -> void:
	_time += delta
	if _low:
		return
	for r: Dictionary in _rooms.values():
		if r.fire == null or not r.node.visible or not r.fire.visible:
			continue
		var flicker := sin(_time*6.2)*0.07+sin(_time*10.6)*0.05
		for item: Dictionary in r.lights:
			if item.fire:
				item.light.light_energy = (1.3+flicker)*lerpf(0.68,1.3,_night)

func ambience_at(p: Vector3) -> Dictionary:
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		if absf(q.x)>room.half or q.z>0.65 or q.z < -room.depth or q.y < -0.5 or q.y>room.spec.height:
			continue
		var wet := smoothstep(-0.65,1.4,-q.z)
		var stone: bool = room.spec.id in ["H02","H07","H12"]
		return {"weight":wet,"exposure":lerpf(1,1.16,wet),"reverb":wet*(0.42 if stone else 0.26),
			"step":("stone" if stone else "wood") if q.z<0 else "street"}
	return {"weight":0.0,"exposure":1.0,"reverb":0.0,"step":"street"}

func serialize_state() -> Dictionary:
	return runtime_state.duplicate(true)

func restore_state(snapshot: Dictionary) -> void:
	for key in snapshot:
		if not runtime_state.has(key) or not snapshot[key] is Dictionary:
			continue
		var src: Dictionary = snapshot[key]
		var opened := bool(src.get("open",false))
		var target := OPEN if opened else 0.0
		_rotate(key,clampf(float(src.get("angle",target)),0,OPEN))
		set_door_open(key,opened)
		for field in ["lamp_state","fire_state"]:
			if src.has(field):
				runtime_state[key][field] = src[field]
	_refresh()
