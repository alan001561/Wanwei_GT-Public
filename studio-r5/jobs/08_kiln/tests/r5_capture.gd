extends SceneTree

# 组内只运行无绘制校验。总控在有图形上下文的隔离环境显式传入 -- --r5-draw。
const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Views := preload("r5_views.gd")
const DIM := Vector2i(1280,720)
const STATES := {"day":[false,0.0],"night":[false,1.0],"low_night":[true,1.0]}
var area := SubViewport.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var air := Environment.new()
var kiln = Scene.instantiate()
var dest: String
var draw := false
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	draw=args.has("--r5-draw")
	if draw and DisplayServer.get_name().to_lower().contains("headless"):
		print("拒绝使用无绘制后端输出图片")
		kiln.free()
		area.free()
		camera.free()
		sun.free()
		quit(2)
		return
	area.size=DIM
	area.world_3d=World3D.new()
	area.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(area)
	var sky := WorldEnvironment.new()
	sky.environment=air
	air.background_mode=Environment.BG_COLOR
	air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color=Color("#b7dadc")
	air.fog_enabled=true
	air.fog_density=0.0019
	area.add_child(sky)
	sun.rotation_degrees=Vector3(-42,-32,0)
	sun.shadow_enabled=true
	area.add_child(sun)
	area.add_child(kiln)
	kiln.set_process(false)
	camera.fov=Views.FOV
	area.add_child(camera)
	camera.current=true
	await physics_frame
	var revision := "after" if kiln._local.has_node("FaultHeat") else "before"
	var job := ProjectSettings.globalize_path(get_script().resource_path).simplify_path().get_base_dir().get_base_dir()
	var project := ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	var expected := job.path_join("project" if revision=="after" else "r5_evidence/replay/project")
	if job.get_file()!="08_kiln" or project!=expected:
		print("FAIL 不是本组运行副本或隔离基线")
		quit(2)
		return
	if draw:
		# 路径仅从本组脚本位置派生，不接受任意输出路径，不覆盖上次收图。
		dest=job.path_join("r5_evidence/captures").path_join(revision+"_"+str(Time.get_ticks_usec())+"_"+str(int(Time.get_unix_time_from_system())))
		if DirAccess.dir_exists_absolute(dest) or DirAccess.make_dir_recursive_absolute(dest)!=OK:
			print("FAIL 无效证据目录")
			quit(2)
			return
	var count := 0
	for key in Views.VIEWS:
		for state in STATES:
			set_view(key,state)
			kiln._clock=0.85
			kiln._process(0.0)
			var aim: Vector3 = Views.VIEWS[key][1]+Ring.ORIGIN
			var center := camera.unproject_position(aim)
			if not center.is_finite() or center.distance_to(Vector2(DIM)*0.5)>0.75 or camera.is_position_behind(aim):
				print("FAIL 注视点偏移 ",key," ",center)
				errors+=1
			if state=="day":
				print(key," 岛内机位=",camera.position," 看向=",aim," 焦平面中心=",center)
			if draw:
				var frame := await acquire()
				if frame==null or frame.save_png(dest.path_join(key+"_"+state+".png"))!=OK:
					print("FAIL 保存 ",key," ",state)
					errors+=1
			count+=1
	if draw and args.has("--r5-series") and errors==0:
		for name in ["flow","kiln"]: await series(name)
	if draw:
		print("R5_DRAW_COMPLETE revision=",revision," files=",count," errors=",errors," 目录=",dest)
	else:
		print("R5_CAMERAS_CHECKED revision=",revision," states=",count," images=0 errors=",errors)
	quit(0 if errors==0 else 1)

func set_view(key: String,state: String) -> void:
	var pair: Array = Views.VIEWS[key]
	camera.position=Ring.ORIGIN+pair[0]
	camera.look_at(Ring.ORIGIN+pair[1],Vector3.UP)
	var night: bool = STATES[state][1]>0
	air.background_color=Color("#122438") if night else Color("#90c8c8")
	air.fog_light_color=air.background_color
	air.ambient_light_energy=0.28 if night else 0.81
	sun.light_color=Color("#668dad") if night else Color("#ffddba")
	sun.light_energy=0.34 if night else 1.14
	kiln.set_focus(camera.position)
	kiln.set_low_detail(STATES[state][0])
	kiln.set_night(STATES[state][1])

func acquire() -> Image:
	area.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := area.get_texture().get_image()
	if image==null or image.is_empty() or image.get_size()!=DIM: return null
	return image

func series(key: String) -> void:
	# 固定镜头，取中央矩形的输出色值。保留逐帧结果，不把统计阈值写成美术判定。
	set_view(key,"night")
	kiln._clock=0.0
	var journal := FileAccess.open(dest.path_join(key+"_30hz.csv"),FileAccess.WRITE)
	if not journal:
		errors+=1
		return
	journal.store_line("frame,time_s,mean_display_luma,max_red,rg_ge_250,white_ge_250,pixels")
	for i in 420:
		kiln.set_night(1.0)
		kiln._process(1.0/30.0)
		var frame := await acquire()
		if frame==null:
			errors+=1
			break
		var luma := 0.0
		var rg := 0
		var white := 0
		var peak := 0.0
		var n := 0
		for y in range(252,468,2):
			for x in range(448,832,2):
				var c := frame.get_pixel(x,y)
				luma+=c.get_luminance()
				peak=maxf(peak,c.r)
				if c.r8>=250 and c.g8>=250:
					rg+=1
					if c.b8>=250: white+=1
				n+=1
		journal.store_line("%d,%.6f,%.8f,%.6f,%d,%d,%d"%[i,kiln._clock,luma/n,peak,rg,white,n])
	journal.close()
