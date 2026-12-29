extends SceneTree

## 默认不取图。--plan43 只检查机位，真实渲染须由总控在图形排期中显式执行。
const Guest := preload("res://demo43/43_guest.gd")
const Store := preload("res://demo43/43_store.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const O := Road.ORIGIN
const H := Road.RISE
const EYE := 1.53
const U := Vector3.UP
const FOOT := Vector3(1.51,0,5.22)
const TARGET := Vector3(-.68,1.35,-12.43)
var frames := []
var guest: Guest
var done := []
var states := {}
var temp := ""
var taking := false
var measuring := false
var checks := 0
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,what: String) -> bool:
	checks += 1
	if not ok:
		printerr("43 取景检查失败  ",what)
		bad += 1
	return ok

func _pose(label: String,feet: Vector3,look: Vector3,night:=0.0,rain:=0.0,low:=false,reverse:=false,
		state:="flow",map:=-1,cull:=true,hud:=false) -> void:
	frames.append({"name":label,"feet":O+feet,"look":O+look,"dusk":night,"rain":rain,"low":low,
		"backlight":reverse,"state":state,"map":map,"culling":cull,"hud":hud})

func _route() -> void:
	_pose("栈口_晴_顺光",FOOT,TARGET)
	_pose("栈口_晴_逆光",FOOT,TARGET,0,0,false,true)
	_pose("栈口_雨_顺光",FOOT,TARGET,0,1)
	_pose("栈口_雨_逆光",FOOT,TARGET,0,1,false,true)
	_pose("栈口_傍晚",FOOT,TARGET,.68)
	_pose("栈口_夜雨",FOOT,TARGET,1,1)
	_pose("栈口_轻量",FOOT,TARGET,0,0,true)
	_pose("栈口_无遮挡剔除",FOOT,TARGET,0,0,false,false,"flow",-1,false)
	_pose("栈口_行走提示",Vector3.ZERO,Vector3(-1.2,1.55,-11),0,0,false,false,"empty",-1,true,true)
	_pose("远_三索回望",Vector3(0,H,-106),Vector3(7,5.61,-38),.43)
	_pose("远_冠轮",Vector3(-21,0,-86),Vector3(24,9.7,-67))
	_pose("中_闸起",Vector3(.53,0,-3.72),Vector3(-5.46,2.31,-12.49))
	_pose("中_闸落",Vector3(.53,0,-3.72),Vector3(-5.46,2.31,-12.49),0,0,false,false,"empty")
	_pose("近_齿与轴瓦",Vector3(-.47,0,-9.18),Vector3(-4.57,2.87,-11.34))
	_pose("近_链板与箱底",Vector3(-1.15,0,-18.86),Vector3(-3.14,.73,-19.53),0,0,false,false,"grain")
	_pose("近_臼底",Vector3(15.02,0,-5),Vector3(16.58,.436,-5),0,0,false,false,"grain")
	_pose("近_摇筛",Vector3(14.08,0,-18.14),Vector3(15.13,1.084,-20.08),0,0,false,false,"flour")
	_pose("近_灶口",Vector3(13.92,0,-29.17),Vector3(16.62,1.26,-29),.29,0,false,false,"steam")
	_pose("近_磨房墙脚",Vector3(7.5,0,-14.87),Vector3(11.19,1.31,-16.4),.24,1)
	_pose("窄角_槛内回身",Vector3(13.12,0,-17.83),Vector3(10.5,1.61,-16.8))
	_pose("窄角_水亭索脚",Vector3(6.26,0,-45.12),Vector3(5.25,3.21,-49.8),.1)
	_pose("桥上_篮底",Vector3(0,5.76,-86),Vector3(5.12,10,-91.61),.39)
	_pose("桥下_铜铃",Vector3(-3.1,0,-86),Vector3(2.42,2.62,-85.4),.19)
	_pose("饭铺_分糕",Vector3(0,H,-119.31),Vector3(0,H+.92,-121.58),.83,0,false,false,"table")
	_pose("留灯_归前",Vector3(.4,0,7),Vector3(1.43,1.27,9.71),.93)
	_pose("留灯_归后",Vector3(.4,0,7),Vector3(1.43,1.27,9.71),.93,0,false,false,"home")
	for id in ["rest1","rest4","rest7"]:
		var stop: Array = guest.mill.ground.gallery.alcoves[id]
		var p: Vector3 = stop[2]-O
		_pose("外廊_"+stop[5],p,p+stop[4]*4.3+U*1.43,.26)
	for id in Road.PORTS:
		var port: Array = Road.PORTS[id]
		var end: Vector3 = port[0]-O
		_pose("收缆_"+id,end-port[1]*15.72,end+U*1.79,.57)
	for j in 4:
		_pose("地图_"+str(j+1),Vector3.ZERO,TARGET,0,0,false,false,"home",j)

func _stages() -> void:
	# 仅为同机位复现各工序，不冒充按键实走的证据。通过正常账本动手和时间推进。
	var k := guest.mill.kitchen
	states.empty = guest.mill.snapshot()
	for task in [["sluice",11.16,"flow"],["catch",1.38,"grain"],["grind",2.07,"flour"],
			["steam",3.33,"steam"],["send2",15.0,"basket"],["inn",2.3,"table"],["return",1.12,"home"]]:
		_check(k.act(task[0],k.state.request+1).ok,"制备 "+task[0])
		k.tick(task[1])
		states[task[2]] = guest.mill.snapshot()
		k.tick(5.0)
	_check(states.grain.work=="catch" and states.steam.work=="steam" and states.home.taken==1,"工序实景")

func _compose(spec: Dictionary) -> void:
	var m := guest.mill
	var p: Vector3 = spec.feet
	_check(not m.blocked(p) and absf(m.floor_height(p)-p.y)<.015,spec.name+" 站位 "+m.road.inside_obstacle(p))
	var ray := PhysicsRayQueryParameters3D.create(p+U*.76,p-U*.44,1)
	var hit := guest.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and hit.position.distance_to(p)<.016,spec.name+" 实碰撞 "+str(hit.get("position","未命中")))
	guest.walker.position = p
	m.set_focus(p)
	m.set_night(spec.dusk)
	m.set_rain(spec.rain)
	m.set_low_detail(spec.low)
	m.seconds = 34.28
	_check(m.restore(states[spec.state]),spec.name+" 账本")
	guest._update_light()
	var lamp := guest.get_node("KilnLight") as DirectionalLight3D
	lamp.rotation_degrees = Vector3(-41,214 if spec.backlight else 34,0)
	root.use_occlusion_culling = spec.culling
	guest.camera.position = p+U*EYE
	guest.camera.look_at(spec.look,U)
	guest.yaw = guest.camera.rotation.y
	guest.dial.visible = spec.hud
	guest._update_hud()
	if spec.map>=0:
		guest.atlas.zoom = spec.map
		guest.atlas.open_map(p,guest.yaw,m.kitchen.state.stories,"",false)
	else:
		guest.atlas.close_map()
	_check(absf(guest.camera.position.y-p.y-EYE)<.0001 and guest.camera.transform.is_finite(),spec.name+" 视高")
	_check(m.low==spec.low and absf(m.weather.dry-spec.rain)<.001 and absf(m.darkness-spec.dusk)<.001,spec.name+" 光雨")
	_check(m.weather.rain.visible==(spec.rain>0 and not m.road.in_roof(p)),spec.name+" 遮雨")
	_check(guest.atlas.visible==(spec.map>=0) and (spec.map<0 or guest.atlas.zoom==spec.map),spec.name+" 界面")
	_check(guest.camera.current and not guest.allow_save and guest.get_node("Walker/ActorMount").get_child_count()==0,spec.name+" 隔离相机")
	print("43 机位  ",spec.name,"  脚点 ",p,"  眼高 ",EYE,"  低档 ",spec.low,"  遮挡 ",spec.culling)

func _capture(s: Dictionary) -> void:
	if not taking or bad:
		return
	# 首批帧供材质和可见性切换稳定。截图和磁盘写入均在计时段外。
	for i in 25:
		await RenderingServer.frame_post_draw
	var timing := []
	var last := Time.get_ticks_usec()
	var vp := root.get_viewport_rid()
	var memory := 0
	var frames_us := []
	for j in 90:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var cpu = null
		var gpu = null
		if measuring:
			var c: float = RenderingServer.call("viewport_get_measured_render_time_cpu",vp)
			var g: float = RenderingServer.call("viewport_get_measured_render_time_gpu",vp)
			cpu = c if c>0 else null
			gpu = g if g>0 else null
		memory = maxi(memory,OS.get_static_memory_usage())
		frames_us.append(now-last)
		timing.append([now-last,cpu,gpu,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))])
		last = now
	frames_us.sort()
	var img := root.get_texture().get_image()
	if not _check(img!=null and not img.is_empty(),s.name+" 画面回读"):
		return
	var path := temp.path_join("43_"+s.name+".png")
	if not _check(img.save_png(path)==OK,s.name+" 图片落盘"):
		return
	done.append({"image":path.get_file(),"sha256":FileAccess.get_sha256(path),"bytes":FileAccess.get_file_as_bytes(path).size(),
		"dimensions":[img.get_width(),img.get_height()],"preset":s,"eye":EYE,"p50_us":frames_us[44],"p95_us":frames_us[85],
		"p99_us":frames_us[89],"sampled_static_peak":memory,"samples":timing})

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var no_screen := DisplayServer.get_name()=="headless"
	taking = args.has("--capture43") and not no_screen
	if not args.has("--no-save43") or not (taking or (no_screen and args.has("--plan43") and not args.has("--capture43"))):
		printerr("43 取景需要明确指定模式并关闭玩家档。")
		quit(2)
		return
	if taking:
		temp = Store.work_root().path_join("43_capture_"+str(int(Time.get_unix_time_from_system()))+"_"+str(OS.get_process_id()))
		if DirAccess.dir_exists_absolute(temp) or DirAccess.make_dir_recursive_absolute(temp)!=OK:
			quit(2)
			return
		measuring = RenderingServer.has_method("viewport_set_measure_render_time") and RenderingServer.has_method("viewport_get_measured_render_time_gpu") and RenderingServer.has_method("viewport_get_measured_render_time_cpu")
		if measuring:
			RenderingServer.call("viewport_set_measure_render_time",root.get_viewport_rid(),true)
	guest = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(guest)
	guest.set_physics_process(false)
	guest.set_process_input(false)
	guest.mill.set_physics_process(false)
	guest.mill.sound.silence(true)
	await physics_frame
	await physics_frame
	_stages()
	_route()
	for frame in frames:
		_compose(frame)
		await process_frame
		if taking and not bad:
			await _capture(frame)
	if taking:
		_check(done.size()==frames.size(),"缺图")
		var report := FileAccess.open(temp.path_join("43_取景记录.json"),FileAccess.WRITE)
		if _check(report!=null,"记录创建"):
			report.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"mode":ProjectSettings.get_setting("rendering/renderer/rendering_method"),
				"actor":"未挂接","sample_columns":["frame_us","viewport_cpu_ms","viewport_gpu_ms","draw_calls","primitives","video_memory_bytes"],
				"note":"读不到的时长记为空。固定机位与动画相位，不计作长测。","shots":done,"errors":bad},"  "))
			report.flush()
			_check(report.get_error()==OK,"记录写入")
			report.close()
		print("43 真实取景  输出 ",temp.get_file(),"  图数 ",done.size(),"  失败 ",bad)
	else:
		print("43 无窗口机位检查  预设 ",frames.size(),"  出图 ",done.size(),"  断言 ",checks,"  失败 ",bad)
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
