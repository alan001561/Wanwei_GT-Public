extends SceneTree

# 本脚本只投递试玩层输入、调用演示和区块原有帧函数。
# 禁止赋值玩家坐标、湿度、背包，禁止直接调用种收和交付方法。
const Main = preload("res://demo/16_guest.tscn")
const Base := "res://districts/glass_deep/16_cloudwell/"
const Plan = preload(Base+"16_plan.gd")
const W = preload(Base+"16_water.gd")
const Trial := "res://.cloudwell16/test_demo/"
const DT := 1.0/60.0
var g
var w
var stage: String
var errors:=0
var checks:=0
var frames:=0
var injections:=0
var visits: Array[String]=[]
var walked:=0.0
var before_visitor: Dictionary
var largest:=0.0
var mounted:={"models":{},"audio":{},"shaders":{}}

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	stage=args[0] if not args.is_empty() else "all"
	call_deferred("test")

func check(ok: bool,msg: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<=12:
			printerr("失败 · ",msg," 当前 ",where())

func where() -> String:
	if is_instance_valid(g) and g.is_node_ready():
		return "%s @ %s / %s"%[g.mode,str(g.pivot.position-Plan.SPAWN),str(g.nearest.get("id","沿途"))]
	return "尚未进入"

func fingerprint() -> Dictionary:
	var report:={}
	for i in 2:
		var f:="res://.cloudwell16/guest/16_journey_%d.json"%i
		report[i]=FileAccess.get_sha256(f) if FileAccess.file_exists(f) else "-"
	return report

func note_material(material: Material) -> void:
	if material is ShaderMaterial and material.shader!=null:
		mounted.shaders[material.shader.resource_path.get_file()]=true
	else:
		check(false,"已挂接表面缺专用材质")

func note_resources() -> void:
	# 仅统计已经挂入场景的节点和实际选中的 MultiMesh 档位。声音按已加载音源计。
	var land=g.district.land
	for id in land.visible_items:
		if mounted.models.has(id):
			continue
		var mi: MeshInstance3D=land.visible_items[id]
		check(mi.is_inside_tree() and mi.mesh.resource_path==Base+"models/16_"+id+".res","场景网格 "+id)
		mounted.models[id]=true
		for i in mi.mesh.get_surface_count():
			note_material(mi.get_active_material(i))
	for plot in land.gardens:
		var active: Mesh=plot.node.multimesh.mesh
		var id: Variant=plot.meshes.find_key(active)
		if id==null or mounted.models.has(id):
			continue
		check(plot.node.is_inside_tree() and land.templates.has(id),"穗田实际选中 "+str(id))
		mounted.models[id]=true
		for i in active.get_surface_count():
			note_material(active.surface_get_material(i))
	for key16 in g.district.sound.bank:
		var audio: AudioStreamWAV=g.district.sound.bank[key16]
		if is_instance_valid(audio):
			mounted.audio[audio.resource_path.get_file()]=true

func report_resources() -> void:
	var list:={}
	for category in mounted:
		var ids: Array=mounted[category].keys()
		ids.sort()
		list[category]=ids
	print("引擎资源记录 ",JSON.stringify(list))

func spawn() -> void:
	g=Main.instantiate()
	g.logbook.folder=Trial
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.district.set_process(false)
	w=g.district.water
	await physics_frame
	await physics_frame
	check(g.pivot.position==Plan.SPAWN and w.meal==W.Meal.EMPTY and not w.joined,"新客出生")
	check(g.logbook.folder==Trial and g.logbook.folder!=g.logbook.LIVE,"测试卷隔离")
	check(g.camera.current and g.arm.spring_length>1 and g.hud.guest==g,"镜头、手记")
	check(g.directions.graph.get_point_count()>1000,"三维路线建立")

func release_scene() -> void:
	walked+=g.travel
	g.queue_free()
	await process_frame
	await process_frame

func send(e: InputEvent) -> void:
	root.push_input(e,true)
	injections+=1

func key(code: Key, down: bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	send(e)

func tap(code: Key) -> void:
	key(code,true)
	key(code,false)
	# 切页会恢复自动帧，测试仍用固定步长推进。
	g.district.set_process(false)

func axis(index: JoyAxis,value: float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=index
	e.axis_value=value
	send(e)

func analog(v: float) -> float:
	if absf(v)<.001:
		return 0.0
	return clampf(v*.82+.18*signf(v),-1,1)

func step(n:=1) -> void:
	for j in n:
		var before: Vector3=g.pivot.position
		g._physics_process(DT)
		g._process(DT)
		if g.has_focus and g.mode=="play":
			g.district._process(DT)
		var after: Vector3=g.pivot.position
		var jump:=before.distance_to(after)
		largest=maxf(largest,jump)
		check(jump<.22,"单步位移 %.5f 超界"%jump)
		check(not g.district.blocked(after) and absf(after.y-g.district.floor_height(after))<.013,"脚下无落点")
		frames+=1

func stop() -> void:
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_LEFT_Y,0)
	key(KEY_SHIFT,false)
	step(16)

func move_toward_local(dest: Vector3) -> void:
	var delta: Vector3=Plan.SPAWN+dest-g.pivot.position
	delta.y=0
	var amount:=clampf(delta.length()*.61,.108,1.0)
	var v:=delta.normalized().rotated(Vector3.UP,-g.yaw)*amount
	axis(JOY_AXIS_LEFT_X,analog(v.x))
	axis(JOY_AXIS_LEFT_Y,analog(v.z))
	step()

func go(dest: Vector3, label: String, limit:=800) -> bool:
	for i in limit:
		if g.pivot.position.distance_to(Plan.SPAWN+dest)<.20:
			stop()
			return true
		move_toward_local(dest)
	stop()
	check(false,"走不到 "+label+" "+str(dest))
	return false

func follow(id: String,limit:=2000) -> bool:
	step(7)
	check(g.guide.id==id,"当前指引 "+str(g.guide.get("id"))+"，应指向 "+id)
	var time:=0
	while time<limit:
		if g.nearest.get("id","")==id and g.guide.distance<1.24:
			stop()
			check(g.nearest.get("id")==id,"刹停仍在交互范围")
			print("循路抵达 · ",where(),"，步行 %.2f 米"%g.travel)
			return true
		move_toward_local(g.guide.p-Plan.SPAWN)
		time+=1
	stop()
	check(false,"跟随实机引导超时 "+id+" 路标位置 "+str(g.guide.p-Plan.SPAWN))
	return false

func use(event: String,success:=true) -> void:
	tap(KEY_E)
	check(g.last_reply.get("event","?")==event and g.last_reply.get("ok")==success,"交互预期 "+event+" 结果 "+str(g.last_reply))
	if success:
		visits.append(event)

func fresh() -> void:
	key(KEY_W,true)
	step(12)
	check(g.travel>.35 and g.pivot.position.z<Plan.SPAWN.z,"开局即走")
	key(KEY_W,false)
	step(12)
	if not follow("16_cloudwell/story/00"):
		return
	use("join")
	use("",false)
	check(w.joined and g.district.land.visible_items.mended.visible,"接槽实物")
	if not follow("16_cloudwell/field/00"):
		return
	while w.elapsed_ms<8250 and errors==0:
		step(1)
	if errors>0:
		return
	check(w.tier()==2 and w.wet[5]>0 and w.wet[6]==0,"水在第二级")
	use("harvest")
	use("",false)
	check(w.grain==1 and w.clipped==1 and g.district.land.gardens[0].cut,"收割幂等")
	tap(KEY_F5)
	var saved: Array=g.logbook.records()
	check(not saved.is_empty() and saved[0].p.distance_to(g.pivot.position)<.002 and saved[0].state.elapsed_ms==w.elapsed_ms,"二级手动保存")
	print("二级存卷 · ",g.district.snapshot()," 脚下 ",g.pivot.position)

func resume() -> void:
	var saved: Array=g.logbook.records()
	check(not saved.is_empty(),"读到上个进程的隔离卷")
	if saved.is_empty():
		return
	tap(KEY_F9)
	var live: Dictionary=g.district.snapshot()
	var record: Dictionary=saved[0].state
	check(g.pivot.position.distance_to(saved[0].p)<.002,"重启位置一致")
	check(live.size()==record.size() and W.validate(record)=="","齐备的卷记录")
	# Godot 的 JSON 数值在解析后是浮点。整数域先经过 whole 检验，再逐值比对。
	for k in W.KEYS:
		if k=="wet":
			for i in 12:
				check(live.wet[i]==int(record.wet[i]),"读回 wet[%d]"%i)
		elif k=="joined" or k=="owner":
			check(live[k]==record[k],"读回 "+k)
		else:
			check(live[k]==int(record[k]),"读回 "+k)
	print("卷内与内存数值类型 · ",type_string(typeof(record.elapsed_ms))," → ",type_string(typeof(live.elapsed_ms)),"，重入位差 ",g.pivot.position.distance_to(saved[0].p))
	print("二级读回 · ",g.district.snapshot()," 脚下 ",g.pivot.position)
	check(w.tier()==2 and w.wet[3]>w.wet[4] and w.wet[4]>w.wet[5] and w.wet[6]==0,"重入无跳级")
	use("",false)
	check(w.grain==1 and w.clipped==1,"重入不可多领")
	if not follow("16_cloudwell/story/05"):
		return
	use("cook")
	use("",false)
	check(w.meal==W.Meal.COOKING and g.district.land.visible_items.rice_steam.visible,"白汽已起")
	step(249)
	use("",false)
	step(5)
	use("take")
	use("",false)
	step(2)
	check(g.district.land.visible_items.rice_tray.visible and w.grain==0,"携饭离灶")
	if not follow("16_cloudwell/story/01"):
		return
	use("share")
	use("",false)
	step(3)
	check(w.meal==W.Meal.SHARED and g.district.land.visible_items.second_setting.visible and not g.district.land.visible_items.rice_tray.visible,"同席上桌")
	if not follow("16_cloudwell/return"):
		return
	use("finish")
	check(g.mode=="end" and g.logbook.records()[0].state.meal==W.Meal.SHARED,"返回点保存并结束")
	print("送饭存退 · ",where(),"，",g.district.snapshot())

func reopen() -> void:
	tap(KEY_F9)
	step(2)
	check(w.meal==W.Meal.SHARED and g.district.land.gardens[0].cut and g.district.land.visible_items.second_setting.visible,"重开仍有碗筷、割茬")
	check(g.nearest.get("kind")=="return" and g.mode=="play","重入站位")
	check(w.grain==0 and w.clipped==1 and w.tier()==4,"收支守恒")
	print("第三次进入 · ",where()," 已同席，第一块留茬 ",g.district.land.gardens[0].cut)

func test() -> void:
	before_visitor=fingerprint()
	var started:=Time.get_ticks_msec()
	for phase in ["fresh","resume","reopen"]:
		if stage!="all" and stage!=phase:
			continue
		await spawn()
		match phase:
			"fresh": fresh()
			"resume": resume()
			"reopen": reopen()
		await release_scene()
		if errors>0:
			break
	check(phase_allowed(),"测试阶段")
	check(before_visitor==fingerprint(),"访客双卷未写")
	print("输入旅程 · ",stage,"，",frames," 个固定帧，",injections," 次输入，步行 %.2f 米，最远单步 %.4f 米"%[walked,largest])
	print("经过 ",visits,"，",checks," 次检查，失败 ",errors,"，耗时 ",Time.get_ticks_msec()-started," 毫秒，访客卷摘要未变 ",before_visitor==fingerprint())
	quit(1 if errors else 0)

func phase_allowed() -> bool:
	return stage in ["all","fresh","resume","reopen"]
