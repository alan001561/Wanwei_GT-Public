extends SceneTree

# 独立入口回归。按项目配置载入，使用根视口输入事件、试玩控制器、真实胶囊和双册落盘。
# 每次只保留一个项目实例。固定时间推进跳过空等，不代替渲染或设备性能测试。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
const Edges = preload("19_edges.gd")
const Drain = preload("19_drain.gd")
const Crossings = preload("19_crossings.gd")
const DemoPath := "res://19_demo/19_demo.tscn"
const ScriptPath := "res://19_demo/19_demo.gd"
const DT := 1.0/60.0
var scene: PackedScene
var guest
var issues: Array[String] = []
var checks := 0
var key := ""
var total_steps := 0
var total_travel := 0.0
var reached: PackedStringArray = []
var last_mem := 0
var deadline := 0

func _initialize() -> void:
	deadline = Time.get_ticks_msec()+135000
	call_deferred("_run")

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec()>deadline:
		printerr("独立入口验证超时，检查上方运行错误。")
		quit(2)
	return false

func expect(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		issues.append(label)
		printerr("未通过 · ",label)
	return condition

func _key(code: Key, down: bool, echo := false, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.echo = echo
	e.shift_pressed = shift
	root.push_input(e,true)

func tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)

func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		root.push_input(e,true)

func finger(number: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = down
	e.index = number
	e.position = p
	root.push_input(e,true)

func swipe(number: int, p: Vector2, offset: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = number
	e.position = p
	e.relative = offset
	root.push_input(e,true)

func click_at(p: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e,true)

func tick(n := 1) -> void:
	for i in range(n):
		guest._physics_process(DT)
		if not guest.completed:
			guest.district.advance_local(DT)
		total_steps += 1

func boot() -> bool:
	guest = scene.instantiate()
	if not expect(guest.get_script()!=null and guest.get_script().resource_path==ScriptPath,"主场景根脚本已挂载"):
		guest.free()
		guest = null
		return false
	guest.test_key = key
	root.add_child(guest)
	if not expect(guest.running and guest.district!=null and guest.feet!=null,"独立层就绪"):
		return false
	guest.set_physics_process(false)
	guest.district.set_process(false)
	await physics_frame
	await physics_frame
	await process_frame
	expect(guest.get_node("District").scene_file_path=="res://districts/glass_deep/19_emberkiln/module.tscn","可移植场景引用")
	expect(guest.feet.position==P.O and guest.district.focus==P.O,"Spawn 和焦点")
	expect(guest.eye.current and guest.eye==root.get_camera_3d() and guest.eye.transform.is_finite(),"试玩镜头激活")
	expect(guest.env!=null and guest.sun!=null and guest.bounce!=null and guest.hud.visible,"环境、灯光、行笺")
	expect(guest.store.folder.begins_with("res://.19_local/proof/19_entry_"),"仅测试槽")
	expect(guest.district.find_children("*","Camera3D",true,false).is_empty() and guest.district.find_children("*","WorldEnvironment",true,false).is_empty(),"模块无演示节点")
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		expect(guest.district.has_method(method),"保留接口 "+method)
	last_mem = maxi(last_mem,OS.get_static_memory_usage())
	return issues.is_empty()

func close_guest() -> void:
	if is_instance_valid(guest):
		if guest.get("feet"):
			total_travel += guest.feet.travelled
		if guest.get("district") and guest.district.get("sound"):
			guest.district.sound.stop_all()
		guest.queue_free()
		guest = null
		await Drain.settle(self)

func direct_boot() -> bool:
	# 不设置 test_key，也不附加试玩参数。验证真正的引擎回调和只读保障。
	if not expect(DisplayServer.get_name()=="headless","复测只允无窗口启动"):
		return false
	guest = scene.instantiate()
	if not expect(guest.get_script()!=null,"场景脚本可实例化"):
		guest.free()
		guest = null
		return false
	root.add_child(guest)
	await physics_frame
	await physics_frame
	await process_frame
	if not expect(guest.running and guest.transient_run and guest.store.generation==0,"默认无窗口启动不读试玩档"):
		return false
	last_mem = maxi(last_mem,OS.get_static_memory_usage())
	var p: Vector3 = guest.feet.position
	_key(KEY_W,true)
	for i in range(13):
		await physics_frame
	_key(KEY_W,false)
	for i in range(11):
		await physics_frame
	var meters := p.distance_to(guest.feet.position)
	expect(meters>0.14 and guest.feet.grounded>0 and guest.feet.velocity.is_zero_approx(),"引擎实际物理回调接收按键并刹停")
	tap(KEY_F5)
	expect(guest.store.generation==0 and guest.note.contains("未更动"),"默认无窗口拒绝写入")
	print("默认入口 · 无附加参数 · 引擎推进 24 物理帧，移动 %.3f m，测试写入关闭，行笺尺寸 " % meters, guest.hud.size,"，热区 ",guest.hud.regions.keys())
	if expect(guest.hud.regions.has("help") and guest.hud.regions.has("walk"),"入口操作热区存在"):
		var help: Vector2 = guest.hud.regions.help.get_center()*guest.hud.scale_ui
		click_at(help)
		await process_frame
		await process_frame
		expect(guest.hud.help_open and guest.hud.regions.size()==1,"鼠标点击行笺，底层热区隔离")
		tap(KEY_SPACE)
		expect(not guest.walking_guide,"帮助展开时不误触步行")
		if guest.hud.help_open and guest.hud.regions.has("help"):
			var close: Vector2 = guest.hud.regions.help.get_center()*guest.hud.scale_ui
			finger(2,close,true)
			finger(2,close,false)
			await process_frame
			expect(not guest.hud.help_open,"触摸关闭行笺")
	# 出生点不在工位前，右上和右下此时同时显示循路。按实际绘制位置发事件，
	# 不从热区字典反推坐标，避免某一按钮被另一条同名记录覆盖后漏验。
	finger(3,guest.hud.size*0.5,true)
	finger(3,guest.hud.size*0.5,false)
	await physics_frame
	await process_frame
	await process_frame
	var view: Vector2 = guest.hud.viewport_size
	var upper := Vector2(view.x-73.0,140.5)*float(guest.hud.scale_ui)
	var lower := Vector2(view.x-136.0,view.y-60.0)*float(guest.hud.scale_ui)
	print("触屏循路 · 上方命中 [",guest.hud.hit_at(upper),"]，下方命中 [",guest.hud.hit_at(lower),"]")
	finger(3,upper,true)
	var started: bool = guest.walking_guide and guest.finger_look<0
	finger(3,upper,false)
	if not expect(started,"右上循路可触发且不抢占转镜"):
		return false
	finger(3,lower,true)
	finger(3,lower,false)
	expect(not guest.walking_guide,"右下触摸可停止上方启动的循路")
	finger(3,lower,true)
	finger(3,lower,false)
	expect(guest.walking_guide,"右下触摸可重新循路")
	finger(3,upper,true)
	finger(3,upper,false)
	expect(not guest.walking_guide and guest.finger_look<0,"右上触摸可停步且无残余转镜")
	return issues.is_empty()

func verify_controls() -> bool:
	var start := P.O
	var rev: int = guest.district.batch.revision
	tap(KEY_E)
	expect(guest.district.batch.revision==rev,"入口空按不得取土")
	_key(KEY_W,true)
	tick(24)
	var moved: float = start.distance_to(guest.feet.position)
	expect(moved>0.7 and guest.feet.position.z<start.z and guest.feet.grounded>0,"W 键真实落脚")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_key(KEY_W,false)
	var stop: Vector3 = guest.feet.position
	tick(8)
	expect(guest.feet.position==stop and guest.held.is_empty() and guest.feet.velocity.is_zero_approx(),"失焦清键")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	var angle: float = guest.yaw
	finger(0,Vector2(122,403),true)
	finger(1,Vector2(771,378),true)
	swipe(0,Vector2(122,335),Vector2(0,-68))
	swipe(1,Vector2(796,383),Vector2(25,5))
	tick(5)
	expect(guest.yaw!=angle and guest.touch_vector.y<0.0,"双指移动和转镜")
	finger(0,Vector2(122,335),false)
	finger(1,Vector2(796,383),false)
	tick(6)
	expect(guest.finger_left<0 and guest.finger_look<0 and guest.touch_vector==Vector2.ZERO,"抬指释放")
	tap(KEY_SPACE)
	tick(3)
	_key(KEY_D,true)
	tick(2)
	_key(KEY_D,false)
	expect(not guest.walking_guide,"手动行走中断循路")
	pad(JOY_BUTTON_B)
	expect(guest.destination==1,"手柄返程")
	tap(KEY_R)
	expect(guest.destination==0,"恢复工序路线")
	tap(KEY_TAB)
	tap(KEY_TAB)
	expect(guest.destination==2 and guest.route_index==guest.guide.borders["D18_19"],"闭口路线选择")
	for i in range(3):
		tap(KEY_TAB)
	expect(guest.destination==0,"回到随炉")
	tap(KEY_L)
	expect(guest.district.low and not guest.sun.shadow_enabled and not guest.district.rooms.fine[0].visible,"低配生效")
	tap(KEY_L)
	expect(not guest.district.low and guest.sun.shadow_enabled and guest.district.rooms.fine[0].visible,"高配还原")
	tap(KEY_N)
	tick(92)
	expect(guest.district.night>0.99,"暗场切换")
	tap(KEY_N)
	tick(92)
	expect(guest.district.night<0.01,"亮场恢复")
	tap(KEY_H)
	expect(guest.hud.help_open,"键盘行笺")
	tap(KEY_ESCAPE)
	expect(not guest.hud.help_open and guest.destination==0,"收起帮助")
	print("输入检查 · W 实走 %.3f m，失焦、两指、手柄、明暗、低高档已执行" % moved)
	return issues.is_empty()

func verify_bridge_turn() -> bool:
	# 与入口至归灯的连续实走分开。这里只向指引图询问叠层地点，不传送步行体。
	var g = guest.guide
	for h in [0.0,-11.0]:
		var bad: Array[String] = []
		for offset in range(-4,5):
			var at := P.O+Vector3(offset,h,153)
			var road: Vector3 = g.graph.get_point_position(g.nearest(at))
			if absf(road.y-at.y)>0.001:
				bad.append("%d→%.1f" % [offset,road.y])
		var midpoint := P.O+Vector3(0,h,153)
		var first: Vector3 = g.direct(midpoint,g.home,true)
		print("中途改道 · 所在 Y ",midpoint.y,"，首段引向 ",first,"，错层 ",bad)
		expect(bad.is_empty() and absf(first.y-midpoint.y)<6.0,"回焰桥分层改道 "+str(h))
	guest.refresh(true)
	return issues.is_empty()

func go(index: int) -> bool:
	var name: String = "归灯" if index==7 else P.WORK[index][1]
	var start: float = guest.feet.travelled
	tap(KEY_SPACE)
	var n := 0
	while guest.walking_guide and n<2100:
		tick()
		n += 1
	tick(2)
	var hit: bool = guest.on_return if index==7 else guest.nearby==index
	var ok := expect(hit and not guest.walking_guide and n<2100,"按空格沿实路抵达 "+name+"，当前位置 "+str(guest.feet.position)+"，提示 "+guest.note)
	if ok:
		reached.append(name)
		print("实走 ",name," · %.3f m · " % (guest.feet.travelled-start),guest.prompt)
	return ok

func work(index: int, after: int) -> bool:
	if not go(index):
		return false
	var zone: Node3D = guest.district
	if index==0:
		tap(KEY_Q)
		pad(JOY_BUTTON_Y)
		expect(zone.batch.form==1 and zone.batch.glaze==1,"台前换形与窑气")
	if index==2:
		tap(KEY_G)
		expect(zone.batch.glaze==0,"釉室切换")
		tap(KEY_G)
	if index==4:
		expect(zone.workpiece.visible and zone.workpiece.position.distance_to(P.site(P.WORK[4])*Vector3(0,0.899,0.046))<0.001,"台上实体可取")
	var rev: int = zone.batch.revision
	_key(KEY_E,true)
	_key(KEY_E,true,true)
	_key(KEY_E,true)
	_key(KEY_E,false)
	tap(KEY_E)
	if not expect(zone.batch.phase==after and zone.batch.revision==rev+1,"玩家动作只结算一次 "+P.WORK[index][1]):
		return false
	if index!=6:
		expect(zone.workpiece.visible,"在制品可见 "+P.WORK[index][1])
	if index in [0,4]:
		tick(2)
		expect(zone.carry.visible and zone.workpiece.position.distance_to(guest.feet.position)<1.5,"实物随行")
		tap(KEY_C)
		tick(26)
		expect(guest.eye.fov<40.0 and guest.distance<=0.86 and guest.eye.transform.is_finite(),"近看镜头")
		tap(KEY_C)
		tick(30)
	if index in [2,5]:
		tick(43)
		expect(zone.carry.visible,"动作后归托")
	if index==1:
		tick(44)
		expect(absf(zone.rooms.wheel.rotation.y)>0.01,"手轮旋转")
		tick(101)
		expect(zone.batch.phase==Batch.Phase.SHAPED,"手轮成坯")
	if index==6:
		expect(zone.batch.issued==1 and zone.batch.served==1 and zone.served_dishes.size()==1 and zone.rooms.new_seam.visible,"一席、一盏、锔瓦")
	return issues.is_empty()

func first_run() -> bool:
	if not await boot():
		return false
	if not expect(guest.store.generation==0 and guest.district.batch.phase==Batch.Phase.EMPTY,"新槽缺档开局"):
		return false
	if not verify_controls():
		return false
	for idx in range(4):
		if not work(idx,[1,2,4,5][idx]):
			return false
	guest.district.advance_local(9.549)
	expect(guest.district.batch.phase==Batch.Phase.SOAK and guest.district.batch.elapsed==2899,"收火前一毫秒")
	tap(KEY_F5)
	var n: int = guest.store.generation
	tap(KEY_F5)
	expect(n>0 and guest.store.generation==n and guest.saved_elapsed==2899,"F5 落盘，重复保存不挤掉上册")
	print("切出 · 第 ",n," 册，保温 ",guest.saved_elapsed," ms")
	return issues.is_empty()

func reload_run() -> bool:
	if not await boot():
		return false
	var b = guest.district.batch
	expect(b.phase==Batch.Phase.SOAK and b.elapsed==2899 and b.form==1 and b.glaze==1,"重进同炉和选项")
	guest.district.advance_local(0.001)
	expect(b.phase==Batch.Phase.REST and b.issued==0 and guest.district.rooms.glint.visible,"切回熄火转余温")
	guest.district.advance_local(4.799)
	tap(KEY_E)
	expect(b.phase==Batch.Phase.REST and b.issued==0,"余温未过拒取")
	guest.district.advance_local(0.001)
	expect(b.phase==Batch.Phase.READY and not guest.district.rooms.glint.visible,"余温散尽")
	for idx in range(4,7):
		if not work(idx,[10,11,0][idx-4]):
			return false
	if not expect(guest.destination==1,"落席引导返回") or not go(7):
		return false
	tap(KEY_E)
	expect(guest.completed and not guest.district.is_processing() and guest.store.generation>0,"归灯保存并结束")
	var saved: Dictionary = guest.store.read_best()
	expect(saved.get("served")==1 and saved.get("issued")==1 and saved.get("last")==3,"回读已落席")
	tap(KEY_W)
	expect(guest.completed and guest.feet.velocity.is_zero_approx(),"结束后不可误行")
	pad(JOY_BUTTON_A)
	expect(not guest.completed and guest.district.is_processing(),"可接续游览")
	guest.district.set_process(false)
	verify_bridge_turn()
	return issues.is_empty()

func proof_reentry() -> bool:
	if not await boot():
		return false
	var z = guest.district
	expect(z.batch.served==1 and z.batch.issued==1 and z.served_dishes.size()==1 and z.rooms.new_seam.visible,"第三次进场仍一件、锔瓦仍在")
	expect(z.workpiece.mesh==null and not z.workpiece.visible,"上炉无游离副本")
	for id in P.SEAMS:
		expect(not z.ground.open[id] and z.blocked(P.inward(id,9.7)),"独立闭口 "+id)
		expect(Edges.audit(z.ground,id).is_empty(),"接缝 "+id)
	var fault := Edges.deform(z.ground,"D19_20")
	expect(fault.size()==1 and fault[0].contains("ΔY=") and Edges.audit(z.ground,"D19_20").is_empty(),"一毫米故障可定位并恢复")
	print("接缝临时故障 · ",fault)
	var latest: int = guest.store.generation
	var broken: Dictionary = z.snapshot()
	broken.erase("elapsed")
	var bytes := JSON.stringify({"n":latest+1,"state":broken})
	var f := FileAccess.open(guest.store.path(latest+1),FileAccess.WRITE)
	if not expect(f!=null,"故障样本仅写自测册"):
		return false
	f.store_string(JSON.stringify({"data":bytes,"sha256":bytes.sha256_text()}))
	f.close()
	var recovered: Dictionary = guest.store.read_best()
	expect(recovered.get("served")==1 and guest.store.generation==latest and str(guest.store.messages).contains("/elapsed"),"缺字段定位并回退")
	print("测试册故障 · ",guest.store.messages," · 恢复至 ",latest)
	expect(guest.store.save(z.snapshot()) and guest.store.read_best().get("issued")==1 and guest.store.messages.is_empty(),"修复并重读")
	return issues.is_empty()

func verify_roads() -> bool:
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	if not await boot():
		return false
	var check := Crossings.new()
	return await check.run(self)

func _run() -> void:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene","")
	print("读取项目主场景 · ",entry)
	if not expect(entry==DemoPath and ResourceLoader.exists(ScriptPath),"主场景及其引用存在"):
		quit(1)
		return
	scene = load(entry) as PackedScene
	if not expect(scene!=null,"主场景可加载"):
		quit(1)
		return
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	var passed: bool = await direct_boot()
	await close_guest()
	if passed:
		passed = await first_run()
	await close_guest()
	if passed:
		passed = await reload_run()
		await close_guest()
	if passed:
		passed = await proof_reentry()
		await close_guest()
	if passed:
		passed = await verify_roads()
		await close_guest()
	print("入口回归 · 触达 ",reached," · 逐帧推进 ",total_steps," 步 · 累计实走 %.3f 米" % total_travel)
	print("无窗口静态内存抽样最大 ",last_mem," bytes，非 GPU 或全进程峰值")
	print("核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if passed and issues.is_empty() and reached.size()==8:
		print("19_ENTRY_OK")
		quit(0)
	else:
		quit(1)
