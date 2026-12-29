extends RefCounted
## 演示输入只消费当前窗口的事件，不注册全局 InputMap。

var held: Dictionary={}
var down: Dictionary={}
var fingers: Dictionary={}
var move_touch:=-1
var look_touch:=-1
var touch_base:=Vector2.ZERO
var touch_axis:=Vector2.ZERO
var move_stick:=Vector2.ZERO
var look_stick:=Vector2.ZERO
var pad_run:=false
var dragging:=false
var rotation_delta:=Vector2.ZERO
var wheel:=0.
var touch_seen:=false
var device:="keyboard"
var suspended:=false

const KEYS:={
	KEY_E:"interact",KEY_X:"cancel",KEY_SPACE:"jump",KEY_F5:"save",KEY_F9:"load",
	KEY_N:"night",KEY_L:"detail",KEY_M:"mute",KEY_H:"guide",KEY_ESCAPE:"back",
	KEY_ENTER:"confirm",KEY_R:"center",KEY_TAB:"help"
}
const PAD:={
	JOY_BUTTON_A:"interact",JOY_BUTTON_B:"cancel",JOY_BUTTON_X:"jump",JOY_BUTTON_Y:"guide",
	JOY_BUTTON_START:"back",JOY_BUTTON_RIGHT_STICK:"center",JOY_BUTTON_DPAD_UP:"help"
}

func clear() -> void:
	held.clear()
	down.clear()
	fingers.clear()
	move_touch=-1
	look_touch=-1
	touch_axis=Vector2.ZERO
	touch_base=Vector2.ZERO
	move_stick=Vector2.ZERO
	look_stick=Vector2.ZERO
	pad_run=false
	dragging=false
	rotation_delta=Vector2.ZERO
	wheel=0.

func move() -> Vector2:
	if suspended:
		return Vector2.ZERO
	var horizontal:=float(held.has(KEY_D) or held.has(KEY_RIGHT))-float(held.has(KEY_A) or held.has(KEY_LEFT))
	var vertical:=float(held.has(KEY_S) or held.has(KEY_DOWN))-float(held.has(KEY_W) or held.has(KEY_UP))
	return (Vector2(horizontal,vertical)+touch_axis+move_stick).limit_length()

func run() -> bool:
	return not suspended and (held.has(KEY_SHIFT) or pad_run or touch_axis.length()>.91)

func turn(dt: float) -> Vector2:
	var v:=rotation_delta+look_stick*707.*dt
	rotation_delta=Vector2.ZERO
	return v

func take_wheel() -> float:
	var n:=wheel
	wheel=0.
	return n

func _button(code: int, pressed: bool, verb: String) -> String:
	if not pressed:
		down.erase(code)
		return ""
	if down.has(code):
		return ""
	down[code]=true
	return verb

static func touch_buttons(size: Vector2) -> Dictionary:
	return {"interact":size-Vector2(98,148),"cancel":size-Vector2(252,103),
		"jump":size-Vector2(109,297),"back":Vector2(size.x-79,76)}

func handle(event: InputEvent,size: Vector2) -> String:
	if suspended:
		return ""
	if event is InputEventKey:
		if event.echo:
			return ""
		device="keyboard"
		var k: int=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if event.pressed:
			held[k]=true
		else:
			held.erase(k)
		return _button(k,event.pressed,KEYS.get(k,""))
	if event is InputEventMouseButton:
		if event.device==InputEvent.DEVICE_ID_EMULATION:
			return ""
		if event.button_index==MOUSE_BUTTON_RIGHT:
			dragging=event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			wheel+=-.375 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .375
	if event is InputEventMouseMotion and dragging:
		rotation_delta+=event.relative
	if event is InputEventJoypadButton:
		device="pad"
		if event.button_index==JOY_BUTTON_LEFT_SHOULDER:
			pad_run=event.pressed
		return _button(-100-event.button_index,event.pressed,PAD.get(event.button_index,""))
	if event is InputEventJoypadMotion:
		var value: float=event.axis_value
		var dead:=.18
		value=0. if absf(value)<dead else signf(value)*(absf(value)-dead)/(1.-dead)
		if value!=0.:
			device="pad"
		match event.axis:
			JOY_AXIS_LEFT_X:move_stick.x=value
			JOY_AXIS_LEFT_Y:move_stick.y=value
			JOY_AXIS_RIGHT_X:look_stick.x=value
			JOY_AXIS_RIGHT_Y:look_stick.y=value
	if event is InputEventScreenTouch:
		touch_seen=true
		device="touch"
		if not event.pressed or event.canceled:
			fingers.erase(event.index)
			if event.index==move_touch:
				move_touch=-1
				touch_axis=Vector2.ZERO
			elif event.index==look_touch:
				look_touch=-1
			return ""
		if fingers.has(event.index):
			return ""
		fingers[event.index]=event.position
		var buttons:=touch_buttons(size)
		for verb in buttons:
			if event.position.distance_to(buttons[verb])<61.:
				return verb
		if event.position.x<size.x*.44 and move_touch<0:
			move_touch=event.index
			touch_base=event.position
		elif look_touch<0:
			look_touch=event.index
	if event is InputEventScreenDrag and fingers.has(event.index):
		if event.index==move_touch:
			touch_axis=((event.position-touch_base)/102.).limit_length()
		elif event.index==look_touch:
			rotation_delta+=event.relative*1.72
	return ""
