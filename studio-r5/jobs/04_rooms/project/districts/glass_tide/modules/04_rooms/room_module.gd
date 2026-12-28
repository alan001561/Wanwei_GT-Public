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
const RADIUS := 0.32
const BODY_HEIGHT := 1.74
const DOOR_PARTS := [
	AABB(Vector3(0,0.02,-0.085),Vector3(WIDTH,HEIGHT-0.04,0.17)),
	AABB(Vector3(1.957,1.09,-0.137),Vector3(0.246,0.344,0.274)),
]
# 仅门内衬，门洞与外沿仍属 03。左侧后退给门环留出 23 mm。
const REVEALS := [
	AABB(Vector3(-1.67,0,-0.34),Vector3(0.31,3.2,0.316)),
	AABB(Vector3(1.2,0,-0.34),Vector3(0.47,3.2,0.316)),
	AABB(Vector3(-1.67,3.2,-0.34),Vector3(3.34,0.24,0.316)),
]
# H06 后场星盘台，坐标均为门内局部米；前两级 72 cm 深，末级供转身。
const STAR_STEPS := [
	AABB(Vector3(-1.24,0,-8.28),Vector3(2.48,0.15,0.72)),
	AABB(Vector3(-1.24,0,-9.0),Vector3(2.48,0.30,0.72)),
	AABB(Vector3(-1.24,0,-10.5),Vector3(2.48,0.45,1.50)),
]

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
var _lit_fires: Array[OmniLight3D] = []
var _visual_focus := Vector3.INF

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
		"obstacles":[],"steps":STAR_STEPS if s.id=="H06" else [],"lights":[],"window":window,
		"fire":null,"trim":null,"simple":null,"lamp":null,"glazing":[],"steam":[]}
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
	for part: AABB in DOOR_PARTS:
		_shape(door,part.get_center(),part.size)
	var jamb := StaticBody3D.new()
	jamb.name = "InnerJamb"
	node.add_child(jamb)
	for reveal: AABB in REVEALS:
		_shape(jamb,reveal.get_center(),reveal.size)
	runtime_state[key] = {"open":false,"angle":0.0,"lamp_state":"on","fire_state":"hot" if "cook" in s.facilities else "cold"}
	room.rings = art.hang(door,s.id=="H02",WIDTH,HEIGHT)
	art.begin(node)
	art.frame(s,sill,0.12)
	art.reveal(REVEALS,s.id=="H02")
	var hooks: Dictionary = art.arrange(room)
	art.finish("室内木作")
	if not room.steps.is_empty():
		var steps := StaticBody3D.new()
		steps.name = "StarSteps"
		node.add_child(steps)
		for step: AABB in room.steps:
			_shape(steps,step.get_center(),step.size)
		hooks.star_deck = Vector3(0,0.45,-9.75)
	var fittings := StaticBody3D.new()
	fittings.name = "Furniture"
	node.add_child(fittings)
	for bounds: AABB in room.obstacles:
		_shape(fittings,bounds.get_center(),bounds.size)
	room.sight = _camera_limits(room)
	for item: Dictionary in room.lights:
		var light := OmniLight3D.new()
		light.position = item.p
		light.light_color = Color("#ff994e") if item.fire else Color(s.accent_color).lerp(Color("#ffad57"),0.6)
		light.omni_range = 3.8 if item.fire else 6.4
		if item.fire:
			node.add_child(light)
		else:
			room.lamp.add_child(light)
		item.light = light
	if s.id=="H01":
		room.steam = room.trim.find_children("*竹屉热气*","MeshInstance3D",true,false)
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

# 只向镜头提供室内约束，不创建外壳或相机。门洞留空，允许开门后跨槛回望。
func _camera_limits(r: Dictionary) -> Array:
	var boxes: Array = r.obstacles.duplicate()
	boxes.append_array(r.steps)
	boxes.append_array(REVEALS)
	var h: float = r.spec.height
	var w: float = r.half
	var d: float = r.depth
	for x in [-w,w-0.12]:
		boxes.append(AABB(Vector3(x,0,-d),Vector3(0.12,h,d)))
	for x in [-w,WIDTH/2]:
		boxes.append(AABB(Vector3(x,0,-0.18),Vector3(w-WIDTH/2,h,0.18)))
	boxes.append(AABB(Vector3(-w,0,-d),Vector3(2*w,h,0.12)))
	boxes.append(AABB(Vector3(-WIDTH/2,HEIGHT,-0.34),Vector3(WIDTH,h-HEIGHT,0.34)))
	for y in [-0.1,h-0.385]:
		boxes.append(AABB(Vector3(-w,y,-d),Vector3(2*w,0.10,d)))
	return boxes

func camera_safe_position(eye: Vector3, desired: Vector3, radius := 0.16) -> Vector3:
	if not eye.is_finite() or not desired.is_finite() or eye.is_equal_approx(desired):
		return eye
	radius = clampf(radius,0.06,0.30)
	var distance := eye.distance_to(desired)
	for r: Dictionary in _rooms.values():
		var q: Vector3 = eye-r.origin
		if absf(q.x)>r.half+0.6 or q.z>REACH or q.z< -r.depth or q.y<0 or q.y>r.spec.height:
			continue
		var stop: Vector3 = desired-r.origin
		for box: AABB in r.sight:
			var hit = box.grow(radius).intersects_segment(q,stop)
			if hit!=null:
				distance = minf(distance,maxf(0.0,q.distance_to(hit)-0.02))
		var angle: float = runtime_state[r.key].angle
		var a := (q-HINGE).rotated(Vector3.UP,-angle)
		var b := (stop-HINGE).rotated(Vector3.UP,-angle)
		for part: AABB in DOOR_PARTS:
			var hit = part.grow(radius).intersects_segment(a,b)
			if hit!=null:
				distance = minf(distance,maxf(0.0,a.distance_to(hit)-0.02))
		break
	return eye+eye.direction_to(desired)*distance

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
	if not p.is_finite():
		return -INF
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		if q.z > 0 or q.z < -room.depth or absf(q.x)>room.half:
			continue
		for step: AABB in room.steps:
			if q.x>=step.position.x and q.x<step.end.x and q.z>=step.position.z and q.z<step.end.z:
				return room.origin.y+step.end.y
		return room.origin.y
	return -INF

# 可选：按新 XZ 和上一步脚底 Y 获取胶囊落点。floor_height 仍是脚底中心垂线。
# 踏步鼻口与胶囊底球相切时逐渐抬脚；不能从星台高侧一步跳上。
func walk_height(p: Vector3) -> float:
	var floor_y := floor_height(p)
	if not is_finite(floor_y):
		return -INF
	var room: Dictionary = _rooms["04_rooms/H06/door"]
	var q: Vector3 = p-room.origin
	if absf(q.x)>1.24+RADIUS or q.z> -7.56+RADIUS or q.z< -10.5-RADIUS:
		return floor_y
	for step: AABB in room.steps:
		var dx := q.x-clampf(q.x,step.position.x,step.end.x)
		var dz := q.z-clampf(q.z,step.position.z,step.end.z)
		var rise := RADIUS*RADIUS-dx*dx-dz*dz
		if rise>0.0:
			var base: float = room.origin.y+step.end.y
			if base-p.y>0.151 and base-RADIUS+sqrt(rise)>p.y:
				return -INF
			floor_y = maxf(floor_y,base-RADIUS+sqrt(rise))
	return floor_y

func blocked(p: Vector3) -> bool:
	if not p.is_finite():
		return false
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		if q.y < -0.35 or q.y > room.spec.height or q.z > 0.5 or q.z < -room.depth-RADIUS or absf(q.x)>room.half+RADIUS:
			continue
		# 外壳只保留坐标控制器需要的内边界，不叠加实体墙。
		if q.z <= 0.0 and (absf(q.x)>=room.half-RADIUS or q.z<=-room.depth+RADIUS):
			return true
		if q.z > -0.7:
			if _overlap(Vector3(absf(q.x),q.y,q.z),AABB(Vector3(WIDTH/2,0,-0.18),Vector3(room.half,room.spec.height,0.18))):
				return true
			for reveal: AABB in REVEALS:
				if _overlap(q,reveal):
					return true
		if _touches(q,runtime_state[room.key].angle):
			return true
		for box: AABB in room.obstacles:
			if _overlap(q,box):
				return true
		for step: AABB in room.steps:
			if _overlap(q,step):
				return true
	return false

static func _overlap(q: Vector3, box: AABB, extra := 0.0) -> bool:
	# 脚底点到圆头胶囊中轴，再求中轴与长方体最近点。桌角不使用矩形扩边。
	var end := box.end
	var dx := q.x-clampf(q.x,box.position.x,end.x)
	var dz := q.z-clampf(q.z,box.position.z,end.z)
	var dy := maxf(0.0,maxf(box.position.y-(q.y+BODY_HEIGHT-RADIUS),q.y+RADIUS-end.y))
	return dx*dx+dy*dy+dz*dz < (RADIUS+extra)*(RADIUS+extra)-0.000001

func _touches(q: Vector3, angle: float, extra := 0.0) -> bool:
	var v := (q-HINGE).rotated(Vector3.UP,-angle)
	for part: AABB in DOOR_PARTS:
		if _overlap(v,part,extra):
			return true
	return false

func nearest_door(p: Vector3) -> String:
	if not p.is_finite():
		return ""
	var nearest := ""
	var best := REACH*REACH
	for room: Dictionary in _rooms.values():
		var q: Vector3 = p-room.origin
		var dist := q.x*q.x+q.z*q.z
		if q.y>=-0.75 and q.y<=2.35 and dist<=best and absf(q.x)<=WIDTH/2-RADIUS:
			best = dist
			nearest = room.key
	return nearest

func interact_nearest(p: Vector3) -> bool:
	var nearest := nearest_door(p)
	if nearest.is_empty() or _motion.has(nearest):
		return false
	var state: Dictionary = runtime_state[nearest]
	var target := 0.0 if state.open else OPEN
	if _swept(nearest,state.angle,target,p):
		return false
	return toggle_door(nearest)

func toggle_door(key: String) -> bool:
	return door_nodes.has(key) and set_door_open(key,not runtime_state[key].open)

func set_door_open(key: String, opened: bool, duration := DURATION) -> bool:
	if not door_nodes.has(key) or not is_finite(duration):
		return false
	var state: Dictionary = runtime_state[key]
	var end := OPEN if opened else 0.0
	if duration>0.0 and _motion.has(key) and _motion[key].to==end:
		return true
	if duration<=0.0 and _swept(key,state.angle,end):
		return false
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
	# 扣环绕销摆动，摆面平行门板，不把碰撞甩出门框。静止时归垂。
	var t := angle/OPEN
	var swing := (sin(t*TAU)*0.075+sin(t*TAU*2)*0.026)*sin(t*PI)
	_rooms[key].rings.rotation.z = swing if runtime_state[key].open else -swing

# 瞬切也必须按弧分段，避免用整个四分之一圆的外接盒误拒门前行人。
func _swept(key: String, a: float, b: float, caller := Vector3.INF) -> bool:
	if is_equal_approx(a,b):
		return false
	var steps := ceili(absf(b-a)/0.09)
	var start := a
	for i in steps:
		var end := lerpf(a,b,float(i+1)/steps)
		if _occupied(key,start,end,caller):
			return true
		start = end
	return false

func _occupied(key: String, a: float, b: float, caller := Vector3.INF) -> bool:
	var room: Dictionary = _rooms[key]
	var mid := (a+b)*0.5
	var padding := (WIDTH+0.01)*2*sin(absf(b-a)*0.25)
	if caller.is_finite() and _touches(caller-room.origin,mid,padding):
		return true
	if _focus.is_finite():
		var q: Vector3 = _focus-room.origin
		if _touches(q,mid,padding):
			return true
	var query := PhysicsShapeQueryParameters3D.new()
	var sweep := BoxShape3D.new()
	sweep.size = Vector3(WIDTH+padding*2,HEIGHT-0.04,0.274+padding*2)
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
		if _swept(key,runtime_state[key].angle,angle):
			if move.to==0.0:
				set_door_open(key,true)
			continue
		move.elapsed = elapsed
		_rotate(key,angle)
		if elapsed >= move.duration:
			_motion.erase(key)

func set_focus(p: Vector3) -> void:
	_focus = p
	if p.is_finite() and _visual_focus.is_finite() and _visual_focus.distance_squared_to(p)<0.0625:
		return
	_refresh()

func set_low_detail(enabled: bool) -> void:
	if _low==enabled:
		return
	_low = enabled
	_refresh()

func set_night(amount: float) -> void:
	if not is_finite(amount) or is_equal_approx(_night,amount):
		return
	_night = clampf(amount,0.0,1.0)
	_refresh()

func _refresh() -> void:
	_visual_focus = _focus
	_lit_fires.clear()
	for r: Dictionary in _rooms.values():
		var distance := _focus.distance_to(r.origin) if _focus.is_finite() else 0.0
		r.node.visible = distance < (48.0 if _low else 86.0)
		var state: Dictionary = runtime_state[r.key]
		var burn: bool = state.fire_state!="cold" and state.fire_state!="off"
		if r.fire != null:
			r.fire.visible = burn
		r.lamp.visible = state.lamp_state!="off"
		r.glow.emission_energy_multiplier = lerpf(0.56,1.08,_night) if r.lamp.visible else 0.0
		r.rings.visible = distance<22.0
		if r.trim != null:
			var fine: bool = not _low and distance<(16.0 if r.trim.visible else 14.0)
			r.trim.visible = fine
			r.simple.visible = not fine and distance<32.0
			for steam: MeshInstance3D in r.steam:
				steam.visible = burn
		for pane: Dictionary in r.glazing:
			pane.face.visible = distance<16.0 and (pane.paper or not _low)
			var warmth := _night if r.lamp.visible and not pane.floor_ray else 0.0
			var strength := lerpf(0.75,0.11,_night)+0.84*warmth
			pane.light.set_shader_parameter("warmth_mix",warmth)
			pane.light.set_shader_parameter("strength",pane.strength*strength)
		for item: Dictionary in r.lights:
			var light: OmniLight3D = item.light
			light.visible = distance<28.0 and (burn if item.fire else r.lamp.visible)
			light.shadow_enabled = not _low and item.main and distance<16.0 and r.spec.id in ["H01","H02"]
			light.light_energy = (1.3 if item.fire else 1.7)*lerpf(0.68,1.3,_night)
			if not _low and item.fire and light.visible:
				_lit_fires.append(light)

func _process(delta: float) -> void:
	_time += delta
	if _lit_fires.is_empty():
		return
	var flicker := sin(_time*6.2)*0.07+sin(_time*10.6)*0.05
	for light in _lit_fires:
		light.light_energy = (1.3+flicker)*lerpf(0.68,1.3,_night)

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
		var saved = src.get("angle",target)
		if not (saved is float or saved is int) or not is_finite(saved):
			saved = target
		var angle := clampf(saved,0,OPEN)
		_motion.erase(key)
		if not _swept(key,runtime_state[key].angle,angle):
			_rotate(key,angle)
		set_door_open(key,opened)
		for field in ["lamp_state","fire_state"]:
			if src.has(field):
				runtime_state[key][field] = src[field]
	_refresh()
