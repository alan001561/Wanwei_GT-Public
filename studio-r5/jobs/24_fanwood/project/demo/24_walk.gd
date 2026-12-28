extends Node3D
## 只在本区独立入口建立操控、视角、光照和隔离存退。模块可单独拆走。
const Body=preload("24_body.gd")
const Slot=preload("24_slot.gd")
const A=preload("res://districts/glass_deep/24_fanwood/24_atlas.gd")
const P=preload("res://districts/glass_deep/24_fanwood/24_places.gd")
const Motion=preload("res://districts/glass_deep/24_fanwood/24_motion.gd")
const Hud=preload("24_hud.gd")
const Area24=preload("res://districts/glass_deep/24_fanwood/24_module.gd")
const Way=preload("24_way.gd")
const Marks=preload("res://districts/glass_deep/24_fanwood/24_traces.gd")
const Controls=preload("24_controls.gd")
@onready var zone:Area24=$District
@onready var camera:Camera3D=$Camera
@onready var hud:Hud=$Interface/Hud
var body:=Body.new()
var motor:=Motion.new()
var slot:Slot
var finished:=false
var booted:=false
var loaded:=false
var started_empty:=false
var interacting:=false
var held:Dictionary={}
var grab:=false
var yaw:=0.
var pitch:=-.197
var distance:=5.38
var retract:=5.38
var save_status:=OK
var review_only:=false
var last_action:=""
var save_count:=0
var _probe_slot:=""
var _read_notices:=PackedStringArray()
var _first_tick:=true
var way:=Way.new()
var controls:=Controls.new()
var dusk:=0.
var night_target:=0.

func lighting(amount:float) -> void:
	dusk=clampf(amount,0.,1.)
	zone.set_night(dusk)
	var env:Environment=$"24_溶厅空气".environment
	env.ambient_light_color=Color(.719,.856,.848).lerp(Color(.379,.619,.793),dusk)
	env.ambient_light_energy=lerpf(.71,.42,dusk)
	env.background_color=Color(.125,.245,.279).lerp(Color(.035,.061,.14),dusk)
	env.fog_light_color=Color(.239,.425,.452).lerp(Color(.088,.149,.248),dusk)
	$"24_入隙光".light_color=Color(1.,.861,.65).lerp(Color(.53,.721,1.),dusk)
	$"24_入隙光".light_energy=lerpf(1.49,.41,dusk)
	$"24_水面反照".light_energy=lerpf(.34,.19,dusk)

func use_test_slot(label:String) -> void:
	# 只允许未进树的无窗口验证场景切到私有临时槽。
	if not is_inside_tree() and DisplayServer.get_name()=="headless" and label.begins_with("verify24_") and label.is_valid_identifier():
		_probe_slot=label

func _ready() -> void:
	add_child(body)
	$"24_溶厅空气".environment=$"24_溶厅空气".environment.duplicate()
	lighting(0.)
	hud.controls=controls
	controls.touch_display=DisplayServer.is_touchscreen_available()
	Input.joy_connection_changed.connect(_controller)
	var smoke:=OS.get_cmdline_user_args().has("--24-test") and DisplayServer.get_name()=="headless"
	if not _probe_slot.is_empty():
		slot=Slot.new(_probe_slot)
	elif not review_only and not smoke and DisplayServer.get_name()!="headless":
		slot=Slot.new("guest")
	if slot!=null:
		var state:=slot.load_page()
		_read_notices=slot.report.duplicate()
		started_empty=state.is_empty()
		if not state.is_empty():
			zone.restore(state)
			loaded=zone.last_report.is_empty()
			_read_notices.append_array(zone.last_report)
	else:
		started_empty=true
	motor.bind(zone,body)
	motor.footfall.connect(zone.sound.step)
	motor.takeoff.connect(zone.sound.rise)
	motor.touchdown.connect(zone.sound.land)
	zone.feedback.connect(_feedback)
	zone.close_trip.connect(_save_and_finish)
	zone.turn_back.connect(_backtrack)
	camera.make_current()
	_aim(0.0,true)
	_refresh()
	if loaded: hud.notify("回到上一次的落脚处，行囊也随身带着。")
	if not _read_notices.is_empty() and (loaded or not _read_notices[0].begins_with("缺档")):
		hud.notify("已回到可用的落脚处。"+_read_notices[0])
	booted=true

func _feedback(_key:String,line:String,_point:Vector3) -> void:
	hud.notify(line)

func _save_and_finish(_point:Vector3) -> void:
	save_status=ERR_UNAVAILABLE if slot==null else slot.store(zone.snapshot())
	if save_status!=OK:
		hud.notify("没有写入归程，仍可继续探索。"+error_string(save_status))
		return
	save_count+=1
	finished=true
	_clear()
	zone.sound.pause_audio(true)
	zone.process_mode=Node.PROCESS_MODE_DISABLED

func _checkpoint() -> void:
	# 不写空中坐标。只在独立试玩层响应手动请求，宿主模块不拥有文件系统。
	save_status=ERR_UNAVAILABLE if slot==null else slot.store(zone.snapshot())
	if save_status!=OK:
		hud.notify("没能记下落脚处，原有存页仍在。"+error_string(save_status))
		return
	save_count+=1
	hud.notify("已记下起飞前的落脚处与行囊。" if motor.sailing or motor.lift>0. else "已记下落脚处和这道工序。")

func _backtrack(id:String,_point:Vector3) -> void:
	var inward:Vector3=-A.GATES[id][1]
	yaw=atan2(-inward.x,-inward.z)
	var path:=zone.land.shortest(A.GATES[id][2],"home")
	var steps:=PackedStringArray()
	for i in mini(path.size(),3): steps.append(A.title(path[i]))
	hud.notify("循原路返回，依次过 "+"、".join(steps)+"。")

func _clear() -> void:
	held.clear()
	grab=false
	interacting=false
	controls.clear()
	motor.release()
	if is_instance_valid(hud): hud.queue_redraw()

func _controller(device:int,connected:bool) -> void:
	if not connected and controls.device==device: _clear()

func _continue_trip() -> void:
	finished=false
	zone.process_mode=Node.PROCESS_MODE_INHERIT
	zone.sound.pause_audio(false)
	_clear()
	_refresh()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear()

func _unhandled_input(event:InputEvent) -> void:
	if not booted or review_only: return
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventJoypadMotion or event is InputEventJoypadButton:
		var gesture:=event is InputEventScreenTouch or event is InputEventScreenDrag
		var command:=controls.touch(event,hud.size) if gesture else controls.gamepad(event)
		hud.queue_redraw()
		if finished:
			if command in ["use","resume"] or (event is InputEventScreenTouch and event.pressed and not event.canceled):
				_continue_trip()
			return
		match command:
			"use": interacting=true
			"guide": hud.notify(way.cycle())
			"save": _checkpoint()
			"look":
				yaw-=event.relative.x*.004
				pitch=clampf(pitch-event.relative.y*.0035,-.91,.30)
			"cancel": _clear()
		return
	if event is InputEventKey:
		if event.echo: return
		var key:Key=event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		if not event.pressed:
			held.erase(key)
			return
		if held.has(key): return
		held[key]=true
		if finished:
			if key==KEY_ENTER or key==KEY_KP_ENTER:
				_continue_trip()
			elif key==KEY_ESCAPE: get_tree().quit()
			return
		match key:
			KEY_E: interacting=true
			KEY_F5: _checkpoint()
			KEY_G: hud.notify(way.cycle())
			KEY_M:
				zone.sound.quiet(not zone.sound.muted)
				hud.notify("本区已静音" if zone.sound.muted else "恢复风林声")
			KEY_N:
				night_target=1.-night_target
				hud.notify("洞口的光暗下来，沿暖灯走。" if night_target>0 else "天光又照进了风缝。")
			KEY_L:
				zone.set_low_detail(not zone.reduced)
				$"24_入隙光".shadow_enabled=not zone.reduced
				hud.notify("轻量林冠" if zone.reduced else "完整林冠")
			KEY_H:
				hud.show_keys=not hud.show_keys
				hud.queue_redraw()
			KEY_ESCAPE: _clear()
	elif event is InputEventMouseButton and not finished:
		if event.button_index==MOUSE_BUTTON_RIGHT: grab=event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance=clampf(distance+(-.42 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .42),2.45,7.4)
	elif event is InputEventMouseMotion and grab and not finished:
		yaw-=event.relative.x*.004
		pitch=clampf(pitch-event.relative.y*.0035,-.91,.30)

func _axis(a:Key,b:Key) -> float:
	return float(held.has(a))-float(held.has(b))

func _physics_process(dt:float) -> void:
	if not booted or finished: return
	if dusk!=night_target: lighting(move_toward(dusk,night_target,dt*.47))
	var look:=controls.turning()
	yaw+=(_axis(KEY_LEFT,KEY_RIGHT)-look.x)*1.96*dt
	pitch=clampf(pitch+(_axis(KEY_UP,KEY_DOWN)-look.y)*1.42*dt,-.91,.30)
	var stick:=controls.walking()
	var wish:=Basis(Vector3.UP,yaw)*Vector3(_axis(KEY_D,KEY_A)+stick.x,0,_axis(KEY_S,KEY_W)+stick.y)
	motor.move(dt,wish,held.has(KEY_SPACE) or controls.holding("wind"),held.has(KEY_SHIFT) or controls.holding("run"))
	if interacting:
		interacting=false
		if motor.lift<.003 and not motor.sailing:
			last_action=zone.interact(motor.feet)
	_aim(dt,false)
	_refresh()
	if _first_tick:
		_first_tick=false
		var safe:=is_finite(zone.floor_height(motor.feet)) and not zone.blocked(motor.feet)
		if not safe or not camera.is_current() or not zone.is_node_ready() or not hud.is_node_ready():
			push_error("24_fanwood 独立启动检查失败")
			if DisplayServer.get_name()=="headless": get_tree().quit(2)
			return
		print("24_fanwood 独立启动就绪  ",scene_file_path,"  落脚 ",motor.feet,"  当前相机 ",camera.is_current(),"  载入旧页 ",loaded)

func _aim(dt:float,snap:bool) -> void:
	var aim:=zone.to_global(motor.feet+Vector3.UP*1.42)
	var pose:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var back:=pose.z
	var keep:=distance
	# 中心与近裁剪面的四角均向身后扫过，碰壁立即收镜，离壁再缓出。
	var space:=get_world_3d().direct_space_state
	for offset in [Vector2.ZERO,Vector2(.13,.09),Vector2(-.13,.09),Vector2(.13,-.09),Vector2(-.13,-.09)]:
		var start:Vector3=aim+pose.x*offset.x+pose.y*offset.y
		var query:=PhysicsRayQueryParameters3D.create(start,start+back*distance,1|2|4)
		query.hit_back_faces=true
		var hit:=space.intersect_ray(query)
		if not hit.is_empty(): keep=minf(keep,maxf(.16,start.distance_to(hit.position)-.19))
	retract=keep if snap or keep<retract else lerpf(retract,keep,1.-exp(-7.5*dt))
	camera.global_transform=Transform3D(pose,aim+back*retract)

func _refresh() -> void:
	var b:=zone.bag
	var near_id:=zone.near(motor.feet) if motor.lift<.003 and not motor.sailing else ""
	var action:=""
	if near_id=="return":
		action="E    保存并结束这趟归程"
	elif A.GATES.has(near_id):
		action="E    "+A.title(near_id)+" · 转身看返程"
	elif P.STOPS.has(near_id):
		var verb:={"memory":"查看","harvest":"采下","mill":"投穗","steam":"蒸饼","bench":"留席"}[P.kind(near_id)] as String
		if P.kind(near_id)=="memory": verb="再看" if b.read.has(near_id) else Marks.VERBS[near_id]
		if near_id=="mill" and b.grinding: verb="看磨盘"
		if near_id=="steam" and b.steaming: verb="听笼盖"
		if near_id=="bench" and b.buns==0: verb="查看"
		action="E    "+verb+"  ·  "+str(P.STOPS[near_id][3])
	elif not motor.last_wind.is_empty():
		action="松开空格  ·  收风落地" if motor.sailing else "按住空格  ·  顺风滑翔"
	var goal:=b.goal()
	var caption:="" if not P.STOPS.has(near_id) else str(P.STOPS[near_id][4])
	if near_id=="bench" and b.served: caption="凳上的叶封换成一盘热饼。别急，另一双筷子有人来拿。"
	hud.caption(caption,way.update(zone.land,motor.feet,goal,yaw))
	var note:="循白幡向前，找岩坎上的白穗"
	match goal:
		"mill": note="沿风桥或溪谷，到泉轮坊磨粉"
		"steam": note="从水轮向南，到竹汽灶蒸饼"
		"bench": note="沿晒谷脊回炊烟埠，给长桌留一席"
		"return": note="入口南边，两盏灯之间可以存退"
	var stage:=""
	var progress:=-1.
	if b.grinding:
		progress=b.turn/b.GRIND
		stage="磨盘  %.1f / 2 圈"%(b.turn/TAU)
	elif b.steaming:
		progress=b.heat/b.BOIL
		stage="蒸笼  %.1f 秒开盖"%(b.BOIL-b.heat)
	hud.sync(note,"扇穗  %d     粉  %d     饼  %d"%[b.grain,b.flour,b.buns],action,stage,progress,finished)
