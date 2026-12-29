extends Node3D

const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const Walker=preload("40_walker.gd")
const Saves=preload("40_save.gd")
const HUD=preload("40_hud.gd")
const Mixer=preload("40_mixer.gd")
const Guide=preload("40_guide.gd")

@onready var district:Node3D=get_node("40_bluecloth")
var walker=Walker.new()
var guide=Guide.new()
var hud=HUD.new()
var mixer=Mixer.new()
var archive
var settings:Environment
var beam:DirectionalLight3D
var bounce:DirectionalLight3D
var traveller_root:Node3D
var testing:=false
var ready_for_play:=false
var finished:=false
var pressed:Dictionary={}
var joy:Dictionary={}
var dragging:=false
var chart_drag:=false
var walk_finger:=-1
var view_finger:=-1
var touch_origin:=Vector2.ZERO
var touch_axis:=Vector2.ZERO
var touch_enabled:=false
var selected:=0
var current_key:=""
var no_interface:=false
var last_signal:Dictionary={}
var controls_blocked:=false
var input_count:=0
var total_time:=0.
var step_allowed:=true
var look_sensitivity:=.00265
var prompt_stack:=[]
var last_speed:=0.
var day:=0
var initial_canvas:=Vector2i.ZERO

func _ready() -> void:
	archive=Saves.new(testing)
	initial_canvas=get_window().content_scale_size
	get_window().size_changed.connect(_adapt_canvas)
	_adapt_canvas()
	_environment()
	traveller_root=Node3D.new()
	traveller_root.position=Paths.ORIGIN
	traveller_root.name="40_演示客体"
	add_child(traveller_root)
	walker.name="40_行走"
	traveller_root.add_child(walker)
	walker.prepare(district)
	guide.setup(district)
	mixer.name="40_演示声道"
	add_child(mixer)
	var layer:=CanvasLayer.new()
	layer.name="40_行街提示"
	add_child(layer)
	layer.add_child(hud)
	hud.initialize(self)
	touch_enabled=DisplayServer.is_touchscreen_available()
	district.street_event.connect(_story)
	Input.joy_connection_changed.connect(_pad_changed)
	get_window().focus_exited.connect(clear_input)
	if not testing and not archive.files().is_empty():_resume()
	_sync_light()
	ready_for_play=true
	guide.update(walker.position,true)
	_targets()
	if not testing and DisplayServer.get_name()=="headless" and OS.get_cmdline_user_args().has("--guest"):
		print("40 独立演示就绪 岛内位置 ",walker.global_position," 声音资源 ",mixer.streams.size()," 接口锚点 ",district.anchors().size()," 窗口后端 ",DisplayServer.get_name())

func _adapt_canvas() -> void:
	# 只在独立演示内调整逻辑画布。竖屏和小横屏不再把同一套字缩到九像素。
	var window:=get_window()
	var screen:=window.size
	var canvas:=Vector2i(1440,900)
	if screen.x<1024 or screen.y<640:
		canvas=Vector2i(960,600)
	elif screen.x<1260 or screen.y<788:
		canvas=Vector2i(1200,750)
	if window.content_scale_size==canvas:return
	window.content_scale_size=canvas
	if ready_for_play and hud.menu.visible:hud.call_deferred("dialog",hud.menu_mode)

func _environment() -> void:
	var scene:=WorldEnvironment.new()
	scene.name="40_洞中空气"
	settings=Environment.new()
	settings.background_mode=Environment.BG_COLOR
	settings.background_color=Color("142439")
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	settings.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	settings.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	settings.tonemap_exposure=1.
	settings.fog_enabled=true
	settings.fog_density=.0092
	settings.fog_light_color=Color("506982")
	settings.fog_light_energy=.61
	settings.fog_sun_scatter=.076
	scene.environment=settings
	add_child(scene)
	beam=DirectionalLight3D.new()
	beam.name="40_裂隙主光"
	beam.rotation_degrees=Vector3(-48.,-31.,0.)
	beam.shadow_enabled=true
	beam.directional_shadow_max_distance=53.
	beam.shadow_bias=.046
	beam.shadow_normal_bias=1.62
	add_child(beam)
	bounce=DirectionalLight3D.new()
	bounce.name="40_石壁暖反射"
	bounce.rotation_degrees=Vector3(-21.,141.,0.)
	bounce.light_color=Color("ffcc96")
	bounce.light_specular=.21
	bounce.shadow_enabled=false
	add_child(bounce)
	_sync_light()

func _sync_light() -> void:
	var n:float=district.life.state.night
	settings.ambient_light_color=Color("bcc9ce").lerp(Color("99b3d4"),n)
	settings.ambient_light_energy=lerpf(.72,.525,n)
	settings.fog_light_color=Color("7e8f9d").lerp(Color("38516e"),n)
	settings.fog_density=lerpf(.0067,.0103,float(district.life.state.rain))
	beam.light_color=Color("ffd2a5").lerp(Color("a7c7ec"),n)
	beam.light_energy=lerpf(1.11,.57,n)
	bounce.light_energy=lerpf(.279,.154,n)
	beam.shadow_enabled=not district.low_detail

func clear_input() -> void:
	pressed.clear()
	joy.clear()
	walk_finger=-1
	view_finger=-1
	touch_axis=Vector2.ZERO
	dragging=false
	chart_drag=false
	selected=0
	if is_instance_valid(walker):walker.speed=Vector2.ZERO

func _pad_changed(_id:int,_connected:bool) -> void:clear_input()

func _targets() -> void:
	prompt_stack=district.available(walker.global_position)
	if prompt_stack.is_empty():
		selected=0
		current_key=""
	elif current_key!=prompt_stack[0].key:
		current_key=prompt_stack[0].key
		selected=0
	elif selected>=prompt_stack.size():selected=0

func current_prompt() -> String:
	if prompt_stack.is_empty():return ""
	var which:=posmod(selected,prompt_stack.size())
	var label:String=district.life.prompt(prompt_stack[which])
	if prompt_stack.size()>1:label+="   %d/%d"%[which+1,prompt_stack.size()]
	return label

func heading_text() -> String:
	var p:Vector3=walker.position
	if p.y< -1. and absf(p.x)<66. and p.z< -22. and p.z> -28.:return "青石暗沟"
	for r in Paths.ROOMS:
		if signf(p.x-r[0])==r[2] and absf(p.x-r[0])<r[6] and absf(p.z-r[1])<r[3]*.5:return r[4]
	if absf(p.x)<42. and p.z> -66. and p.z<12.:
		if p.z>1.:return "避雨坪"
		if p.x< -15.:return Paths.STREETS[0]
		if p.x>15.:return Paths.STREETS[2]
		return "靛雨灯街" if p.z> -9. else Paths.STREETS[1]
	if p.x< -2005.:return "西口 · 缠溪"
	if p.z>1999.:return "南口 · 篷渡"
	if p.z< -171.:return "听水上廊"
	if p.x< -591. and p.z>420. and p.z<1291.:return "引水旧渠"
	if p.z>62. and p.x> -720.:return "雨梁峪"
	return "缠溪栈"

func _story(event:Dictionary) -> void:
	last_signal=event
	hud.message(event.text)
	mixer.cue(event.cue)
	if event.id=="exit":
		clear_input()
		hud.dialog("end")
	elif event.id=="wayback":guide.select("return")
	elif event.id in ["furl","borrow","carry","served","collected","finished"]:guide.select("story")
	guide.update(walker.position,true)

func _save() -> bool:
	var ok:bool=archive.save(district,walker)
	hud.message("已另存一份归程记录。" if ok else archive.last_error)
	if ok:mixer.cue("chime")
	return ok

func _resume() -> bool:
	clear_input()
	var ok:bool=archive.resume(district,walker)
	if ok:
		hud.message("已跳过损坏记录，回到最近的完整一程。" if not archive.history.is_empty() else "已回到靛雨灯街。")
		guide.select("story")
		guide.update(walker.position,true)
		_sync_light()
		_targets()
	else:hud.message(archive.last_error)
	return ok

func menu_action(action:String) -> void:
	clear_input()
	hud.dialog("")
	match action:
		"save":_save()
		"load":_resume()
		"finish":
			if _save():
				finished=true
				if not testing:get_tree().quit()
		"new":hud.dialog("fresh")
		"settings":hud.dialog("settings")
		"back":hud.dialog("menu")
		"fresh":
			district.life.reset()
			district.restore(district.snapshot())
			walker.reset_at(Vector3.ZERO,0.,-.096)
			guide.select("story")
			guide.update(Vector3.ZERO,true)
			hud.message("从避雨坪出发，旧记录已保留。")
		"contrast","mute","detail","rain","night":command(action)
		"steady":
			walker.reduced_motion=not walker.reduced_motion
			hud.message("镜头起伏已减弱。" if walker.reduced_motion else "镜头起伏已恢复。")
		"help":hud.show_help=false

func command(key:String) -> void:
	input_count+=1
	match key:
		"use":
			_targets()
			district.use_near(walker.global_position,selected)
			_targets()
		"pick":
			if not prompt_stack.is_empty():selected=(selected+1)%prompt_stack.size()
		"fold":district.fold_umbrella()
		"guide":
			guide.cycle()
			guide.update(walker.position,true)
			hud.message("引路 · "+guide.title)
		"chart":
			clear_input()
			hud.set_map(not hud.map_open)
		"center":hud.chart_center=Vector2(walker.position.x,walker.position.z)
		"overview":hud.overview()
		"plus":hud.zoom(1.31)
		"minus":hud.zoom(.7634)
		"menu":
			clear_input()
			if hud.map_open:hud.set_map(false)
			elif not hud.show_help:hud.show_help=true
			else:hud.dialog("" if hud.menu.visible else "menu")
		"help":
			clear_input()
			hud.show_help=not hud.show_help
		"contrast":
			hud.full_contrast=not hud.full_contrast
			hud.message("高对比提示已开。" if hud.full_contrast else "已恢复细线提示。")
		"detail":
			district.set_low_detail(not district.low_detail)
			_sync_light()
			hud.message("轻量细节。" if district.low_detail else "完整细节。")
		"mute":
			mixer.mute(not mixer.silent)
			hud.message("三路静音。" if mixer.silent else "声音已恢复。")
		"camera":
			walker.set_view(walker.distance_mode+1)
			hud.message(["近看","肩后 · 近","肩后 · 远"][walker.distance_mode])
		"rain":
			district.set_raining(not district.life.state.raining)
			hud.message("细雨将至。" if district.life.state.raining else "雨势渐歇。")
		"night":
			day=(day+1)%3
			district.set_night([.86,.16,.49][day])
			_sync_light()
			hud.message(["灯夜","天光","薄暮"][day])
		"save":_save()
		"load":_resume()
	hud.queue_redraw()

func _button(index:int) -> void:
	if hud.menu.visible:
		if index==JOY_BUTTON_A:
			var focused:Control=get_viewport().gui_get_focus_owner()
			get_viewport().set_input_as_handled()
			if focused is Button and focused in hud.menu_buttons and not focused.disabled:
				focused.pressed.emit()
		elif index in [JOY_BUTTON_B,JOY_BUTTON_START]:
			get_viewport().set_input_as_handled()
			command("menu")
		return
	if not hud.show_help and not hud.map_open:
		command("help")
		return
	if hud.map_open:
		match index:
			JOY_BUTTON_B,JOY_BUTTON_Y:command("chart")
			JOY_BUTTON_LEFT_SHOULDER:command("minus")
			JOY_BUTTON_RIGHT_SHOULDER:command("plus")
			JOY_BUTTON_A:command("center")
			JOY_BUTTON_X:command("guide")
			JOY_BUTTON_BACK:command("overview")
		return
	var map:={JOY_BUTTON_A:"use",JOY_BUTTON_B:"fold",JOY_BUTTON_X:"pick",JOY_BUTTON_Y:"chart",JOY_BUTTON_LEFT_SHOULDER:"camera",JOY_BUTTON_RIGHT_SHOULDER:"guide",JOY_BUTTON_START:"menu",JOY_BUTTON_BACK:"help",JOY_BUTTON_DPAD_UP:"rain",JOY_BUTTON_DPAD_DOWN:"night"}
	if map.has(index):command(map[index])

func _key(key:int) -> void:
	if key==KEY_ESCAPE:
		command("menu")
		return
	if hud.menu.visible:return
	if hud.map_open:
		match key:
			KEY_M:command("chart")
			KEY_G:command("guide")
			KEY_F:command("center")
			KEY_TAB:command("overview")
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD:command("plus")
			KEY_MINUS,KEY_KP_SUBTRACT:command("minus")
		return
	if not hud.show_help:
		if key in [KEY_H,KEY_ENTER,KEY_SPACE]:command("help")
		return
	var bindings:={KEY_E:"use",KEY_Q:"pick",KEY_U:"fold",KEY_M:"chart",KEY_G:"guide",KEY_L:"detail",KEY_T:"rain",KEY_N:"night",KEY_C:"camera",KEY_F5:"save",KEY_F9:"load",KEY_H:"help",KEY_V:"contrast",KEY_B:"mute"}
	if bindings.has(key):command(bindings[key])

func _input(event:InputEvent) -> void:
	if not ready_for_play or controls_blocked:return
	if event is InputEventKey:
		if event.echo:return
		hud.pad_mode=false
		var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		pressed[key]=event.pressed
		if event.pressed:_key(key)
		return
	if event is InputEventJoypadButton:
		hud.pad_mode=true
		if event.button_index==JOY_BUTTON_LEFT_STICK:pressed[KEY_SHIFT]=event.pressed
		if event.pressed:_button(event.button_index)
		if event.button_index==JOY_BUTTON_A:get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion:
		joy[event.axis]=event.axis_value if absf(event.axis_value)>.176 else 0.
		return
	if hud.menu.visible:return
	if event is InputEventScreenTouch:
		touch_enabled=true
		if event.pressed:
			if not hud.show_help and not hud.map_open:
				command("help")
				return
			for key in hud.touch_regions:
				if hud.touch_regions[key].has_point(event.position):
					command(key)
					return
			if not hud.map_open and event.position.x<hud.size.x*.5 and walk_finger<0:
				walk_finger=event.index
				touch_origin=event.position
				touch_axis=Vector2.ZERO
			elif view_finger<0:view_finger=event.index
		else:
			if event.index==walk_finger:
				walk_finger=-1
				touch_axis=Vector2.ZERO
			if event.index==view_finger:view_finger=-1
	elif event is InputEventScreenDrag:
		if event.index==walk_finger:touch_axis=((event.position-touch_origin)/72.).limit_length()
		elif event.index==view_finger:
			if hud.map_open:hud.pan(event.relative)
			else:walker.look(event.relative*.00414)
	elif event is InputEventMagnifyGesture and hud.map_open:
		hud.zoom(event.factor,event.position)
	elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if hud.map_open:chart_drag=event.pressed
			else:dragging=event.pressed
		elif hud.map_open and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			hud.zoom(1.24 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.24,event.position)
	elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if hud.map_open and chart_drag:hud.pan(event.relative)
		elif dragging:walker.look(event.relative*look_sensitivity)

func _axis(a:int,b:int) -> float:
	return float(int(pressed.get(a,false))-int(pressed.get(b,false)))

func _physics_process(dt:float) -> void:
	if not ready_for_play:return
	drive_frame(dt)

func drive_frame(dt:float) -> void:
	total_time+=dt
	mixer.update(district,walker.position,dt)
	_sync_light()
	if controls_blocked or hud.menu.visible:return
	var input:=Vector2(_axis(KEY_D,KEY_A),_axis(KEY_S,KEY_W))+Vector2(joy.get(JOY_AXIS_LEFT_X,0.),joy.get(JOY_AXIS_LEFT_Y,0.))+touch_axis
	var look:=Vector2(_axis(KEY_RIGHT,KEY_LEFT),_axis(KEY_DOWN,KEY_UP))+Vector2(joy.get(JOY_AXIS_RIGHT_X,0.),joy.get(JOY_AXIS_RIGHT_Y,0.))
	if hud.map_open:
		if input.length_squared()>.001:hud.pan(input*dt* -519.)
		if absf(look.y)>.13:hud.zoom(exp(-look.y*dt*1.422))
		return
	if not hud.show_help:return
	if look.length_squared()>.001:walker.look(look*dt*1.88)
	walker.drive(input,pressed.get(KEY_SHIFT,false) or touch_axis.length()>.966,dt)
	if not walker.last_noise.is_empty():mixer.cue(walker.last_noise)
	_targets()
	guide.update(walker.position)

func _exit_tree() -> void:
	ready_for_play=false
	clear_input()
	var window:=get_window()
	if window!=null and window.size_changed.is_connected(_adapt_canvas):
		window.size_changed.disconnect(_adapt_canvas)
		window.content_scale_size=initial_canvas
