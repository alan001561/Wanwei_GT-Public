extends Node

# 固定机位用于同场景、同构图的对照。这里只摆放摄影机与展示阶段，
# 不计入任何步行、存退或机构操作成绩。真实截图和耗时只在排期的渲染器中生成。
const O:=Vector3(-4096,-228,-4096)
const POSES:=[
	["arrival","桥头初见",Vector3(0,0,0),Vector3(0,8.8,-32),3.76,"empty"],
	["pick","贴藤看果粉",Vector3(-1.23,-.44,-11.94),Vector3(-2.52,1.18,-12),1.46,"empty"],
	["turn","压板上回身",Vector3(.24,-.85,-20.18),Vector3(-6.2,.93,-3.89),3.35,"fruit"],
	["arch","双峡根拱",Vector3(0,0,-33.7),Vector3(-17.7,4.2,-74.),4.25,"fruit"],
	["sill","压坊门边回望",Vector3(-17.74,0,-73.38),Vector3(0,7.8,-31.1),3.36,"fruit"],
	["press","木榨出汁",Vector3(-16.25,0,-79.42),Vector3(-16.25,.92,-81.08),1.78,"pressing"],
	["clay","底窖落泥",Vector3(-22.85,0,-87.9),Vector3(-21.83,1.47,-89.66),1.85,"sealing"],
	["loft","上廊最窄转角",Vector3(-27,5.2,-95.2),Vector3(-16.25,6.23,-95.),4.9,"juice"],
	["warm","暖阁坛口",Vector3(-16.52,5.2,-92.61),Vector3(-15.83,6.79,-90.58),1.84,"rest"],
	["below","桥下水巷",Vector3(0,-13.5,-42.),Vector3(.2,-9.7,-30.),3.64,"vinegar"],
	["feast","长案杯中饮",Vector3(-6.18,0,-2.11),Vector3(-7.36,1.,-3.75),1.85,"served"],
	["home","归途石回望",Vector3(0,0,7.),Vector3(0,3.41,-9.27),4.85,"served"]
]
const MODES:=[["day",false,0.],["night",false,1.],["lean_day",true,0.],["lean_night",true,1.]]
const SAMPLES:=180
var guest
var area
var camera:Camera3D
var check_only:=false
var timing:=false
var folder:=""
var checks:=0
var failures:Array=[]
var rows:Array=[]
var duplicate_files:Dictionary={}

func expect(ok:bool,label:String) -> bool:
	checks+=1
	if not ok:
		failures.append(label)
		if failures.size()<=12:printerr("机位未通过 ",label)
	return ok

func vec(p:Vector3) -> Array:
	return [p.x,p.y,p.z]

func _exhibit(stage:String) -> void:
	var brew=area.brew
	brew.apply(brew.initial())
	if stage!="empty":brew.command("pick",0,1)
	if stage not in ["empty","fruit"]:
		brew.command("press",0,2)
		for k in (14 if stage=="pressing" else 29):brew.advance(.1)
	if stage in ["sealing","rest","vinegar","served"]:
		brew.command("vat",0 if stage=="sealing" else 1,3)
		for k in (17 if stage=="sealing" else 46):brew.advance(.1)
	if stage in ["vinegar","served"]:
		for k in 320:brew.advance(.1)
		brew.command("vat",1,4)
	if stage=="served":
		brew.command("serve",0,5)
		for k in 15:brew.advance(.1)
	area.craft.sync_visuals()
	area._set_visual_state()
	expect((brew.s.stage==stage if stage!="served" else brew.s.served==1 and area.craft.cups[0].visible),"展示阶段 "+stage)
	if stage=="pressing":expect(area.craft.presses[0].stream.visible,"压盘出汁实物")
	if stage=="sealing":expect(area.craft.jars[0].lid.visible,"封坛实物")

func _position(pose:Array) -> Vector3:
	var p:Vector3=O+pose[2]
	var h:float=area.floor_height(p)
	if not expect(is_finite(h),"机位可落脚 "+pose[1]):return O
	p.y=h
	area.set_focus(p)
	for i in 72:area.span.animate(1./60.,p-O)
	p.y=area.floor_height(p)
	expect(not area.blocked(p),"机位可达 "+pose[1])
	guest.traveller.position=p
	area.set_focus(p)
	_exhibit(pose[5])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var target:Vector3=O+pose[3]
	if pose[0]=="pick":
		var bunch:MeshInstance3D=area.span.fruit[0]
		target=bunch.global_transform*bunch.mesh.get_aabb().get_center()
	if pose[0]=="feast":
		var cup:MeshInstance3D=area.craft.cups[0]
		target=cup.global_transform*cup.mesh.get_aabb().get_center()
	var toward:Vector3=target-(p+Vector3.UP*guest.CAMERA_EYE)
	guest.yaw=atan2(-toward.x,-toward.z)
	guest.pitch=clampf(atan2(toward.y,Vector2(toward.x,toward.z).length()),-.86,.49)
	guest.reach=pose[4]
	guest.traveller.rotation.y=guest.yaw
	if is_instance_valid(guest.actor) and guest.actor.has_method("set_locomotion"):
		guest.actor.call("set_locomotion",Vector3.ZERO,area.brew.s.stage)
	guest._update_actions()
	guest._refresh_ui(0.)
	guest._camera(0.,true)
	return target

func _setting(mode:Array) -> bool:
	guest.set_evening(mode[2])
	area.set_low_detail(mode[1])
	guest.get_node("Key").shadow_enabled=not area.low
	for i in 190:
		area._collect_details()
		if area.waiting.is_empty() and area.details.size()==(4 if area.low else 5):return true
		await get_tree().process_frame
	return false

func _check_pose(name17:String,target:Vector3,first:Transform3D) -> Dictionary:
	var canvas:=get_viewport().get_visible_rect()
	var screen:=camera.unproject_position(target)
	var uv:Vector2=(screen-canvas.position)/canvas.size
	var eye:Vector3=guest.view_center
	var pos:Vector3=camera.global_position
	var space:=guest.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var ray:=PhysicsRayQueryParameters3D.create(eye,pos,1)
	ray.hit_back_faces=true
	var wall:=space.intersect_ray(ray)
	var ball:=SphereShape3D.new()
	ball.radius=camera.near*1.75
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=ball
	query.collision_mask=1
	query.transform=Transform3D(Basis.IDENTITY,pos)
	var blockers:=space.intersect_shape(query,1)
	expect(wall.is_empty() and blockers.is_empty(),name17+" 镜臂与近裁剪面碰到实墙")
	expect(camera.is_current() and camera.global_transform.is_finite() and first.is_equal_approx(camera.global_transform),name17+" 同机位不变")
	expect(not camera.is_position_behind(target) and Rect2(.06,.06,.88,.88).has_point(uv),name17+" 目标在画幅内 "+str(uv))
	expect(guest.spring>=guest.NEAR_LIMIT and guest.spring<6.1 and pos.distance_to(eye)>=.159,name17+" 镜臂长度")
	expect(area.low==bool(area.material17.get_shader_parameter("lean")) and is_equal_approx(area.night,area.material17.get_shader_parameter("dusk")),name17+" 昼夜画质参数")
	return {"id":name17,"traveller":vec(guest.traveller.position-O),"camera":vec(pos-O),"target":vec(target-O),
		"yaw_rad":guest.yaw,"pitch_rad":guest.pitch,"arm_m":guest.spring,"fov_deg":camera.fov,
		"uv":[uv.x,uv.y],"wall_hits":int(not wall.is_empty())+blockers.size(),"low":area.low,"night":area.night}

func _capture(row:Dictionary) -> void:
	for n in 4:await RenderingServer.frame_post_draw
	var frame:Image=get_viewport().get_texture().get_image()
	if not expect(frame!=null and not frame.is_empty() and frame.get_width()>=640,"有效帧 "+row.id):return
	var dark:=1.
	var bright:=0.
	for y in range(0,frame.get_height(),16):
		for x in range(0,frame.get_width(),16):
			var l:=frame.get_pixel(x,y).get_luminance()
			dark=minf(dark,l)
			bright=maxf(bright,l)
	if not expect(bright-dark>.045,"画面不是空帧 "+row.id):return
	var filename:String="17_"+row.id+".png"
	if not expect(frame.save_png(folder+filename)==OK,"写入实帧 "+row.id):return
	var digest:=FileAccess.get_sha256(folder+filename)
	expect(digest.length()==64 and not duplicate_files.has(digest),"帧哈希重复 "+row.id)
	duplicate_files[digest]=filename
	row["file"]=filename
	row["sha256"]=digest
	row["width"]=frame.get_width()
	row["height"]=frame.get_height()
	row["sampled_luminance"]=[dark,bright]

func _bench(row:Dictionary) -> void:
	for n in 30:await RenderingServer.frame_post_draw
	var durations:Array=[]
	var t:=Time.get_ticks_usec()
	for i in SAMPLES:
		area.step_simulation(1./60.)
		guest.traveller.position.y=area.floor_height(guest.traveller.position)
		guest._camera(1./60.,false)
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		durations.append((now-t)/1000.)
		t=now
	row["frame_interval_ms"]=durations.duplicate()
	durations.sort()
	row["p50_ms"]=durations[SAMPLES/2]
	row["p95_ms"]=durations[ceili(SAMPLES*.95)-1]
	row["max_ms"]=durations.back()
	row["static_memory_bytes"]=OS.get_static_memory_usage()

func start(main) -> void:
	guest=main
	area=main.district
	camera=main.lens
	var args:=OS.get_cmdline_user_args()
	check_only=args.has("--17-check-views")
	timing=args.has("--performance")
	if int(check_only)+int(timing)+int(args.has("--capture"))!=1:
		printerr("需且仅需选择一种机位检查")
		get_tree().quit(1)
		return
	if not check_only and (DisplayServer.get_name().to_lower()=="headless" or RenderingServer.get_current_rendering_method().to_lower()=="dummy"):
		print("17_RENDER_BLOCKED 无窗口空驱动不能出实帧或记录渲染耗时")
		get_tree().quit(2)
		return
	guest.hud.hide_hud=true
	guest.hud.queue_redraw()
	var mode17:="projection_only" if check_only else ("frame_intervals" if timing else "capture")
	var filename:="res://isolated_17/17_views.json"
	if not check_only:
		folder="res://isolated_17/17_"+mode17+"_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"/"
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
			printerr("独立机位目录无法建立")
			get_tree().quit(1)
			return
		filename=folder+"17_views.json"
	for pose in POSES:
		var target:=await _position(pose)
		var first:=camera.global_transform
		for mode in MODES:
			var name17:String=pose[0]+"_"+mode[0]
			if not expect(await _setting(mode),name17+" 近景加载"):continue
			if timing:
				target=await _position(pose)
				first=camera.global_transform
			guest._camera(0.,true)
			var row:=_check_pose(name17,target,first)
			if not check_only:
				if timing:await _bench(row)
				else:await _capture(row)
			rows.append(row)
		print("机位 ",pose[1],"　昼夜与高低档 ",rows.size())
	expect(rows.size()==POSES.size()*MODES.size(),"全部机位和画质")
	var report:={"mode":mode17,"renderer":DisplayServer.get_name(),"actor_present":is_instance_valid(guest.actor),
		"frames_written":duplicate_files.size(),"checks":rows,"assertions":checks,"failures":failures}
	if not check_only:
		report["adapter"]=RenderingServer.get_video_adapter_name()
		report["method"]=RenderingServer.get_current_rendering_method()
	var file:=FileAccess.open(filename,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report,"\t",true,true)+"\n")
		file.close()
	else:expect(false,"机位报告写入失败")
	print(mode17,"　",checks," 项断言　失败 ",failures.size(),"　真实帧文件 ",duplicate_files.size())
	if failures.is_empty():print("17_VIEWS_OK ",filename)
	get_tree().quit(0 if failures.is_empty() else 1)
