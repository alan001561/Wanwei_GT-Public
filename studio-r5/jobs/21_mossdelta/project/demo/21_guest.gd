extends Node3D
## 仅此演示场景拥有输入、镜头、宿主照明与独立磁盘访问。
const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const Court = preload("res://districts/glass_deep/21_mossdelta/21_court.gd")
const Trip = preload("res://districts/glass_deep/21_mossdelta/21_catch.gd")
const Ledger = preload("21_files.gd")
const O := Land.O
@onready var zone=$Delta
@onready var feet:Marker3D=$Feet
@onready var view:Camera3D=$View
@onready var hud=$Canvas/HUD
@onready var audio=$Audio
var save=Ledger.new()
var test_mode := false
var yaw := 0.
var pitch := .19
var zoom := 4.3
var boom := 4.3
var wish := Vector3.ZERO
var velocity := Vector3.ZERO
var held:={}
var touch:={}
var axes:={}
var mouse := false
var joystick := Vector2.ZERO
var sprint := false
var has_focus := true
var wet_seconds := 0.
var stride_left := .21
var end_window := 0.
var guide := 0
var phase := -1
var carried := false
var cursor := 0
var trail := []
var hint := ""
var marker := Vector3.ZERO
var ahead := ""
var cameo:Node3D
var headline := ""
var story_time := 0.
var blocked_time := 0.
var load_prompt := false
var day_amt := -.01
var last_pos := O
var _confirmed_quit := false
var closing := false
var _new_request := 0.
var handoff_view := 0.
var handoff_key := ""

func _ready() -> void:
	get_tree().auto_accept_quit=false
	feet.position=zone.get_node("Spawn").position
	zone.feedback.connect(_tell)
	zone.change.connect(_on_change)
	zone.visited.connect(_turned)
	zone.set_focus(feet.position)
	daylight(0.)
	_pick_route()
	_camera(.016,true)
	hud.attach(self)
	if not test_mode:
		load_prompt=FileAccess.file_exists(save.path(0)) or FileAccess.file_exists(save.path(1))
		_tell("渡口有未完的旅程，按 F9 续行。" if load_prompt else "白水三叠，先去灯下看看竹笼。也可以随意走走。","")
	if "--low" in OS.get_cmdline_user_args():low_detail(true)
	print("21_mossdelta · 渡口就绪  ",feet.position,"  引擎 ",Engine.get_version_info().string)
	if not test_mode and "--r5-smoke" in OS.get_cmdline_user_args() and DisplayServer.get_name()=="headless":
		call_deferred("_smoke")

func _smoke() -> void:
	for i in range(15):await get_tree().process_frame
	print("主场景 | 实例化 15 帧后请求正常退出，循环声部 ",audio.loops.size())
	await _quit_local()

func _quit_local() -> void:
	if closing:return
	closing=true
	reset_input()
	set_process_input(false)
	set_physics_process(false)
	zone.set_physics_process(false)
	var streams:Array=audio.weak_sources()
	audio.release_voices()
	# 音频混合线程可能持有已停止的最后一块。仅在对象尚未释放时让主循环继续。
	var until:=Time.get_ticks_msec()+1500
	while Time.get_ticks_msec()<until and streams.any(func(w):return w.get_ref()!=null):
		await get_tree().create_timer(.025,true,false,true).timeout
	var live:int=streams.filter(func(ref):return ref.get_ref()!=null).size()
	print("本地旅程退出 | 仍被引用的音频 ",live," / ",streams.size())
	get_tree().quit(1 if live>0 and "--r5-smoke" in OS.get_cmdline_user_args() else 0)

func attach_existing(actor:Node3D) -> bool:
	if not is_instance_valid(actor) or actor.get_parent()!=null or is_instance_valid(cameo):return false
	cameo=actor
	$Feet/ActorSocket.add_child(actor)
	zone.use_actor(actor)
	return true

func daylight(v:float) -> void:
	var t:=clampf(v,0.,1.)
	if is_equal_approx(day_amt,t):return
	day_amt=t
	zone.set_night(t)
	var env:Environment=$Air.environment
	env.background_color=Color("355e65").lerp(Color("111f30"),t)
	env.ambient_light_color=Color("b5d6cf").lerp(Color("70a7bd"),t)
	env.ambient_light_energy=lerpf(.87,.45,t)
	env.fog_light_color=Color("78adb0").lerp(Color("234258"),t)
	env.fog_density=lerpf(.0058,.0081,t)
	$Day.light_energy=lerpf(1.21,.32,t)
	$Day.light_color=Color("ffe1ad").lerp(Color("87b9e6"),t)
	$Reflection.light_energy=lerpf(.38,.22,t)

func low_detail(value:bool) -> void:
	zone.set_low_detail(value)
	$Day.shadow_enabled=not value
	view.far=295. if value else 470.
	if DisplayServer.get_name()!="headless":
		get_viewport().msaa_3d=Viewport.MSAA_DISABLED if value else Viewport.MSAA_2X

func _on_change(new_phase:int) -> void:
	daylight(zone.catch.night)
	if (phase!=new_phase or carried!=zone.catch.packed) and guide==0:_pick_route()
	phase=new_phase
	carried=zone.catch.packed

func _turned(id:String) -> void:
	var path:Array=zone.APPROACH[id].duplicate()
	path.reverse()
	trail=[]
	var rows:Array=zone.land.roads[id]
	for i in range(rows.size()-1,0,-4):trail.append(Vector2(rows[i].p.x,rows[i].p.z))
	trail.append_array(path)
	trail.append(Vector2(0,7))
	cursor=0
	guide=4
	hint="沿洞壁路荧归岸"
	_rejoin()

func _rejoin() -> void:
	var p:=Vector2(feet.position.x-O.x,feet.position.z)
	var closest:=INF
	for j in range(trail.size()):
		var d:float=trail[j].distance_squared_to(p)
		if d<closest:closest=d;cursor=j
	# 长桥中段存退时，最近的桥头可能在身后。落在引路线附近时只接向
	# 有向线段的前端，偏离路线时仍先回到附近路标，不跨过岸边转角。
	for j in range(1,trail.size()):
		var a:Vector2=trail[j-1]
		var b:Vector2=trail[j]
		var foot:=Geometry2D.get_closest_point_to_segment(p,a,b)
		var offset:=p.distance_squared_to(foot)
		if offset<closest and offset<=1.53*1.53:
			closest=offset
			cursor=j
	_update_guide()

func _pick_route() -> void:
	trail=[]
	cursor=0
	if guide>0 and guide<=3:
		var id:String=Land.GATES.keys()[guide-1]
		trail=zone.APPROACH[id].duplicate()
		var rows:Array=zone.land.roads[id]
		for i in range(1,rows.size()-3,4):
			trail.append(Vector2(rows[i].p.x,rows[i].p.z))
		trail.append(Vector2(zone.land.landing[id].x,zone.land.landing[id].z))
		hint=Land.GATES[id][2]
	else:
		guide=0
		match zone.catch.stage:
			0:
				trail=zone.SHORT.slice(0,3)
				hint="顺灯火到挑架"
			1:
				trail=zone.SHORT.slice(2)
				hint="过沙洲，找逆游的青须"
			2:
				trail=zone.SHORT.slice(2)
				trail.reverse()
				hint="沿原滩回去起笼"
			3:
				trail=zone.COOK.duplicate()
				hint="进荷叶蒸棚"
			4:
				trail=[Vector2(23,-58)]
				hint="听竹甑里的水声"
			5:
				if zone.catch.packed:
					trail=zone.HIGH.duplicate()
					hint="过北桥，带热菜归席"
				else:
					trail=[Vector2(23,-58)]
					hint="到甑前取蒸虾"
			6:
				trail=[Vector2(0,7)]
				hint="渡口歇脚或继续走"
	_rejoin()

func _update_guide() -> void:
	if trail.is_empty():return
	var p:=Vector2(feet.position.x-O.x,feet.position.z)
	while cursor<trail.size()-1 and p.distance_to(trail[cursor])<1.53:cursor+=1
	var v:Vector2=trail[cursor]
	marker=O+Vector3(v.x,0,v.y)
	var y:float=zone.floor_height(marker)
	marker.y=y+.46 if is_finite(y) else feet.position.y
	if guide==4 and cursor==trail.size()-1 and marker.distance_to(feet.position)<2.:
		guide=0
		_pick_route()

func _tell(text:String,sound:String) -> void:
	headline=text
	story_time=4.7
	if is_instance_valid(audio):audio.cue(sound)
	if is_instance_valid(hud):hud.pop()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		has_focus=false
		reset_input()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		has_focus=true
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		if test_mode:return
		if _confirmed_quit or (zone.catch.stage==0 and zone.catch.notes.is_empty()):
			_quit_local()
		else:
			_confirmed_quit=true
			_tell("旅程尚未保存。按 F5 存档，或再次关闭退出。","")

func reset_input() -> void:
	held.clear()
	touch.clear()
	axes.clear()
	joystick=Vector2.ZERO
	mouse=false
	sprint=false
	velocity=Vector3.ZERO
	wish=Vector3.ZERO
	handoff_view=0.
	if is_instance_valid(hud):hud.drag=Vector2.ZERO

func _input(e:InputEvent) -> void:
	if not has_focus or not is_node_ready():return
	if e is InputEventKey:
		if e.echo:return
		var key:int=e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed:
			held[key]=true
			_command(key)
		else:held.erase(key)
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_RIGHT or e.button_index==MOUSE_BUTTON_LEFT:
			mouse=e.pressed and not hud.map_open
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			zoom=clampf(zoom+(.42 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.42),1.38,7.2)
	elif e is InputEventMouseMotion and mouse: _turn(e.relative*.0041)
	elif e is InputEventJoypadMotion:
		axes[e.axis]=e.axis_value if absf(e.axis_value)>.17 else 0.
	elif e is InputEventJoypadButton:
		if e.button_index==JOY_BUTTON_LEFT_SHOULDER:sprint=e.pressed
		if e.pressed:
			var keys:={JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_F,JOY_BUTTON_Y:KEY_G,JOY_BUTTON_BACK:KEY_TAB,JOY_BUTTON_START:KEY_F5}
			if keys.has(e.button_index):_command(keys[e.button_index])
	elif e is InputEventScreenTouch:
		hud.touch_mode=true
		if e.pressed:
			var pad:int=hud.touch_key(e.position)
			if pad>0:_command(pad);return
			var role:="walk" if e.position.x<hud.size.x*.47 else "look"
			for f in touch.values():
				if f[0]==role:return
			touch[e.index]=[role,e.position]
		elif touch.has(e.index):
			if touch[e.index][0]=="walk":
				joystick=Vector2.ZERO
				hud.drag=Vector2.ZERO
			touch.erase(e.index)
	elif e is InputEventScreenDrag and touch.has(e.index):
		if touch[e.index][0]=="look":_turn(e.relative*.005)
		else:
			joystick=((e.position-touch[e.index][1])/68.).limit_length()
			hud.drag=joystick

func _turn(d:Vector2) -> void:
	yaw=wrapf(yaw-d.x,-PI,PI)
	pitch=clampf(pitch+d.y,-.38,1.16)
	handoff_view=0.

func _command(key:int) -> void:
	match key:
		KEY_TAB,KEY_M:
			reset_input()
			hud.map_open=not hud.map_open
			return
		KEY_ESCAPE:
			reset_input()
			hud.map_open=false
			hud.help_open=false
			end_window=0
			return
		KEY_H:
			hud.help_open=not hud.help_open
			reset_input()
			return
		KEY_G:
			guide=0 if guide>=3 else guide+1
			_pick_route()
			_tell("引路 · "+hint,"click")
			return
	if hud.map_open or hud.help_open:return
	match key:
		KEY_E: interact()
		KEY_F: zone.read_note(feet.position)
		KEY_N:
			daylight(1. if day_amt<.5 else 0.)
			_tell("水灯初上" if day_amt>.5 else "石隙晨光","click")
		KEY_L:
			low_detail(not zone.low)
			_tell("轻量画面" if zone.low else "精细画面","click")
		KEY_B:
			audio.quiet(not audio.muted)
			_tell("已静音" if audio.muted else "恢复声音","click")
		KEY_F5: store()
		KEY_F9: load_saved()
		KEY_R:
			var v:=marker-feet.position
			yaw=atan2(-v.x,-v.z)
			pitch=.26
			handoff_view=0.
		KEY_V: hud.minimal=not hud.minimal
		KEY_HOME:
			if _new_request>0.:
				new_trip()
			else:
				_new_request=3.0
				_tell("再按一次 Home 开始新的本地旅程。旧档保留至手动保存。","click")

func interact() -> Dictionary:
	var p:=feet.position
	var info:Dictionary=zone.context(p)
	if info.is_empty():
		_tell("附近没有可操作的器物。按 R 看向下一处灯火。","")
		return {}
	if info.key=="return" and end_window>0.:
		if store():
			_confirmed_quit=true
			end_window=0.
			if not test_mode:_quit_local()
		return {"ok":_confirmed_quit,"verb":"end"}
	var result:Dictionary=zone.act(p,info.verb)
	if info.key=="return" and result.ok:end_window=4.
	else:end_window=0.
	if result.changed and info.key=="trap":
		zone.footprint(O+zone.court.basket_floor,0.,true)
	if result.changed and info.key in ["steam","trap","table","shoal"] and info.verb!="take":
		handoff_key=info.key
		handoff_view=3.96 if info.key=="steam" else 1.75
	return result

func store() -> bool:
	var ok:bool=save.write_save(zone.snapshot(),feet.position,yaw,pitch)
	if ok:
		load_prompt=false
		_tell("已记下第 %d 次歇脚。按 F9 可续行。"%save.generation,"click")
	else:_tell("存档未写入 · "+save.last_error,"")
	return ok

func load_saved() -> bool:
	var d:Dictionary=save.read_saved()
	if d.is_empty():_tell(save.last_error,"");return false
	reset_input()
	if not zone.restore(d.state):_tell(zone.catch.last_error,"");return false
	var p:=Vector3(d.feet[0],d.feet[1],d.feet[2])
	var fallback:bool=zone.blocked(p) or absf(zone.floor_height(p)-p.y)>.42
	if fallback:p=O
	feet.position=p
	feet.position.y=zone.floor_height(p)
	yaw=d.yaw
	pitch=d.pitch
	load_prompt=false
	end_window=0.
	_new_request=0.
	_confirmed_quit=false
	wet_seconds=0.
	stride_left=.21
	blocked_time=0.
	guide=0
	zone.set_focus(feet.position)
	_pick_route()
	_camera(.016,true)
	var msg:String="从第 %d 次歇脚续行"%save.generation if save.last_error.is_empty() else save.last_error
	if fallback:msg+=" · 落点不安全，已回渡口"
	_tell(msg,"click")
	return true

func new_trip() -> void:
	reset_input()
	zone.restore(Trip.new().dump())
	feet.position=O
	yaw=0.
	pitch=.19
	zone.set_focus(O)
	guide=0
	end_window=0.
	_new_request=0.
	_confirmed_quit=false
	wet_seconds=0.
	stride_left=.21
	blocked_time=0.
	_pick_route()
	_camera(.016,true)
	_tell("从渡口重新出发。","click")

func _physics_process(dt:float) -> void:
	if not is_node_ready():return
	story_time=maxf(0.,story_time-dt)
	handoff_view=maxf(0.,handoff_view-dt)
	end_window=maxf(0.,end_window-dt)
	_new_request=maxf(0.,_new_request-dt)
	var p:=feet.position
	var q:=p-O
	var distance:=absf(q.x-Land.axis(Land.channel(q.x),q.z))
	audio.mix_at(q,1.-smoothstep(5.,35.,distance),zone.water.fall_positions,dt)
	if not has_focus or hud.map_open or hud.help_open:
		velocity=Vector3.ZERO
		return
	var look:=Vector2(axes.get(JOY_AXIS_RIGHT_X,0.),axes.get(JOY_AXIS_RIGHT_Y,0.))
	if look.length_squared()>.01:_turn(look*dt*2.34)
	var move:=Vector2(int(held.has(KEY_D) or held.has(KEY_RIGHT))-int(held.has(KEY_A) or held.has(KEY_LEFT)),
		int(held.has(KEY_S) or held.has(KEY_DOWN))-int(held.has(KEY_W) or held.has(KEY_UP)))
	move+=Vector2(axes.get(JOY_AXIS_LEFT_X,0.),axes.get(JOY_AXIS_LEFT_Y,0.))+joystick
	move=move.limit_length()
	var here:Dictionary=zone.foot_info(p)
	var speed:float=8.1 if held.has(KEY_SHIFT) or sprint or joystick.length()>.94 else 4.15
	if absf(q.x)>144 or absf(q.z)>144:speed*=1.38
	speed*=lerpf(1.,.51,smoothstep(.12,1.08,here.depth))
	wish=Vector3(move.x,0,move.y).rotated(Vector3.UP,yaw)*speed
	velocity=velocity.move_toward(wish,(23.5 if move.length()>.05 else 33.5)*dt)
	if move.length()>.035:handoff_view=0.
	var next:Vector3=zone.stride(p,velocity*dt)
	var walked:=p.distance_to(next)
	if walked>0.00001:
		feet.position=next
		zone.set_focus(next)
		var facing:=atan2(-velocity.x,-velocity.z)
		feet.rotation.y=lerp_angle(feet.rotation.y,facing,1.-exp(-dt*12.))
		stride_left-=walked
		if here.wet:wet_seconds=5.
		if stride_left<=0.:
			audio.cue("splash" if here.wet else ("plank" if here.bridge else "sand"))
			zone.footprint(next,feet.rotation.y,wet_seconds>.01)
			stride_left=1.32 if speed>5. else .91
		blocked_time=0.
		if end_window>0. and next.distance_to(zone.get_node("Return").position)>1.46:end_window=0.
	elif velocity.length_squared()>.3:
		blocked_time+=dt
		if blocked_time>.29 and story_time<1.:
			var f:Dictionary=zone.foot_info(p+velocity.normalized()*.57)
			if f.depth>1.08:_tell("潭心水深，沿浅金色的砂脊绕行。","")
			blocked_time=0.
	wet_seconds=maxf(0.,wet_seconds-dt)
	_update_guide()
	_camera(dt)
	last_pos=feet.position

func _camera(dt:float,snap:bool=false) -> void:
	var head:=feet.position+Vector3.UP*1.48
	var right:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var back:=Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var aim:=head+right*.21
	var ideal:=zoom
	if handoff_view>0. and handoff_key in zone.sites:
		var length:=3.96 if handoff_key=="steam" else 1.75
		var t:=smoothstep(0.,.31,minf(length-handoff_view,handoff_view))
		var subject:Vector3=zone.sites[handoff_key].point+O
		match handoff_key:
			"trap":subject=O+zone.court.trap.position+Vector3.UP*.31
			"steam":subject.y+=.86
			"table":subject.y+=1.02
			"shoal":subject+=Vector3(-1.,.17,-.32)
		var offset:=subject-head
		# 保留玩家原来的水平视角，移向器物，同时把动作点留在画面下半部。
		var toward:=Vector3(offset.x,0,offset.z).normalized()
		var close_back:=(Vector3.UP*.66-toward).normalized()
		if handoff_key=="trap":
			# 挑架的横撑位于笼口西侧。从河道下游的开口看进去，镜臂绕过横撑和提索。
			subject+=Vector3(0,.18,.63)
			close_back=Vector3(-.47,.73,.87).normalized()
		back=back.slerp(close_back,t*.85).normalized()
		aim=aim.lerp(subject,t*.87)
		if handoff_key=="trap":aim.z+=.66*sin(t*PI)
		ideal=lerpf(ideal,2.46,t)
	var desired:=ideal
	var space:=get_world_3d().direct_space_state
	for offset in [Vector3.ZERO,.17*right,-.17*right,Vector3.UP*.14,Vector3.DOWN*.14]:
		var origin:Vector3=aim+offset
		var query:=PhysicsRayQueryParameters3D.create(origin,origin+back*ideal,1)
		query.hit_back_faces=true
		var hit:=space.intersect_ray(query)
		if not hit.is_empty():desired=minf(desired,maxf(.23,origin.distance_to(hit.position)-.23))
	boom=desired if snap or desired<boom else lerpf(boom,desired,1.-exp(-dt*9.))
	view.position=aim+back*boom
	view.look_at(aim-back*.67,Vector3.UP)
	if is_instance_valid(cameo):cameo.visible=boom>.68
