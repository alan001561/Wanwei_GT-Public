extends RefCounted
## 按设备跟踪按下、离开与取消。只处理本地试玩层事件，不改项目输入映射。
const COMMANDS := {
	KEY_E:"primary",KEY_Q:"secondary",KEY_R:"tertiary",KEY_F:"soil",KEY_T:"lift",KEY_B:"border",
	KEY_ESCAPE:"back",KEY_TAB:"book",KEY_J:"book",KEY_M:"map",KEY_H:"help",
	KEY_V:"mute",KEY_L:"low",KEY_N:"night",KEY_G:"guide",KEY_C:"cycle",KEY_F5:"save"}
const PAD := {JOY_BUTTON_A:"primary",JOY_BUTTON_X:"secondary",JOY_BUTTON_Y:"tertiary",
	JOY_BUTTON_B:"back",JOY_BUTTON_RIGHT_SHOULDER:"lift",JOY_BUTTON_LEFT_SHOULDER:"soil",
	JOY_BUTTON_START:"book",JOY_BUTTON_BACK:"map",JOY_BUTTON_DPAD_UP:"guide",
	JOY_BUTTON_DPAD_DOWN:"cycle",JOY_BUTTON_DPAD_LEFT:"save",JOY_BUTTON_DPAD_RIGHT:"border",JOY_BUTTON_LEFT_STICK:"fast"}
var demo
var keys:={}
var axes:={}
var fast:=false
var dragging:=false
var joystick:=-1
var rotating:=-1

func clear() -> void:
	keys.clear()
	axes.clear()
	fast=false
	dragging=false
	joystick=-1
	rotating=-1
	demo.hud.pad_delta=Vector2.ZERO
	demo.hud.pad_origin=Vector2(-1,-1)
	demo.hud.hovered=""

func movement() -> Vector2:
	var keyboard:=Vector2(
		float(keys.has(KEY_D) or keys.has(KEY_RIGHT))-float(keys.has(KEY_A) or keys.has(KEY_LEFT)),
		float(keys.has(KEY_S) or keys.has(KEY_DOWN))-float(keys.has(KEY_W) or keys.has(KEY_UP)))
	var stick:=Vector2(axes.get(JOY_AXIS_LEFT_X,0.),axes.get(JOY_AXIS_LEFT_Y,0.))
	if stick.length()<.18:stick=Vector2.ZERO
	return (stick+keyboard+Vector2(demo.hud.pad_delta)).limit_length(1.)

func look() -> Vector2:
	var stick:=Vector2(axes.get(JOY_AXIS_RIGHT_X,0.),axes.get(JOY_AXIS_RIGHT_Y,0.))
	return stick.limit_length(1.) if stick.length()>.15 else Vector2.ZERO

func running() -> bool:
	return fast or keys.has(KEY_SHIFT) or axes.get(JOY_AXIS_TRIGGER_RIGHT,0.)>.61

func turn(delta: Vector2,mult: float=.0034) -> void:
	demo.turn_until=0.
	demo.yaw-=delta.x*mult
	demo.pitch=clampf(demo.pitch+delta.y*mult,-.5,.99)

func browse(code: int) -> bool:
	var ui=demo.hud
	if not ui.open:return false
	var maxrow: int=ui.row_count()
	if code in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:
		ui.show_tab(ui.tab+(-1 if code in [KEY_A,KEY_LEFT] else 1))
		return true
	if code in [KEY_W,KEY_UP,KEY_S,KEY_DOWN]:
		ui.row=posmod(ui.row+(-1 if code in [KEY_W,KEY_UP] else 1),maxrow)
		return true
	if code in [KEY_ENTER,KEY_E]:
		if ui.tab==3:
			if ui.map_mode==0:demo.command("route_"+"WENSA"[ui.row])
			elif ui.map_mode==1:demo.command("room_"+str(ui.row))
			else:demo.command("stop_"+str(ui.row))
		elif ui.tab==4:demo.command(["night","low","mute","tips","save","home"][ui.row])
		else:demo.command(["select_seed","find_bed","find_story"][ui.tab])
		return true
	if ui.tab==3 and code==KEY_R:
		demo.command("map_next")
		return true
	if ui.tab==0 and code in [KEY_R,KEY_G]:
		demo.command("find_wild" if code==KEY_R else "find_herb")
		return true
	if ui.tab==3 and code>=KEY_1 and code<=KEY_4:
		demo.command("route_"+"WENS"[code-KEY_1])
		return true
	if ui.tab==0 and code==KEY_Q:
		demo.command("select_cut")
		return true
	return false

func accept(event: InputEvent) -> void:
	var ui=demo.hud
	if demo.off_focus:return
	if event is InputEventScreenTouch and event.pressed:
		ui.controller=false
		ui.touches=true
	elif (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value)>.25):
		if joystick<0 and rotating<0:
			ui.controller=true
			ui.touches=false
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION):
		ui.controller=false
		if joystick<0 and rotating<0:ui.touches=false
	if event is InputEventKey:
		var code: int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if not event.pressed:
			keys.erase(code)
			return
		if event.echo:return
		if ui.summary:
			demo.command("quit" if code==KEY_ENTER else "continue")
			return
		if browse(code):return
		if COMMANDS.has(code):demo.command(COMMANDS[code])
		elif not ui.open:keys[code]=true
	elif event is InputEventMouseButton:
		if event.device==InputEvent.DEVICE_ID_EMULATION:return
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			dragging=false
			if not event.pressed:return
			var cmd: String=ui.hit(event.position)
			if cmd!="":
				demo.command(cmd)
				return
			dragging=not ui.open and not ui.summary
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var sg: int=-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1
			if ui.open:ui.row=posmod(ui.row+sg,ui.row_count())
			else:demo.distance=clampf(demo.distance+sg*.48,1.42,7.51)
	elif event is InputEventMouseMotion:
		if event.device==InputEvent.DEVICE_ID_EMULATION:return
		ui.hovered=ui.hit(event.position)
		if dragging and not ui.open:turn(event.relative)
	elif event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			if event.index==joystick:
				joystick=-1
				ui.pad_delta=Vector2.ZERO
				ui.pad_origin=Vector2(-1,-1)
			if event.index==rotating:rotating=-1
			return
		var cmd: String=ui.hit(event.position)
		if not cmd.is_empty():
			demo.command(cmd)
			return
		if ui.open or ui.summary:return
		var at: Vector2=ui.local_pt(event.position)
		if at.x<674 and joystick<0:
			joystick=event.index
			ui.pad_origin=at
		elif rotating<0:rotating=event.index
	elif event is InputEventScreenDrag:
		if event.index==joystick:ui.pad_delta=((ui.local_pt(event.position)-ui.pad_origin)/93.).limit_length(1.)
		elif event.index==rotating:turn(event.relative,.004)
	elif event is InputEventJoypadMotion:
		if not ui.open and not ui.summary:axes[event.axis]=event.axis_value
	elif event is InputEventJoypadButton and event.pressed:
		var b: int=event.button_index
		if ui.summary:
			demo.command("quit" if b==JOY_BUTTON_START else "continue")
			return
		if ui.open:
			if ui.tab==0 and b==JOY_BUTTON_RIGHT_STICK:
				demo.command("find_herb")
				return
			var codes:={JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
				JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_E,
				JOY_BUTTON_X:KEY_Q,JOY_BUTTON_Y:KEY_R,JOY_BUTTON_LEFT_SHOULDER:KEY_LEFT,JOY_BUTTON_RIGHT_SHOULDER:KEY_RIGHT}
			if codes.has(b) and browse(codes[b]):return
		if PAD.has(b):demo.command(PAD[b])
