extends Node3D

const Slots = preload("45_slots.gd")
const Voice = preload("45_sound.gd")
const Sample = preload("45_sample.gd")
const Compass = preload("45_compass.gd")
const Service = preload("res://districts/glass_deep/45_banquetware/45_service.gd")
const HOME := Vector3(8192,-228,-8192)
const LABEL := {"board":"切葱案","hearth":"听汤灶","plate":"青花台","table":"长桌第一席","return":"双灯归处"}
const KEYS := [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SHIFT, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
@onready var yard = $District
@onready var service = $District.service
@onready var walker: CharacterBody3D = $'45_Walker'
@onready var eye: Camera3D = $'45_View'
@onready var hud = $'45_DemoOnly/45_Hud'
@onready var sky: WorldEnvironment = $'45_LocalAir'
@onready var beam: DirectionalLight3D = $'45_Shaft'
var isolate := false
var slots
var sound
var controls := {}
var axes := {}
var finger_move := -1
var finger_look := -1
var touch_walk := Vector2.ZERO
var dragging := false
var yaw := 0.
var tilt := -.216
var inspect := false
var finished := false
var close_yaw := 0.
var close_tilt := .728
var zoom := .389
var camera_motion := 0.
var travel := 0.
var lock_inputs := false
var host_actor: Node3D
var host_hands: Node3D
var current_point := ""
var compass=Compass.new()
var recent_good:=HOME
var rescues:=0
var auto_bearing:=false
var map_open:=false
var map_zoom:=0
var local_gate:=""
var step_distance:=0.
var gate_visits:=0
var last_position:=HOME
var hub:=-1
var lamp_finger:=-1
var drizzle
var reverse_light := false
var save_error := ""
var sampler = Sample.new()
var capture_mode := false

func _ready():
	capture_mode = "--capture" in OS.get_cmdline_user_args()
	isolate = isolate or "--dry" in OS.get_cmdline_user_args() or capture_mode
	if slots == null:
		slots = Slots.new(isolate)
	sound = Voice.new()
	sound.name = "45_Sound"
	add_child(sound)
	sound.index_water(yard.yard)
	hud.mixer=sound
	yard.feedback.connect(_cue)
	compass.build(yard.routes,service)
	hud.setup(yard.yard,compass,service)
	drizzle=preload("45_rain.gd").new()
	drizzle.name="45_Weather"
	add_child(drizzle)
	drizzle.build(yard)
	hud.touch = DisplayServer.is_touchscreen_available()
	# 每个独立实例有自己的日夜与雾色。
	sky.environment = sky.environment.duplicate()
	if not restore_trip():
		hud.message("一碗清汤，替晚到的人留一盏灯" if slots.report.is_empty() else "旧档不可用，先从小院出发")
	walker.floor_snap_length = .24
	hub=local_kitchen()
	_update_light()
	_camera(.016, true)
	_carry()
	_guide()
	print("45 | 独立六灶已就绪，入口 ", walker.position, "，档位 ", "简" if yard.low else "精",
		  "，隔离测试 " if isolate else "，本地试玩 ", "｜", Engine.get_version_info().string)

func _cue(kind: String, message: String):
	sound.cue(kind)
	if kind == "ready":
		hud.message(message)
		if not inspect and service.stage in [Service.Stage.CHOPPED, Service.Stage.BOILED]:
			camera_motion = .23
	elif kind=="table":
		sound.banquet(service.banquet.size())

## 宿主可以注入已获同意的现有角色和手部锚，不加载其他项目，不生成演员。
## 角色由调用方拥有，本演示既不换父节点也不释放它。
func bind_actor(actor: Node3D, hands: Node3D = null):
	host_actor = actor
	host_hands = hands
	_camera(.016,true)

func _process(delta: float):
	if lock_inputs:
		return
	_camera(delta)
	_carry()
	_guide()
	drizzle.weather(walker.position-HOME,delta,yard.rain,yard.low)
	sound.place(walker.position-HOME,yard.rain,hub,drizzle.covered,delta)
	if capture_mode and sampler.sampling:
		sampler.sample_frame(self)

func _physics_process(delta: float):
	if lock_inputs:
		return
	var dir := Vector2.ZERO
	if not finished and not hud.help and not inspect and not map_open and service.action == "":
		dir = Vector2(_held(KEY_D)-_held(KEY_A),_held(KEY_S)-_held(KEY_W))
		dir += _stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y) + touch_walk
		dir = dir.limit_length(1.)
	var limit:=INF
	if auto_bearing and not inspect and not map_open:
		compass.update(walker.position-HOME)
		var aim: Vector3=compass.next-(walker.position-HOME)
		var left:=Vector2(aim.x,aim.z).length()
		if left>.115:
			yaw=atan2(-aim.x,-aim.z)
		if dir.y<-.1 and absf(dir.x)<.14:
			# 循灯只辅助前推。从当前步速按刹车距离收步，不改自由行走或倒退。
			if not compass.pivot:
				limit=minf(maxf(0.,left-.086)*4.7,sqrt(24.*maxf(0.,left-.09)))
				if left<.115:
					limit=0.
			elif left<1.8 and compass.bend()<.818:
				limit=sqrt(23.*maxf(.054,left-.114))
	if not finished and not hud.help and not map_open:
		var turn := Vector2(_held(KEY_RIGHT)-_held(KEY_LEFT),_held(KEY_DOWN)-_held(KEY_UP))
		turn += _stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		_look(turn * delta * 2.17)
	var speed := 5.23 if controls.has(KEY_SHIFT) or bool(controls.get("run",false)) else 3.36
	speed=minf(speed,limit)
	var v := Basis(Vector3.UP,yaw) * Vector3(dir.x,0,dir.y) * speed
	var start := walker.position
	var current := Vector3(walker.velocity.x,0.,walker.velocity.z).move_toward(v,(31.2 if dir.is_zero_approx() else 17.2)*delta)
	walker.velocity.x = current.x
	walker.velocity.z = current.z
	walker.velocity.y = -0.45 if walker.is_on_floor() else maxf(-11.,walker.velocity.y-18.*delta)
	walker.move_and_slide()
	# 无地面时只回到最近的本侧落点。紧贴边口不能越过冻结边界。
	var floor_y: float=yard.floor_height(walker.position)
	if floor_y==-INF or not walker.position.is_finite() or walker.position.y<floor_y-.24:
		walker.position=recent_good
		walker.velocity=Vector3.ZERO
		rescues+=1
		_clear_inputs()
		compass.last_tag=""
		hud.message("脚下已到尽头，退回上一个稳妥落点")
		return
	if walker.is_on_floor() and not yard.blocked(walker.position):
		recent_good=walker.position
	var advance := walker.position-start
	var pace := Vector2(advance.x,advance.z).length()
	travel += pace
	step_distance+=pace
	if step_distance>=.89 and walker.is_on_floor():
		step_distance=0.
		sound.step(walker.position.y>HOME.y+20.,yard.rain>.1)
	if is_instance_valid(host_actor):
		host_actor.global_position = walker.global_position
		host_actor.global_rotation.y = yaw
	yard.set_focus(walker.position)
	current_point = yard.nearby(walker.position)
	if last_position.distance_squared_to(walker.position)>1. or hub==-1 and last_position==HOME:
		last_position=walker.position
		hub=local_kitchen()
	if not local_gate.is_empty():
		var center: Vector3=yard.get_node(local_gate).position
		if center.distance_to(walker.position)>18.:
			yard.set_gate_open(local_gate,false)
			local_gate=""
			recent_good=walker.position
			hud.message("端屏已合上，柿灯指向归处",1.66)

func local_kitchen() -> int:
	var here:=walker.position-HOME
	for n in yard.yard.kitchens.size():
		var c: Vector3 = yard.art.vec(yard.yard.kitchens[n].hub_pos)
		if absf(here.x-c.x)<14.95 and absf(here.y-c.y)<.3 and here.z>c.z-25. and here.z<c.z+11.:
			return n
	return -1

func _held(k: int) -> float:
	return 1. if controls.has(k) else 0.

func _stick(x: int,y: int) -> Vector2:
	var v := Vector2(axes.get(x,0.),axes.get(y,0.))
	if v.length()<.189:
		return Vector2.ZERO
	return v.normalized() * remap(minf(v.length(),1.),.189,1.,0.,1.)

func _look(t: Vector2):
	if t.is_zero_approx() or finished or map_open or hud.help:
		return
	if inspect:
		close_yaw = wrapf(close_yaw-t.x,-PI,PI)
		close_tilt = clampf(close_tilt+t.y,.23,1.35)
	else:
		yaw = wrapf(yaw-t.x,-PI,PI)
		tilt = clampf(tilt-t.y,-1.27,1.03)

func _camera(delta: float, immediate := false):
	var head := walker.global_position + Vector3.UP*1.513
	var pose := Transform3D(Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,tilt),head)
	var angle := 65.
	if is_instance_valid(host_actor):
		var boom := pose.basis * Vector3(.357,.296,2.74)
		var query := PhysicsRayQueryParameters3D.create(head, head+boom, 1, [walker.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		pose.origin += boom if hit.is_empty() else boom.normalized()*maxf(.08,head.distance_to(hit.position)-.175)
	if inspect:
		var target: Vector3 = service.bowl.global_position + Vector3.UP*.059
		var offset := Basis(Vector3.UP,close_yaw) * Vector3(0,sin(close_tilt),cos(close_tilt)) * zoom
		pose = Transform3D(Basis.IDENTITY,target+offset).looking_at(target)
		angle = 41.
	elif service.action in ["chop","boil","pour"]:
		var mark: Vector3 = {"chop":service.chop,"boil":service.heat,"pour":service.placement}[service.action]
		var target := HOME + mark + Vector3.UP*.083
		var k: String={"chop":"board","boil":"hearth","pour":"plate"}[service.action]
		pose = Transform3D(Basis.IDENTITY,target+Vector3(.06,.466,.621).rotated(Vector3.UP,service.angles[k])).looking_at(target)
		angle = 43.
		camera_motion = .26
	if camera_motion > 0. and not immediate:
		var w := 1.-exp(-19.*delta)
		eye.global_transform = eye.global_transform.interpolate_with(pose,w)
		eye.fov = lerpf(eye.fov,angle,w)
		camera_motion -= delta
	else:
		eye.global_transform = pose
		eye.fov = angle

func _carry():
	var rotation := Basis(Vector3.UP,yaw)
	var p := walker.position - HOME + rotation*Vector3(.064,1.243,-.478)
	var pose := Transform3D(rotation,p)
	if is_instance_valid(host_hands):
		pose.origin = yard.court.to_local(host_hands.global_position)
	service.set_carrier(pose)

func waypoint() -> Vector3:
	compass.update(walker.position-HOME)
	return compass.next+HOME

func _aim():
	compass.update(walker.position-HOME,true)
	var dest := waypoint()
	var diff := dest - walker.position
	if diff.length() > .88:
		yaw = atan2(-diff.x,-diff.z)
		tilt = -.217
		camera_motion = .36
	else:
		yaw = service.angles.get(yard.nearby(walker.position),0.)
		tilt = -.461
		camera_motion = .21

func _guide():
	var next: String = Service.NEXT[service.stage]
	var dest := waypoint()
	var turning: bool = compass.pivot
	var space := dest - walker.position
	var info: Array = yard.point_info(walker.position)
	var id: String = "" if info.is_empty() else info[0]
	current_point = id
	hud.inspect = inspect
	hud.finished = finished
	hud.brief = not service.banquet.is_empty()
	hud.map_open=map_open
	hud.zoom=map_zoom
	hud.foot=walker.position-HOME
	hud.orientation=yaw
	hud.kitchen=hub
	var interact := "动手" if hud.touch else ("A" if hud.pad else "E")
	var examine := "近看" if hud.touch else ("Y" if hud.pad else "F")
	if inspect:
		hud.title = service.dish().name+"   /   " + ("热气未散" if service.hot() else "凉透")
		hud.objective = "少了一口，给下个来客留些" if service.eaten else (service.dish().say if service.hot() else service.dish().cold)
		hud.verb = examine + "  返回" if service.eaten else interact + "  尝一口     " + examine + "  返回"
		hud.footer = "右摇杆转动  ·  B 返回" if hud.pad else "按住右键转动  ·  滚轮推近  ·  Esc 返回"
		return
	hud.title = service.kitchen().full_name+"  ·  "+service.dish().name
	hud.objective = service.objective()
	if compass.choice or compass.story>=0:
		hud.title=compass.title+"   /   %.0f 米"%compass.remaining
		hud.objective="循灯行走，沿原路也能返回" if compass.remaining>2.3 else "已经到达，收下路标或继续探索"
	elif hub>=0 and hub!=service.kitchen_index and service.switchable():
		hud.title=yard.yard.kitchens[hub].full_name+"  ·  四道家常"
		hud.objective="走到案前备料，或先选一道菜"
	hud.verb = ""
	hud.footer = "左杆行走  ·  右肩循灯  ·  左肩换菜  ·  选择键舆图  ·  A 动手" if hud.pad else "WASD 行走   ·   右键环顾   ·   H 循灯   ·   J 舆图   ·   Q 换菜   ·   E 动手   ·   F 近看"
	hud.at_target = compass.remaining<1.02 or not service.action.is_empty()
	if not service.action.is_empty():
		hud.verb = service.verb()
	elif id.is_empty() and _at_kitchen_sign():
		hud.verb=interact+"  循灯去备料案"
	elif id == "return":
		hud.verb = interact + "  保存并结束旅程"
	elif id.begins_with("story"):
		hud.verb = interact+"  "+yard.yard.stories[id.trim_prefix("story_").to_int()].title
	elif id in yard.SEAMS:
		hud.verb=interact+("  回望归途" if yard.gate_open[id] else "  解除端屏")
	elif id.begins_with("rest_"):
		hud.verb=interact+"  听驿亭的旧话"
	elif id=="board" and service.switchable():
		hud.verb = interact+"  "+(service.verb() if info[2]==service.kitchen_index and not service.served() else "在此选菜")
	elif id == next and info[2]==service.kitchen_index and (id!="table" or info[3]==service.index):
		hud.verb = interact + "  " + service.verb()
	if service.can_view(info):
		hud.verb += ("     " if hud.verb else "")+examine+"  近看"
	var relative := Basis(Vector3.UP,-yaw)*space
	var c: Vector2 = hud.size*.5
	var ndir := Vector2(relative.x,relative.z).normalized()
	var proj: Vector2 = c + Vector2(ndir.x*c.x*.61,ndir.y*c.y*.47)
	if not eye.is_position_behind(dest):
		var mark := eye.unproject_position(dest+Vector3.UP*1.24)
		proj.x = clampf(mark.x,132,hud.size.x-144.)
		proj.y = clampf(mark.y,194,hud.size.y-218.)
		if proj.distance_to(c)<122:
			proj.y = c.y-133
	hud.target = proj
	hud.bearing = ndir.angle()
	hud.label_line = "%s  %.1f 米" % ["前方转折" if turning else compass.title,space.length()]

func _update_light():
	var n: float = yard.night
	var r: float = yard.rain
	var env := sky.environment
	beam.rotation_degrees = Vector3(-48+26*n,147 if reverse_light else -33,-10)
	beam.light_color = Color("ffe1b8").lerp(Color("ffac6d"),n)
	beam.light_energy = (1.08-.52*n)*(1.-.47*r)
	beam.shadow_enabled = not yard.low
	env.ambient_light_energy = .63-.19*n
	env.ambient_light_color = Color("c3d6d8").lerp(Color("7d99ca"),n)
	env.background_color = Color("416169").lerp(Color("1d364a"),n)
	env.fog_light_color = Color("749995").lerp(Color("465d75"),n)
	env.fog_density = .00226+r*.0022

func _examine():
	if finished:
		return
	if inspect:
		if service.action == "taste":
			hud.message("这一口先尝完",1.1)
			return
		inspect = false
		camera_motion = .28
		_clear_inputs()
		return
	var info: Array=yard.point_info(walker.position)
	if not service.can_view(info):
		hud.message("等菜装好，在瓷台或合席桌边近看")
		return
	if info[0]=="table":
		service.choose(info[3])
	inspect = true
	close_yaw = 0. if info[0]=="table" else service.angles.plate
	close_tilt = .728
	zoom = .389 if service.index<2 else clampf(float(yard.art.menus.vessels[int(service.dish().vessel)][1])*3.32,.39,.635)
	camera_motion = .28
	hud.fade = 0.
	_clear_inputs()

func _at_kitchen_sign()->bool:
	if compass.choice<1 or compass.choice>6 or compass.remaining>2.3 or not service.switchable():
		return false
	var k:=local_kitchen()
	return k==compass.choice-1 and not service.is_seated(service.next_unserved(k))

func _interact():
	if finished:
		finished = false
		yard.set_process(true)
		_clear_inputs()
		return
	if hud.help:
		hud.help = false
		return
	var at: String = yard.nearby(walker.position)
	if inspect:
		var words: String = service.taste(at)
		if words.begins_with("夹起"):
			sound.cue("taste")
		hud.message(words)
	elif at.is_empty() and _at_kitchen_sign():
		var k:=local_kitchen()
		_change_course(service.next_unserved(k)%4)
		_aim()
	elif at in yard.SEAMS:
		if not yard.gate_open[at]:
			yard.set_gate_open(at,true)
			local_gate=at
			gate_visits|=1<<yard.SEAMS.find(at)
			hud.message("端屏已开，本侧还有十米。循灯可原路返回。",4.)
		else:
			hud.message("来时的灯还亮着，回双灯归处吧")
			compass.select(14)
			_aim()
		compass.select(14)
		sound.cue("gate")
	elif at == "return":
		if save_trip():
			finished = true
			yard.set_process(false)
			_clear_inputs()
		else:
			hud.message("存档未成功，仍停在原地")
	else:
		var previous: String = service.action
		var old_stage: int=service.stage
		if at=="board" and service.served() and local_kitchen()==service.kitchen_index:
			hud.message("这一席已留灯，换一道菜再开火")
			return
		var note: String = yard.use_at(walker.position)
		if at.begins_with("story_"):
			sound.cue("story")
			if compass.story>=0:
				compass.clear()
		if old_stage!=service.stage or previous!=service.action:
			compass.clear()
		if previous.is_empty() and not service.action.is_empty():
			_clear_inputs()
			camera_motion = .26
		hud.message(note)
	_guide()

func _change_course(n: int):
	if inspect or finished or not service.switchable():
		hud.message("先把手上这一道端到席上")
		return
	var k:=local_kitchen()
	if k<0:
		hud.message("到任一厨房的院里再选菜")
		return
	var chosen: int=k*4+n if n>=0 else (service.next_unserved(k) if k!=service.kitchen_index else k*4+(service.index+1)%4)
	if service.choose(chosen):
		compass.clear()
		_guide()
		hud.message(service.dish().name+" · "+service.vessel()+"  "+("已入席" if service.served() else service.FIRE[service.method]))
		sound.cue("choose")

func _map(flag: bool):
	map_open=flag
	hud.hits.clear()
	_clear_inputs()
	hud.help=false
	_guide()
	hud.queue_redraw()

func _map_key(k:int):
	match k:
		KEY_ESCAPE,KEY_J,KEY_TAB: _map(false)
		KEY_E,KEY_ENTER,KEY_H,KEY_SPACE:
			_map(false)
			_aim()
		KEY_A,KEY_LEFT,KEY_UP: compass.select(compass.choice-1)
		KEY_D,KEY_RIGHT,KEY_DOWN: compass.select(compass.choice+1)
		KEY_HOME: compass.select(14)
		KEY_R: compass.first_unread()
		KEY_F,KEY_EQUAL,KEY_PLUS: map_zoom=(map_zoom+1)%4
		KEY_MINUS: map_zoom=posmod(map_zoom-1,4)
	_guide()
	hud.hits.clear()
	hud.queue_redraw()

func save_trip() -> bool:
	var foot := walker.position
	foot.y = yard.floor_height(foot)
	var opts:Dictionary=sound.volume.duplicate()
	opts.merge({"muted":sound.muted,"contrast":hud.contrast,"tilt":tilt,
			"choice":compass.choice,"story":compass.story,"zoom":map_zoom,"reverse":reverse_light})
	var ok: bool = slots.write(yard,foot,yaw,opts)
	save_error = " / ".join(slots.report) if not ok else ""
	hud.message("本趟已存" if ok else save_error)
	return ok

func restore_trip() -> bool:
	var data: Dictionary = slots.read(yard)
	if data.is_empty():
		return false
	_clear_inputs()
	map_open=false
	hud.help=false
	compass.clear()
	for sid in yard.SEAMS:
		yard.set_gate_open(sid,false)
	local_gate=""
	inspect = false
	finished = false
	yard.set_process(true)
	yard.restore(data.trip)
	if not yard.last_issue.is_empty():
		return false
	walker.position = yard.art.vec(data.foot)
	recent_good=walker.position
	hub=local_kitchen()
	walker.velocity = Vector3.ZERO
	yaw = data.yaw
	if data.has("options"):
		var opts:Dictionary=data.options
		for key in sound.LANES:
			sound.volume[key]=opts[key]
		if opts.muted!=sound.muted:
			sound.toggle()
		tilt=opts.tilt
		hud.contrast=opts.contrast
		reverse_light=opts.reverse
		map_zoom=int(opts.zoom)
		compass.select(int(opts.choice))
		compass.story=int(opts.story)
	yard.set_night(data.night)
	yard.set_weather(data.rain)
	yard.set_low_detail(data.low)
	yard.set_focus(walker.position)
	_update_light()
	_carry()
	_camera(.016,true)
	hud.message("上一槽可用，行程已恢复" if slots.recovered else "回到上次停留的地方")
	return true

func _adjust(index:int,dir:int):
	hud.pref_index=index
	if index==3:
		hud.contrast=not hud.contrast
	else:
		sound.change(index,.1*dir)
		if index==1:
			sound.cue("choose")
	hud.queue_redraw()

func _sheet_input(p:Vector2):
	if p.distance_to(hud.control_center("more"))<57:
		_key(KEY_TAB)
		return
	var hit:Vector2i=hud.option_hit(p)
	if hit.x>=0:
		_adjust(hit.x,hit.y)

func _key(k: int):
	if capture_mode and k in [KEY_F6,KEY_F7,KEY_F8]:
		match k:
			KEY_F6: sampler.toggle(self)
			KEY_F7:
				hud.hidden_for_proof = not hud.hidden_for_proof
				hud.queue_redraw()
			KEY_F8: sampler.capture(self)
		return
	if map_open:
		_map_key(k)
		return
	if finished:
		if k in [KEY_ENTER,KEY_KP_ENTER]:
			if not isolate or capture_mode:
				get_tree().quit()
		elif k in [KEY_E,KEY_ESCAPE,KEY_SPACE]:
			_interact()
		return
	if hud.help and k not in [KEY_TAB, KEY_ESCAPE]:
		match k:
			KEY_UP: hud.pref_index=posmod(hud.pref_index-1,4)
			KEY_DOWN: hud.pref_index=posmod(hud.pref_index+1,4)
			KEY_LEFT: _adjust(hud.pref_index,-1)
			KEY_RIGHT: _adjust(hud.pref_index,1)
			KEY_E,KEY_SPACE,KEY_ENTER:
				if hud.pref_index==3:
					_adjust(3,1)
		hud.queue_redraw()
		return
	match k:
		KEY_E, KEY_SPACE: _interact()
		KEY_F: _examine()
		KEY_J:
			if not inspect:
				_map(true)
		KEY_Q: _change_course(-1)
		KEY_1,KEY_2,KEY_3,KEY_4: _change_course(k-KEY_1)
		KEY_HOME:
			compass.select(14)
			_aim()
		KEY_R:
			compass.first_unread()
			_aim()
		KEY_ESCAPE:
			if hud.help:
				hud.help = false
				hud.queue_redraw()
			elif inspect:
				_examine()
			else:
				_clear_inputs()
				hud.message("南侧双灯处可保存并结束本趟")
		KEY_H:
			if not inspect:
				auto_bearing=true
				_aim()
		KEY_TAB:
			hud.help = not hud.help
			_clear_inputs()
			hud.queue_redraw()
		KEY_F5: save_trip()
		KEY_F9:
			if not restore_trip():
				hud.message("还没有可用存档，继续当前旅程")
		KEY_L:
			yard.set_low_detail(not yard.low)
			_update_light()
			hud.message("轻量细节" if yard.low else "近景细节")
		KEY_N:
			yard.set_night(1.-yard.night)
			_update_light()
		KEY_G:
			yard.set_weather(1.-yard.rain)
			_update_light()
		KEY_V:
			reverse_light = not reverse_light
			_update_light()
		KEY_M:
			sound.toggle()
			hud.message("静音" if sound.muted else "恢复声音")

func _input(ev: InputEvent):
	if lock_inputs or not is_node_ready():
		return
	if ev is InputEventKey:
		if ev.echo:
			return
		var k: int = ev.keycode if ev.keycode else ev.physical_keycode
		if ev.pressed:
			hud.pad = false
			hud.touch = false
			if k in KEYS and not map_open and not hud.help and not finished:
				controls[k] = true
			else:
				_key(k)
		else:
			controls.erase(k)
			if k==KEY_H:
				auto_bearing=false
	elif ev is InputEventMouseButton:
		if hud.help:
			if ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
				_sheet_input(ev.position)
		elif map_open:
			if ev.pressed:
				if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
					_map_key(KEY_F if ev.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_MINUS)
				elif ev.button_index==MOUSE_BUTTON_LEFT:
					_select_map_item(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			dragging = ev.pressed
		elif inspect and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom = maxf(.268,zoom-.026)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom = minf(.64,zoom+.026)
			elif ev.button_index == MOUSE_BUTTON_LEFT:
				_interact()
	elif ev is InputEventMouseMotion and dragging:
		_look(ev.relative*.0044)
	elif ev is InputEventJoypadMotion:
		if not map_open and not hud.help and not finished:
			axes[ev.axis] = ev.axis_value
		if absf(ev.axis_value) > .2:
			hud.pad = true
			hud.touch = false
	elif ev is InputEventJoypadButton:
		hud.pad = true
		hud.touch = false
		if ev.button_index == JOY_BUTTON_LEFT_STICK and not hud.help and not finished and not map_open:
			controls["run"] = ev.pressed
		elif ev.button_index==JOY_BUTTON_RIGHT_SHOULDER and not ev.pressed:
			auto_bearing=false
		elif ev.pressed:
			var keys := {JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_Y:KEY_F,
				JOY_BUTTON_X:KEY_R if map_open else KEY_F5,JOY_BUTTON_RIGHT_SHOULDER:KEY_H,
				JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_BACK:KEY_J,
				JOY_BUTTON_DPAD_LEFT:KEY_LEFT if map_open or hud.help else KEY_L,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT if map_open or hud.help else KEY_G,
				JOY_BUTTON_DPAD_UP:KEY_UP if map_open or hud.help else KEY_R,JOY_BUTTON_DPAD_DOWN:KEY_DOWN if map_open or hud.help else KEY_HOME,
				JOY_BUTTON_START:KEY_ENTER if finished else KEY_TAB}
			if keys.has(ev.button_index):
				_key(keys[ev.button_index])
	elif ev is InputEventScreenTouch:
		hud.touch = true
		hud.pad = false
		if ev.pressed:
			if hud.help:
				_sheet_input(ev.position)
			elif map_open:
				_select_map_item(ev.position)
			elif ev.position.distance_to(hud.control_center("more")) < 57:
				_key(KEY_TAB)
			elif ev.position.distance_to(hud.control_center("map")) < 52:
				_key(KEY_J)
			elif ev.position.distance_to(hud.control_center("menu")) < 52:
				_key(KEY_Q)
			elif ev.position.distance_to(hud.control_center("act")) < 72:
				_key(KEY_E)
			elif ev.position.distance_to(hud.control_center("inspect")) < 62:
				_key(KEY_ENTER if finished else KEY_F)
			elif ev.position.distance_to(hud.control_center("sheet")) < 60:
				lamp_finger=ev.index
				_key(KEY_H)
			elif ev.position.x < hud.size.x*.4 and finger_move < 0:
				finger_move = ev.index
				_touch_walk(ev.position)
			elif finger_look < 0:
				finger_look = ev.index
		else:
			if ev.index==lamp_finger:
				auto_bearing=false
				lamp_finger=-1
			if ev.index == finger_move:
				finger_move = -1
				hud.button_offset = Vector2.ZERO
				touch_walk = Vector2.ZERO
			if ev.index == finger_look:
				finger_look = -1
	elif ev is InputEventScreenDrag:
		if ev.index == finger_move:
			_touch_walk(ev.position)
		elif ev.index == finger_look:
			_look(ev.relative*.0045)

func _select_map_item(p: Vector2):
	var selected: int=hud.map_hit(p)
	if selected>=0:
		compass.select(selected)
		_guide()
		hud.queue_redraw()
	elif selected==-2:
		_map_key(KEY_F)
	elif selected==-3:
		_map_key(KEY_R)
	elif selected==-4:
		_map_key(KEY_E)
	elif selected==-5:
		_map_key(KEY_ESCAPE)

func _touch_walk(pos: Vector2):
	touch_walk = ((pos-hud.control_center("move"))/81.).limit_length(1.)
	hud.button_offset = touch_walk*54.

func _clear_inputs():
	controls.clear()
	axes.clear()
	finger_move = -1
	finger_look = -1
	touch_walk = Vector2.ZERO
	dragging = false
	auto_bearing=false
	lamp_finger=-1
	if is_instance_valid(hud):
		hud.button_offset = Vector2.ZERO
	if is_instance_valid(walker):
		walker.velocity = Vector3.ZERO

func _notification(what):
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED]:
		_clear_inputs()
