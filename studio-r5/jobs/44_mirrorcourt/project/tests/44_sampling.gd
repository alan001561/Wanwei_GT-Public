extends SceneTree

## 默认只验机位和镜头扫掠。仅总控在图形时段显式给 --capture 才读取实际画面。
const Demo:=preload("res://demo/44_guest.gd")
const Entry:=preload("res://demo/44_guest.tscn")
const HEIGHT:=1.50
var demo:Demo
var area
var shots:Array[Dictionary]=[]
var faults:=0
var checks:=0
var output:=""
var samples:=45
var counts:=0
var min_arm:=8.0
var max_arm:=0.0
var sampled:=false

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,message:String) -> bool:
	checks+=1
	if not ok:
		faults+=1
		if faults<=14:printerr("44 取景失败 ",message)
	return ok

static func v(a:Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

static func arr(p:Vector3) -> Array:
	return [p.x,p.y,p.z]

func shot(tag:String,foot:Vector3,aim:Vector3,night:float=0.0,rain:float=0.0,back:bool=false,low:bool=false,leaf:int=-1) -> void:
	shots.append({"id":"44_"+tag,"foot":arr(foot),"eye":arr(foot+Vector3.UP*HEIGHT),"target":arr(aim),
		"night":night,"rain":rain,"backlit":back,"low":low,"open_leaf":leaf})

func plan() -> void:
	for scene in [["入口",Vector3(0,0,1.67),Vector3(-.46,1.19,-6.28)],["墙脚",Vector3(-3.22,0,-48.163),Vector3(-4.68,1.22,-51.5)]]:
		for preset in [["晴",0.,0.,false],["晴逆",0.,0.,true],["雨",0.,1.,false],["雨逆",0.,1.,true],
				["暮",.54,0.,false],["暮逆",.54,0.,true],["夜",1.,0.,true],["夜雨",1.,1.,false]]:
			shot(scene[0]+"_"+preset[0],scene[1],scene[2],preset[1],preset[2],preset[3])
		shot(scene[0]+"_雨低配",scene[1],scene[2],0,1,false,true)
	shot("近_取莲",Vector3(-1.82,0,-2.96),Vector3(-3.328,1.13,-4.218))
	shot("中_回廊",Vector3(-21,0,1),Vector3(-33,1.41,-5),.54)
	shot("远_悬轮",Vector3(1.3,2.4,-23.1),area.display.marks.crown.v,1)
	shot("桥下_湿岸",Vector3(8.327,-2.4,-23.1),Vector3(-3,-1.493,-23.155),.54,1)
	shot("南榭_驳脚",Vector3(4.315,0,34.214),Vector3(-3.81,.61,29.1),.54,1)
	shot("转角_屏后",Vector3(-.321,0,-58.564),Vector3(-4,1.214,-57.08),1,1,true)
	shot("转角_柱侧",Vector3(-1.151,0,-50.45),Vector3(-3.6,1.71,-52.64),0,0,true)
	shot("席上_八味",Vector3(7.916,0,2.97),Vector3(7.916,.878,4.354),.54)
	for index in area.vistas.size():
		var framing:Dictionary=area.vistas[index]
		var foot:=v(framing.pos)
		foot.y=0
		var leaf:=int(framing.court)*2+(0 if framing.side<0 else 1)
		var suffix:="窗%02d_"%leaf+("外" if framing.outside else "内")
		shot(suffix+"_合",foot,v(framing.target),.23)
		shot(suffix+"_开",foot,v(framing.target),.23,0,false,false,leaf)
	for id in area.GATES:
		var gate:Dictionary=area.library.terrain.gates[id]
		shot(id+"_归向",v(gate.turn),v(gate.turn)-v(gate.out)*25.0+Vector3.UP*1.6,.72,0,true)

func walk(p:Vector3) -> bool:
	for j in 300:
		var q:=p-demo.walker.position
		q.y=0
		if q.length()<.014:return true
		if demo.advance(q.limit_length(.15))<.0001:break
	return check(false,"镜头路线受阻 "+str(demo.walker.position)+" 至 "+str(p))

func spin() -> void:
	var way:Array=[Vector3.ZERO,Vector3(-1.82,0,-2.96)]
	for p in area.library.terrain.paths.upper:way.append(v(p))
	way.append_array([Vector3(0,0,-45.5),Vector3(-1.151,0,-50.45),Vector3(0,0,-51.5),Vector3(0,0,-53.08),Vector3(-3.21,0,-53.08),
		Vector3(0,0,-53.08),Vector3(0,0,-55.92),Vector3(3.22,0,-55.92),Vector3(0,0,-55.92),Vector3(-.321,0,-58.564),Vector3(0,0,-61.147)])
	var space:=demo.get_world_3d().direct_space_state
	for foot in way:
		if not walk(foot):return
		await physics_frame
		for pitch in [-.94,-.17,.39]:
			for turn in 16:
				demo._pitch=pitch
				# 在相反机位间跳转，检查收臂分支先于平滑拉远。
				demo._yaw=PI*(turn%2)+TAU*floorf(turn*.5)/16.0
				demo._arm=demo._distance
				demo._update_camera(1.0/60)
				var shoulder:=demo.island_position()+Vector3.UP*1.52
				var eye:=demo.lens.global_position
				var ray:=PhysicsRayQueryParameters3D.create(shoulder,eye,5)
				ray.hit_from_inside=true
				check(space.intersect_ray(ray).is_empty(),"视线穿墙 "+str(foot)+" "+str([pitch,turn]))
				check(eye.is_finite() and demo._arm<=demo._distance+.001 and demo._arm>=.12,"臂长 "+str(demo._arm))
				max_arm=maxf(max_arm,demo._arm)
				min_arm=minf(min_arm,demo._arm)
				counts+=1
	print("肩后急转  实位 ",way.size(),"  组合 ",counts,"  臂长范围 %.3f 至 %.3f 米"%[min_arm,max_arm],"  仅镜头挡檐 ",demo._canopy.get_shape_owners().size())

func validate_poses() -> void:
	var ids:={}
	for s in shots:
		var p:=v(s.foot)
		var eye:=v(s.eye)
		check(not ids.has(s.id),"重复机位 "+str(s.id))
		ids[s.id]=true
		check(not area.blocked(Demo.START+p) and is_finite(area.surface.walkable(p)),s.id+" 无站位 "+str(p))
		check(absf(area.surface.floor_at(p)+HEIGHT-eye.y)<.012,s.id+" 眼高错误")
		check(eye.distance_to(v(s.target))>.12 and not area.surface.occupied(eye,.074,.11),s.id+" 近裁切穿物")
		if s.open_leaf>=0:
			var hinge:Dictionary=area.display.marks[area._keys[s.open_leaf]]
			var inv:=Basis(Vector3.UP,-float(hinge.a)-area._angle(s.open_leaf))
			var local:Vector3=inv*(eye-hinge.v)
			check(absf(local.z)>.22 or local.x>2.83 or local.x<-.22,"开扇碰机位 "+str(s.id))
	print("取景表  ",shots.size(),"  离地 ",HEIGHT," 米  入口及墙脚同机位各 9 张  窗开合内外 64 个  三口 3 个  特写、层次与转角 8 个")

func position_camera(s:Dictionary) -> void:
	var p:=v(s.foot)
	area.set_focus(Demo.START+p)
	area.set_low_detail(s.low)
	var state:Dictionary=area.snapshot()
	state.night=s.night
	state.wet=s.rain
	state.windows.fill(false)
	if s.open_leaf>=0:state.windows[s.open_leaf]=true
	state.held=-1
	state.basket.clear()
	state.harvested=s.id=="44_席上_八味"
	state.plates.clear()
	if state.harvested:
		for j in 8:
			var target:Vector2=area.chair(j)
			state.plates.append({"table":8,"flavor":j,"x":target.x,"z":target.y,"turn":j})
	area.restore(state)
	demo._weather()
	demo.lens.position=v(s.eye)
	demo.lens.look_at(Demo.START+v(s.target))
	var dir:Vector3=v(s.target)-v(s.eye)
	dir.y=0
	dir=dir.normalized()*(-1 if s.backlit else 1)
	dir.y=-.756
	demo.sun.look_at(demo.sun.global_position+dir,Vector3.UP)

func verify_pose(s:Dictionary) -> void:
	var id:String=s.id
	var eye:=v(s.eye)
	var see:Vector3=(v(s.target)-eye).normalized()
	var look:Vector3=-demo.lens.global_basis.z
	var light:Vector3=-demo.sun.global_basis.z
	var light_dot:=Vector2(look.x,look.z).normalized().dot(Vector2(light.x,light.z).normalized())
	check(area.last_error.is_empty() and area.display.low==s.low,id+" 机位场景配置失败 "+str(area.last_error))
	check(demo.lens.global_position.distance_to(Demo.START+eye)<.002 and see.dot(look)>.9999,id+" 镜头未指向选定物件")
	check(light.y<-.45 and (light_dot<-.999 if s.backlit else light_dot>.999),id+" 光源方向错误")
	check(is_equal_approx(area._wet,s.rain) and is_equal_approx(area._night,s.night),id+" 雨量时辰错误")
	check(area.display.address==area.display.page_at(v(s.foot)) and not area.display.chunks.is_empty(),id+" 地景未加载")
	check(area._opened.count(true)==int(s.open_leaf>=0),id+" 开扇数错误")
	if s.open_leaf>=0:
		var key:String=area._keys[s.open_leaf]
		check(area.display.live.has(key) and is_equal_approx(area.display.rotations[key],area._angle(s.open_leaf)),id+" 窗格角度错误")
	if id=="44_席上_八味":check(area._dishes.size()==8 and area.display.live.has("home_lamp"),id+" 席面缺件")

func capture(s:Dictionary) -> void:
	position_camera(s)
	verify_pose(s)
	if faults>0:return
	for j in 16:await RenderingServer.frame_post_draw
	var times:=PackedFloat64Array()
	var start:=Time.get_ticks_usec()
	var vram:=0.0
	var draw_calls:=0.0
	for j in samples:
		await RenderingServer.frame_post_draw
		var current:=Time.get_ticks_usec()
		times.append((current-start)/1000.0)
		start=current
		vram=maxf(vram,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		draw_calls=maxf(draw_calls,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	times.sort()
	var image:=root.get_texture().get_image()
	var path:=output+"/"+str(s.id)+".png"
	if not check(image!=null and not image.is_empty() and image.save_png(path)==OK,"图像未写入 "+s.id):return
	var row:=s.duplicate(true)
	row.merge({"sha256":FileAccess.get_sha256(path),"frames":samples,"ms_p50":times[samples>>1],
		"ms_p95":times[ceili(samples*.95)-1],"ms_max":times[-1],"reported_vram":int(vram),"draw_calls_peak":int(draw_calls),
		"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info().string,
		"label":"复拍机位，不计行走里程，人物需另接"})
	var log:=FileAccess.open(output+"/44_frames.jsonl",FileAccess.READ_WRITE if sampled else FileAccess.WRITE)
	if not check(log!=null,"帧记录无法创建"):return
	log.seek_end()
	log.store_line(JSON.stringify(row))
	log.close()
	sampled=true

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	var shoot:="--capture" in args
	if shoot and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility"):
		printerr("44 真绘需要已排期的 Compatibility 图形设备")
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--frames="):samples=clampi(int(arg.trim_prefix("--frames=")),20,900)
	demo=Entry.instantiate()
	root.add_child(demo)
	area=demo.court
	demo.set_physics_process(false)
	demo.set_process_input(false)
	demo._ink.hide()
	area.sound.set_muted(true)
	await physics_frame
	await physics_frame
	plan()
	validate_poses()
	await spin()
	if shoot and faults==0:
		output="user://44_frames_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
		if not check(DirAccess.make_dir_recursive_absolute(output)==OK,"不能创建本次独立复拍目录"):
			quit(2)
			return
		for row in shots:
			await capture(row)
			if faults>0:break
		print("图像与帧记录 ",output,"  单机位帧数 ",samples,"  显存若为 0 表示驱动无有效读数")
	elif not shoot:
		for row in shots:
			position_camera(row)
			await process_frame
			verify_pose(row)
		print("逐机位实际设置  ",shots.size(),"  眼位、朝向、正逆光、雨量、时辰、页、窗扇和席面状态")
		print("定位核验，没有读取帧缓冲、写图或宣称画面通过")
	demo.queue_free()
	await process_frame
	await process_frame
	print("机位检查 ",checks,"  失败 ",faults)
	if faults==0:print("44_CAPTURE_WRITTEN" if sampled else "44_POSES_PASS")
	quit(0 if faults==0 else 1)
