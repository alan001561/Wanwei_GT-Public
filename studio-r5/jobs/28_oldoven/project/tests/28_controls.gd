extends SceneTree

const Scene=preload("res://demo/28_walk.tscn")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
var demo
var zone
var checks:=0
var errors:=[]
var smallest:=INF

func _initialize() -> void:
	_run.call_deferred()

func ck(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		if errors.size()<16:printerr("28 操作检查 · ",label)
		errors.append(label)

func key(k:Key,down:=true,echo:=false) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	e.echo=echo
	demo._input(e)

func joy(button:JoyButton) -> void:
	var e:=InputEventJoypadButton.new()
	e.button_index=button
	e.pressed=true
	demo._input(e)
	e.pressed=false
	demo._input(e)

func touch(index:int,p:Vector2,is_down:=true,cancel:=false) -> void:
	var e:=InputEventScreenTouch.new()
	e.position=p
	e.pressed=is_down
	e.index=index
	e.canceled=cancel
	demo._input(e)

func drag(index:int,p:Vector2,offset:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.position=p
	e.relative=offset
	e.index=index
	demo._input(e)

func _touch_zones() -> void:
	var hud=demo.hud
	var old:Vector2=hud.size
	for screen in [Vector2(720,405),Vector2(844,390),Vector2(960,540),Vector2(1280,720),Vector2(1366,768),Vector2(1440,1080),Vector2(2340,1080)]:
		hud.resize_page(screen)
		hud.touch_layout()
		var hit:Dictionary=hud.hits
		ck(hit.size()==(17 if demo.builder.active else 8),"手势热区数 "+str(screen))
		for a in hit:
			var r:=Rect2(hit[a].position*hud.page_scale,hit[a].size*hud.page_scale)
			smallest=minf(smallest,minf(r.size.x,r.size.y))
			ck(Rect2(Vector2.ZERO,screen).encloses(r),"小屏越界 "+a)
			ck(hud.hit(r.get_center())==a,"命中 "+a)
			for b in hit:
				if a<b:ck(not hit[a].intersects(hit[b]),"点击区重叠 "+a+" / "+b)
	hud.resize_page(old if old.x>32 else Vector2(1366,768))
	hud.touch_layout()

func _audio() -> void:
	var sound=demo.sound
	ck(sound.streams.size()==18 and sound.playing.size()==5,"声源和循环")
	var assigned:=[]
	for name in sound.streams:
		var stream:AudioStreamWAV=sound.streams[name]
		ck(stream.mix_rate==24000 and not stream.stereo and stream.format==AudioStreamWAV.FORMAT_16_BITS,"声道 "+name)
		if name in sound.LOOPS:
			ck(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_end*2==stream.data.size(),"循环端点 "+name)
			ck(sound.playing[name].stream==stream,"环境流 "+name)
		else:
			sound.cue(name)
			ck(sound.shots[sound.index].stream==stream,"动作流 "+name)
		assigned.append(name)
	sound.tread("28_deck",true)
	ck(sound.step_voice.stream==sound.streams.boards,"楼板脚步")
	sound.tread("28_clay",false)
	ck(sound.step_voice.stream==sound.streams.clay,"陶土脚步")
	sound.mix_zone(4.4,demo.feet,false,Vector3.INF,false)
	var wind:float=sound.loudness.wind
	ck(wind>0. and sound.loudness.lute>0. and sound.loudness.flute==0. and sound.loudness.hearth==0.,"分食前环境")
	sound.mix_zone(2.41,demo.feet,true,demo.feet,true)
	ck(sound.loudness.wind<wind and sound.loudness.hearth>0. and sound.loudness.flute>0.,"室内与添席")
	sound.level("music",0.)
	ck(sound.loudness.lute==0. and sound.loudness.wind>0.,"只关音乐")
	sound.level("events",0.)
	var index:int=sound.index
	sound.cue("bell")
	ck(sound.index==index,"只关动作")
	sound.level("events",.81)
	sound.level("music",.56)
	key(KEY_K)
	sound.cue("crack")
	sound.mix_zone(1.,demo.feet,true,demo.feet,false)
	ck(sound.muted and sound.index==index and sound.loudness.values().max()==0.,"静音不再触发")
	key(KEY_K)
	sound.mix_zone(.25,demo.feet,true,Vector3.INF,false)
	ck(sound.loudness.wind>0. and not sound.muted,"静音恢复")
	print("28 音频已赋流 ",JSON.stringify(assigned),"，设备输出 ",sound.device_active)

func _controls() -> void:
	_touch_zones()
	key(KEY_W)
	for i in 19:demo._physics_process(1./60.)
	ck(demo.feet.z<4095.2 and demo.velocity.length()>3.6,"键盘前进")
	key(KEY_W,false)
	for i in 10:demo._physics_process(1./60.)
	ck(demo.velocity.length()<.01,"起停")
	key(KEY_M)
	key(KEY_Z)
	ck(demo.menu=="map" and demo.hud.large_map and demo.held.is_empty(),"键盘大地图")
	key(KEY_Z)
	ck(not demo.hud.large_map,"局部地图")
	key(KEY_ESCAPE)
	var movement:=InputEventMouseMotion.new()
	movement.relative=Vector2(242.,-84.)
	demo._input(movement)
	ck(absf(demo.yaw)>.58 and not demo.entry_sight,"手动接管相机")
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	var zoom:float=demo.zoom
	demo._input(wheel)
	ck(demo.zoom<zoom,"滚轮镜距")
	key(KEY_ALT)
	ck(demo.close_view,"近看")
	demo._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	ck(demo.velocity==Vector3.ZERO and not demo.close_view and demo.held.is_empty(),"失焦清键")
	demo._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	joy(JOY_BUTTON_BACK)
	ck(demo.menu=="map" and demo.use_pad,"手柄看图")
	joy(JOY_BUTTON_DPAD_UP)
	ck(demo.hud.large_map,"手柄切层")
	joy(JOY_BUTTON_B)
	joy(JOY_BUTTON_LEFT_STICK)
	ck(demo.running,"手柄快行")
	joy(JOY_BUTTON_START)
	joy(JOY_BUTTON_DPAD_LEFT)
	var first:String=demo.store.last_name
	ck(first.ends_with(".json") and demo.menu=="pause" and not demo.running,"手柄行簿保存")
	joy(JOY_BUTTON_DPAD_RIGHT)
	ck(demo.menu.is_empty() and not zone.blocked(demo.feet),"手柄重读")
	zone.use("28_oldoven_cart",Routes.local(1.618,-6.14))
	joy(JOY_BUTTON_X)
	joy(JOY_BUTTON_RIGHT_SHOULDER)
	joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_Y)
	ck(demo.builder.active and not demo.builder.snapped and demo.builder.index==1 and demo.builder.free_angle>.2,"手柄切件与自由角")
	_touch_zones()
	key(KEY_Z)
	key(KEY_C)
	key(KEY_BRACKETRIGHT)
	ck(demo.builder.upper and demo.builder.reach>3.2,"楼层和前伸")
	key(KEY_B)
	ck(not demo.builder.active and not is_instance_valid(zone.construct.preview_node),"回收图样")
	demo._clear_input()
	var size:Vector2=demo.get_viewport().get_visible_rect().size
	var pad:=Vector2(size.x*.091,size.y*.822)
	var aim:=Vector2(size.x*.493,size.y*.361)
	touch(2,pad)
	touch(7,aim)
	var yaw:float=demo.yaw
	drag(2,pad+Vector2(0,-64),Vector2(0,-64))
	drag(7,aim+Vector2(111.,0),Vector2(111.,0))
	ck(demo.stick.length()>.8 and absf(demo.yaw-yaw)>.3 and demo.fingers.size()==2,"双指走看")
	touch(7,aim,false,true)
	ck(demo.fingers.size()==1 and demo.stick.length()>.7,"取消右指保留左手")
	touch(2,pad,false)
	ck(demo.fingers.is_empty() and demo.stick==Vector2.ZERO,"松指不漂移")
	touch(3,pad)
	drag(3,pad+Vector2(52,17),Vector2(52,17))
	touch(4,aim)
	demo._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ck(demo.fingers.is_empty() and demo.stick==Vector2.ZERO,"多指失焦释放")
	demo._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	demo.hud.touch_layout()
	var map:Vector2=demo.hud.hits.map.get_center()*demo.hud.page_scale
	touch(9,map)
	ck(demo.menu=="map" and demo.fingers.is_empty(),"触屏切图")
	demo.command("continue")
	key(KEY_N)
	for i in 144:demo._physics_process(1./60.)
	ck(is_equal_approx(zone.darkness,1.) and demo.key.light_energy<.4,"夜过渡")
	key(KEY_L)
	ck(zone.low_detail and not demo.key.shadow_enabled and not zone.village.trim.visible,"界面切档")
	key(KEY_L,true,true)
	ck(zone.low_detail,"按键重复不抖动")
	key(KEY_L)
	key(KEY_N)
	for i in 144:demo._physics_process(1./60.)
	ck(zone.darkness==0. and not zone.low_detail and demo.key.shadow_enabled,"昼过渡")
	print("28 输入事件模拟 · 鼠键、手柄、双指、取消、失焦、地图、明暗与档位；横屏 7 尺寸，最小操作边 ",snappedf(smallest,.01)," 逻辑像素")

func _run() -> void:
	demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	demo.set_physics_process(false)
	zone=demo.zone
	await physics_frame
	_controls()
	_audio()
	demo.free()
	print("28 操作与分路 · 断言 ",checks,"，失败 ",errors.size())
	quit(0 if errors.is_empty() else 1)
