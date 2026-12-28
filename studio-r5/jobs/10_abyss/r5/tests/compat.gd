extends "res://demo/test_abyss.gd"

const O := Vector3(9482,0,10182)
const UP_CAMERA := Vector3(0,1.42,0)
var result := {}
var evidence := ""

func vec(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func volume(p: Vector3, axes: Basis, size: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(axes,p)
	return space.intersect_shape(q,1).is_empty() and not stage.blocked(p)

func _run() -> void:
	evidence = OS.get_cmdline_user_args()[1]
	stage = Scene.instantiate()
	# 接入层可在入树前设置三项状态。
	stage.set_night(1.0)
	stage.set_low_detail(true)
	stage.set_tide_minute(96)
	root.add_child(stage)
	await physics_frame
	await physics_frame
	space = stage.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.height = 1.8
	cap.radius = 0.42
	body_query.shape = cap
	check(stage.get_node("Channel").position.y > 0.479,"入树前高潮")
	_contract()
	_reenter()
	_spaces()
	_inlays()
	_cameras()
	_links()
	result["异常"] = fails
	var out := FileAccess.open(evidence.path_join("compat.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(result,"\t"))
	out.close()
	print("兼容复验完成 ",result)
	quit(0 if fails.is_empty() else 1)

func _contract() -> void:
	for key in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors"]:
		check(stage.has_method(key),"接口缺失 "+key)
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/anchors.json")).anchors
	var runtime: Array = stage.anchors()
	check(items.size()==19 and items.size()==runtime.size(),"挂点数量")
	for item in items:
		var matches := runtime.filter(func(a):return a.id == item.id and a.kind == item.kind)
		check(matches.size()==1 and vec(item.position).distance_to(matches[0].position)<0.0005,"挂点坐标 "+item.id)
	var costs := []
	for mode in [[L.AIR2,true],[L.AIR2,false],[L.AIR2+UP*610.0,false]]:
		stage.set_focus(mode[0])
		stage.set_low_detail(mode[1])
		var simple: bool = mode[1] or mode[0].y > 500
		var tris := 0
		var surfaces := 0
		var lights := 0
		for c in stage.get_children():
			if c is MeshInstance3D:
				var m: ShaderMaterial = c.material_override
				check(m != null and m.shader != null,"非默认材质")
				check(m.get_shader_parameter("cheap") == simple,"材质分档")
				check(is_equal_approx(m.get_shader_parameter("tide"),0.48),"材质潮线")
				if c.visible:
					surfaces += c.mesh.get_surface_count()
					tris += c.mesh.surface_get_array_len(0)/3
			if c is OmniLight3D and c.visible:
				lights+=1
		check(stage.get_node("SaltLandings").visible and stage.get_node("GuideLanterns").visible
			and stage.get_node("TideMarks").visible and stage.get_node("SaltChips").visible != simple,"引导分档")
		check(tris < 49000 and surfaces <= 10 and lights <= (0 if simple else 1),"结构预算")
		costs.append([tris,surfaces,lights])
	result["低近远_面_表面_活动灯"] = costs
	result["坐标一致挂点"] = items.size()

func _reenter() -> void:
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("isolated_slot.json")))
	check(data.size() == 12,"隔离档工况")
	var count := 0
	for water in [-0.62,0.0,0.48]:
		stage.set_tide(water)
		for item in data:
			var old := vec(item.saved)
			var respawn: Vector3 = stage.recovery_position(old)
			check(respawn.distance_to(vec(item.expected))<0.02,"恢复位置",old)
			check(respawn.distance_to(stage.recovery_position(respawn)) < 0.001,"重复重试稳定",old)
			var floor_hit := ray(respawn + UP*0.24,respawn - UP*0.4)
			check(not floor_hit.is_empty() and absf(respawn.y - floor_hit.position.y - 0.12)<0.04,"恢复踏面",respawn)
			body_query.transform = Transform3D(Basis.IDENTITY,respawn+UP*0.9)
			check(respawn.y > water+0.9 and space.intersect_shape(body_query,1).is_empty(),"恢复净空",respawn)
			count+=1
	result["换进程恢复及重试"] = count

func _spaces() -> void:
	var axes := Basis(L.R,UP,L.F)
	check(volume(O+UP*6.1,axes,Vector3(3,7.4,48)),"桥下干道净空")
	check(volume(O-L.R*8,axes,Vector3(1.6,4.0,46)),"原有回流槽")
	check(not volume(O-L.R*8-L.F*10,axes,Vector3(1.8,4.0,2)),"窄处负例")
	check(volume(Vector3(9234,5,10350),Basis.IDENTITY,Vector3(32,18,32)),"海上候选点")
	for p in [Vector3(10496,0,4096),Vector3(4096,0,9984)]:
		check(volume(p,Basis.IDENTITY,Vector3(128,40,128)) and stage.floor_height(p)==-INF,"通水口",p)
	for side in [-1,1]:
		var p: Vector3 = O + L.F*side*22.44 - L.R*5.69
		var y := 1.712 + (0.7*22.44/36.0 if side > 0 else 0.0)
		check(stage.blocked(p+UP*(y+0.68)),"灯柱实体",p)
		for v in [L.F,-L.F,L.R,-L.R]:
			var edge: Vector3 = p + v*0.245
			var support := ray(edge+UP*(y+0.15),edge+UP*(y-0.18))
			check(not support.is_empty() and support.collider.name=="SaltLandingsBody"
				and absf(support.position.y-y)<0.012,"灯脚贴地",edge)
		var under: Vector3 = L.AIR2 + L.F*side*3
		check(not stage.blocked(under+UP) and stage.blocked(under+UP*12.0),"桥顶灯帽投影",under)
	var mesh := stage.get_node("SaltLandings").mesh as ArrayMesh
	var faces: PackedVector3Array = stage.get_node("SaltLandingsBody").get_child(0).shape.get_faces()
	check(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == faces,"埠面剖分一致")
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	for n in normals:
		check(n.is_finite() and absf(n.length()-1.0)<0.002,"法线异常")
	_closed(faces)
	_corbel_contact()
	result["新碰撞三角面"] = faces.size()/3
	result["几何复验"] = "原水槽 1.6×4×46 m；1.8 m 窄处反例；干道、ES/SE、海面、灯脚八点与桥灯投影"

func _closed(faces: PackedVector3Array) -> void:
	var ids := {}
	var edges := {}
	for i in range(0,faces.size(),3):
		for k in 3:
			var a := faces[i+k]
			var b := faces[i+(k+1)%3]
			if not ids.has(a):
				ids[a] = ids.size()
			if not ids.has(b):
				ids[b] = ids.size()
			var edge := Vector2i(ids[a],ids[b])
			check(not edges.has(edge),"同向重边",a)
			edges[edge] = true
	for e in edges:
		check(edges.has(Vector2i(e.y,e.x)),"未闭合边")
	result["实体有向边_已验反向配对"] = edges.size()

func _corbel_contact() -> void:
	var checks := 0
	for side in [-1,1]:
		for t in [11.1,16.4,21.5]:
			var at_t: Vector3 = O+L.F*side*t
			var crown := ray(at_t-L.R*4.70+UP*3,at_t-L.R*4.70-UP*2.1)
			var top: float = crown.position.y
			for r in [-4.70,-3.1,-1.80]:
				var p: Vector3 = at_t+L.R*r+UP*top
				var h := ray(p-UP*0.16,p-UP*0.40)
				check(not h.is_empty() and h.collider.name=="SaltLandingsBody" and
					absf(top-h.position.y-0.32)<0.01,"岩托与坡底咬合",p)
				check(stage.blocked(p-UP*0.38),"岩托连续",p)
				checks += 1
	result["岩托外中内截面"] = checks

func _inlays() -> void:
	# 实测合批后的顶点，包含鱼尾、鼻尖、贝母边角。用原工程的面数排除旧灯。
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("before_probe.json")))
	var arrays: Array = stage.get_node("GuideLanterns").mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var samples_by_kind := [0,0]
	var nearest := INF
	var farthest := -INF
	for i in range(int(base.meshes.GuideLanterns)*3, points.size()):
		var p := points[i]
		var ramp := colors[i].a < 0.8
		if not ramp and p.distance_squared_to(O)<26*26:
			continue # 碗中米焰
		var support := ray(p+UP*0.35,p-UP*0.15)
		check(not support.is_empty(),"镶纹无承托",p)
		if support.is_empty():
			continue
		var lift: float = p.y-support.position.y
		nearest = minf(nearest,lift)
		farthest = maxf(farthest,lift)
		samples_by_kind[0 if ramp else 1] += 1
		check(lift>0.006 and lift<0.033,"镶纹埋入或悬空",p)
	check(samples_by_kind[0]==360 and samples_by_kind[1]>=540,"镶纹数量")
	result["镶纹贴地"] = {"坡面与退路顶点":samples_by_kind,"最小间距":nearest,"最大间距":farthest}

func _links() -> void:
	# 两条闭合返港动线都从同一气台开始，越过原数组分界，不靠传送。
	var short_route := [L.AIR2,L.DRY[4]] + L.EXIT_A + [L.REEF,L.PORT]
	var long_route := [L.AIR2,L.DRY[6],L.COURT,L.DRY[8],L.AIR3] + L.EXIT_B + [L.PORT]
	var total := 0
	for minute in [0,32,64,96,128,160]:
		stage.set_tide_minute(minute)
		var tide: float = stage.get_node("Channel").position.y
		for route in [short_route,long_route]:
			for backwards in [false,true]:
				var chain: Array = route.duplicate()
				if backwards:
					chain.reverse()
				trace_route(chain,"连续侧道",tide)
				total += 1
	result["两侧回港往返_单程"] = total
	result["跨路段采样"] = samples

func _cameras() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.19
	query.shape = sphere
	var blocked_booms := 0
	var trials := 0
	var worst := 4.0
	var pixels := INF
	for side in [-1,1]:
		for tide in [-0.62,0.48]:
			var approach: Vector3 = O + L.F * side * 7.0 - L.R*4.7 + UP*(tide+0.66)
			var tip: Vector3 = O + L.F * side * 22.44 - L.R*5.69 + UP*(3.42 if side < 0 else 3.85)
			check(ray(approach,tip).is_empty(),"水面至碗灯视线",approach)
			pixels = minf(pixels,0.78*360.0/(2.0*tan(deg_to_rad(30.0))*approach.distance_to(tip)))
			for t in [10.0,15.0,21.5]:
				var p: Vector3 = O + L.F * side * t - L.R*4.7
				var foot := ray(p+UP*3,p-UP*3)
				if foot.is_empty():
					check(false,"镜头无支点",p)
					continue
				p.y = maxf(tide-1.05,foot.position.y)
				var pivot := p + UP_CAMERA
				for k in 16:
					query.transform = Transform3D(Basis.IDENTITY,pivot)
					query.motion = Vector3.ZERO
					check(space.intersect_shape(query,1).is_empty(),"相机起点",p)
					var arm := (L.F.rotated(UP,TAU*k/16.0) + UP*0.24).normalized()*4.0
					query.motion = arm
					var fraction := space.cast_motion(query)[0]
					if fraction < 0.999:
						blocked_booms += 1
					var safe := maxf(0.0,4.0*fraction-0.04)
					worst = minf(worst,safe)
					query.transform.origin = pivot + arm.normalized()*safe
					query.motion = Vector3.ZERO
					check(space.intersect_shape(query,1).is_empty(),"收臂终点",p)
					trials+=1
	check(pixels > 10,"小屏反投影下限")
	result["镜头模拟"] = {"扫掠方向总数":trials,"需收臂":blocked_booms,"最短建议臂":worst,
		"360像素高60度视场碗沿估算像素":pixels}
