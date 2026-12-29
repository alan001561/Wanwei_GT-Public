extends Node3D

const Harvest=preload("res://districts/glass_deep/38_orchidshade/38_harvest.gd")
const Progress=preload("38_progress.gd")
const Sound=preload("38_audio.gd")
const HUD=preload("38_hud.gd")
const Weather=preload("38_atmosphere.gd")
const Keepsake=preload("38_keepsake.gd")
const NS:=Harvest.NS
@onready var zone=$"38_orchidshade"
@onready var rig=$"38_行走参考"
@onready var eye:Camera3D=$"38_行旅镜头"
@onready var sun:DirectionalLight3D=$"38_天隙"
@onready var env:Environment=$"38_山岚".environment
var avatar:Node3D
var motion:AnimationPlayer
var clips:Dictionary={}
var foot:=Vector3.ZERO
var speed:=Vector3.ZERO
var yaw:=0.
var tilt:=-.086
var shoulder:=.0
var arm:=.0
var stride:=.0
var saved
var audio
var hud
var weather
var keepsake
var message:=""
var remain:=0.
var overlay:=""
var hand:={}
var held:={}
var axes:={}
var fingers:={}
var touch_walk:=Vector2.ZERO
var touch_dash:=false
var use_pad:=false
var touch:=false
var dragging:=false
var ready_input:=false
var test_mode:=false
var auto_guide:=false
var returning:=""
var show_hud:=true
var strong_ink:=false
var notify_age:=1.
var was_night:=0
var map_center:=Vector2.ZERO
var map_scale:=6.
var cursor:=0
var menu_index:=0
var elapsed:=0.
var _y:=0.
var _last_use:=-1.
var _visual_time:=0.
var _near_old:=""
var _sun_back:=false
var _walk_label:=""
var _buttons:=0
var exit_requested:=false

func _ready():
	saved=Progress.new(test_mode)
	audio=Sound.new()
	audio.name="38_分路"
	add_child(audio)
	weather=Weather.new()
	add_child(weather)
	weather.begin(zone)
	var canvas:=CanvasLayer.new()
	canvas.name="38_手札"
	add_child(canvas)
	hud=HUD.new()
	hud.guest=self
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot=zone.get_node("Spawn").position
	zone.changed.connect(_receive)
	touch=DisplayServer.is_touchscreen_available()
	ready_input=true
	if "--resume" in OS.get_cmdline_user_args():
		resume()
	else:
		notify("顺着落花找熟果，也可以先去看桥下的泉。",5.1)
	_y=foot.y
	refresh(true)
	if test_mode:
		set_physics_process(false)
		set_process(false)
		zone.set_process(false)

func attach_guest(actor:Node3D,player:AnimationPlayer=null,animations:Dictionary={}):
	if not is_instance_valid(actor):
		return
	avatar=actor
	var mount:=rig.get_node("38_宿主角色挂点")
	if actor.get_parent():
		actor.reparent(mount,false)
	else:
		mount.add_child(actor)
	actor.position=Vector3.ZERO
	motion=player
	clips=animations.duplicate()
	arm=3.74
	shoulder=arm

func notify(text:String,delay:float=3.6):
	message=text
	remain=delay
	notify_age=0.
	if hud!=null:
		hud.queue_redraw()

func _receive(result:Dictionary):
	notify(result.text,5.6 if result.text.length()>24 else 3.28)
	audio.play(result.sound)
	var where:Vector3=foot+Vector3.UP
	if result.id==hand.get("id",""):
		where=hand.position
	weather.flick(where,.42 if result.sound!="turn" else .23)
	if is_instance_valid(motion) and clips.has(result.sound) and motion.has_animation(clips[result.sound]):
		motion.play(clips[result.sound],.09)

func save_here() -> bool:
	var ok:bool=saved.store(zone,foot)
	if ok:
		audio.play("save")
		notify("已在本区留档　·　"+Harvest.CHAPTERS[zone.harvest.data.phase])
	else:
		notify(saved.error)
	return ok

func resume() -> bool:
	var entry:Dictionary=saved.resume(zone)
	if entry.is_empty():
		notify("没有可用的本区果笺。"+saved.error)
		return false
	foot=entry.foot
	_y=foot.y
	clear_controls()
	returning=""
	auto_guide=false
	refresh(true)
	audio.play("turn")
	var recovered:=false
	for d in saved.diagnostics:
		if "缺档" not in d:
			recovered=true
	notify("已回读上一份有效果笺。" if recovered else "从上次歇脚的地方继续。")
	return true

func _use():
	if elapsed-_last_use<.18:
		return
	_last_use=elapsed
	var result:Dictionary=zone.use_near(foot)
	if result.is_empty():
		notify(zone.harvest.lead(),2.1)
		return
	if result.kind=="return":
		if save_here():
			toggle("finished")
	elif result.kind=="end":
		returning=result.id.get_slice("/",2)
		var bearing:Vector3=-zone.Land.GATES[returning][1]
		yaw=atan2(bearing.x,-bearing.z)
		auto_guide=true
		notify("旅途在此收束。顺着归园箭头原路返回。",4.)
		audio.play("bell")
	elif not result.changed:
		notify(result.text,4.1)
		audio.play("touch")
	refresh(false)

func _input(e:InputEvent):
	if not ready_input:
		return
	if e is InputEventKey:
		var code=e.physical_keycode if e.physical_keycode else e.keycode
		if e.echo:
			return
		if e.pressed:
			use_pad=false
			held[code]=true
			_key(code)
		else:
			held.erase(code)
	elif e is InputEventJoypadButton:
		use_pad=true
		if e.button_index==JOY_BUTTON_LEFT_SHOULDER:
			if e.pressed: held[KEY_SHIFT]=true
			else: held.erase(KEY_SHIFT)
		if not e.pressed:
			return
		if overlay=="menu" and e.button_index==JOY_BUTTON_Y:
			_key(KEY_H)
			return
		if overlay=="" and e.button_index==JOY_BUTTON_DPAD_UP and zone.harvest.data.pouch==1:
			_key(KEY_G)
			return
		if overlay=="map" and e.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			zoom(1.4 if e.button_index==JOY_BUTTON_RIGHT_SHOULDER else 1./1.4)
			held.erase(KEY_SHIFT)
			return
		var pad:={JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_M,JOY_BUTTON_Y:KEY_N,JOY_BUTTON_START:KEY_F1,JOY_BUTTON_BACK:KEY_M,JOY_BUTTON_RIGHT_SHOULDER:KEY_V,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}
		if pad.has(e.button_index):
			_key(pad[e.button_index])
	elif e is InputEventJoypadMotion:
		axes[e.axis]=e.axis_value
		if absf(e.axis_value)>.22:
			use_pad=true
	elif e is InputEventMouseButton and e.device!=-1:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var s:=1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1.
			if overlay=="map":zoom(pow(1.28,s))
			elif overlay=="": arm=clampf(arm-.46*s,0.,5.9)
		if e.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]:
			if e.pressed and hud.hit(e.position):
				return
			dragging=e.pressed
	elif e is InputEventMouseMotion and dragging and e.device!=-1:
		if overlay=="map":
			map_center-=e.relative/map_scale
		elif overlay=="pouch":
			keepsake.turn(e.relative*.009)
		elif overlay=="":
			turn(e.relative*.0039)
	elif e is InputEventScreenTouch:
		touch=true
		if e.pressed:
			if not show_hud:
				show_hud=true
				return
			if hud.hit(e.position):
				return
			fingers[e.index]={"origin":e.position,"p":e.position,"role":"walk" if e.position.x<hud.size.x*.42 else "look"}
		elif fingers.has(e.index):
			if fingers[e.index].role=="walk":
				touch_walk=Vector2.ZERO
			fingers.erase(e.index)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		var rec=fingers[e.index]
		if overlay=="pouch":
			keepsake.turn(e.relative*.011)
		elif overlay=="map":
			if fingers.size()>=2:
				for id in fingers:
					if id!=e.index:
						var p:Vector2=fingers[id].p
						zoom(clampf(p.distance_to(e.position)/maxf(4.,p.distance_to(rec.p)),.81,1.24))
						break
			else: map_center-=e.relative/map_scale
		elif rec.role=="walk":
			touch_walk=((e.position-rec.origin)/79.).limit_length()
		else:
			turn(e.relative*.0041)
		rec.p=e.position

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		clear_controls()

func clear_controls():
	held.clear()
	axes.clear()
	fingers.clear()
	dragging=false
	touch_walk=Vector2.ZERO
	touch_dash=false
	speed=Vector3.ZERO

func turn(d:Vector2):
	yaw=wrapf(yaw+d.x,-PI,PI)
	tilt=clampf(tilt-d.y,-.98,.92)

func toggle(mode:String):
	clear_controls()
	if overlay=="pouch" and keepsake!=null:
		keepsake.stow()
	overlay="" if mode==overlay else mode
	if overlay=="pouch":
		if keepsake==null:
			keepsake=Keepsake.new()
			keepsake.name="38_随行食单"
			add_child(keepsake)
		keepsake.present(zone)
		audio.play("turn")
	if overlay=="map":
		map_center=Vector2(foot.x,foot.z-zone.O.z)
		map_scale=6.1 if (foot-zone.O).length()<86. else .195
	if overlay=="menu":
		menu_index=0
	show_hud=true
	hud.queue_redraw()

func zoom(r:float):
	map_scale=clampf(map_scale*r,.103,21.)

func _key(code):
	if overlay=="finished":
		if code in [KEY_ENTER,KEY_E]:
			exit_requested=true
			if not test_mode:
				get_tree().quit()
		elif code==KEY_ESCAPE:
			toggle("finished")
		return
	if code==KEY_ESCAPE:
		if overlay!="":toggle(overlay)
		elif not show_hud:show_hud=true
		else:toggle("menu")
		return
	if overlay=="pouch":
		if code in [KEY_E,KEY_ENTER,KEY_G]:
			toggle("pouch")
		elif code in [KEY_LEFT,KEY_RIGHT]:
			keepsake.turn(Vector2(-.48 if code==KEY_LEFT else .48,0.))
		elif code in [KEY_UP,KEY_DOWN]:
			keepsake.turn(Vector2(0.,-.22 if code==KEY_UP else .22))
		return
	if code==KEY_M:
		toggle("map")
		return
	if code==KEY_F1:
		toggle("menu")
		return
	if code==KEY_H:
		strong_ink=not strong_ink
		notify("已启用高对比手札" if strong_ink else "已恢复柔和手札")
		return
	if overlay=="menu":
		if code in [KEY_DOWN,KEY_S,KEY_UP,KEY_W]:
			menu_index=posmod(menu_index+(3 if code in [KEY_DOWN,KEY_S] else -3),hud.menu.size())
		elif code in [KEY_RIGHT,KEY_D]:
			menu_index=(menu_index+1)%hud.menu.size()
		elif code in [KEY_LEFT,KEY_A]:
			menu_index=posmod(menu_index-1,hud.menu.size())
		elif code in [KEY_ENTER,KEY_E]:
			menu_action(menu_index)
		return
	if overlay=="map":
		if code in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_UP]:zoom(1.44)
		if code in [KEY_MINUS,KEY_KP_SUBTRACT,KEY_DOWN]:zoom(1./1.44)
		if code in [KEY_E,KEY_ENTER,KEY_TAB,KEY_RIGHT,KEY_LEFT]:
			cursor=posmod(cursor+(-1 if code==KEY_LEFT else 1),hud.targets.size())
			var p:Vector3=hud.targets[cursor][1]
			map_center=Vector2(p.x,p.z)
		return
	match code:
		KEY_E,KEY_ENTER: _use()
		KEY_SHIFT: pass
		KEY_V: arm=3.74 if arm<.93 else .0
		KEY_G:
			if zone.harvest.data.pouch==1:
				toggle("pouch")
			else:
				notify("还没有收好蜜脯。"+zone.harvest.lead())
		KEY_F5: save_here()
		KEY_F9: resume()
		KEY_L:
			zone.set_low_detail(not zone.low_detail)
			sun.shadow_enabled=not zone.low_detail
			notify("轻装　·　远枝收束" if zone.low_detail else "精细　·　叶纹与近花")
		KEY_T: set_conditions(was_night,0. if zone.rain>.2 else 1.,zone.wind)
		KEY_Y: set_conditions((was_night+1)%3,zone.rain,zone.wind)
		KEY_B: set_conditions(was_night,zone.rain,1.33 if zone.wind<1. else .18)
		KEY_I:
			_sun_back=not _sun_back
			set_conditions(was_night,zone.rain,zone.wind)
		KEY_R:
			audio.set_quiet(not audio.quiet)
			notify("已静音" if audio.quiet else "山声、手艺、弦歌已开启")
		KEY_N:
			auto_guide=not auto_guide
			notify("归园方向已标在脚下" if auto_guide else "收起归园引导")
		KEY_P:show_hud=not show_hud

func menu_action(index:int):
	var code:int=hud.menu[index][1]
	toggle("menu")
	if code!=KEY_ESCAPE:
		_key(code)

func set_conditions(time:int,wet:float,air:float):
	was_night=time
	zone.weather(wet,air)
	var n:float=[0.,.58,1.][time]
	zone.set_night(n)
	sun.rotation_degrees=Vector3(lerpf(-48.,-22.,n),148. if _sun_back else -32.,0.)
	sun.light_color=Color(1.,.86,.67).lerp(Color(1.,.59,.37),minf(n*1.4,1.)) if time<2 else Color(.48,.63,.94)
	sun.light_energy=lerpf(1.26,.235,n)*(1.-wet*.47)
	sun.shadow_enabled=not zone.low_detail
	env.ambient_light_energy=lerpf(.61,.291,n)
	env.ambient_light_color=Color(.807,.877,.938).lerp(Color(.53,.647,.885),n)
	env.fog_density=.0052+.0031*wet+.0013*n
	env.fog_light_color=Color(.47,.613,.628).lerp(Color(.269,.337,.479),n)
	notify(["天光","暮色","夜色"][time]+("　·　细雨" if wet>.2 else "　·　晴")+("　·　风过枝头" if air>1. else "　·　微风"))

func _stick(axis_x:int,axis_y:int) -> Vector2:
	var a:=Vector2(axes.get(axis_x,0.),axes.get(axis_y,0.))
	if a.length()<=.16:
		return Vector2.ZERO
	return a.normalized()*clampf((a.length()-.16)/.84,0,1)

func tick_controls(dt:float,visual:bool=true):
	elapsed+=dt
	notify_age+=dt
	remain=maxf(.0,remain-dt)
	var d:=Vector2(float(held.has(KEY_D))-float(held.has(KEY_A)),float(held.has(KEY_S))-float(held.has(KEY_W)))
	d=(d+touch_walk+_stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)).limit_length()
	if overlay!="":
		if overlay=="map":
			map_center+=d*dt*407./map_scale
			map_center=map_center.clamp(Vector2(-2250,-2160),Vector2(2250,2160))
		elif overlay=="pouch":
			var spin:=d+_stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
			if spin.length_squared()>.01:
				keepsake.turn(spin*dt*2.83)
		return
	var look:=_stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)+Vector2(float(held.has(KEY_RIGHT))-float(held.has(KEY_LEFT)),float(held.has(KEY_DOWN))-float(held.has(KEY_UP)))
	turn(look*2.18*dt)
	var run:=held.has(KEY_SHIFT) or touch_dash
	var desired:=Vector3(d.x,0.,d.y).rotated(Vector3.UP,-yaw)*(7.4 if run else 3.78)
	speed=speed.move_toward(desired,(28. if desired.length()>.1 else 38.)*dt)
	if speed.length_squared()>.0001:
		var old:=foot
		foot=zone.step(foot,speed*dt)
		var distance:=foot.distance_to(old)
		stride+=distance
		if stride>(1.87 if run else 1.23):
			stride=0.
			if visual:
				audio.play("wood" if foot.y-zone.O.y>0.4 or foot.z>zone.O.z+60. else "step")
		if avatar and distance>.0001:
			avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(-speed.x,-speed.z),minf(1.,dt*11.))
	if visual:
		refresh(false)
		_y=lerpf(_y,foot.y,1.-exp(-dt*17.))
		_camera(dt)
	if is_instance_valid(motion):
		var label:="idle" if speed.length()<.03 else "run" if run else "walk"
		if clips.has(label) and motion.has_animation(clips[label]) and (not motion.is_playing() or _walk_label!=label):
			motion.play(clips[label],.15)
			_walk_label=label
	if returning!="" and (foot-zone.O).length()<6.:
		returning=""
		auto_guide=false
		notify("花谷到了。")

func refresh(force:bool):
	rig.position=foot
	zone.set_focus(foot)
	hand=zone.target(foot)
	if force:
		_y=foot.y
		_camera(1.)

func _camera(delta:float):
	var aim:=Vector3(foot.x,_y+1.5,foot.z)
	var basis_cam:=Basis.from_euler(Vector3(tilt,-yaw,0))
	var length:=arm
	if arm>.04:
		for i in range(1,ceili(arm/.104)+1):
			var d:=minf(arm,i*.104)
			var p:Vector3=aim+basis_cam.z*d
			var y:float=zone.floor_height(p)
			if zone.land.lens_solid(p-zone.O) or (is_finite(y) and p.y-y<.23):
				length=maxf(0.,d-.19)
				break
	shoulder=minf(length,lerpf(shoulder,length,1.-exp(-delta*8.)))
	eye.basis=basis_cam
	eye.position=aim+basis_cam.z*shoulder
	if is_instance_valid(avatar):
		avatar.visible=shoulder>.68

func direction_home() -> Vector3:
	var p:Vector3=foot-zone.O
	if p.length()<6. or (returning=="" and p.length()<49.):
		return Vector3(0,0,7)-p
	var closest:=INF
	var dir:=Vector3.ZERO
	for k in zone.land.paths.size():
		if returning!="" and k!=zone.Land.GATES.keys().find(returning):
			continue
		var path=zone.land.paths[k]
		for i in range(1,path.size()):
			var l:=p.distance_squared_to(path[i])
			if l<closest:
				closest=l
				var goal:int=maxi(0,i-2)
				if k>=3 and i>path.size()/2:
					goal=mini(path.size()-1,i+2)
				dir=path[goal]-p
	return dir

func _physics_process(delta:float):
	tick_controls(delta)

func _process(delta:float):
	weather.update(delta,foot)
	audio.climate(zone.rain,foot-zone.O,delta)
	_visual_time+=delta
	if _visual_time>.033:
		_visual_time=0.
		hud.queue_redraw()
