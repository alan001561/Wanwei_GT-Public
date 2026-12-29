extends Node3D
## GT-D1.0　所有公共参数均为琉璃潮洲岛内米。平移只由宿主施加。
const Library := preload("33_library.gd")
const Ground := preload("33_ground.gd")
const Place := preload("33_place.gd")
const Journey := preload("33_journey.gd")
const Life := preload("33_performance.gd")
var library
var terrain
var place
var journey
var performance_layer
var dusk:=0.
var low_detail:=false
var current:=Vector3(0,-228,8192)
var interactive:=false
var elapsed:=0.
var focus_dirty:=true
var gate_requests:={}
var saved_pending:={}
var ready33:=false
var actor_hook: Node3D

func _ready() -> void:
	library=Library.new()
	terrain=Ground.new(library,self)
	place=Place.new();place.name="33_千灶地海";add_child(place);place.setup(library,terrain)
	journey=Journey.new(self)
	actor_hook=Node3D.new();actor_hook.name="33_外部角色挂点";add_child(actor_hook)
	ready33=true
	set_notify_transform(true)
	library.paint("shift",global_position)
	set_focus(current);set_night(dusk);set_low_detail(low_detail)
	for id in gate_requests:set_gate_open(id,gate_requests[id])
	journey.sync(true)
	performance_layer=Life.new();performance_layer.name="33_食兽与器作";add_child(performance_layer);performance_layer.setup(self)
	if not saved_pending.is_empty():restore(saved_pending)

func _notification(what: int) -> void:
	if what==NOTIFICATION_TRANSFORM_CHANGED and ready33 and is_inside_tree():library.paint("shift",global_position)

func set_focus(p: Vector3) -> void:
	if not Ground.contains(p):return
	current=p
	if not ready33:return
	terrain.focus(p,low_detail);place.focus(p,low_detail)
	if not interactive:actor_hook.position=p

func set_night(amount: float) -> void:
	dusk=clampf(amount,0.,1.)
	if ready33:library.paint("dusk",dusk)

func set_low_detail(enabled: bool) -> void:
	low_detail=enabled
	if not ready33:return
	library.paint("thrift",enabled)
	set_focus(current)

func floor_height(p: Vector3) -> float:
	if not ready33:return -INF
	return terrain.floor_at(p)

func blocked(p: Vector3) -> bool:
	if not ready33 or not Ground.contains(p):return true
	var y:=floor_height(p)
	if not is_finite(y):return true
	return place.blocked(Vector3(p.x,y,p.z))

func projectile_blocked(p: Vector3) -> bool:
	if not Ground.contains(p) or p.y<terrain.sample(p.x,p.z)+.012:return true
	return place.blocked(p,.044,.073)

func anchors() -> Array:
	var result:=[{"id":"33_flamehorn/spawn","kind":"spawn","position":$Spawn.position},
		{"id":"33_flamehorn/return","kind":"return","position":$Return.position}]
	for id in Ground.SEAMS:
		result.append({"id":id,"position":get_node(id).position,"kind":"gate","outward":Ground.SEAMS[id][1]})
	if ready33:
		result.append_array(place.anchors.duplicate(true))
		result.append({"id":"33_flamehorn/keeper","kind":"guardian","position":journey.duel.boss})
		for i in 3:result.append({"id":"33_flamehorn/pet/%d"%i,"position":journey.pet_pos[i],"kind":"pet","title":Journey.PETS[i]})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if not Ground.SEAMS.has(id):return
	if not ready33:gate_requests[id]=enabled;return
	place.open_gate(id,enabled)

func snapshot() -> Dictionary:
	return journey.snapshot(dusk) if ready33 else saved_pending.duplicate(true)

func restore(state: Dictionary) -> void:
	if not ready33:saved_pending=state.duplicate(true);return
	if journey.load_state(state):
		actor_hook.position=journey.duel.pos
		if performance_layer!=null:performance_layer.reset()

## 可选宿主调用。挂点不创建人物，宿主可随时取回自己的外形。
func attach_actor(visual: Node3D) -> Node3D:
	if visual!=null:
		if visual.get_parent():visual.reparent(actor_hook,false)
		else:actor_hook.add_child(visual)
	return actor_hook

func play_step(delta: float, command: Dictionary) -> void:
	interactive=true
	journey.advance(delta,command)
	var duel=journey.duel
	set_focus(duel.pos)
	actor_hook.position=duel.pos
	actor_hook.rotation.y=atan2(duel.face.x,duel.face.z)
	if performance_layer!=null:performance_layer.sync_events(duel.events,journey.messages)

func poll() -> Array:
	var events: Array=journey.duel.events.duplicate()
	events.append_array(journey.messages)
	journey.duel.events.clear();journey.messages.clear()
	return events

func _process(delta: float) -> void:
	if not ready33:return
	elapsed+=delta;terrain.stream_one();place.advance(delta)
	if performance_layer!=null:performance_layer.show_frame(delta)

