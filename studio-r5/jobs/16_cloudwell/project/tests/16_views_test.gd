extends "res://tests/16_camera_test.gd"

# 当前组只执行无窗口机位预检。真绘入口由总控在已排期的隔离显示环境启用。
var recording := false
var destination := ""
var shots := []
var saved_frames := 0
var frame_sample := {}
var pairs := {}

func observe(id: String, same: String="") -> void:
	await tick_real(3)
	sample_arm(id,false)
	var transform: Transform3D=g.camera.global_transform
	if same:
		if pairs.has(same):
			var prior: Transform3D=pairs[same]
			check(transform.origin.distance_to(prior.origin)<.006 and transform.basis.z.angle_to(prior.basis.z)<.0015,"机位变化 "+id)
		else:
			pairs[same]=transform
	var entry:={
		"id":id, "pair":same, "pivot":var_to_str(g.pivot.position),
		"camera":var_to_str(transform.origin), "direction":var_to_str(-transform.basis.z),
		"fov":g.camera.fov, "night":g.darkness, "low":g.district.low,
		"elapsed_ms":w.elapsed_ms, "wet":Array(w.wet), "grain":w.grain, "meal":w.meal,
		"clipped":w.clipped, "hud":g.hud.visible,"mode":g.mode
	}
	if recording:
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image==null or image.is_empty() or image.get_width()<640 or image.get_height()<360:
			check(false,"没有可用画面 "+id)
			return
		var path:=destination.path_join("16_"+id+".png")
		check(image.save_png(path)==OK,"保存画面 "+id)
		if FileAccess.file_exists(path):
			saved_frames+=1
			entry.file=path.get_file()
			entry.sha256=FileAccess.get_sha256(path)
			entry.width=image.get_width()
			entry.height=image.get_height()
	shots.append(entry)
	print("真绘 " if recording else "预检 ",id," · 机位 ",transform.origin-Plan.SPAWN,"，夜 ",g.darkness,"，轻装 ",g.district.low,"，水 ",w.tier(),"，餐 ",w.meal)

func compare(id: String) -> void:
	await observe(id+"_day",id)
	press(KEY_N)
	await tick_real(85)
	await observe(id+"_night",id)
	press(KEY_L)
	await observe(id+"_night_low",id)
	press(KEY_N)
	await tick_real(85)
	await observe(id+"_day_low",id)
	press(KEY_L)
	check(g.darkness==0 and not g.district.low,"回到白昼细观")

func timings() -> void:
	if not recording:
		return
	# 真绘时单独收集完整帧间隔。排除截屏写盘和机位预热。
	for i in 30:
		await RenderingServer.frame_post_draw
	var previous:=Time.get_ticks_usec()
	var intervals: Array[float]=[]
	for i in 240:
		await RenderingServer.frame_post_draw
		var current:=Time.get_ticks_usec()
		intervals.append((current-previous)*.001)
		previous=current
	var sorted:=intervals.duplicate()
	sorted.sort()
	frame_sample={"station":"16_stove_turn","frame_ms":intervals,"p50":sorted[119],"p95":sorted[227],"p99":sorted[237],"max":sorted[239],"engine_peak_bytes":OS.get_static_memory_peak_usage()}

func journey() -> void:
	await enter()
	g.logbook.folder="res://.cloudwell16/test_views/"
	await observe("01_entry_hud")
	press(KEY_H)
	await compare("02_entry")
	if not await approach("16_cloudwell/story/00"):
		return
	await look_at_point(Vector3(2.27,.92,-10.96))
	for j in 11:
		button(MOUSE_BUTTON_WHEEL_UP,true)
	await tick_real(45)
	await observe("03_gap","joint")
	operate("join")
	await tick_real(24)
	await observe("04_repair","joint")
	for j in 10:
		button(MOUSE_BUTTON_WHEEL_DOWN,true)
	await look_at_point(Vector3(12,-3,-27))
	for j in 550:
		if w.elapsed_ms>=8140:
			break
		await tick_real(1)
	check(w.tier()==2,"二级对照水序")
	await observe("05_water_two","water")
	for j in 1100:
		if w.elapsed_ms>=W.LIMIT:
			break
		await tick_real(1)
	check(w.tier()==4 and w.wet.count(1000)==12,"水到末级")
	await observe("06_water_four","water")
	await look_at_point(Vector3(0,-9.5,-59))
	await observe("07_look_down")
	if not await approach("16_cloudwell/field/00"):
		return
	await look_at_point(Vector3(8.5,-1.5,-26))
	await observe("08_before_harvest","harvest")
	operate("harvest")
	await observe("09_stubble","harvest")
	if not await approach("16_cloudwell/story/05"):
		return
	await turn(-1.51,-.24)
	await observe("10_stove_turn")
	await timings()
	await look_at_point(Vector3(-7.8,-9.92,-60.61))
	operate("cook")
	await tick_real(80)
	await observe("11_rice_steam")
	await tick_real(180)
	operate("take")
	await observe("12_carry")
	if not await reach(Vector3(0,-11,-59)):
		return
	await look_at_point(Vector3(16,123,-42))
	await compare("13_look_up")
	if not await approach("16_cloudwell/story/01"):
		return
	await look_at_point(Vector3(-7.8,.95,-10.45))
	await observe("14_arrival","table")
	operate("share")
	await observe("15_table","table")
	press(KEY_H)
	if not await approach("16_cloudwell/return"):
		return
	operate("finish")
	await observe("16_end")

func test() -> void:
	var request:=OS.get_cmdline_user_args().has("--master-capture")
	recording=request and DisplayServer.get_name()!="headless"
	if request!=recording or (not request and DisplayServer.get_name()!="headless"):
		printerr("无窗口仅准核位。真绘需总控在独立显示环境明确启用。")
		quit(2)
		return
	if recording and ("--fixed-fps" in OS.get_cmdline_args() or RenderingServer.get_current_rendering_method()!="gl_compatibility"):
		printerr("真绘需 Compatibility，禁用固定帧率时钟。")
		quit(2)
		return
	var root16:=ProjectSettings.globalize_path("res://").path_join("../proof").simplify_path()
	destination=root16.path_join(("render/16_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]) if recording else "structure")
	if DirAccess.make_dir_recursive_absolute(destination)!=OK:
		quit(2)
		return
	before_visitor=fingerprint()
	await journey()
	if is_instance_valid(g):
		await leave()
	check(shots.size()==22,"预定的二十二处记录")
	check(saved_frames==(22 if recording else 0),"真绘数量")
	check(before_visitor==fingerprint(),"访客卷不变")
	var manifest:={"rendered":recording,"images":saved_frames,"records":shots,"station_timing":frame_sample,"issues":errors,"mode":DisplayServer.get_name(),"character_attached":false}
	var record:=FileAccess.open(destination.path_join("16_views.json"),FileAccess.WRITE)
	check(record!=null,"机位清单")
	if record:
		record.store_string(JSON.stringify(manifest,"  ")+"\n")
		record.close()
	print("机位记录 ",shots.size(),"，真绘 ",saved_frames,"，自动帧 ",frames,"，检查 ",checks,"，失败 ",errors,"，人物未接。")
	quit(1 if errors else 0)
