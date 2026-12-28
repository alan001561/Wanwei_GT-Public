extends SceneTree
## 独立、无窗口。实例化项目实际主场景，只向演示层喂给行走方向与交互请求。
## 测试中所有新存档位于 res://.18_private/18_check_<本次编号>，不读写玩家档。

const Visit = preload("res://demo/18_visit.gd")
const Cell = preload("res://districts/glass_deep/18_snowcell/18_cell.gd")
const Book = preload("res://demo/18_book.gd")
const Ground = preload("res://districts/glass_deep/18_snowcell/18_ground.gd")
const ENTRY := "res://districts/glass_deep/18_snowcell/module.tscn"
const MAIN := "res://demo/18_visit.tscn"
const HOME := Vector3(0,-228,-4096)
const RETURN := Vector3(0,-228,-4088)
const BRIDGE := Vector3(0,-220,-4188)
const UNDER := Vector3(0,-237,-4188)
const GATES := {"D17_18":Vector3(-2048,-300,-3424),"D18_19":Vector3(2048,-252,-3680),"D18_23":Vector3(160,-264,-2048)}
const OUT := {"D17_18":Vector3.LEFT,"D18_19":Vector3.RIGHT,"D18_23":Vector3.BACK}
const SECTION := [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
const DT := 1./30.
var visit: Visit
var cell: Cell
var scene: PackedScene
var slot := ""
var failures := PackedStringArray()
var checks := 0
var ray_count := 0
var samples := 0
var total := 0.
var worst_height := 0.
var worst_sled := 0.
var initial_clock := 0
var coldest := 1.
var blocked_ticks := 0
var _next_ray := 0.
var _events := []
var _key_count := 0

func _initialize() -> void:
	initial_clock = Time.get_ticks_msec()
	slot = "check_"+str(int(Time.get_unix_time_from_system()*1000000.0))
	call_deferred("_test")

func _ok(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		print("不通过 | ",message)
	return condition

func _phase(heading: String) -> void:
	print("\n〔",heading,"〕")

func _event(key: String, msg: String, accepted: bool) -> void:
	_events.append([key,accepted])
	print("交互 ",key,"  ",("受理" if accepted else "拒绝")," | ",msg," | ",cell.focus)

func _press(code: Key) -> void:
	# 走 Viewport 的正式输入分发，不从测试替玩家填写剧情字段。
	for n in 3:
		var key := InputEventKey.new()
		key.device = 18
		key.keycode = code
		key.physical_keycode = code
		key.pressed = n!=2
		key.echo = n==1
		root.push_input(key,true)
	_key_count += 1

func _use(key: String, want: bool) -> bool:
	var before := _events.size()
	if not _ok(cell.nearby()==key,"预期可操作 "+key+"，实际 "+cell.nearby()):
		return false
	_press(KEY_E)
	return _ok(_events.size()==before+1 and _events[-1]==[key,want],"E 键事件与回声去重 "+key+" 收到 "+str(_events.slice(before)))

func _instantiate() -> bool:
	visit = scene.instantiate() as Visit
	if not _ok(visit!=null,"演示层脚本实例化"):
		return false
	visit.test_slot = slot
	root.add_child(visit)
	cell = visit.place
	if not _ok(visit.ready_ok and cell.floor_valid,"演示层与运行模块就绪"):
		return false
	cell.response.connect(_event)
	return _ok(visit.book.slot==slot and slot.begins_with("check_"),"测试档槽隔离")

func _ray(p: Vector3, up: float=.7, down: float=.8) -> Dictionary:
	var req := PhysicsRayQueryParameters3D.create(p+Vector3.UP*up,p+Vector3.DOWN*down,1)
	return root.world_3d.direct_space_state.intersect_ray(req)

func _check_physics(p: Vector3) -> bool:
	var hit := _ray(p)
	ray_count += 1
	if hit.is_empty():
		print("漏检剖析 | 精确 X %.14f Y %.10f Z %.10f  选层 %.9f" % [p.x,p.y,p.z,cell.floor_height(p)])
		for x in [-.016,-.0001,0.,.0001,.016]:
			var q := p+Vector3(float(x),0.,0.)
			print("横移 %.6f | " % x,_ray(q).get("position","未命中"))
		if absf(p.x)<.0001:
			print("零轴射线 | ",_ray(Vector3(0,p.y,p.z)).get("position","未命中"))
		return _ok(false,"无物理接触 "+str(p))
	var err := absf(hit.position.y-p.y)
	worst_height = maxf(worst_height,err)
	return _ok(err<.0025 and hit.normal.y>.9,"脚下碰撞与查询不符 %s 相差 %.6f" % [p,err])

func _added_boundaries() -> void:
	_phase("只核新增实体与既有路线的交叉")
	# 另开一个仅测试可见的物理层。直接从冰拱实物三角面生成，不依赖作者的盒子。
	var testbody := StaticBody3D.new()
	testbody.collision_layer = 256
	testbody.collision_mask = 0
	var tri := CollisionShape3D.new()
	var arch: MeshInstance3D = cell.get_node("18_rock/18_blue_arch")
	var shell := arch.mesh.create_trimesh_shape()
	shell.backface_collision = true
	tri.shape = shell
	testbody.position = arch.position
	testbody.add_child(tri)
	root.add_child(testbody)
	await physics_frame
	await physics_frame
	var cap := CapsuleShape3D.new()
	cap.height = 2.25
	cap.radius = .65
	var request := PhysicsShapeQueryParameters3D.new()
	request.shape = cap
	request.collision_mask = 256
	var area := arch.get_aabb().grow(2.)
	var mesh_tests := 0
	var points := 0
	var hits := {}
	for key in cell.routes:
		var path: PackedVector3Array = cell.routes[key]
		for i in range(1,path.size()):
			var a := path[i-1]
			var b := path[i]
			# 只扫描新增物件附近的原路段，旧地层长度与通行记录沿用早先的证据。
			var near_mesh := area.has_point(a-arch.position) or area.has_point(b-arch.position)
			if not near_mesh and not cell.ground.bounds.has(Ground.cell(a)) and not cell.ground.bounds.has(Ground.cell(b)) and not cell.ground.bounds.has(Ground.cell(a.lerp(b,.5))):
				continue
			var steps := maxi(1,ceili(a.distance_to(b)/.33))
			for j in range(0,steps+1):
				var at := a.lerp(b,float(j)/steps)
				var hit := cell.ground.solid_at(at,.61,1.8)
				if hit!="" and not hits.has(key+" "+hit):
					hits[key+" "+hit] = at
				if near_mesh and not hits.has(key+" 冰拱外形"):
					request.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*1.125)
					mesh_tests += 1
					if not root.world_3d.direct_space_state.intersect_shape(request,1).is_empty():
						hits[key+" 冰拱外形"] = at
				points += 1
	for key in hits:
		print("新增实体挡路 | ",key," | ",hits[key])
	_ok(hits.is_empty(),"保留各既有路段通行空间")
	print("新增碰撞 ",cell.ground.solids.size()," 个 | 邻近中心线探针 ",points," 次 | 冰拱实物探针 ",mesh_tests," 次 | 挡路实体 ",hits.size()," 个")
	testbody.queue_free()
	await physics_frame

func _profiles(gate: Dictionary) -> String:
	var name: String = gate.id
	var center: Vector3 = GATES[name]
	var along := Vector3.RIGHT if name=="D18_23" else Vector3.BACK
	if Ground.vec(gate.p)!=center or Ground.vec(gate.out)!=OUT[name] or Ground.vec(gate.axis)!=along:
		return name+" 坐标或朝向"
	if gate.material!="deep_slate_01" or gate.section.size()!=5 or gate.outline.size()!=7:
		return name+" 材质或断面数量"
	for j in 5:
		var diff := Ground.vec(gate.section[j])-center-along*float(-6+j*3)
		if diff.length()>.0002:
			return "%s 地坪[%d] 偏差 %.3f 毫米" % [name,j,diff.length()*1000.]
	for j in 7:
		var off: Vector3 = along*SECTION[j][0]+Vector3.UP*SECTION[j][1]
		if Ground.vec(gate.outline[j]).distance_to(center+off)>.0002:
			return "%s 拱廓[%d]" % [name,j]
	return ""

func _contract() -> void:
	_phase("模块、边口和实物装入")
	_ok(cell.scene_file_path==ENTRY and cell.transform==Transform3D.IDENTITY,"模块根、引用和原点")
	_ok(visit.camera.current and visit.camera.get_viewport().get_camera_3d()==visit.camera,"相机仅由演示层接管")
	for kind in ["Camera3D","WorldEnvironment","CanvasLayer","DirectionalLight3D"]:
		_ok(cell.find_children("*",kind,true,false).is_empty(),"模块不含 "+kind)
	for m in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		_ok(cell.has_method(m),"冻结接口 "+m)
	_ok(cell.focus==HOME and cell.get_node("Spawn") is Marker3D and cell.get_node("Spawn").position==HOME,"从 Spawn 入场")
	_ok(cell.get_node("Return") is Marker3D and cell.get_node("Return").position==RETURN,"独立返回点")
	_ok(cell.get_node("18_actor_socket").position==HOME,"外部角色挂点跟随出生点")
	for i in 48:
		for radius in [0.,2.,4.]:
			var p := HOME+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/48.)*float(radius)
			_ok(absf(cell.floor_height(p)-HOME.y)<.0002 and not cell.blocked(p),"出生安全区 "+str(p))
	_ok(cell.floor_height(Vector3(0,-100,-4096))==-INF,"悬空无可达面")
	_ok(cell.floor_height(Vector3(2048,-252,-3680))==-INF and cell.blocked(Vector3(160,-264,-2048)),"半开上界")
	_ok(Ground.address(Vector3(-2048,-300,-6144))==Vector2i(56,40) and Ground.address(Vector3(2047.9,-240,-2048.1))==Vector2i(71,55),"首尾地址")
	var seen := {}
	for a in cell.anchors():
		_ok(not seen.has(a.id) and (a.id in GATES or a.id.begins_with("18_snowcell.")),"锚点命名或去重 "+a.id)
		seen[a.id] = a
	for g in cell.ground.gates:
		var id: String = g.id
		_ok(seen.has(id) and seen[id].kind=="gate" and seen[id].position==GATES[id] and cell.get_node(id) is Marker3D,"边口登记 "+id)
		_ok(_profiles(g)=="","冻结边口 "+id)
		var center: Vector3 = GATES[id]
		var v: Vector3 = OUT[id]
		for offset in [11.,13.,16.]:
			for step in [-5.95,-3.,0.,3.,5.95]:
				var p := center-v*float(offset)+Ground.vec(g.axis)*float(step)
				var hit := _ray(p)
				_ok(not hit.is_empty() and absf(hit.position.y-p.y)<.0002 and hit.normal.dot(Vector3.UP)>.99999,"接应面 "+str(p))
		var stop := center-v*9.5
		_ok(cell.blocked(stop) and cell.closed_ropes[id].visible,"默认关闭 "+id)
		cell.set_gate_open(id,true)
		await physics_frame
		await physics_frame
		var crossing := PhysicsRayQueryParameters3D.create(center-v*12.+Vector3.UP,center-v*8.+Vector3.UP,1)
		_ok(not cell.blocked(stop) and not cell.closed_ropes[id].visible and root.world_3d.direct_space_state.intersect_ray(crossing).is_empty(),"宿主可显式开口 "+id)
		cell.set_gate_open(id,false)
		await physics_frame
		await physics_frame
		_ok(cell.blocked(stop) and not root.world_3d.direct_space_state.intersect_ray(crossing).is_empty(),"重新关口恢复碰撞 "+id)
	var altered: Dictionary = cell.ground.gates[0].duplicate(true)
	altered.section[2][1] += .001
	var fault := _profiles(altered)
	print("仅改内存副本 | ",fault)
	_ok(fault.begins_with("D17_18 地坪[2]") and _profiles(cell.ground.gates[0])=="","毫米异常可定位，原剖面未改")
	for p in [BRIDGE,UNDER]:
		_ok(absf(cell.floor_height(p)-p.y)<.001,"同一投影选层 "+str(p))
		_check_physics(p)
	var top := PhysicsRayQueryParameters3D.create(UNDER+Vector3.UP,BRIDGE+Vector3.UP,1)
	var roof := root.world_3d.direct_space_state.intersect_ray(top)
	_ok(not roof.is_empty() and roof.position.y<BRIDGE.y-.4 and roof.position.y>UNDER.y+7.,"冰梁有实际底面及净空")
	for part in cell.service.parts:
		var mesh: ArrayMesh = cell.art.active.get(part.name)
		if _ok(mesh!=null and mesh.get_surface_count()==part.surfaces,"实物载入 "+part.name):
			for i in mesh.get_surface_count():
				_ok(mesh.surface_get_material(i) is ShaderMaterial,"专用材质 "+part.name+"  "+str(i))
	var dims: AABB = cell.sled_model.mesh.get_aabb()
	_ok(absf(dims.position.y)<.004 and dims.size.z>1.8 and dims.size.y>.9,"滑条接地与冰橇尺度")
	_ok(cell.art.issues.is_empty() and cell.art.active.size()==13,"地层及十二件追加网格")
	_ok(cell.blocked(HOME+Vector3(-4.9,0,-1.23)) and not cell.blocked(HOME+Vector3(-3.27,0,-1.23)),"桌面不可穿、桌边可达")
	_ok(cell.blocked(cell.sled_position),"宿主也能查询已停靠的冰橇")
	for key in ["serve","fill"]:
		var q := cell.station(key)+(Vector3.LEFT*2.43 if key=="serve" else Vector3.FORWARD*2.78)
		_ok(not cell.ground.blocked(q) and q.distance_to(cell.station(key))<cell.sites[key].reach and not cell.reachable_from(q,key),"墙后落点在半径内但禁止隔墙动手 "+key)
	print("伸手验证 | 暖房外墙、冷窖背面各测试一个半径内的落点")
	var old := cell.snapshot()
	cell.set_night(1.)
	cell.set_low_detail(true)
	_ok(not cell.get_node("18_fine").visible and cell.sled_model.is_visible_in_tree() and cell.art.materials[1].get_shader_parameter("lean"),"低档保留交互轮廓")
	cell.set_low_detail(false)
	cell.set_night(0.)
	_ok(cell.get_node("18_fine").visible and cell.snapshot()==old,"昼夜档位不改变旅程")
	_ok(visit.sound.room.stream.loop_end>0 and visit.sound.clips["serve"].data.size()>30000 and not visit.sound.clips["fill"].stereo,"循环、交互单声道样本")
	print("档槽 ",slot," | 实例网格 ",cell.art.active.size()," | 有材质表面 ",cell.art.surfaces_read," | 路线 ",cell.routes.size())

func _point(goal: Vector3, tolerance: float=.23) -> bool:
	var limit := ceili(cell.focus.distance_to(goal)*16.)+180
	var stuck := 0
	for tick in limit:
		var v := goal-cell.focus
		v.y = 0.
		if v.length()<=tolerance:
			if absf(cell.focus.y-goal.y)>.19:
				return _ok(false,"抵达错误楼层 "+str(cell.focus)+" 期望 "+str(goal))
			return true
		var player_previous := cell.focus
		var runner_previous := cell.sled_position
		var speed_ratio := clampf(v.length()/1.37,.19,1.)
		var d := visit.drive(v.normalized()*speed_ratio,DT,true)
		total += d
		samples += 1
		coldest = minf(coldest,cell.warmth)
		if not cell.focus.is_finite() or d>.35 or player_previous.distance_to(cell.focus)>.36:
			return _ok(false,"位置跳跃 "+str(cell.focus))
		if d<.00001:
			stuck += 1
			blocked_ticks += 1
			if stuck>15:
				return _ok(false,"行进受阻 玩家 %s 橇 %s 目标 %s 朝向 %s 接触 %s" % [cell.focus,cell.sled_position,goal,cell.heading,cell.ground.solid_at(cell.focus)])
		else:
			stuck = 0
		if cell.pushing:
			var rise := absf(runner_previous.y-cell.sled_position.y)
			worst_sled = maxf(worst_sled,rise)
			if rise>.20 or absf(cell.floor_height(cell.sled_position)-cell.sled_position.y)>.002:
				return _ok(false,"滑条离地 "+str(cell.sled_position))
		if total>=_next_ray:
			if not _check_physics(cell.focus):
				return false
			if cell.pushing and not _check_physics(cell.sled_position):
				return false
			_next_ray = total+.92
	return _ok(false,"无法在限时内抵达 "+str(goal)+" 实际 "+str(cell.focus))

func _settle(count: int=13) -> void:
	for i in count:
		total += visit.drive(Vector3.ZERO,DT)

func _travel(key: String, backwards: bool=false) -> bool:
	var line: PackedVector3Array = cell.routes[key].duplicate()
	if backwards:
		line.reverse()
	var before := total
	for i in range(1,line.size()):
		if not _point(line[i],.31):
			return false
	print("经 ",key,"  ",("返" if backwards else "往"),"  %.2f 米 | 落点 " % (total-before),cell.focus," | 暖意 %.4f" % cell.warmth)
	return true

func _walk_trip() -> bool:
	_phase("访客操作 · 暖房 / 冰梁 / 冷窖")
	var old := cell.snapshot()
	_ok(not visit.load_now() and visit.book.note.contains("尚无") and old==cell.snapshot(),"缺档保持原状")
	_ok(not visit.use_near() and not cell.interact("fill") and cell.stage==0,"起点不能凭空领乳")
	_ok(not cell.platter.visible and not cell.cargo.visible and not cell.sash.visible,"初始桌面和空箱")
	if not _point(HOME+Vector3(1.05,0,-7.0)):
		return false
	_settle()
	if not _ok(_use("sled",true) and cell.pushing,"握住实物冰橇"):
		return false
	_ok(not cell.interact("sled") and cell.pushing,"重复握杆无副作用")
	if not _point(Vector3(0,-228,-4113)) or not _travel("HB"):
		return false
	var threshold := cell.warmth
	var line: PackedVector3Array = cell.routes["BC"]
	for i in range(1,line.size()):
		if not _point(line[i],.31):
			return false
		if i==6:
			_settle()
			_press(KEY_Q)
			if not _ok(not cell.pushing,"坡脚停车"):
				return false
			var at := cell.sled_position
			_settle(58)
			_ok(at==cell.sled_position and absf(cell.floor_height(at)-at.y)<.0002,"停车不弹飞")
			_press(KEY_Q)
			if not _ok(cell.pushing,"重新推橇"):
				return false
		if i==15:
			_settle()
			_press(KEY_F5)
			if not _ok(visit.book.serial==1,"中途落盘 "+visit.book.note):
				return false
			var state := cell.snapshot()
			var warm_before := cell.warmth
			var q := cell.focus
			_settle(52)
			_ok(not is_equal_approx(cell.warmth,warm_before),"时间推进体温变化")
			_press(KEY_F9)
			if not _ok(visit.book.note.contains("读回第 1 本"),"从中途存档恢复 "+visit.book.note):
				return false
			_ok(cell.focus.distance_to(q)<.001 and absf(cell.warmth-warm_before)<.000001 and cell.pushing,"中断后体温连续、仍在推橇")
			var after := cell.snapshot()
			state.erase("warmth")
			cell.restore(state)
			_ok(cell.restore_note=="缺字段 warmth" and after==cell.snapshot(),"内存故障不能覆盖当前进度")
			# 故意造一本校验摘要正确但缺字段的较新测试档，测试真实双槽回退。
			var f := FileAccess.open(visit.book.file_at(1),FileAccess.WRITE)
			if not _ok(f!=null,"故障注入使用独立测试档"):
				return false
			f.store_string(Book.pack_record(state,2))
			f.close()
			if not _ok(visit.load_now() and visit.book.note.contains("缺字段 warmth") and visit.book.serial==1,"缺字段实档自动退回上一本"):
				return false
			print("故障注入 | ",visit.book.note," | 读回暖意 %.7f" % cell.warmth)
			_ok(absf(cell.warmth-warm_before)<.000001,"回退后暖意准确")
			var corrupt := cell.snapshot()
			corrupt.stage = 1.25
			cell.restore(corrupt)
			_ok(cell.restore_note.contains("步骤") and cell.stage==0,"阶段必须是整数，不能向下取整冒领")
			corrupt = cell.snapshot()
			corrupt.heading = [0.,0.,1.]
			cell.restore(corrupt)
			_ok(cell.restore_note.contains("推杆方向") and cell.pushing and cell.stage==0,"异常橇向不能覆盖有效进度")
	print("经 BC  往  冰梁越过上层 | ",cell.focus," | 暖意 %.4f" % cell.warmth)
	var tap := cell.station("fill")+Vector3.BACK*2.5
	if not _travel("CD") or not _point(tap):
		return false
	_settle()
	_ok(cell.warmth<threshold and not cell.cargo.visible,"进入冷窖有降温")
	if not _ok(_use("fill",true) and cell.stage==1,"实物接乳"):
		return false
	_ok(cell.cargo.visible and cell.lid.rotation.x<-.7 and visit.sound.last_cue=="fill","抬盖、冰乳和接乳声事件")
	_settle(26)
	_ok(cell.cargo.visible and cell.sash.visible and absf(cell.lid.rotation.x)<.05,"盖合与系绳")
	var milk_state := cell.snapshot()
	_ok(_use("fill",false) and cell.snapshot()==milk_state,"不重复领乳")
	_phase("访客操作 · 梁下背风路 / 制酪 / 归灯")
	if not _point(Vector3(12,-226,-4322.)) or not _travel("LD",true) or not _travel("RL",true) or not _travel("BR",true):
		return false
	if not _travel("HB",true):
		return false
	if not _point(HOME+Vector3(-2.39,0,-1.54)):
		return false
	_settle()
	if not _ok(_use("serve",true),"铜桶边制酪"):
		return false
	_ok(visit.sound.last_cue=="serve" and cell.platter.visible and not cell.sash.visible and not cell.cargo.visible and not cell.pushing,"冰乳出箱，显示雪酪，松开推杆")
	_settle(22)
	var plated := cell.snapshot()
	_ok(cell.stage==2 and is_equal_approx(cell.platter.position.y,-227.094) and cell.platter.is_visible_in_tree(),"两碗雪酪落在桌面")
	_ok(_use("serve",false) and cell.snapshot()==plated,"重复制酪不增发")
	if not _point(HOME+Vector3(2.86,0,-1.12)):
		return false
	_settle()
	var before_tea := cell.warmth
	_ok(_use("soup",true) and cell.warmth>before_tea and cell.tea>89.,"回坊热汤与暖意反馈")
	_ok(_use("soup",false) and cell.sips==1,"热汤不能连续重领")
	if not _point(HOME+Vector3(0,0,3.4)) or not _point(RETURN):
		return false
	_settle()
	if not _ok(_use("return",true) and cell.ended,"返回点写档并结束 "+visit.book.note):
		return false
	_ok(visit.book.serial==2 and not visit.use_near() and visit.book.serial==2,"不重复结束结算")
	_ok(_events.count(["fill",true])==1 and _events.count(["serve",true])==1 and _events.count(["return",true])==1,"仅一次取乳、制酪、结束")
	print("窗口输入 | E、Q、F5、F9 共 ",_key_count," 组按下、长按回声和释放 | 领乳 / 制酪 / 返回各结算一次")
	print("结束时 | ",visit.book.note," | 雪酪 ",cell.platter.visible," | 低温 %.4f | 现温 %.4f" % [coldest,cell.warmth])
	return true

func _test() -> void:
	_phase("验证入口")
	print("Godot ",Engine.get_version_info().string," | ",DisplayServer.get_name()," | 主场景 ",ProjectSettings.get_setting("application/run/main_scene"))
	var path: String = ProjectSettings.get_setting("application/run/main_scene","")
	if not _ok(path==MAIN and ResourceLoader.exists(path) and ResourceLoader.exists(ENTRY),"配置指向的主场景和模块均存在"):
		_done()
		return
	scene = load(path) as PackedScene
	if not _ok(scene!=null,"主场景读取") or not _instantiate():
		_done()
		return
	await physics_frame
	await physics_frame
	await _contract()
	await _added_boundaries()
	var finished := _walk_trip()
	if finished:
		_phase("释放旧实例，重新加载")
		var end_state := cell.snapshot()
		var old: WeakRef = weakref(visit)
		visit.queue_free()
		await process_frame
		await process_frame
		_ok(old.get_ref()==null,"旧实例已释放")
		if _instantiate():
			await physics_frame
			await physics_frame
			_ok(cell.stage==0 and cell.focus==HOME and not cell.platter.visible,"新场景无串档")
			if _ok(visit.load_now(),"新实例读回本次存档"):
				_ok(cell.stage==2 and cell.ended and cell.platter.is_visible_in_tree() and not cell.cargo.visible,"重新入坊后桌上仍有雪酪")
				_ok(cell.focus==Ground.vec(end_state.position) and absf(cell.warmth-end_state.warmth)<.000001 and absf(cell.dew-end_state.dew)<.000001,"返回位置及冷热、冷凝连续")
				_ok(cell.sled_position==Ground.vec(end_state.sled) and cell.ground.gate_open.values().count(false)==3,"冰橇停留、未擅自开口")
				_ok(cell.sips==1 and absf(cell.tea-end_state.tea)<.000001,"读回热汤时长与领取次数")
				print("重载后 | ",visit.book.note," | 桌面 ",cell.platter.visible," | 阶段 ",cell.stage," | 位置 ",cell.focus)
	else:
		_ok(false,"完整往返未结束")
	_done()

func _done() -> void:
	if is_instance_valid(visit):
		visit.queue_free()
	print("\n步进 ",samples," 次 | 走测 %.2f 米（含返程，不计作去重里程） | 物理探针 %d" % [total,ray_count])
	print("接触最大高差 %.6f 米 | 单步橇升降最大 %.5f 米 | 受阻步数 %d" % [worst_height,worst_sled,blocked_ticks])
	print("本轮墙钟 %d 毫秒 | 引擎静态内存峰值 %.2f MiB（无窗口）" % [Time.get_ticks_msec()-initial_clock,OS.get_static_memory_peak_usage()/1048576.])
	print("18_snowcell 结果 | 检查 %d | 失败 %d | %s" % [checks,failures.size(),"通过" if failures.is_empty() else "需修复"])
	quit(0 if failures.is_empty() else 1)
