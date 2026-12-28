extends RefCounted

var held := {}
var move_finger := -1
var look_finger := -1
var start := Vector2.ZERO
var touch_motion := Vector2.ZERO
var touch_visible := false
var look := Vector2.ZERO
var pad := -1
var pad_move := Vector2.ZERO
var pad_look := Vector2.ZERO
var pad_fast := false
var look_active := false
var zoom := 0.0

func clear() -> void:
	held.clear()
	move_finger = -1
	look_finger = -1
	touch_motion = Vector2.ZERO
	look = Vector2.ZERO
	pad_move = Vector2.ZERO
	pad_look = Vector2.ZERO
	pad_fast = false
	look_active = false
	zoom = 0.0
	pad = -1

func motion() -> Vector2:
	var keys := Vector2(
		int(held.has(KEY_D) or held.has(KEY_RIGHT))-int(held.has(KEY_A) or held.has(KEY_LEFT)),
		int(held.has(KEY_S) or held.has(KEY_DOWN))-int(held.has(KEY_W) or held.has(KEY_UP)))
	return (keys+pad_move+touch_motion).limit_length(1.0)

func speed_up() -> bool:
	return held.has(KEY_SHIFT) or pad_fast or touch_motion.length()>.9

func on_button(pos: Vector2, size: Vector2) -> bool:
	return pos.distance_to(size-Vector2(105,112))<=64.0

func route(e: InputEvent, size: Vector2, captured: bool) -> String:
	if e is InputEventKey:
		var key: Key = e.physical_keycode if e.physical_keycode!=KEY_NONE else e.keycode
		if e.echo:
			return ""
		if not e.pressed:
			held.erase(key)
			return ""
		held[key]=true
		pad=-1
		match key:
			KEY_E, KEY_ENTER: return "use"
			KEY_F5: return "save"
			KEY_F9: return "load"
			KEY_ESCAPE, KEY_F1: return "pause"
			KEY_N: return "night"
			KEY_L: return "detail"
			KEY_M: return "mute"
			KEY_TAB: return "map"
			KEY_R: return "home"
			KEY_H: return "hide"
			KEY_C: return "align"
	elif e is InputEventMouseMotion:
		if captured or look_active:
			look+=e.relative*.0032
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			look_active=e.pressed
		if e.pressed:
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP: zoom-=.37
				MOUSE_BUTTON_WHEEL_DOWN: zoom+=.37
				MOUSE_BUTTON_LEFT:
					if not touch_visible:
						return "use"
	elif e is InputEventJoypadMotion:
		pad=e.device
		var v: float = signf(e.axis_value)*maxf(0.0,(absf(e.axis_value)-.18)/.82)
		match e.axis:
			JOY_AXIS_LEFT_X: pad_move.x=v
			JOY_AXIS_LEFT_Y: pad_move.y=v
			JOY_AXIS_RIGHT_X: pad_look.x=v
			JOY_AXIS_RIGHT_Y: pad_look.y=v
	elif e is InputEventJoypadButton:
		pad=e.device
		if e.button_index==JOY_BUTTON_RIGHT_SHOULDER:
			pad_fast=e.pressed
		if e.pressed:
			match e.button_index:
				JOY_BUTTON_A:return "use"
				JOY_BUTTON_B,JOY_BUTTON_START:return "pause"
				JOY_BUTTON_Y:return "map"
				JOY_BUTTON_X:return "align"
				JOY_BUTTON_DPAD_UP:return "save"
				JOY_BUTTON_DPAD_DOWN:return "load"
				JOY_BUTTON_DPAD_LEFT:return "night"
				JOY_BUTTON_DPAD_RIGHT:return "detail"
	elif e is InputEventScreenTouch:
		touch_visible=true
		if e.pressed:
			if e.position.y<92 and e.position.x>size.x-139:
				return "pause"
			if e.position.y<127 and e.position.x<315:
				return "map"
			if on_button(e.position,size):
				return "use"
			if e.position.x<size.x*.46 and move_finger<0:
				move_finger=e.index
				start=e.position
			elif look_finger<0:
				look_finger=e.index
		else:
			if e.index==move_finger:
				move_finger=-1
				touch_motion=Vector2.ZERO
			if e.index==look_finger:
				look_finger=-1
	elif e is InputEventScreenDrag:
		if e.index==move_finger:
			touch_motion=((e.position-start)/89.0).limit_length(1.0)
		elif e.index==look_finger:
			look+=e.relative*.0044
	return ""
