extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/11_lagoon/module.tscn")
const Module := preload("res://districts/glass_tide/modules/11_lagoon/lagoon_module.gd")
const Zones := preload("res://districts/glass_tide/modules/11_lagoon/data/build_zones.json")
const U := Vector3.UP
const DEPTH := [[2.945,6.170,5.597],[3.295,6.520,5.947],[3.745,6.970,6.397]]
var bay: Module
var space: PhysicsDirectSpaceState3D
var capsule := PhysicsShapeQueryParameters3D.new()
var failures := {}
var samples := 0
var sweeps := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok and not failures.has(reason):
		failures[reason] = true
		if failures.size() <= 32:
			printerr("FAIL ",reason)

func point(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func footprint(p: Vector3) -> void:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+U*0.08,p-U*0.08))
	check(not hit.is_empty() and absf(hit.position.y-p.y)<0.02,"缺桥面碰撞 "+str(p))
	check(absf(bay.floor_height(p)-p.y)<0.02 and not bay.blocked(p),"不可通行 "+str(p))
	samples += 1

func check_sites() -> void:
	var ids := {}
	var seats: Array[Vector3] = []
	for a in bay.anchors():
		var p: Vector3 = a.position
		check(not ids.has(a.id) and a.id.begins_with("11_lagoon"),a.id)
		ids[a.id] = true
		if a.kind == "gate":
			check(a.width_m==128 and a.gate_id.begins_with("gt_gate_"),a.id)
		elif a.kind == "water_meeting":
			check(not bay.blocked(p) and bay.floor_height(p)<-2 and p.y>0.44,a.id)
		else:
			footprint(p)
			if a.kind=="social_seat":
				for other in seats:
					check(other.distance_to(p)>2.15,"合席间距")
				seats.append(p)
	check(seats.size()>=3,"席位数")
	for zone in Zones.data.zones:
		var start: Array = zone.polygon_xz[0]
		var finish: Array = zone.polygon_xz[2]
		for x in range(start[0],finish[0]+1):
			for z in range(start[1],finish[1]+1):
				var p := Vector3(x,1.7,z)
				footprint(p)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+U*0.03,p+U*zone.clearance_m))
				check(hit.is_empty(),zone.id+" 净空 "+str(p))
				for keep in Zones.data.forbidden_overlap:
					var lo: Array = keep.polygon_xz[0]
					var hi: Array = keep.polygon_xz[2]
					check(x<lo[0] or z<lo[1] or x>hi[0] or z>hi[1],zone.id+" 压禁区")
	print("anchors=",ids.size()," seats=",seats.size()," zones=",Zones.data.zones.size())

func walk(route: Dictionary) -> void:
	for j in range(1,route.points.size()):
		var a := point(route.points[j-1])
		var b := point(route.points[j])
		var side := U.cross(b-a).normalized()*0.625
		var steps := ceili(a.distance_to(b)/1.25)
		for sign_side in [-1,1]:
			var offset: Vector3 = side*sign_side
			var start := (a if sign_side > 0 else b)+offset
			var end := (b if sign_side > 0 else a)+offset
			capsule.transform = Transform3D(Basis.IDENTITY,start+U*0.94)
			capsule.motion = Vector3.ZERO
			check(space.intersect_shape(capsule,1).is_empty(),"起步冲突 "+str(start))
			capsule.motion = end-start
			var travel := space.cast_motion(capsule)
			check(travel[0] > 0.999,"扫掠被挡 "+str(start.lerp(end,travel[0])))
			sweeps += 1
			for k in range(steps+1):
				footprint(start.lerp(end,float(k)/steps))

func run() -> void:
	bay = Scene.instantiate()
	bay.set_low_detail(true)
	bay.set_tide(1)
	bay.set_night(1)
	root.add_child(bay)
	await physics_frame
	await physics_frame
	space = bay.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.8
	capsule.shape = shape
	check(not bay.get_node("近景").visible and is_equal_approx(bay.tide_level(),0.45),"入树前状态")
	var routes: Array = Module.PATHS.data.routes
	check(routes[0].points.front()==routes[0].points.back(),"安居未闭环")
	check(routes[0].points.has(routes[1].points.front()) and routes[1].points.back()==routes[2].points.front() and routes[0].points.has(routes[2].points.back()),"根林返村连接")
	for low in [false,true]:
		bay.set_low_detail(low)
		for i in 3:
			var h: float = [-0.35,0.0,0.45][i]
			bay.set_tide(h)
			check(is_equal_approx(bay.get_node("潮面/碎金灯影").global_position.y,h),"灯影潮高")
			check(is_equal_approx(bay.get_node("潮面/浮屋船舫与浮环").global_position.y,h),"浮屋潮高")
			check(is_zero_approx(bay.get_node("淡水泉眼").global_position.y),"淡水塘随潮")
			for j in 3:
				var data := bay.route_diagnostic(routes[j].id)
				check(data.ok and data.low_detail==low,"通行 "+routes[j].id)
				check(absf(data.min_boat_depth_m-DEPTH[i][j])<0.00051,"原诊断深度 "+str(data))
				check(data.min_freeboard_m>=0.499,"漫桥 "+routes[j].id)
				walk(routes[j])
			for spur in Module.PATHS.data.spurs:
				walk(spur)
	check(bay.blocked(Vector3(-560,0,10040)) and not bay.blocked(Vector3(-430,0,10000)),"阻挡正反例")
	check(not bay.route_diagnostic("unknown").ok,"未知路线")
	check(not bay.route_diagnostic(routes[1].id,0.58).ok,"过宽角色")
	check(not bay.route_diagnostic(routes[0].id,0.45,0.35,8.0).ok,"深吃水")
	check(bay.floor_height(Vector3(-256,0,9800))==-INF and bay.boat_depth(Vector3(-500,0,10240))==-INF,"半开边界")
	check_sites()
	bay.set_night(0)
	var day := bay._stain.albedo_color
	for i in 4:
		bay.set_night(1)
		bay.set_night(0)
	check(day==bay._stain.albedo_color,"切换昼夜色漂")
	bay.set_low_detail(false)
	bay.set_focus(Vector3.ZERO)
	check(not bay.get_node("近景").visible,"远焦隐藏细部")
	bay.set_focus(Module.FOCUS)
	check(bay.get_node("近景").visible,"近焦恢复细部")
	var triangles := 0
	for node in bay.find_children("*","MeshInstance3D",true,false):
		check(node.mesh is ArrayMesh and node.get_active_material(0)!=null,"材质 "+node.name)
		triangles += node.mesh.surface_get_array_index_len(0)/3
	print("triangles=",triangles)
	print("routes=3 x tides=3 x detail=2; spurs=2; sweeps=",sweeps,"; floor rays=",samples,"; failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
