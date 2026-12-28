extends SceneTree

## 总控排期专用。独立无窗口自测只解析本脚本并验证拒跑条件。
## 只能在工作副本运行。按物理渲染完成信号取样，拒绝把 Dummy 驱动算成实机。
const Demo = preload("res://demo/23_visit.tscn")
const Shots = preload("res://tests/23_shots.gd")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const LICENSED := "res://tests/23_licensed_guest/23_guest.tscn"
const WARM := 48
const COUNT := 360
var visit
var output := ""
var images := []
var timings := []
var occupants := []
var crowd: Node3D
var with_cast := false
var errors := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or "--test-isolation" not in args or "--h23-capture-approved" not in args:
		printerr("23 未拍摄　需总控实机排期、图形驱动及隔离参数。")
		quit(2)
		return
	var job := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	if FileAccess.file_exists(job.path_join("ready.json")) or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		printerr("23 拒绝在固定交件或非 Compatibility 环境中采样。")
		quit(2)
		return
	with_cast = "--h23-licensed-cast" in args
	call_deferred("_begin")

func _load_cast() -> bool:
	# 必须由总控在获得授权后显式放入外部人物。本区不生成角色、替身或空几何。
	if not ResourceLoader.exists(LICENSED,"PackedScene"):
		return false
	var scene := load(LICENSED) as PackedScene
	if scene == null:
		return false
	for i in range(32):
		var actor := scene.instantiate() as Node3D
		if actor == null:
			return false
		var rigged := false
		for model in actor.find_children("*","MeshInstance3D",true,false):
			var rig := model.get_node_or_null(model.skeleton) as Skeleton3D
			if model.mesh != null and rig != null and rig.get_bone_count() > 0 and model.mesh.get_surface_count() > 0:
				rigged = true
		if not rigged or not actor.has_method("sync_hearth_guest") or not actor.find_children("*","Camera3D",true,false).is_empty():
			actor.free()
			return false
		if i == 15:
			if not visit.install_visitor(actor):
				actor.free()
				return false
		else:
			var seat: Dictionary = visit.region.atlas.seats[i]
			crowd.add_child(actor)
			actor.position = Walk.vec(seat.position)
			var to_plate := Walk.vec(seat.serving) - actor.position
			actor.rotation.y = atan2(-to_plate.x,-to_plate.z)
			actor.call("sync_hearth_guest","seated",0.0,"feast")
		occupants.append(actor)
	return occupants.size() == 32

func _settle(n: int) -> void:
	for i in range(n):
		await RenderingServer.frame_post_draw

func _snap(key: String) -> void:
	await _settle(4)
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_width() < 320 or image.get_height() < 180:
		errors += 1
		return
	var file := "23_" + key + ".png"
	if image.save_png(output+"/"+file) != OK:
		errors += 1
		return
	var camera: Camera3D = visit.cam
	var eye := camera.position
	var forward := -camera.basis.z
	images.append({"file":file, "size":[image.get_width(),image.get_height()], "sha256":FileAccess.get_sha256(output+"/"+file),
		"eye":[eye.x,eye.y,eye.z],"forward":[forward.x,forward.y,forward.z],"fov":camera.fov,
		"low":visit.region.low,"night":visit.region.night,"occlusion":root.use_occlusion_culling})

func _benchmark(tag: String, heads: int) -> void:
	await _settle(WARM)
	var times := PackedFloat64Array()
	var calls := PackedFloat64Array()
	var triangles := PackedFloat64Array()
	var before := Time.get_ticks_usec()
	for i in range(COUNT):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-before)/1000.0)
		before = now
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var order := times.duplicate()
	order.sort()
	if order[-1] <= 0 or Array(calls).max() <= 0 or Array(triangles).max() <= 0:
		errors += 1
		return
	var row := {"shot":tag,"people":heads,"low":visit.region.low,"night":visit.region.night,"occlusion":root.use_occlusion_culling,
		"warmup":WARM,"frames":COUNT,"worst_ms":order[-1],"minimum_frame_fps":1000/order[-1],
		"p95_ms":order[ceili(.95*COUNT)-1],"p99_ms":order[ceili(.99*COUNT)-1],"frame_ms":Array(times),
		"draw_calls":Array(calls),"primitives":Array(triangles),"static_peak_bytes":OS.get_static_memory_peak_usage()}
	timings.append(row)
	print("23 实机采样　",tag,"　人数 ",heads,"　遮挡 ",root.use_occlusion_culling,"　最慢帧 %.3f 毫秒" % row.worst_ms)

func _begin() -> void:
	visit = Demo.instantiate()
	root.add_child(visit)
	visit.forced_stop = true
	visit.set_physics_process(false)
	visit.hud.visible = false
	visit.region.audio.mute(true)
	crowd = Node3D.new()
	visit.add_child(crowd)
	if not visit.region.initialized or not visit.test_mode or (with_cast and not _load_cast()):
		printerr("23 采样前置不全，未取得可用的外部骨骼角色或独立演示。")
		quit(3)
		return
	var key := "%d_%d" % [int(Time.get_unix_time_from_system()), OS.get_process_id()]
	output = "res://.h23_capture/" + key
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(output)) or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output)) != OK:
		quit(4)
		return
	await physics_frame
	await physics_frame
	var initial_occlusion := root.use_occlusion_culling
	for shot in Shots.frames(visit.region.atlas):
		var code: String = shot[0]
		if not Shots.stage(visit,code):
			printerr("23 未准备好实物　",code)
			errors += 1
			continue
		crowd.visible = false
		if with_cast:
			visit.visitor.visible = code in ["contact","hall"]
		for low in [true,false]:
			var level := "_low" if low else "_high"
			for night in [0.0,1.0]:
				Shots.apply(visit,shot,low,night)
				root.use_occlusion_culling = true
				var name := code+level+("_night" if night else "_day")
				if not with_cast and code in ["hall","contact"]:
					name += "_empty"
				await _snap(name)
			if code in ["hall","badcorner","lip"]:
				if code == "hall" and with_cast:
					crowd.visible = true
				var people := 32 if code == "hall" and with_cast else 0
				for enabled in [false,true]:
					root.use_occlusion_culling = enabled
					var name := code+level+("_occ" if enabled else "_open")+"_"+str(people)
					await _snap(name)
					await _benchmark(name,people)
				crowd.visible = false
	root.use_occlusion_culling = initial_occlusion
	if images.size() != 64 or timings.size() != 12 or not visit.region.gallery.bad_groups.is_empty():
		errors += 1
	var data := {"engine":Engine.get_version_info().string,"driver":RenderingServer.get_current_rendering_driver_name(),
		"frames":images,"profiles":timings,"cast":occupants.size(),"errors":errors,"pending":["人工检查画面、灯光与实际设备听感"]}
	if not with_cast:
		data.pending.append("外部角色接触、拥挤最低帧")
	var summary := FileAccess.open(output+"/23_capture.json",FileAccess.WRITE)
	if summary == null:
		quit(4)
		return
	summary.store_string(JSON.stringify(data,"\t"))
	summary.close()
	print("23 拍摄结束　文件夹 ",output,"　画面 ",images.size(),"　帧时组 ",timings.size(),"　异常 ",errors)
	visit.queue_free()
	await process_frame
	quit(0 if errors == 0 else 1)
