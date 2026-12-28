extends SceneTree

## 仅检查相机、实体视线、层高、环境与切档。无窗口不回读像素。
const Visit = preload("res://demo/23_visit.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Shots = preload("res://tests/23_shots.gd")
var visit
var r
var g
var errors := 0
var checks := 0
var angles := 0
var closest := INF
var best := 0.0
var worst_at := ""
var penetration := 0
var frames := 0
var below := 0
var lens: SphereShape3D
var geometry := {}
var nearby := []
var mesh_errors := {}
var seen_count := 0
var goal_lines := 0
var close_frames := 0
var active_trees := {}

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_run")

func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 14:
			print("23 机位异常　",detail)
	return ok

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a,b,1)
	return r.get_world_3d().direct_space_state.intersect_ray(ray)

func _skyline() -> void:
	# 只建立当前相交分块的三角查询，点积和碰撞射线不能代表无碰撞的牌楼屋檐。
	var source: Vector3 = visit.cam.position
	var goals := {
		"灶口":Vector3(-32,-182.72,-104.46),
		"汽柱中":Vector3(-32,-171,-121),
		"汽柱西":Vector3(-38.8,-164,-121),
		"汽柱东":Vector3(-25.2,-159,-121),
		"日环上沿":Vector3(-32,-138.58,-138.36),
		"日环左沿":Vector3(-50.87,-157.45,-138.36),
		"日环右沿":Vector3(-13.13,-157.45,-138.36)}
	var hits := {}
	var tested := 0
	for index in g.scenery:
		var obj: MeshInstance3D = g.scenery[index]
		var box := obj.get_aabb()
		var tree: TriangleMesh
		for name in goals:
			var dest: Vector3 = goals[name]
			if box.intersects_segment(source,dest) == null:
				continue
			if tree == null:
				tree = TriangleMesh.new()
				if not _check(tree.create_from_faces(obj.mesh.get_faces()),"无法建立网格查询"):
					break
				tested += 1
			var hit := tree.intersect_segment(source,dest)
			if hit.is_empty():
				continue
			var distance := source.distance_to(hit.position)
			if not hits.has(name) or distance < hits[name][0]:
				hits[name] = [distance,hit.position,r.atlas.groups[index].kind]
	var steam := 0
	var halo := 0
	for key in goals:
		var dir: Vector3 = source.direction_to(goals[key])
		_check((-visit.cam.basis.z).dot(dir) > cos(deg_to_rad(visit.cam.fov*.5)),key+" 在出生相机半视场之外")
		if hits.has(key):
			print("23 出生视线　",key,"　首个静态面 ",hits[key][2]," ",hits[key][1])
		else:
			if str(key).begins_with("汽柱"):
				steam += 1
			if str(key).begins_with("日环"):
				halo += 1
			print("23 出生视线　",key,"　到达参照点")
	goal_lines = goals.size()-hits.size()
	_check(steam == 3 and halo == 3 and goal_lines == 7, "出生处缺少通往灶口、蒸汽与日环的净视线")
	print("23 远望　参与三角查询 ", tested, " 片　通达蒸汽参照 ", steam, "/3　日环参照 ",halo,"/3")

func _under() -> void:
	for y in [-218.0,-208.0]:
		var line := 32.0 if y == -218.0 else -33.0
		for x in ([31,33,35] if y == -218.0 else [48,57,65,77,86]):
			for offset in [-2.15,0.0,2.15]:
				var floor_point := Vector3(x,-228,line+float(offset))
				var top := Vector3(x,y,line+float(offset))
				if not _check(is_equal_approx(r.floor_height(floor_point), -228.0) and is_equal_approx(r.floor_height(top),y), "同投影楼层 " + str(floor_point)):
					continue
				# 可见的梁也可能先于顶板被击中。另从板下半米测闭合实顶。
				var underside := _ray(top+Vector3.DOWN*1.6,top+Vector3.UP*.05)
				var low_ray := _ray(floor_point+Vector3.UP*1.7, top+Vector3.UP*.05)
				if _check(not underside.is_empty() and not low_ray.is_empty() and absf(underside.position.y - (y-1.08)) < .005 and underside.normal.y < -.99, "下层顶板不连续 "+str(top)):
					below += 1
	print("23 下层　两个交叠楼层实顶 ",below,"/24　渲染漏光待验")

func _clear(point: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = lens
	query.transform = Transform3D(Basis.IDENTITY, point)
	query.collision_mask = 1
	query.margin = .001
	return r.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _shots() -> void:
	var poses := Shots.frames(r.atlas)
	for shot in poses:
		var tag := str(shot[1])
		if not _check(Shots.stage(visit, shot[0]), tag + " 准备实物失败"):
			continue
		var initial: Dictionary = r.snapshot()
		var counts := []
		var matrix := Transform3D.IDENTITY
		for low in [true,false]:
			var brightness := []
			for amount in [0.0,1.0]:
				Shots.apply(visit,shot,low,amount)
				if matrix == Transform3D.IDENTITY:
					matrix = visit.cam.transform
				var lit := 0
				for light in g.lights:
					if light.visible:
						lit += 1
				_check(visit.cam.transform == matrix and not visit.cam.is_position_behind(shot[3]) and _clear(shot[2]), tag+" 镜头变动或者与碰撞面相交")
				_check(g.amount == amount and g.low == low and g.surface.get_shader_parameter("night") == amount and g.porcelain.get_shader_parameter("simple") == low, tag+" 材质未随档位或明暗切换")
				_check(lit <= (2 if low else 5) and visit.cam.far == (484 if low else 738) and not g.scenery.is_empty() and g.bad_groups.is_empty() and r.snapshot() == initial, tag+" 切档改变交互状态、场景或灯具预算")
				brightness.append(visit.get_node("Key").light_energy)
				frames += 1
			_check(brightness[0] > brightness[1],tag+" 明暗光照相同")
			counts.append(g.scenery.size())
		print("23 固定机位　%s　低高档驻留 %d / %d　各切明暗" % [tag,counts[0],counts[1]])
	_check(poses.size() == 13 and frames == 52, "固定机位不足")

func _register(item: MeshInstance3D, where: Vector3, kind: String) -> void:
	if item.mesh == null or not item.is_visible_in_tree():
		return
	var box := item.global_transform * item.mesh.get_aabb()
	if where.distance_squared_to(where.clamp(box.position,box.end)) > 42:
		return
	var rid := item.mesh.get_instance_id()
	if not geometry.has(rid):
		var tree := TriangleMesh.new()
		if not _check(tree.create_from_faces(item.mesh.get_faces()), "网格相交结构 " + kind):
			return
		geometry[rid] = tree
	active_trees[rid] = true
	nearby.append([geometry[rid],item.global_transform.affine_inverse(),kind,box,item if kind=="trade" else null])

func _nearby(where: Vector3) -> void:
	nearby.clear()
	active_trees.clear()
	for index in g.scenery:
		var item: MeshInstance3D = g.scenery[index]
		_register(item,where,str(r.atlas.groups[index].kind))
		for part in item.get_children():
			if part is MeshInstance3D:
				_register(part,where,"trade")
	for item in g.samples + g.keepsakes + g.returns + [g.serving,g.gift]:
		_register(item,where,"object")
	for rid in geometry.keys():
		if not active_trees.has(rid):
			geometry.erase(rid)

func _trace(a: Vector3, b: Vector3, name: String) -> void:
	seen_count += 1
	for entry in nearby:
		if is_instance_valid(entry[4]):
			entry[1] = entry[4].global_transform.affine_inverse()
			entry[3] = entry[4].global_transform * entry[4].mesh.get_aabb()
		if entry[3].intersects_segment(a,b) == null:
			continue
		var result: Dictionary = entry[0].intersect_segment(entry[1]*a,entry[1]*b)
		if not result.is_empty():
			var key := name + " " + str(entry[2])
			if not mesh_errors.has(key) and mesh_errors.size() < 20:
				print("23 可见面遮挡　",key,"　",entry[1].affine_inverse()*result.position,"　镜头 ",b)
			mesh_errors[key] = int(mesh_errors.get(key,0))+1
			break

func _closeups() -> void:
	r.new_visit()
	for house in r.atlas.buildings:
		if not house.inside:
			continue
		visit.p = Walk.vec(house.desk)
		visit._set_pose()
		visit.yaw = 0
		visit.pitch = .096
		visit.aim_weight = 0
		visit.reading_time = 0
		visit._camera(.016,true)
		visit.command("act")
		_nearby(visit.p + Vector3.UP)
		var minimum := INF
		for i in range(96):
			visit._physics_process(1.0/60)
			_trace(visit.aim,visit.cam.position,house.name+"动作中")
			minimum = minf(minimum,visit.distance)
			close_frames += 1
		_check(minimum > 1.15 and visit.aim_weight > .99, house.name+" 近看时与器具重合，镜距 " + str(minimum))
	visit.reading_time = 0
	visit.aim_weight = 0
	visit.reading = -1
	print("23 十二处近看　逐帧追踪 ",close_frames," 次")

func _orbit(point: Vector3, name: String) -> void:
	visit.p = point
	visit._set_pose()
	_nearby(visit.socket.position+Vector3.UP)
	visit.reading_time = 0
	visit.aim_weight = 0
	for pitch in [-.42, .08, .57, 1.16]:
		visit.pitch = pitch
		for angle in range(24):
			visit.yaw = angle * TAU / 24.0
			visit._camera(.016, true)
			var end: Vector3 = visit.cam.position
			var hit := _ray(visit.aim,end)
			_trace(visit.aim,end,name)
			if not hit.is_empty() or not _clear(end):
				penetration += 1
				_check(false,"%s　俯仰 %.2f　转角 %d　镜头 %s　射线 %s" % [name,pitch,angle*15,end,hit.get("position")])
			if visit.distance < closest:
				closest = visit.distance
				worst_at = "%s　俯仰 %.2f　转角 %d" % [name,pitch,angle*15]
			best = maxf(best,visit.distance)
			angles += 1

func _corners(low: bool) -> void:
	r.new_visit()
	r.set_low_detail(low)
	var before := angles
	for house in r.atlas.buildings:
		if house.inside:
			_orbit(Walk.vec(house.approach), house.name+"门槛")
			_orbit(Walk.vec(house.desk),house.name+"案前")
	for point in [visit.START,visit.RETURN,Vector3(33,-228,32),Vector3(65,-228,-33),Walk.vec(r.meal_at.position)]:
		_orbit(point, str(point))
	for i in range(32):
		var foot := Walk.vec(r.atlas.seats[i].approach)
		var result: Dictionary = r.interact(foot)
		if _check(result.changed and r.snapshot().seat == i, "未能就座 " + str(i)):
			_orbit(foot,"席位 "+str(i))
		r.leave_seat()
	_check(angles-before == 5856 and penetration == 0, "转身数或镜头接触")
	print("23 转身分档　", "低" if low else "高", "　完成 ",angles-before," 角度")

func _summary() -> void:
	var occluded := 0
	for count in mesh_errors.values():
		occluded += count
	print("23 实体检查　高低档近景含器具、灯、梁、锅沿　追踪 ",seen_count,"　交点 ", occluded)
	print("23 镜头修正　使用细节面缩距 ",visit.lens.clipped," 次　近景查询树上限实测 ",visit.lens.peak)
	_check(seen_count == angles+close_frames and close_frames == 2304 and mesh_errors.is_empty(), "实物遮住镜头")
	print("23 转身　",angles," 个角度　镜头与物理面相交 ",penetration,"　镜距 %.3f 至 %.3f 米　最近位置 " % [closest,best],worst_at)

func _run() -> void:
	visit = Visit.instantiate()
	visit.get_node("H23_Wanzao").low = true
	root.add_child(visit)
	visit.set_physics_process(false)
	r = visit.region
	g = r.gallery
	lens = SphereShape3D.new()
	lens.radius = .105
	await physics_frame
	await physics_frame
	if _check(r.initialized and visit.test_mode and visit.cam.current,"无窗口演示未就绪"):
		_skyline()
		_under()
		_shots()
		for low in [true,false]:
			r.set_low_detail(low)
			_closeups()
			_corners(low)
		_summary()
	_check(visit.slot.active == "" and visit.slot.serial == -1 and below == 24 and frames == 52 and angles == 11712 and goal_lines == 7, "测试中写档或者检查未完成")
	print("23 机位结果　检查 %d　异常 %d　静态内存峰值 %.1f MiB　无像素、角色或帧率结论" % [checks,errors,OS.get_static_memory_peak_usage()/1048576.0])
	visit.queue_free()
	await process_frame
	quit(0 if errors == 0 else 1)
