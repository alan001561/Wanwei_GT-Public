extends "res://tests/verify.gd"
## 只校核逻辑取景、接触、范围和实际相机，不读取像素。
const FRAMES = preload("20_framing.gd")

func _ratios(frame) -> void:
	# 无窗口根视口的比例由驱动决定。只改变这个禁用刷新的子视口去算真实 Camera3D 投影。
	var view := SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var cam: Camera3D = demo.cam.duplicate()
	view.add_child(cam)
	cam.transform = demo.cam.transform
	for dims in [Vector2i(1366,768),Vector2i(896,414),Vector2i(640,360),Vector2i(1024,768)]:
		view.size = dims
		demo.hud.layout(Vector2(dims))
		var top := cam.unproject_position(frame.crown)/Vector2(dims)
		var flower := cam.unproject_position(frame.flower)/Vector2(dims)
		check(view.get_visible_rect().size==Vector2(dims) and Rect2(.02,.02,.96,.96).has_point(top) and Rect2(.03,.15,.94,.72).has_point(flower),"首屏两目标显露 "+str(dims))
		var logical: Vector2 = demo.hud.s
		var book := Rect2(logical*.5-Vector2(474,285),Vector2(948,570))
		var bounds := Rect2(Vector2.ZERO,logical)
		check(bounds.encloses(book) and logical.y>=673.99,"行图与菜单在逻辑视口内 "+str(dims))
		print("比例模拟 · ",dims," 塔冠 ",top," 花圃 ",flower," 逻辑布局 ",logical,"，禁用绘制")
	demo.hud.layout(demo.hud.size)
	view.queue_free()

func _projection(frame,p: Vector3,label: String) -> void:
	var cam: Camera3D = demo.cam
	var size := cam.get_viewport().get_visible_rect().size
	var pixel := cam.unproject_position(p)
	var point := pixel/size
	var clear: String = frame.occluder(p)
	var physical := PhysicsRayQueryParameters3D.create(cam.global_position,p,1|8)
	physical.hit_back_faces = true
	var hit: Dictionary = frame.space.intersect_ray(physical)
	var body: String = hit.collider.name if not hit.is_empty() else ""
	print("取景 · ",label," 视口 ",size," 归一位置 ",point,"，前置实物 ",clear if not clear.is_empty() else "无","，物理射线 ",body if not body.is_empty() else "净空")
	check(cam.is_position_in_frustum(p) and Rect2(.01,.01,.98,.98).has_point(point),"目标在镜头内并留边 "+label)
	check(clear.is_empty() and (body.is_empty() or body.begins_with("20_saffron_wind_crown")),"回望无其他网格和实体截断 "+label)

func _addressing() -> void:
	var p: Vector3 = area.ORIGIN
	var back: Vector3 = area.get_node("Return").position
	var tested := 0
	for i in range(-8,9):
		for j in range(-8,9):
			if i*i+j*j<=64:
				var q := p+Vector3(.5*i,0,.5*j)
				check(not area.blocked(q) and absf(area.floor_height(q)-p.y)<.0001,"开场四米盘 "+str(q))
				tested += 1
	for i in 17:
		for x in range(-6,7):
			var q := p.lerp(back,i/16.0)+Vector3.RIGHT*x*.25
			check(not area.blocked(q) and absf(area.floor_height(q)-p.y)<.0001,"归灯三米进出线 "+str(q))
			tested += 1
	var addressed := {}
	for x in range(6144,10240,256):
		for z in range(-6144,-2048,256):
			var ij := Vector2i(floori((x+16384)/256.0),floori((z+16384)/256.0))
			var cell := Vector3(x,-228,z)
			check(ij.x>=88 and ij.x<=103 and ij.y>=40 and ij.y<=55 and area.walk.inside(cell) and area.walk.inside(cell+Vector3(255.999,0,255.999)),"半开寻址 "+str(ij))
			addressed[ij] = true
	check(addressed.size()==256 and not area.walk.inside(Vector3(10240,-228,-4096)) and not area.walk.inside(Vector3(8192,-228,-2048)),"两条开上界与 256 个地址")
	check(area.walk.inside(Vector3(6144,-680,-6144)) and not area.walk.inside(Vector3(6144,-96,-6144)) and not area.walk.inside(Vector3(6144,-680.01,-6144)),"垂向半开范围")
	var names := {}
	for a in area.anchors():
		check(not names.has(a.id) and a.has_all(["kind","position"]) and (a.id in ["Spawn","Return","D19_20","D20_25"] or a.id.begins_with(PREFIX)),"锚点归属 "+a.id)
		names[a.id] = true
	check(names.size()==51 and names.has_all(["Spawn","Return","D19_20","D20_25"]),"四冻结与 47 业务锚点")
	for key in area.sites:
		var f: Dictionary = area.sites[key]
		check(not area.blocked(f.stand) and area.site_at(f.stand).get("id","")==key and absf(area.floor_height(f.stand)-f.stand.y)<.003,"无阻挡落点 "+key)
	for y in [9,0,-10]:
		var pt := p+Vector3(5.5,y,-25.4)
		check(not area.blocked(pt) and absf(area.floor_height(pt)-pt.y)<.0001,"同 XZ 的三层实体 "+str(y))
	print("空间 · ",addressed.size()," 个寻址格，",names.size()," 个锚点，",area.sites.size()," 处可用落点，开场盘与归灯线 ",tested," 点；三层同投影各自取高。寻址数不作实做面积")

func _frames() -> void:
	demo.set_physics_process(false)
	var frame = FRAMES.new()
	frame.setup(demo)
	check(frame.turns==1536 and frame.clips>0 and frame.pierced==0,"24 户倒走转身无镜头穿墙射线")
	print("倒走 · 24 户 ",frame.turns," 次，缩臂 ",frame.clips,"，穿墙 ",frame.pierced,"，最短 %.3f 米，%s 第 %d 帧" % [frame.shortest,frame.worst.shop,frame.worst.frame])
	var total := 0
	for plan in frame.plans:
		var canonical: Transform3D = frame.camera(plan)
		for light in [0.0,1.0]:
			for low in [false,true]:
				frame.compose(plan,low,light)
				check(demo.cam.transform.is_equal_approx(canonical) and not area.blocked(plan.feet) and area._low==low and area._night==light,"同机位、档位和站姿 "+plan.id)
				check(demo.lights.sun.shadow_enabled!=low and demo.lights.night==light,"主光与阴影档位 "+plan.id)
				total += 1
				if not low and light==0.0:
					if plan.id in ["arrival","far","return"]:
						_projection(frame,frame.crown,plan.id+" 拈花风塔")
					if plan.id=="arrival":
						var xy: Vector2 = demo.cam.unproject_position(frame.flower)/demo.cam.get_viewport().get_visible_rect().size
						check(demo.cam.is_position_in_frustum(frame.flower) and xy.y<.9,"花圃与塔冠同框")
						print("开局花圃 · ",xy)
						_ratios(frame)
					elif plan.id!="corner":
						check(demo.cam.is_position_in_frustum(plan.target),"固定机位目标 "+plan.id)
		await process_frame
	print("机位 · ",frame.plans.size()," 机位 × 明暗 × 精简，共 ",total," 组，仅实测投影和环境参数，未渲染")

func _watch() -> void:
	if not await _open():
		return
	tap(KEY_R)
	for j in 80:
		await physics_frame
	check(not demo.rig.vista and demo.rig.tilt<.001,"主动朝向恢复肩后行走镜头")
	if not _reach("return"):
		return
	tap(KEY_V)
	for j in 90:
		await physics_frame
	var tower: Vector3 = area.island(area.index.landmarks[0].position)
	check(demo.rig.vista and demo.cam.is_position_in_frustum(tower),"归灯台实键回望塔尖")
	tap(KEY_RIGHT)
	check(not demo.rig.vista,"手动环视接管")
	tap(KEY_V)
	_input_key(KEY_W,true)
	for j in 13:
		await physics_frame
	_input_key(KEY_W,false)
	check(not demo.rig.vista and demo.feet.position.distance_to(area.get_node("Return").position)>.12,"走动接管望塔，不锁移动")

func _inputs() -> void:
	demo.clear_input()
	var angle: float = demo.rig.yaw
	demo.looking = true
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(39,0)
	event.screen_relative = Vector2(14,0)
	demo._input(event)
	check(absf(angle-demo.rig.yaw-.0042*14)<.0001,"鼠标使用屏幕像素，不重复计入画布缩放")
	angle = demo.rig.yaw
	demo.look_id = 4
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.relative = Vector2(61,0)
	drag.screen_relative = Vector2(14,0)
	demo._input(drag)
	check(absf(angle-demo.rig.yaw-.0043*14)<.0001,"触控使用相同物理像素")
	demo.clear_input()
	demo.set_physics_process(false)
	var s0: Dictionary = area.sites[PREFIX+"story_0"]
	var s1: Dictionary = area.sites[PREFIX+"story_1"]
	demo.feet.position = s0.stand+Vector3.BACK*2.24
	demo.cam.position = demo.feet.position+Vector3.UP*1.63
	demo.cam.look_at(s1.position+Vector3.UP*.41)
	demo.nav.visit(1)
	demo.refresh()
	demo._update_pin()
	print("隔墙 · 行图距离 %.3f 米，近旁 %s，目标 %s，菱标 %s" % [demo.nav.length,demo.nearby.get("id","无"),demo.nav.target,demo.pin_target if not demo.pin_target.is_empty() else "无"])
	check(demo.nav.length<29.0 and demo.pin_target=="" and demo.nearby.get("id","")==s0.id and not area.use_site(s1.id,demo.feet.position).ok,"同层隔墙保留路线，隐藏铺内实物菱标")
	demo.feet.position = s1.stand+Vector3.BACK*3.6
	demo.cam.position = demo.feet.position+Vector3.UP*1.63
	demo.cam.look_at(s1.position+Vector3.UP*.41)
	demo.refresh()
	demo._update_pin()
	check(demo.pin_target==s1.id,"进门后恢复实物提示")
	demo.nav.visit(9)
	demo.refresh()
	demo._update_pin()
	check(demo.pin_target.is_empty(),"楼上不显示楼下标识")
	print("引导 · 隔墙及错层隐藏菱标，进铺后恢复。独立模拟鼠标与触摸 14 个屏幕像素")

func _run() -> void:
	start_time = Time.get_ticks_msec()
	test_key = "20_survey_%s_%s" % [OS.get_process_id(),Time.get_ticks_usec()]
	scene = load(DEMO)
	if await _open():
		_addressing()
		await _frames()
		await _watch()
		_inputs()
		if issues.is_empty():
			print("20_saffron 取景复核完成")
	await _finish()
