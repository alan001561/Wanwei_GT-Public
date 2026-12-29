extends SceneTree
## 无窗口默认只核对机位。仅在另有真绘排期、启用实际图形设备且显式带 --capture37 时落图。
const Demo:=preload("res://demo/37_guest.tscn")
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const ROOT:="res://tests/.37_output/"
const TIMES:=["晴昼","逆光","檐雨","灯暮","夜宴"]
var play
var actual:=false
var cases:Array=[]
var errors:Array=[]
var output:=""
var pictures:=0
var speed:Array=[]
var presets:Array=[]
var extended:=false

func _initialize() -> void:
	call_deferred("survey")

func _save(name37:String,data:Variant) -> void:
	var stream:=FileAccess.open(output+name37,FileAccess.WRITE)
	if stream==null:
		errors.append("无法写入"+name37)
		return
	stream.store_string(JSON.stringify(data,"\t")+"\n")
	stream.close()

func _capture(name37:String) -> Dictionary:
	for j in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.get_width()<640:
		errors.append(name37+" 图形设备无有效画面")
		return {}
	var white:=0
	var black:=0
	var n:=0
	var y_min:=1.0
	var y_max:=0.0
	for x in range(0,im.get_width(),8):
		for y in range(0,im.get_height(),8):
			var pixel:=im.get_pixel(x,y)
			var c:=pixel.srgb_to_linear().get_luminance()
			y_min=minf(c,y_min)
			y_max=maxf(c,y_max)
			if pixel.r>.99 and pixel.g>.99 and pixel.b>.99:white+=1
			if c<.002:black+=1
			n+=1
	if y_max-y_min<.015:errors.append(name37+" 极差过小，需人工核查图形设备")
	var dst:=output+name37+".png"
	if im.save_png(dst)!=OK:
		errors.append(name37+" 存图失败")
		return {}
	pictures+=1
	return {"file":name37+".png","sha256":FileAccess.get_sha256(dst),"size":[im.get_width(),im.get_height()],
		"white_fraction":float(white)/n,"dark_fraction":float(black)/n,"min_luminance":y_min,"max_luminance":y_max}

func _place(view:Array) -> Dictionary:
	var pos:=Walk.vec(view[1])
	var look:=Walk.vec(view[2])
	var soles:=pos-Vector3.UP*1.5
	var height:float=play.land.floor_height(soles+play.land.START)-play.land.START.y
	if not is_finite(height) or absf(height-soles.y)>.022:
		errors.append(view[0]+" 机位不在指定行走面")
	if play.land.blocked(soles+play.land.START):
		errors.append(view[0]+" 机位被占")
	play.rider.teleport_pose(soles+play.land.START,0,0)
	play.land.fabric.flush()
	play.rider.eye.global_position=pos+play.land.START
	play.rider.eye.look_at(look+play.land.START,Vector3.UP)
	var ray:=PhysicsRayQueryParameters3D.create(play.rider.eye.global_position,look+play.land.START,2|4)
	ray.hit_back_faces=true
	var hit:Dictionary=play.rider.get_world_3d().direct_space_state.intersect_ray(ray)
	if view[0]=="花影落墙" and not hit.is_empty() and (hit.position-play.land.START).distance_to(look)>.09:
		errors.append("花影机位由旧物架或墙体提前遮挡")
	play.air.last=Vector3.INF
	play.air.refresh_lights(soles)
	return {"name":view[0],"eye_local":view[1],"aim_local":view[2],"clearance":pos.y-height,
		"first_hit_distance":-1.0 if hit.is_empty() else pos.distance_to(hit.position-play.land.START),
		"fov":play.rider.eye.fov,"blocked_underfoot":play.land.blocked(soles+play.land.START)}

func _xyz(p:Vector3) -> Array:
	return [p.x,p.y,p.z]

func _prepare() -> void:
	presets=play.land.district.views.duplicate(true)
	presets.append(["花影落墙",[-4.818,1.5,-20.052],[-7.88,.872,-20.436]])
	presets.append(["归架",[-1.14,1.5,6.19],[-2.628,.84,7.814]])
	if not extended:return
	for row in play.land.district.workshops:
		var at:=Walk.vec(row[2])
		var facing:=at+Vector3(0,1.5,2.273)
		var target:=at+Vector3(0,1.35,0)
		presets.append([play.land.crafts.LABELS[row[0]],_xyz(facing),_xyz(target)])
	for bay in play.land.district.landings:
		var pt:=Walk.vec(bay[4])
		var edge:=Walk.vec(bay[3])
		var fw:=(pt-edge).normalized()
		presets.append([bay[1],_xyz(pt-fw*1.36+Vector3.UP*1.5),_xyz(pt+fw*2.71+Vector3.UP*1.371)])

func _benchmark_frames() -> void:
	# 使用实机呈现后的墙钟间隔，区分显卡时间与 CPU 测试。帧率受显示同步及窗口尺寸影响。
	for level in [false,true]:
		play.land.set_low_detail(level)
		_place(play.land.district.views[4])
		for j in 45: await process_frame
		var intervals:=PackedFloat64Array()
		var submitted:=PackedFloat64Array()
		var now:=Time.get_ticks_usec()
		for j in 480:
			play.rider.yaw=.71*sin(j*.033)+j*TAU/320
			play.rider.pitch=-.16+.22*sin(j*.087)
			play.rider.update_view(1.0/60.0)
			await RenderingServer.frame_post_draw
			var done:=Time.get_ticks_usec()
			intervals.append(float(done-now)/1000.0)
			now=done
			submitted.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		intervals.sort()
		submitted.sort()
		speed.append({"low_detail":level,"n":intervals.size(),"present_wall_ms_p50":intervals[240],
			"present_wall_ms_p95":intervals[456],"present_wall_ms_p99":intervals[475],
			"draw_calls_p95":submitted[456],"cpu_static_memory":OS.get_static_memory_usage(),
			"gpu_alloc_estimate":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)})

func survey() -> void:
	actual=OS.get_cmdline_user_args().has("--capture37")
	extended=not actual or OS.get_cmdline_user_args().has("--full37")
	if actual and (DisplayServer.get_name()=="headless" or RenderingServer.get_rendering_device()==null and DisplayServer.get_name()=="dummy"):
		push_error("无窗口哑设备只可核机位，不生成图片。")
		quit(2)
		return
	output=ROOT+("37_camera_"+str(Time.get_unix_time_from_system()).replace(".","_")+"/" if actual else "")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	play=Demo.instantiate()
	play.testing=true
	root.add_child(play)
	play.set_physics_process(false)
	play.land.set_physics_process(false)
	play.air.frozen=true
	play.hide_hud=true
	await physics_frame
	await physics_frame
	var state:Dictionary=play.land.snapshot()
	state.doors=play.land.doors.keys()
	_prepare()
	var i:=0
	for view in presets:
		var stage:=0
		if i>=3:stage=1
		if i>=6:stage=3
		if i==11:stage=1
		if i>=12:stage=4
		if i>=13:state.works=play.land.crafts.pieces.keys()
		state.stage=stage
		state.meals=int(stage>=3)
		state.returned=stage==4
		if not play.land.restore(state):errors.append("机位场景状态无效")
		var item:=_place(view)
		item.frames=[]
		item.staged_state=stage
		for j in TIMES.size():
			play.air.set_time(j)
			play.air._process(.016)
			if actual:
				var frame:Dictionary=await _capture("37_%02d_%s_%s"%[i,view[0],TIMES[j]])
				item.frames.append(frame)
		cases.append(item)
		i+=1
	if actual:
		play.land.restore(play.empty)
		_place(play.land.district.views[0])
		play.air.set_time(0)
		play.hide_hud=false
		play.hud.queue_redraw()
		await _capture("37_入口小札")
		play._map(true)
		await _capture("37_行图街巷")
		play.hud.atlas.home(true)
		await _capture("37_行图全区")
		play._map(false)
		if OS.get_cmdline_user_args().has("--timing37"):await _benchmark_frames()
		if pictures!=cases.size()*TIMES.size()+3:errors.append("真绘数量不完整")
	var manifest:={"mode":"实机采样" if actual else "无窗口机位核查","renderer":RenderingServer.get_current_rendering_method(),"extended":extended,
		"display":DisplayServer.get_name(),"positions":cases,"pictures":pictures,"times":TIMES,"timing":speed,
		"requires_actor_contact":true,"errors":errors}
	_save("37_cameras.json",manifest)
	print("37 机位 ",cases.size(),"，天气档 ",TIMES.size(),"，实际图片 ",pictures,"，问题 ",errors)
	play.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
