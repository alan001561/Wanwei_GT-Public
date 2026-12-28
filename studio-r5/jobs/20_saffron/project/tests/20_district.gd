extends "res://tests/verify.gd"
## 独立的全区复测。所有路程由主场景的同一个胶囊跨步，从不重设角色位置。
const MILEAGE = preload("20_mileage.gd")
const MARKET = preload("20_market_trial.gd")
const ROADS = preload("20_road_trial.gd")
var mileage := MILEAGE.new()
var route_samples := 0
var max_cache := 0
var min_cache := 2147483647
var _last_focus := Vector3.INF
var crossed := {}

func _near() -> void:
	area.set_focus(demo.feet.position)
	demo.refresh()
	max_cache = maxi(max_cache,area.cached_bytes)
	min_cache = mini(min_cache,area.cached_bytes)
	_last_focus = demo.feet.position

func _drive(label: String,points: Array,catalog: bool=false,guide: bool=false) -> bool:
	if not check(points.size()>1 and demo.feet.position.distance_to(points[0])<.025,"连续起点 "+label):
		print("断点 · ",demo.feet.position-area.ORIGIN," 应到 ",points[0]-area.ORIGIN)
		return false
	for i in range(1,points.size()):
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		var start: float = demo.feet.travelled
		var n := maxi(1,ceili(a.distance_to(b)/4.7))
		for j in n:
			var segment := [a.lerp(b,j/float(n)),a.lerp(b,(j+1)/float(n))]
			if not walk.line(label,segment,false,.225,true):
				check(false,label+" 第 %d 段实走失败" % i)
				print("行走诊断 · ",walk.failures.back())
				return false
			if _last_focus.distance_to(demo.feet.position)>9.1:
				area.set_focus(demo.feet.position)
				_last_focus = demo.feet.position
				max_cache = maxi(max_cache,area.cached_bytes)
				min_cache = mini(min_cache,area.cached_bytes)
			if guide:
				demo.nav.update(demo.feet.position)
				route_samples += 1
				if demo.nav.next.distance_to(demo.feet.position)>7.6 or demo.nav.label.begins_with("回接"):
					print("指路诊断 · ",label," 第 ",i," 段 ",demo.feet.position-area.ORIGIN," 指向 ",demo.nav.next-area.ORIGIN)
					return check(false,"沿回路步进时引导断开")
		if catalog:
			mileage.add(a,b,demo.feet.travelled-start)
	_near()
	return check(demo.feet.position.distance_to(points[-1])<.034,"连续终点 "+label)

func _loop(index: int) -> bool:
	var trails = demo.nav.trails
	var title: String = trails.NAMES[index]
	var initial: float = demo.feet.travelled
	tap(KEY_M)
	tap(KEY_F)
	if not check(demo.menu=="map" and trails.selected==index and demo.big_map==(index!=3),"实际行图选线 "+title):
		return false
	var announced: float = demo.nav.length
	tap(KEY_ESCAPE)
	for key in trails.ORDER[index]:
		if not _drive(title+"/"+key,trails.leg(key),true,true):
			return false
		await process_frame
	if not check(demo.feet.position.distance_to(area.ORIGIN)<.015,"回接出生坪 "+title):
		return false
	if not _drive("由坪归灯",[area.ORIGIN,area.get_node("Return").position],false,true):
		return false
	var actual: float = demo.feet.travelled-initial
	check(demo.nearby.get("kind","")=="return" and demo.nav.length<.03 and absf(actual-announced)<.6,"完整回路与行图里程相符 "+title)
	print("回路 · ",title,"  经 ",trails.ORDER[index],"  引导 %.3f 米，实走 %.3f 米，到归灯尚余 %.3f 米" % [announced,actual,demo.nav.length])
	return _drive(title+" 复位步行",[demo.feet.position,area.ORIGIN])

func _matches(vertices: PackedVector3Array,point: Vector3) -> bool:
	for p in vertices:
		if p.distance_to(point)<.0001:
			return true
	return false

func _geometry(gate: String) -> void:
	var profile: Dictionary = area.index.profiles[gate]
	var edge: Vector3 = area.vec(profile.position)
	var outward: Vector3 = area.vec(profile.normal)
	var floor_vertices := PackedVector3Array()
	var skin := PackedVector3Array()
	var solid := PackedVector3Array()
	for i in area._visual:
		var g: Dictionary = area.index.groups[i]
		if not (g.name.begins_with("20_saffron_west_gate_") or g.name.begins_with("20_saffron_south_gate_")):
			continue
		var mesh: ArrayMesh = area._visual[i].mesh
		var attr := mesh.surface_get_arrays(0)
		var ps: PackedVector3Array = attr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = attr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = attr[Mesh.ARRAY_TEX_UV]
		for j in ps.size():
			var v := ps[j]-edge
			if v.length()>21.0:
				continue
			skin.append(ps[j])
			if ns[j].dot(Vector3.UP)>.99999 and absf(uv[j].x-12.0)<.001:
				floor_vertices.append(ps[j])
	for body in area._origin.get_children():
		if not body is StaticBody3D or not (body.name.begins_with("20_saffron_west_gate_") or body.name.begins_with("20_saffron_south_gate_")):
			continue
		for v in body.get_child(0).shape.get_faces():
			if v.distance_to(edge)<21:
				solid.append(v)
	for label in ["floor","at16","arch"]:
		for j in profile[label].size():
			var q: Vector3 = area.vec(profile[label][j])
			check(_matches(solid,q) and _matches(skin if label=="arch" else floor_vertices,q),"%s %s[%d] 绘制、碰撞和路面材质法线" % [gate,label,j])
	var space: PhysicsDirectSpaceState3D = demo.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.hit_back_faces = true
	var axis := Vector3.BACK if gate=="D19_20" else Vector3.RIGHT
	var good := 0
	for j in 17:
		for offset in [-5.97,-3.0,0.0,3.0,5.97]:
			var center: Vector3 = area.ORIGIN+edge-outward*maxf(j,.03)+axis*offset
			ray.from = center+Vector3.UP*.22
			ray.to = center-Vector3.UP*.19
			var hit := space.intersect_ray(ray)
			var ok: bool = not hit.is_empty() and hit.normal.y>.99999 and absf(hit.position.y-center.y)<.0001
			ray.from = center+Vector3.UP*.02
			ray.to = center+Vector3.UP*6.995
			if check(ok and space.intersect_ray(ray).is_empty(),"%s 内移 %d 米，横移 %.2f 米地面和净高" % [gate,j,offset]):
				good += 1
	print("开口 · ",gate,"  两排地坪各 5 点、拱壳 7 点核对绘制与碰撞。实测承接段地面及 6.995 米净空射线 ",good," / 85")

func _trip(gate: String,keys: Array) -> bool:
	var before: Dictionary = area.snapshot()
	var trail = demo.nav.trails
	var length_start: float = demo.feet.travelled
	var end: Vector3 = area.get_node(gate).position
	var normal: Vector3 = area.vec(area.index.profiles[gate].normal)
	for key in keys:
		if not _drive(gate+" → "+key,trail.leg(key),true):
			return false
		await physics_frame
	var stand: Vector3 = demo.feet.position
	if not check(demo.nearby.get("gate","")==gate and gate in area.active_tags() and absf(stand.distance_to(end)-11.68)<.002,gate+" 门前识别"):
		return false
	var space: PhysicsDirectSpaceState3D = demo.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(stand+Vector3.UP,end+Vector3.UP,1)
	ray.hit_back_faces = true
	var gate_hit := space.intersect_ray(ray)
	check(not gate_hit.is_empty() and absf((end-gate_hit.position).dot(normal)-10.0)<.15,gate+" 实体位于内侧十米")
	tap()
	tap(KEY_ESCAPE)
	check(demo.menu.is_empty() and area.snapshot()==before,gate+" 关口放弃只收起提示")
	area.set_gate_open(gate,true)
	await physics_frame
	await physics_frame
	demo.refresh()
	check(demo.nearby.is_empty() and gate not in area.active_tags() and space.intersect_ray(ray).is_empty(),gate+" 开门同步撤去实物、拦杆和终点交互")
	_geometry(gate)
	var limit := end-normal*.375
	if not _drive(gate+" 开门至内沿",[stand,limit]):
		return false
	check(area.floor_height(end+normal*.01)==-INF and area.blocked(end+normal*.01),gate+" 不越本区")
	check(not demo.feet.walk_step(Vector2(normal.x,normal.z)*.40) and demo.feet.position.distance_to(limit)<.001,gate+" 跨边界尝试不改变落脚点")
	var outbound: float = demo.feet.travelled-length_start
	if not _drive(gate+" 返回门前",[limit,stand]):
		return false
	area.set_gate_open(gate,false)
	await physics_frame
	await physics_frame
	demo.refresh()
	check(demo.nearby.get("gate","")==gate and gate in area.active_tags() and not space.intersect_ray(ray).is_empty(),gate+" 关门后原位恢复")
	tap()
	tap()
	check(demo.nav.mode==1 and demo.nav.target==PREFIX+"return","关口确认返程引导 "+gate)
	var reverse_keys := keys.duplicate()
	reverse_keys.reverse()
	for key in reverse_keys:
		if not _drive(gate+" ← "+key,trail.leg("-"+key),true):
			return false
		await physics_frame
	var back: float = demo.feet.travelled-length_start-outbound
	check(demo.feet.position.distance_to(area.ORIGIN)<.002 and absf(outbound-back)<.05 and before==area.snapshot(),gate+" 从出生点抵达内沿双向闭合，无货损")
	print("关口 · ",gate,"  出生坪到内沿 %.3f 米，原路返坪 %.3f 米。内沿距界 0.375 米，开闭各一次" % [outbound,back])
	return true

func _district_routes() -> bool:
	mileage.setup(area)
	var before: Dictionary = area.snapshot()
	for i in 4:
		if not await _loop(i):
			return false
	tap(KEY_G)
	check(demo.nav.mode==0 and demo.nav.trails.selected<0 and before==area.snapshot(),"自由回路结束，无任务前置或账本副作用")
	if not await _trip("D19_20",["west","west_wind","west_gate"]):
		return false
	if not await _trip("D20_25",["south","south_spring","south_cut","south_gate"]):
		return false
	mileage.finish()
	for key in mileage.totals:
		var lane: Dictionary = area.index.routes[key]
		var expected: float = lane.length-(16.0 if lane.gate!="" else 0.0)
		check(absf(mileage.totals[key]-expected)<.25,"双向里程覆盖整条中线 "+key)
		print("实走入账 · ",lane.title," ",key," %.3f 米" % mileage.totals[key])
	check(mileage.missing==0 and mileage.single==0 and mileage.repeated>0 and mileage.lower>=6000 and mileage.lower<=mileage.measured,"七道全部双向，按米格最保守值仍达六公里")
	check(min_cache<max_cache and area.cached_bytes>0,"远近装卸实际发生")
	print("去重 · 原始通行 ",mileage.traversals," 段，去除 ",mileage.repeated," 段，双向无向边 ",mileage.seen.size()-mileage.single," / ",mileage.catalog.size(),"。仅单向 ",mileage.single,"，缺失 ",mileage.missing)
	print("去重 · 扣除城内、会口、关前末 16 米后 %.3f 米。独立 XZ 米格最长弦保守复核 %.3f 米，%d 格" % [mileage.measured,mileage.lower,mileage.bins.size()])
	print("行图 · 实走更新 ",route_samples," 次，已装绘制数组 ",min_cache," 至 ",max_cache," 字节，不含物理、驱动和显存")
	return true

func _run() -> void:
	start_time = Time.get_ticks_msec()
	test_key = "20_region_%s_%s_%s" % [OS.get_process_id(),Time.get_unix_time_from_system(),Time.get_ticks_usec()]
	scene = load(DEMO)
	if not check(scene!=null,"独立入口可加载") or not await _open():
		await _finish()
		return
	if not await _district_routes():
		check(false,"全区连续行走未完成")
	elif not await MARKET.new().run(self):
		check(false,"市集交互、风干或存退未完成")
	elif not await ROADS.new().run(self):
		check(false,"声景或驿路复核未完成")
	if issues.is_empty():
		print("20_saffron 全区复核完成")
	await _finish()
