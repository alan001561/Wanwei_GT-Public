extends "verify.gd"

# 只走盛汤后、落席、归灯这一段。沿用入口测试的根视口输入、步行和隔离双册。
const OTHER := 1 << 4
const MEMORY := 1 << 11
const LAMP_PATH := "19_窑街/19_小满归灯"
const OldStore = preload("res://19_demo/19_store.gd")
const DistrictScene = preload("res://districts/glass_deep/19_emberkiln/module.tscn")
const LEGACY_HASH := "a0022741e3ca056e02e4a24d94bbf10c18aa14ca1f1e643915029d1734ccacad"
var first_gen := 0
var read_gen := 0
var before_read: Dictionary
var after_read: Dictionary
var second_meal: Dictionary

func _old_book() -> bool:
	# 上一阶段入口回归生成的第 17 册副本。只读测试夹具，不查找试玩目录。
	var old := OldStore.new(true)
	old.folder = "res://tests/19_lamp_v1/"
	if not expect(FileAccess.get_sha256(old.path(1))==LEGACY_HASH,"旧版隔离册逐字节一致"):
		return false
	var original := old.read_best()
	if not expect(old.generation==17 and original.get("schema")==1 and original.get("served")==1 and original.get("seen")==0,"原始未读的第一版炉记可回读"):
		return false
	var z = DistrictScene.instantiate()
	z.restore(original)
	root.add_child(z)
	z.set_process(false)
	await physics_frame
	var lamp = z.home_lamp
	expect(z.last_error.is_empty() and lamp.item==3 and lamp.title=="柿子红折腰碗" and lamp.hanger.visible,"模块入树前读档可还原碗铃")
	expect(z.batch.issued==1 and z.batch.served==1 and z.batch.seen==0 and z.served_dishes.size()==1,"旧档无附加结算")
	var seen: Dictionary = {}
	for skin in lamp.skins:
		var tint: Color = skin.surface_get_arrays(0)[Mesh.ARRAY_COLOR][0]
		seen[tint.to_html()] = true
		expect(skin.surface_get_material(0) is ShaderMaterial,"灯绡沿用本组着色材质")
	expect(seen.size()==3,"素胎、青釉和红釉灯绡颜色彼此独立")
	z.set_focus(P.HOME)
	expect(z.inspect_home() and not z.inspect_home(),"无试玩层也只记一次")
	var done: Dictionary = z.snapshot()
	expect(done.seen==MEMORY and done.revision==original.revision+1,"炉记中只新增最后一个记忆位")
	z.restore(original)
	expect(not z.last_error.is_empty() and z.snapshot()==done and not z.inspect_home(),"旧快照不能抹去已读状态")
	z.restore(done)
	expect(z.last_error.is_empty() and lamp.elapsed==lamp.DURATION and not z.inspect_home(),"同一快照复入不补摆")
	expect(FileAccess.get_sha256(old.path(1))==LEGACY_HASH and not FileAccess.file_exists(old.path(0)),"旧测试副本始终只读")
	print("旧册兼容 · 原第 17 册 v1，入树前还原 ",lamp.title,"，已读变化 ",original.seen," → ",done.seen,"，灯罩颜色 ",seen.keys())
	z.queue_free()
	await process_frame
	return issues.is_empty()

func _serve_ready(book: RefCounted) -> bool:
	# 由原炉记生成可回读的第一版存档，不改件数、阶段或档案版本。
	for i in range(6):
		if not expect(book.commit(P.PREFIX+P.WORK[i][0],book.revision),"准备旧格式炉记 "+P.WORK[i][1]):
			return false
		book.advance(16.0)
	return expect(book.phase==Batch.Phase.FULL,"已盛汤，尚未落席")

func _light_matches(index: int, name: String) -> bool:
	var z = guest.district
	var lamp = z.home_lamp
	expect(z.hearth.find_children("19_小满归灯","Node3D",true,false).size()==1,"归灯只有一架")
	expect(lamp.find_children("19_回礼碗铃","MeshInstance3D",true,false).size()==1,"只有一个碗铃挂点")
	expect(lamp.item==index and lamp.title==name,"器形和釉名跟随已落席记录 "+name)
	if index<0:
		expect(lamp.shade.mesh==lamp.skins[0] and not lamp.glow.visible and not lamp.hanger.visible and lamp.bell.mesh==null,"未落席时素灯空挂")
	else:
		expect(lamp.shade.mesh==lamp.skins[1+index%2] and lamp.glow.visible!=z.low,"落席后灯绡和局部光")
		expect(lamp.hanger.is_visible_in_tree() and lamp.bell.mesh==z.pottery.bowl(index>>1,index%2,false),"同形同釉的空器倒悬")
		expect(lamp.bell.basis.y.dot(Vector3.DOWN)>0.999,"铃口向下")
		expect(lamp.bell.mesh!=z.served_dishes[index>>1].mesh,"灯下不复制盛汤实物")
		expect(not lamp.glow.shadow_enabled and lamp.glow.omni_range<=4.0,"局部光范围及投影开关")
	return issues.is_empty()

func _footing() -> bool:
	var z = guest.district
	var lamp = z.home_lamp
	expect(z.get_node("Return").position==P.HOME and z.get_node("Spawn").position==P.O,"原返回点和出生点")
	expect(z.blocked(lamp.position) and z.blocked(lamp.focus_point()),"灯柱和灯罩有碰撞")
	expect(absf(z.floor_height(lamp.position)-P.HOME.y)<0.001,"石座落在原地坪上")
	var blocked := 0
	for i in range(48):
		var a := TAU*i/48.0
		var p := P.HOME+Vector3(cos(a),0,sin(a))*1.839
		if z.blocked(p) or not lamp.in_reach(p):
			blocked += 1
	expect(blocked==0 and not z.blocked(P.HOME),"归灯操作圈净空")
	print("归灯操作圈 · 48 个周界查询点，阻挡 ",blocked,"，石座 ",lamp.position)
	return issues.is_empty()

func _empty_home() -> bool:
	var z = guest.district
	if not expect(z.get_node_or_null(LAMP_PATH)!=null,"归灯处保留未点的灯架"):
		return false
	if not _footing() or not _light_matches(-1,""):
		return false
	tap(KEY_R)
	if not go(7):
		return false
	tap(KEY_C)
	tick(24)
	expect(not guest.lamp_view and not z.inspect_home() and z.batch.seen==0 and guest.store.generation==0,"空席近看不记回礼")
	tap(KEY_C)
	tick(60)
	tap(KEY_E)
	expect(guest.completed and z.batch.issued==0 and z.batch.served==0 and z.batch.seen==0,"未共饮也能直接归灯")
	tap(KEY_E)
	z.set_process(false)
	return issues.is_empty()

func _first_table() -> bool:
	var z = guest.district
	var prior := Batch.new()
	prior.inspect(4)
	prior.choose_shape(1)
	prior.choose_glaze()
	if not _serve_ready(prior):
		return false
	z.restore(prior.snapshot())
	guest.refresh(true)
	if not expect(z.last_error.is_empty() and z.batch.issued==1 and z.batch.served==0,"恢复持汤状态"):
		return false
	if not _light_matches(-1,"") or not work(6,Batch.Phase.EMPTY):
		return false
	if not _light_matches(3,"柿子红折腰碗"):
		return false
	var ticket: int = z.batch.revision
	for i in range(12):
		tap(KEY_E)
	expect(z.batch.revision==ticket and z.batch.seen==OTHER and not z.inspect_home(),"席前连按及远距离都不能读灯")
	before_read = z.snapshot()
	first_gen = guest.store.generation
	if not go(7):
		return false
	print("首次归灯 · 已领 ",z.batch.issued,"，已席 ",z.batch.served,"，锔瓦 ",z.rooms.new_seam.visible,
			"，席上器物 ",z.served_dishes.size(),"，归灯处实体灯 ",z.hearth.find_children("19_小满归灯","Node3D",true,false).size())
	expect(guest.can_see_bell() and z.snapshot()==before_read and z.home_lamp.elapsed==z.home_lamp.DURATION,"路过未读，碗铃静止")
	tap(KEY_E)
	await process_frame
	await process_frame
	expect(guest.completed and guest.hud.regions.has("resume") and guest.hud.regions.has("leave"),"跳过近看仍有原归灯面板")
	expect(guest.store.generation==first_gen and guest.store.read_best().get("seen")==OTHER,"直接归灯不抢先置位")
	print("跳过近看 · 第 ",first_gen," 册，seen=",z.batch.seen,"，",z.home_lamp.title)
	return issues.is_empty()

func _framing() -> bool:
	var lamp = guest.district.home_lamp
	var eye: Camera3D = guest.eye
	var bounds: AABB = lamp.bell.get_aabb()
	var view := eye.get_viewport().get_visible_rect()
	var screen := Rect2(eye.unproject_position(lamp.bell.to_global(bounds.get_endpoint(0))),Vector2.ZERO)
	var in_front := true
	for i in range(8):
		var p: Vector3 = lamp.bell.to_global(bounds.get_endpoint(i))
		in_front = in_front and not eye.is_position_behind(p)
		screen = screen.expand(eye.unproject_position(p))
	var center := screen.get_center()/view.size
	var ratio := screen.size.x/view.size.x
	print("近看投影 · 中心 ",center,"，宽度占比 %.3f，镜距 %.3f m" % [ratio,guest.distance])
	expect(in_front and view.encloses(screen) and center.distance_to(Vector2(0.5,0.5))<0.18,"碗铃包围盒在近看视野内")
	expect(ratio>0.065 and ratio<0.43 and guest.distance>0.52,"碗铃可辨，镜头未贴入灯身")
	# 视野内仍可能被行笺盖住。按当前行笺实际绘制尺寸预留罗盘和居中留言带。
	var top: float = eye.unproject_position(lamp.hanger.global_position).y
	var tip: MeshInstance3D = lamp.tongue.get_child(0)
	var bottom := 0.0
	for i in range(8):
		bottom = maxf(bottom,eye.unproject_position(tip.to_global(tip.get_aabb().get_endpoint(i))).y)
	var gap_above: float = top-79.0*guest.hud.scale_ui
	var gap_below: float = view.size.y-190.0*guest.hud.scale_ui-bottom
	print("界面净距 · 绳结距罗盘 %.1f px，铜穗距留言 %.1f px" % [gap_above,gap_below])
	expect(gap_above>5 and gap_below>5,"绳结、碗沿和铜穗均避开行笺及留言")
	var ray := PhysicsRayQueryParameters3D.create(eye.global_position,lamp.bell.global_position,3)
	var hit := eye.get_world_3d().direct_space_state.intersect_ray(ray)
	var label := ""
	if not hit.is_empty():
		var body: CollisionObject3D = hit.collider
		label = str(body.shape_owner_get_owner(body.shape_find_owner(hit.shape)).name)
	expect(label.begins_with("19_归灯绡_"),"灯前无遮挡，视线先命中灯罩而非柱梁 "+label)
	return issues.is_empty()

func _read_once() -> bool:
	var z = guest.district
	var lamp = z.home_lamp
	if not expect(z.snapshot()==before_read and guest.store.generation==first_gen,"第一次复入仍为未读的上一席") or not _light_matches(3,"柿子红折腰碗"):
		return false
	tap(KEY_C)
	tick(12)
	expect(z.snapshot()==before_read and not guest.lamp_view,"远处近看不触发归灯")
	tap(KEY_C)
	tap(KEY_R)
	if not go(7):
		return false
	tap(KEY_L)
	tap(KEY_N)
	tick(96)
	expect(z.low and z.night>0.99 and not lamp.glow.visible and lamp.shade.is_visible_in_tree(),"低档暗场保留灯绡，关闭投光")
	if not _light_matches(3,"柿子红折腰碗"):
		return false
	var id: int = lamp.bell.get_instance_id()
	_key(KEY_C,true)
	_key(KEY_C,true,true)
	_key(KEY_C,true)
	_key(KEY_C,false)
	tick(15)
	var angle: float = lamp.hanger.rotation.z
	expect(guest.close_view and guest.lamp_view and guest.note.contains("我给你留灯") and guest.note.contains(lamp.title),"首次近看读到小满席回话")
	expect(absf(angle)>0.025 and absf(lamp.tongue.rotation.z)>0.01,"首次近看碗铃和铜舌摆动")
	after_read = z.snapshot()
	var expected := before_read.duplicate(true)
	expected.seen = OTHER|MEMORY
	expected.revision += 1
	read_gen = guest.store.generation
	expect(after_read==expected and read_gen==first_gen+1,"只置一个记忆位并存一次，件数和旧记忆不变")
	print("主动近看 · 第 ",read_gen," 册，seen=",after_read.seen,"，铃摆 %.4f rad，" % angle,guest.note)
	tap(KEY_C)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	expect(guest.close_view and lamp.hanger.rotation.z==angle and lamp.elapsed>0.24 and not guest.note.contains("我给你留灯"),"余摆中手柄重看不从头触发")
	tick(42)
	if not _framing():
		return false
	tap(KEY_L)
	tap(KEY_N)
	tick(168)
	expect(not z.low and z.night<0.01 and lamp.glow.visible,"高档和明场恢复")
	expect(lamp.hanger.rotation.z==0.0 and lamp.tongue.rotation.z==0.0,"余摆结束后回正")
	await process_frame
	await process_frame
	if not expect(guest.hud.regions.has("look"),"归灯近看热区可点"):
		return false
	var look_at: Vector2 = guest.hud.regions.look.get_center()*guest.hud.scale_ui
	for i in range(2):
		finger(3,look_at,true)
		finger(3,look_at,false)
		tick(4)
	expect(guest.close_view and guest.lamp_view and not z.inspect_home() and lamp.elapsed==lamp.DURATION,"触摸及反复调用不再摆动")
	for i in range(8):
		tap(KEY_C)
		tap(KEY_F5)
	expect(z.snapshot()==after_read and guest.store.generation==read_gen and lamp.bell.get_instance_id()==id,"重复近看和保存不增册、不换节点")
	tap(KEY_E)
	await process_frame
	await process_frame
	expect(guest.completed and guest.store.read_best().get("seen")==(OTHER|MEMORY),"近看时直接归灯，读回已看状态")
	return issues.is_empty()

func _next_meal() -> bool:
	var z = guest.district
	var lamp = z.home_lamp
	if not expect(z.snapshot()==after_read and guest.store.generation==read_gen,"第二次复入保留首次近看") or not _light_matches(3,"柿子红折腰碗"):
		return false
	var original_id: int = lamp.bell.get_instance_id()
	tap(KEY_R)
	if not go(7):
		return false
	pad(JOY_BUTTON_LEFT_SHOULDER)
	tick(48)
	expect(guest.lamp_view and not guest.note.contains("我给你留灯") and lamp.elapsed==lamp.DURATION and z.snapshot()==after_read,"重进重看不重播首次回话")
	expect(guest.store.generation==read_gen and lamp.hanger.rotation.z==0.0,"复入时不补写、不补摆")
	tap(KEY_C)
	tick(60)
	var next := Batch.new()
	if not expect(next.restore(after_read) and next.choose_shape(1) and next.choose_glaze(),"新炉换形换釉") or not _serve_ready(next):
		return false
	z.restore(next.snapshot())
	guest.refresh(true)
	if not _light_matches(3,"柿子红折腰碗"):
		return false
	tap(KEY_C)
	tick(36)
	expect(not guest.lamp_view and guest.hands and guest.distance<0.84 and z.batch.issued==2 and z.batch.served==1,"持新汤先看托盘，未落席不换铃")
	tap(KEY_C)
	tap(KEY_R)
	if not go(6):
		return false
	tap(KEY_E)
	tap(KEY_E)
	second_meal = z.snapshot()
	expect(second_meal.served==2 and second_meal.issued==2 and second_meal.last==4 and second_meal.seen==(OTHER|MEMORY),"第二席只结算一次")
	if not _light_matches(4,"松石青竹节杯"):
		return false
	expect(lamp.bell.get_instance_id()==original_id and lamp.elapsed==lamp.DURATION,"落席原位换铃，首次记忆不重置")
	if not go(7):
		return false
	tap(KEY_C)
	tick(48)
	expect(guest.note.contains("松石青竹节杯") and lamp.elapsed==lamp.DURATION,"再次近看显示新釉与新形")
	if not _framing():
		return false
	tap(KEY_E)
	print("换炉复核 · 新汤落席前为柿子红折腰碗，落席后为",lamp.title,"，已领 ",second_meal.issued,"，共饮 ",second_meal.served,"，seen=",second_meal.seen)
	return expect(guest.completed and guest.store.read_best().get("last")==4,"第二席完成归灯") and issues.is_empty()

func _final_read() -> bool:
	var z = guest.district
	var n: int = guest.store.generation
	for i in range(3):
		z.restore(guest.store.read_best())
	expect(z.last_error.is_empty() and z.snapshot()==second_meal and guest.store.generation==n,"第三次复入及重复恢复均稳定")
	expect(z.served_dishes.size()==2 and not z.workpiece.visible and z.home_lamp.elapsed==z.home_lamp.DURATION,"两席一铃，未补发在制品")
	print("最终读档 · 第 ",n," 册，",guest.store.folder,"，归灯记忆 ",z.batch.seen)
	return _light_matches(4,"松石青竹节杯")

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		printerr("归灯复测仅限无窗口运行")
		quit(2)
		return
	var entry: String = ProjectSettings.get_setting("application/run/main_scene","")
	if not expect(entry==DemoPath,"原有主场景路径"):
		quit(1)
		return
	scene = load(entry) as PackedScene
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	var passed: bool = await _old_book()
	if passed:
		passed = await boot()
	if passed:
		passed = _empty_home() and await _first_table()
	await close_guest()
	if passed:
		passed = await boot() and await _read_once()
		await close_guest()
	if passed:
		passed = await boot() and _next_meal()
		await close_guest()
	if passed:
		passed = await boot() and _final_read()
		await close_guest()
	print("固定步长推进 ",total_steps," 步，跨次实走 %.3f m，静态内存抽样最大 " % total_travel,last_mem," bytes")
	print("归灯近景 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if passed and issues.is_empty():
		print("19_LAMP_OK")
	quit(int(not passed or not issues.is_empty()))
