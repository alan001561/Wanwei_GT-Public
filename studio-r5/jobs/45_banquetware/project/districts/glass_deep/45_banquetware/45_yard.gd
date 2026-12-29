extends Node3D
## 地区模块。岛内绝对点只在本层与谷内坐标互换，宿主根可整体平移。
## 触发动作由宿主或独立演示调用。此处没有相机、全局输入、环境或读写档。

const Art = preload("45_art.gd")
const Service = preload("45_service.gd")
const Stream = preload("45_stream.gd")
const Routes = preload("45_routes.gd")
const HOME := Vector3(8192, -228, -8192)
const OWNER := "45_banquetware"
const SEAMS := ["D44_45", "D40_45"]
const STATIONS := ["board", "hearth", "plate", "table"]
const RADIUS := 0.30
const CLEARANCE := 1.72
const BOUND := Rect2(6144, -10240, 4096, 4096)
var art = Art.new()
var yard: Dictionary = art.data("45_district")
var service = Service.new()
var stream = Stream.new()
var routes = Routes.new()
var focus := HOME
var night := 0.0
var rain := 0.0
var low := false
var last_issue := ""
var gate_open := {"D44_45": false, "D40_45": false}
var gate_parts := {}
var anchors_list: Array = []
var rainline: MeshInstance3D
var meshes_built := false
var bell: OmniLight3D
@onready var court: Node3D = $'45_Courtyard'
@onready var body: StaticBody3D = $'45_Courtyard/45_Masonry'

signal feedback(kind: String, message: String)

func _ready():
	assert(art.vec(yard.origin) == HOME and court.position == HOME)
	_prepare_collisions()
	routes.build(yard,art)
	_record("Spawn", $Spawn.position, "spawn")
	_record("Return", $Return.position, "return")
	for sid in SEAMS:
		_record(sid, get_node(sid).position, "gate")
	stream.build(art,yard,court)
	rainline=stream.rainline
	for g in yard.gates:
		var sid: String = g.id
		var screen := art.show_piece(court, "45_screen_1", art.vec(g.terminal), PI * .5 if sid == "D44_45" else 0.0)
		gate_parts[sid].append(screen)
		set_gate_open(sid, gate_open[sid])
	service.build(art, yard, $'45_Courtyard/45_Service', low)
	for k in yard.kitchens:
		_record(OWNER+"_"+k.hub,HOME+art.vec(k.hub_pos),"kitchen")
		for obj in k.stations:
			var prefix: String = "" if k.hub=="A" else k.hub+"_"
			_record(OWNER+"_"+prefix+obj.kind,HOME+art.vec(obj.stand),"service")
	for j in yard.plates.size():
		var suffix := "_table" if not j else "_table_"+str(j)
		_record(OWNER+suffix,HOME+art.vec(yard.plates[j].stand),"seat")
	for j in yard.stories.size():
		_record(OWNER + "_story_" + str(j), HOME + art.vec(yard.stories[j].stand), "story")
	_record(OWNER+"_ring",HOME+routes.coords.rs,"landmark")
	for t in yard.stops:
		_record(OWNER+"_rest_"+t[0],HOME+art.vec(t[1]),"rest")
	bell = OmniLight3D.new()
	bell.name = "45_SeatLight"
	bell.light_color = Color("ffac54")
	bell.position = service.cup.position + Vector3.UP * .164
	bell.omni_range = 1.16
	court.add_child(bell)
	meshes_built = true
	_refresh_light()
	_lod(true)

func _record(id: String, p: Vector3, kind: String):
	var mark := {"id": id, "position": p, "kind": kind}
	if kind == "gate":
		mark.outward = Vector3.LEFT if id == "D44_45" else Vector3.FORWARD
		mark.material = "deep_slate_01"
	anchors_list.append(mark)

func _prepare_collisions():
	var faces := PackedVector3Array()
	for tri in yard.walk:
		var a := art.vec(tri[0])
		var b := art.vec(tri[1])
		var c := art.vec(tri[2])
		routes.floor_face(a,b,c)
		faces.append_array(PackedVector3Array([a, c, b]))
	for pair in yard.rims:
		var a := art.vec(pair[0])
		var b := art.vec(pair[1])
		routes.fence(a,b)
		var rises := Vector3.UP*.996
		var pad := Vector3.DOWN*.09
		faces.append_array(PackedVector3Array([a+pad,b+pad,b+rises,a+pad,b+rises,a+rises]))
	for cut in yard.vault:
		for j in [0, 2, 1, 0, 3, 2]:
			faces.append(art.vec(cut[j]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var surface := CollisionShape3D.new()
	surface.name = "45_FloorAndVault"
	surface.shape = shape
	body.add_child(surface)
	for desc in yard.collision:
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = art.vec(desc[1])
		collision.shape = box
		collision.name = "45_" + desc[3]
		collision.position = art.vec(desc[0])
		collision.rotation.y = desc[2]
		var gate: String = desc[4]
		if gate != "":
			gate_parts[gate] = [collision]
		body.add_child(collision)
		routes.obstacle(collision.position,collision.transform.affine_inverse(),box.size*.5,gate)

func set_focus(p: Vector3):
	if not p.is_finite():
		return
	focus = p
	if meshes_built:
		_lod(false)

func _lod(force: bool):
	var here := focus-HOME
	if not force and stream.last.distance_squared_to(here)<8.41:
		return
	stream.update(here,low,force)
	service.level(low)
	service.focus_at(here)

func set_night(amount: float):
	night = clampf(amount, 0.0, 1.0) if is_finite(amount) else 0.0
	if meshes_built:
		_refresh_light()

func set_weather(amount: float):
	rain = clampf(amount, 0.0, 1.0) if is_finite(amount) else 0.0
	if meshes_built:
		_refresh_light()

func _refresh_light():
	art.light(night, rain)
	stream.light(night,rain,focus-HOME)
	bell.visible = service.served()

func set_low_detail(enabled: bool):
	if low == enabled:
		return
	low = enabled
	if meshes_built:
		_lod(true)
		_refresh_light()

func floor_height(p: Vector3) -> float:
	if not p.is_finite() or not BOUND.has_point(Vector2(p.x,p.z)) or p.y < -680 or p.y >= -96:
		return -INF
	return HOME.y+routes.local_height(p-HOME)

func blocked(p: Vector3) -> bool:
	var floor_y := floor_height(p)
	if floor_y == -INF:
		return true
	var here := Vector3(p.x, floor_y, p.z) - HOME
	for g in yard.gates:
		if gate_open[g.id]:
			continue
		var offset := here - art.vec(g.point)
		var d := offset.dot(art.vec(g.inward))
		if d >= 0 and d < 10.0 and absf(offset.dot(art.vec(g.along))) <= 6.0:
			return true
	return routes.contact(here,gate_open,RADIUS)

func anchors() -> Array:
	return anchors_list.duplicate(true)

func set_gate_open(id: String, enabled: bool):
	if not gate_open.has(id):
		return
	gate_open[id] = enabled
	if gate_parts.has(id) and gate_parts[id].size() == 2:
		var wall: CollisionShape3D = gate_parts[id][0]
		wall.set_deferred("disabled", enabled)
		gate_parts[id][1].visible = not enabled

func snapshot() -> Dictionary:
	# 演出中保存最近完成的动作，未完成动作在重进后可重试。端口状态只由宿主决定。
	return service.snapshot()

func restore(state: Dictionary):
	last_issue = service.validate(state)
	if last_issue.is_empty():
		service.restore(state)
		if meshes_built:
			bell.visible = service.served()
			bell.position=service.cup.position+Vector3.UP*.164
			service.focus_at(focus-HOME)

func _process(delta: float):
	if not meshes_built:
		return
	var cue: String = service.advance(delta)
	stream.tick(service.time,rain)
	if not cue.is_empty():
		feedback.emit("ready", cue)
	bell.visible = service.served()
	if bell.visible:
		bell.position=service.cup.position+Vector3.UP*.164
		bell.light_energy = .87 + .047 * sin(service.time * 8.69) + .039 * cos(service.time * 13.4)

func point_info(p: Vector3) -> Array:
	if not p.is_finite():
		return []
	var here := p - HOME
	var best := INF
	var choice: Array = []
	for hit in routes.interactive.get(Routes.page(here),[]):
		var d := here.distance_to(hit[1])
		var max_dist := 1.56 if hit[0]=="return" else (2.8 if hit[0] in SEAMS else 1.051)
		if d<max_dist and d<best:
			choice=hit
			best=d
	return [] if choice.is_empty() or blocked(p) else choice

func nearby(p: Vector3) -> String:
	var info:=point_info(p)
	return "" if info.is_empty() else info[0]

func use_at(p: Vector3, inspect := false) -> String:
	var info:=point_info(p)
	if info.is_empty():
		return "再走近一点"
	var id: String = info[0]
	if id == "return":
		return "归处可保存本趟旅程"
	if id in SEAMS:
		return "旅途暂歇，沿来时的柿灯回程"
	if id.begins_with("rest_"):
		return {"W":"西洄渡 · 把碗沿着细线放，潮水不会溅进来。","T":"东洄渡 · 顺水声穿楼底，逆水去梨泉。",
			"P":"晒瓷埠 · 第一批带烟痕的碗，全沿盐道送走了。","N":"笋泉驿 · 往北最后一程，记得带上热茶。"}[id.right(1)]
	if id.begins_with("story_"):
		var j := id.trim_prefix("story_").to_int()
		service.read_bits |= 1 << j
		return yard.stories[j].title + " · " + yard.stories[j].note
	if info[2]!=service.kitchen_index and id=="board" and service.switchable():
		service.choose(service.next_unserved(info[2]))
	if id=="table" and info[3]!=service.index:
		if service.switchable() and service.is_seated(info[3]):
			service.choose(info[3])
		else:
			return "席位刻在托盘底，按循灯找自己的那一席"
	if info[2]!=service.kitchen_index:
		return "先回"+service.kitchen().full_name+"收好这道菜" if not service.switchable() else "从这间厨房的备料案开始"
	if inspect:
		return "近看" if service.can_look(id) else "成品装好后再看"
	var previous := int(service.stage)
	var pending: String = service.action
	var result: String = service.act(id)
	if int(service.stage) != previous or service.action != pending:
		feedback.emit(id, result)
	bell.visible = service.served()
	bell.position=service.cup.position+Vector3.UP*.164
	return result
