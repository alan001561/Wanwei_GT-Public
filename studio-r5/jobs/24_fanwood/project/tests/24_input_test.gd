extends SceneTree
## 独立入口上的合成输入回归。没有物理手柄、触屏、外部角色或系统按键注入。
const Walk=preload("res://demo/24_walk.gd")
const A=Walk.A
const P=Walk.P
var g:Walk
var checks:=0
var errors:=0
var start:=0

func _initialize() -> void: call_deferred("_run")

func _process(_dt:float) -> bool:
	if start and Time.get_ticks_msec()-start>45000:
		printerr("失败  操控专项超时")
		quit(3)
	return false

func _check(ok:bool,label:String) -> void:
	checks+=1
	if ok: return
	errors+=1
	if errors<=15: printerr("失败  ",label)

func _key(code:Key,press:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=press
	root.push_input(e,true)

func _press(code:Key) -> void:
	_key(code,true)
	await physics_frame
	_key(code,false)
	await physics_frame

func _touch(id:int,p:Vector2,down:bool,canceled:=false) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=p
	e.pressed=down
	e.canceled=canceled
	root.push_input(e,true)

func _drag(id:int,p:Vector2,delta:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=p
	e.relative=delta
	root.push_input(e,true)

func _axis(id:JoyAxis,value:float,device:=24) -> void:
	var e:=InputEventJoypadMotion.new()
	e.device=device
	e.axis=id
	e.axis_value=value
	root.push_input(e,true)

func _button(id:JoyButton,down:bool) -> void:
	var e:=InputEventJoypadButton.new()
	e.device=24
	e.button_index=id
	e.pressed=down
	root.push_input(e,true)

func _mouse(held:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=held
	root.push_input(e,true)

func _frames(count:int) -> void:
	for i in count: await physics_frame

func _route() -> void:
	var road:=g.zone.land
	var guide:=Walk.Way.new()
	guide.cycle()
	var initial:=guide.update(road,A.START,"grain",0.)
	_check(guide.ahead==P.point("grain") and initial.contains("白羽扇穗"),"从出生引到首穗")
	var p:=A.START+Vector3.FORWARD*10.
	var onward:=guide.update(road,p,"mill",0.)
	_check(guide.guide=="dew" and guide.ahead.z<p.z and onward.contains(A.title("dew")),"首穗后不要先折返")
	for id:String in ["dew","lip","lift","lee","mill"]:
		guide.update(road,A.at(id),"mill",0.)
		_check(guide.ahead.is_finite() and is_finite(g.zone.floor_height(guide.ahead)),"送穗路签悬空 "+id)
	_check(guide.ahead==P.point("mill"),"磨坊路签指向磨盘")
	guide.cycle()
	for id:String in A.GATES:
		var name_:=guide.update(road,A.end_of_trip(id),"grain",0.)
		_check(guide.guide=="home" and (guide.ahead-A.end_of_trip(id)).dot(A.GATES[id][1])<0. and name_.contains("归程灯"),id+" 由内侧指回")
	var levels:=road.levels(Vector3(4076,-228,-126))
	for y:float in levels:
		var foot:=Vector3(4076,y,-126)
		guide.update(road,foot,"return",0.)
		_check(absf(guide.ahead.y-y)<2. and is_finite(g.zone.floor_height(guide.ahead)),"桥区路签错层")
	var inspected:=0
	for code in [3,4]:
		guide.cycle()
		var circuit:Array=Walk.Way.LINKS[code-2]
		for j in circuit.size():
			var id:String=circuit[j]
			var after:String=circuit[(j+1)%circuit.size()]
			var vertices:=road.polyline(id,after)
			guide.update(road,A.at(id),"grain",0.)
			_check(guide.guide==after,"环路下一站不符 "+id)
			for i in range(1,vertices.size()-1):
				guide.update(road,vertices[i],"grain",1.)
				_check(guide.ahead.is_finite() and is_finite(g.zone.floor_height(guide.ahead)),"折点指引落空 "+id+" "+str(i))
				inspected+=1
	guide.cycle()
	_check(guide.update(road,A.START,"grain",0.)=="" and guide.mode==0,"可收起路签")
	print("指路签  首穗 ",initial,"  接续 ",onward,"  双层与四口回撤  两条长环折点 ",inspected)

func _run() -> void:
	start=Time.get_ticks_msec()
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	current_scene=g
	await _frames(2)
	var view:=g.hud.size
	if view.x<800.:
		root.size=Vector2i(1280,720)
		await process_frame
		view=g.hud.size
	_check(g.slot==null and view.x>=800. and view.y>=450.,"隔离视口尺寸")
	var buttons:=Walk.Controls.icons(view)
	var origin:=Vector2(127,view.y-120.)
	var look:=Vector2(view.x*.64,view.y*.49)
	_touch(2,origin,true)
	_drag(2,origin+Vector2.UP*90.,Vector2.UP*90.)
	_touch(3,buttons.run,true)
	_touch(4,look,true)
	_drag(4,look+Vector2(0,-10),Vector2(0,-10))
	await _frames(20)
	_check(g.controls.holding("run") and g.controls.touches.size()==3 and g.motor.velocity.length()>6. and g.pitch>-.18,"行走、冲刺与转向三指并用")
	_touch(3,buttons.run,false)
	_touch(4,look,false,true)
	_check(g.controls.touches.size()==1 and g.controls.pad.y<-.95 and not g.controls.holding("run"),"解除一指不丢其他输入")
	for i in 150:
		if g.motor.feet.z< -9.25: break
		await physics_frame
	_touch(2,origin,false)
	await _frames(12)
	_check(g.zone.near(g.motor.feet)=="grain" and g.controls.walking()==Vector2.ZERO,"多指移动到白穗")
	_touch(8,buttons.use,true)
	_touch(8,buttons.use,true)
	await _frames(4)
	_touch(8,buttons.use,false)
	_check(g.zone.bag.grain==2 and g.zone.craft.pulse_count==1,"触点重复没有重复采穗")
	print("视口触控模拟  尺寸 ",view,"  三指走跑转向后采穗 ",g.motor.feet,"  收 ",g.zone.bag.grain)
	_touch(9,buttons.guide,true)
	_touch(9,buttons.guide,false)
	await _frames(2)
	_check(g.way.mode==1 and g.hud.direction.contains("收露坪"),"触控路签与 HUD")
	_touch(1,buttons.wind,true)
	_mouse(true)
	_key(KEY_W,true)
	_key(KEY_SHIFT,true)
	_axis(JOY_AXIS_RIGHT_X,.78)
	await _frames(3)
	_check(g.grab and g.controls.holding("wind") and g.controls.device==24 and g.held.has(KEY_W),"混合输入已产生")
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var foot:=g.motor.feet
	await _frames(6)
	_check(g.held.is_empty() and not g.grab and not g.interacting and g.controls.touches.is_empty() and g.controls.device==-1 and not g.motor.sailing and g.motor.feet==foot,"失焦清空所有输入")
	_axis(JOY_AXIS_LEFT_Y,-.13)
	await _frames(2)
	_check(g.motor.feet==foot,"手柄死区")
	_axis(JOY_AXIS_LEFT_Y,1.)
	_axis(JOY_AXIS_LEFT_X,-1.,22)
	_button(JOY_BUTTON_LEFT_SHOULDER,true)
	await _frames(26)
	_check(g.motor.feet.z>foot.z+1. and g.motor.velocity.length()>7. and g.controls.axes.x==0.,"手柄后退、快跑、隔离第二设备")
	_button(JOY_BUTTON_X,true)
	_button(JOY_BUTTON_X,true)
	_button(JOY_BUTTON_X,false)
	_check(g.way.mode==2,"手柄路签防重复")
	g._controller(24,false)
	foot=g.motor.feet
	await _frames(3)
	_check(g.controls.down.is_empty() and g.controls.device==-1 and g.motor.feet==foot,"断开手柄清理输入")
	await _press(KEY_F5)
	_check(not g.finished and g.save_count==0 and g.save_status==ERR_UNAVAILABLE,"无槽失败仍可继续，未碰试玩页")
	print("手柄和失焦模拟  断开后 ",foot,"  待处理按键 ",g.held.size(),"  触点 ",g.controls.touches.size(),"  无槽存档 ",error_string(g.save_status))
	_route()
	current_scene=null
	g.queue_free()
	await process_frame
	await process_frame
	print("操控汇总  断言 ",checks,"  失败 ",errors,"  合成事件不计真机与实走里程")
	if errors==0: print("24_fanwood 操控通过")
	quit(0 if errors==0 else 1)
