extends SceneTree

## 每次仅解开一段母件。原始数据和实际引擎网格分别核对，不触发资源导入。
const Module = preload("res://districts/glass_deep/23_hearth/module.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Workshop = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")
const ROOT := "res://districts/glass_deep/23_hearth/"
const GEOMETRY := ROOT + "23_hearth.meshbin"
var region
var atlas: Dictionary
var errors := 0
var checks := 0
var vertices := 0
var triangles := 0
var loaded := 0
var unique := {}
var families := {}
var colors := {}
var faces := {}
var counts := {}
var ranges := {}
var structures := {}
var occs := 0
var reverse_winding := 0
var actual_reverse := 0
var checked_tris := 0
var degenerate := 0
var moving := 0
var ground := PackedVector3Array()
var cells := {}
var paired := {}
var max_gap := 0.0

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_run")

func _check(ok: bool, subject: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 18:
			print("23 资源异常　",subject)
	return ok

func _layer() -> void:
	var addresses := {}
	for x in range(-2048, 2048, 256):
		for z in range(-2048, 2048, 256):
			var p := Vector3(x,-680,z)
			var ix := Walk.address(p)
			var last := Walk.address(p+Vector3(255.999,583.999,255.999))
			_check(ix == last and Walk.within(p) and ix.x in range(56,72) and ix.y in range(56,72), "寻址 " + str(ix))
			addresses[ix] = true
	_check(addresses.size()==256 and not Walk.within(Vector3(2048,-228,0)) and not Walk.within(Vector3(0,-228,2048)) and not Walk.within(Vector3(0,-96,0)), "半开边界")
	_check(Walk.address(Vector3(-.03,0,-.09)) == Vector2i(63,63), "负坐标向下取整")
	_check(Walk.vec(atlas.origin) == Vector3.ZERO and region.transform == Transform3D.IDENTITY, "模块根应在岛内原点")
	_check(region.find_children("*","Camera3D").is_empty() and region.find_children("*","WorldEnvironment").is_empty(), "运行模块包含演示相机或环境")
	for node in region.find_children("*", "Node", true, false):
		if node.is_processing_input() or node.is_processing_unhandled_input():
			_check(false, "模块夺取输入 " + str(node.name))
	print("23 归属　16×16 个加载地址，范围 56 到 71，按半开约定复算　无世界偏移")

func _houses() -> void:
	var trades := {}
	var forms := {}
	var levels := [0,0,0,0]
	var indoor := [0,0,0,0]
	var names := {}
	for house in atlas.buildings:
		var base := Walk.vec(house.position)
		var level := int(house.level)
		var label: String = house.name
		_check(not trades.has(house.trade) and not names.has(label) and not ranges.has(house.id), "建筑缺区分 " + label)
		_check(absf(base.y - atlas.trails[level][3]) < .001 and Walk.within(base), label + " 楼层")
		trades[house.trade] = true
		forms[house.form] = true
		names[label] = true
		levels[level] += 1
		if house.inside:
			indoor[level] += 1
			_check(house.door >= 3 and region.by_id[house.inside_anchor].kind == "story", label+" 无独立门或案")
		# 只统计围合本栋、在本层地坪上方的实物顶点。密度不能由名称、标签代替。
		var half := Vector3(house.width*.5, 0, house.depth*.5)
		var box := AABB(base-half+Vector3.UP*.32, half*2 + Vector3.UP*minf(8.5,float(house.get("height", 5.0))+2.1))
		ranges[house.id] = [box, 0, INF, -INF]
		for x in range(Walk.cell(box.position).x, Walk.cell(box.end).x+1):
			for z in range(Walk.cell(box.position).y, Walk.cell(box.end).y+1):
				var cell := Vector2i(x,z)
				if not structures.has(cell):
					structures[cell] = []
				structures[cell].append(ranges[house.id])
		var roofs := 0
		for b in atlas.blocks:
			if b[3] != "roof":
				continue
			var delta := Walk.vec(b[0]) - base
			if absf(delta.x) < .2 and absf(delta.z) < .2 and delta.y > 3 and delta.y < 10:
				roofs += 1
		_check(roofs == 1, label+" 无对应屋顶碰撞面")
	_check(levels == [9,9,9,9] and indoor == [3,3,3,3] and trades.size() == 36 and forms.size() >= 6, "分区、建筑及手艺数")
	print("23 四坊　建筑 ",levels,"　室内 ",indoor,"　手艺 ",trades.size(),"　屋形 ",forms.size())

func _building_vertex(p: Vector3) -> void:
	var key := Walk.cell(p)
	if not structures.has(key):
		return
	for record in structures[key]:
		if record[0].has_point(p):
			record[1] += 1
			record[2] = minf(record[2],p.y)
			record[3] = maxf(record[3],p.y)

func _bucket(a: Vector3, b: Vector3, c: Vector3) -> Vector3i:
	# 以三角中心建立候选表，最终逐个顶点比较，绝不凭同格判作一致。
	return Vector3i(((a+b+c)/3.0 + Vector3(.24817,.24753,.24637)).floor())

func _physical_floors() -> void:
	var child: CollisionShape3D = region.get_node("H23_Structures/H23_StoneBed").get_child(0)
	ground = child.shape.get_faces()
	_check(ground.size() == 2696*3 and ground == region.walker.floor_faces, "Godot 物理地坪与行走面剖分不一致")
	for i in range(0,ground.size(),3):
		var key := _bucket(ground[i],ground[i+1],ground[i+2])
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)

func _pair(a: Vector3, b: Vector3, c: Vector3) -> void:
	var key := _bucket(a,b,c)
	if not cells.has(key):
		return
	for i in cells[key]:
		if paired.has(i):
			continue
		for offset in range(3):
			var first := a.distance_to(ground[i+offset])
			if first > .0002:
				continue
			var gap := maxf(first, maxf(b.distance_to(ground[i+(offset+1)%3]), c.distance_to(ground[i+(offset+2)%3])))
			if gap <= .0002:
				max_gap = maxf(max_gap,gap)
				paired[i] = true
				return

func _surface(mesh: ArrayMesh, label: String, pavement := false) -> void:
	var arr := mesh.surface_get_arrays(0)
	var p: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var paint: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var wrong := 0
	var families_here := {}
	for j in range(0,ix.size(),3):
		var a := ix[j]
		var b := ix[j+1]
		var c := ix[j+2]
		var outward := (p[c]-p[a]).cross(p[b]-p[a])
		if pavement and outward.y > 0 and int(paint[a].y) >> 8 == 0:
			_pair(p[a], p[b], p[c])
		if outward.length_squared() < 1e-18 or nor[a].dot(outward)<0 or nor[b].dot(outward)<0 or nor[c].dot(outward)<0:
			wrong += 1
			var family := int(arr[Mesh.ARRAY_TEX_UV2][a].y)>>8
			families_here[family] = int(families_here.get(family,0))+1
	if wrong:
		print("23 实际反绕　",label,"　", families_here)
	actual_reverse += wrong
	checked_tris += ix.size()/3

func _geometry(f: FileAccess, index: int, q: Dictionary) -> void:
	var label := "%03d %s" % [index, q.kind]
	if not _check(f.get_position() == q.offset and q.packed > 0 and q.bytes > 0 and q.bytes <= 9000000, "分块范围 "+label):
		return
	var raw := f.get_buffer(int(q.packed)).decompress(int(q.bytes),FileAccess.COMPRESSION_DEFLATE)
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(raw)
	var fingerprint := hasher.finish().hex_encode()
	if not _check(fingerprint == q.digest, "解压摘要 "+label):
		return
	unique[fingerprint] = true
	var n := int(q.n)
	var k := int(q.k)
	if not _check(k > 0 and k%3 == 0 and raw.size() == 40*n + 4*k, "字节布局 "+label):
		return
	var pos := raw.slice(0, n*12).to_vector3_array()
	var normals := raw.slice(n*12, n*24).to_vector3_array()
	var uv := raw.slice(n*24,n*32).to_vector2_array()
	var paint := raw.slice(n*32,n*40).to_vector2_array()
	var indices := raw.slice(n*40).to_int32_array()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var in_town: bool = q.kind == "city"
	for i in range(n):
		var p := pos[i]
		if not p.is_finite() or not uv[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length_squared()-1) > .0001:
			_check(false,"坐标、UV 或法线 " + label + " 顶点 " + str(i))
			return
		lo = lo.min(p)
		hi = hi.max(p)
		var code := paint[i]
		if not code.is_finite() or code != code.floor() or code.x < 0 or code.x > 65535 or code.y < 0 or code.y >= 17*256:
			_check(false,"材质编码 " + label)
			return
		var family := int(code.y)>>8
		families[family] = true
		colors[code] = true
		if in_town:
			_building_vertex(p)
	if not str(q.kind).begins_with("obj_"):
		_check(lo.x >= -2048.0001 and lo.z >= -2048.0001 and hi.x <= 2048.0001 and hi.z <= 2048.0001 and lo.y >= -680 and hi.y < -96,"实物顶点越界 "+label)
	_check(lo.distance_to(Walk.vec(q.lo)) < .00002 and hi.distance_to(Walk.vec(q.hi)) < .00002, "包围盒 "+label)
	var local_degenerate := 0
	var local_reverse := 0
	for i in range(0,k,3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		if mini(a, mini(b,c)) < 0 or maxi(a, maxi(b,c)) >= n:
			_check(false,"索引越界 "+label+" "+str(i))
			return
		if paint[a] != paint[b] or paint[a] != paint[c]:
			_check(false,"一个三角面使用了两种材质 "+label)
			return
		var cross := (pos[c]-pos[a]).cross(pos[b]-pos[a])
		if cross.length_squared() < 1e-18:
			local_degenerate += 1
		elif normals[a].dot(cross) < 0:
			local_reverse += 1
	degenerate += local_degenerate
	reverse_winding += local_reverse
	vertices += n
	triangles += k/3
	faces[q.kind] = int(faces.get(q.kind,0)) + k/3
	counts[q.kind] = int(counts.get(q.kind,0)) + 1
	var mesh: ArrayMesh = region.gallery.load_group(q)
	if not _check(mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) == n and mesh.surface_get_material(0) is ShaderMaterial, "实际生成网格或材质 "+label):
		return
	var actual := mesh.surface_get_array_index_len(0)
	_surface(mesh, label, q.kind in ["deck","border","artery","city"])
	if q.kind == "close":
		var workshop = region.gallery.workshop
		var id: int = workshop._which(q)
		if not _check(workshop.meshes.has(id), "活动网格缺失 " + label):
			return
		var part: ArrayMesh = workshop.meshes[id]
		_surface(part, label + " 活动部件")
		actual += part.surface_get_array_index_len(0)
		moving += part.surface_get_array_index_len(0)/3
		var data := mesh.surface_get_arrays(0)
		for ix in data[Mesh.ARRAY_INDEX]:
			if ix >= Workshop.PARTS[id][0] and ix < Workshop.PARTS[id][1]:
				_check(false, "固定件还在引用活动器具 "+label)
				return
	_check(actual == k, "拆分前后三角面不守恒 " + label)
	loaded += 1

func _tableware() -> void:
	var pan = region.gallery.cookware
	var shapes: Array = pan.bowls + [pan.tray.mesh,pan.coaster.mesh,pan.bubbles[0].mesh]
	var total := checked_tris
	var reverse := actual_reverse
	var unique_shapes := {}
	for mesh in shapes:
		if not _check(mesh is ArrayMesh and mesh.get_surface_count() == 1 and mesh.surface_get_material(0) == region.gallery.porcelain, "锅具不是本区釉面"):
			continue
		unique_shapes[mesh.get_instance_id()] = true
		_surface(mesh, mesh.resource_name)
	for ring in pan.bubbles:
		_check(ring.mesh == pan.bubbles[0].mesh, "重复创建沸圈网格")
	_check(unique_shapes.size() == 11 and actual_reverse == reverse and checked_tris > total, "汤面、托碟、热盘或沸圈退化")
	print("23 动态锅具　独立网格 ",unique_shapes.size(),"　额外三角面 ",checked_tris-total,"　反绕或退化 ",actual_reverse-reverse)

func _occluders() -> void:
	var boxes: Array = region.get_node("H23_Structures").find_children("*","OccluderInstance3D",false,false)
	var b := 0
	for block in atlas.blocks:
		if not block[4]:
			continue
		var size := Walk.vec(block[1])
		if not _check(b < boxes.size(), "漏遮挡体"):
			return
		var oc: OccluderInstance3D = boxes[b]
		var local := Transform3D(Basis(Vector3.UP,block[2]), Walk.vec(block[0]))
		_check(oc.occluder is BoxOccluder3D and oc.transform.is_equal_approx(local), "遮挡体与原体变换 " + str(b))
		var gap: Vector3 = size - oc.occluder.size
		_check(gap.x >= .065 and gap.y >= .065 and gap.z >= .065, "遮挡体越出自身结构 " + str(b))
		b += 1
	occs = b
	_check(b == boxes.size() and b == region.walker.occluders and b == 185, "遮挡体数不符")
	print("23 碰撞　地坪三角形 ",region.walker.triangles,"　阻挡 ",atlas.blocks.size(),"　内缩遮挡体 ",b,"　未测真实剔除")

func _run() -> void:
	region = Module.instantiate()
	region.low = true
	region.replay_lock = true
	root.add_child(region)
	atlas = region.atlas
	await physics_frame
	if not _check(region.initialized and region.gallery.bad_groups.is_empty(), "模块初始资源") or not _check(FileAccess.get_sha256(GEOMETRY) == atlas.mesh_sha256,"网格库文件摘要"):
		quit(1)
		return
	_layer()
	_houses()
	_occluders()
	_physical_floors()
	var f := FileAccess.open(GEOMETRY,FileAccess.READ)
	_check(f.get_buffer(4).get_string_from_ascii() == "W23H" and f.get_32() == 5, "网格文件头")
	for i in range(atlas.groups.size()):
		_geometry(f,i,atlas.groups[i])
	_check(f.get_position() == f.get_length(), "文件尾未读完")
	f.close()
	if not _check(paired.size()*3 == ground.size(), "可见石板与物理面没有逐三角对应"):
		for i in range(0,ground.size(),3):
			if not paired.has(i):
				print("23 首处地坪缺配对　",i/3,"　",ground.slice(i,i+3))
				break
	print("23 地坪对应　同绕序三顶点配对 %d/%d　最大偏差 %.4f 毫米" % [paired.size(),ground.size()/3,max_gap*1000])
	var poorest := 99999999
	var height := INF
	for id in ranges:
		var v: Array = ranges[id]
		_check(v[1] > 120 and v[3] - v[2] > 2.5, id + " 围合内实体不足 " + str(v))
		poorest = mini(poorest, v[1])
		height = minf(height, v[3]-v[2])
	_check(families.size() >= 14 and colors.size() >= 60 and faces.get("hero",0) > 20000 and faces.get("water",0)>5000 and faces.get("vault",0)>10000, "材质族、主灶、河道或天穹")
	_check(counts.get("close",0) == 12 and loaded == 244 and region.gallery.objects.size() == 18 and region.gallery.bad_groups.is_empty(), "主库分块装入或拆分失败")
	_check(ranges.size() == 36 and triangles == 804690 and vertices == 1656658 and degenerate == 0 and checked_tris == triangles and actual_reverse == 0, "建筑、几何总量或交给引擎的剖分")
	print("23 建筑实物　城建分块在每栋围合内至少 ",poorest," 个顶点　最小垂直跨度 %.3f 米" % height)
	print("23 原始网格　顶点 ",vertices,"　三角面 ",triangles,"　其中十二件工具 ",moving,"　退化 ",degenerate,"　反绕 ",reverse_winding)
	print("23 引擎网格　叶片重剖后逐面检查 ",checked_tris,"　反绕或退化 ",actual_reverse)
	_tableware()
	print("23 着色　材质族 ", families.size(),"　颜色编码 ", colors.size(),"　主灶与日环 ",faces.get("hero",0),"　水 ",faces.get("water",0),"　穹顶 ",faces.get("vault",0))
	print("23 资源结果　引擎网格 ",loaded,"/244　分块原始摘要去重 ",unique.size(),"　检查 ", checks,"　异常 ",errors,"　静态内存峰值 %.1f MiB" % (OS.get_static_memory_peak_usage()/1048576.0))
	region.queue_free()
	await process_frame
	quit(0 if errors == 0 else 1)
