# 独立区只接收岛内米。主相机、世界环境、玩家、输入和磁盘存档归演示层。
extends Node3D
const Geo = preload("41_ground.gd")
const CityView = preload("41_view.gd")
const Meal = preload("41_journey.gd")
const ORIGIN := Vector3(-8192,-228,-8192)
const PREFIX := "41_cedarpiazza/"
const DIRECTORY := "res://districts/glass_deep/41_cedarpiazza/"
var ground := Geo.new()
var view := CityView.new()
var journey := Meal.new()
var city: Dictionary
var low_detail := false
var dusk := 0.0
var wet := 0.0
var ready_to_walk := false
signal baked

func _ready() -> void:
	var layout = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY+"41_city.json"))
	if typeof(layout)!=TYPE_DICTIONARY:
		push_error("41_cedarpiazza 城市放样数据不可读")
		return
	city=layout
	ground.create(city,$"41_City")
	journey.begin(city)
	view.name="41_Stonemasons"
	$"41_City".add_child(view)
	view.setup(city)
	view.update_meal(journey.step)
	ready_to_walk=true

func _process(delta: float) -> void:
	if journey.tick(delta):baked.emit()
	if journey.step==3:view.baking=1.-journey.remaining/journey.DURATION

func set_focus(p: Vector3) -> void:
	if ready_to_walk and p.is_finite():view.focus(p-ORIGIN)

func set_night(amount: float) -> void:
	dusk=clampf(amount,0.0,1.0) if is_finite(amount) else 0.0
	if ready_to_walk:view.climate(dusk,wet)

func set_low_detail(enabled: bool) -> void:
	low_detail=enabled
	if ready_to_walk:view.quality(enabled)

func floor_height(p: Vector3) -> float:
	var y:=ground.floor_at(p-ORIGIN)
	return y+ORIGIN.y if is_finite(y) else -INF

func blocked(p: Vector3) -> bool:
	var q:=p-ORIGIN
	return ground.reason(q,ground.floor_at(q))!=""

func anchors() -> Array:
	var result:=[]
	for id in ["Spawn","Return"]:
		result.append({"id":PREFIX+id,"position":get_node(id).position,"kind":id.to_lower()})
	for id in city.gates:
		result.append({"id":id,"position":get_node(id).position,"kind":"gate","outward":Geo.vec(city.gates[id].normal),"open":ground.gate_state[id]})
	for id in city.sites:
		var site: Dictionary=city.sites[id]
		if site.kind in ["gate","return"]:continue
		result.append({"id":PREFIX+id,"position":ORIGIN+Geo.vec(site.p),"kind":site.kind})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if not ready_to_walk or not ground.gate_state.has(id):return
	ground.set_gate_open(id,enabled)
	view.cords[id].visible=not enabled

func snapshot() -> Dictionary:
	return journey.snapshot()

func restore(state: Dictionary) -> void:
	if ready_to_walk and journey.restore(state):
		view.update_meal(journey.step)
		view.baking=1.-journey.remaining/journey.DURATION
		view.crafts.restore(journey.seen,journey.step)

func set_wetness(amount: float) -> void:
	wet=clampf(amount,0,1) if is_finite(amount) else 0.0
	if ready_to_walk:view.climate(dusk,wet)

func nearest(p: Vector3, preferred:="") -> String:
	var q:=p-ORIGIN
	if not ready_to_walk or not q.is_finite():return ""
	var h:=ground.floor_at(q)
	if not is_finite(h) or absf(q.y-h)>.18 or ground.reason(q,h)!="":return ""
	if city.notes.has(preferred) and journey.available(preferred,q):return preferred
	var best:=1e7
	var found:=""
	for id in city.sites:
		var site: Dictionary=city.sites[id]
		if site.kind=="gate" and ground.gate_state[id]:continue
		if not journey.available(id,q):continue
		var offset:=Geo.vec(site.p)-q
		var distance:=Vector2(offset.x,offset.z).length()
		if id==journey.target():return id
		if distance<best:
			found=id
			best=distance
	return found

func use(p: Vector3, preferred:="") -> String:
	var id:=nearest(p,preferred)
	var text:=journey.interaction(id,p-ORIGIN,ground.gate_state)
	if journey.last_event=="step":
		view.baking=0.
		view.update_meal(journey.step,true)
	elif journey.last_event=="story":view.crafts.visit(id)
	return text
