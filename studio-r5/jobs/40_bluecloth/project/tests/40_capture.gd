extends SceneTree
## --plan40 只查机位、落脚、镜头与状态。只有总控排期的 --scheduled40 才会读取真实帧。
const Guest=preload("res://demo/40_guest.tscn")
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const Life=preload("res://districts/glass_deep/40_bluecloth/40_life.gd")
const APPROVED:="res://tests/40_approved/40_subject.tscn"
var demo
var start_state:Dictionary
var rows:=[]
var trouble:=PackedStringArray()
var camera_log:=[]
var out:=""
var with_subject:=false
var plan:=false
var sample_count:=240
var frames:=[]
var clock_zero:=0

func _initialize() -> void:
	call_deferred("_run")

func _xyz(p:Vector3) -> Array:return [p.x,p.y,p.z]

func _shot(label:String,foot:Vector3,aim:Vector3,night:=.86,wet:=true,phase:=0,options:={}) -> void:
	rows.append({"label":label,"p":foot,"aim":aim,"night":night,"wet":wet,"stage":phase,"options":options})

func _plan() -> void:
	var place:=Vector3(0.,0.,-1.6)
	var target:=Vector3(-2.71,1.09,-10.6)
	for phase in [["天光",.16],["薄暮",.49],["灯夜",.86]]:
		for wet:bool in [false,true]:
			for back:bool in [false,true]:
				var name:String=phase[0]+("_雨" if wet else "_晴")+("_逆光" if back else "_正光")
				_shot(name,place,target,phase[1],wet,0,{"reverse":back})
	_shot("独立开局",Vector3.ZERO,Vector3(0.,.57,-10.),.86,true,0,{"ui":true})
	_shot("入口_收帘前",Vector3(-3.3,0.,-4.7),Vector3(-5.8,1.66,-5.),.74,true,0)
	_shot("入口_收帘后",Vector3(-3.3,0.,-4.7),Vector3(-5.8,1.66,-5.),.74,true,1)
	_shot("远_天轮引瀑",Vector3(0,0,-59),Vector3(0.,13.71,-101.),.49,false)
	_shot("中_三街交汇",Vector3(0.,0.,-16.),Vector3(4.,2.87,-36.),.78,true)
	_shot("近_铜嘴和雨瓮",Vector3(-1.32,0.,-11.82),Vector3(-2.77,1.534,-13.48),.38,true)
	_shot("近_墙脚和路肩",Vector3(-3.8,0.,-7.38),Vector3(-5.63,.455,-8.54),.3,true)
	_shot("近_街心脚下",Vector3(0.,0.,-9.),Vector3(-.7,.16,-10.24),.52,true)
	_shot("中_桥上送汤",Vector3(0.,0.,-25.),Vector3(1.,1.7,-36.),.86,true,3,{"view":1})
	_shot("下穿_木梁和水岸",Vector3(-10.,-5.4,-25.),Vector3(6.,-3.85,-25.61),.31,true)
	_shot("茶馆_同席前",Vector3(8.49,0.,-35.97),Vector3(10.91,.94,-36.),.86,true,3)
	_shot("茶馆_同席后",Vector3(8.49,0.,-35.97),Vector3(10.91,.94,-36.),.86,false,4)
	_shot("东街_干伞",Vector3(26.81,0.,-42.11),Vector3(24.24,1.71,-42.36),.16,false,4)
	_shot("归亭_回礼",Vector3(0.,0.,7.),Vector3(2.48,.94,8.57),.49,false,6)
	_shot("最差转角_贴墙",Vector3(4.45,0.,-2.25),Vector3(.0,.91,-4.21),.91,true,2,{"view":2,"ui":true})
	_shot("最差转角_桥下急转",Vector3(0.,-5.4,-25.),Vector3(6.,-4.118,-26.38),.91,true,3,{"view":1})
	_shot("西口_止行",Vector3(-2029.,-84.,480.),Vector3(-2038.,-82.64,480.),.53,true)
	_shot("南口_止行",Vector3(-608.,-36.,2029.),Vector3(-608.,-34.4,2038.),.53,true)
	_shot("上廊_回首",Vector3(27.5,0,-85.),Vector3(0.,12.28,-101.),.49,true)
	for quality:bool in [false,true]:
		for lights:bool in [false,true]:
			_shot(("轻量" if quality else "完整")+("_全亮" if lights else "_全灭"),Vector3(.3,0,-37.),Vector3(0.,2.2,-17.),.98,true,3,{"low":quality,"lights":lights,"measure":true})
	_shot("小屏_总图",Vector3.ZERO,target,.86,true,0,{"chart":.215,"overview":true,"screen":[854,480],"ui":true})
	_shot("小屏_近图",Vector3.ZERO,target,.86,true,0,{"chart":14.,"screen":[854,480],"ui":true})
	_shot("竖屏_触控",Vector3(-4.03,0.,-5.),target,.86,true,0,{"screen":[720,1280],"ui":true})
	_shot("行囊_焦点",Vector3.ZERO,target,.86,true,0,{"menu":true,"ui":true})
	for i in 20:
		var lamp:Array=Life.STOPS[i]
		var axis:=0. if i<8 else -27.5 if i<14 else 27.5
		var foot:=Vector3(axis,0.,lamp[1]+1.69)
		var focus:=Vector3(lamp[0],lamp[3]-.668,lamp[1])
		for on:bool in [false,true]:
			_shot("灯%02d_"%(i+1)+("复燃" if on else "熄灭"),foot,focus,.86,true,0,{"number":i,"on":on})
	if with_subject:
		for night:float in [.16,.49,.86]:
			for reverse:bool in [false,true]:
				_shot(("人物_逆光_" if reverse else "人物_正光_")+str(night),Vector3(.0,0,-18.),Vector3(0,1.19,-8.),night,true,3,{"view":1,"reverse":reverse,"actor":true})

func _attach() -> bool:
	# 只接受总控在复测副本中放置且明确启用的获准现有人体，绝不构造替代模型。
	if not ResourceLoader.exists(APPROVED):return false
	var packed:=load(APPROVED) as PackedScene
	if packed==null:return false
	var subject:=packed.instantiate() as Node3D
	if subject==null:return false
	var left:=subject.find_child("40_左手",true,false) as Node3D
	var right:=subject.find_child("40_右手",true,false) as Node3D
	var bones:=subject.find_children("*","Skeleton3D",true,false)
	var skin:=false
	for inst:MeshInstance3D in subject.find_children("*","MeshInstance3D",true,false):
		if inst.mesh!=null and inst.skin!=null:skin=true
	if left==null or right==null or bones.is_empty() or not skin:
		subject.free()
		return false
	demo.walker.attach_approved_actor(subject,left,right)
	return true

func _state(row:Dictionary) -> Dictionary:
	var state:=start_state.duplicate(true)
	var options:Dictionary=row.options
	state.stage=row.stage
	if row.stage>0:state.cloth[0]=false
	state.cloth[1]=row.stage in [2,3,4]
	state.servings=int(row.stage>=4)
	state.gifts=int(row.stage>=6)
	state.dry=1. if row.stage>=4 and not row.wet else 0.
	state.night=row.night
	state.raining=row.wet
	state.rain=1. if row.wet else 0.
	state.damp=1. if row.wet else 0.
	if options.has("lights"):state.lamps.fill(options.lights)
	if options.has("number"):state.lamps[options.number]=options.on
	return state

func _position(row:Dictionary) -> bool:
	var options:Dictionary=row.options
	var foot:Vector3=row.p
	var delta:Vector3=row.aim-(foot+Vector3.UP*1.532)
	var yaw:=atan2(-delta.x,-delta.z)
	var pitch:=atan2(delta.y,Vector2(delta.x,delta.z).length())
	var desired:Array=options.get("screen",[1440,900])
	if root.size!=Vector2i(desired[0],desired[1]):root.size=Vector2i(desired[0],desired[1])
	var ward=demo.district
	var island:=foot+Paths.ORIGIN
	if ward.blocked(island) or absf(ward.floor_height(island)-island.y)>.039:return false
	ward.restore(_state(row))
	if not ward.last_error.is_empty():return false
	ward.set_low_detail(options.get("low",false))
	if not demo.walker.reset_at(foot,yaw,pitch):return false
	demo.walker.set_view(options.get("view",0))
	if options.has("actor"):
		demo.walker.facing=0.
		demo.walker.pose_camera()
		ward.set_traveller(demo.walker.global_position,0.,false)
	ward.advance(.017)
	demo._sync_light()
	demo.beam.rotation=Vector3(-.809,yaw+(PI if options.get("reverse",false) else 0.),0.)
	demo.bounce.rotation=Vector3(-.42,yaw+PI*.79,0.)
	demo._targets()
	demo.guide.update(foot,true)
	demo.no_interface=not options.get("ui",false)
	demo.touch_enabled=options.has("screen")
	var ui=demo.hud
	ui.dialog("menu" if options.get("menu",false) else "")
	ui.set_map(options.has("chart"))
	if options.has("chart"):
		ui.ppm=options.chart
		ui.chart_center=Vector2(-774,713) if ui.ppm<1. else Vector2(0.,-26.5)
	ui.queue_redraw()
	return true

func _measure(label:String) -> Dictionary:
	var wall:=PackedInt64Array()
	var peak_static:=0
	var high_vram:=0
	var high_draw:=0
	var before:=Time.get_ticks_usec()
	for i in sample_count:
		await RenderingServer.frame_post_draw
		var stamp:=Time.get_ticks_usec()
		var t:=stamp-before
		before=stamp
		wall.append(t)
		var static_mem:=OS.get_static_memory_usage()
		var vram:=int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		var calls:=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		peak_static=maxi(peak_static,static_mem)
		high_vram=maxi(high_vram,vram)
		high_draw=maxi(high_draw,calls)
		frames.append([label,i,t,static_mem,vram,calls,demo.district.lit_count])
	wall.sort()
	return {"帧数":wall.size(),"单位":"微秒，连续帧绘制后信号的墙钟间隔，含等待","中位":wall[ceili(wall.size()*.5)-1],
		"P95":wall[ceili(wall.size()*.95)-1],"P99":wall[ceili(wall.size()*.99)-1],"最大":wall[-1],
		"静态内存峰值字节":peak_static,"显存峰值字节":high_vram,"绘制调用峰值":high_draw}

func _contact() -> Dictionary:
	# 仅随排期人物帧输出。记录相同画面中的标记投影，仍须逐张检查手部穿插与遮挡。
	var ward=demo.district
	var camera:Camera3D=demo.walker.camera
	var report:={"单位":"本帧握持标记偏差米、视口像素。仅作人工核对定位。"}
	for pair in [["右手伞柄",ward.user_right,ward.town.fabrics[1]],["左手提梁",ward.user_left,ward.town.caddy]]:
		var tag:String=pair[0]
		var palm:Node3D=pair[1]
		var prop:MeshInstance3D=pair[2]
		if not is_instance_valid(palm) or not prop.is_visible_in_tree():
			trouble.append(tag+" 缺绑定或持物未显示")
			continue
		var contact:Vector3=prop.get_node("40_握处").global_position
		var error:=palm.global_position.distance_to(contact)
		var visible_in_frame:=camera.is_position_in_frustum(contact)
		var uv:=camera.unproject_position(contact)
		report[tag]={"偏差":error,"投影":[uv.x,uv.y],"视锥内":visible_in_frame}
		if not is_finite(error) or error>.003 or not visible_in_frame:trouble.append(tag+" 握点偏离或超出画幅")
	return report

func _picture(row:Dictionary) -> Dictionary:
	for i in (42 if row.options.has("measure") else 8):await RenderingServer.frame_post_draw
	var shot:=root.get_texture().get_image()
	if shot==null or shot.is_empty():
		trouble.append(row.label+" 无图像")
		return {}
	var lum:=PackedFloat32Array()
	var blown:=0
	var dark:=0
	for y in range(0,shot.get_height(),4):
		for x in range(0,shot.get_width(),4):
			var c:=shot.get_pixel(x,y)
			var l:=c.get_luminance()
			lum.append(l)
			if minf(c.r,minf(c.g,c.b))>.986:blown+=1
			if maxf(c.r,maxf(c.g,c.b))<.012:dark+=1
	lum.sort()
	if lum[-1]-lum[0]<.04:
		trouble.append(row.label+" 图像接近单色，拒绝交图")
		return {}
	var name:String="40_"+row.label+".png"
	var path:=out.path_join(name)
	if shot.save_png(path)!=OK:
		trouble.append(row.label+" 截帧写入失败")
		return {}
	var proof:={"图":name,"尺寸":[shot.get_width(),shot.get_height()],"sha256":FileAccess.get_sha256(path),
		"抽样间隔像素":4,"三通道均大于0.986占比":float(blown)/lum.size(),"三通道均小于0.012占比":float(dark)/lum.size(),
		"编码亮度中位":lum[roundi(lum.size()*.5)],"编码亮度P99":lum[floori(lum.size()*.99)]}
	if with_subject and row.options.get("actor",false):proof["获准人物持物"]=_contact()
	if row.options.has("measure"):
		for i in 8:await RenderingServer.frame_post_draw
		proof["绘制计时"]=await _measure(row.label)
	return proof

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	plan=args.has("--plan40")
	var method:=RenderingServer.get_current_rendering_method()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	if not plan and (not args.has("--scheduled40") or DisplayServer.get_name()=="headless" or method!="gl_compatibility" or not driver.begins_with("opengl3")):
		print("40 未启动实绘。仅供总控排期并以 Compatibility 和 OpenGL 3 在真实显示后端复测。无窗口仅可用 --plan40。")
		quit(2)
		return
	for opt in args:
		if opt.begins_with("--frames40="):sample_count=clampi(opt.trim_prefix("--frames40=").to_int(),120,36000)
	var base:=ProjectSettings.globalize_path("res://").path_join("../proof").simplify_path()
	clock_zero=Time.get_ticks_msec()
	if not plan:
		out=base.path_join("40_captures/%d_%d"%[int(Time.get_unix_time_from_system()),OS.get_process_id()])
		if DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out)!=OK:
			print("40 未能新建独立实绘目录")
			quit(1)
			return
	demo=Guest.instantiate()
	demo.testing=true
	root.add_child(demo)
	demo.set_physics_process(false)
	demo.district.set_process(not plan)
	demo.controls_blocked=true
	demo.mixer.mute(true)
	demo.walker.reduced_motion=true
	if not plan and args.has("--approved40"):
		with_subject=_attach()
		if not with_subject:
			print("40 获准人物场景、骨骼、蒙皮或双手挂点缺失，本次未取图。")
			demo.queue_free()
			await process_frame
			quit(1)
			return
	start_state=demo.district.snapshot()
	await physics_frame
	await physics_frame
	_plan()
	for row:Dictionary in rows:
		if not _position(row):
			trouble.append(row.label+" 无落脚点或状态无效")
			continue
		for i in (2 if plan else 4):await physics_frame
		if row.options.get("overview",false):
			demo.hud.overview()
			await process_frame
		var camera:Transform3D=demo.walker.camera.get_camera_transform()
		var record:={"名称":row.label,"岛内脚点":_xyz(row.p+Paths.ORIGIN),"岛内镜头":_xyz(camera.origin),
			"相机前向":_xyz(-camera.basis.z),"视线高":camera.origin.y-row.p.y-Paths.ORIGIN.y,
			"夜色":row.night,"下雨":row.wet,"灯街阶段":row.stage,"选项":row.options,"获准人物":with_subject}
		if row.options.has("chart"):
			record["实际图尺"]=demo.hud.ppm
			record["图心相对XZ"]=[demo.hud.chart_center.x,demo.hud.chart_center.y]
		if not plan:record["实绘"]=await _picture(row)
		camera_log.append(record)
	if not plan:
		var csv:=FileAccess.open(out.path_join("40_frametimes.csv"),FileAccess.WRITE)
		if csv==null:trouble.append("实绘帧时表无法写入")
		else:
			csv.store_csv_line(PackedStringArray(["样本","帧","相邻绘制后间隔微秒","静态内存字节","显存字节","绘制调用","局部灯"]))
			for row in frames:
				var fields:=PackedStringArray()
				for val in row:fields.append(str(val))
				csv.store_csv_line(fields)
			csv.close()
	if not plan or args.has("--record40"):
		var output:=base.path_join("40_camera_plan.json") if plan else out.path_join("40_capture.json")
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if file==null:trouble.append("机位表无法写入")
		else:
			file.store_string(JSON.stringify({"类型":"仅无窗口机位检查，无图像" if plan else "总控独立实绘",
				"引擎":Engine.get_version_info().string,"渲染方式":method,"驱动":driver,"显示":DisplayServer.get_name(),
				"备注":"显存或调用数为零时须按平台另核。近白抽样只用于定位，需逐张复视。","机位":camera_log,"缺陷":Array(trouble)},"\t"))
			file.close()
	print("40 ",("无窗口机位预检，无截图" if plan else "排期实绘，需人工复核")," 有效 ",camera_log.size(),"/",rows.size()," 人物 ",with_subject," 帧时采样 ",frames.size()," 耗时 ",Time.get_ticks_msec()-clock_zero," ms，缺陷 ",trouble)
	demo.queue_free()
	await process_frame
	await process_frame
	quit(0 if trouble.is_empty() else 1)
