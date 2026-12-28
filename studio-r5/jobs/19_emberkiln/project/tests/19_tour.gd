extends "verify.gd"

# 直接从行路图的绘制区域起步，沿试玩控制器行走。每次跨站都在上一站原地出发。
const Story = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const Sight = preload("19_sight.gd")
const ORDER := [0,1,2,4,10,8,5,7,9,3,6,11]
var book: Dictionary
var visual_count := 0
var meters := 0.0
var taps := 0
var trouble := 0
var views := 0
var sample_hits := 0
var samples := 0

func _drawn() -> void:
	await process_frame
	await process_frame

func _pick(i: int) -> bool:
	tap(KEY_M)
	await _drawn()
	if not expect(guest.hud.map_open and not guest.hud.regions.has("action"),"行路图隔离操作"):
		return false
	if i==0:
		for n in range(12):
			for prefix in ["story_","story_pin_"]:
				var name: String = prefix+str(n)
				if not expect(guest.hud.regions.has(name),"可点 "+name):
					return false
				var r: Rect2 = guest.hud.regions[name]
				expect(Rect2(Vector2.ZERO,guest.hud.viewport_size).encloses(r),"标记在画幅内 "+name)
				expect(guest.hud.hit_at(r.get_center()*guest.hud.scale_ui)==name,"命中无重叠 "+name)
		pad(JOY_BUTTON_DPAD_UP)
		expect(guest.map_cursor==11,"手柄从首行回到末行")
		tap(KEY_DOWN)
		tap(KEY_ENTER)
	else:
		var region := ("story_" if i%2==1 else "story_pin_")+str(i)
		var hit: Vector2 = guest.hud.regions[region].get_center()*guest.hud.scale_ui
		if i%2:
			finger(0,hit,true)
			finger(0,hit,false)
		else:
			click_at(hit)
	expect(not guest.hud.map_open and guest.finger_left<0 and guest.finger_look<0 and not guest.dragging,"收图不丢输入")
	var same: bool = guest.destination==1 if i==11 else guest.story_goal==i
	return expect(same and not guest.walking_guide,"选路但不代替玩家行走 "+Story.title(i))

func _journey(i: int) -> bool:
	if not await _pick(i):
		return false
	var prev: Dictionary = guest.district.snapshot()
	var before: float = guest.feet.travelled
	tap(KEY_SPACE)
	var n := 0
	# 15 Hz 仅用来推进路标与镜头。胶囊按每步不超过 0.138 米细分。
	while guest.walking_guide and n<11000:
		guest._physics_process(1.0/15.0)
		n += 1
	tick(5)
	var landed: bool = guest.on_return if i==11 else guest.story_near==i
	meters += guest.feet.travelled-before
	print("沿图 %02d · %s · %s → " % [i+1,Story.route(i),Story.title(i)],guest.feet.position,"，%.3f m，" % (guest.feet.travelled-before),guest.prompt)
	expect(guest.district.snapshot()==prev,"经过不触发 "+str(i))
	if not expect(landed and n<11000 and not guest.walking_guide,"循路 "+Story.title(i)+" "+guest.note+"，最后碰撞 "+guest.feet.last_solid):
		return false
	return true

func _framed(i: int) -> bool:
	var z = guest.district
	var c: Camera3D = guest.eye
	var model: MeshInstance3D = z.memories.tokens[i]
	var view := c.get_viewport().get_visible_rect()
	var top: float = 79.0*guest.hud.scale_ui
	var bottom: float = view.size.y-223.0*guest.hud.scale_ui
	var box := model.get_aabb()
	var center := model.to_global(box.get_center())
	var screen := Rect2(c.unproject_position(center),Vector2.ZERO)
	for j in range(8):
		var q := model.to_global(box.get_endpoint(j))
		screen = screen.expand(c.unproject_position(q))
		expect(not c.is_position_behind(q),"进镜 "+str(i))
	var ray := PhysicsRayQueryParameters3D.create(c.global_position,center,3)
	var over := c.get_world_3d().direct_space_state.intersect_ray(ray)
	var label := ""
	if not over.is_empty():
		var body: CollisionObject3D = over.collider
		label = str(body.shape_owner_get_owner(body.shape_find_owner(over.shape)).name)
		expect(label.begins_with("19_"+Story.title(i)) or label.begins_with("19_挂架"),"视线遮挡 "+label)
	print("  变化件投影 ",screen,"，距顶 %.1f px，距叙事带 %.1f px，镜距 %.3f m，射线 " % [screen.position.y-top,bottom-screen.end.y,guest.distance],label)
	if not expect(view.encloses(screen) and screen.position.y-top>2.0 and bottom-screen.end.y>2.0 and screen.size.length()>29.0,"变化件在可读范围 "+Story.title(i)):
		trouble += 1
	if not expect(guest.distance>1.35 and guest.eye.fov<39,"近看距离 "+str(i)):
		return false
	# 从真实变化件的均匀分布三角面上各取一个重心，核对沿视线最先到达的实物。
	# 同件靠前的面也算可见。案架、未变的底物和其它实体会截断射线。
	var sight := Sight.new(z)
	var tris := model.mesh.get_faces()
	var clear := 0
	var occluders := {}
	for j in range(24):
		var k := floori((j+0.5)*tris.size()/72.0)*3
		var p := model.to_global((tris[k]+tris[k+1]+tris[k+2])/3.0)
		var obstacle := sight.trace(c.global_position,p)
		if obstacle.is_empty() or obstacle.name==str(z.get_path_to(model)):
			clear += 1
		else:
			var name: String = obstacle.name.get_file()
			occluders[name] = int(occluders.get(name,0))+1
	print("  变化件实面通视 ",clear,"/24，前景 ",occluders)
	if not expect(clear>=12,"近看至少半数采样看见变化件实面 "+Story.title(i)):
		trouble += 1
	sample_hits += clear
	samples += 24
	views += 1
	return true

func _read(i: int) -> bool:
	var z = guest.district
	var prev: Dictionary = z.snapshot()
	var saved: int = guest.store.generation
	expect(not z.inspect_site(-1) and not z.inspect_site(11) and not z.inspect_site((i+1)%11),"异地与越界不能操作 "+str(i))
	if i!=11:
		expect(z.memories.kiosks[i].is_visible_in_tree() and not z.memories.tokens[i].visible,"到场未读实物 "+str(i))
		expect(z.blocked(z.memories.kiosks[i].position),"有碰撞 "+str(i))
		tap(KEY_L)
		expect(z.memories.kiosks[i].is_visible_in_tree() and z.memories.details[i].visible!=z.low,"可卸饰件 "+str(i))
	if i%3==0:
		_key(KEY_C,true)
		_key(KEY_C,true,true)
		_key(KEY_C,true)
		_key(KEY_C,false)
	elif i%3==1:
		pad(JOY_BUTTON_LEFT_SHOULDER)
	else:
		await _drawn()
		var look_at: Vector2 = guest.hud.regions.look.get_center()*guest.hud.scale_ui
		finger(3,look_at,true)
		finger(3,look_at,false)
	taps += 1
	tick(10)
	var expected := prev.duplicate(true)
	expected.seen |= 1<<i
	expected.revision += 1
	if not expect(guest.close_view and z.snapshot()==expected and guest.store.generation==saved+1,"首次只写一位 "+Story.title(i)):
		return false
	if i==11:
		expect(guest.lamp_view and guest.note.contains("我给你留灯") and z.home_lamp.elapsed<0.19,"原有回礼衔接")
	else:
		var token: MeshInstance3D = z.memories.tokens[i]
		expect(guest.story_view==i and guest.note==Story.ROWS[i][5] and token.is_visible_in_tree(),"来由和实物同一站 "+str(i))
		expect(z.memories.moving==i and token.transform!=z.memories.poses[i],"首看反馈 "+str(i))
		expect(not z.inspect_site(i) and token.transform!=z.memories.poses[i],"连按不中断 "+str(i))
		visual_count += 1
	tick(61)
	if i!=11:
		expect(z.memories.moving==-1 and z.memories.tokens[i].transform==z.memories.poses[i],"反馈稳定 "+str(i))
		if not _framed(i):
			return false
	for j in range(3):
		tap(KEY_C)
		tap(KEY_C)
		expect(z.memories.moving==-1 and (i==11 or guest.note==Story.ROWS[i][6]),"重看不重播 "+str(i))
		tap(KEY_F5)
	expect(z.snapshot()==expected and guest.store.generation==saved+1,"重看不结算 "+str(i))
	# JSON 数值解析为浮点，先经正式读档路径校验和转入强类型炉记。
	var decoded := Batch.new()
	expect(decoded.restore(guest.store.read_best()) and decoded.snapshot()==expected,"回读本册 "+str(i))
	tap(KEY_C)
	tick(77)
	book = expected
	return true

func _fresh() -> bool:
	var z = guest.district
	var m = z.memories
	expect(m.kiosks.size()==11 and m.toes.size()==44,"十一处四脚落地")
	var error := 0.0
	for p in m.toes:
		var h: float = z.floor_height(p)
		expect(is_finite(h),"脚下有地面 "+str(p))
		error = maxf(error,absf(p.y-h))
	expect(error<0.0002,"每只案脚接实")
	print("路案脚底 44 点，最大高度差 %.6f m" % error)
	expect(z.batch.seen==0 and m.mask==0 and not z.inspect_site(0),"出生无预读")
	for i in range(7):
		if not work(i,[1,2,4,5,10,11,0][i]):
			return false
		if i==3:
			z.advance_local(15.0)
		if i==0:
			guest.follow_story(0)
			tap(KEY_SPACE)
			for n in range(480):
				if not guest.walking_guide:
					break
				tick()
			expect(guest.story_near==0 and guest.hands and not z.inspect_site(0),"携土不抢手")
			tap(KEY_C)
			tick(45)
			expect(guest.story_view<0 and guest.distance<0.86 and z.batch.seen==0,"持物优先近看托盘")
			tap(KEY_C)
			guest.set_route(0)
	expect(z.batch.served==1 and z.batch.issued==1 and z.batch.seen==0,"共饮后十二处均可自主阅读")
	return issues.is_empty()

func _restored() -> bool:
	var z = guest.district
	var n: int = guest.store.generation
	expect(z.snapshot()==book and z.memories.moving==-1 and z.home_lamp.elapsed==z.home_lamp.DURATION,"复入不重放")
	for i in range(11):
		expect(z.memories.tokens[i].visible==bool(book.seen & (1<<i)) and z.memories.tokens[i].transform==z.memories.poses[i],"逐处记忆 "+str(i))
	var rollback := book.duplicate(true)
	rollback.seen = 0
	rollback.revision += 1
	z.restore(rollback)
	expect(z.snapshot()==book and z.last_error.contains("/seen"),"新序号不得消除已读位")
	for repeat in range(3):
		z.restore(book)
	expect(z.last_error.is_empty() and z.snapshot()==book and guest.store.generation==n,"重复恢复不补写")
	print("复入 · 第 %d 册，seen=%d，已读 %d/12，已领 %d，落席 %d" % [n,book.seen,Story.total(book.seen),book.issued,book.served])
	return issues.size()==trouble

func _run() -> void:
	deadline = Time.get_ticks_msec()+165000
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	var good: bool = await boot() and _fresh()
	if good:
		for slot in range(ORDER.size()):
			var i: int = ORDER[slot]
			if not await _journey(i) or not await _read(i):
				good = false
				break
			if slot==2 and issues.is_empty():
				# 先在三处支线打过招呼，再从真实双册载回，继续去远路。
				await close_guest()
				if not await boot() or not _restored():
					good = false
					break
	if good:
		tap(KEY_E)
		expect(guest.completed and book.seen==4095 and guest.store.read_best().served==1,"十二位齐全归灯")
	await close_guest()
	if good and issues.is_empty():
		good = await boot() and _restored()
		if good:
			var n: int = guest.store.generation
			good = await _journey(0)
			tap(KEY_E)
			tick(32)
			expect(guest.story_view==0 and guest.district.memories.moving==-1 and guest.store.generation==n and guest.district.snapshot()==book,"退档重进后 E 只复看")
			guest.set_route(1)
			if good:
				good = go(7)
				tap(KEY_E)
				expect(guest.completed and guest.store.generation==n,"无重复存档")
		await close_guest()
	print("沿图探访 · 初次 ",taps," 处，新增变化件 ",visual_count,"，投影 ",views,"，跨次循路 %.3f m（不加计去重长度）" % meters)
	print("变化件实面通视 ",sample_hits,"/",samples,"，不含归灯，几何采样不代表像素覆盖率")
	print("故事回归 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if good and issues.is_empty() and taps==12 and visual_count==11 and views==11:
		print("19_TOUR_OK")
		quit(0)
	else:
		quit(1)
