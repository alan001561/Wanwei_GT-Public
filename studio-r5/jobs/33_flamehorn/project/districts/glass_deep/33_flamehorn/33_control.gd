extends RefCounted
## 输入只供独立层。松开、失焦、切图、断开控制器都复位，不修改 InputMap。
const KEYS:={KEY_W:"up",KEY_A:"left",KEY_S:"down",KEY_D:"right",KEY_UP:"up",KEY_LEFT:"left",KEY_DOWN:"down",KEY_RIGHT:"right",KEY_SHIFT:"run",KEY_SPACE:"dodge",KEY_Q:"swap",KEY_E:"use",KEY_F:"feed",KEY_R:"finish",KEY_J:"attack",KEY_K:"guard",KEY_TAB:"guide",KEY_H:"help",KEY_M:"map",KEY_ESCAPE:"escape",KEY_B:"mute",KEY_N:"night",KEY_L:"detail",KEY_F5:"save",KEY_F9:"read",KEY_G:"align",KEY_ENTER:"resume",KEY_X:"quit"}
const PAD:={JOY_BUTTON_A:"use",JOY_BUTTON_B:"dodge",JOY_BUTTON_X:"attack",JOY_BUTTON_Y:"feed",JOY_BUTTON_LEFT_SHOULDER:"guard",JOY_BUTTON_RIGHT_SHOULDER:"swap",JOY_BUTTON_DPAD_UP:"finish",JOY_BUTTON_DPAD_RIGHT:"guide",JOY_BUTTON_DPAD_DOWN:"detail",JOY_BUTTON_DPAD_LEFT:"night",JOY_BUTTON_LEFT_STICK:"run",JOY_BUTTON_RIGHT_STICK:"align",JOY_BUTTON_START:"help",JOY_BUTTON_BACK:"map"}
const BUTTONS:={"attack":"击","dodge":"闪","guard":"挡","use":"取","swap":"换","feed":"食","finish":"终","map":"图","night":"夜","run":"快","help":"？","guide":"路","align":"向"}
var taps:={}
var held:={}
var axes:={}
var look:=Vector2.ZERO
var wheel:=0.
var fingers:={}
var walk_id:=-1
var view_id:=-1
var base:=Vector2.ZERO
var stick:=Vector2.ZERO
var touch:=false
var controller:=false
var recognized:=false
var last_mouse:=Vector2.ZERO
var drag_map:=Vector2.ZERO
var pinch:=0.
var panning:=false
var done:=false

func reset() -> void:
	taps.clear();held.clear();axes.clear();fingers.clear();look=Vector2.ZERO;wheel=0.
	walk_id=-1;view_id=-1;stick=Vector2.ZERO;drag_map=Vector2.ZERO;pinch=0.;panning=false

func trigger(label: String,pressed: bool) -> void:
	if pressed:
		if not held.has(label):taps[label]=true
		held[label]=true
	else:held.erase(label)

func centers(view: Vector2) -> Dictionary:
	var w:=view.x;var h:=view.y
	return {"attack":Vector2(w-106,h-130),"dodge":Vector2(w-249,h-82),"guard":Vector2(w-79,h-282),"use":Vector2(w-230,h-226),"feed":Vector2(w-368,h-121),"swap":Vector2(w-344,h-253),"finish":Vector2(w-203,h-362),"night":Vector2(w-257,68),"map":Vector2(w-71,68),"help":Vector2(w-164,68),"run":Vector2(104,h-284),"guide":Vector2(w-364,68),"align":Vector2(w-460,68)}

func radius(key: String) -> float:
	if key in ["map","night","help","guide","align"]:return 36.
	return 67. if key=="attack" else 49.

func on_event(e: InputEvent,view: Vector2,overlay: String) -> void:
	if e is InputEventKey and not e.echo:
		var code:int=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if not KEYS.has(code):return
		controller=false;trigger(KEYS[code],e.pressed)
	elif e is InputEventMouseMotion:
		last_mouse=e.position
		if overlay=="map" and panning:drag_map+=e.relative
		elif overlay.is_empty():look+=e.relative*.00252
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			panning=e.pressed
			if overlay.is_empty():trigger("attack",e.pressed)
		elif e.button_index==MOUSE_BUTTON_RIGHT:trigger("guard",e.pressed)
		elif e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_UP:wheel+=1.
		elif e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_DOWN:wheel-=1.
	elif e is InputEventJoypadButton:
		controller=true
		if PAD.has(e.button_index):trigger(PAD[e.button_index],e.pressed)
	elif e is InputEventJoypadMotion:
		controller=true;axes[e.axis]=e.axis_value
		if e.axis==JOY_AXIS_TRIGGER_RIGHT:trigger("attack",e.axis_value>.519)
		if e.axis==JOY_AXIS_TRIGGER_LEFT:trigger("guard",e.axis_value>.519)
	elif e is InputEventScreenTouch:
		touch=true;controller=false
		if e.pressed:
			var key:=""
			for action in centers(view):
				if e.position.distance_to(centers(view)[action])<=radius(action)+4.:
					key=action;break
			if overlay=="ended":key="resume"
			if overlay=="help":key="help"
			if overlay=="map" and not key in ["map","guide"]:key="pan"
			if key=="pan":pass
			elif not key.is_empty():trigger(key,true)
			elif e.position.x<view.x*.425 and walk_id<0:walk_id=e.index;base=e.position;key="walk"
			elif view_id<0:view_id=e.index;key="look"
			fingers[e.index]=[key,e.position]
		elif fingers.has(e.index):
			var key: String=fingers[e.index][0];fingers.erase(e.index);pinch=0.
			if e.index==walk_id:walk_id=-1;stick=Vector2.ZERO
			if e.index==view_id:view_id=-1
			var keep:=false
			for entry in fingers.values():
				if entry[0]==key:keep=true
			if not keep:trigger(key,false)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		fingers[e.index][1]=e.position
		if overlay=="map":
			if fingers.size()==2:
				var both:=fingers.values()
				var length2:float=both[0][1].distance_to(both[1][1])
				if pinch>0.:wheel+=.025*(length2-pinch)
				pinch=length2
			else:drag_map+=e.relative
		elif e.index==walk_id:stick=((e.position-base)/89.).limit_length(1.)
		elif e.index==view_id:look+=e.relative*.0049

func _axis(x: int,y: int) -> Vector2:
	var raw:=Vector2(axes.get(x,0.),axes.get(y,0.))
	if raw.length()<.184:return Vector2.ZERO
	return raw.normalized()*clampf((raw.length()-.184)/.816,0.,1.)

func camera_delta(dt: float) -> Vector2:
	var change:=look+_axis(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)*dt*2.155
	look=Vector2.ZERO;return change

func command(yaw: float) -> Dictionary:
	var key:=Vector2(float(held.has("right"))-float(held.has("left")),float(held.has("down"))-float(held.has("up")))
	var axes33:=(key+stick+_axis(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)).limit_length(1.)
	var result:=taps.duplicate();taps.clear()
	result.walk=Vector3(axes33.x,0,axes33.y).rotated(Vector3.UP,yaw)
	result.aim=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	result.run=held.has("run") or (touch and stick.length()>.959)
	result.guard=held.has("guard")
	if result.has("finish"):result.retry=true
	return result
