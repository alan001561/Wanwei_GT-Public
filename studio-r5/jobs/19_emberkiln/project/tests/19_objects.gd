extends "verify.gd"

# 逐件走完整个闭环。用真实网格垂直求交测支承面，不拿节点原点代替碗底。
const Mat = preload("res://districts/glass_deep/19_emberkiln/19_materials.gd")
const Forms = preload("res://districts/glass_deep/19_emberkiln/19_pottery.gd")
const Walker = preload("19_walker.gd")
const Y := Vector3.UP
var walker: RefCounted
var entry_count := 0
var exit_count := 0
var highest_gap := 0.0
var supports := 0
var unique_forms := {}
var finished := {}
var ring_points := 0

func _touch(top: MeshInstance3D, supporting: MeshInstance3D, note: String) -> void:
	# 器物圈足压在实物面上。取足宽一圈内实际最低点，换到下承物局部空间。
	var bounds := top.mesh.get_aabb()
	var feet := PackedVector3Array()
	for j in range(top.mesh.get_surface_count()):
		var geometry := top.mesh.surface_get_arrays(j)
		for pt: Vector3 in geometry[Mesh.ARRAY_VERTEX]:
			if pt.y-bounds.position.y<0.000011 and pt.length()>0.012:
				feet.append(pt)
	if not expect(feet.size()>=8,"圈足采样 "+note):
		return
	var faces := supporting.mesh.get_faces()
	var hits := 0
	for direction: Vector3 in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
		var toe := feet[0]
		for p in feet:
			if direction.dot(p)>direction.dot(toe):
				toe = p
		var point := supporting.to_local(top.to_global(toe))
		var best := INF
		for i in range(0,faces.size(),3):
			var a := faces[i]
			var b := faces[i+1]
			var c := faces[i+2]
			if point.x<minf(a.x,minf(b.x,c.x)) or point.x>maxf(a.x,maxf(b.x,c.x)):
				continue
			var result: Variant = Geometry3D.segment_intersects_triangle(point+Y*0.033,point-Y*0.033,a,b,c)
			if result!=null:
				best = minf(best,absf((result as Vector3).y-point.y))
		# 木条和案板有缝。落在缝里的点不能当接触，要求至少三个方向真实命中。
		if is_finite(best) and best<0.0003:
			highest_gap = maxf(highest_gap,best)
			hits += 1
	supports += 1
	ring_points += hits
	expect(hits>=3,"承托 %s，四向命中 %d" % [note,hits])

func _doors() -> bool:
	var z = guest.district
	var heights := [3.03,3.21,3.34,3.92,3.08,3.41,3.02]
	var depths := [2.1,2.3,2.25,2.84,2.16,2.24,2.0]
	for i in range(7):
		var row: Array = P.WORK[i]
		var room: Node3D = z.rooms.benches[i]
		var f := P.site(row)
		var depth: float = depths[i]
		var front := f*Vector3(0,0,3.41)
		var stood := f*Vector3(0,0,1.43)
		var graph = walker.guide
		var route: PackedVector3Array = graph.graph.get_point_path(graph.nearest(guest.feet.position),graph.points[front])
		if not expect(walker.path(route,false,row[1]+" 巷道"),"进巷 "+row[1]):
			return false
		var interior := f*Vector3(0,0,depth-0.08)
		var outer := f*Vector3(0,0,depth+0.12)
		var net := PackedVector3Array([outer,interior,stood])
		if not expect(walker.path(net,false,row[1]+" 进门"),"进门 "+row[1]):
			return false
		expect(room.transform==f and room.get_node("19_营生").mesh.get_surface_count()>0,"有实体营生 "+row[1])
		expect(z.active_site(guest.feet.position)==i and room.to_local(guest.feet.global_position).z<depth,"可进工位 "+row[1])
		entry_count += 1
		for side: float in [-0.56,0.0,0.56]:
			var p := f*Vector3(side,0,depth)
			expect(not z.blocked(p) and absf(z.floor_height(p)-p.y)<0.0002,"入口两侧足下 "+row[1])
			var ray := PhysicsRayQueryParameters3D.create(p+Y*0.06,p+Y*2.19,2)
			expect(room.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"门内净高 "+row[1])
		var roof := room.get_node("19_檐与廊") as MeshInstance3D
		expect(roof.mesh.get_aabb().end.y>=float(heights[i]),"屋檐实际高度 "+row[1])
		net.reverse()
		net.append(front)
		if not expect(walker.path(net,false,row[1]+" 离开"),"出门 "+row[1]):
			return false
		exit_count += 1
		expect(z.active_site(guest.feet.position)==-1 and room.to_local(guest.feet.global_position).z>depth,"回到街面 "+row[1])
		print("门槛 ",row[1]," · 由 ",front," 到 ",stood,"，再出街，三列净高 2.19 m 无阻")
	return issues.is_empty()

func _visit(i: int) -> bool:
	var z = guest.district
	var graph = walker.guide
	var route: PackedVector3Array = graph.graph.get_point_path(graph.nearest(guest.feet.position),graph.workshop[i])
	if not expect(not route.is_empty() and walker.path(route,false,P.WORK[i][1]),"物件循路到 "+P.WORK[i][1]):
		return false
	guest.refresh(true)
	guest._pose(DT,true)
	return expect(guest.nearby==i and z.focus==guest.feet.position,"台前可直接操作 "+P.WORK[i][1])

func _use(i: int) -> bool:
	var z = guest.district
	var before: int = z.batch.revision
	var row: Array = P.WORK[i]
	expect(not z.act(P.PREFIX+P.WORK[(i+1)%7][0],before),"不能代领下一件 "+row[1])
	tap(KEY_E)
	tap(KEY_E)
	expect(not z.act(P.PREFIX+row[0],before),"旧请求拒绝 "+row[1])
	return expect(z.batch.revision==before+1,"只结一次 "+row[1])

func _one(n: int) -> bool:
	var z = guest.district
	var b = z.batch
	var form := n>>1
	var glaze := n%2
	var expected: ShaderMaterial = z.materials.table[Mat.JADE if glaze==0 else Mat.RED]
	if not _visit(0):
		return false
	if b.form!=form:
		tap(KEY_Q)
	if b.glaze!=glaze:
		tap(KEY_G)
	expect(b.item()==n and not z.workpiece.visible,"器形釉色选择 "+str(n))
	if not _use(0):
		return false
	expect(z.rooms.wet_patches.visible and z.carry.visible,"泥点与携行")
	if not _visit(1) or not _use(1):
		return false
	var lump: AABB = z.workpiece.mesh.get_aabb()
	z.advance_local(1.22)
	_touch(z.workpiece,z.rooms.wheel,"手轮")
	expect(z.workpiece.mesh.get_aabb()!=lump and absf(z.rooms.wheel.rotation.y)>0.1,"坯形与动作")
	var wheel_state: Dictionary = z.snapshot()
	var wheel_pose: Transform3D = z.workpiece.transform
	z.restore(wheel_state)
	expect(z.workpiece.transform.is_equal_approx(wheel_pose) and not z.carry.visible,"同一轮位回读")
	z.advance_local(1.13)
	if not _visit(2) or not _use(2):
		return false
	z.advance_local(0.32)
	var pos: Vector3 = z.rooms.benches[2].to_local(z.workpiece.global_position)
	expect(absf(pos.x-(-0.57+glaze*1.14))<0.001 and pos.y<0.991 and not z.carry.visible,"进对应釉缸")
	z.advance_local(0.33)
	expect(z.carry.visible and z.workpiece.mesh.surface_get_material(0)==expected,"釉缸出件")
	if not _visit(3) or not _use(3):
		return false
	var start := z.batch.intensity() as float
	z.advance_local(2.8)
	expect(b.phase==Batch.Phase.GLOW and b.intensity()>start,"一候至二候")
	z.advance_local(3.85)
	expect(b.phase==Batch.Phase.SOAK and z.stairs.peak_door.position.y<(1.39 if glaze else 1.80),"两种窑气与三候")
	z.advance_local(2.899)
	var before: Dictionary = z.snapshot()
	z.restore(before)
	expect(b.elapsed==2899 and b.issued==n,"保温临界复入")
	z.advance_local(0.001)
	if not _visit(4):
		return false
	expect(z.rooms.glint.visible and z.air.fading.visible and not z.carry.visible,"余炭与退火")
	z.advance_local(4.799)
	tap(KEY_E)
	expect(b.issued==n and b.phase==Batch.Phase.REST,"冷却末一毫秒拒取")
	z.advance_local(0.001)
	var item: MeshInstance3D = z.workpiece
	var mesh: ArrayMesh = item.mesh
	_touch(item,z.rooms.benches[4].get_node("19_营生"),"冷却台")
	var envelope := mesh.get_aabb()
	var signature := str(envelope.size)+"|"+str(P.FORMS[form][7])+"|"+str(Forms.profile(form)[8])
	unique_forms[signature] = true
	finished[mesh.get_instance_id()] = true
	expect(mesh.surface_get_material(0)==expected and not z.air.fading.visible and not z.rooms.glint.visible,"成品釉色和散热")
	if not _use(4):
		return false
	for j in range(7):
		tap(KEY_E)
	guest._update_tray()
	_touch(item,z.saucer,"携行托")
	expect(b.issued==n+1 and b.shelf[n]==1 and z.workpiece.mesh==mesh and z.carry.visible,"同一件入手 "+str(n))
	z.restore(before)
	expect(z.last_error.contains("旧快照") and b.issued==n+1,"旧状态不能再取")
	z.restore(z.snapshot())
	expect(z.last_error=="" and b.phase==Batch.Phase.HELD,"持盅恢复")
	if not _visit(5) or not _use(5):
		return false
	z.advance_local(0.71)
	expect(item.mesh!=mesh and z.broth_wisp.is_visible_in_tree(),"汤面和随盅热气")
	var broth_index := -1
	for k in range(item.mesh.get_surface_count()):
		if item.mesh.surface_get_material(k)==z.materials.table[Mat.BROTH]:
			broth_index = k
	if not expect(broth_index>=0,"实际汤面"):
		return false
	var soup: Array = item.mesh.surface_get_arrays(broth_index)
	var soup_ok := true
	for normal: Vector3 in soup[Mesh.ARRAY_NORMAL]:
		soup_ok = soup_ok and normal.y>0.93
	expect(soup_ok,"汤面朝上")
	var full: Mesh = item.mesh
	var state: Dictionary = z.snapshot()
	z.restore(state)
	expect(z.workpiece.mesh==full and b.served==n and b.issued==n+1,"满盏复入未落席")
	if not _visit(6) or not _use(6):
		return false
	var on_table: MeshInstance3D = z.served_dishes[form]
	_touch(on_table,z.rooms.benches[6].get_node("19_营生"),"小满席")
	expect(on_table.mesh==full and z.home_lamp.bell.mesh==mesh and not item.visible and not z.broth_wisp.visible,"席上汤和空铃同步无游离")
	expect(z.rooms.new_seam.visible and z.rooms.wet_patches.visible and z.served_dishes.size()==form+1 and b.served==n+1,"环境改变和落席件数")
	expect(guest.store.read_best().get("served")==n+1 and guest.store.messages.is_empty(),"实际轮替双册")
	print("物件 %02d · %s · %s，粗糙度 %.2f，成品包围 " % [n+1,P.FORMS[form][0],P.FIRES[glaze],expected.get_shader_parameter("roughness")],envelope.size,"，领/席 ",b.issued,"/",b.served)
	return issues.is_empty()

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	var good: bool = await boot()
	if good:
		walker = Walker.new(guest.district,guest.feet)
		good = _doors()
		for i in range(24):
			if not good:
				break
			good = _one(i)
		var materials: Array = guest.district.materials.table
		var jade: float = materials[Mat.JADE].get_shader_parameter("roughness")
		var red: float = materials[Mat.RED].get_shader_parameter("roughness")
		expect(absf(jade-red)>0.11,"两釉粗糙度有明确差别")
		print("入门 ",entry_count,"，出门 ",exit_count,"，实物循路 ",walker.steps," 步，足底落空 ",guest.feet.ungrounded)
		print("独立器形 ",unique_forms.size(),"，器釉实例 ",finished.size(),"，接触求交 ",supports,"，四向有效 ",ring_points,"/",supports*4,"，有效点最大间隙 %.4f mm" % (highest_gap*1000))
		expect(entry_count==7 and exit_count==7 and unique_forms.size()==12 and finished.size()==24 and supports==96,"全件、全门、全接触")
	await close_guest()
	if good and issues.is_empty():
		good = await boot()
		if good:
			var z = guest.district
			expect(z.batch.issued==24 and z.batch.served==24 and z.served_dishes.size()==12 and z.home_lamp.item==23,"整区卸载重进保留二十四席")
			expect(z.batch.shelf.count(1)==24 and not z.workpiece.visible,"一式一件，无游离副本")
			print("全册复入 · ",z.batch.shelf,"，桌上每形一席，末件 ",z.home_lamp.title)
		await close_guest()
	print("物件回归 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if good and issues.is_empty():
		print("19_OBJECTS_OK")
		quit(0)
	else:
		quit(1)
