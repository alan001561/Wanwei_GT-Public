extends Node3D
## GT-D1.0 · 蜜蜡花礁。模块始终使用岛内米制坐标，不读写文件存档。
signal happened(kind: String, position_island: Vector3)
signal state_rejected(reason: String)

const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const Atlas=preload("res://districts/glass_deep/30_honeyreef/play/30_atlas.gd")
const Keeper=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const Ground=preload("res://districts/glass_deep/30_honeyreef/play/30_ground.gd")
const Village=preload("res://districts/glass_deep/30_honeyreef/play/30_village.gd")
const OWNER:="30_honeyreef"
const P:=Map.NS
var atlas:=Atlas.new()
var sim:=Keeper.new()
var ground:=Ground.new()
var village:=Village.new()
var places:=Map.sites()
var gates:={}
var gate_flags:={}
var focus_point:=Map.BASE
var night:=0.
var low:=false
var problem:=""
var initialized:=false

func _init() -> void:
	sim.setup(places)
	for key in Map.GATES: gate_flags[key]=false

func _ready() -> void:
	var origin:Node3D=get_node("30_礁")
	atlas.start(origin.get_node("30_分区"))
	ground.build(origin)
	village.build(origin.get_node("30_驻地"),atlas,ground,sim)
	for id in Map.GATES:
		var d:Vector3=Map.GATES[id][1]
		var p:Vector3=Map.GATES[id][0]-Map.BASE-d*10.
		gates[id]=atlas.piece(origin,"border",p,atan2(d.x,d.z))
		var marker:=Marker3D.new()
		marker.name="30_终点_"+id
		marker.position=p
		origin.add_child(marker)
	initialized=true
	for key in gate_flags: set_gate_open(key,gate_flags[key])
	set_night(night)
	set_low_detail(low)
	set_focus(focus_point)

func _exit_tree() -> void:
	if initialized:
		atlas.dispose()
		initialized=false

func _physics_process(delta: float) -> void:
	sim.advance(delta)
	village.animate(delta)
	for event in sim.events:
		if event[1] in ["return","seal"] and places[event[0]].p.distance_squared_to(focus_point-Map.BASE)<400.:
			happened.emit(event[1],Map.BASE+places[event[0]].p)
	sim.events.clear()

func set_focus(p: Vector3) -> void:
	if not p.is_finite(): return
	focus_point=p
	if not initialized: return
	atlas.focus(p-Map.BASE)
	village.set_scene(p-Map.BASE,night,low)
	for key in gates:
		gates[key].visible=not gate_flags[key] and p.distance_squared_to(Map.GATES[key][0])<270.*270.

func set_night(amount: float) -> void:
	if not is_finite(amount): return
	night=clampf(amount,0.,1.)
	if not initialized: return
	atlas.material.set_shader_parameter("dusk",night)
	village.set_scene(focus_point-Map.BASE,night,low)

func set_low_detail(enabled: bool) -> void:
	low=enabled
	if not initialized: return
	atlas.set_low(low)
	village.set_scene(focus_point-Map.BASE,night,low)

func floor_height(p: Vector3) -> float:
	if not initialized: return -INF
	return Map.BASE.y+ground.height(p-Map.BASE)

func blocked(p: Vector3) -> bool:
	return not initialized or ground.forbidden(p-Map.BASE)

func anchors() -> Array:
	var table:=[{"id":P+"Spawn","position":Map.BASE,"kind":"spawn"},{"id":P+"Return","position":Map.BASE+Map.RET,"kind":"return"}]
	for id in Map.GATES:
		var loc:Vector3=Map.GATES[id][0]
		var outward:Vector3=Map.GATES[id][1]
		table.append({"id":id,"position":loc,"kind":"gate","outward":outward,"open":gate_flags[id]})
		table.append({"id":P+"stop_"+id,"position":loc-outward*10.,"kind":"turnaround"})
	for key in places:
		table.append({"id":key,"position":Map.BASE+places[key].p,"kind":places[key].kind,"label":places[key].label})
	return table

func set_gate_open(id: String, enabled: bool) -> void:
	if not gate_flags.has(id): return
	gate_flags[id]=enabled
	if not initialized: return
	ground.switch_gate(id,enabled)
	gates[id].visible=not enabled and focus_point.distance_squared_to(Map.GATES[id][0])<270.*270.

func snapshot() -> Dictionary:
	return {"owner":OWNER,"version":1,"ecology":sim.snapshot()}

func restore(state: Dictionary) -> bool:
	problem=""
	if state.get("owner")!=OWNER: problem="owner 归属不符"
	elif state.get("version")!=1: problem="version 不兼容"
	elif typeof(state.get("ecology"))!=TYPE_DICTIONARY: problem="ecology 缺字段"
	elif not sim.restore(state.ecology): problem=sim.last_error
	if not problem.is_empty():
		state_rejected.emit(problem)
		return false
	if initialized:
		village.refresh()
		village.animate(0.)
	return true

func nearest(p: Vector3) -> String:
	var local:=p-Map.BASE
	var nearest_id:=""
	var best:=3.26
	for key in places:
		var dd:=local.distance_to(places[key].p)
		if dd<best and absf(local.y-places[key].p.y)<1.7:
			best=dd
			nearest_id=key
	for id in Map.GATES:
		var v:Vector3=p-Map.GATES[id][0]
		var along:float=-v.dot(Map.GATES[id][1])
		if not gate_flags[id] and along>=9.5 and along<15 and v.length()<16.5: return P+"stop_"+id
	return nearest_id

func interact(p: Vector3, command: String="use", target: String="", seq: int=-1) -> Dictionary:
	if target=="": target=nearest(p)
	if command!="choose":
		if not places.has(target) or p.distance_to(places[target].p+Map.BASE)>3.26 or blocked(p):
			return {"ok":false,"message":"靠近器物再动手。","event":"soft"}
		var toward:Vector3=places[target].p+Map.BASE-p
		for i in range(1,9):
			var sample:Vector3=p-Map.BASE+toward*(i*.1)
			var obstacle:=ground.prop_at(sample+Vector3.UP*.74,.021,.7)
			if obstacle!="" and obstacle!=places[target].label: return {"ok":false,"message":"中间隔着东西，走到另一侧试试。","event":"soft"}
	var result:=sim.act(command,target,seq)
	if result.ok and places.has(target): village.feedback(target,result.event)
	happened.emit(result.event,places[target].p+Map.BASE if places.has(target) else p)
	return result
