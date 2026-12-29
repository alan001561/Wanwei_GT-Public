extends Node

## 总控取得图形时段后随 --samples36 显式运行。无窗口逻辑测试只调 validate_book，不输出画面。
const BOOK:="res://tests/36_sights.json"
const SOAK:=preload("res://tests/36_soak.gd")
const TARGET:="res://.slatequay36/captures/"
const COURSE:=[Vector3(0,-3.2,-24.42),Vector3(30,-3.2,-24),Vector3(60,3.2,-24),Vector3(103,3.2,-24),
	Vector3(103,3.2,-32.4),Vector3(103,3.2,-24),Vector3(96,3.2,-24),Vector3(96,0,24),Vector3(80,0,24),
	Vector3(96,0,24),Vector3(96,3.2,-24),Vector3(60,3.2,-24),Vector3(30,-3.2,-24),Vector3(0,-3.2,-24),Vector3(0,0,0)]
var report:=[]
var errors:=PackedStringArray()
var path:=""

static func validate_book(region) -> PackedStringArray:
	var issues:=PackedStringArray()
	var shots: Array=JSON.parse_string(FileAccess.get_file_as_string(BOOK))
	var ids:={}
	for j in range(shots.size()):
		var shot: Dictionary=shots[j]
		if ids.has(shot.id):issues.append(shot.id+" 重名")
		ids[shot.id]=true
		var eye: Vector3=region.ground.v(shot.eye)
		var toward: Vector3=region.ground.v(shot.at)
		var feet: Vector3=region.ground.v(shot.feet)
		var floor_y: float=region.ground.sample(feet)
		if j<6 and (absf(eye.y-floor_y-1.5)>.015 or eye!=Vector3(0,1.5,0) or toward!=region.ground.v(shots[0].at)):
			issues.append(shot.id+" 机位")
		if not eye.is_finite() or eye.distance_to(toward)<=.1 or floor_y==-INF:
			issues.append(shot.id+" 位姿或地坪")
		if floor_y!=-INF and region.ground.blocked(Vector3(feet.x,floor_y,feet.z)):
			issues.append(shot.id+" 落脚被挡")
		if shot.has("trail") and not shot.trail in region.TRAILS:
			issues.append(shot.id+" 路线未登记")
		if shot.get("carry",false) and shot.get("needs_actor",false):
			var other: Dictionary=shots[j-5]
			for key in ["eye","at","feet","stage","rain","wet","night","azimuth","yaw"]:
				if other.get(key)!=shot.get(key):issues.append(shot.id+" 人物对照不一致 "+key)
	return issues

static func steps_on_slate(guest,age:float) -> void:
	# 重放完整跨水、下阶与落脚过程。固定退湿时长，仅暂停鞋印时钟供同位置取样。
	var body=guest.avatar
	var view=guest.area.view.effects
	view.dry(12.)
	view._impression=0
	view.set_process(false)
	body.place(guest.area.BASE+Vector3(0,0,-3.2))
	body.since_foot=0.
	body.left=-1
	body.damp=0.
	body.stride_phase=0.
	body.facing=0.
	body.surface=""
	for j in range(139):
		body.advance(Vector3.FORWARD,false,1./60.)
		view.dry(1./60.)
	body.velocity=Vector3.ZERO
	view.dry(age)

static func apply_shot(guest,shot:Dictionary) -> bool:
	var mod=guest.area
	var actor: bool=shot.get("needs_actor",false)
	if actor and guest.avatar.rig==null:return false
	if is_instance_valid(guest.avatar.rig):guest.avatar.rig.visible=actor
	var fx=mod.view.effects
	fx.dry(12.)
	fx.set_process(true)
	var pose: Vector3=mod.BASE+mod.ground.v(shot.feet)
	guest.avatar.place(pose)
	var snap: Dictionary=mod.snapshot()
	snap.stage=int(shot.get("stage",0))
	snap.steam=0.
	snap.rain=shot.rain
	snap.damp=shot.wet
	snap.night=shot.night
	snap.guide=false
	snap.trail=shot.get("trail","")
	if shot.get("note",false):snap.notes=["36_slatequay_h_steam","36_slatequay_tide"]
	else:snap.notes=[]
	mod.restore(snap)
	mod.set_process(false)
	mod.set_low_detail(shot.get("low",false))
	mod.view._weather()
	guest.sync_sun()
	guest.keylight.rotation_degrees=Vector3(-43,shot.azimuth,0)
	guest.camera.global_position=mod.BASE+mod.ground.v(shot.eye)
	var target: Vector3=mod.BASE+mod.ground.v(shot.at)
	guest.camera.look_at(target,Vector3.UP)
	var f: Vector3=target-guest.camera.global_position
	guest.yaw=shot.get("yaw",atan2(-f.x,-f.z))
	guest.avatar.facing=guest.yaw
	guest.avatar.socket.rotation.y=guest.yaw
	guest.avatar.stride_phase=0.
	if actor:
		guest.avatar.advance(Vector3.ZERO,false,1./60.)
	if shot.get("carry",false):
		guest.current_distance=3.18
		guest.position_carry(not actor)
		mod.view.follow_hand(guest.avatar.carry if actor else guest._near_food,not actor)
	else:mod.view.follow_hand(null)
	if shot.has("foot_age"):steps_on_slate(guest,shot.foot_age)
	guest.hud.visible=shot.get("hud",false)
	guest.hud.remaining=0.0
	guest.change_mode("map" if shot.get("map",false) else "play")
	guest._update_status(1.)
	if shot.get("dist",false):guest.hud.zoom_map(.026)
	if shot.get("note",false):guest.hud.browse_note()
	if shot.has("trail"):guest.hud.frame_trail()
	if shot.has("zoom"):
		guest.hud.mag=shot.zoom
		guest.hud.paper_center=Vector2(shot.center[0],shot.center[1])
	return mod.restored_error.is_empty()

func write_report() -> void:
	var f:=FileAccess.open(path+"36_samples.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"contract":"GT-D1.1-N","engine":Engine.get_version_info().string,
			"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
			"adapter":RenderingServer.get_video_adapter_name(),"viewport":str(get_viewport().get_visible_rect().size),
			"samples":report,"errors":errors},"  "))
		f.close()

func run(guest) -> void:
	if DisplayServer.get_name()=="headless":
		print("仅在总控图形时段运行采样。无窗口模式不生成画面。")
		await guest.audio.drain()
		get_tree().quit(2)
		return
	var mod=guest.area
	errors=validate_book(mod)
	if not errors.is_empty():
		print(errors)
		get_tree().quit(1)
		return
	var spec: Array=JSON.parse_string(FileAccess.get_file_as_string(BOOK))
	path=TARGET+Time.get_datetime_string_from_system(true).replace(":","-")+"_"+str(Time.get_ticks_usec())+"/"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))!=OK:
		print("无法建立本组采样目录")
		get_tree().quit(1)
		return
	guest.camera_test=true
	guest.avatar.velocity=Vector3.ZERO
	if mod.view!=null:mod.view.follow_hand(null)
	for shot in spec:
		if shot.get("needs_actor",false) and guest.avatar.rig==null:
			report.append({"id":shot.id,"pending":"未接入获准角色，跳过人物接触对照"})
			continue
		if not apply_shot(guest,shot):
			errors.append(shot.id+" 载入失败 "+mod.restored_error)
			continue
		for j in range(18):await get_tree().process_frame
		# 原生视口直出，保留原始帧和实际曝光参数。这里不会生成示意图。
		await RenderingServer.frame_post_draw
		var image:=get_viewport().get_texture().get_image()
		if image==null or image.is_empty() or image.get_width()<450:
			errors.append(shot.id+" 没有有效视口")
			continue
		var lo:=1.
		var hi:=0.
		var peak:=0
		for j in range(24):
			for i in range(40):
				var pixel:=image.get_pixel((2*i+1)*image.get_width()/80,(2*j+1)*image.get_height()/48)
				var l:=pixel.get_luminance()
				lo=minf(lo,l)
				hi=maxf(hi,l)
				if l>.974:peak+=1
		if hi-lo<.022:
			errors.append(shot.id+" 采样动态范围异常，退回人工检查")
			continue
		var target:=path+"36_"+str(shot.id)+".png"
		if image.save_png(target)!=OK:
			errors.append(shot.id+" 写入失败")
			continue
		report.append({"id":shot.id,"shot":shot,"file":target.get_file(),"width":image.get_width(),
			"height":image.get_height(),"sha256":FileAccess.get_sha256(target),"exposure":guest.env.tonemap_exposure,
			"luma_min":lo,"luma_max":hi,"high_sample_count":peak,"samples":960,
			"feet":str(guest.avatar.global_position),"live_marks":mod.view.effects.spots.size()})
		write_report()
		print("真实视口 ",shot.id)
	mod.view.effects.set_process(true)
	mod.view.effects.dry(12.)
	if is_instance_valid(guest.avatar.rig):guest.avatar.rig.visible=true
	if "--profile36" in OS.get_cmdline_user_args():
		await profile_walk(guest)
	for mode in ["--soak36","--soak-low36"]:
		if mode in OS.get_cmdline_user_args():
			var tracker:=SOAK.new()
			var data: Dictionary=await tracker.measure(guest,path,mode=="--soak-low36")
			if not data.issue.is_empty():errors.append(data.issue)
			report.append(data)
			write_report()
	write_report()
	await guest.audio.drain()
	get_tree().quit(0 if errors.is_empty() else 1)

static func follow(guest,idx:int,elapsed:float) -> int:
	var q: Vector3=guest.avatar.global_position
	var fwd: Vector3=guest.area.BASE+COURSE[idx]-q
	fwd.y=0.
	if fwd.length()<.73:
		idx+=1
		if idx>=COURSE.size():return idx
		fwd=guest.area.BASE+COURSE[idx]-q
		fwd.y=0.
	var dt:=minf(.05,elapsed)
	guest.avatar.advance(fwd.normalized(),true,dt)
	guest.yaw=lerp_angle(guest.yaw,atan2(-fwd.x,-fwd.z),1-exp(-5*dt))
	guest._camera(dt)
	guest._update_status(dt)
	return idx

func profile_walk(guest) -> void:
	# 每档保留原始相邻实帧间隔，正常渲染循环，不把无窗口逻辑吞吐量换算为帧率。
	for low in [false,true]:
		SOAK.prepare(guest,low,true)
		var frame_times:=[]
		var data:=PackedStringArray(["帧序,帧间隔毫秒,绘制调用,图元,静态内存字节,岛内X,岛内Y,岛内Z,目标序,逐级高差米,脚印与涟漪数"])
		for i in range(45):await RenderingServer.frame_post_draw
		var stamp:=Time.get_ticks_usec()
		var idx:=0
		var previous:Vector3=guest.avatar.global_position
		var up:=0
		var down:=0
		var stuck:=0.
		for i in range(14000):
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			var ms: float=(now-stamp)*.001
			stamp=now
			var q: Vector3=guest.avatar.global_position
			var rise:=q.y-previous.y
			if rise>.12:up+=1
			if rise<-.12:down+=1
			stuck=stuck+ms if q.distance_squared_to(previous)<.00000001 else 0.
			previous=q
			frame_times.append(ms)
			data.append("%d,%.4f,%d,%d,%d,%.4f,%.4f,%.4f,%d,%.6f,%d"%[i,ms,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				OS.get_static_memory_usage(),q.x,q.y,q.z,idx,rise,guest.area.view.effects.spots.size()])
			idx=follow(guest,idx,ms*.001)
			if idx>=COURSE.size() or stuck>3000.:break
		var target:=path+("36_low.csv" if low else "36_high.csv")
		var file:=FileAccess.open(target,FileAccess.WRITE)
		if not file:
			errors.append("短程日志不可写")
			continue
		file.store_string("\n".join(data)+"\n")
		file.close()
		frame_times.sort()
		var n:=frame_times.size()
		if n<10 or idx<COURSE.size() or up!=80 or down!=80:
			errors.append("性能路线未完成，保留原始帧 "+str(n))
			continue
		report.append({"low":low,"frames":n,"median_ms":frame_times[n/2],"p95_ms":frame_times[floori(.95*n)],"p99_ms":frame_times[floori(.99*n)],
			"file":target.get_file(),"sha256":FileAccess.get_sha256(target),"up":up,"down":down,"actor_connected":is_instance_valid(guest.avatar.rig)})
