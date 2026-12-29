extends RefCounted

## 全部命令从真实 InputEvent 进入。演示不改宿主 InputMap，不占用外部进程按键。
const KEYS:={
	KEY_E:"use", KEY_F:"look", KEY_Q:"previous", KEY_SPACE:"use", KEY_ENTER:"ok",
	KEY_ESCAPE:"menu", KEY_TAB:"menu", KEY_M:"map", KEY_R:"rain", KEY_T:"night",
	KEY_L:"quality",KEY_H:"hint",KEY_C:"contrast",KEY_V:"mute",KEY_G:"return",KEY_N:"trail",
	KEY_F5:"save",KEY_F9:"load",KEY_MINUS:"out",KEY_EQUAL:"in",KEY_PLUS:"in",
	KEY_UP:"up",KEY_DOWN:"down",KEY_RIGHT:"right",KEY_LEFT:"left",
	KEY_W:"up",KEY_A:"left",KEY_S:"down",KEY_D:"right"
}
const PAD:={
	JOY_BUTTON_A:"use",JOY_BUTTON_B:"cancel",JOY_BUTTON_X:"look",JOY_BUTTON_Y:"map",
	JOY_BUTTON_START:"menu",JOY_BUTTON_BACK:"hint",JOY_BUTTON_DPAD_UP:"up",
	JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right",
	JOY_BUTTON_LEFT_SHOULDER:"out",JOY_BUTTON_RIGHT_SHOULDER:"in",JOY_BUTTON_RIGHT_STICK:"return"
}
## 与纸签同一画布坐标。横竖屏都在可见外圈内达到快步，拇指静置时保留死区。
const TOUCH_RADIUS:=74.0
const TOUCH_REST:=.063
const TOUCH_FAST:=.912
var held:={}
var buttons:={}
var axes:={}
var aim:=Vector2.ZERO
var drag:=false
var using_pad:=false
var using_touch:=false
var touch_left:=-1
var touch_right:=-1
var stick_center:=Vector2.ZERO
var stick:=Vector2.ZERO
var map_pull:=Vector2.ZERO
var cursor:=Vector2.ZERO
var tick:=0
var latch:={}

func clear() -> void:
	held.clear()
	buttons.clear()
	axes.clear()
	latch.clear()
	aim=Vector2.ZERO
	stick=Vector2.ZERO
	map_pull=Vector2.ZERO
	drag=false
	touch_left=-1
	touch_right=-1

func _stick(ax: int, ay: int) -> Vector2:
	var v:=Vector2(axes.get(ax,0.0),axes.get(ay,0.0)).limit_length(1.)
	return Vector2.ZERO if v.length()<.193 else v.normalized()*(v.length()-.193)/.807

func movement() -> Vector2:
	var x: float=float(held.has(KEY_D) or buttons.has(JOY_BUTTON_DPAD_RIGHT))-float(held.has(KEY_A) or buttons.has(JOY_BUTTON_DPAD_LEFT))
	var z: float=float(held.has(KEY_S) or buttons.has(JOY_BUTTON_DPAD_DOWN))-float(held.has(KEY_W) or buttons.has(JOY_BUTTON_DPAD_UP))
	return (Vector2(x,z)+stick+_stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)).limit_length(1.)

func turning(delta: float) -> Vector2:
	var arrows:=Vector2(float(held.has(KEY_RIGHT))-float(held.has(KEY_LEFT)),float(held.has(KEY_DOWN))-float(held.has(KEY_UP)))
	var turn:=aim+(_stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)+arrows)*delta*2.06
	aim=Vector2.ZERO
	return turn

func running() -> bool:
	return held.has(KEY_SHIFT) or buttons.has(JOY_BUTTON_LEFT_STICK) or axes.get(JOY_AXIS_TRIGGER_RIGHT,0)>.6 or stick.length()>TOUCH_FAST

func _at_button(pos: Vector2, zones: Dictionary) -> String:
	for key in zones:
		if zones[key].has_point(pos):
			return key
	return ""

func parse(e: InputEvent, size: Vector2, mode: String, zones: Dictionary) -> String:
	tick+=1
	if e is InputEventKey:
		var code: int=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if not e.pressed:
			held.erase(code)
			return ""
		if e.echo or held.has(code):
			return ""
		held[code]=true
		using_pad=false
		using_touch=false
		return KEYS.get(code,"")
	if e is InputEventJoypadButton:
		using_pad=true
		using_touch=false
		if not e.pressed:
			buttons.erase(e.button_index)
			return ""
		if buttons.has(e.button_index):return ""
		buttons[e.button_index]=true
		if mode=="map" and e.button_index==JOY_BUTTON_LEFT_STICK:return "previous"
		if mode=="map" and e.button_index==JOY_BUTTON_DPAD_UP:
			buttons.erase(e.button_index)
			return "trail"
		return PAD.get(e.button_index,"")
	if e is InputEventJoypadMotion:
		axes[e.axis]=e.axis_value
		if absf(e.axis_value)>.31:
			using_pad=true
			using_touch=false
		if mode in ["menu","rest"] and e.axis==JOY_AXIS_LEFT_Y:
			if absf(e.axis_value)<.32:latch.erase("up_down")
			if absf(e.axis_value)>.58 and not latch.has("up_down"):
				latch["up_down"]=true
				return "up" if e.axis_value<0 else "down"
		return ""
	if e is InputEventMouseButton:
		if e.device==InputEvent.DEVICE_ID_EMULATION:return ""
		cursor=e.position
		if not e.pressed:
			drag=false
			return ""
		using_pad=false
		using_touch=false
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:return "in"
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:return "out"
		if e.button_index==MOUSE_BUTTON_LEFT:
			var key:=_at_button(e.position,zones)
			if not key.is_empty():return key
		if e.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]:
			drag=true
	elif e is InputEventMouseMotion:
		cursor=e.position
		if drag:
			if mode=="map":map_pull+=e.relative
			else:aim+=e.relative*.0041
	elif e is InputEventScreenTouch:
		using_touch=true
		using_pad=false
		if not e.pressed or e.canceled:
			if e.index==touch_left:
				touch_left=-1
				stick=Vector2.ZERO
			if e.index==touch_right:touch_right=-1
			return ""
		var pos: Vector2=e.position
		var key:=_at_button(pos,zones)
		if not key.is_empty():return key
		if pos.x<size.x*.46 and touch_left<0 and mode=="play":
			touch_left=e.index
			stick_center=pos
		elif touch_right<0:touch_right=e.index
	elif e is InputEventScreenDrag:
		if e.index==touch_left:
			var d: Vector2=((e.position-stick_center)/TOUCH_RADIUS).limit_length(1.)
			stick=Vector2.ZERO if d.length()<=TOUCH_REST else d.normalized()*((d.length()-TOUCH_REST)/(1.-TOUCH_REST))
		if e.index==touch_right:
			if mode=="map":map_pull+=e.relative
			else:aim+=e.relative*.0059
	return ""
