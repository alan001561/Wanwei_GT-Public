extends Node3D
## 仅在隔离演示中构造行走、输入、环境、相机和档案。模块自身不依赖演示。
const Steps = preload("26_steps.gd")
const Guide = preload("26_guide.gd")
const Diary = preload("26_diary.gd")
const Sound = preload("26_listen.gd")
const Overlay = preload("26_overlay.gd")
const Salt = preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
const HOME:=Vector3(-8192,-228,4096)
const ZONE:=Vector3.UP
@export var approved_guest: PackedScene
@onready var region: Node3D = $"26_saltchime"
@onready var camera: Camera3D = $"26_镜头"
@onready var daylight: DirectionalLight3D = $"26_潮光"
var atmosphere := Environment.new()
var player:=Steps.new()
var guide:=Guide.new()
var score:=Sound.new()
var diary: RefCounted
var hud:=Overlay.new()
var installed:=false
var overlay:=""
var page_cursor:=0
var cursor_visible:=false
var near:={}
var option:=0
var options:=[]
var choice:=0
var work_line:=""
var arrow:={}
var story_id:=0
var book_origin:=false
var local_map:=true
var yaw:=.737
var pitch:=.235
var distance:=4.24
var boom:=4.24
var target_night:=0.
var keys:={}
var axes:={}
var blocked_buttons:={}
var active_input:=true
var quick:=false
var pad_mode:=false
var touch_mode:=false
var stick:=Vector2.ZERO
var stick_start:=Vector2.ZERO
var stick_id:=-1
var look_id:=-1
var drag_mouse:=false
var velocity:=Vector3.ZERO
var last_site:=""
var step_accum:=0.
var hud_due:=0.
var crumbs:=[]
var rays:=0
var camera_override:=false
var test_mode:=false
var leaving:=false

func _ready() -> void:
	if not region.loaded:
		push_error("本区母件未完成加载")
		return
	$"26_洞室".environment=atmosphere
	atmosphere.background_mode=Environment.BG_COLOR
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	atmosphere.tonemap_mode=Environment.TONE_MAPPER_ACES
	atmosphere.tonemap_white=4.62
	atmosphere.fog_enabled=true
	atmosphere.fog_mode=Environment.FOG_MODE_EXPONENTIAL
	atmosphere.fog_density=.0054
	atmosphere.fog_light_energy=.73
	atmosphere.fog_sky_affect=1.
	atmosphere.fog_aerial_perspective=.14
	atmosphere.ambient_light_sky_contribution=0.
	guide.setup(region)
	player.setup(region)
	add_child(player)
	if approved_guest:
		var guest:=approved_guest.instantiate() as Node3D
		if guest: player.attach_actor(guest)
	add_child(score)
	if not score.setup(): push_error("26_music.bin 音轨初始化失败")
	region.activity.connect(_happened)
	region.batch_ready.connect(_ready_batch)
	$"26_路书".add_child(hud)
	hud.setup(self)
	Input.joy_connection_changed.connect(_pad_changed)
	installed=true
	if test_mode:
		diary=Diary.new("26_demo_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec()))
	else:
		diary=Diary.new()
		get_tree().auto_accept_quit=false
	if "--low" in OS.get_cmdline_user_args(): region.set_low_detail(true)
	if "--touch" in OS.get_cmdline_user_args() or DisplayServer.is_touchscreen_available(): touch_mode=true
	apply_lighting()
	var old: Dictionary=diary.inspect(region)
	if not old.is_empty():
		load_saved()
	elif not diary.faults.is_empty():
		hud.say("旧记录未能读回，已从盐渡出发",false)
	else:
		hud.say("沿滴卤声找泉眼，也可以先过桥看看")
	refresh()
	rig(.016,true)
	if not test_mode and "--guest" in OS.get_cmdline_user_args():
		print("26_saltchime 独立试玩就绪 · ",player.feet()," · 入口来源 ",("有效档" if not old.is_empty() else "新旅")," · 轻装 ",region.low," · 已接外部人物 ",is_instance_valid(player.actor))

func apply_lighting() -> void:
	var night: float=region.night
	atmosphere.background_color=Color("395777").lerp(Color("10233f"),night)
	atmosphere.ambient_light_color=Color("b4ccdb").lerp(Color("7091bb"),night)
	atmosphere.ambient_light_energy=lerpf(.83,.59,night)
	atmosphere.fog_light_color=Color("62859f").lerp(Color("2c4869"),night)
	atmosphere.tonemap_exposure=lerpf(.978,1.01,night)
	daylight.light_energy=lerpf(.93,.48,night)
	daylight.light_color=Color("fff2d9").lerp(Color("96c3f4"),night)
	daylight.shadow_enabled=not region.low
	camera.far=320. if region.low else 448.

func _input(e: InputEvent) -> void:
	if not installed or not active_input or leaving: return
	if e.is_action_pressed("ui_cancel") and e is InputEventKey and not e.echo:
		command("back")
		return
	if e is InputEventKey:
		if e.echo: return
		touch_mode=false
		pad_mode=false
		var key: int=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if e.pressed:
			if overlay!="" and key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
				change_cursor(1 if key in [KEY_DOWN,KEY_RIGHT] else -1)
				return
			keys[key]=true
			var bind: String = {KEY_E:"use",KEY_ENTER:"use",KEY_Q:"prev",KEY_R:"next",KEY_M:"map",KEY_G:"goal",KEY_B:"book",KEY_H:"help",KEY_L:"detail",KEY_N:"night",KEY_V:"mute",KEY_J:"mono",KEY_F5:"save",KEY_F9:"load",KEY_TAB:"zoom"}.get(key,"")
			if bind!="": command(bind)
		else:
			keys.erase(key)
	elif e is InputEventMouseButton:
		if e.pressed: cursor_visible=false
		if e.button_index==MOUSE_BUTTON_RIGHT:
			drag_mouse=e.pressed and overlay==""
		if e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			var verb:=hud.button_at(e.position)
			if verb!="": command(verb)
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if overlay=="map":
				local_map=e.button_index==MOUSE_BUTTON_WHEEL_UP
			else:
				distance=clampf(distance+(-.39 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .39),1.35,6.8)
	elif e is InputEventMouseMotion and drag_mouse:
		look(e.relative*.0047)
	elif e is InputEventJoypadButton:
		pad_mode=true
		touch_mode=false
		if not e.pressed:
			blocked_buttons.erase(e.button_index)
		elif not blocked_buttons.has(e.button_index):
			blocked_buttons[e.button_index]=true
			if e.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
				change_cursor(1 if e.button_index in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT] else -1)
				return
			var k: String = {JOY_BUTTON_A:"use",JOY_BUTTON_B:"back",JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next",JOY_BUTTON_Y:"map",JOY_BUTTON_X:"goal",JOY_BUTTON_START:"help",JOY_BUTTON_BACK:"book"}.get(e.button_index,"")
			if k!="": command(k)
	elif e is InputEventJoypadMotion:
		var value: float=e.axis_value
		if overlay!="": return
		if absf(value)>.28:
			pad_mode=true
			touch_mode=false
		axes[e.axis]=clampf(value,-1.,1.)
	elif e is InputEventScreenTouch:
		touch_mode=true
		pad_mode=false
		cursor_visible=false
		if not e.pressed:
			if stick_id==e.index:
				stick_id=-1
				stick=Vector2.ZERO
			if look_id==e.index: look_id=-1
		else:
			var verb:=hud.button_at(e.position)
			if verb!="":
				command(verb)
			elif overlay=="":
				if e.position.x<get_viewport().get_visible_rect().size.x*.47 and stick_id<0:
					stick_id=e.index
					stick_start=e.position
				elif look_id<0:
					look_id=e.index
	elif e is InputEventScreenDrag:
		if e.index==stick_id:
			stick=((e.position-stick_start)/maxf(1.,75.*hud.ratio)).limit_length()
		elif e.index==look_id:
			look(e.relative*.0048)

func look(delta: Vector2) -> void:
	if overlay!="" or camera_override: return
	yaw=wrapf(yaw-delta.x,-PI,PI)
	pitch=clampf(pitch+delta.y,-.52,1.014)

func clear_input() -> void:
	keys.clear()
	axes.clear()
	blocked_buttons.clear()
	drag_mouse=false
	quick=false
	stick=Vector2.ZERO
	stick_id=-1
	look_id=-1
	velocity=Vector3.ZERO

func _pad_changed(_device: int, connected: bool) -> void:
	if not connected:
		clear_input()
		pad_mode=false
		cursor_visible=false

func pad_vector(x: int,y: int) -> Vector2:
	var v:=Vector2(axes.get(x,0.),axes.get(y,0.)).limit_length()
	var radius:=v.length()
	if radius<=.16: return Vector2.ZERO
	return v*((radius-.16)/(.84*radius))

func page_commands() -> Array:
	if overlay=="help": return ["night","detail","mute","mono","save","load","new"]
	var list:=[]
	if overlay=="map":
		for i in Guide.DEST.size(): list.append("goal"+str(i))
	elif overlay=="book":
		for i in 12:
			if int(region.workshop.s.seen)&(1<<i): list.append("story"+str(i))
	return list

func page_focus() -> String:
	if not cursor_visible: return ""
	var list:=page_commands()
	return "" if list.is_empty() else list[posmod(page_cursor,list.size())]

func change_cursor(step: int) -> void:
	var list:=page_commands()
	if list.is_empty(): return
	page_cursor=posmod(page_cursor+step,list.size())
	cursor_visible=true
	score.hear("yes",player.feet())
	hud.queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		clear_input()
		active_input=false
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		active_input=true
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST and installed:
		command("back")
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and installed and not test_mode:
		end_visit()

func end_visit() -> void:
	if leaving:
		return
	leaving=true
	clear_input()
	score.stop_streams()
	await get_tree().create_timer(.15).timeout
	score.shutdown()
	get_tree().quit()

func page(next: String) -> void:
	clear_input()
	overlay=next
	cursor_visible=pad_mode
	page_cursor=choice if next=="map" else 0
	hud.click_targets.clear()
	region.set_process(not next in ["confirm","result","new"])
	hud.queue_redraw()

func _physics_process(delta: float) -> void:
	if not installed or camera_override: return
	var move:=Vector2.ZERO
	var fast:=false
	if active_input and overlay=="":
		var turn:=Vector2(int(keys.has(KEY_RIGHT))-int(keys.has(KEY_LEFT)),int(keys.has(KEY_DOWN))-int(keys.has(KEY_UP)))
		turn+=pad_vector(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		if turn.length_squared()>.0001: look(turn*delta*2.08)
		move=Vector2(int(keys.has(KEY_D))-int(keys.has(KEY_A)),int(keys.has(KEY_S))-int(keys.has(KEY_W)))
		move+=pad_vector(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)+stick
		fast=keys.has(KEY_SHIFT) or quick or axes.get(JOY_AXIS_TRIGGER_LEFT,0.)>.52
	move=move.limit_length()
	var q: Vector3=player.feet()-HOME
	var way_speed:=11.9 if absf(q.x)>63. or absf(q.z)>62. else 7.3
	var wish:=Basis(Vector3.UP,yaw)*Vector3(move.x,0,move.y)*(way_speed if fast else 3.9)
	velocity=velocity.move_toward(wish,(25.7 if wish.length_squared()>.01 else 32.2)*delta)
	var actual:=0.
	if velocity.length_squared()>.002:
		actual=player.go(velocity*delta)
		step_accum+=actual
		if step_accum>=(1.596 if fast else .89):
			score.step(fast)
			step_accum=0.
		region.set_focus(player.feet())
	player.locomotion(actual/delta,velocity,delta)
	rig(delta)
	hud_due-=delta
	if hud_due<=0.:
		refresh()

func _process(delta: float) -> void:
	if not installed: return
	if not is_equal_approx(region.night,target_night):
		region.set_night(move_toward(region.night,target_night,delta*.72))
		apply_lighting()
	score.mix_audio(delta,region,player.feet())
	for j in range(crumbs.size()-1,-1,-1):
		var piece: Array=crumbs[j]
		piece[3]+=delta
		var time: float=piece[3]
		if time>=.34:
			piece[0].queue_free()
			crumbs.remove_at(j)
		else:
			piece[0].position=piece[1]+time*piece[2]+Vector3.DOWN*4.905*time*time
			piece[0].rotate_y(4.*delta)
			piece[0].scale=Vector3.ONE*.048*(1.-time/.34)

func rig(delta: float, cut: bool = false) -> void:
	if camera_override: return
	var focus: Vector3=player.feet()+Vector3.UP*1.514
	var forward:=Vector3(-sin(yaw),0,-cos(yaw))
	var side:=Vector3(cos(yaw),0,-sin(yaw))
	var ray: Vector3=(-forward*cos(pitch)+Vector3.UP*sin(pitch)).normalized()
	var limit:=distance
	var space:=get_world_3d().direct_space_state
	for offset in [Vector3.ZERO,side*.179,-side*.179,Vector3.UP*.135,Vector3.DOWN*.129]:
		var a: Vector3=focus+offset
		var cast:=PhysicsRayQueryParameters3D.create(a,a+ray*distance,3)
		cast.hit_back_faces=true
		cast.hit_from_inside=true
		var hit:=space.intersect_ray(cast)
		rays+=1
		if not hit.is_empty():
			limit=minf(limit,maxf(.17,a.distance_to(hit.position)-.185))
	boom=limit if cut or limit<boom else lerpf(boom,limit,1.-exp(-delta*5.6))
	camera.position=focus+ray*boom
	camera.look_at(focus+forward*.484,ZONE)

func refresh() -> void:
	hud_due=.096
	near=region.nearby(player.feet())
	var id: String=near.get("kind","")+str(near.get("i",0))
	if id!=last_site: option=0
	last_site=id
	options=guide.choices(near)
	option=clampi(option,0,maxi(0,options.size()-1))
	work_line=guide.progress(near)
	arrow=guide.pointer(player.feet(),choice)
	hud.queue_redraw()

func _happened(kind: String, at: Vector3, words: String) -> void:
	hud.say(words)
	score.hear(kind,at)
	if kind in ["draw","rake","pour","lift","relay","serve","pickle"]:
		var start:=at+Vector3.UP*(.93 if kind in ["lift","relay","serve","pickle"] else .39)
		for k in 7:
			var a:=float(k)*2.39
			var piece:=MeshInstance3D.new()
			piece.name="26_盐屑"+str(k)
			piece.mesh=region.art.read_mesh("26_bloom_0")
			piece.position=start
			piece.scale=Vector3.ONE*.04
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(piece)
			crumbs.append([piece,start,Vector3(.54*cos(a),1.2+.15*(k%3),.54*sin(a)),0.])

func _ready_batch(kind: String, index: int, at: Vector3) -> void:
	if player.feet().distance_to(at)>26. or overlay!="" or leaving: return
	if kind=="pool":
		hud.say(Salt.POOL_NAMES[index]+"池起了盐花  ·  退水后可以走到池底")
		score.hear("salt",at)
	else:
		hud.say("火熄了  ·  可以收起三撮"+Salt.SALT[index]+"盐")
		score.hear("dish",at)
	refresh()

func save_here() -> bool:
	var good: bool=diary.write(region,player.feet(),yaw)
	hud.say("行旅与工序已经记下" if good else "此处不能归档，请在平稳地面重试",good)
	return good

func load_saved() -> void:
	var restored: Dictionary=diary.resume_from_disk(region)
	if restored.is_empty():
		hud.say("尚无可继续的行旅，原地保留当前进度",false)
		return
	player.feet_at(restored.feet)
	yaw=restored.yaw
	region.set_focus(player.feet())
	target_night=region.night
	apply_lighting()
	page("")
	refresh()
	rig(.016,true)
	hud.say("回到上回歇脚处" if diary.faults.is_empty() else "有记录损坏，已恢复有效记录",diary.faults.is_empty())

func begin_anew() -> void:
	# 新旅程另选档位，绝不删除旧档；重新启动会寻找最近使用的本组档位。
	diary.new_group()
	player.feet_at(HOME)
	yaw=.737
	pitch=.235
	target_night=0.
	choice=0
	region.restore(region.workshop.fresh())
	region.set_focus(HOME)
	region.set_night(0.)
	apply_lighting()
	page("")
	rig(.016,true)
	refresh()
	hud.say("新的盐路已展开，旧档仍保留")

func command(verb: String) -> void:
	if not installed or verb=="": return
	if overlay=="result":
		match verb:
			"quit","use":
				if not test_mode: end_visit()
			"back": page("")
		return
	if verb=="back":
		if overlay=="story" and book_origin:
			page("book")
			book_origin=false
		elif overlay=="":
			page("help")
		else:
			page("")
		return
	if verb=="use":
		var focused:=page_focus()
		if overlay=="confirm":
			if save_here(): page("result")
		elif overlay=="new":
			begin_anew()
		elif not focused.is_empty():
			command(focused)
		elif overlay!="":
			command("back")
		else:
			use_current()
		return
	if overlay in ["confirm","new","story"]: return
	if verb.begins_with("story"):
		var id:=int(verb.substr(5))
		if id>=0 and id<12 and int(region.workshop.s.seen)&(1<<id):
			book_origin=true
			story_id=id
			page("story")
		return
	if verb.begins_with("goal"):
		choice=(choice+1)%Guide.DEST.size() if verb=="goal" else clampi(int(verb.substr(4)),0,Guide.DEST.size()-1)
		hud.say(Guide.DEST[choice])
		if overlay=="map" and verb!="goal": page("")
		refresh()
		return
	match verb:
		"map","book","help":
			if verb=="map" and overlay!="map":
				var q: Vector3=player.feet()-HOME
				local_map=absf(q.x)<62. and absf(q.z)<63.
			page("" if overlay==verb else verb)
		"night": target_night=1.-target_night
		"detail":
			region.set_low_detail(not region.low)
			apply_lighting()
			hud.say("轻装  ·  精简近景与阴影" if region.low else "已还原全部细节")
		"mute":
			score.silence(not score.muted)
			hud.say("已静音" if score.muted else "听见河声了")
		"mono":
			score.monaural(not score.mono)
			hud.say("单声道" if score.mono else "空间声")
		"load": load_saved()
		"new": page("new")
		"save": save_here()
		"sprint": quick=not quick
		"zoom":
			if overlay=="map": local_map=not local_map
		"next","prev":
			if overlay=="map":
				local_map=not local_map
			elif overlay in ["book","help"]:
				change_cursor(1 if verb=="next" else -1)
			elif not options.is_empty() and overlay=="":
				option=posmod(option+(1 if verb=="next" else -1),options.size())
				score.hear("yes",player.feet())
		"home":
			choice=1
			hud.say("已记下回路，沿罗盘指引折返")
		"finish":
			if region.nearby(player.feet()).get("kind","")=="return":
				page("confirm")
		"chime":
			score.hear("chime",player.feet())
			hud.say("一声落进河里，三声回到桥上")
	refresh()

func use_current() -> void:
	refresh()
	if options.is_empty():
		hud.say("靠近木闸、灯下的工位或旧物再试",false)
		return
	var item: Array=options[option]
	var op: String=item[1]
	if op in ["finish","chime","night","home","book","map","save"]:
		command(op)
		return
	var num:=int(item[2])
	if op=="read" and int(region.workshop.s.seen)&(1<<num):
		story_id=num
		book_origin=false
		page("story")
		return
	var result: Dictionary=region.interact(player.feet(),op,num,region.workshop.s.serial+1)
	if not result.ok:
		hud.say(result.message,false)
		score.hear("no",player.feet())
	elif op=="read":
		story_id=num
		book_origin=false
		page("story")
	if result.ok:
		option=0
	refresh()
