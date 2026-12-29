extends Node3D

const T=preload("39_topology.gd")
const Library=preload("39_library.gd")
const Land=preload("39_land.gd")
const Kitchen=preload("39_kitchen.gd")
const Palace=preload("39_palace.gd")

signal response(line:String,kind:String)
signal reached_return
signal reached_stop(id:String)

var topology=T.new()
var library=Library.new()
var kitchen=Kitchen.new()
var land=Land.new()
var palace=Palace.new()
var focus:Vector3=T.BASE
var look_yaw:=.0
var night:=.0
var simple:=false
var assembled:=false
var last_restore_error:=""
var _sent:=0
var _hand:Node3D
var _weather:=.0

func _ready() -> void:
	library.origin=self
	library.focus=focus
	land.build(self,topology,library)
	palace.build(self,topology,library,kitchen)
	land.install_solids()
	palace.attach_hand(_hand)
	assembled=true
	set_low_detail(simple)
	set_night(night)
	set_rain(_weather)
	for id in T.GATES:land.set_gate(id,topology.gates_open[id])
	palace.frame(.0,focus,look_yaw,true)

# 宿主接口。所有位置都是岛内米；分层碰撞与可行走路面共用同一份三角形。
func set_focus(p:Vector3) -> void:
	if not p.is_finite():return
	focus=p
	if assembled:library.set_focus(p)

func set_night(amount:float) -> void:
	if not is_finite(amount):return
	night=clampf(amount,0.,1.)
	if assembled:
		library.set_night(night)
		palace.set_light(night)

func set_low_detail(enabled:bool) -> void:
	simple=enabled
	if assembled:
		land.details.visible=not enabled
		library.set_low_detail(enabled)
		palace.set_detail(enabled)
		palace.frame(0.,focus,look_yaw,true)

func floor_height(p:Vector3) -> float:
	if not p.is_finite():return -INF
	return topology.floor_y(p)

func blocked(p:Vector3) -> bool:
	if not p.is_finite():return true
	return topology.is_blocked(p)

func anchors() -> Array:
	var result:Array=[
		{"id":Kitchen.PREFIX+"Spawn","position":$Spawn.position,"kind":"spawn"},
		{"id":Kitchen.PREFIX+"Return","position":$Return.position,"kind":"return"}]
	for gate in T.GATES:
		result.append({"id":gate,"position":get_node(gate).position,"kind":"gate","outward":T.GATES[gate][1],"open":topology.gates_open[gate]})
	if assembled:
		for id in palace.options:
			var item:Dictionary=palace.options[id]
			if id!="home":result.append({"id":item.id,"position":item.position,"kind":item.kind})
		for hall in palace.halls:
			result.append({"id":Kitchen.PREFIX+"door/"+hall.key,"position":hall.door,"kind":"door"})
		for i in palace.dings.size():
			result.append({"id":Kitchen.PREFIX+"bronze/%02d"%i,"position":palace.dings[i].p,"kind":"landmark"})
	return result

func set_gate_open(id:String,enabled:bool) -> void:
	if not topology.gates_open.has(id):return
	topology.gates_open[id]=enabled
	if assembled:land.set_gate(id,enabled)

func snapshot() -> Dictionary:
	return kitchen.snapshot()

func restore(state:Dictionary) -> bool:
	var ok:bool=kitchen.restore(state)
	last_restore_error=kitchen.last_field
	if not ok:return false
	_sent=kitchen.tick
	if assembled:palace.frame(.0,focus,look_yaw,true)
	return true

# 下列钩子只提供业务动作，模块不申请输入、相机、总环境或文件读写。
func attach_hand(anchor:Node3D) -> void:
	_hand=anchor
	if assembled:palace.attach_hand(anchor)

func set_rain(amount:float) -> void:
	if not is_finite(amount):return
	_weather=clampf(amount,.0,1.)
	if assembled:palace.water.set_rain(_weather)

func nearby() -> String:
	return palace.nearest(focus) if assembled else ""

func interact(step:=0) -> bool:
	var target:=nearby()
	if target=="":return false
	if step!=0 and target not in ["mix","flow","shelf"]:return false
	if target=="home":
		reached_return.emit()
		return true
	if target.begins_with("gate"):reached_stop.emit(target.trim_prefix("gate"))
	var accepted:bool=kitchen.use(target,step)
	palace.frame(.0,focus,look_yaw)
	_emit_response()
	return accepted

func _emit_response() -> void:
	if _sent==kitchen.tick:return
	_sent=kitchen.tick
	if kitchen.feedback!="":response.emit(kitchen.feedback,kitchen.sound)

func run_moment(dt:float) -> void:
	if not assembled:return
	var in_reach:=true
	if kitchen.active!="":
		var item:Dictionary=palace.options[kitchen.wanted()]
		in_reach=focus.distance_to(item.position)<=item.radius+.123
	kitchen.advance(dt,in_reach)
	palace.frame(dt,focus,look_yaw)
	_emit_response()

func _physics_process(delta:float) -> void:
	run_moment(delta)
