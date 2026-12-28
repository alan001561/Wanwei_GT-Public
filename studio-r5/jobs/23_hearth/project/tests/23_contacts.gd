extends SceneTree

## 米制接触抽验。逐点取真实顶点和物理表面，不以屏幕投影代替支撑。
const Scene = preload("res://districts/glass_deep/23_hearth/module.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Trade = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")
const REST := [.0745,.0,.152,.771,.0,.0,.0,.001,.0,.0,.0,.286]
var r
var g
var workshop
var errors := 0
var checks := 0
var poses := 0
var samples := 0
var supports := 0
var hang := 0
var vertices := 0

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_run")

func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 16:
			print("23 接触异常　",detail)
	return ok

func _support(point: Vector3, description: String, allowed := .001) -> void:
	var hit: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.21, point+Vector3.DOWN*.22, 1))
	if _check(not hit.is_empty() and hit.normal.y > .99 and absf(hit.position.y-point.y) <= allowed, description + "　脚点 " + str(point) + "　最近面 " + str(hit.get("position"))):
		supports += 1

func _bottom(piece: MeshInstance3D) -> Vector3:
	var d := piece.mesh.get_aabb()
	return piece.global_transform * Vector3(d.get_center().x,d.position.y,d.get_center().z)

func _tool(id: int) -> void:
	var site: Dictionary = r.by_id["23_hearth_story_%02d" % id]
	var foot := Walk.vec(site.position)
	var name: String = site.title
	r.set_focus(foot)
	if not _check(workshop.active.has(id),name+" 活动部件未载入"):
		return
	var part: MeshInstance3D = workshop.active[id]
	var base: Vector3 = workshop.sites[id]
	var pts: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var before: Transform3D = part.transform
	r.interact(foot)
	_support(base,name+" 案面")
	_support(_bottom(g.keepsakes[id]),name+" 灯座")
	if g.offers.has(id):
		_support(_bottom(g.offers[id]),name+" 馈赠")
	var min_y := INF
	var first_y := INF
	var final_y := INF
	var max_y := -INF
	var hit_anvil := false
	var hit_jar := false
	var wet := false
	var overhang := false
	for step in range(101):
		if step > 0:
			r.advance(Trade.DURATION[id] * (.0101 if step == 100 else .01))
		var local: Transform3D = part.global_transform
		local.origin -= base
		var bottom := INF
		for vertex in pts:
			var p := local * vertex
			bottom = minf(bottom,p.y)
			max_y = maxf(max_y,p.y)
			if id == 3 and absf(p.x) < .685 and absf(p.z) < .405 and p.y < .7488:
				hit_anvil = true
			if id == 5 and Vector2(p.x-.8,p.z+.07).length() < .41 and p.y < .9698:
				hit_jar = true
			if step == 100 and id == 5 and (absf(p.x) > 1.7525 or absf(p.z) > .738):
				overhang = true
			if id == 2 and p.y < .147:
				wet = true
		if step == 0:
			first_y = bottom
		if step == 100:
			final_y = bottom
		min_y = minf(min_y, bottom)
		vertices += pts.size()
		poses += 1
	_check(not hit_anvil and not hit_jar and not wet and min_y >= -.0002 and max_y < 2.1, name+" 运动穿案、铜印、坛口或水面")
	_check(not part.transform.is_equal_approx(before) and not workshop.running.has(id),name+" 未落定")
	if id != 1 and id != 4:
		_check(absf(final_y - float(REST[id])) <= .001, name + " 未落在目标支撑上")
	if id == 5:
		_check(absf(first_y-.97) <= .001, name+" 初始穿入坛口")
		_check(not overhang, name+" 红签超出桌沿")
	if id == 1:
		_check(part.global_position.distance_to(base+Vector3.UP*1.05) <= .001 and min_y > .06, name+" 秤梁脱轴")
	if id == 4:
		_check(part.global_position.distance_to(base+Vector3(.41,1.51,0)) <= .001 and min_y > .03, name+" 风铃脱绳")
	var after: Transform3D = part.transform
	r.restore(r.snapshot())
	_check(part.transform.is_equal_approx(after) and not workshop.running.has(id), name + " 重载偏移")
	print("23 案具　%02d %s　距案初末 %.4f / %.4f　全程最低 %.4f　最高 %.4f 米" % [id, name, first_y, final_y, min_y, max_y])

func _cords() -> void:
	# 对照已装入的城建网格，在每个灯钩正上方打垂直射线，求最近的索面。
	var cable := PackedVector3Array()
	for index in g.scenery:
		var group: Dictionary = r.atlas.groups[index]
		if group.kind != "city" or float(group.hi[2]) < 127 or float(group.lo[2]) > 127:
			continue
		var obj: MeshInstance3D = g.scenery[index]
		var surface := obj.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		for j in range(0, idx.size(), 3):
			var p := v[idx[j]]
			if absf(p.z-127.0)<.04 and absf(p.y+223.7)<.3 and absf(p.x+32) < 5:
				for k in range(3):
					cable.append(obj.global_transform*v[idx[j+k]])
	var hooks := []
	for lamp in g.returns:
		var d: AABB = lamp.mesh.get_aabb()
		var top: Vector3 = lamp.global_transform * Vector3(0,d.end.y,0)
		var gap := INF
		for j in range(0, cable.size(), 3):
			var hit = Geometry3D.segment_intersects_triangle(top+Vector3.UP*.12, top+Vector3.DOWN*.12,cable[j],cable[j+1],cable[j+2])
			if hit != null:
				gap = minf(gap,absf(hit.y-top.y))
		if _check(gap <= .016, "灯钩未落在实体索内 " + str(top)):
			hang += 1
		for other in hooks:
			_check(absf(top.x-other.x) >= d.size.x, "回灯重叠")
		hooks.append(top)
	print("23 回灯　吊点与十段灯索的实物网格相交 ",hang,"/8　各灯互不重叠")

func _run() -> void:
	r = Scene.instantiate()
	r.low = true
	r.replay_lock = true
	root.add_child(r)
	g = r.gallery
	workshop = g.workshop
	await physics_frame
	await physics_frame
	_cords()
	for i in range(g.samples.size()):
		_support(_bottom(g.samples[i]), "食材 %d" % i)
		samples += 1
	_support(g.home,"留菜案")
	for i in range(12):
		_tool(i)
	for seat in r.atlas.seats:
		_support(Walk.vec(seat.position),"凳面",.0031)
		_support(Walk.vec(seat.serving)-Vector3.UP*.03,"桌面")
	_check(g.bad_groups.is_empty() and samples == 8 and poses == 1212 and supports == 105 and hang == 8,"接触抽验数量不足")
	print("23 接触结果　活动姿态 %d　取样顶点 %d　支撑命中 %d　挂灯 %d　检查 %d　异常 %d　未接外部人物" % [poses,vertices,supports,hang,checks,errors])
	r.queue_free()
	await process_frame
	quit(0 if errors == 0 else 1)
