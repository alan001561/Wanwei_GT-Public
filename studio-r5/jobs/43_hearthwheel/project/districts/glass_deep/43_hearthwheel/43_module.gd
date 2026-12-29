extends Node3D

## 宿主只需实例化 module.tscn。相机、环境、行走主体和本地文件均由独立演示层持有。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Kitchen := preload("res://districts/glass_deep/43_hearthwheel/43_kitchen.gd")
const Ground := preload("res://districts/glass_deep/43_hearthwheel/43_ground.gd")
const Works := preload("res://districts/glass_deep/43_hearthwheel/43_works.gd")
const Art := preload("res://districts/glass_deep/43_hearthwheel/43_art.gd")
const Sound := preload("res://districts/glass_deep/43_hearthwheel/43_soundfield.gd")
const Weather := preload("res://districts/glass_deep/43_hearthwheel/43_weather.gd")
@export var demo_mix := false
var sound := Sound.new()
var weather := Weather.new()
var road := Road.new()
var kitchen := Kitchen.new()
var ground := Ground.new()
var works := Works.new()
var art: Art
var focus := Road.ORIGIN
var darkness := 0.0
var rainfall := 0.0
var low := false
var seconds := 0.0
var running := false
var restore_error := ""
var _built := false

func _ready() -> void:
	art = Art.new()
	art.low = low
	set_notify_transform(true)
	art.set_basis_origin(to_global(Road.ORIGIN))
	ground.architecture(self,road,art)
	works.build(self,road,art)
	ground.barriers(self,road)
	sound.build(self,road,demo_mix)
	weather.build(self)
	_built = true
	for key in Road.PORTS:
		set_gate_open(key,road.limits_open[key])
	set_low_detail(low)
	set_night(darkness)
	works.sync(kitchen.state,0.0,true)
	weather.sync(self,0.0,true)
	sound.sync(kitchen.state,road,focus,rainfall,darkness,0.0,true)
	running = true
	print("43 模块就绪  地坪 %d  作坊 %d  可用母件 %d  外口 %d" % [road.patches.size(),road.shops.size()-1,art.history.size(),ground.gates.size()])

func _physics_process(delta: float) -> void:
	if not running:
		return
	seconds = fposmod(seconds+delta,4096.0)
	var old: String = kitchen.state.work
	kitchen.tick(delta)
	if sound.previous_serial!=kitchen.event_serial:
		sound.event(kitchen,road.stops[old if old!="" else "inn"][0])
	sound.sync(kitchen.state,road,focus,rainfall,darkness,delta)
	works.sync(kitchen.state,delta)
	weather.sync(self,delta)
	art.update_env(darkness,weather.dry,seconds,kitchen.state.speed[0])

func set_focus(p: Vector3) -> void:
	if Road.valid(p):
		focus = p
		if _built:
			works.focus(p)
			ground.gallery.focus(p,low)

func set_night(amount: float) -> void:
	if not is_finite(amount):
		return
	darkness = clampf(amount,0.0,1.0)
	if _built:
		art.update_env(darkness,weather.dry,seconds,kitchen.state.speed[0])
		works.lighting(darkness)

func set_rain(amount: float) -> void:
	if is_finite(amount):
		rainfall = clampf(amount,0.0,1.0)
		if _built:
			weather.sync(self,0.0)
			art.update_env(darkness,weather.dry,seconds,kitchen.state.speed[0])

func set_low_detail(enabled: bool) -> void:
	low = enabled
	if _built:
		art.low = enabled
		for material in [art.surface,art.slate]:
			material.set_shader_parameter("detail",.24 if enabled else 1.0)
		art.air.set_shader_parameter("detail",.37 if enabled else 1.0)
		weather.set_low(enabled)
		works.focus(focus,true)
		ground.gallery.focus(focus,enabled)

func floor_height(p: Vector3) -> float:
	return road.floor_at(p)

func blocked(p: Vector3) -> bool:
	return road.solid(p)

func anchors() -> Array:
	var list := []
	for id in ["Spawn","Return"]:
		list.append({"id":Road.TAG+id,"kind":id.to_lower(),"position":get_node(id).position})
	for id in Road.PORTS:
		list.append({"id":id,"kind":"gate","position":get_node(id).position,"outward":Road.PORTS[id][1],"open":road.limits_open[id]})
	for id in road.stops:
		if id in Road.PORTS or id=="return":
			continue
		var kind := "story" if id in road.notes else ("rest" if id in ground.gallery.alcoves else "work")
		list.append({"id":Road.TAG+id,"kind":kind,"position":road.stops[id][0]})
	return list

func set_gate_open(id: String,enabled: bool) -> void:
	if not Road.PORTS.has(id):
		return
	road.limits_open[id] = enabled
	if _built:
		ground.set_open(id,enabled)
		for node in works.ends[id]:
			node.visible = not enabled

func snapshot() -> Dictionary:
	# 口岸授权属于宿主，不随玩家存档跨项目传递。
	return kitchen.copy()

func restore(state: Dictionary) -> bool:
	if not kitchen.load_checked(state):
		restore_error = kitchen.last_error
		return false
	restore_error = ""
	if _built:
		works.sync(kitchen.state,0.0,true)
		weather.sync(self,0.0,true)
		sound.reset(kitchen.state)
		sound.sync(kitchen.state,road,focus,rainfall,darkness,0,true)
		art.update_env(darkness,rainfall,seconds,kitchen.state.speed[0])
	return true

func nearby(p: Vector3) -> String:
	if not running or blocked(p):
		return ""
	var nearest := ""
	var best := INF
	for key in road.stops:
		if key in Road.PORTS and road.limits_open[key]:
			continue
		var poi: Array = road.stops[key]
		var distance := p.distance_squared_to(poi[0])
		if distance<best and distance<=float(poi[2])*float(poi[2]):
			nearest = key
			best = distance
	return nearest

func can_pull(key: String,p: Vector3) -> bool:
	if not running or not works.lanyards.has(key) or kitchen.state.work!=key:
		return false
	var ring: Vector3 = works.lanyards[key].position
	return (p+Vector3.UP*1.34).distance_squared_to(ring)<=2.07*2.07

func pull_cord(p: Vector3,request: int) -> Dictionary:
	var key := nearby(p)
	if not can_pull(key,p):
		return {"ok":false,"key":"","text":"先到入口抬闸。水力开工后，可就近拉朱环停水或复闸。"}
	var result := kitchen.act("sluice",request)
	result.key = key
	if result.ok:
		result.text = "复闸，等水轮带起原来那一批。" if kitchen.state.sluice else "料闩已收，余力渐歇。再拉朱环复闸，或到对面手作。"
		sound.event(kitchen,works.lanyards[key].position)
		works.sync(kitchen.state,0.0)
	return result

func use_near(p: Vector3,request: int) -> Dictionary:
	var key := nearby(p)
	if key.is_empty():
		return {"ok":false,"key":"","text":"再靠近些，就能看清这道工序。"}
	if key in Road.PORTS:
		sound.play("bell",p+Vector3.UP,-9.0,.75)
		return {"ok":true,"key":key,"text":"此处已收缆，沿原路灯火回栈。","guide":true}
	if key in ground.gallery.alcoves:
		var rest: Array = ground.gallery.alcoves[key]
		sound.play("bell",p+Vector3.UP,-10.4,.8)
		return {"ok":true,"key":key,"text":rest[6],"guide":true,"route":rest[0]}
	var result := kitchen.act(key,request)
	if result.ok and key in ["catch","foot","grind","stone"]:
		weather.burst(road.stops[key][0]+Vector3(signf(road.stops[key][0].x)*1.14,.91,0))
	sound.event(kitchen,road.stops[key][0])
	result.key = key
	works.sync(kitchen.state,0.0)
	return result

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and art!=null and is_inside_tree():
		art.set_basis_origin(to_global(Road.ORIGIN))
	if what == NOTIFICATION_EXIT_TREE and running:
		sound.silence(true)
	if what == NOTIFICATION_PREDELETE and art != null:
		art.detach()
