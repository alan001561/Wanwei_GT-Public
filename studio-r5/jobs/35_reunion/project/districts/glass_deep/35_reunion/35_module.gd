extends Node3D

## 岛内坐标接口。宿主只需移动根一次，所有查询仍用岛内米。
const Ground=preload("35_ground.gd")
const Stage=preload("35_stage.gd")
const Feast=preload("35_banquet.gd")
const ATLAS="res://districts/glass_deep/35_reunion/data/35_atlas.json"
const HOME=Vector3(8192,-228,8192)
const IDS=["D34_35","D30_35"]
const OWNER="35_reunion"
const PREFIX=OWNER+"/"
signal feast_changed
signal character_action(who: String,action: String)
signal state_rejected(field: String)
var floor_data=Ground.new()
var party=Feast.new()
var scene=Stage.new()
var chart: Dictionary={}
var gate_states: Dictionary={"D34_35":false,"D30_35":false}
var visited: Array=[]
var sites: Dictionary={}
var actors: Dictionary={}
var night:=.44
var economy:=false
var focus:=HOME
var last_restore_problem: String=""
var established:=false

func _ready() -> void:
	chart=JSON.parse_string(FileAccess.get_file_as_string(ATLAS))
	var local: Node3D=get_node("35_Cavern")
	floor_data.setup(local,chart)
	scene.name="35_Stage"
	local.add_child(scene)
	scene.setup(floor_data,chart)
	for item in chart.sites:
		var key: String=item.id.trim_prefix(PREFIX)
		var marker:=Marker3D.new()
		marker.name="35_"+key
		marker.position=Ground.v(item.point)
		local.add_child(marker)
		sites[key]=item
	scene.dusk(night)
	established=true
	scene.last=focus-HOME
	for id in IDS:set_gate_open(id,gate_states[id])
	sync_party(true)
	scene.detail(economy)

func set_focus(p: Vector3) -> void:
	if not p.is_finite():return
	focus=p
	if established:scene.refresh(p-HOME)

func set_night(amount: float) -> void:
	if not is_finite(amount):return
	night=clampf(amount,0.,1.)
	if established:scene.dusk(night)

func set_low_detail(enabled: bool) -> void:
	economy=enabled
	if established:scene.detail(enabled)

func floor_height(p: Vector3) -> float:
	return floor_data.floor_height(p) if established else -INF

func blocked(p: Vector3) -> bool:
	return not established or floor_data.blocked(p)

func anchors() -> Array:
	var result: Array=[]
	for id in ["Spawn","Return","D34_35","D30_35"]:
		var marker: Marker3D=get_node(id)
		var kind: String="gate" if id in IDS else id.to_lower()
		var anchor={"id":id,"position":marker.position,"kind":kind}
		if id in IDS:
			anchor["normal"]=Vector3.LEFT if id=="D34_35" else Vector3.FORWARD
			anchor["material"]="deep_slate_01"
			anchor["enabled"]=gate_states[id]
		result.append(anchor)
	for key in sites:
		if key=="return":continue
		var entry: Dictionary=sites[key]
		result.append({"id":entry.id,"position":HOME+Ground.v(entry.point),"kind":"interaction","title":entry.title})
	return result

func set_gate_open(id: String,enabled: bool) -> void:
	if not gate_states.has(id):return
	gate_states[id]=enabled
	if established:
		var key: String="end_"+id
		floor_data.enable(key,not enabled)
		scene.on[key]=not enabled
		scene.refresh(focus-HOME,true)

func snapshot() -> Dictionary:
	return {"owner":OWNER,"schema":5,"banquet":party.snapshot(),"read":visited.duplicate(),
		"night":night,"low_detail":economy}

func validation_problem(state: Dictionary) -> String:
	for key in ["owner","schema","banquet","read","night","low_detail"]:
		if not state.has(key):return key
	if state.owner!=OWNER:return "owner"
	if state.schema!=5:return "schema"
	if typeof(state.low_detail)!=TYPE_BOOL:return "low_detail"
	if typeof(state.night) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(state.night) or state.night<0. or state.night>1.:return "night"
	if typeof(state.read)!=TYPE_ARRAY or state.read.size()>64:return "read"
	for key in state.read:
		if typeof(key)!=TYPE_STRING or not key.begins_with(PREFIX+"note_") or state.read.count(key)>1:return "read.id"
	if typeof(state.banquet)!=TYPE_DICTIONARY:return "banquet"
	var key:=Feast.validate(state.banquet)
	if key!="":return "banquet."+key
	return ""

func restore(state: Dictionary) -> void:
	last_restore_problem=validation_problem(state)
	if last_restore_problem!="":
		state_rejected.emit(last_restore_problem)
		return
	party.restore(state.banquet)
	visited=state.read.duplicate()
	set_night(state.night)
	set_low_detail(state.low_detail)
	# 通口激活权只在宿主，旧档无权把旅途终点打开。
	if established:sync_party(true)

func sync_party(instant:=false) -> void:
	floor_data.enable("table",party.data.menu>=0)
	scene.appearance(party.data,instant)
	feast_changed.emit()

func site_center(key: String) -> Vector3:
	if not sites.has(key):return Vector3.INF
	return HOME+Ground.v(sites[key].point)

func close_enough(_who: String,cmd: String,p: Vector3) -> bool:
	if cmd not in Feast.SITES:return cmd in ["offer","confirm","cancel"]
	var key: String=Feast.SITES[cmd]
	var goal:=site_center(key)
	if not is_finite(floor_height(p)) or absf(goal.y-p.y)>1.42:return false
	return p.distance_to(goal)<=sites[key].radius+.162

func interact(who: String,cmd: String,args: Dictionary,p: Vector3,seq: int=-1) -> Dictionary:
	if seq<0:seq=party.next(who)
	var r: Dictionary=party.apply(who,seq,cmd,args,close_enough(who,cmd,p))
	if r.ok and not r.has("replay"):
		sync_party()
		play_action(who,cmd,p)
	return r

func play_action(who: String,cmd: String,p: Vector3) -> void:
	character_action.emit(who,cmd)
	if cmd in ["pick","rice","spring","malt","serve","lay","cook","letter"]:
		var key: String=Feast.SITES[cmd]
		var q:=site_center(key)-HOME
		if cmd in ["cook","serve","lay"]:q.y+=.38
		scene.bloom(q.lerp(p-HOME,.12))
	if cmd=="cook":scene.simmer=1.

func nearby(p: Vector3) -> Dictionary:
	var local:=p-HOME
	var best: float=INF
	var found: Dictionary={}
	for key in sites:
		var spot: Dictionary=sites[key]
		var distance:=local.distance_to(Ground.v(spot.point))
		if distance<=spot.radius and distance<best:
			best=distance
			found=spot
	for item in chart.notes:
		var d:=local.distance_to(Ground.v(item.point))
		if d<1.74 and d<best:
			best=d
			found=item
	for gate in chart.gates:
		if gate_states[gate.id]:continue
		var q:=Ground.v(gate.stop)
		var delta:=local-q
		var forward:=absf(delta.x if gate.id=="D34_35" else delta.z)
		if forward<=3.73 and absf(delta.y)<1.4 and delta.length()<7.13:
			return {"id":PREFIX+gate.id,"title":gate.title,"hint":"旅途终点，查看返程方向","point":gate.stop}
	return found

func mark_read(item: Dictionary) -> void:
	if item.has("id") and item.id.begins_with(PREFIX+"note_") and not item.id in visited:
		visited.append(item.id)

## 角色节点由外部提供并持有。不预设骨架名、动作名或外形。
func bind_actor(who: String,actor: Node3D) -> void:
	if who not in Feast.GUESTS:return
	if actor==null:actors.erase(who)
	else:actors[who]=weakref(actor)

func actor_pose(who: String,p: Vector3,yaw: float) -> void:
	if not actors.has(who):return
	var actor: Node3D=actors[who].get_ref()
	if not is_instance_valid(actor):
		actors.erase(who)
		return
	if actor.is_inside_tree():
		actor.global_position=to_global(p)
		actor.global_basis=global_basis*Basis(Vector3.UP,yaw)*Basis.from_scale(actor.scale)
