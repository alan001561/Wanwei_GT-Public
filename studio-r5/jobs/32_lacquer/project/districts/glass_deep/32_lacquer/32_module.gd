extends Node3D

const Chart=preload("core/32_chart.gd")
const Walk=preload("core/32_walk.gd")
const Journey=preload("core/32_journey.gd")
const Gallery=preload("art/32_galleries.gd")
const Basin=preload("art/32_quay.gd")
const Shops=preload("art/32_houses.gd")
const Rig=preload("art/32_suspend.gd")
const Activity=preload("art/32_activity.gd")
const CRAFT=preload("shaders/32_craft.gdshader")
const WATER=preload("shaders/32_canal.gdshader")

signal feedback(message: String, cue: String, revision: int)
signal travel_finished(state: Dictionary)
signal position_changed(island_position: Vector3, boating: bool)

var walk:=Walk.new()
var journey:=Journey.new()
var galleries:=Gallery.new()
var basin:=Basin.new()
var shops:=Shops.new()
var suspension:=Rig.new()
var work:=Activity.new()
var craft:=ShaderMaterial.new()
var deep_slate:=ShaderMaterial.new()
var water:=ShaderMaterial.new()
var lettering:=SystemFont.new()
var fixture_list: Array=[]
var illumination: Array=[]
var host_socket: Marker3D
var district: Node3D
var room: Node3D
var is_low:=false
var darkness:=.18
var current_focus:=Chart.ORIGIN
var last_focus:=Vector3(INF,INF,INF)
var error_report:=""
var active:=false
var route_addresses:=PackedStringArray()
var foot_heading:=0.
var seconds:=0.

func _ready() -> void:
	craft.shader=CRAFT
	craft.resource_name="32_桐纹与层岩"
	deep_slate.shader=CRAFT
	deep_slate.resource_name="deep_slate_01"
	water.shader=WATER
	water.resource_name="32_内渠漆影"
	lettering.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Source Han Sans SC","PingFang SC","Droid Sans Fallback"])
	lettering.resource_name="32_系统中文字族"
	district=get_node("32_Basin")
	room=Node3D.new()
	room.name="32_洞城"
	district.add_child(room)
	galleries.build(district,craft,deep_slate,walk)
	basin.build(room,craft,water,walk)
	shops.build(room,craft,walk,lettering)
	suspension.build(room,craft,walk)
	work.build(room,craft,water,journey,suspension)
	walk.install(district)
	host_socket=Marker3D.new()
	host_socket.name="32_外部角色挂点"
	district.add_child(host_socket)
	for system in [galleries.lights,basin.lamps,shops.lamps,suspension.lamps]:
		fixture_list.append_array(system)
	for i in 7:
		var light:=OmniLight3D.new()
		light.name="32_灯火_%d"%i
		light.shadow_enabled=false
		light.omni_attenuation=1.26
		light.light_specular=.49
		district.add_child(light)
		illumination.append(light)
	for ix in range(40,56):
		for iz in range(88,104):
			route_addresses.append("%d_%d"%[ix,iz])
	active=true
	for id: String in Chart.GATES:
		walk.set_port(id,walk.gate_open[id])
	update_space()
	set_low_detail(is_low)
	set_night(darkness)
	set_focus(current_focus)
	sync_actor()

func _process(dt: float) -> void:
	if not active:
		return
	seconds+=dt
	if room.visible:
		work.update(dt)
		if journey.aboard():
			sync_actor()

func update_space() -> void:
	var center:=to_global(Chart.ORIGIN)
	for shader: ShaderMaterial in [craft,deep_slate,water]:
		shader.set_shader_parameter("basin",center)

func set_focus(p: Vector3) -> void:
	current_focus=p
	if not active or p.distance_squared_to(last_focus)<2.25:
		return
	last_focus=p
	var relative:=p-Chart.ORIGIN
	var dist:=relative.distance_to(Vector3(0,0,-68))
	room.visible=dist<(239. if is_low else 356.)
	galleries.focus(relative,is_low)
	if room.visible:
		shops.focus(relative,is_low)
		for item in basin.details:
			item.visible=not is_low or dist<102.
		suspension.detail.visible=not is_low and dist<142.
		for item in suspension.fixtures:
			item.visible=not is_low or relative.distance_to(item.position)<62.
	refresh_lights(relative)

func refresh_lights(p: Vector3) -> void:
	var ranked: Array=[]
	var limit:=3 if is_low else 7
	for candidate: Array in fixture_list:
		var d:=p.distance_squared_to(candidate[0])
		if d>1490.:
			continue
		var i:=0
		while i<ranked.size() and d>=ranked[i][0]:
			i+=1
		if i<limit:
			ranked.insert(i,[d,candidate])
			if ranked.size()>limit:
				ranked.pop_back()
	for i in illumination.size():
		var light: OmniLight3D=illumination[i]
		light.visible=i<ranked.size()
		if light.visible:
			var item: Array=ranked[i][1]
			light.position=item[0]
			light.light_color=item[1]
			light.omni_range=item[2]
			light.light_energy=(1.15+.69*darkness)*(1. if item[2]>7. else 1.25)

func set_night(amount: float) -> void:
	darkness=clampf(amount,0.,1.)
	if active:
		for shader: ShaderMaterial in [craft,deep_slate,water]:
			shader.set_shader_parameter("night",darkness)
		refresh_lights(current_focus-Chart.ORIGIN)

func set_low_detail(enabled: bool) -> void:
	is_low=enabled
	if not active:
		return
	for shader: ShaderMaterial in [craft,deep_slate,water]:
		shader.set_shader_parameter("reduced",enabled)
	last_focus=Vector3(INF,INF,INF)
	work.low=enabled
	work.refresh()
	work.update(0.)
	set_focus(current_focus)

func floor_height(p: Vector3) -> float:
	if not Chart.contains(p):
		return -INF
	return walk.at_floor(p-Chart.ORIGIN)+Chart.ORIGIN.y

func blocked(p: Vector3) -> bool:
	if not Chart.contains(p):
		return true
	return walk.blocked_local(p-Chart.ORIGIN)

func anchors() -> Array:
	var result: Array=[
		{"id":"32_lacquer.Spawn","position":get_node("Spawn").position,"kind":"spawn"},
		{"id":"32_lacquer.Return","position":get_node("Return").position,"kind":"return"}]
	for id: String in Chart.GATES:
		result.append({"id":id,"position":get_node(id).position,"kind":"gate","normal":Chart.GATES[id][1],"open":walk.gate_open[id]})
	for id: String in journey.locations:
		if Chart.GATES.has(id) or id=="end":
			continue
		result.append({"id":Chart.PREFIX+id,"position":journey.locations[id][0]+Chart.ORIGIN,
			"kind":"story" if id.begins_with("story") else "work","name":journey.locations[id][1]})
	return result

func set_gate_open(id: String,enabled: bool) -> void:
	if not Chart.GATES.has(id):
		return
	walk.set_port(id,enabled)
	if active and not enabled:
		var g: Array=Chart.GATES[id]
		var q: Vector3=journey.pos-g[0]
		if q.dot(g[1])> -10.68 and absf(q.dot(g[2]))<6.5:
			journey.pos=g[0]-g[1]*12.
			sync_actor()

func snapshot() -> Dictionary:
	return journey.pack()

func restore(state: Dictionary) -> void:
	error_report=""
	if not active:
		error_report="32_lacquer 尚未进入场景树"
		return
	if not journey.unpack(state,walk):
		error_report=journey.last_error
		return
	work.last_depot=""
	work.drop=0.
	work.refresh()
	work.update(0.)
	sync_actor()
	set_focus(journey.pos+Chart.ORIGIN)

func bind_actor(actor: Node3D) -> bool:
	if not active or not is_instance_valid(actor) or actor.get_parent()!=null:
		return false
	host_socket.add_child(actor)
	actor.position=Vector3.ZERO
	return true

func set_canal_reflection(view: Texture2D) -> void:
	water.set_shader_parameter("mirror",view)
	water.set_shader_parameter("reflecting",view!=null)

func sync_actor() -> void:
	if journey.aboard():
		host_socket.transform=work.ship.transform*work.socket.transform
	else:
		host_socket.transform=Transform3D(Basis(Vector3.UP,foot_heading),journey.pos)

func move_local(direction: Vector3,dt: float,rate: float) -> void:
	if not active or journey.aboard():
		return
	direction.y=0.
	var length:=direction.length()
	if length>.002:
		foot_heading=lerp_angle(foot_heading,atan2(-direction.x,-direction.z),minf(1.,dt*12.))
		journey.pos=walk.step(journey.pos,direction.limit_length(1.)*rate*dt)
		sync_actor()
		set_focus(journey.pos+Chart.ORIGIN)
		position_changed.emit(journey.pos+Chart.ORIGIN,false)

func pilot(dt: float,drive: float,helm: float,brake: bool) -> void:
	if not journey.aboard(): return
	var previous: int=journey.boat.health
	journey.step_boat(minf(dt,.12),drive,helm,brake)
	if previous!=journey.boat.health:
		work.refresh()
		work.action("impact",journey.pos)
		feedback.emit(journey.notice,"impact",journey.revision)
	work.update(0.)
	sync_actor()
	set_focus(journey.pos+Chart.ORIGIN)
	position_changed.emit(journey.pos+Chart.ORIGIN,true)

func interact(id: String,alternate: bool=false,revision: int=-1) -> bool:
	var key:=id.trim_prefix(Chart.PREFIX)
	if Chart.GATES.has(key) and walk.gate_open[key]:
		return false
	var previous: Vector3=journey.pos
	if key=="slip" and work.drop>.05:
		feedback.emit("绞盘尚未停稳。","soft",journey.revision)
		return false
	var valid:=journey.act(key,alternate,journey.revision if revision<0 else revision)
	if valid:
		work.refresh()
		work.action(journey.sound,previous)
		work.update(0.)
		sync_actor()
		set_focus(journey.pos+Chart.ORIGIN)
		position_changed.emit(journey.pos+Chart.ORIGIN,journey.aboard())
		if key=="end" and not alternate:
			travel_finished.emit(snapshot())
	feedback.emit(journey.notice,journey.sound,journey.revision)
	return valid
