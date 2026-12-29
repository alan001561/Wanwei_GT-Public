extends Node3D
## 本区演示的唯一输入所有者。测试也经由窗口的 InputEvent 到达同一处理链。

const Place:=preload("res://districts/glass_deep/37_carvedbeam/module.tscn")
const Driver:=preload("37_driver.gd")
const Journal:=preload("37_journal.gd")
const Mix:=preload("37_mix.gd")
const Air:=preload("37_weather.gd")
const Hud:=preload("37_hud.gd")
var land
var rider:=Driver.new()
var air:=Air.new()
var mix:=Mix.new()
var hud:=Hud.new()
var journal:=Journal.new()
var empty:={}
var held:={}
var joy:={}
var fingers:={}
var stick_id:=-1
var look_id:=-1
var hidden_play:=false
var hide_hud:=false
var testing:=false
var guide_overview:=false
var atlas_drag:=false
var blocked_inputs:=false
var last_result:={}
var event_count:=0
var _motion_pause:=false
var _guide_cache:={}
var _guide_origin:=Vector3.INF
var _spin:=0.0
var _path_index:={}

func _ready() -> void:
	land=Place.instantiate()
	add_child(land)
	empty=land.snapshot()
	add_child(rider)
	rider.setup(land)
	air.name="37_天光"
	add_child(air)
	air.setup(land,rider)
	mix.name="37_听泉"
	add_child(mix)
	rider.footfall.connect(mix.foot)
	var sheet:=CanvasLayer.new()
	sheet.name="37_随身札"
	add_child(sheet)
	sheet.add_child(hud)
	hud.setup(self)
	land.reacted.connect(_react)
	if not testing and not OS.get_cmdline_user_args().has("--guest"):
		var restored:=journal.resume(land,rider)
		if restored or not journal.rejected.is_empty():hud.tell(journal.message,land.NOTES[land.stage])
	hud.touch=DisplayServer.is_touchscreen_available()
	get_window().size_changed.connect(_resize_layout)
	_resize_layout()
	rider.update_view(1)
	_capture(true)

func _resize_layout() -> void:
	var win:=get_window()
	var compact:bool=win.size.x<1010 or win.size.y<624
	var canvas:=Vector2i(1040,680) if compact else Vector2i(1440,900)
	if win.content_scale_size!=canvas:win.content_scale_size=canvas

func _exit_tree() -> void:
	_capture(false)

func _capture(play: bool) -> void:
	if not testing and DisplayServer.get_name()!="headless" and not hud.touch:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if play else Input.MOUSE_MODE_VISIBLE

func clear_controls() -> void:
	held.clear()
	joy.clear()
	fingers.clear()
	stick_id=-1
	look_id=-1
	atlas_drag=false
	rider.speed=Vector3.ZERO
	hud.pad=Vector2.ZERO
	hud.moving=Vector2.ZERO
	hud.queue_redraw()

func _notification(what: int) -> void:
	if not is_node_ready():return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		clear_controls()
		blocked_inputs=true
		_capture(false)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		blocked_inputs=false
		_capture(not hud.atlas.visible and hud.menu=="")

func _react(kind: String,heading: String,body: String) -> void:
	var cue:String={"return":"turn","terminus":"stop"}.get(kind,kind)
	mix.sound(cue)
	if kind=="door": hud.tell(heading,body,1.03)
	elif kind=="end": _menu("end")
	elif kind=="stamp":
		if journal.save(land,rider):
			hud.tell(heading,body,5.67)
		else:hud.tell("回执未能保存",journal.message,5.67)
	else: hud.tell(heading,body,6.25 if kind=="story" else 4.61)

func _menu(value: String) -> void:
	clear_controls()
	hud.options(value)
	_capture(value=="")

func _map(enabled: bool) -> void:
	clear_controls()
	hud.options("")
	hud.atlas.visible=enabled
	if enabled:
		guide_overview=false
		hud.atlas.home(false)
	_capture(not enabled)

func _cycle() -> void:
	air.set_time(air.mood+1)
	mix.wet=air.mood==2
	mix.apply()
	hud.tell(air.TIMES[air.mood],"日影随檐角移动，石路留着湿痕。" if mix.wet else "",2.11)

func _detail() -> void:
	land.set_low_detail(not land.low_detail)
	air.last=Vector3.INF
	hud.tell("轻装" if land.low_detail else "精细木作","三层楼与所有门槛仍然开放。",2.36)

func _sound() -> void:
	mix.muted=not mix.muted
	mix.apply()
	hud.tell("已静音" if mix.muted else "听见山泉","",1.82)

func _record() -> bool:
	var ok:=journal.save(land,rider)
	hud.tell(journal.message,"",2.61)
	return ok

func _load() -> void:
	clear_controls()
	journal.resume(land,rider)
	hud.tell(journal.message,land.NOTES[land.stage],3.8)

func _accept() -> void:
	var index:=hud.focus
	match hud.menu:
		"end":
			if index==0 and _record(): _menu("rest")
			else: _menu("")
		"rest":
			if index==1:
				land.restore(empty)
				rider.teleport_pose(land.START,0,-.14)
			if index==2 and not testing:
				get_tree().quit()
			_menu("")
		"pause":
			_menu("")
			match index:
				1: _map(true)
				2: _record()
				3: _load()
				4: _sound()
				5: _menu("help")
				6:
					if not testing: get_tree().quit()
		"help": _menu("pause")
		_:
			last_result=land.use_at(rider.position)

func _key(k: int, down: bool, repeat: bool=false) -> void:
	if not down:
		held.erase(k)
		return
	if repeat or held.has(k): return
	held[k]=true
	if hud.atlas.visible:
		match k:
			KEY_M,KEY_ESCAPE: _map(false)
			KEY_Q,KEY_MINUS: hud.atlas.zoom(.79,hud.size*.5)
			KEY_R,KEY_EQUAL: hud.atlas.zoom(1.286,hud.size*.5)
			KEY_TAB: hud.atlas.next_floor()
			KEY_SPACE,KEY_ENTER:
				guide_overview=not guide_overview
				hud.atlas.home(guide_overview)
		return
	if not hud.menu.is_empty():
		match k:
			KEY_UP,KEY_W: hud.slide(-1)
			KEY_DOWN,KEY_S: hud.slide(1)
			KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE: _accept()
			KEY_ESCAPE: _menu("pause" if hud.menu=="help" else "")
		return
	match k:
		KEY_ESCAPE: _menu("pause")
		KEY_E,KEY_ENTER: _accept()
		KEY_Q,KEY_R: land.shift_wood(rider.position,1 if k==KEY_R else -1)
		KEY_M: _map(true)
		KEY_T: _cycle()
		KEY_L: _detail()
		KEY_N: _sound()
		KEY_H:
			hide_hud=not hide_hud
			hud.queue_redraw()
		KEY_F5: _record()
		KEY_F9: _load()

func _touch(event: InputEventScreenTouch) -> void:
	hud.touch=true
	var id:=event.index
	var p:=event.position
	if not event.pressed or event.canceled:
		fingers.erase(id)
		if id==stick_id:
			stick_id=-1
			hud.moving=Vector2.ZERO
			hud.pad=Vector2.ZERO
		if id==look_id:look_id=-1
		return
	fingers[id]=p
	if hud.atlas.visible:
		if hud.atlas.floor_button.has_point(p):hud.atlas.next_floor()
		elif p.y<87:_map(false)
		elif p.y>hud.size.y-72:
			guide_overview=not guide_overview
			hud.atlas.home(guide_overview)
		return
	if hud.menu!="":
		var idx:=hud.menu_index(p)
		if idx>=0:
			hud.focus=idx
			_accept()
		return
	if p.distance_to(hud.touch_point("use"))<68:
		_accept()
	elif p.distance_to(hud.touch_point("map"))<64:
		_map(true)
	elif p.distance_to(hud.touch_point("menu"))<52:
		_menu("pause")
	elif p.distance_to(hud.touch_point("wood"))<62 and land.stage==0:
		land.shift_wood(rider.position,1)
	elif p.x<hud.size.x*.48 and stick_id==-1:
		stick_id=id
		hud.pad=p
	elif look_id==-1:
		look_id=id

func _drag(event: InputEventScreenDrag) -> void:
	if not fingers.has(event.index):return
	var old: Vector2=fingers[event.index]
	fingers[event.index]=event.position
	if hud.atlas.visible:
		if fingers.size()>=2:
			for id in fingers:
				if id==event.index:continue
				var s:Vector2=fingers[id]
				hud.atlas.zoom(event.position.distance_to(s)/maxf(1.0,old.distance_to(s)),event.position.lerp(s,.5))
				return
		hud.atlas.pan(event.relative)
	elif event.index==stick_id:
		hud.moving=((event.position-hud.pad)/64.0).limit_length()
	elif event.index==look_id:
		rider.turn(event.relative*.0032)

func _input(event: InputEvent) -> void:
	if blocked_inputs or not is_instance_valid(land): return
	event_count+=1
	if event is InputEventKey:
		hud.controller=false
		var k:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		_key(k,event.pressed,event.echo)
	elif event is InputEventMouseMotion:
		if hud.atlas.visible:
			if atlas_drag: hud.atlas.pan(event.relative)
		elif hud.menu!="":
			var idx:=hud.menu_index(event.position)
			if idx>=0:
				hud.focus=idx
				hud.queue_redraw()
		else:
			rider.turn(event.screen_relative*.00261)
	elif event is InputEventMouseButton:
		if hud.atlas.visible:
			if event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed and hud.atlas.floor_button.has_point(event.position):
					hud.atlas.next_floor()
					return
				atlas_drag=event.pressed
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				hud.atlas.zoom(1.264 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .793,event.position)
			if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:_map(false)
		elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if hud.menu!="":
				var idx:=hud.menu_index(event.position)
				if idx>=0:
					hud.focus=idx
					_accept()
			elif not hud.touch:
				_capture(true)
				_accept()
	elif event is InputEventJoypadMotion:
		joy[event.axis]=event.axis_value if absf(event.axis_value)>.169 else 0.0
		if absf(event.axis_value)>.22:hud.controller=true
	elif event is InputEventJoypadButton:
		hud.controller=true
		var table:={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_Y:KEY_M,JOY_BUTTON_X:KEY_TAB,JOY_BUTTON_START:KEY_ESCAPE,
			JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_R,
			JOY_BUTTON_DPAD_UP:KEY_UP if hud.menu!="" else KEY_T,JOY_BUTTON_DPAD_DOWN:KEY_DOWN if hud.menu!="" else KEY_L}
		if table.has(event.button_index):
			_key(table[event.button_index],event.pressed)
	elif event is InputEventScreenTouch: _touch(event)
	elif event is InputEventScreenDrag: _drag(event)

func axes() -> Vector2:
	var key:=Vector2(float(held.has(KEY_D))-float(held.has(KEY_A)),float(held.has(KEY_S))-float(held.has(KEY_W)))
	return (key+hud.moving+Vector2(joy.get(JOY_AXIS_LEFT_X,0.0),joy.get(JOY_AXIS_LEFT_Y,0.0))).limit_length()

func tick(dt: float, camera:=true) -> float:
	if blocked_inputs or hud.menu!="" or _motion_pause: return 0.0
	if hud.atlas.visible:
		if not axes().is_zero_approx(): hud.atlas.pan(-axes()*dt*491.0)
		return 0.0
	var turn:=Vector2(joy.get(JOY_AXIS_RIGHT_X,0.0),joy.get(JOY_AXIS_RIGHT_Y,0.0))
	turn.x+=float(held.has(KEY_RIGHT))-float(held.has(KEY_LEFT))
	turn.y+=float(held.has(KEY_DOWN))-float(held.has(KEY_UP))
	rider.turn(turn*dt*2.201)
	var fast:bool=held.has(KEY_SHIFT) or joy.get(JOY_AXIS_TRIGGER_LEFT,0.0)>.32 or hud.moving.length()>.93
	var dist:=rider.step_move(axes(),fast,dt,camera)
	if rider.position.distance_squared_to(land.START+land.local_focus)>25:land.set_focus(rider.position)
	return dist

func _physics_process(dt: float) -> void:
	tick(dt)

func _guide(p: Vector3,text: String) -> Dictionary:
	return {"p":p,"label":text}

func _valley(p: Vector3) -> Dictionary:
	if _guide_origin.distance_squared_to(p)<19 and not _guide_cache.is_empty():return _guide_cache
	_guide_origin=p
	var best:=INF
	var which:=""
	var idx:=0
	for key in land.district.paths:
		var points:Array=land.district.paths[key]
		for j in points.size():
			var v:=Vector3(points[j][0],points[j][1],points[j][2])
			var d:=v.distance_squared_to(p)
			if d<best:
				best=d
				which=key
				idx=j
	var path:Array=land.district.paths[which]
	var next:=maxi(0,idx-4)
	if which.begins_with("37_") and idx>path.size()/2:next=mini(path.size()-1,idx+4)
	_guide_cache=_guide(Vector3(path[next][0],path[next][1],path[next][2]),"沿路回坊")
	return _guide_cache

func guidance() -> Dictionary:
	var p:Vector3=rider.position-land.START
	if absf(p.x)>47 or p.z>28: return _valley(p)
	match land.stage:
		0: return _guide(Vector3(-2.237,0,-10.26),"前坊")
		1: return _guide(Vector3(-2.2,0,-24.32),"工台")
		2:
			if p.y<.25 and p.z> -32: return _guide(Vector3(0,0,-32.5),"出后门")
			if p.y<.25 and p.z> -43: return _guide(Vector3(0,0,-43.5),"叠梁楼")
			if p.y<4.1:
				if p.x<4.56 or p.z> -46.6: return _guide(Vector3(5.8,0,-47),"右梯")
				return _guide(Vector3(5.8,4.2,-57.54),"登楼")
			if p.y<8.29:
				if p.x>3.84 or p.z< -56.5:return _guide(Vector3(2.5,4.2,-57.52),"折向左侧")
				return _guide(Vector3(2.5,8.4,-45.72),"上行")
			if p.z> -61 and p.x>1.17:return _guide(Vector3(0,8.4,-45.54),"绕过梯井")
			if p.z> -63:return _guide(Vector3(0,8.4,-62.5),"过高桥")
			return _guide(Vector3(-1.38,8.4,-85.41),"家宴")
		3:
			if p.y>.251:
				if p.x< -31.25:return _guide(Vector3(-34,0,-6.5),"下廊")
				if p.z> -98.71:return _guide(Vector3(0,8.4,-101),"出北门")
				return _guide(Vector3(-34,8.4,-101),"望脊廊")
			if p.x< -24:return _guide(Vector3(-26,0,-2.7),"入坊")
	return _guide(Vector3(0,0,7.5),"归程石")
