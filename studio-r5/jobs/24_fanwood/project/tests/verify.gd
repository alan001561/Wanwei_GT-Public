extends SceneTree
## 本轮独立入口回归。只经真实主场景、视口按键、既有移动器和互动处理，不给背包赋值。
const A=preload("res://districts/glass_deep/24_fanwood/24_atlas.gd")
const P=preload("res://districts/glass_deep/24_fanwood/24_places.gd")
const Walk=preload("res://demo/24_walk.gd")
const Slot=preload("res://demo/24_slot.gd")
var main:PackedScene
var game:Walk
var label:=""
var checks:=0
var failed:=PackedStringArray()
var prompts:=PackedStringArray()
var boot_count:=0
var first_distance:=0.
var saved_at:=Vector3.ZERO
var tick0:=0
var frame0:=0
var checked_frames:=0

func _initialize() -> void:
	call_deferred("_exercise")

func _process(_dt:float) -> bool:
	# 某次 await 前若脚本异常，不能让命令永久挂起或成为无回执的成功。
	if tick0>0 and Time.get_ticks_msec()-tick0>60000:
		printerr("失败  独立入口回归超时，最近一次断言序号 ",checks)
		quit(3)
	return false

func _check(valid:bool,description:String) -> bool:
	checks+=1
	if not valid:
		failed.append(description)
		printerr("失败  ",description)
	return valid

func _key(code:Key,down:bool,repeat:=false) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	ev.echo=repeat
	root.push_input(ev,true)

func _step(n:=1) -> void:
	# 等待引擎物理帧。控制器、交互、风磨和反馈均按试玩的正常调度运行。
	for i in n:
		await physics_frame
		checked_frames+=1

func _tap(code:Key) -> void:
	_key(code,true)
	await _step()
	_key(code,false)
	await _step()

func _travel(code:Key,stop:String,limit:int) -> bool:
	var before:=game.motor.feet
	var old:Vector3=before
	var frames:=0
	var good:=true
	_key(code,true)
	for i in limit:
		await _step()
		frames+=1
		var p:Vector3=game.motor.feet
		if p.distance_to(old)>.115 or not A.owns(p) or game.zone.blocked(p) or absf(game.zone.floor_height(p)-p.y)>.002:
			good=false
			break
		old=p
		if game.zone.near(p)==stop: break
	_key(code,false)
	await _step(12)
	var point:=game.motor.feet
	print("实走  ",before," → ",point,"  步数 ",frames,"  目标 ",stop,"  提示 ",game.hud.prompt)
	_check(good,"途中连续贴地且未穿模 "+stop)
	_check(game.motor.recovery_count==0 and game.motor.snags==0,"途中没有恢复瞬移 "+stop)
	return _check(game.zone.near(point)==stop and not game.hud.prompt.is_empty(),"到达目标并展示交互 "+stop)

func _observe(key:String,line:String,_point:Vector3) -> void:
	prompts.append(key)
	print("反馈  ",key,"  ",line)

func _open() -> bool:
	var n:=main.instantiate()
	if not _check(n is Walk,"配置入口实例必须是独立演示层"):
		if n: n.free()
		return false
	game=n
	game.use_test_slot(label)
	root.add_child(game)
	current_scene=game
	boot_count+=1
	# 让视口与物理服务器就绪，保持主场景本身的物理回调开启。
	await physics_frame
	await physics_frame
	if not _check(game.booted and not game._first_tick,"默认主场景已完成首帧"):
		return false
	game.zone.feedback.connect(_observe)
	var test_root:=ProjectSettings.globalize_path("res://").path_join("../.scratch/slots/"+label).simplify_path()
	if not _check(game.slot!=null and game.slot.root==test_root and label!="guest","本次仅挂载组内暂存目录的测试槽"): return false
	_check(game.get_viewport().get_camera_3d()==game.camera and game.camera.current,"当前相机属于演示层")
	_check(game.camera.global_position.is_finite() and game.camera.global_position.distance_to(game.body.global_position)>1.6,"跟随镜头与身位相离且位置有效")
	_check(game.zone.is_node_ready() and game.zone.get_node("Spawn").position==A.START,"模块已就绪且出生点冻结")
	_check(game.zone.actor==null and game.body.get_child_count()==1 and game.body.get_child(0) is CollisionShape3D,"只用物理身位，未造演员")
	_check(game.zone.gate_state.values().count(false)==4,"四口默认关闭")
	return true

func _close() -> void:
	if is_instance_valid(game):
		current_scene=null
		game.queue_free()
		game=null
	await process_frame
	await process_frame

func _first_visit() -> void:
	if not await _open(): return
	_check(game.started_empty and not game.loaded and game.slot.epoch==0,"新槽缺档从零开始")
	_check(game.motor.feet==A.START and not game.zone.blocked(A.START),"出生安全")
	_check(game.zone.bag.grain==0 and game.zone.craft.sheaves.grain.visible,"穗簇可见且行囊为空")
	_check(game.hud.prompt.is_empty() and game.zone.near(game.motor.feet)=="","出生点不弹拾取")
	var tip:=P.point("grain")+Vector3.UP*.89
	_check(game.camera.is_position_in_frustum(tip),"白穗穗顶落在初始相机视锥内")
	var ray:=PhysicsRayQueryParameters3D.create(game.camera.global_position,tip,1|2|4)
	_check(root.world_3d.direct_space_state.intersect_ray(ray).is_empty(),"实体射线从开场机位到穗顶无阻")
	await _tap(KEY_E)
	_check(game.zone.bag.grain==0 and prompts.is_empty() and game.last_action=="","出生点不能隔空采穗")
	if not await _travel(KEY_W,"grain",170): return
	_check("白羽扇穗" in game.hud.prompt,"首次提示对应真实穗簇")
	_key(KEY_E,true)
	await _step()
	_key(KEY_E,true,true)
	await _step(15)
	_key(KEY_E,false)
	_check(game.zone.bag.grain==2 and game.zone.bag.picked.size()==1 and game.zone.bag.picked.has("grain"),"只摘首簇，收两把扇穗")
	_check(not game.zone.craft.sheaves.grain.visible and game.zone.craft.sheaves.grain_2.visible,"首簇隐去，下一簇仍在")
	_check("扇穗  2" in game.hud.pocket and not game.hud.message.is_empty() and game.hud.prompt=="","行囊、反馈和动作提示同步")
	await _tap(KEY_E)
	await _tap(KEY_E)
	_check(game.zone.bag.grain==2 and prompts.count("harvest")==1 and game.zone.craft.pulse_count==1,"按住、键盘回显、再按均不重复结算")
	if not await _travel(KEY_S,"return",255): return
	_check("保存" in game.hud.prompt,"到达两盏灯之间才可存退")
	saved_at=game.motor.feet
	first_distance=game.motor.route_distance
	await _tap(KEY_E)
	_check(game.finished and game.hud.finished and game.save_status==OK,"返回点写入成功后显示结束")
	_check(game.zone.process_mode==Node.PROCESS_MODE_DISABLED and game.save_count==1,"结束后暂停本地旅程")
	await _tap(KEY_E)
	_check(game.save_count==1 and game.slot.epoch==1 and FileAccess.file_exists(game.slot.file(1)),"结束时重复确认不改页")
	print("保存  落点 ",saved_at,"  扇穗 ",game.zone.bag.grain,"  实走 %.3f 米"%first_distance,"  收获反馈次数 ",prompts.count("harvest"))

func _second_visit() -> void:
	if not await _open(): return
	_check(game.loaded and game.slot.epoch==1 and game.zone.last_report.is_empty(),"重新实例化后从磁盘读入有效页")
	_check(game.motor.feet.distance_to(saved_at)<.002 and game.zone.near(game.motor.feet)=="return","在保存的安全落点重进")
	_check(game.zone.bag.grain==2 and not game.zone.craft.sheaves.grain.visible and game.zone.craft.sheaves.grain_2.visible,"扇穗数和首簇外观随存档恢复")
	_key(KEY_W,true)
	for i in 255:
		await _step()
		if game.motor.feet.z<=-9.53: break
	_key(KEY_W,false)
	await _step(12)
	_check(game.motor.feet.distance_to(P.point("grain"))<P.reach("grain"),"重进后实走回到原采集半径")
	await _tap(KEY_E)
	_check(game.zone.near(game.motor.feet)=="" and game.zone.bag.grain==2 and prompts.count("harvest")==1,"重进不能重复收取旧穗")
	_check(game.motor.recovery_count==0 and game.motor.bump_count==0,"重走无瞬移、无接触卡滞")
	print("再访  落点 ",game.motor.feet,"  扇穗 ",game.zone.bag.grain,"  首簇显示 ",game.zone.craft.sheaves.grain.visible,"  收获反馈次数 ",prompts.count("harvest"))
	_missing_field(game.zone.snapshot())

func _missing_field(saved:Dictionary) -> void:
	# 在另一份只为此用例创建的测试槽合成“外层摘要正确、内层缺字段”的损坏新页。
	var bad_label:=label+"_bad"
	var trial:=Slot.new(bad_label)
	if not _check(trial.root.get_file()==bad_label and not DirAccess.dir_exists_absolute(trial.root),"故障注入只在新建临时槽进行"): return
	if not _check(trial.store(saved)==OK,"先写可回退的正常测试页"): return
	var partial:=saved.duplicate(true)
	partial.erase("grain")
	var file:=FileAccess.open(trial.file(2),FileAccess.WRITE)
	if not _check(file!=null,"创建缺字段页"): return
	file.store_string(Slot.envelope(partial,2))
	file.close()
	var recovery:=Slot.new(bad_label)
	var restored:=recovery.load_page()
	var summary:=" / ".join(recovery.report)
	_check("24_fanwood.grain 缺字段" in summary and "页0" in summary,"故障能指出具体页及字段")
	_check(recovery.epoch==1 and restored.get("grain")==2 and restored.get("picked")==["grain"],"退回上一张有效页，数量和穗簇一致")
	_check(recovery.store(restored)==OK and recovery.epoch==2,"回退后可以重新写入新页")
	var repaired:=Slot.new(bad_label)
	var reloaded:=repaired.load_page()
	_check(repaired.report.is_empty() and repaired.epoch==2 and reloaded.get("grain")==2,"修复后从新页正常读取")
	print("隔离故障注入  ",summary,"  回退至序号 1  修复后序号 ",repaired.epoch,"  扇穗 ",reloaded.get("grain"))

func _exercise() -> void:
	tick0=Time.get_ticks_msec()
	frame0=Engine.get_physics_frames()
	var path:String=ProjectSettings.get_setting("application/run/main_scene","")
	print("青扇风林  独立入口与首次采穗回归  场景 ",path)
	if not _check(DisplayServer.get_name()=="headless","仅无窗口运行") or not _check(path=="res://demo/24_walk.tscn" and ResourceLoader.exists(path,"PackedScene"),"配置入口必须存在"):
		_finish()
		return
	main=load(path) as PackedScene
	if not _check(main!=null,"加载配置中的 PackedScene"):
		_finish()
		return
	label="verify24_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]
	var probe:=Slot.new(label)
	if not _check(not DirAccess.dir_exists_absolute(probe.root),"只允许没有历史页的新测试槽"):
		_finish()
		return
	await _first_visit()
	await _close()
	if failed.is_empty():
		await _second_visit()
		await _close()
	_check(boot_count==2,"两次独立场景启动")
	_check(checked_frames>400 and Engine.get_physics_frames()-frame0>=checked_frames,"实际调度物理帧数覆盖全程")
	_finish()

func _finish() -> void:
	print("本轮汇总  断言 ",checks,"  失败 ",failed.size(),"  主场景实例 ",boot_count,"  等待物理帧 ",checked_frames,
		"  时长毫秒 ",Time.get_ticks_msec()-tick0,"  引擎静态内存峰值字节 ",OS.get_static_memory_peak_usage())
	if failed.is_empty(): print("24_fanwood 回归通过  默认入口 → 步行采穗 → 拒绝重复 → 返回存退 → 重进复查")
	quit(0 if failed.is_empty() else 1)
