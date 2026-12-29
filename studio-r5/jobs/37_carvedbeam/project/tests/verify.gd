extends SceneTree
## Godot --headless --path project --script res://tests/verify.gd
## 所有写入位于隔离测试目录。无账号、外部工程、网络和宿主存档依赖。
const Guest:=preload("res://demo/37_guest.tscn")
const Replay:=preload("37_replay.gd")
const Paths:=preload("37_long.gd")
const Rooms:=preload("37_rooms.gd")
const Studios:=preload("37_studios.gd")
const Seams:=preload("37_seams.gd")
const Journal:=preload("res://demo/37_journal.gd")
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const NINE:=["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
const ROOT:="res://tests/.37_output/"
var guest
var bot
var area
var save
var checks: Array=[]
var faults: Array[String]=[]
var details:={}
var started:=0
var before:=0
var tmp:=""
var counter:=""
var events:=0
var ticks:=0
var probes:=0
var misses:=0
var track: Array=[]
var testpath:=""
var authored:={}

func _initialize() -> void:
	call_deferred("_verify")

func expect(ok:bool, desc:String) -> bool:
	checks.append([ok,desc])
	print("✓ " if ok else "✘ ",desc)
	if not ok:faults.append(desc)
	return ok

func _enter() -> void:
	guest=Guest.instantiate()
	guest.testing=true
	guest.journal=Journal.new(testpath)
	root.add_child(guest)
	save=guest.journal
	area=guest.land
	bot=Replay.new()
	bot.bind(guest)
	await physics_frame
	await physics_frame

func _leave() -> void:
	events+=guest.event_count
	ticks+=bot.ticks
	probes+=bot.ray_samples
	misses+=bot.misses
	track.append_array(bot.stops)
	for k in area.fabric.all_keys:authored[k]=true
	if not bot.errors.is_empty():faults.append_array(bot.errors)
	if not bot.physics_ray_mismatches.is_empty():
		details["落脚偏差"+str(events)]=bot.physics_ray_mismatches
	guest.queue_free()
	await process_frame
	await process_frame

func _contract() -> void:
	var complete:=true
	for name37 in NINE:complete=complete and area.has_method(name37)
	expect(complete and area is Node3D and area.position==Vector3.ZERO,"模块根与九接口")
	expect(area.find_children("*","Camera3D").is_empty() and area.find_children("*","WorldEnvironment").is_empty(),"宿主保持相机及环境所有权")
	expect(area.get_node("Spawn").position==Vector3(-4096,-228,-12288) and area.get_node("Return").position==Vector3(-4096,-228,-12280.5),"岛内出生与独立归程点")
	var safe:=true
	for j in 48:
		for i in 9:
			var point:Vector3=area.START+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/48)*float(i)*.5
			if absf(area.floor_height(point)+228)>.0001 or area.blocked(point):safe=false
	for j in range(0,31):
		for x in [-1.5,0,1.5]:
			if area.blocked(area.START+Vector3(x,0,j*.25)):safe=false
	expect(safe,"4 米出生半径 432 点与 3 米进出线 93 点")
	var ids:={}
	var kinds:={}
	for mark in area.anchors():
		if not mark.has_all(["id","position","kind"]) or ids.has(mark.id) or not mark.position is Vector3:
			complete=false
		if mark.id not in area.GATES and not mark.id.begins_with("37_carvedbeam_"): complete=false
		ids[mark.id]=true
		kinds[mark.kind]=kinds.get(mark.kind,0)+1
	expect(complete and kinds.get("gate")==3 and kinds.get("door")==19 and kinds.get("story")==12,"锚点字段、前缀与唯一性")
	var addrs:={}
	for i in range(16):
		for j in range(16):
			var p:=Vector3(-6144+i*256,-228,-14336+j*256)
			addrs[area.address(p)]=true
	var ok:bool=addrs.size()==256 and addrs.has(Vector2i(40,8)) and addrs.has(Vector2i(55,23))
	ok=ok and area.inside(Vector3(-6144,-680,-14336)) and not area.inside(Vector3(-2048,-228,-12288))
	ok=ok and not area.inside(Vector3(-4096,-96,-12288)) and not area.inside(Vector3(-4096,-228,-10240))
	ok=ok and area.address(Vector3(-6144.1,-228,-14336.1))==Vector2i(39,7)
	expect(ok,"256 个寻址格、负数向下取整、半开边界")
	var void_p:Vector3=area.START+Vector3(-780,-20,-786)
	expect(area.floor_height(void_p)==-INF and area.blocked(void_p) and area.blocked(Vector3.INF),"无面、非有限位置不得通行")
	var low:Vector3=area.START+Vector3(0,0,-68)
	var high:=low+Vector3.UP*8.4
	var valid:=true
	for p in [low,high]:
		if area.blocked(p) or absf(area.floor_height(p)-p.y)>.0005:valid=false
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.784,p+Vector3.DOWN*.112,1)
		var result:Dictionary=guest.rider.get_world_3d().direct_space_state.intersect_ray(query)
		if result.is_empty() or absf(result.position.y-p.y)>.0005:valid=false
	expect(valid,"同 XZ 桥下横街、8.4 米高廊分层及物理射线")
	var snap:Dictionary=area.snapshot()
	var current:int=area.fabric.made
	var previously:float=area.floor_height(high)
	area.set_night(1.3)
	area.set_low_detail(true)
	area.set_low_detail(true)
	var detail:bool=area.low_detail and area.night==1.0 and area.fabric.surface.get_shader_parameter("simple")
	detail=detail and area.floor_height(high)==previously and area.fabric.made>current
	area.set_night(0)
	area.set_low_detail(false)
	expect(detail and not area.low_detail and snap==area.snapshot() and area.floor_height(high)==previously,"明暗与低高档切换不改变碰撞和进程")
	var all_closed:=true
	for k in area.GATES:
		var stop:Vector3=area.START+Walk.vec(area.district.joints[k].stop)
		if area.terminals[k].open or not area.blocked(stop):all_closed=false
	area.set_gate_open("not_a_gate",true)
	expect(all_closed and area.terminals.size()==3,"三口默认封闭，拒绝未登记外口")
	var seam:=Seams.new()
	expect(seam.run(area),"三口实际剖面与 1 毫米接缝反例")
	details.seams=seam.result()
	details.addresses={"projected":addrs.size(),"walk_grid_touched":area.walk.cells.size(),"anchors":kinds}
	details.entrance={"triangles":area.walk.triangles.size(),"static_wall_parts":area.walk.wall_count,
		"display_pages":area.fabric.active.size(),"loaded_mesh_variants":area.fabric.forms.size()}

func _interfaces() -> void:
	var p0:Vector3=guest.rider.position
	bot.key(KEY_W,true)
	bot.idle(4)
	bot.tap(KEY_M)
	var on:bool=guest.hud.atlas.visible and guest.axes().is_zero_approx()
	await process_frame
	var before_zoom:float=guest.hud.atlas.scale_m
	bot.tap(KEY_SPACE)
	await process_frame
	var atlas:bool=guest.hud.atlas.scale_m<before_zoom
	bot.tap(KEY_R)
	guest.hud.atlas.pan(Vector2(1.2,2.3))
	bot.tap(KEY_M)
	bot.key(KEY_W,false)
	expect(on and atlas and not guest.hud.atlas.visible and guest.axes().is_zero_approx(),"开图松键、远近切换和平移关闭")
	bot.pad(JOY_BUTTON_START,true)
	bot.pad(JOY_BUTTON_START,false)
	bot.pad(JOY_BUTTON_DPAD_DOWN,true)
	bot.pad(JOY_BUTTON_DPAD_DOWN,false)
	await process_frame
	var joy:bool=guest.hud.focus==1 and guest.hud.menu=="pause"
	bot.pad(JOY_BUTTON_B,true)
	bot.pad(JOY_BUTTON_B,false)
	expect(joy and guest.hud.menu=="","模拟手柄焦点下移与返回")
	var touch:=InputEventScreenTouch.new()
	touch.index=6
	touch.pressed=true
	touch.position=guest.get_viewport().get_screen_transform()*Vector2(201,461)
	bot.send(touch)
	var drag:=InputEventScreenDrag.new()
	drag.index=6
	drag.position=guest.get_viewport().get_screen_transform()*Vector2(201,398)
	bot.send(drag)
	var touched:bool=guest.stick_id==6 and guest.axes().length()>.8
	guest.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var cleared:bool=guest.axes().is_zero_approx() and guest.stick_id==-1 and guest.fingers.size()==0
	guest.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	guest.hud.touch=false
	expect(cleared and touched,"触摸摇杆事件与失焦清理")
	for j in 5:
		bot.tap(KEY_T)
		guest.air._process(.05)
		await process_frame
	expect(guest.air.mood==0 and area.wet==0.0 and area.night==0.0,"五种时光天气参数与雨丝网格循环")
	bot.tap(KEY_N)
	var quiet:bool=guest.mix.ambient.volume_db<=-79 and guest.mix.music.volume_db<=-79 and guest.mix.actions[0].volume_db<=-79
	bot.tap(KEY_N)
	expect(quiet and not guest.mix.muted and guest.mix.streams.size()==17,"17 段音源加载、环境动作音乐分路与静音")
	guest.rider.teleport_pose(p0,0,-.137)
	guest.clear_controls()

func _save_and_fail() -> void:
	var original:Dictionary=area.snapshot()
	var bad:=original.duplicate(true)
	bad.erase("wood")
	expect(not area.restore(bad) and area.last_error.contains("wood") and area.snapshot()==original,"缺字段 restore 保持旧状态并定位 wood")
	var tamper:=true
	for variant in [{"meals":3},{"stage":4.376},{"returned":false},{"owner":"foreign"},{"doors":["foreign"]},{"seen":["bad"]},{"schema":41}]:
		var rec:=original.duplicate(true)
		rec.merge(variant,true)
		if area.restore(rec) or area.snapshot()!=original:tamper=false
	expect(tamper,"拒绝重复结算、未知状态、异区归属及坏门号")
	var previous:int=save.source_slot
	expect(save.save(area,guest.rider) and save.source_slot!=previous,"两槽轮换且写后回读")
	var slot:int=save.source_slot
	var path:String=save.path(slot)
	var backup:=FileAccess.get_file_as_string(path)
	var envelope:Dictionary=JSON.parse_string(backup)
	var payload:Dictionary=JSON.parse_string(envelope.body)
	payload.area.erase("wood")
	envelope.body=JSON.stringify(payload)
	# 摘要同步更新，以确认是字段校验检测出故障。
	envelope.sha256=envelope.body.sha256_text()
	var out:=FileAccess.open(path,FileAccess.WRITE)
	out.store_string(JSON.stringify(envelope))
	out.close()
	area.restore(guest.empty)
	var fallback:bool=save.resume(area,guest.rider) and area.snapshot()==original and save.source_slot==previous
	counter=save.message
	print("  删去 wood 并重新封装 → ",counter)
	expect(fallback and counter.contains("wood"),"磁盘坏档反例定位与上一槽恢复")
	out=FileAccess.open(path,FileAccess.WRITE)
	out.store_string(backup)
	out.close()
	expect(save.resume(area,guest.rider) and save.source_slot==slot and save.rejected.is_empty(),"恢复原文件后选择最新有效槽")
	details.save={"schema_failure":counter,"repaired":save.rejected.is_empty(),"slot":slot,"restored_stage":area.stage}

func _visual_assets() -> void:
	var all:={}
	var valid:=true
	for key in authored:
		if area.fabric.levels.has(key): continue
		var n:=0
		for lod in 3:
			var mesh:ArrayMesh=area.fabric.get_form(key,lod)
			if mesh==null or mesh.get_surface_count()!=1 or mesh.surface_get_material(0)!=area.fabric.surface:
				valid=false
				continue
			var cnt:=mesh.surface_get_array_index_len(0)
			if n!=0 and cnt>=n:valid=false
			n=cnt
		all[key]=true
	var near_works:=0
	for part in ["plinth","post","cluster","lintel","pan","pivot","screen"]:
		for i in 8:
			if all.has(part+str(i)):near_works+=1
	details.assets={"keys":all.keys(),"unique_masters":all.size(),"near_wood_stone_tile":near_works,
			"atlas":area.fabric.surface.get_shader_parameter("body_tex").get_width()}
	expect(near_works==56 and valid and all.size()==98 and area.fabric.last_error.is_empty(),"56 件建筑细作与 98 件母件三档真实网格、材质实例")

func _save_proof(name37:String,txt:String) -> void:
	var out:=FileAccess.open(ROOT+name37,FileAccess.WRITE)
	if out==null:
		faults.append("测试输出不可写")
		return
	out.store_string(txt)
	out.close()

func _verify() -> void:
	started=Time.get_ticks_usec()
	before=OS.get_static_memory_usage()
	testpath="run_"+str(OS.get_process_id())+"_"+str(started)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	print("37 百榫悬廊 | GT-D1.1-N | ",Engine.get_version_info().string," | ",DisplayServer.get_name())
	await _enter()
	_contract()
	await _interfaces()
	expect(not save.resume(area,guest.rider) and area.stage==0 and save.rejected.is_empty(),"隔离缺档从前坊新开")
	var course:bool=bot.course()
	expect(course,"同一输入链从挑木、合榫、登楼、赴席到归匣存退")
	if course:
		details.main_distance=guest.rider.travel
		var first:Dictionary=area.snapshot()
		var saved_pose:Vector3=guest.rider.position
		await _leave()
		await _enter()
		var reloaded:bool=save.resume(area,guest.rider)
		expect(reloaded and area.snapshot()==first and guest.rider.position.distance_to(saved_pose)<.002 and area._meal.visible and area._case_at_rest.visible,"释放整个演示场景后重建，恢复位置、门扇、家灯和空匣")
		_save_and_fail()
		var reverse:bool=bot.reverse_course()
		expect(reverse and bot.where().length()<.24,"空匣归位后倒行外廊及两折梯回出生点")
		details.reverse_distance=guest.rider.travel
	var rooms:=Rooms.new()
	expect(rooms.run(bot),"独立逐门倒退、转镜、旧物复读和三楼反走")
	details.rooms=rooms.result()
	guest._menu("")
	var studios:=Studios.new()
	expect(studios.run(bot),"无主线条件下六坊连续往返、活动件与寄饭驿存退")
	details.studios=studios.report
	area.restore(guest.empty)
	guest.rider.teleport_pose(area.START,0,-.137)
	var paths:=Paths.new()
	paths.setup(bot)
	var passed:=paths.run()
	details.paths=paths.result()
	expect(passed and paths.unique>=6000.0 and paths.seen_return,"三口实走、倒退、开关、重入及城外环线首次去重不少于六千米")
	_save_proof("37_path_trace.csv","\n".join(paths.trace)+"\n")
	for k in area.fabric.all_keys:authored[k]=true
	_visual_assets()
	await _leave()
	expect(misses==0 and probes>2000,"物理地坪射线与操作落脚一致")
	var result:={"contract":"GT-D1.1-N","owner":"37_carvedbeam","engine":Engine.get_version_info().string,
		"display":DisplayServer.get_name(),"mode":ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"input_events":events,"fixed_steps":ticks,"floor_ray_samples":probes,"floor_mismatch":misses,"checks":checks,
		"details":details,"failures":faults,"start_bytes":before,"post_release_bytes":OS.get_static_memory_usage(),
		"elapsed_seconds":float(Time.get_ticks_usec()-started)/1000000.0}
	_save_proof("37_checkpoints.json",JSON.stringify(track,"\t")+"\n")
	_save_proof("37_report.json",JSON.stringify(result,"\t")+"\n")
	print("37 结果 ",checks.size()-faults.size(),"/",checks.size(),"，输入 ",events,"，固定步 ",ticks,"，射线 ",probes,"，超差 ",misses)
	print("37 去重 ",paths.unique," 米，抽样峰值 ",paths.max_mem," 字节，逻辑计时 ",details.paths.logic_only)
	print("37 未含真绘、实机 GPU 帧、外接人物或跨区集成。")
	if not faults.is_empty():print("37 失败 ",faults)
	quit(0 if faults.is_empty() else 1)
