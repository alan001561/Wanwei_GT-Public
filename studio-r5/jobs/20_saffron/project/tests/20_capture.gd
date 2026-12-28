extends SceneTree
## 总控排期后使用独立试玩副本。无窗口只能核对本脚本可解析，不创建图像或帧时间记录。
const FRAMES = preload("20_framing.gd")
const SCENE = preload("res://demo/20_saffron_demo.tscn")
const ACTOR := "res://demo/20_authorized_actor.tscn"
var stage: SubViewport
var demo
var rig
var target := ""
var samples := 90
var results := []
var with_actor := false
var timings := PackedStringArray(["shot,frame,wall_ms,render_cpu_ms,render_gpu_ms,static_bytes,draw_calls,primitives"])

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--scheduled-r5-20" not in args:
		print("20_saffron 采证入口只读检查，未运行真绘")
		quit()
		return
	if DisplayServer.get_name()=="headless" or RenderingServer.get_video_adapter_name().is_empty():
		push_error("20_saffron 无图形设备，不能采证。")
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--samples="):
			samples = clampi(int(arg.get_slice("=",1)),30,1800)
	with_actor = "--with-actor" in args
	if with_actor and not ResourceLoader.exists(ACTOR):
		push_error("20_saffron 缺宿主提供的许可角色，停止角色对照。")
		quit(2)
		return
	call_deferred("_run")

func _stop(reason: String) -> void:
	push_error("20_saffron "+reason)
	quit(1)

func _nonuniform(image: Image) -> bool:
	if image==null or image.is_empty() or image.get_size()!=stage.size:
		return false
	var dark := INF
	var light := -INF
	for i in range(8,image.get_width(),31):
		for j in range(8,image.get_height(),23):
			var x := image.get_pixel(i,j).get_luminance()
			dark = minf(dark,x)
			light = maxf(light,x)
	return light-dark>.05

func _shot(plan: Dictionary,low: bool,dark: float) -> bool:
	rig.compose(plan,low,dark)
	var name: String = plan.id+"_"+("low" if low else "fine")+"_"+("night" if dark>0 else "day")
	if is_instance_valid(demo.feet.actor):
		var dir: Vector3 = plan.target-plan.feet
		if Vector2(dir.x,dir.z).length_squared()>.01:
			demo.feet.actor.rotation.y = atan2(-dir.x,-dir.z)
	var rid := stage.get_viewport_rid()
	for i in 20:
		await process_frame
		RenderingServer.force_draw(false)
	var wall := []
	var start := Time.get_ticks_usec()
	for i in samples:
		await process_frame
		RenderingServer.force_draw(false)
		var now := Time.get_ticks_usec()
		var elapsed := (now-start)/1000.0
		wall.append(elapsed)
		var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		timings.append("%s,%d,%.5f,%.5f,%.5f,%d,%d,%d" % [name,i,elapsed,cpu,gpu,OS.get_static_memory_usage(),calls,tris])
		start = now
	var image := stage.get_texture().get_image()
	if not _nonuniform(image) or image.save_png(target.path_join(name+".png"))!=OK:
		_stop(name+" 的视口为空、近单色或图像保存失败。保留已采部分，不签结论。")
		return false
	wall.sort()
	results.append({"shot":name,"feet":str(plan.feet),"eye":str(demo.cam.transform.origin),
		"basis":str(demo.cam.transform.basis),"p50_ms":wall[ceili(samples*.5)-1],"p95_ms":wall[ceili(samples*.95)-1],
		"p99_ms":wall[ceili(samples*.99)-1],"static_peak":OS.get_static_memory_peak_usage()})
	print("20_saffron 采证 ",name,"，墙钟 P95 %.3f 毫秒" % results[-1].p95_ms)
	return true

func _run() -> void:
	target = ProjectSettings.globalize_path("res://").path_join("../lab/20_camera_%s_%s" % [int(Time.get_unix_time_from_system()),OS.get_process_id()]).simplify_path()
	if DirAccess.dir_exists_absolute(target) or DirAccess.make_dir_recursive_absolute(target)!=OK:
		_stop("本批采证目录已存在或不可用。")
		return
	stage = SubViewport.new()
	stage.size = Vector2i(1366,768)
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	demo = SCENE.instantiate()
	demo.test_key = "20_capture_%s_%s" % [OS.get_process_id(),Time.get_ticks_usec()]
	demo.no_hud = true
	stage.add_child(demo)
	await physics_frame
	await physics_frame
	if not demo.ready_for_play or demo.store.generation!=0:
		_stop("场景未就绪或没有使用新隔离档。")
		return
	demo.set_physics_process(false)
	demo.set_process_input(false)
	demo.area.sound.set_mute(true)
	if with_actor:
		var body = ResourceLoader.load(ACTOR)
		if not body is PackedScene or not body.can_instantiate():
			_stop("宿主许可角色无法实例化。")
			return
		var guest = body.instantiate()
		if not guest is Node3D:
			_stop("宿主模型不符合独立接触对照入口。")
			return
		demo.feet.attach_actor(guest)
		if demo.feet.actor!=guest:
			_stop("外部角色未挂接成功。")
			return
	rig = FRAMES.new()
	rig.setup(demo)
	RenderingServer.viewport_set_measure_render_time(stage.get_viewport_rid(),true)
	for plan in rig.plans:
		for low in [false,true]:
			for night in [0.0,1.0]:
				if not await _shot(plan,low,night):
					return
	var notes := {"engine":Engine.get_version_info().string,"samples_per_shot":samples,"dimensions":[1366,768],
		"contact_model_supplied":with_actor,"views":results,"pending":["逐图检查可读性与遮挡","脚步、脸部和衣物接触人工复核","真机外放与触控"]}
	var raw := FileAccess.open(target.path_join("20_timings.csv"),FileAccess.WRITE)
	if raw==null:
		_stop("帧记录无法写入。")
		return
	raw.store_string("\n".join(timings)+"\n")
	raw.close()
	var report := FileAccess.open(target.path_join("20_camera.json"),FileAccess.WRITE)
	if report==null:
		_stop("同机位报告无法写入。")
		return
	report.store_string(JSON.stringify(notes,"\t"))
	report.close()
	print("20_saffron 输出 ",results.size()," 组同机位采样，图像与人物接触仍需人工复核。")
	quit(0)
