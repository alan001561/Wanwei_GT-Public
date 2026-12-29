extends RefCounted

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
var area
var position:=T.BASE
var yaw:=.0
var pitch:=-.159
var velocity:=Vector3.ZERO
var stride:=.0
var total:=.0
var last_step:=0.
var floor_contacts:=0
var swept_contacts:=0
var slide_contacts:=0
var keys:Dictionary={}
var sticks:Dictionary={}
var left_touch:= -1
var aim_touch:= -1
var finger_origin:=Vector2.ZERO
var finger_move:=Vector2.ZERO
var dash_touch:=false
var mouse_down:=false
var joy_run:=false
var speed:=4.32
var jogging:=false
var enabled:=true

func _init(module) -> void:
	area=module

func reset() -> void:
	keys.clear()
	sticks.clear()
	velocity=Vector3.ZERO
	left_touch= -1
	aim_touch= -1
	finger_move=Vector2.ZERO
	dash_touch=false
	joy_run=false
	mouse_down=false

func turn(delta:Vector2) -> void:
	yaw=wrapf(yaw-delta.x,-PI,PI)
	pitch=clampf(pitch-delta.y,-.87,.891)

func handle(event:InputEvent,size:Vector2) -> String:
	if event is InputEventKey:
		var c:int=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if event.echo:return ""
		if not event.pressed:
			keys.erase(c)
			return ""
		keys[c]=true
		match c:
			KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:return "accept"
			KEY_Q,KEY_BRACKETLEFT:return "prev"
			KEY_R,KEY_BRACKETRIGHT:return "next"
			KEY_M,KEY_TAB:return "map"
			KEY_ESCAPE,KEY_BACKSPACE:return "cancel"
			KEY_F5:return "save"
			KEY_F9:return "load"
			KEY_L:return "low"
			KEY_T:return "weather"
			KEY_H,KEY_F1:return "help"
			KEY_V:return "guide"
			KEY_N:return "mute"
			KEY_MINUS,KEY_KP_SUBTRACT:return "out"
			KEY_EQUAL,KEY_KP_ADD:return "in"
			KEY_A,KEY_LEFT:return "left"
			KEY_D,KEY_RIGHT:return "right"
			KEY_W,KEY_UP:return "up"
			KEY_S,KEY_DOWN:return "down"
	elif event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_RIGHT_SHOULDER:joy_run=event.pressed
		if not event.pressed:return ""
		match event.button_index:
			JOY_BUTTON_A:return "accept"
			JOY_BUTTON_B:return "cancel"
			JOY_BUTTON_X:return "prev"
			JOY_BUTTON_Y:return "next"
			JOY_BUTTON_BACK:return "map"
			JOY_BUTTON_START:return "help"
			JOY_BUTTON_LEFT_SHOULDER:return "guide"
			JOY_BUTTON_DPAD_UP:return "up"
			JOY_BUTTON_DPAD_DOWN:return "down"
			JOY_BUTTON_DPAD_LEFT:return "left"
			JOY_BUTTON_DPAD_RIGHT:return "right"
	elif event is InputEventJoypadMotion:
		sticks[event.axis]=event.axis_value
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:mouse_down=event.pressed
		if not event.pressed:return ""
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:return "in"
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:return "out"
	elif event is InputEventMouseMotion and mouse_down and enabled:
		turn(event.relative*.0033)
	elif event is InputEventScreenTouch:
		if not event.pressed:
			if event.index==left_touch:
				left_touch= -1
				finger_move=Vector2.ZERO
				dash_touch=false
			if event.index==aim_touch:aim_touch= -1
		elif enabled:
			if event.position.x<size.x*.445 and left_touch<0:
				left_touch=event.index
				finger_origin=event.position
			elif aim_touch<0:aim_touch=event.index
	elif event is InputEventScreenDrag and enabled:
		if event.index==left_touch:
			finger_move=(event.position-finger_origin)/minf(118.,size.y*.138)
			dash_touch=finger_move.length()>1.246
			finger_move=finger_move.limit_length()
		elif event.index==aim_touch:turn(event.relative*.00374)
	return ""

func _axis(first:int,second:int) -> Vector2:
	var v:=Vector2(sticks.get(first,0.),sticks.get(second,0.))
	var len:=v.length()
	return v.normalized()*clampf((len-.19)/.81,0.,1.)

func _held(key:int,alt:=KEY_NONE) -> float:
	return 1. if keys.has(key) or keys.has(alt) else .0

func demand() -> Vector2:
	var input:=Vector2(_held(KEY_D)-_held(KEY_A),_held(KEY_S)-_held(KEY_W))
	input+=_axis(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)+finger_move
	return input.limit_length()

func _attempt(to:Vector3) -> bool:
	var y:float=area.floor_height(to)
	if not is_finite(y) or absf(position.y-y)>.253:return false
	to.y=y
	if not area.topology.can_step(to):return false
	position=to
	floor_contacts+=1
	return true

func advance(dt:float,immediate:=false) -> float:
	if not enabled:return 0.
	var aim:=Vector2(_held(KEY_RIGHT)-_held(KEY_LEFT),_held(KEY_DOWN)-_held(KEY_UP))+_axis(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
	turn(aim*dt*1.981)
	var input:=demand()
	jogging=keys.has(KEY_SHIFT) or dash_touch or joy_run or sticks.get(JOY_AXIS_TRIGGER_RIGHT,.0)>.5
	var pace:=9.04 if jogging else speed
	var dir:=Vector3(input.x,0,input.y).rotated(Vector3.UP,yaw)
	var target:=dir*pace
	velocity=target if immediate else velocity.move_toward(target,(28. if target.length_squared()>.1 else 36.)*dt)
	var parts:=maxi(1,ceili(velocity.length()*dt/.154))
	var delta:=velocity*dt/parts
	var moved:=.0
	if delta.length_squared()>.0000000001:
		for i in parts:
			var before:=position
			swept_contacts+=1
			if not _attempt(before+delta):
				slide_contacts+=1
				if absf(delta.x)>.00001:_attempt(position+Vector3(delta.x,0,0))
				if absf(delta.z)>.00001:_attempt(position+Vector3(0,0,delta.z))
			moved+=position.distance_to(before)
	total+=moved
	stride+=moved
	area.look_yaw=yaw
	area.set_focus(position)
	return moved

func step_due() -> bool:
	if stride-last_step>(1.38 if jogging else .918):
		last_step=stride
		return true
	return false
