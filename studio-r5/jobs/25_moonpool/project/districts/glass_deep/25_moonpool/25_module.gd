extends Node3D

const Atlas = preload("25_atlas.gd")
const Strata = preload("25_strata.gd")
const Creel = preload("25_fishery.gd")
const Cave = preload("25_grotto.gd")
const Workshop = preload("25_workshop.gd")
const Haven = preload("25_houses.gd")
const School = preload("25_school.gd")
const Tackle = preload("25_tackle.gd")
const STONE = preload("25_stone.gdshader")
const OWNER := "25_moonpool"
const INITIAL := Vector3(8192,-228,0)
signal line_event(key: String,words: String)
signal milestone(value: int)
signal at_home
signal guide_requested(k: String)
signal activity_changed(name25: String,where: Vector3)
var atlas=Atlas.new()
var land=Strata.new()
var fish=Creel.new()
var cave=Cave.new()
var workshop=Workshop.new()
var houses=Haven.new()
var school=School.new()
var tackle=Tackle.new()
var stone:=ShaderMaterial.new()
var focus:=INITIAL
var night:=.16
var simple:=false
var last_issue:=""
var in_play:=true
var is_holding:=false
var auto_advance:=true
var external_actor: Node3D
var _mount: Node3D
var _history:=""
var _waiting_gates := {}
var _is_ready:=false
var _previous:=""

func _ready() -> void:
	stone.shader=STONE
	stone.resource_name="deep_slate_01"
	land.build(self,atlas,stone)
	if not workshop.prepare(stone):
		push_error("25_moonpool 工坊数据不完整")
		return
	cave.make(self,land)
	houses.make(self,land,workshop)
	school.make(self,workshop,stone,cave)
	tackle.make(self,workshop,stone,houses)
	for id in _waiting_gates:
		land.gate(id,_waiting_gates[id])
	_waiting_gates.clear()
	fish.cue.connect(_relay)
	fish.committed.connect(_milestone)
	_is_ready=true
	set_focus(focus)
	set_night(night)
	set_low_detail(simple)
	_sync()

func _relay(key: String,text: String) -> void:
	line_event.emit(key,text)

func _milestone(step: int) -> void:
	_sync()
	milestone.emit(step)

func _sync() -> void:
	stone.set_shader_parameter("tide",fish.water)
	stone.set_shader_parameter("wick",1.0 if fish.level==3 or fish.switches.get("salt",false) else 0.0)
	cave.sync(fish,night,simple)
	houses.sync(fish,simple)
	school.sync(fish,simple)
	tackle.advance(fish,simple,focus)

func set_focus(p: Vector3) -> void:
	if not p.is_finite(): return
	focus=p
	in_play=Atlas.inside(p)
	if _is_ready:
		cave.focus(p)
		houses.focus(p)
		school.focus(p)

func set_night(amount: float) -> void:
	if not is_finite(amount): return
	night=clampf(amount,0,1)
	if _is_ready:
		stone.set_shader_parameter("night",night)
		cave.sync(fish,night,simple)

func set_low_detail(enabled: bool) -> void:
	simple=enabled
	if _is_ready:
		stone.set_shader_parameter("simple",enabled)
		cave.sync(fish,night,simple)
		cave.focus(focus)
		houses.sync(fish,simple)
		houses.focus(focus)
		school.sync(fish,simple)
		school.focus(focus)

func floor_height(p: Vector3) -> float:
	return land.height(p) if _is_ready else -INF

func blocked(p: Vector3) -> bool:
	return not _is_ready or land.stopped(p)

func anchors() -> Array:
	var items: Array=[
		{"id":OWNER+"_spawn","position":Atlas.SPAWN,"kind":"spawn"},
		{"id":OWNER+"_return","position":Atlas.HOME,"kind":"return"}]
	for id in Atlas.GATES:
		var g: Array=Atlas.GATES[id]
		items.append({"id":id,"position":g[0],"kind":"gate","normal":g[1],"open":land.openings.get(id,false)})
	for a in atlas.actions:
		items.append({"id":OWNER+"_"+a.id,"position":a.p,"kind":"story" if a.id.begins_with("trace") else "interaction","name":a.title})
	return items

func set_gate_open(id: String,enabled: bool) -> void:
	if not id in Atlas.GATES: return
	if not _is_ready:
		_waiting_gates[id]=enabled
		return
	land.gate(id,enabled)

func snapshot() -> Dictionary:
	var state: Dictionary=fish.store()
	state["position"]=[focus.x,focus.y,focus.z]
	return state

func restore(state: Dictionary) -> void:
	last_issue=""
	var xyz: Variant=state.get("position",null)
	if not xyz is Array or xyz.size()!=3:
		last_issue=OWNER+".position 缺字段或长度错误"
		return
	for v in xyz:
		if not (v is int or v is float) or not is_finite(v):
			last_issue=OWNER+".position 坐标非法"
			return
	var p:=Vector3(xyz[0],xyz[1],xyz[2])
	if not Atlas.inside(p):
		last_issue=OWNER+".position 越界"
		return
	if not fish.load_state(state):
		last_issue=fish.issue
		return
	is_holding=false
	if _is_ready:
		if blocked(p):
			p=INITIAL
		else:
			p.y=floor_height(p)
		_sync()
	set_focus(p)
	_update_pose()

func target(p: Vector3) -> Dictionary:
	var nearest := {}
	var best:=INF
	for item in atlas.actions:
		if land.openings.get(item.id,false): continue
		var d:=p.distance_to(item.p)
		if d>item.r: continue
		var score:float=d/item.r
		if item.id=="reed" and fish.level==2: score*=.30
		if item.id=="fire" and fish.level==1: score*=.33
		if item.id=="back": score*=.65
		if score<best:
			best=score
			nearest=item
	return nearest

func act() -> void:
	if not in_play or fish.paused: return
	if fish.phase!=Creel.WALK:
		fish.press()
	else:
		var a:=target(focus)
		if a.is_empty(): return
		if a.id=="back":
			at_home.emit()
		elif a.id in Atlas.GATES:
			line_event.emit("bell",a.note)
			guide_requested.emit("home")
		else:
			fish.use(a)
			_sync()
	_update_pose()

func release_tools() -> void:
	is_holding=false
	fish.abandon()
	_update_pose()

func pause_play(lost: bool) -> void:
	is_holding=false
	if lost: fish.lose_focus()
	else: fish.gain_focus()

func _process(delta: float) -> void:
	if auto_advance and in_play:
		advance(delta,is_holding)

func clear_line(pts: PackedVector3Array) -> bool:
	if pts.size()<2: return true
	var space:=get_world_3d().direct_space_state
	for j in pts.size()-1:
		var rq:=PhysicsRayQueryParameters3D.create(to_global(pts[j]),to_global(pts[j+1]),3)
		rq.hit_from_inside=true
		if not space.intersect_ray(rq).is_empty(): return false
	return true

func advance(dt: float,holding: bool) -> void:
	if not in_play or fish.paused: return
	fish.allow_line=clear_line(fish.line_points())
	fish.tick(dt,holding)
	cave.advance(fish)
	houses.advance(fish)
	school.advance(dt,fish)
	tackle.advance(fish,simple,focus)
	if fish.on_line() or fish.phase==Creel.LIFT:
		if not clear_line(fish.line_points()):
			fish.snap("线遇岩壁，已安全收回。")
	_update_pose()

func _update_pose() -> void:
	if _previous==fish.phase: return
	_previous=fish.phase
	var where: Vector3=Creel.SEAT if fish.in_seat() else focus
	activity_changed.emit(OWNER+"_"+fish.phase,where)
	if is_instance_valid(external_actor) and external_actor.has_method("moonpool_activity"):
		external_actor.call("moonpool_activity",OWNER+"_"+fish.phase,to_global(where))

func bind_actor(actor: Node3D) -> void:
	# 不取得角色所有权，不改宿主骨架与动画图。
	external_actor=actor
	_previous=""
	_update_pose()
