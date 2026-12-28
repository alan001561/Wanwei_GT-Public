extends Node3D
## 对外只用岛内米。宿主保持本节点局部变换为单位矩阵。演示的相机、输入、存盘不在这里。
const R = preload("22_routes.gd")
const W = preload("22_walkway.gd")
const C = preload("22_craft.gd")
const H = preload("22_hollows.gd")
const City = preload("22_city.gd")
const Lift = preload("22_lift.gd")
const Sound = preload("22_audio.gd")
const Trace = preload("22_traces.gd")
const OWNER := "22_bellarch"
const BOX := "22_bellarch/meal_01"
const CARGO := ["码头","手提","挂钩","席间"]
const POSES := ["捧起餐箱","挂好餐箱","接过热饭","摆上共桌","解开锁钩"]

signal feedback(text: String)
signal seated
signal at_return
signal return_guidance(id: String)

var region: Node3D
var floors: W
var book: C
var city: City
var tunnels: H
var lift: Lift
var audio: Sound
var effects: Trace
var focus := R.ZERO
var aim := Vector3.RIGHT
var night := .16
var low := false
var now := 0.0
var box: Node3D
var holder := "码头"
var hot := false
var warmup := 0.0
var seat_count := 0
var marks: Array = []
var revision := 0
var last_error := ""
var last_event := ""
var active_wayback := ""
var elapsed_sound := 0.0
var last_boat_z := -10.0
var manual_step := false
var palm: Node3D
var boot_usec := 0

func _ready() -> void:
	var start := Time.get_ticks_usec()
	process_physics_priority = -32
	region = get_node("22_悬栈")
	floors = W.new()
	book = C.new()
	city = City.new(region,book,floors)
	tunnels = H.new(region,book,floors)
	lift = Lift.new(region,book)
	box = book.mount(region,"三层提食",R.RACK+Vector3.UP*.84,1.0,0.0,113)
	box.name = "22_唯一餐箱"
	audio = Sound.new(region)
	effects = Trace.new(region,book,box,city.tableware)
	lift.sound.connect(_chime)
	lift.arrived.connect(_landed)
	set_night(night)
	_reconcile()
	boot_usec = Time.get_ticks_usec()-start

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	if tunnels:
		tunnels.focus(p,low)
		if holder=="手提":
			_place_box()

func set_night(amount: float) -> void:
	night = clampf(amount,0.0,1.0)
	if book:
		book.mat.set_shader_parameter("dusk",night)
		for light in book.local_lamps:
			light.light_energy = 1.23+1.02*night

func set_low_detail(enabled: bool) -> void:
	low = enabled
	if book:
		book.low(enabled)
		tunnels.low_detail(enabled,focus)
	if effects:
		effects.stream.visible = hot and not enabled
		for plume in effects.communal:
			plume.visible = not enabled

func floor_height(p: Vector3) -> float:
	if not floors or not p.is_finite():
		return -INF
	var local := p-R.ZERO
	if not R.inside(p):
		# 正向边口只提供精确剖面采样。边界上的站位仍归外侧。
		for key in R.PORTS:
			var port: Array = R.PORTS[key]
			var d: Vector3 = p-port[0]
			if d.dot(port[1])==0.0 and absf(d.y)<=1.15 and absf(d.dot(port[1].cross(Vector3.UP)))<=6:
				return port[0].y
		return -INF
	var level := floors.height(local)
	if absf(local.x-R.PIER.x)<=3.551 and absf(local.z-R.PIER.z)<=3.551:
		var h := lift.center_y
		if h<=local.y+1.15 and h>=local.y-4.25 and absf(local.y-h)<absf(local.y-level):
			level = h
	return level+R.ZERO.y if is_finite(level) else -INF

func blocked(p: Vector3) -> bool:
	if not R.inside(p) or not is_finite(floor_height(p)):
		return true
	var local := p-R.ZERO
	if tunnels.stopped(local) or lift.blocked(local):
		return true
	if holder=="挂钩" and lift.load_overlap(local):
		return true
	return floors.obstructed(local)

func anchors() -> Array:
	var result: Array = []
	for label in ["Spawn","Return"]:
		result.append({"id":OWNER+"/"+label,"position":get_node(label).position,"kind":label.to_lower()})
	for id in R.PORTS:
		result.append({"id":id,"position":get_node(id).position,"kind":"gate","direction":R.PORTS[id][1]})
	for i in 4:
		result.append({"id":OWNER+"/stop_"+str(i+1),"position":R.ZERO+R.PIER+Vector3.UP*R.STATIONS[i],"kind":"lift"})
	for i in R.HOUSES.size():
		result.append({"id":OWNER+"/store_"+str(i+1),"position":R.ZERO+R.HOUSES[i][0],"kind":"store"})
	result.append({"id":OWNER+"/rack","position":R.ZERO+R.RACK,"kind":"pick"})
	result.append({"id":OWNER+"/meal","position":R.ZERO+R.TABLE,"kind":"meal"})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if tunnels and R.PORTS.has(id):
		tunnels.open(id,enabled)
		if enabled and active_wayback==id:
			active_wayback = ""

func snapshot() -> Dictionary:
	return {"owner":OWNER,"revision":revision,"schema":5,"time":now,"lift":lift.state(),
		"meal":{"id":BOX,"held_by":holder,"hot":hot,"heating":warmup,"seated":seat_count},
		"feet":[focus.x,focus.y,focus.z],"marks":marks.duplicate(),"dusk":night,
		"event":last_event,"wayback":active_wayback}

static func _num(x: Variant) -> bool:
	return (x is float or x is int) and is_finite(float(x))

static func check_state(value: Dictionary) -> String:
	for key in ["owner","revision","schema","time","lift","meal","feet","marks","dusk","event","wayback"]:
		if not value.has(key):
			return "缺字段 "+key
	if value.owner!=OWNER or value.schema!=5:
		return "档案归属或版本不符"
	for key in ["time","revision","dusk"]:
		if not _num(value[key]) or value[key]<0:
			return "数值异常 "+key
	if value.dusk>1 or value.revision!=floorf(value.revision) or not value.event is String:
		return "进度越界"
	if not value.wayback is String or (value.wayback!="" and not R.PORTS.has(value.wayback)):
		return "返程口异常"
	if not value.marks is Array or value.marks.size()>12:
		return "近景记录异常"
	var seen := {}
	for n in value.marks:
		if not _num(n) or n<0 or n>=12 or n!=floorf(n) or seen.has(int(n)):
			return "近景编号错误"
		seen[int(n)] = true
	if not value.feet is Array or value.feet.size()!=3:
		return "脚点数组缺失"
	for x in value.feet:
		if not _num(x):
			return "脚点非数"
	if not R.inside(Vector3(value.feet[0],value.feet[1],value.feet[2])):
		return "脚点越界"
	if not value.lift is Dictionary or not value.meal is Dictionary:
		return "升降台或餐箱损坏"
	var lift_data: Dictionary = value.lift
	var meal: Dictionary = value.meal
	for n in ["height","speed","target","prelude"]:
		if not lift_data.has(n):
			return "缺字段 lift."+n
		if not _num(lift_data[n]):
			return "数值异常 lift."+n
	if lift_data.height< -12 or lift_data.height>24 or absf(lift_data.speed)>Lift.MAX_SPEED+.001 or lift_data.prelude<0 or lift_data.prelude>.4:
		return "升降行程越界"
	if lift_data.target<0 or lift_data.target>6 or lift_data.target!=floorf(lift_data.target):
		return "升降目标越界"
	for n in ["id","held_by","hot","heating","seated"]:
		if not meal.has(n):
			return "缺字段 meal."+n
	if meal.id!=BOX or not meal.held_by in CARGO or not meal.hot is bool or not _num(meal.heating) or not _num(meal.seated):
		return "餐箱标识或类型异常"
	if meal.heating<0 or meal.heating>1.0 or (meal.hot and meal.held_by=="码头") or meal.seated!=(1 if meal.held_by=="席间" else 0):
		return "餐箱不能重复交付"
	if meal.held_by=="席间" and not meal.hot:
		return "冷饭不可入席"
	return ""

func restore(state: Dictionary) -> bool:
	last_error = check_state(state)
	if last_error!="":
		return false
	revision = int(state.revision)
	last_event = state.event
	active_wayback = state.wayback
	holder = state.meal.held_by
	hot = state.meal.hot
	warmup = state.meal.heating
	seat_count = int(state.meal.seated)
	now = state.time
	marks = []
	for n in state.marks:
		marks.append(int(n))
	lift.load_state(state.lift)
	set_night(state.dusk)
	var feet := Vector3(state.feet[0],state.feet[1],state.feet[2])
	if blocked(feet):
		last_error = "脚点已封闭，回到入口安全坪"
		feet = R.ZERO
	set_focus(feet)
	city.update(now)
	last_boat_z = city.hull.position.z
	_reconcile()
	return true

func bind_carry_socket(node: Node3D) -> void:
	palm = node
	_place_box()

func _place_box() -> void:
	match holder:
		"码头":
			box.position = R.RACK+Vector3.UP*.84
			box.rotation = Vector3.ZERO
		"手提":
			if is_instance_valid(palm):
				box.global_transform = palm.global_transform.translated_local(Vector3.DOWN*.78)
			else:
				var side := aim.cross(Vector3.UP)
				box.position = focus-R.ZERO+side*.525+aim*.195+Vector3.UP*(.43+.024*sin(5*now))
				box.rotation = Vector3(.041*sin(now*4),atan2(aim.x,aim.z),.046*cos(now*3.4))
		"挂钩":
			box.position = R.PIER+Lift.HOOK+Vector3.UP*(lift.center_y+.013)
			box.rotation = Vector3(0,0,clampf(-lift.speed*.004,-.019,.019))
		"席间":
			box.position = R.TABLE+Vector3(1.991,.86,0)
			box.rotation = Vector3.ZERO

func _reconcile() -> void:
	_place_box()
	lift.load_hit.disabled = holder!="挂钩"
	city.tableware.visible = holder=="席间"
	book.mat.set_shader_parameter("feast",holder=="席间")
	effects.stream.visible = hot and not low

func _chime(key: String) -> void:
	audio.cue(key,R.PIER+Vector3.UP*(lift.center_y+1.72))

func _landed(slot: int) -> void:
	feedback.emit(("到站  ·  "+R.TITLES[slot/2]) if slot%2==0 else "半层接人  ·  东侧下台可走外梯")

func call_stop(n: int, p: Vector3) -> bool:
	var local := p-R.ZERO
	if n<0 or n>3 or (not lift.holds(local) and lift.nearest_landing(local)<0):
		return false
	return lift.request(n*2)

func transfer(p: Vector3) -> bool:
	var local := p-R.ZERO
	if lift.holds(local):
		return lift.request_mid(holder=="挂钩")
	var k := lift.nearest_landing(local)
	return k>=0 and lift.request(k)

func closest_story(p: Vector3) -> int:
	var nearest := -1
	var distance := 4.75
	for i in city.birds.size():
		var d := p.distance_to(R.ZERO+city.birds[i][0])
		if d<distance:
			nearest = i
			distance = d
	return nearest

func read_story(p: Vector3) -> String:
	var n := closest_story(p)
	if n<0:
		return ""
	if not marks.has(n):
		marks.append(n)
	return city.birds[n][1]+"　"+city.birds[n][2]

func gate_by(p: Vector3) -> String:
	for id in R.PORTS:
		var gate: Vector3 = R.PORTS[id][0]-10*R.PORTS[id][1]
		if p.distance_to(gate)<7.24 and not tunnels.activated[id]:
			return id
	return ""

func action(p: Vector3) -> String:
	var local := p-R.ZERO
	if gate_by(p)!="":
		return "循标返程"
	if p.distance_to($Return.position)<2.36:
		return "归铃存退"
	if holder=="码头" and local.distance_to(R.RACK)<3.18:
		return "捧起餐箱"
	if holder=="手提" and hot and local.distance_to(R.TABLE)<3.78:
		return "摆上共桌"
	if lift.holds(local,.43):
		if holder=="手提" and not hot and lift.station()==0:
			return "挂好餐箱" if lift.at_hook(local) else ""
		if holder=="挂钩" and hot and lift.station()==2:
			return "接过热饭" if lift.at_hook(local) else ""
		if holder=="挂钩" and not hot and lift.station()==0:
			return "随箱上楼"
		if lift.dock()%2==1:
			return "临停下台"
		return "选层"
	var floor_num := lift.nearest_landing(local)
	if floor_num>=0 and lift.dock()!=floor_num:
		return "唤台"
	if closest_story(p)>=0:
		return "看一看"
	return ""

func act(kind: String, p: Vector3, event := "") -> bool:
	if event!="" and event==last_event:
		return false
	var local := p-R.ZERO
	if kind=="解开锁钩":
		if holder!="挂钩" or not lift.holds(local,.42) or lift.dock()<0 or lift.prelude>0:
			return false
		holder = "手提"
		warmup = 1.0 if hot else 0.0
	else:
		if kind!=action(p):
			return false
		match kind:
			"捧起餐箱": holder = "手提"
			"挂好餐箱":
				holder = "挂钩"
			"随箱上楼": return call_stop(2,p)
			"接过热饭": holder = "手提"
			"摆上共桌":
				holder = "席间"
				seat_count = 1
			"唤台": return lift.request(lift.nearest_landing(local))
			"看一看":
				feedback.emit(read_story(p))
				return true
			"循标返程":
				active_wayback = gate_by(p)
				return_guidance.emit(active_wayback)
				return true
			"归铃存退":
				at_return.emit()
				return true
			_: return false
	revision += 1
	last_event = event if event!="" else (OWNER+"/change_"+str(revision))
	set_focus(p)
	_reconcile()
	effects.burst(box.position+Vector3.UP*.79)
	audio.cue("开席" if holder=="席间" else "扣箱",box.position)
	if holder=="席间":
		seated.emit()
		feedback.emit("铃止饭香  ·  六碗梅子饭齐了，夜班驳夫有了热席。")
	else:
		feedback.emit(kind)
	return true

func advance(dt: float) -> void:
	now += dt
	var feet := focus-R.ZERO
	lift.tick(dt,holder=="挂钩",feet)
	if holder=="挂钩" and not hot:
		if lift.station()==2 and lift.prelude<=0:
			warmup = minf(1.0,warmup+dt*.88)
			if warmup>=1.0:
				hot = true
				feedback.emit("热笼开了  ·  接过梅子饭，沿外梯回桥街")
				audio.cue("扣箱",box.position)
				effects.burst(box.position+Vector3.UP*.66)
		else:
			warmup = 0.0
	city.update(now)
	if city.hull.position.z*last_boat_z<0 and feet.length()<87:
		audio.cue("过驳",city.hull.position+Vector3.UP*3.3,2.2)
	last_boat_z = city.hull.position.z
	_place_box()
	book.mat.set_shader_parameter("tide",fposmod(now,16384.0))
	effects.tick(dt,now,feet,city.hull.position,hot,low)
	audio.move(feet,lift.deck.position+R.PIER,lift.speed,night,holder=="席间")

func _physics_process(delta: float) -> void:
	if not manual_step:
		advance(delta)
