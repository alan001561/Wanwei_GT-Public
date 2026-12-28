extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/11_lagoon/module.tscn")
const Module := preload("res://districts/glass_tide/modules/11_lagoon/lagoon_module.gd")
const Festival := preload("res://districts/glass_tide/modules/11_lagoon/festival/landmark.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var bay: Module
var space: PhysicsDirectSpaceState3D
var capsule := PhysicsShapeQueryParameters3D.new()
var report := {}
var findings := {}
var bed := PackedVector3Array()
var views := preload("views.gd").new()
var moors: Array[Vector3] = []

# 旁听原母件生成的杆件（无改参），再与实例化后的网格/物理空间交叉核对。
class Witness extends "res://districts/glass_tide/modules/11_lagoon/weave.gd":
	var ends: Array[Dictionary] = []
	func rod(a: Vector3, b: Vector3, r: float, end: float, base: Color, tip: Color, sides := 6) -> void:
		var start := vertices.size()
		super.rod(a,b,r,end,base,tip,sides)
		if minf(a.y,b.y) < -0.8:
			var ring := PackedVector3Array()
			for j in sides:
				ring.push_back(vertices[start+j*4+(0 if a.y < b.y else 2)])
			ends.append({"end":a if a.y < b.y else b,"ring":ring,"radius":r,"upper":maxf(a.y,b.y)})

func _initialize() -> void:
	run.call_deferred()

func note(ok: bool, key: String, where: Variant = "") -> void:
	if ok:
		return
	if not findings.has(key):
		findings[key] = {"count":0,"first":str(where)}
	findings[key].count += 1

func seabed(p: Vector3) -> float:
	var x := (p.x+768)/8.0
	var z := (p.z-9728)/8.0
	var i := (floori(z)*64+floori(x))*4
	var s := x-floorf(x)
	var t := z-floorf(z)
	if t<=s:
		return bed[i].y*(1-s)+bed[i+1].y*(s-t)+bed[i+2].y*t
	return bed[i].y*(1-t)+bed[i+3].y*(t-s)+bed[i+2].y*s

func verify_ends(label: String, ends: Array, expected: int) -> void:
	var worst := -INF
	var worst_at := Vector3.ZERO
	var hanging := 0
	var deepest := 0.0
	for e in ends:
		var gap := -INF
		for p: Vector3 in e.ring:
			gap = maxf(gap,p.y-seabed(p))
		if gap>0.002:
			hanging += 1
			note(false,label+"离床",e.end)
		if gap>worst:
			worst = gap
			worst_at = e.end
		deepest = maxf(deepest,-gap)
	note(ends.size()==expected,label+"数量",ends.size())
	report[label] = {"总数":ends.size(),"离床":hanging,"最大有符号间距米":worst if ends.size() else null,"最大埋入米":deepest,"最差端":str(worst_at)}

func contact() -> void:
	bed = bay.get_node("浅滩与海床").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var test := Module.new()
	for node in [test._solid,test._detail,test._tide]:
		test.add_child(node)
	var art := Module.Art.new()
	var fixed := Witness.new()
	var roots := Witness.new()
	var tips := Witness.new()
	art.timber = fixed
	art.garden = roots
	art.veins = tips
	test._village(art)
	test._landscape(art)
	var fixed_feet := fixed.ends.filter(func(e): return e.upper>-0.5 and e.end.y< -2.0)
	for e in fixed_feet:
		if is_equal_approx(e.radius,0.19*1.13):
			moors.append(Vector3(e.end.x,0,e.end.z))
	verify_ends("承重与系缆桩",fixed_feet.filter(func(e):return e.upper<1 and absf(e.end.z-9949.82)>0.01),art.rail_posts.size()+12*6+12)
	verify_ends("泊位导桩",fixed_feet.filter(func(e):return absf(e.end.z-9949.82)<0.01),4)
	verify_ends("潮尺",fixed_feet.filter(func(e):return e.upper>=1),3)
	verify_ends("根林主干",roots.ends.filter(func(e):return is_equal_approx(e.radius,0.74)),12)
	verify_ends("拱根",roots.ends.filter(func(e):return is_equal_approx(e.radius,0.25)),72)
	verify_ends("须根",tips.ends.filter(func(e):return is_equal_approx(e.radius,0.14)),72)
	report["栏柱"] = art.rail_posts.size()
	test.free()

func boats() -> void:
	var arrays: Array = bay.get_node("潮面/浮屋船舫与浮环").mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for x in [-422,-380]:
		var center := Vector3(x,-0.32,9948)
		var edges := {}
		var cover := 0.0
		for k in range(0,ids.size(),3):
			var a := v[ids[k]]
			var b := v[ids[k+1]]
			var c := v[ids[k+2]]
			if absf(a.z-9948)>1.1 or absf(a.x-x)>4.2:
				continue
			for pair in [[a,b],[b,c],[c,a]]:
				var p: Vector3 = pair[0]
				var q: Vector3 = pair[1]
				if absf(p.y+0.32)>0.002 or absf(q.y+0.32)>0.002:
					continue
				var r := (p-center)/Vector3(4.2,1,1)
				var t := (q-center)/Vector3(4.2,1,1)
				if absf(r.length()-0.38)<0.002 and absf(t.length()-0.38)<0.002:
					var mid := ((r+t)*100).round()
					edges[mid] = edges.get(mid,0)+1
			if maxf(a.y,maxf(b.y,c.y))< -0.317:
				cover += absf((b-a).cross(c-a).y)*0.5
		var open := edges.values().filter(func(n):return n!=2).size()
		note(edges.size()==16 and open==0 and cover>1.84,"船底未闭合",x)
		report["船"+str(x)] = {"底缘":edges.size(),"开边":open,"封底投影平方米":cover}

func sweep(a: Vector3,b: Vector3) -> void:
	capsule.transform = Transform3D(Basis.IDENTITY,a+U*0.94)
	capsule.motion = Vector3.ZERO
	note(space.intersect_shape(capsule,1).is_empty(),"转身起步重叠",a)
	capsule.motion = b-a
	var travel := space.cast_motion(capsule)
	note(travel[0]>0.999,"转身扫掠",a.lerp(b,travel[0]))
	report["弯道双向扫掠"] += 1

func turns() -> void:
	report["弯道双向扫掠"] = 0
	report["弯道落脚"] = 0
	for route in Module.PATHS.data.routes.slice(1):
		for i in range(1,route.points.size()-1):
			var pivot := bay._point(route.points[i])
			# 整圈包络覆盖两条错身线、180 度折返和脚掌越过中心线的过渡。
			for radius: float in [0.625,0.745,1.075]:
				var last := pivot+X*radius
				for j in range(1,65):
					var p := pivot+X.rotated(U,TAU*j/64)*radius
					var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+U*0.12,p-U*0.12))
					var h := bay.floor_height(p)
					var valid := not ray.is_empty() and absf(h-p.y)<0.04 and absf(h-ray.position.y)<0.007
					note(valid,"转身外肩缺板" if radius>0.75 else "转身缺落脚",p)
					report["弯道落脚"] += 1
					if radius<0.75:
						sweep(last,p)
						sweep(p,last)
					last = p

func sightlines() -> void:
	views.build(bay)
	note(views.surfaces.size()>=8,"实网格视线构建",views.surfaces.size())
	report["同机位首个实体"] = {}
	for key in views.SHOTS:
		var shot: Array = views.SHOTS[key]
		report["同机位首个实体"][key] = views.trace(shot[0],shot[1])
		if key=="莲蕊潮尺":
			var first_hit: Dictionary = report["同机位首个实体"][key]
			note(absf(bay.floor_height(shot[0])+1.625-shot[0].y)<0.012 and not bay.blocked(shot[0]),"潮尺镜位不可站")
			note(not first_hit.is_empty() and first_hit["构件"]=="舷窗与水标" and first_hit["距终点"]<0.13,"潮尺读数受挡或未装",first_hit)
	var attempts := 0
	var obstructed := {}
	for route in Module.PATHS.data.routes:
		for j in range(1,route.points.size()):
			var a := bay._point(route.points[j-1])
			var b := bay._point(route.points[j])
			var side := U.cross(b-a).normalized()
			for s: float in [-0.625,0.625]:
				for h: float in [0.44,0.93,1.54,1.77]:
					for edge: float in [-0.399,0.0,0.399]:
						var offset := side*(s+edge)+U*h
						var hit := views.trace(a+offset,b+offset)
						attempts += 1
						if not hit.is_empty():
							var k := str(hit["构件"])
							if not obstructed.has(k):
								obstructed[k] = []
							if obstructed[k].size()<6:
								obstructed[k].append(hit["点"])
							note(false,"走廊穿件："+k,hit["点"])
	report["双人沿程穿线"] = {"线数":attempts,"命中位置示例":obstructed}
	var cameras := 0
	var cuts := 0
	var first := 3.5
	var sample := {}
	for route in Module.PATHS.data.routes.slice(1):
		for i in range(1,route.points.size()-1):
			var pivot := bay._point(route.points[i])
			var head := pivot+U*1.55
			for j in 48:
				var orbit := head+U*0.81+X.rotated(U,j*TAU/48)*3.4
				var hit := views.trace(head,orbit)
				cameras += 1
				if not hit.is_empty():
					cuts += 1
					print("CAMERA ",pivot," ",hit)
					if hit["距起点"]<first:
						sample = hit
						first = hit["距起点"]
					note(hit["距起点"]>1.32,"转身贴脸遮挡",hit)
	report["根弯周视"] = {"总线":cameras,"需缩臂":cuts,"最邻近":sample}
	note(cuts==0,"三人称弯道周视阻挡",cuts)

func wood_check() -> void:
	var planks: MeshInstance3D = bay.get_node("栈道与瓦作")
	var fields: Array = planks.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = fields[Mesh.ARRAY_VERTEX]
	var marked := 0
	var closed_boards := 0
	if fields[Mesh.ARRAY_TEX_UV]!=null and fields[Mesh.ARRAY_TEX_UV2]!=null:
		var metric: PackedVector2Array = fields[Mesh.ARRAY_TEX_UV]
		var local: PackedVector2Array = fields[Mesh.ARRAY_TEX_UV2]
		note(metric.size()==v.size() and local.size()==v.size(),"UV通道缺失")
		for i in local.size():
			if local[i]==Vector2.ONE:
				if marked%6==0 and i+21<v.size():
					var corners := {}
					var lines := {}
					for f in 6:
						var index := i-2+4*f
						for k in 4:
							var a := v[index+k]
							var b := v[index+(k+1)%4]
							corners[a] = true
							if not lines.has(a):
								lines[a] = {}
							lines[a][b] = true
					var paired := corners.size()==8
					for a in lines:
						paired = paired and lines[a].size()==3
						for b in lines[a]:
							paired = paired and lines.has(b) and lines[b].has(a)
					if paired:
						closed_boards += 1
					note(paired,"板边未成对",v[i])
				marked += 1
				note(absf(v[i-2].distance_to(v[i-1])-metric[i].x)<0.002 and absf(v[i-2].distance_to(v[i+1])-metric[i].y)<0.002,"纹长误差",v[i])
				note(metric[i].is_finite() and metric[i].x>0.01 and metric[i].y>0.01,"无效纹向",i)
	var wood := planks.get_active_material(0)
	note(marked>1000 and wood is ShaderMaterial,"缺少湿木响应")
	note(closed_boards>0 and closed_boards*6==marked,"封板数",closed_boards)
	report["湿木"] = {"四边表面":marked,"六面闭合板":closed_boards,"材质":wood.get_class(),"原粗糙度":wood.roughness if wood is StandardMaterial3D else null}
	var enclosed := 0
	var samples := 0
	var overlap := []
	for route in Module.PATHS.data.routes.slice(1):
		for j in range(1,route.points.size()):
			var a := bay._point(route.points[j-1])
			var b := bay._point(route.points[j])
			var count := ceili(a.distance_to(b)/0.56)
			for k in [count/4,count/2,count*3/4]:
				var p := a.lerp(b,(k+0.5)/count)
				var underside := views.trace(p-U*0.218,p+U*0.026,"栈道与瓦作")
				var internal := views.trace(p-U*0.096,p-U*0.18,"栈道与瓦作")
				var depth := views.trace(p-U*0.124,p-U*0.136,"栈道与瓦作")
				var closed: bool = not depth.is_empty() and absf(p.y-depth["点"].y-0.13)<0.006
				if closed and not underside.is_empty() and absf(p.y-underside["点"].y-0.13)>=0.006:
					overlap.append({"位置":p,"下方先碰到":underside["点"],"板内向下":internal,"板底":depth["点"]})
				samples += 1
				if closed:
					enclosed += 1
				note(closed,"桥下未见板底",p)
	report["板底"] = [enclosed,samples]
	report["板底双层"] = overlap

func ring_count(v: PackedVector3Array, y: float, r: float, centers: Array[Vector3]) -> int:
	var matches := {}
	for point in v:
		if absf(point.y-y)>0.003:
			continue
		var flat := Vector3(point.x,0,point.z)
		for p in centers:
			if absf(flat.distance_to(p)-r)<0.003:
				if not matches.has(p):
					matches[p] = {}
				matches[p][flat] = true
	return matches.values().filter(func(m):return m.size()>=8).size()

func mooring() -> void:
	var floats: PackedVector3Array = bay.get_node("潮面/浮屋船舫与浮环").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var berths: Array[Vector3] = []
	var fenders: Array[Vector3] = []
	for x in [-422,-380]:
		for s: float in [-1,1]:
			berths.append(Vector3(x+s*2.67,0,9949.82))
			fenders.append(Vector3(x+s*1.37,0,9949.207))
	var markers: Array[Vector3] = [Vector3(-427.5,0,9955),Vector3(-299,0,10101),Vector3(-485,0,10043)]
	var observed := [
		ring_count(floats,0.88,0.24,moors),
		ring_count(floats,0.46,0.164,berths),
		ring_count(floats,0.24,0.302,fenders),
		ring_count(floats,0.02,0.252,markers)]
	report["浮屋滑环_船环_护舷_潮环"] = observed
	note(observed==[12,4,4,3],"浮具组不齐",observed)

func berth_gaps(tide: float) -> Dictionary:
	var hull_min := INF
	var quay_min := INF
	var valid := 0
	for x in [-422,-380]:
		for s: float in [-1.0,1.0]:
			var center := Vector3(x+1.37*s,tide+0.44,9948)
			for offset: float in [0.89,1.515]:
				var between := center+Z*offset
				var left := views.trace(between,between-Z*0.17)
				var right := views.trace(between,between+Z*0.17)
				if left.is_empty() or right.is_empty():
					note(false,"缺少护舷接触面",between)
					continue
				var gap: float = left["距起点"]+right["距起点"]
				note(gap>0.004 and gap<0.15,"舷侧间隙",gap)
				if offset<1:
					hull_min = minf(hull_min,gap)
				else:
					quay_min = minf(quay_min,gap)
				valid += 1
	var samples := 0
	for route in Module.PATHS.data.routes:
		for point in route.boat_probe_points:
			for j in 17:
				var p := Vector3(point[0],tide,point[1])
				if j:
					p += X.rotated(U,TAU*j/16)*0.8
				var hit := views.trace(p-U*0.8,p+U*route.boat_clearance_m)
				note(hit.is_empty(),"航道探点实体冲突",hit)
				samples += 1
	return {"有效净距":valid,"船舷侧米":hull_min if hull_min<INF else null,
		"岸木侧米":quay_min if quay_min<INF else null,"航道穿线":samples}

func states() -> void:
	var wood := bay.get_node("栈道与瓦作").get_active_material(0) as ShaderMaterial
	var summary := {}
	for t: float in [-0.35,0,0.45]:
		bay.set_tide(t)
		summary[str(t)] = berth_gaps(t)
		for low in [true,false]:
			bay.set_low_detail(low)
			for night: float in [0.0,1.0]:
				bay.set_night(night)
				for shared in [true,false]:
					bay.use_shared_ocean(shared)
					note(bay.get_node("潮面/浅海潟湖").visible!=shared,"共享水面重叠")
					note(is_equal_approx(bay.get_node("潮面/浮屋船舫与浮环").global_position.y,t),"浮具不同潮")
					note(is_zero_approx(bay.get_node("栈道与瓦作").global_position.y),"固定木构移动")
					if wood:
						note(is_equal_approx(wood.get_shader_parameter("tide_height"),t) and is_equal_approx(wood.get_shader_parameter("night"),night) and wood.get_shader_parameter("fine")!=low,"湿木状态",t)
	report["三潮船岸"] = summary
	bay.set_night(0)

func count_visible() -> Dictionary:
	var surfaces := 0
	var triangles := 0
	for node: MeshInstance3D in bay.find_children("*","MeshInstance3D",true,false):
		if node.is_visible_in_tree():
			surfaces += node.mesh.get_surface_count()
			for i in node.mesh.get_surface_count():
				triangles += node.mesh.surface_get_array_index_len(i)/3
	return {"表面":surfaces,"三角面":triangles}

func restore_state() -> void:
	var regular := count_visible()
	bay.set_focus(Vector3.ZERO)
	var distant := count_visible()
	bay.set_low_detail(true)
	bay.set_focus(Vector3(-300,2.5,10104))
	var low := count_visible()
	report["可见批次非真实绘制次数"] = {"近档":regular,"远景":distant,"低档":low}
	note(distant==low and low["三角面"]<regular["三角面"],"分档未隐藏")
	var route: String = Module.PATHS.data.routes[1].id
	note(not bay.route_diagnostic(route,-0.01).ok and not bay.route_diagnostic(route,0.58).ok,"非法输入被放行")
	bay.set_tide(4.1)
	bay.set_night(1.8)
	bay.use_shared_ocean(true)
	var valid := bay.route_diagnostic(route)
	note(valid.ok and is_equal_approx(valid.min_freeboard_m,0.5),"负例后重试")
	var snapshot := {"water":bay.tide_level(),"night":bay._night,"low":bay._low_detail,"shared":bay._shared_ocean}
	var state := FileAccess.open("res://test_state.json",FileAccess.WRITE)
	state.store_string(JSON.stringify(snapshot))
	state.close()
	views.surfaces.clear()
	await process_frame
	bay.free()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://test_state.json"))
	bay = Scene.instantiate()
	bay.set_low_detail(saved.low)
	bay.set_tide(saved.water)
	bay.set_night(saved.night)
	bay.use_shared_ocean(saved.shared)
	root.add_child(bay)
	await physics_frame
	await physics_frame
	note(valid==bay.route_diagnostic(route) and bay.anchors().size()==17,"重载诊断变化")
	note(not bay.get_node("潮面/浅海潟湖").visible and not bay.get_node("近景").visible and bay._night==1.0,"重载分档昼夜")
	bay.set_low_detail(false)
	bay.use_shared_ocean(false)
	bay.set_focus(Module.FOCUS)
	note(regular==count_visible(),"恢复后批次变化")
	report["隔离重载"] = snapshot

func run() -> void:
	bay = Scene.instantiate()
	bay.set_tide(0.45)
	root.add_child(bay)
	await physics_frame
	await physics_frame
	space = bay.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.8
	capsule.shape = shape
	contact()
	boats()
	turns()
	sightlines()
	wood_check()
	mooring()
	states()
	await restore_state()
	report["发现"] = findings
	report["阶段"] = OS.get_cmdline_user_args()[0]
	var file := FileAccess.open("res://measured.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("R5_DONE ",JSON.stringify(report))
	quit(0 if findings.is_empty() or report["阶段"]=="Before" else 1)
