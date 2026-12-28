extends SceneTree

const Module = preload("../districts/glass_tide/modules/06_terrace/terrace_module.gd")
var scene: Module
var failures := {}
var probes := 0

func _initialize() -> void:
	call_deferred("_verify")

func _check(ok: bool, label: String, where = null) -> void:
	if not ok:
		if not failures.has(label):
			print("FAILED ",label," ",where)
		failures[label] = failures.get(label,0)+1

func _hit(p: Vector3, rise := 1.7, drop := 1.0) -> float:
	var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*rise,p-Vector3.UP*drop)
	var hit := root.world_3d.direct_space_state.intersect_ray(query)
	probes += 1
	return hit.position.y if hit else -INF

func _walk(points: Array, kind: String, radius: float) -> void:
	var distance := 0.0
	var slope := 0.0
	var worst := 0.0
	for i in points.size()-1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i+1]
		var span := a.distance_to(b)
		if kind == "safe":
			_check(b.x > a.x,"主路桥头或接坡回折",[a,b])
		if span < 0.001:
			_check(false,kind+" 重合路点",a)
			continue
		var side := (b-a).cross(Vector3.UP).normalized()
		var count := ceili(span/0.65)
		slope = maxf(slope,absf(a.y-b.y)/span)
		distance += span
		for j in count:
			for f in [-1,0,1]:
				var p: Vector3 = a.lerp(b,float(j)/count)+side*radius*f
				var floor_y := scene.floor_height(p)
				var hit := _hit(p)
				worst = maxf(worst,absf(hit-p.y))
				_check(absf(hit-floor_y) < 0.055,kind+" 碰撞与查询", [p,hit,floor_y])
				_check(absf(hit-p.y) < 0.16,kind+" 路面错层", [p,hit])
				_check(not scene.blocked(p+Vector3.UP*0.5),kind+" 路中阻挡",p)
	_check(slope < 0.34,kind+" 坡度",slope)
	print("%s %.1f m | 最大倾角 %.2f° | 路面高差 %.3f m" % [kind,distance,rad_to_deg(asin(slope)),worst])

func _verify() -> void:
	scene = load("res://districts/glass_tide/modules/06_terrace/module.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	_edges()
	var demo := preload("demo.gd").new()
	var view: Dictionary = demo._views[0]
	var eye: Vector3 = view.camera
	var aim: Vector3 = view.target
	demo._sun.free()
	demo.free()
	var sight := PhysicsRayQueryParameters3D.create(eye,aim)
	_check(root.world_3d.direct_space_state.intersect_ray(sight).is_empty(),"总览遮挡")
	print("总览 ",eye," → ",aim)
	_check(scene.position == Vector3.ZERO,"岛内原点")
	_check(scene.find_children("*","WorldEnvironment").is_empty(),"运行环境隔离")
	for path in scene.route_records():
		_walk(path.points,path.kind,path.width_m*0.30)
	_walk(scene.recovery,"溪边返程",0.53)
	var gap := INF
	for p in scene.recovery:
		if absf(p.z+10236) < 2.1 and absf(p.x+9469) < 10:
			var deck := _hit(p,9)
			gap = minf(gap,deck-0.36-_hit(p))
	_check(is_finite(gap) and gap > 2.4,"桥下净距",gap)
	print("桥下溪径净距 %.3f m" % gap)
	for p in [Vector3(-9216,32,-10240),Vector3(-9472,30,-9984),Vector3(-9728.1,40,-10240),Vector3(-9472,29,-10496.1),Vector3.ZERO]:
		_check(scene.floor_height(p)==-INF and not scene.blocked(p),"区外接口",p)
	for p in [Vector3(-9728,30,-10240),Vector3(-9472,30,-10496),Vector3(-9216.1,32,-10240),Vector3(-9472,30,-9984.1),Module.CENTER]:
		_check(is_finite(scene.floor_height(p)) and not scene.blocked(p),"区内接口",p)
		_check(is_finite(_hit(p,50,50)),"地块边缘碰撞",p)
	var ids := {}
	for marker in scene.anchors():
		_check(marker.id.begins_with("06_terrace") and marker.position.is_finite() and not ids.has(marker.id),"挂点",marker)
		ids[marker.id] = marker.position
	for path in scene.routes:
		for id in path.sequence:
			_check(ids.has(id),"缺挂点",id)
	for canal in scene.streams:
		var points: Array = canal.points
		_check(points[0].is_equal_approx(ids[canal.source_anchor]) and points[-1].is_equal_approx(ids[canal.outlet_anchor]),"水渠两端",canal.id)
		for j in points.size()-1:
			_check(points[j].y >= points[j+1].y and points[j].y > scene.floor_height(points[j]),"水位与岸线",points[j])
		print("%s %d 点 | 落差 %.2f m" % [canal.id,points.size(),points[0].y-points[-1].y])
	for field in scene.fields:
		for p in field:
			_check(scene._inside(p) and p.y >= scene._bed(p.x,p.z),"田坎边界",p)
	var gate: Vector3 = ids["06_terrace_divider_gate"]
	_check(scene.blocked(gate) and _hit(gate)>gate.y,"闸闭")
	_check(not scene.blocked(gate+Vector3.RIGHT) and _hit(gate+Vector3.RIGHT)<gate.y,"斜闸边缘可过")
	scene.set_gate(true)
	scene.set_night(1)
	scene.set_low_detail(true)
	scene.set_focus(Vector3.ZERO)
	scene.set_focus(Module.CENTER)
	await physics_frame
	_check(not scene.sparse.visible and not scene.blocked(gate) and _hit(gate)<gate.y,"开闸返回")
	_check(scene.lamps[0].light_energy > 4,"夜灯")
	_check(not scene.upper_leaves.visible and scene.land.get_node("风竹").visible,"低配保留疏叶")
	scene.set_gate(false)
	scene.set_low_detail(false)
	scene.set_night(0)
	_check(scene.blocked(gate) and scene.sparse.visible and scene.lamps[0].light_energy < 0.5,"日间恢复")
	_check(scene.upper_leaves.visible,"竹冠恢复")
	print("田坎 %d | 挂点 %d | 物理射线 %d" % [scene.fields.size(),ids.size(),probes])
	if failures.is_empty():
		print("06_terrace CHECKS PASSED")
	else:
		print(failures)
	quit(0 if failures.is_empty() else 1)

func _edges() -> void:
	var edges := {}
	var pairs := 0
	for tile in scene._read("tile_index").tiles:
		var path := ProjectSettings.globalize_path("res://").path_join("../terrain/tiles/"+tile.tile_id+"/").simplify_path()
		var data := FileAccess.get_file_as_bytes(path.path_join("height_mm.i32"))
		_check(data.size()==264196,"高程长度",tile.tile_id)
		if data.size()!=264196:
			continue
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("edges.json")).trim_prefix("\ufeff"))
		_check(meta.version==1 and meta.has_ground and meta.tile_id==tile.tile_id and meta.origin_xz_m==tile.origin_xz_m,"地块身份",tile.tile_id)
		for key in ["N","E","S","W"]:
			var edge: Dictionary = meta.edges[key]
			var h := PackedInt32Array()
			var along_x: bool = key=="S" or key=="N"
			var expected := ("H" if along_x else "V")+"%03d_%03d"%[int(tile.ix)+int(key=="E"),int(tile.iz)+int(key=="S")]
			_check(edge.order==257 and edge.edge_id==expected,"边序",edge.edge_id)
			for j in 257:
				var x := j if along_x else 256*int(key=="E")
				var z := 256*int(key=="S") if along_x else j
				var mm := data.decode_s32((x+257*z)*4)
				h.append(mm)
				var model := scene._bed(x+tile.origin_xz_m[0]-Module.CENTER.x,z+tile.origin_xz_m[1]-Module.CENTER.z)
				_check(absf(mm-model*1000)<=0.501,"高程采样",[edge.edge_id,j])
			if edges.has(expected):
				_check(edges[expected]==[h,edge],"接缝高程与摘要",expected)
				pairs += 1
			else:
				edges[expected] = [h,edge]
	_check(pairs==4 and edges.size()==12,"接缝数量")
	print("四块地表 | 共享边 %d | 每边 257 点"%pairs)
