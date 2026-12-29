extends Node3D
## 本地独立试玩。宿主只实例化 module.tscn，完全不依赖这一层。
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const Eco=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const Ledger=preload("res://demo/30_journal.gd")
const Guide=preload("res://demo/30_guide.gd")
const Start:=Map.BASE
const NS:=Map.NS
const MIN_ARM:=1.72
const MAX_ARM:=7.5
const KEYWORDS:={KEY_E:"use",KEY_Q:"choose",KEY_R:"move",KEY_F:"split",KEY_F5:"save",KEY_F9:"load",
	KEY_L:"lighting",KEY_V:"low",KEY_M:"mute",KEY_TAB:"guide",KEY_H:"return",KEY_ESCAPE:"menu"}
const PAD:={JOY_BUTTON_A:"use",JOY_BUTTON_X:"choose",JOY_BUTTON_Y:"move",JOY_BUTTON_B:"split",
	JOY_BUTTON_START:"menu",JOY_BUTTON_BACK:"guide",JOY_BUTTON_LEFT_SHOULDER:"return",JOY_BUTTON_RIGHT_SHOULDER:"save"}
@onready var region=$"30_honeyreef"
@onready var walker:CharacterBody3D=$Walker
@onready var lens:Camera3D=$Lens
@onready var air:Environment=$Air.environment
@onready var light:DirectionalLight3D=$ThroughHoney
@onready var fill:DirectionalLight3D=$WaterReturn
@onready var hud=$Letters/Folio
@onready var sound=$Hearing
var journal:Ledger
var guide:=Guide.new()
var test_id:=""
var startup:="初到"
var menu:=false
var show_hint:=true
var turn:=0.
var tilt:=-.147
var arm:=4.21
var current_arm:=arm
var ceiling:=SphereShape3D.new()
var probe:=PhysicsShapeQueryParameters3D.new()
var last_safe:=Start
var feet_since_step:=0.
var pace:=Vector3.ZERO
var key_state:={}
var axes:={}
var drag:=false
var look_finger:=-1
var walk_finger:=-1
var menu_confirm:=""
var can_quit:=true
var ended:=false
var tracking_actor:Node3D
var focused:=true
var pad_id:=-1

func _ready() -> void:
	# 无窗口调用绝不打开本地玩家册。
	if DisplayServer.get_name()=="headless" and test_id=="": test_id="smoke_"+str(OS.get_process_id())
	journal=Ledger.new(test_id)
	guide.build(region.atlas.country)
	region.happened.connect(sound.hit)
	Input.joy_connection_changed.connect(_on_controller)
	ceiling.radius=.192
	probe.shape=ceiling
	probe.collision_mask=1
	probe.exclude=[walker.get_rid()]
	air=air.duplicate()
	$Air.environment=air
	_set_day(0.)
	_set_detail(false)
	_spawn(Start)
	if load_game(true):
		startup="续行"
	else:
		startup="新档" if journal.rejected.is_empty() else "坏档保留"
		if startup=="新档": hud.notify("花粉飘向檐下。先去种花，也可以沿着灯走。",5.1)
		else: hud.notify("没有可读分册，已保留原卷。"+journal.error,7.)
	_menu_items()
	_camera(.0,true)
	_hud()
	if DisplayServer.get_name()=="headless":
		print("30_主场景就绪  ",startup,"  位置 ",walker.position,"  音频 ",sound.clips.size(),"  挂点 ",region.anchors().size())

func attach_actor(rig: Node3D) -> bool:
	# 由本地获准的外部人体提供自己的骨骼、朝向与动画；不构造替代外观。
	if rig==null or rig.get_parent()!=null or is_instance_valid(tracking_actor): return false
	tracking_actor=rig
	$Walker/ExternalRig.add_child(rig)
	return true

func _spawn(p: Vector3) -> void:
	walker.position=p
	last_safe=p
	walker.velocity=Vector3.ZERO
	pace=Vector3.ZERO
	feet_since_step=0.
	_clear_input()
	region.set_focus(p)
	sound.listen(p,20.)
	guide.latest=Vector3.INF
	guide.returning=false
	turn=wrapf(turn,-PI,PI)
	$Walker/ExternalRig.rotation.y=turn

func _set_day(amount: float) -> void:
	region.set_night(amount)
	var t:float=region.night
	light.light_energy=lerpf(1.38,.43,t)
	light.light_color=Color("ffcf8d").lerp(Color("c6e0f2"),t)
	fill.light_energy=lerpf(.26,.193,t)
	air.ambient_light_color=Color("bdd6e3").lerp(Color("89b8cc"),t)
	air.ambient_light_energy=lerpf(.77,.414,t)
	air.fog_light_color=Color("62888c").lerp(Color("1e3949"),t)
	air.fog_density=lerpf(.0027,.0041,t)

func _set_detail(cheap: bool) -> void:
	region.set_low_detail(cheap)
	light.shadow_enabled=not cheap
	lens.far=417. if cheap else 745.

func record() -> Dictionary:
	var feet:=walker.position
	var h:float=region.floor_height(feet)
	if is_finite(h) and absf(h-feet.y)<.15: feet.y=h
	return {"format":Ledger.FORMAT,"district":region.snapshot(),"feet":[feet.x,feet.y,feet.z],
		"yaw":turn,"pitch":tilt,"arm":arm,"night":region.night,"cheap":region.low,"quiet":sound.silent}

func save_game() -> bool:
	var ok:=journal.write(record(),region)
	if ok:
		hud.notify("本次旅程已保存。"+("巢箱仍在手里。" if region.sim.s.carrying!="" else ""))
		sound.hit("save")
	else:
		hud.notify("没有写入新卷。"+journal.error)
	return ok

func load_game(automatic: bool=false) -> bool:
	var state:=journal.read_latest(region)
	if state.is_empty():
		if not automatic: hud.notify("现场保持原样。"+journal.error,5.)
		return false
	if not region.restore(state.district):
		hud.notify("读档失败。"+region.problem)
		return false
	turn=state.yaw
	tilt=state.pitch
	arm=state.arm
	_set_day(state.night)
	_set_detail(state.cheap)
	sound.mute(state.quiet)
	_spawn(Vector3(state.feet[0],state.feet[1],state.feet[2]))
	region.village.animate(0.)
	_camera(0.,true)
	var status:="接着上次的旅程。" if journal.rejected.is_empty() else "上一卷已恢复。跳过 "+journal.rejected[0]
	if region.sim.s.carrying!="": status+=" 巢箱仍在手里。"
	hud.notify(status,5.4)
	return true

func _fresh() -> void:
	region.sim.reset()
	turn=0.
	tilt=-.147
	arm=4.21
	_spawn(Start)
	region.village.animate(0.)
	_camera(0.,true)
	hud.notify("从入口起步。之前的存档仍然保留。")

func _near_home() -> bool:
	return walker.position.distance_to(Start+Map.RET)<=3.1

func finish() -> bool:
	if not _near_home():
		hud.notify("请到入口共食桌旁保存并结束。也可以随时单独留档。")
		return false
	if not save_game(): return false
	ended=true
	if can_quit: get_tree().quit()
	return true

func _menu_items() -> void:
	hud.buttons=[
		["menu","继续行走"],["save","现在留档"],
		["load","读最近一卷"],["return","引路回桌"],
		["lighting","点亮晨光" if region.night>.5 else "入夜看灯"],["low","恢复精细" if region.low else "切换轻量"],
		["mute","开启声音" if sound.silent else "静音"],["guide","收起引路" if show_hint else "展开引路"],
		["new","从入口开新档"],["end","保存并结束" if _near_home() else "查看返程"]]
	for b in hud.buttons:
		if menu_confirm==b[0]: b[1]="再按确认"

func _pause(next: bool) -> void:
	menu=next
	menu_confirm=""
	_clear_input()
	region.set_physics_process(not menu)
	hud.selected=0
	hud.timer=0.
	_menu_items()
	_hud()

func act(action: String) -> bool:
	if action=="": return false
	if action=="menu":
		_pause(not menu)
		return true
	if menu and action in ["new","load","end"] and menu_confirm!=action and (action!="end" or _near_home()):
		menu_confirm=action
		_menu_items()
		hud.notify("再按一次确认，或选择继续行走。")
		return false
	menu_confirm=""
	var ok:=true
	match action:
		"new":
			_pause(false)
			_fresh()
		"save": ok=save_game()
		"load":
			if menu: _pause(false)
			ok=load_game()
		"end":
			if _near_home(): ok=finish()
			else: return act("return")
		"guide": show_hint=not show_hint
		"return":
			if menu: _pause(false)
			show_hint=true
			guide.returning=true
			hud.notify("跟着青色方向标，沿来路返回共食桌。")
		"lighting": _set_day(0. if region.night>.5 else 1.)
		"low": _set_detail(not region.low)
		"mute": sound.mute(not sound.silent)
		"use","choose","move","split":
			if menu: return false
			var key:String=region.nearest(walker.position)
			if key.begins_with(NS+"stop_") and action=="use": return act("return")
			var result:Dictionary=region.interact(walker.position,action,key)
			hud.notify(result.message,6.6 if result.event=="read" else 3.28)
			ok=result.ok
			if ok and pad_id>=0 and result.event in ["gather","share","place","cook"]:
				Input.start_joy_vibration(pad_id,.181,.052,.076)
		_: return false
	_menu_items()
	_hud()
	return ok

func _camera(dt: float, instant:=false) -> void:
	var pivot:=walker.position+Vector3.UP*1.486
	var basis:=Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,tilt)
	var offset:=basis.z*arm+basis.x*.246
	probe.transform=Transform3D(Basis.IDENTITY,pivot)
	probe.motion=offset
	var state:=walker.get_world_3d().direct_space_state
	var hit:=state.cast_motion(probe)
	var reach:=maxf(.105,offset.length()*hit[0]-.053)
	if instant or current_arm>reach: current_arm=reach
	else: current_arm=lerpf(current_arm,reach,1.-exp(-dt*7.42))
	lens.global_transform=Transform3D(basis,pivot+offset.normalized()*current_arm)
	if is_instance_valid(tracking_actor): tracking_actor.visible=current_arm>.92

func _hud() -> void:
	var sim=region.sim
	var local:=walker.position-Start
	var toward:=guide.choose(sim,local)
	var goal:Vector3=toward[1]+Start
	var v:=goal-walker.position
	var pointer:=Vector2.INF
	if show_hint and not lens.is_position_behind(goal+Vector3.UP*1.4) and v.length()<73.:
		pointer=lens.unproject_position(goal+Vector3.UP*1.4)
	var family:Dictionary=sim.in_hand()
	var carry:="" if family.is_empty() else "携带%s  ·  封蜜 %d   待封 %d"%[Eco.STYLES[family.style],family.stock,family.pending]
	var prompt:=guide.prompt(region,region.nearest(walker.position),hud.pad,hud.touch_mode)
	var at:=Vector2(local.x,local.z)
	hud.model={
		"menu":menu,"menu_note":"最近分册  "+journal.opened if journal.opened!="" else "尚未留档",
		"paths":guide.paths,"ports":guide.pins,"pos":at,"look":Vector2(-sin(turn),-cos(turn)),
		"bag":"蜜 %d    糖 %d    种  %s"%[sim.s.honey,sim.s.sweet,Eco.FLOWERS[sim.s.variety]],
		"season":Eco.SEASONS[sim.s.season],"carry":carry,"prompt":prompt[0],"detail":prompt[1],
		"track":show_hint,"bearing":wrapf(atan2(v.x,-v.z)+turn,-PI,PI),
		"hint":toward[0]+"    %d 米"%roundi(v.length()),"marker":pointer
	}

func _tick_movement(dt: float, move: Vector2, quick: bool) -> void:
	var speed:=8.13 if quick else 4.44
	if region.sim.s.carrying!="": speed*=.809
	var wish:=Vector3(move.x,0,move.y).rotated(Vector3.UP,turn)*speed
	pace=pace.move_toward(wish,dt*(23.6 if move.length()>.01 else 32.))
	var from:=walker.position
	walker.velocity=Vector3(pace.x,-.471 if walker.is_on_floor() else maxf(-9.8,walker.velocity.y-22.*dt),pace.z)
	walker.move_and_slide()
	var h:float=region.floor_height(walker.position)
	if not is_finite(h) or absf(walker.position.y-h)>.64:
		walker.position=last_safe
		pace=Vector3.ZERO
		walker.velocity=pace
	elif not region.blocked(walker.position):
		last_safe=walker.position
	if pace.length()>.15:
		$Walker/ExternalRig.rotation.y=lerp_angle($Walker/ExternalRig.rotation.y,atan2(-pace.x,-pace.z),1.-exp(-dt*12.))
	feet_since_step+=from.distance_to(walker.position)
	if feet_since_step>(1.52 if quick else 1.24):
		var p:=walker.position-Start
		sound.hit("wood" if (p.x> -191. and p.x< -75. and absf(p.z)<9. and p.y> -1.) else "step")
		feet_since_step=0.
	region.set_focus(walker.position)

func _physics_process(dt: float) -> void:
	if not focused or menu or ended: return
	var move:=Vector2(_held(KEY_D)-_held(KEY_A),_held(KEY_S)-_held(KEY_W))
	move+=Vector2(_axis(JOY_AXIS_LEFT_X),_axis(JOY_AXIS_LEFT_Y))+hud.touch_stick
	var look:=Vector2(_axis(JOY_AXIS_RIGHT_X),_axis(JOY_AXIS_RIGHT_Y))
	look+=Vector2(_held(KEY_RIGHT)-_held(KEY_LEFT),_held(KEY_DOWN)-_held(KEY_UP))
	_orbit(look*dt*2.29)
	_tick_movement(dt,move.limit_length(),_held(KEY_SHIFT)>0. or _axis(JOY_AXIS_TRIGGER_RIGHT)>.32 or hud.touch_stick.length()>.924)
	_camera(dt)
	var d:=INF
	for key in region.sim.boxes:
		if not region.sim.resident(key).is_empty():
			d=minf(d,(walker.position-Start).distance_to(region.places[key].p))
	sound.listen(walker.position,d)
	_hud()

func _held(key: int) -> float: return 1. if key_state.has(key) else 0.
func _axis(id: int) -> float:
	var x:float=axes.get(id,0.)
	return signf(x)*maxf(0.,absf(x)-.174)/.826

func _orbit(delta: Vector2) -> void:
	turn=wrapf(turn-delta.x,-PI,PI)
	tilt=clampf(tilt-delta.y,-1.117,.548)

func _clear_input() -> void:
	key_state.clear()
	axes.clear()
	drag=false
	look_finger=-1
	walk_finger=-1
	if is_instance_valid(hud):
		hud.touched=false
		hud.touch_stick=Vector2.ZERO

func _on_controller(device: int, attached: bool) -> void:
	if not attached and device==pad_id:
		pad_id=-1
		_clear_input()
		hud.pad=false

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focused=false
		_clear_input()
		if is_node_ready() and not menu: _pause(true)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		focused=true
		_clear_input()

func _menu_input(key: int) -> bool:
	if not menu: return false
	var shift:int={KEY_UP:-2,KEY_DOWN:2,KEY_LEFT:-1,KEY_RIGHT:1}.get(key,0)
	if shift!=0:
		hud.selected=posmod(hud.selected+shift,hud.buttons.size())
		menu_confirm=""
		_menu_items()
		return true
	if key==KEY_ENTER or key==KEY_SPACE:
		act(hud.buttons[hud.selected][0])
		return true
	return false

func _input(e: InputEvent) -> void:
	if not focused or ended or not is_node_ready(): return
	if e is InputEventKey:
		var key:int=e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
		if not e.pressed:
			key_state.erase(key)
			return
		if e.echo: return
		hud.pad=false
		hud.touch_mode=false
		if _menu_input(key): return
		if KEYWORDS.has(key): act(KEYWORDS[key])
		elif not menu: key_state[key]=true
	elif e is InputEventJoypadMotion:
		if not menu: axes[e.axis]=e.axis_value
		if absf(e.axis_value)>.3:
			pad_id=e.device
			hud.pad=true
			hud.touch_mode=false
	elif e is InputEventJoypadButton and e.pressed:
		pad_id=e.device
		hud.pad=true
		hud.touch_mode=false
		if menu:
			var button:int={JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
				JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER}.get(e.button_index,0)
			if _menu_input(button): return
			if e.button_index==JOY_BUTTON_B:
				_pause(false)
				return
		if PAD.has(e.button_index): act(PAD[e.button_index])
	elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			var command:String=hud.hit(e.position) if e.pressed else ""
			if command!="":
				act(command)
				return
			drag=e.pressed and not menu
		elif e.pressed and not menu and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			arm=clampf(arm+(-.45 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .45),MIN_ARM,MAX_ARM)
	elif e is InputEventMouseMotion and drag and not menu: _orbit(e.relative*.0044)
	elif e is InputEventScreenTouch:
		hud.touch_mode=true
		hud.pad=false
		if e.pressed and not e.canceled:
			var cmd:String=hud.hit(e.position)
			if cmd!="":
				act(cmd)
				return
			if menu: return
			if e.position.x<hud.size.x*.47 and walk_finger<0:
				walk_finger=e.index
				hud.touch_origin=e.position
				hud.touched=true
			elif look_finger<0: look_finger=e.index
		else:
			if e.index==walk_finger:
				walk_finger=-1
				hud.touch_stick=Vector2.ZERO
				hud.touched=false
			if e.index==look_finger: look_finger=-1
	elif e is InputEventScreenDrag and not menu:
		if e.index==walk_finger: hud.touch_stick=((e.position-hud.touch_origin)/75.).limit_length()
		if e.index==look_finger: _orbit(e.relative*.0048)
