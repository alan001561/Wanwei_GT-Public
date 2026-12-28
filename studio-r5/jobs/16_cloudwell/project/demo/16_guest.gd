extends Node3D

const Base := "res://districts/glass_deep/16_cloudwell/"
const Plan = preload(Base+"16_plan.gd")
const Water = preload(Base+"16_water.gd")
const Controls = preload("16_controls.gd")
const Journal = preload("16_journal.gd")
const Hud = preload("16_hud.gd")
const Way = preload("16_way.gd")
const CAMERA_ONLY := 1 << 19
const UP_LIMIT := 1.415
@onready var district = $District
@onready var pivot: Node3D = $Visitor
@onready var arm: SpringArm3D = $Visitor/Arm
@onready var camera: Camera3D = $Visitor/Arm/View
@onready var socket: Node3D = $Visitor/BodySocket
@onready var sun: DirectionalLight3D = $Sun
var controls := Controls.new()
var logbook := Journal.new()
var hud := Hud.new()
var directions := Way.new()
var air := Environment.new()
var velocity := Vector3.ZERO
var yaw := -.214
var pitch := -.149
var radius := 4.25
var yaw_target := -.214
var pitch_target := -.149
var step_distance := 0.0
var clock := 0.0
var dark_target := 0.0
var darkness := 0.0
var mode := "play"
var guiding := false
var headless := DisplayServer.get_name()=="headless"
var has_focus := true
var visitor: Node3D
var hand: Node3D
var nearest := {}
var guide := {}
var latest_read := ""
var export_shot := false
var guide_delay := 0.0
var travel := 0.0
var last_reply := {}
var repair_guard: StaticBody3D

func _ready() -> void:
	air.background_mode=Environment.BG_COLOR
	air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	air.tonemap_exposure=1.16
	air.tonemap_white=4.1
	air.fog_enabled=true
	air.fog_density=.0071
	air.fog_sun_scatter=.07
	air.fog_light_energy=.63
	air.ambient_light_sky_contribution=0
	$Air.environment=air
	update_night(0)
	arm.rotation=Vector3(pitch,yaw,0)
	# 镜头检测使用已交付的竹槽三角面。关卡的步面、通口与玩家碰撞层保持原样。
	var lens:=SphereShape3D.new()
	lens.radius=.158
	arm.shape=lens
	arm.collision_mask |= CAMERA_ONLY
	guard_mesh("bamboo_waterway")
	repair_guard=guard_mesh("mended")
	sync_repair_guard()
	$Readout.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.guest=self
	controls.touch_visible=DisplayServer.is_touchscreen_available()
	logbook.can_stand=can_resume_here
	district.finish_requested.connect(finish)
	district.happened.connect(react)
	Input.joy_connection_changed.connect(pad_change)
	if "--resume" in OS.get_cmdline_user_args():
		load_game()
	if "--low" in OS.get_cmdline_user_args():
		switch_detail()
	capture()
	update_guide()
	if headless and "--guest" in OS.get_cmdline_user_args():
		print("试玩入口就绪 · ",scene_file_path,"，出生 ",pivot.position,"，主相机 ",camera.current,"，目标 ",guide.id)

func guard_mesh(item: String) -> StaticBody3D:
	var view: MeshInstance3D=district.land.visible_items[item]
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(view.mesh.get_faces())
	var solid:=StaticBody3D.new()
	solid.name="16_镜头_"+item
	solid.collision_layer=CAMERA_ONLY if view.visible else 0
	solid.collision_mask=0
	var surface:=CollisionShape3D.new()
	surface.shape=shape
	solid.add_child(surface)
	add_child(solid)
	solid.global_transform=view.global_transform
	return solid

func sync_repair_guard() -> void:
	var patch: MeshInstance3D=district.land.visible_items.mended
	var layer:=CAMERA_ONLY if patch.visible else 0
	if repair_guard.collision_layer!=layer:
		repair_guard.collision_layer=layer
	if patch.visible and repair_guard.global_transform!=patch.global_transform:
		repair_guard.global_transform=patch.global_transform

# 宿主或隔离测试提供已授权的外部外观。空插口无任何人物网格。
func attach_visitor(body: Node3D, serving_hand: Node3D=null) -> void:
	if not is_instance_valid(body):
		return
	if body.get_parent():
		body.reparent(socket,false)
	else:
		socket.add_child(body)
	visitor=body
	hand=serving_hand
	body.position=Vector3.ZERO

func update_night(value: float) -> void:
	darkness=clampf(value,0,1)
	district.set_night(darkness)
	sun.light_energy=lerpf(1.17,.34,darkness)
	sun.light_color=Color("ffdfac").lerp(Color("a3bee5"),darkness)
	air.background_color=Color("678b90").lerp(Color("182536"),darkness)
	air.ambient_light_color=Color("bfd3d4").lerp(Color("819fb9"),darkness)
	air.ambient_light_energy=lerpf(.68,.43,darkness)
	air.fog_light_color=Color("78a6a9").lerp(Color("34445d"),darkness)

func capture() -> void:
	if not headless:
		var hide := has_focus and mode=="play" and not controls.touch_visible and not export_shot
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if hide else Input.MOUSE_MODE_VISIBLE

func reset_inputs() -> void:
	controls.clear()
	velocity=Vector3.ZERO
	step_distance=0

func pad_change(_id: int,_connected: bool) -> void:
	reset_inputs()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		has_focus=false
		reset_inputs()
		if is_node_ready():
			district.set_process(false)
		capture()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		has_focus=true
		reset_inputs()
		if is_node_ready():
			district.set_process(mode=="play")
		capture()

func set_mode(next: String) -> void:
	reset_inputs()
	mode=next
	district.set_process(mode=="play" and has_focus)
	hud.visible=true
	hud.queue_redraw()
	capture()

func finish() -> void:
	if logbook.store(district.snapshot(),pivot.position):
		hud.say("",0)
		set_mode("end")

func can_resume_here(p: Vector3) -> bool:
	return not district.blocked(p) and absf(p.y-district.floor_height(p))<.175

func load_game() -> void:
	var rolls: Array = logbook.records()
	latest_read="未找到本地旅程。"
	for r in rolls:
		district.restore(r.state)
		if district.last_problem:
			continue
		pivot.position=r.p
		pivot.position.y=district.floor_height(r.p)
		district.set_focus(pivot.position)
		guiding=false
		set_mode("play")
		latest_read="已从第 %d 次落笔处继续。"%r.rev
		if not logbook.notes.is_empty():
			latest_read="上一卷受损，已从完整卷继续。"
		update_guide()
		break
	if rolls.is_empty() and not logbook.notes.is_empty():
		latest_read="隔离档损坏，当前旅程未改动。"
	hud.say(latest_read)

func switch_detail() -> void:
	district.set_low_detail(not district.low)
	sun.shadow_enabled=not district.low
	camera.far=268.0 if district.low else 475.0
	air.fog_density=.0103 if district.low else .0071
	hud.say("轻装 · 保留步面与互动" if district.low else "细观 · 恢复近景")

func react(event: String, _p: Vector3) -> void:
	if event=="home":
		guiding=true
	elif event=="ready":
		hud.say("饭熟了。到甑边揭盖。")
	elif event=="spill" and pivot.position.distance_to(Plan.SPAWN)<102:
		hud.say("水过石坎，流到第 %d 级。"%district.water.tier(),2)

func _input(e: InputEvent) -> void:
	if not has_focus or export_shot or not is_node_ready():
		return
	if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventScreenTouch and not controls.touch_visible:
		controls.touch_visible=true
		capture()
	if mode=="end" and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		var choice: String = hud.menu_at(e.position)
		if choice:
			command(choice)
		return
	if mode=="pause" and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		var option: String = hud.menu_at(e.position)
		if option:
			command(option)
		return
	var cmd := controls.route(e,get_viewport().get_visible_rect().size,Input.mouse_mode==Input.MOUSE_MODE_CAPTURED)
	if cmd:
		command(cmd)

func command(cmd: String) -> void:
	if mode=="end":
		if cmd=="use":
			district.restore(Water.new().save_state())
			pivot.position=Plan.SPAWN
			district.set_focus(pivot.position)
			guiding=false
			set_mode("play")
			update_guide()
		elif cmd=="load":
			load_game()
		return
	match cmd:
		"pause":
			set_mode("pause" if mode=="play" else "play")
		"map":
			set_mode("play" if mode=="map" else "map")
		"save":
			hud.say("旅程已落笔。" if logbook.store(district.snapshot(),pivot.position) else "保存失败，进度仍在。")
		"load": load_game()
		"night":
			dark_target=1.0-dark_target
		"detail": switch_detail()
		"mute":
			district.sound.muted=not district.sound.muted
			district.sound.apply_mix()
			hud.say("声息已收" if district.sound.muted else "恢复井声")
		"home":
			guiding=not guiding
			update_guide()
		"hide": hud.visible=not hud.visible
		"align":
			if guide.has("p"):
				var v: Vector3 = guide.p-pivot.position
				yaw_target=atan2(-v.x,-v.z)
				pitch_target=-.16
		"use":
			if mode!="play":
				set_mode("play")
				return
			var reply: Dictionary = district.interact(pivot.position)
			# 区块只发出结束意图，独立版必须以实际落盘结果确认结束。
			if reply.get("event")=="finish" and mode!="end":
				reply={"ok":false,"event":"","text":"写入失败，进度仍在。留在井台，可再次落笔。"}
				hud.visible=true
			last_reply=reply
			if mode=="play":
				hud.say(reply.text)
				update_guide()

func update_guide() -> void:
	nearest=district.nearby(pivot.position)
	guide=directions.next(pivot.position,district.water,guiding)
	guide_delay=.10
	hud.queue_redraw()

func step_on_ground(old: Vector3, motion: Vector3) -> Vector3:
	# 东路与旱埂搭接处有一个水平面和一个缓坡面。用脚尖高度再查一次，
	# 两面都在抬脚范围时踩上层，防止沿水平面钻入坡内再突然跳出。
	var pos: Vector3=district.surface.walk(old,motion)
	if not pos.is_finite():
		return old
	var probe:=Vector3(pos.x,old.y+.23,pos.z)
	var top: float=district.floor_height(probe)
	if top>pos.y and top<=old.y+.164:
		pos.y=top
	if absf(pos.y-old.y)>.175 or district.blocked(pos):
		return old
	return pos

func _physics_process(dt: float) -> void:
	sync_repair_guard()
	if mode!="play" or not has_focus or export_shot:
		return
	var pan: Vector2=controls.look+controls.pad_look*dt*2.54
	controls.look=Vector2.ZERO
	yaw_target=wrapf(yaw_target-pan.x,-PI,PI)
	pitch_target=clampf(pitch_target-pan.y,-1.18,UP_LIMIT)
	var k:=1.0-exp(-dt*16.0)
	yaw=lerp_angle(yaw,yaw_target,k)
	pitch=lerpf(pitch,pitch_target,k)
	radius=clampf(radius+controls.zoom,.71,6.3)
	controls.zoom=0
	arm.spring_length=lerpf(arm.spring_length,radius,k)
	arm.rotation=Vector3(pitch,yaw,0)
	var planar:=controls.motion()
	var desired:=Vector3(planar.x,0,planar.y).rotated(Vector3.UP,yaw)
	var max_speed:=7.45 if controls.speed_up() else 4.15
	velocity=velocity.move_toward(desired*max_speed,dt*(25.0 if planar.length_squared()>.001 else 34.0))
	if velocity.length_squared()>.00001:
		var old:=pivot.position
		var pieces:=maxi(1,ceili(velocity.length()*dt/.145))
		for i in pieces:
			pivot.position=step_on_ground(pivot.position,velocity*dt/pieces)
		var delta:=pivot.position-old
		if delta.length_squared()>.0000001:
			socket.rotation.y=lerp_angle(socket.rotation.y,atan2(-delta.x,-delta.z),k)
			step_distance+=delta.length()
			travel+=delta.length()
			district.set_focus(pivot.position)
			if step_distance>=(1.62 if controls.speed_up() else 1.07):
				district.sound.footstep(pivot.position)
				step_distance=0
	var carrying: bool=district.water.meal==Water.Meal.CARRIED
	district.land.carry(pivot.position,socket.rotation.y,carrying)
	if carrying and is_instance_valid(hand):
		district.land.visible_items.rice_tray.global_transform=hand.global_transform
	if is_instance_valid(visitor):
		visitor.visible=arm.get_hit_length()>.74
		if visitor.has_method("set_locomotion"):
			visitor.call("set_locomotion",velocity.length(),carrying)
	clock+=dt
	guide_delay-=dt
	if guide_delay<=0:
		update_guide()

func _process(dt: float) -> void:
	if not is_equal_approx(darkness,dark_target):
		update_night(move_toward(darkness,dark_target,dt*.79))
	if hud.visible and not export_shot:
		hud.tick(dt)

func _exit_tree() -> void:
	if not headless and not export_shot:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
