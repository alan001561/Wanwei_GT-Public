extends SceneTree
## 独立演示层。输入实际事件，按固定步长推进并核对近景选择与脚下。
const Visit := preload("res://demo/27_visit.tscn")
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var demo
var checks:=0
var errors:=0
var max_target:=0.
var trace:=[]

func _initialize() -> void:
	run.call_deferred()

func ok(v: bool,label: String) -> void:
	checks+=1
	if not v:
		errors+=1
		if errors<32:print("失败　",label)

func key(code: int,down: bool=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	demo._input(e)

func press(code: int) -> void:
	key(code)
	key(code,false)

func tick(frames: int=1) -> void:
	for i in frames:
		demo.update_walk(1./60.)
		demo.zone.garden.advance(1./60.)
	demo.zone.refresh()
	demo.update_camera(.1)

func record(label: String) -> void:
	var cur: Dictionary=demo.near
	var farm=demo.zone.garden
	trace.append([label,str(demo.p),cur.get("id",""),farm.total(),farm.sum_of("tea"),farm.sum_of("shared"),demo.walked])
	print("  ",label,"　",demo.p,"　",cur.get("id","远离"),"　背篓 ",farm.total(),"　带茶 ",farm.sum_of("tea"),"　留席 ",farm.sum_of("shared"))

func guided(kind: String,n: int,with_key: bool=true) -> void:
	var target: Dictionary=demo.site(kind,n)
	var dest:=G.vec(target.access)+G.ORIGIN
	if with_key:press(KEY_G)
	else:demo.start_walk(target)
	var i:=0
	while demo.travel.travelling and i<2200:
		demo.update_walk(1./60.)
		i+=1
	demo.zone.garden.advance(i/60.)
	demo.zone.refresh()
	demo.update_camera(.03,true)
	max_target=maxf(max_target,demo.p.distance_to(dest))
	ok(not demo.travel.travelling and demo.p.distance_to(dest)<.38,"引路到达 "+target.id+" 停在 "+str(demo.p)+" 目标 "+str(dest))
	ok(demo.near.get("id","")==target.id,"交互焦点 "+target.id+"，实际 "+demo.near.get("id","无"))
	ok(not demo.zone.blocked(demo.p),"到达后可动")
	if demo.travel.travelling:demo.travel.halt()

func mouse(button: int,down: bool,p: Vector2) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=button;e.pressed=down;e.position=p
	demo._input(e)

func tap(id: int,p: Vector2,down: bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=id;e.position=p;e.pressed=down
	demo._input(e)

func swipe(id: int,p: Vector2,delta: Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=id;e.position=p;e.relative=delta
	demo._input(e)

func walk_as_guest() -> void:
	var farm=demo.zone.garden
	ok(demo.p==G.ORIGIN and not demo.off_focus,"新档就绪")
	ok(demo.camera.current and demo.pivot_empty and demo.guest.get_child_count()==0,"隔离挂点与镜头")
	record("入圃")
	guided("stock",0)
	press(KEY_Q)
	ok(farm.state.bag.cuts[0]==1,"母株分苗")
	record("母株")
	guided("plot",0)
	press(KEY_F)
	press(KEY_B)
	press(KEY_E)
	press(KEY_Q)
	press(KEY_R)
	ok(farm.state.plots[0].cut and farm.state.plots[0].shade==1 and farm.state.plots[0].soil==1,"手动配土、播苗、调帘、引泉")
	record("栽一畦")
	tick(36)
	press(KEY_T)
	ok(farm.state.held.get("herb",-1)==0,"托起幼株")
	ok(demo.suggestion()==demo.site("plot",1) and "移栽灯盏姜" in demo.target_name(),"循灯优先移到相邻空畦")
	guided("plot",1)
	press(KEY_E)
	ok(farm.state.plots[1].herb==0 and farm.state.held.is_empty(),"在第二畦放下")
	ok(not farm.state.plots[1].has("from_bed"),"根团放下后移除临时来源")
	ok(farm.state.plots[0].border==1 and farm.state.plots[1].border==0,"篱笆不随植株移动")
	farm.advance(28.)
	demo.zone.refresh()
	press(KEY_E)
	ok(farm.sum_of("leaf")>0,"真实操作采叶")
	record("采叶")
	guided("brew",1)
	press(KEY_E)
	ok(farm.sum_of("tea")==1,"茶进入背篓")
	record("茶灶")
	guided("share",1)
	press(KEY_E)
	ok(farm.sum_of("shared")==1,"同席")
	record("留盏")
	guided("return",0)
	press(KEY_E)
	ok(demo.hud.summary and demo.saved_once,"归程结束页")
	ok(demo.slot.read_latest().get("garden",{}).get("shared",[0])[0]==1,"归程落档")
	record("归程")
	press(KEY_SPACE)
	ok(not demo.hud.summary,"继续游圃")
	print("首轮取茶路线实走 %.3f 米，最远靠近偏差 %.3f 米"%[demo.walked,max_target])

func devices() -> void:
	var before: Vector3=demo.p
	key(KEY_W)
	tick(25)
	ok(before.distance_to(demo.p)>.46,"键盘起步")
	demo._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(demo.controls.movement()==Vector2.ZERO and demo.velocity==Vector3.ZERO,"失焦清键")
	demo._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	before=demo.p
	tick(6)
	ok(before==demo.p,"切回无残速")
	var angle: float=demo.yaw
	mouse(MOUSE_BUTTON_LEFT,true,Vector2(616,422))
	var drag:=InputEventMouseMotion.new()
	drag.relative=Vector2(52,9)
	demo._input(drag)
	mouse(MOUSE_BUTTON_LEFT,false,Vector2(668,431))
	ok(absf(demo.yaw-angle)>.1,"鼠标拖转")
	tap(1,Vector2(151,691),true)
	tap(2,Vector2(824,392),true)
	angle=demo.yaw
	swipe(1,Vector2(151,576),Vector2(0,-115))
	swipe(2,Vector2(919,431),Vector2(95,39))
	ok(demo.controls.movement().length()>.56 and absf(demo.yaw-angle)>.08,"双指分行转向")
	tap(2,Vector2(919,431),false)
	ok(demo.controls.rotating==-1 and demo.controls.joystick==1,"只释放视角")
	tap(1,Vector2(151,576),false)
	ok(demo.controls.movement().length()==0,"抬指不残留")
	var stick:=InputEventJoypadMotion.new()
	stick.axis=JOY_AXIS_LEFT_X
	stick.axis_value=.69
	demo._input(stick)
	ok(demo.controls.movement().x>.5,"摇杆轴")
	var start:=InputEventJoypadButton.new()
	start.button_index=JOY_BUTTON_START;start.pressed=true
	demo._input(start)
	ok(demo.hud.open and demo.controls.movement().length()==0,"切页清摇杆")
	for i in 5:
		demo.hud.show_tab(i)
		await process_frame
		await process_frame
		ok(demo.hud.open and demo.hud.tab==i,"手札翻页")
	press(KEY_ESCAPE)
	press(KEY_N);press(KEY_L);press(KEY_V)
	ok(demo.night==1. and demo.low and demo.audio.muted,"昼夜、低配、静音")
	for bus in demo.audio.BUS:
		var idx:=AudioServer.get_bus_index(bus)
		ok(idx>0 and AudioServer.is_bus_mute(idx),"音路 "+str(bus))
	press(KEY_N);press(KEY_L);press(KEY_V)
	for j in 2:
		var stream: AudioStreamWAV=demo.audio.players[j].stream
		ok(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_end==roundi(stream.mix_rate*stream.get_length()) and stream.stereo,"水声及旋律循环")
	demo.hud.touches=false
	press(KEY_M)
	press(KEY_1)
	ok(demo.travel.travelling and demo.travel.pin=="W","地图西口")
	tick(10)
	key(KEY_D)
	tick(3)
	ok(not demo.travel.travelling,"手动接管循灯")
	key(KEY_D,false)
	demo.clear_controls()
	print("设备事件　键鼠、双指、手柄、失焦、切图、昼夜、静音")

func controller_prompts() -> void:
	var event:=InputEventJoypadButton.new()
	event.pressed=true
	event.button_index=JOY_BUTTON_START
	demo._input(event)
	ok(demo.hud.controller and demo.hud.open and not demo.hud.touches,"手柄接管按键提示")
	event.button_index=JOY_BUTTON_DPAD_DOWN
	demo._input(event)
	var k: int=demo.hud.row
	await process_frame
	await process_frame
	ok(not demo.hud.hitboxes.is_empty(),"已收到百草笺热区")
	event.button_index=JOY_BUTTON_RIGHT_STICK
	demo._input(event)
	ok(demo.travel.travelling and not demo.hud.open and demo.hud.hitboxes.is_empty(),"按下右摇杆寻圃内母株，合页当帧清空旧热区")
	for j in 1800:
		if not demo.travel.travelling:break
		demo.update_walk(1./60.)
	tick(55)
	demo.hud.queue_redraw()
	await process_frame
	await process_frame
	ok(demo.near.get("id")==demo.site("stock",k).id,"手柄循灯到百草笺对应实物")
	ok(demo.hud.last_actions==["南  采种","西  分株","北  辨叶"],"母株交互显示实际手柄键")
	press(KEY_R)
	demo.hud.queue_redraw()
	await process_frame
	await process_frame
	ok(not demo.hud.controller and demo.hud.last_actions==["E  采种","Q  分株","R  辨叶"],"切回键鼠提示")
	ok(demo.hud.last_notice.has_area() and not demo.hud.last_instruction.intersects(demo.hud.last_notice),"辨叶消息避开循灯提示")
	tap(3,Vector2(100,550),true)
	var cancel:=InputEventScreenTouch.new()
	cancel.index=3
	cancel.canceled=true
	demo._input(cancel)
	ok(demo.hud.touches and demo.controls.joystick<0 and demo.controls.movement()==Vector2.ZERO,"触屏取消不留移动轴")
	demo.hud.touches=false
	print("手柄百草笺选中 ",k,"　右摇杆寻株、按键提示切换、合页清理和触屏取消")

func visit_targets() -> void:
	var reached:=0
	var old_errors:=errors
	for k in 12:
		var prev:=errors
		guided("stock",k,false)
		if prev==errors:reached+=1
	for k in 8:
		var prev:=errors
		guided("plot",k,false)
		if prev==errors:reached+=1
	for k in ["mist","soil","brew","store","share"]:
		var prev:=errors
		guided(k,0,false)
		if prev==errors:reached+=1
	print("圃内连续寻路　",reached," / 25　异常 ",errors-old_errors)

func camera_checks() -> void:
	var record_max:=0.
	var shortest:=20.
	for room in demo.zone.geometry.rooms:
		for marker in [room.station,room.door,room.approach]:
			demo.p=G.ORIGIN+G.vec(marker)
			for j in 12:
				demo.yaw=j*TAU/12.
				demo.pitch=.146 if j%2==0 else .484
				demo.update_camera(.0167,true)
				var span: float=demo.camera.position.distance_to(demo.eye)
				record_max=maxf(record_max,span)
				shortest=minf(shortest,span)
				ok(is_finite(span) and span>=.235 and span<demo.distance+.01,"机位距离 "+room.name)
				var ray:=PhysicsRayQueryParameters3D.create(demo.eye,demo.camera.position,7)
				var hit: Dictionary=demo.get_world_3d().direct_space_state.intersect_ray(ray)
				ok(hit.is_empty(),"镜头射线 "+room.name)
	print("门框和工位 216 组机位　最短 %.3f m　最长 %.3f m"%[shortest,record_max])

func guidance_limits() -> void:
	var state: Dictionary=demo.zone.snapshot()
	var f=demo.zone.garden
	demo.zone.restore(f.initial())
	ok(f.perform(demo.site("stock",0),"divide").ok,"循灯分苗")
	demo.hud.show_tab(0)
	demo.hud.row=1
	press(KEY_E)
	ok(demo.suggestion()==demo.site("stock",1),"选中的种子缺货时先去对应母株")
	press(KEY_C)
	ok(demo.suggestion()==demo.site("plot",0),"换回已有分苗指向空畦")
	ok(f.perform(demo.site("plot",0),"plant").ok,"循灯后种下")
	f.advance(40.)
	for i in 17:
		f.advance(3.2)
		ok(f.perform(demo.site("stock",i%12),"pick").ok,"积累待寄存种子")
	ok(f.total()==17 and f.estimate(f.state.plots[0])>1 and demo.suggestion()==demo.site("store"),"背篓只剩一格时，先去寄存再整株采叶")
	ok(f.perform(demo.site("store"),"put").ok and demo.suggestion()==demo.site("plot",0),"寄存后回成熟畦")
	for k in 3:
		f.advance(40.)
		ok(f.perform(demo.site("plot",0),"reap").ok and f.perform(demo.site("store"),"put").ok,"留根复采并寄存")
	ok("留种" in demo.target_name() and demo.suggestion()==demo.site("plot",0),"三收后提示干叶留种")
	demo.zone.restore(f.initial())
	for i in 8:
		ok(f.perform(demo.site("stock",i),"divide").ok and f.perform(demo.site("plot",i),"plant").ok,"种满八畦")
	ok(f.perform(demo.site("plot",6),"lift").ok and demo.suggestion()==demo.site("plot",6),"无其他空畦时允许放回原处")
	demo.zone.restore(state)
	ok(demo.zone.snapshot()==state,"循灯边界用例不改变试玩快照")
	print("循灯复核　缺种、换种、余一格寄存、干叶回种、八畦已满时放回原处")

func run() -> void:
	demo=Visit.instantiate()
	demo.test_mode=true
	root.add_child(demo)
	demo.set_physics_process(false)
	demo.zone.suspended=true
	await physics_frame
	await physics_frame
	walk_as_guest()
	await devices()
	await controller_prompts()
	visit_targets()
	camera_checks()
	guidance_limits()
	await demo.audio.drain()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var out:=FileAccess.open("res://.27_test/27_input.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":errors,"trace":trace,"max_guidance_error":max_target},"\t"))
	out.close()
	demo.queue_free()
	await process_frame
	print("试玩事件　",checks," 项　失败 ",errors)
	quit(0 if errors==0 else 1)
