extends SceneTree

## 无窗口默认只检查机位。只有总控在真实图形驱动上显式传 --capture42 才会写画面。
## 相机样本不会参与实走计程。演员须由宿主另接，不在本组猜造。
const Demo=preload("res://demo/42_guest.tscn")
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
var scene
var district
var camera:Camera3D
var failures:=[]
var records:=[]
var output:=""
var capture:=false
var shots:=[]

func _initialize() -> void:
	call_deferred("run")

func _add(id:String,label:String,ground:Vector3,at:Vector3,back:=false,rain:=false,dusk:=false,lite:=false,phase:=31.4) -> void:
	shots.append({"name":id,"location":label,"ground":ground,"at":at,"backlight":back,"rain":rain,"dusk":dusk,"low":lite,"tide_seconds":phase})

func _plan() -> void:
	var entry:=L.p(.16,1.83)
	var shore:Vector3=district.layout.places.shell.position+Vector3.UP*.11
	for key in ["front","back","rain","evening","economy"]:
		_add("entry_"+key,"同一入口、左岸第一枚栉扇",entry,shore,key=="back",key=="rain",key=="evening",key=="economy")
	_add("near","近景 · 贝纹、湿石与砂脊",L.p(-1.62,-7.67),shore)
	_add("low_tide","近景 · 同位退潮痕",L.p(-1.62,-7.67),shore,false,false,false,false,133.5)
	_add("high_tide","近景 · 同位高潮",L.p(-1.62,-7.67),shore,false,false,false,false,44.5)
	_add("middle","中景 · 券脚、灯座和藻汀",L.p(0,-12.),L.p(5.,-22.,.32))
	_add("kitchen","中近景 · 灶台与檐下接触",L.p(11.04,-.86),L.p(12.86,-2.31,1.119))
	_add("distant","远景 · 双廊之间的衔珠",L.p(0,-55.1),L.p(0.,-104.,22.6))
	_add("reverse","回望 · 南向见珠",L.p(0,-126.,.83),L.p(0.,-104.,22.6),true,false,true)
	_add("lower","最差转角 · 斜坡至廊底",L.p(-16.1,-91.,-8.44),L.p(-18.,-103.,-7.7),false,false,true)
	_add("west","卧月窗 · 扇林与窗铜",L.p(-18.,-118.,-9.12),L.p(-24.,-119.,-7.72))
	_add("west_low","卧月窗 · 同位精简",L.p(-18.,-118.,-9.12),L.p(-24.,-119.,-7.72),false,false,false,true)
	_add("east","织蓝窗 · 逆向沉光",L.p(18.,-134.,-9.12),L.p(24.2,-132.,-7.31),true,false,true)
	_add("edge","最差转角 · 券脚贴坡",L.p(-2.08,-4.58),L.p(-3.43,-5.55,.29),true,true,false,true)
	_add("pottery","补瓷间 · 桌脚与铜沿",L.p(26.7,-202.33),L.p(28.,-205.,.83))
	for id in ["w_hub","n_hub","e_hub"]:
		var c:Vector3=district.layout.junctions[id]
		_add(id,"换向厅 · "+id,c+Vector3.FORWARD*3.,c+Vector3.UP*4.8+Vector3.RIGHT*2.7,false,false,true)
	for id in L.KEYS:
		var g:Array=L.GATES[id]
		_add("stop_"+id,"界索与接应段 "+id,g[0]-g[1]*15.2,g[0]-g[1]*10.+Vector3.UP*1.4)

func _place_camera(s:Dictionary) -> Dictionary:
	var floor_y:float=district.floor_height(s.ground)
	if not is_finite(floor_y) or district.blocked(s.ground):
		failures.append(s.name+" 无法站立")
		return {}
	var eye:Vector3=s.ground
	eye.y=floor_y+1.5
	var hit:Dictionary=scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye-Vector3.UP*1.92,L.SURFACE))
	if hit.is_empty() or absf(hit.position.y-floor_y)>.002:
		failures.append(s.name+" 物理脚下不符")
		return {}
	district.set_focus(eye-Vector3.UP*1.5)
	district.set_low_detail(s.low)
	district.set_rain(1. if s.rain else 0.)
	district.set_night(1. if s.dusk else 0.)
	district.seconds=s.tide_seconds
	district.palette.tick(s.tide_seconds)
	district.motion.advance(0.)
	scene._apply_weather()
	scene.env.fog_density=.009 if s.rain else .006
	var flat:=Vector3(s.at.x-eye.x,0.,s.at.z-eye.z).normalized()
	var sun:DirectionalLight3D=scene.get_node("CavernKey")
	var sun_ray:Vector3=flat*(-1. if s.backlight else 1.)-Vector3.UP*.72+flat.cross(Vector3.UP)*.29
	sun.look_at(sun.global_position+sun_ray,Vector3.UP)
	camera.position=eye
	camera.look_at(scene.to_global(s.at),Vector3.UP)
	if camera.is_position_behind(scene.to_global(s.at)): failures.append(s.name+" 注视点在镜头后")
	# 沉窗的透明开口使用实体护栏碰撞，界索就是关口镜头的主体。
	var layers:=L.LOW_ROOF|L.SURFACE
	if s.name not in ["west","west_low","east"] and not s.name.begins_with("stop_"): layers|=L.SOLID
	var q:=PhysicsRayQueryParameters3D.create(eye,s.at,layers)
	q.hit_back_faces=true
	var clipped:Dictionary=scene.get_world_3d().direct_space_state.intersect_ray(q)
	if not clipped.is_empty() and clipped.position.distance_to(s.at)>.17:
		failures.append(s.name+" 通行面、器物或廊顶遮挡 "+str(clipped.position-L.S))
	var record:=s.duplicate()
	record.erase("ground")
	record.at=[s.at.x,s.at.y,s.at.z]
	record.eye_xyz=[eye.x,eye.y,eye.z]
	record.eye_above_mesh=snappedf(eye.y-hit.position.y,.00001)
	record.sun_ray=[sun_ray.x,sun_ray.y,sun_ray.z]
	record.near_instances=district.decor.live_count
	return record

func _render(record:Dictionary) -> void:
	for i in 10: await RenderingServer.frame_post_draw
	var timings:=PackedFloat32Array()
	var start:=Time.get_ticks_usec()
	for i in 45:
		await RenderingServer.frame_post_draw
		var end:=Time.get_ticks_usec()
		timings.append((end-start)*.001)
		start=end
	timings.sort()
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty() or image.get_width()<384:
		failures.append(record.name+" 无可用帧")
		return
	var name:="42_"+str(record.name)+".png"
	if image.save_png(output+name)!=OK: failures.append(name+" 写图失败"); return
	record.image=name
	record.sha256=FileAccess.get_sha256(output+name)
	record.dimensions=[image.get_width(),image.get_height()]
	record.frame_ms={"p50":timings[22],"p95":timings[42],"max":timings[-1]}
	record.static_bytes=Performance.get_monitor(Performance.MEMORY_STATIC)
	record.reported_video_bytes=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	record.draw_calls=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture42")
	if capture:
		if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":
			printerr("拒绝截图。需要排期后的真实 Compatibility 图形驱动。")
			quit(2)
			return
		output="res://.42_capture/"+str(Time.get_unix_time_from_system()).replace(".","_")+"/"
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))!=OK: quit(1); return
	scene=Demo.instantiate()
	scene.storage.test_mode=true
	scene.storage.suffix=str(OS.get_process_id())
	root.add_child(scene)
	current_scene=scene
	scene.controls_enabled=false
	scene.set_physics_process(false)
	scene.get_node("Overlay").visible=false
	camera=scene.camera
	district=scene.district
	district.set_process(false)
	for i in 4: await physics_frame
	_plan()
	for s in shots:
		var record:=_place_camera(s)
		if record.is_empty(): continue
		if capture: await _render(record)
		records.append(record)
		print("42 机位　",JSON.stringify(record))
		await physics_frame
	if records.size()<shots.size(): failures.append("缺机位")
	for i in range(1,mini(5,records.size())):
		if records[i].eye_xyz!=records[0].eye_xyz or records[i].at!=records[0].at: failures.append("入口同机位漂移")
	if capture:
		var log42:=FileAccess.open(output+"42_frames.json",FileAccess.WRITE)
		if log42==null: failures.append("机位记录写入失败")
		else:
			log42.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"records":records,"errors":failures,"actor":"未接入"}, "  "))
			log42.close()
	print("42 机位汇总　",JSON.stringify({"samples":records.size(),"rendered":capture,"errors":failures,"actor":false}))
	scene.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
