extends "verify.gd"

# 按最终旋转、缩放后的位置逐顶点核边界。接缝允许恰落在几何边线上，业务坐标仍是半开区间。
const Story = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const Y := Vector3.UP
var addresses := {}
var surfaces := {}
var vertex_count := 0
var triangle_count := 0
var mesh_count := 0
var bounds := AABB(P.O,Vector3.ZERO)
var materials := {}
var overrun: Dictionary = {}
var bad_normals: Dictionary = {}
var singular: Dictionary = {}
var crossings := 0
var duplicates := 0
var invalid := 0
var perimeter := 0
var missing := 0

func _anchor_check(z: Node3D) -> void:
	expect(z.transform==Transform3D.IDENTITY,"岛内原点")
	expect(z.get_node("Spawn") is Marker3D and z.get_node("Spawn").position==Vector3(4096,-228,-4096),"出生点")
	expect(z.get_node("Return") is Marker3D and z.get_node("Return").position==P.HOME,"返回点")
	var distance := P.O.distance_to(P.HOME)
	expect(distance>=4 and distance<=12,"归灯距离")
	for r in range(17):
		for index in range(48):
			var p := P.O+Vector3(cos(TAU*index/48),0,sin(TAU*index/48))*r*0.25
			expect(not z.blocked(p) and absf(z.floor_height(p)-P.O.y)<0.0001,"出生净空 "+str(p))
	var normal := (P.HOME-P.O).cross(Y).normalized()
	for i in range(40):
		var center := P.O.lerp(P.HOME,i/39.0)
		for n in range(-6,7):
			var p := center+normal*n*0.25
			expect(not z.blocked(p) and is_finite(z.floor_height(p)),"归灯宽度 "+str(p))
	var anchor_lookup := {}
	for q in z.anchors():
		expect(not anchor_lookup.has(q.id),"锚点唯一 "+q.id)
		anchor_lookup[q.id] = q
		if q.kind=="gate":
			var marker := z.get_node(q.id) as Marker3D
			expect(P.SEAMS.has(q.id) and marker.position==q.position and marker.position==Edges.EXPECT[q.id][0],"原有通口 "+q.id)
			expect((-marker.basis.z).dot(q.normal)>0.99999 and q.normal==Edges.EXPECT[q.id][1],"通口朝向 "+q.id)
		else:
			expect(q.id.begins_with(P.PREFIX) and P.inside(q.position) and not z.blocked(q.position),"本组锚点可达 "+q.id)
	expect(anchor_lookup.size()==23,"三口、两出生返程、七营生、十一歇脚案")
	for name in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		expect(z.has_method(name),"接口 "+name)
	for p in [Vector3.INF,Vector3(NAN,0,0),P.O+Vector3(0,4,0),Vector3(6144,-288,-3936),Vector3(3808,-300,-2048),P.O+Vector3(0,-1,-2201)]:
		expect(z.floor_height(p)==-INF and z.blocked(p),"拒绝无面和外点 "+str(p))
	expect(P.cell(Vector3(2048,-680,-6144))==Vector2i(72,40) and P.cell(Vector3(6143.999,-96.001,-2048.001))==Vector2i(87,55),"地址含首尾")
	expect(P.inside(Vector3(2048,-680,-6144)) and not P.inside(Vector3(3000,-96,-4100)),"半开高度")
	print("岛内原点，锚点 ",anchor_lookup.size(),"，Spawn 816 点，返程 520 点，中心距 %.4f m，净宽至少 3.0 m" % distance)

func _art(z: Node3D) -> void:
	for node: MeshInstance3D in z.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null:
			expect(node==z.workpiece or node==z.home_lamp.bell,"非持物空网格 "+str(node.name))
			continue
		mesh_count += 1
		var mesh: ArrayMesh = node.mesh
		var matrix := node.global_transform
		var tag := str(z.get_path_to(node))
		if node.has_meta("address"):
			var key: Vector2i = node.get_meta("address")
			expect(key.x>=72 and key.x<=87 and key.y>=40 and key.y<=55,"寻址 "+tag+" "+str(key))
			addresses[key] = true
		for k in range(mesh.get_surface_count()):
			var material := node.get_active_material(k) as ShaderMaterial
			if not material or not material.shader:
				missing += 1
				continue
			materials[material.resource_name] = true
			surfaces[mesh.get_instance_id()] = true
			var data := mesh.surface_get_arrays(k)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			expect(vertices.size()>0 and vertices.size()==normals.size() and uv.size()==vertices.size() and indices.size()%3==0,"顶点属性 "+tag)
			vertex_count += vertices.size()
			triangle_count += indices.size()/3
			for j in range(vertices.size()):
				var p := matrix*vertices[j]
				var length := normals[j].length_squared()
				if not is_finite(length) or absf(length-1.0)>0.001:
					bad_normals[tag] = int(bad_normals.get(tag,0))+1
				if not uv[j].is_finite() or not p.is_finite():
					invalid += 1
					continue
				bounds = bounds.expand(p)
				if p.x<2048.0 or p.x>6144.0 or p.z< -6144.0 or p.z> -2048.0 or p.y< -680.0 or p.y>= -96.0:
					overrun[tag] = p
				elif p.x==6144.0 or p.z== -2048.0:
					perimeter += 1
			for j in range(0,indices.size(),3):
				var p := vertices[indices[j]]
				var q := vertices[indices[j+1]]
				var r := vertices[indices[j+2]]
				if (p-q).cross(p-r).length_squared()<0.000000000000000001:
					singular[mesh.resource_name] = int(singular.get(mesh.resource_name,0))+1
					duplicates += 1
	print("全区可绘网格节点 ",mesh_count,"，网格资源 ",surfaces.size(),"，顶点 ",vertex_count,"，提交三角 ",triangle_count,"，材质 ",materials.size(),"，网格页地址 ",addresses.size())
	print("实点范围 ",bounds.position," 至 ",bounds.end,"，含边线顶点 ",perimeter,"，非数 ",invalid,"，越界 ",overrun)
	print("法线异常 ",bad_normals,"，缺自制材质 ",missing,"，零面积三角 ",duplicates," / ",singular)
	expect(overrun.is_empty() and invalid==0,"真实包围在岛内")
	expect(bad_normals.is_empty() and missing==0,"单位法线与自制材质")
	expect(duplicates==0,"无零面积提交")

func _floors(z: Node3D) -> void:
	var pages := {}
	var faces := 0
	var ground_margin := INF
	var column_margin := INF
	for wall: MeshInstance3D in z.geology.pages:
		column_margin = minf(column_margin,wall.visibility_range_end-wall.visibility_range_end_margin-wall.get_aabb().size.length()*0.5)
	for node: MeshInstance3D in z.find_children("19_岩道*","MeshInstance3D",true,false):
		ground_margin = minf(ground_margin,node.visibility_range_end-node.visibility_range_end_margin-node.get_aabb().size.length()*0.5)
		var collision: CollisionShape3D = node.get_child(0).get_child(0)
		var actual: PackedVector3Array = collision.shape.get_faces()
		var data := node.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		expect(actual.size()==indices.size(),"物理面数 "+node.name)
		for i in range(actual.size()):
			if actual[i].distance_to(v[indices[i]])>0.00012:
				crossings += 1
		pages[node.get_meta("address")] = true
		faces += actual.size()/3
	print("地坪 ",pages.size()," 页，",faces," 三角，渲染与碰撞不一致顶点 ",crossings,"，含交叠水平投影 %.2f m²" % z.ground.area)
	print("扣除页半径及切换回差后，岩道最短余量 %.3f m，山体最短余量 %.3f m" % [ground_margin,column_margin])
	expect(is_finite(column_margin) and is_finite(ground_margin) and minf(ground_margin,column_margin)>100.0,"地表与山体跨页视距")
	expect(faces==z.ground.triangle_count and crossings==0,"可走层与物理剖分相同")
	var largest := 0.0
	for h: float in [0,-11]:
		for u in range(-3,4):
			for v in range(-2,3):
				var p := P.O+Vector3(u,h,153+v)
				# 下穿的南汀路没有水平平台，独立使用坡长与高差算期望高程。
				var expected := p.y
				if h<0.0:
					expected -= v*(4.5/62.0 if v<0 else 5.0/76.0)
				var q := PhysicsRayQueryParameters3D.create(p+Y*0.8,p-Y*0.8,1)
				var hit := z.get_world_3d().direct_space_state.intersect_ray(q)
				var error := maxf(absf(hit.get("position",Vector3.INF).y-expected),absf(z.floor_height(p)-expected))
				largest = maxf(largest,error)
				expect(error<0.001 and not z.blocked(p),"回焰桥可走层 "+str(p))
	print("回焰桥上下 70 个剖面点 · 按实坡核高，最大误差 %.5f m" % largest)

func _banks(z: Node3D) -> void:
	var banks = z.banks
	var gaps := 0
	var margins := INF
	var weak := 0
	var page_turns := 0
	for i in range(banks.crowns.size()):
		var overlay: MeshInstance3D = banks.crowns[i]
		var radius := overlay.get_aabb().size.length()*0.5
		expect(absf(radius-banks.ranges[i])<0.001 and overlay.get_meta("fine")==banks.details.has(overlay),"页半径与细节归类 "+overlay.name)
		var margin := overlay.visibility_range_end-overlay.visibility_range_end_margin-radius
		margins = minf(margins,margin)
		if margin<22.0:
			weak += 1
	for r in [1,2,3,4,5,6]:
		var path: Array = P.PATHS[r][2].duplicate()
		for backwards in [false,true]:
			if backwards:
				path.reverse()
			var old := Vector2i(-1,-1)
			for j in range(path.size()-1):
				var a := P.place(path[j])
				var b := P.place(path[j+1])
				for k in range(8):
					var p := a.lerp(b,float(k)/8.0)
					if P.cell(p)!=old:
						old = P.cell(p)
						z.set_focus(p)
						page_turns += 1
						for n in range(banks.crowns.size()):
							var item: MeshInstance3D = banks.crowns[n]
							if item.get_meta("address")==old and p.distance_to(banks.points[n])<=banks.ranges[n]+40.0:
								expect(item.is_visible_in_tree(),"跨页近物 "+str(old))
	print("沿岸装饰 ",banks.crowns.size()," 页批，回差外最小可见余量 %.3f m，不足 22 米的页批 " % margins,weak,"，双向跨页采样 ",page_turns)
	expect(weak==0 and page_turns>60,"沿岸页边可见范围")
	for q in banks.posts:
		if not z.blocked(q) or absf(z.floor_height(q)-q.y)>0.00021:
			gaps += 1
	expect(gaps==0 and banks.lights>40,"所有灯座落地和碰撞")
	var continuous := 0
	for route in z.geology.waters:
		var river: Array = z.geology.waters[route]
		var peak := 0.0
		var rise := false
		var reverse := 0
		for j in range(1,river.size()):
			var travel: Vector3 = river[j]-river[j-1]
			peak = maxf(peak,travel.length())
			if travel.y>0.001:
				rise = true
			if rise and travel.y< -0.001:
				reverse += 1
		print("河床 ",P.PATHS[route][0],"，断面 ",river.size(),"，最长面距 %.3f m，低谷后再次反坡 " % peak,reverse)
		expect(peak<16.0 and reverse==0,"连续河段 "+str(route))
		continuous += river.size()
	z.set_focus(Story.stop(7))
	expect(banks.boat.is_visible_in_tree() and banks.boat.get_node("19_半载柴舟").get_aabb().position.y<0.0,"柴埠船底入水")
	expect((P.O+banks.pool).distance_to(Story.stop(7))<14.0,"柴舟在绳结案边")
	var count: int = z.geology.nearby_count
	z.set_low_detail(true)
	expect(z.geology.nearby_count<=count and not z.hearth.visible,"远端低配裁剪")
	for d in banks.details:
		expect(not d.visible,"低档卸除针脚")
	z.set_focus(P.O)
	expect(z.hearth.visible and not banks.boat.is_visible_in_tree(),"低配回入口裁剪柴船")
	z.set_low_detail(false)
	expect(z.stairs.stacks.size()==8 and banks.shingles>8 and banks.marks>20,"八窑、旧瓦、灰痕")
	print("沿路灯 ",banks.lights,"，灯脚异常 ",gaps,"，釉纹笔画 ",banks.arrows,"，修瓦 ",banks.shingles,"，灰痕 ",banks.marks,"，叶丛 ",banks.annuals,"，叶片 ",banks.folios,"，河断面 ",continuous)

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	if await boot():
		var zone = guest.district
		_anchor_check(zone)
		_art(zone)
		_floors(zone)
		_banks(zone)
	await close_guest()
	print("全区结构 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if issues.is_empty() and mesh_count>0:
		print("19_SURVEY_OK")
		quit(0)
	else:
		quit(1)
