extends RefCounted
## 触点按编号持有；抬起其中一指不会终止其他手势。手柄只接收当前设备事件。
var axes:=Vector4.ZERO
var device:=-1
var down:Dictionary={}
var touches:Dictionary={}
var pad:=Vector2.ZERO
var origin:=Vector2.ZERO
var touch_display:=false

static func icons(view:Vector2) -> Dictionary:
	var x:=view.x-83.
	var y:=view.y-91.
	return {"use":Vector2(x,y),"wind":Vector2(x-112.,y+9.),"run":Vector2(x,y-111.),"guide":Vector2(x-104.,y-97.)}

static func shape(v:Vector2) -> Vector2:
	var n:=v.length()
	return Vector2.ZERO if n<.2 else v.normalized()*clampf((n-.2)/.8,0.,1.)

func clear() -> void:
	down.clear()
	touches.clear()
	axes=Vector4.ZERO
	pad=Vector2.ZERO
	device=-1

func walking() -> Vector2:
	return (shape(Vector2(axes.x,axes.y))+pad).limit_length()

func turning() -> Vector2:
	return shape(Vector2(axes.z,axes.w))

func holding(id:String) -> bool:
	if id=="wind" and down.has(JOY_BUTTON_RIGHT_SHOULDER): return true
	if id=="run" and down.has(JOY_BUTTON_LEFT_SHOULDER): return true
	return id in touches.values()

func gamepad(e:InputEvent) -> String:
	if device>=0 and e.device!=device: return ""
	if e is InputEventJoypadMotion:
		if e.axis<0 or e.axis>3: return ""
		if device<0 and absf(e.axis_value)<.2: return ""
		axes[e.axis]=clampf(e.axis_value,-1.,1.)
		device=e.device
		touch_display=false
	elif e is InputEventJoypadButton:
		if not e.pressed:
			down.erase(e.button_index)
			return ""
		if down.has(e.button_index): return ""
		down[e.button_index]=true
		device=e.device
		touch_display=false
		match e.button_index:
			JOY_BUTTON_A: return "use"
			JOY_BUTTON_X: return "guide"
			JOY_BUTTON_START: return "resume"
			JOY_BUTTON_Y: return "save"
			JOY_BUTTON_B: return "cancel"
	return ""

func touch(e:InputEvent,view:Vector2) -> String:
	touch_display=true
	if e is InputEventScreenTouch:
		if not e.pressed or e.canceled:
			if touches.get(e.index)=="pad": pad=Vector2.ZERO
			touches.erase(e.index)
			return ""
		if touches.has(e.index): return ""
		var circles:=icons(view)
		for key:String in circles:
			if e.position.distance_to(circles[key])<=45.:
				touches[e.index]=key
				return key
		if e.position.x<view.x*.43 and not holding("pad"):
			touches[e.index]="pad"
			origin=e.position
			pad=Vector2.ZERO
		elif not holding("look"):
			touches[e.index]="look"
	elif e is InputEventScreenDrag:
		match touches.get(e.index,""):
			"pad":
				pad=shape((e.position-origin)/74.)
			"look": return "look"
	return ""
