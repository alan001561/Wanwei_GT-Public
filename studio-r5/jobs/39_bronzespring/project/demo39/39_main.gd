extends Node3D

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const Kitchen=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
const Sounds=preload("39_sound.gd")
const Walker=preload("39_walk.gd")
const View=preload("39_atmosphere.gd")
const Hud=preload("39_hud.gd")
const Save=preload("39_save.gd")
const Guide=preload("39_guide.gd")

@onready var part=$"39_bronzespring"
@onready var pivot:Node3D=$"39_行旅镜位"
@onready var mount:Marker3D=$"39_外部角色挂点"
var sounds:Sounds
var walk:Walker
var sky:View
var hud:Hud
var guide:Guide
var store:Save
var test_channel:=""
var session_ready:=false
var closing:=false
var departed:=false
var _tail:=0.
var _take_control:=true
var _fade:=.0
var _wish:=""
var _last_loaded:=""
var _initial:=false
var _pad_device:=-1
var _moved:=0.
var _button_guard:=false
var _was_served:=false
var _input_counts:Dictionary={}

func _ready() -> void:
	walk=Walker.new(part)
	guide=Guide.new(part)
	sky=View.new()
	sky.name="39_光照与镜头"
	add_child(sky)
	sky.setup(part)
	sounds=Sounds.new()
	sounds.name="39_独立声场"
	add_child(sounds)
	hud=Hud.new()
	hud.name="39_行旅提示"
	$"39_行旅界面".add_child(hud)
	hud.setup(self)
	store=Save.new(test_channel)
	part.response.connect(_feedback)
	part.reached_return.connect(_return_menu)
	part.reached_stop.connect(_stop_here)
	# 试玩层统一推进一步运动和一步业务，宿主直接载入模块则由模块自行推进。
	part.set_physics_process(false)
	get_window().focus_exited.connect(_unfocus)
	if test_channel.is_empty():get_tree().auto_accept_quit=false
	get_window().close_requested.connect(end_visit)
	_initial=true
	reload_game(false)
	_initial=false
	session_ready=true
	_sync_visitor()
	guide.refresh(walk.position,walk.yaw)
	hud.update_time(0.)

func end_visit() -> void:
	if closing:return
	closing=true
	session_ready=false
	_unfocus()
	# 保存只由明确的保存动作触发，关窗不会改写已有旅程。
	departed=await sounds.shutdown()
	if test_channel.is_empty():get_tree().quit(0 if departed else 1)

func _unfocus() -> void:
	if walk:walk.reset()
	if hud and hud.atlas:
		hud.atlas.drag=false
		hud.atlas.touch.clear()

func _feedback(text:String,tone:String) -> void:
	hud.say(text,tone)
	sounds.cue(tone)
	if tone=="serve":
		_was_served=true
		guide.stop()

func _stop_here(id:String) -> void:
	guide.reverse_from(id)

func _return_menu() -> void:
	hud.menu("return")

func attach_test_actor(actor:Node3D,palm:Node3D) -> bool:
	if not is_instance_valid(actor) or actor.get_parent()!=null:return false
	if not is_instance_valid(palm) or not actor.is_ancestor_of(palm):return false
	mount.add_child(actor)
	part.attach_hand(palm)
	return true

func _sync_visitor() -> void:
	mount.position=walk.position
	mount.rotation.y=walk.yaw
	pivot.position=walk.position+Vector3.UP*1.512
	part.set_focus(walk.position)
	part.look_yaw=walk.yaw

func _apply_detail(enabled:bool) -> void:
	part.set_low_detail(enabled)
	sky.sun.shadow_enabled=not enabled

func _apply_progress(record:Dictionary) -> bool:
	if not part.restore(record.progress):return false
	walk.reset()
	walk.yaw=record.yaw
	walk.pitch= -.159
	walk.position=Vector3(record.where[0],record.where[1],record.where[2])
	guide.stop()
	_sync_visitor()
	sky.set_mode(int(record.sky))
	_apply_detail(record.detail)
	part.palace.frame(0.,walk.position,walk.yaw,true)
	guide.refresh(walk.position,walk.yaw)
	_was_served=part.kitchen.state.delivered
	return true

func reload_game(notice:=true) -> bool:
	var record:=store.load_latest(part)
	if record.is_empty():
		if notice:hud.say("没有可恢复的进度，当前脚步已保留。" if store.last_problem=="" else "无法读档，当前脚步已保留。"+store.last_problem.left(67),"deny")
		elif store.last_problem!="":hud.say("未读到安全落脚的记录，从泉宫开始。","deny")
		return false
	if not _apply_progress(record):
		hud.say("进度未变 · "+part.last_restore_error,"deny")
		return false
	_last_loaded=store.last_file
	hud.menu("walk")
	hud.say(("已避开异常记录，回到第 %d 次留灯。" if store.last_problem!="" else "回到第 %d 次留灯，泉火依旧。")%store.generation,"read")
	return true

func save_game() -> bool:
	if store.save(part,walk.position,walk.yaw,sky.mode,part.simple):
		_feedback("归灯已记下第 %d 次脚步。"%store.generation,"note")
		return true
	_feedback("这次没有写入 · "+store.last_problem,"deny")
	return false

func _new_journey() -> void:
	var record:={"progress":Kitchen.fresh(),"where":[T.BASE.x,T.BASE.y,T.BASE.z],"yaw":0.,"sky":0,"detail":part.simple}
	if _apply_progress(record):
		hud.menu("walk")
		hud.say("重新来到泉宫。之前存下的旅程仍保留在本地。")

func _input(event:InputEvent) -> void:
	if not session_ready:return
	var action:=""
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		hud.touch_ui=true
		hud.pad_ui=false
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		hud.pad_ui=true
		hud.touch_ui=false
		_pad_device=event.device
	elif event is InputEventKey:
		hud.pad_ui=false
		hud.touch_ui=false
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.device==InputEvent.DEVICE_ID_EMULATION:return
		var down:bool=event.pressed and (event is InputEventScreenTouch or event.button_index==MOUSE_BUTTON_LEFT)
		if down:action=hud.button_at(event.position)
	if hud.mode=="map" and action=="" and hud.atlas.drag_event(event):
		hud.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if action=="":action=walk.handle(event,get_viewport().get_visible_rect().size)
	if action!="":
		_input_counts[action]=_input_counts.get(action,0)+1
		_do(hud.navigate(action))
		get_viewport().set_input_as_handled()

func _do(action:String) -> void:
	if action=="":return
	match action:
		"map":hud.menu("map")
		"help":hud.menu("help")
		"cancel":
			if hud.mode=="walk":hud.menu("help")
			else:hud.menu("walk")
		"save":
			if save_game():hud.menu("walk")
		"load":reload_game()
		"fresh_confirm":hud.menu("confirm")
		"fresh":_new_journey()
		"finish":
			if save_game():hud.menu("finish")
		"leave":
			if hud.mode=="finish":end_visit()
		"low":
			_apply_detail(not part.simple)
			hud.say("轻装行走 · 简化近景" if part.simple else "恢复精细近景")
		"mute":
			sounds.set_muted(not sounds.muted)
			hud.say("已静音" if sounds.muted else "可听见泉声了")
		"weather":
			sky.set_mode(sky.mode+1)
			hud.say("光景 · "+View.SKY[sky.mode])
		"guide":
			guide.showing=not guide.showing
			hud.say("引路已显示" if guide.showing else "自由漫游 · 引路已收起")
		"in":sky.target_distance=maxf(.264,sky.target_distance-.409)
		"out":sky.target_distance=minf(5.263,sky.target_distance+.409)
		"accept","prev","next":
			var step:=-1 if action=="prev" else (1 if action=="next" else 0)
			if part.nearby()=="":
				if action=="accept":hud.say("走近泉轮、灶台或手札再动手。")
				return
			part.interact(step)
			guide.refresh(walk.position,walk.yaw)

func simulate(dt:float) -> void:
	if not session_ready:return
	if hud.mode=="walk":
		_moved=walk.advance(dt)
		_sync_visitor()
		part.run_moment(dt)
		if _moved>.0 and walk.step_due():
			var wet:bool=(part.kitchen.state.wet and walk.position.distance_to(T.BASE+T.STAND)<4.) or sky.mode==2
			sounds.cue("splash" if wet else "step")
		guide.refresh(walk.position,walk.yaw)
		sky.follow(walk,dt)
		sounds.at_spout(walk.position.distance_to(T.BASE+T.STAND),part.kitchen.rate(),sky.mode==2,dt)
	hud.update_time(dt)

func _physics_process(delta:float) -> void:
	simulate(delta)
