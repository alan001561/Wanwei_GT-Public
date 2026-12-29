extends SceneTree
## 本组正式轻量验收。与项目同目录的 .30_tests 只接收独立编号的测试册。
const Trial=preload("res://tests/30_travel_case.gd")
const Famine=preload("res://tests/30_famine.gd")
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const Ledger=preload("res://demo/30_journal.gd")
const Eco=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const P:=Map.NS
const B:=Map.BASE
var t:Trial
var fail:=0
var total:=0

func _initialize() -> void:
	call_deferred("run")

func _expect(ok: bool, line: String) -> bool:
	total+=1
	if not ok:
		fail+=1
		printerr("未通过 · ",line)
	return ok

func _new_book(label: String) -> String:
	var book:="t%d_%d_%s"%[OS.get_process_id(),Time.get_ticks_usec(),label]
	while DirAccess.dir_exists_absolute(Ledger.TEST+book): book+="_"
	return book

func _finish_trial() -> void:
	await t.leave()
	total+=t.checks
	fail+=t.fails
	t=null

func _write_fault(book: Ledger, name: String, text: String) -> bool:
	var full:=book.directory.path_join(name)
	if not full.begins_with(Ledger.TEST) or FileAccess.file_exists(full): return false
	var fd:=FileAccess.open(full,FileAccess.WRITE)
	if fd==null: return false
	fd.store_string(text)
	fd.flush()
	var ok:=fd.get_error()==OK
	fd.close()
	return ok

func _winter_disk() -> void:
	t=Trial.new(self,_new_book("flower"))
	if not await t.enter():
		await _finish_trial()
		return
	var main=t.scene
	var sim=main.region.sim
	for j in 3: sim.act("use",P+"seasons")
	sim.act("use",P+"marten")
	for k in sim.gardens: sim.act("use",k)
	t.advance(24.)
	var garden=main.region.village
	var first:String=P+"first"
	var sleeper=main.region.atlas.mesh("fern1")
	for k in sim.gardens:
		_expect(garden.beds[k].patch.multimesh.mesh==sleeper,"休花畦不再显示盛花 "+k)
	_expect(not garden.pollen.visible,"全区休花时没有产蜜引线")
	_expect("本季休花" in main.guide.prompt(main.region,first,false,false)[1],"休花反馈可辨")
	_expect(main.save_game(),"冬季休花留档 "+main.journal.error)
	var winter:=main.journal.opened as String
	var cold:Dictionary=sim.snapshot()
	t.advance(74.)
	_expect(sim.total_honey()==12,"休花储备不变")
	_expect(main.load_game() and sim.snapshot()==cold,"冬季缺花回读逐字段一致")
	_expect(garden.beds[first].patch.multimesh.mesh==sleeper and not garden.pollen.visible,"休花外观跟随回读")
	sim.act("use",P+"seasons")
	t.advance(0.)
	_expect(garden.beds[first].patch.multimesh.mesh==main.region.atlas.mesh("bloom0") and garden.pollen.visible,"原畦转春重新开花")
	_expect(main.load_game() and sim.s==cold and garden.beds[first].patch.multimesh.mesh==sleeper,"冬卷覆盖春景，不损失花期")
	for j in 3: sim.act("choose")
	sim.act("use",P+"first")
	t.advance(41.3)
	_expect(garden.beds[first].patch.multimesh.mesh==main.region.atlas.mesh("bloom3") and garden.pollen.visible,"冬补雪绒蔷重现花粉路")
	var g:Dictionary=sim.resident(P+"arch")
	_expect(g.stock==16 and g.pending==2,"满箱前两份待封")
	_expect(main.save_game(),"最后两份待封可保存 "+main.journal.error)
	t.advance(2.21)
	_expect(g.stock==18 and sim.act("use",P+"arch").ok,"封满后能取")
	_expect(main.load_game(),"恢复至十六加二")
	t.advance(2.2)
	_expect(sim.resident(P+"arch").stock==18 and sim.s.honey==0 and sim.s.gathered==0,"读档不叠加背包")
	_expect(main.save_game() and main.load_game(),"满箱跨磁盘")
	_expect(sim.act("use",P+"arch").ok and not sim.act("use",P+"arch").ok and sim.s.honey==14,"磁盘恢复后只收十四份")
	t.advance(8.7)
	_expect(sim.act("use",P+"arch").ok and sim.s.honey==17,"尾花三份入袋")
	_expect(not garden.pollen.visible and garden.beds[first].patch.multimesh.mesh==sleeper,"末趟采完后不提示旧花路")
	_expect(main.save_game(),"花谢保存")
	var last_ok:String=main.journal.opened
	var old:Dictionary=main.record()
	var invalid:Dictionary=old.duplicate(true)
	invalid.feet=[8192,-99,4096]
	_expect(not main.journal.write(invalid,main.region) and main.journal.error.contains("feet"),"拒绝悬空落点")
	invalid.feet=[8192,-228,4096]
	invalid.district.ecology.colonies[0].erase("stock")
	var bad_payload:=JSON.stringify(invalid,"",true,true)
	var wrong:=JSON.stringify({"payload":bad_payload,"sha256":bad_payload.sha256_text()})
	_expect(_write_fault(main.journal,"30_journey_000000000005.json",wrong),"写字段反例")
	_expect(_write_fault(main.journal,"30_journey_000000000006.json",JSON.stringify({"payload":JSON.stringify(old,"",true,true),"sha256":"损坏摘要"})),"写摘要反例")
	_expect(_write_fault(main.journal,"30_journey_000000000007.json","{\"payload\":"),"写截断反例")
	_expect(_write_fault(main.journal,"30_journey_000000000008.json.part","未提交"),"写半卷反例")
	sim.reset()
	_expect(main.load_game() and main.journal.opened==last_ok and sim.s==old.district.ecology,"损坏卷不污染现场，回退上卷")
	_expect(main.journal.rejected.size()==3 and main.journal.rejected[2].contains("ecology.colonies[0].stock"),"命中缺字段位置，忽略半写卷")
	print("磁盘反例  ",main.journal.rejected)
	print("恢复  ",last_ok,"  冬季首卷 ",winter,"  尾花耗尽  库存 ",sim.s.honey,"  口粮 ",sim.resident(P+"arch").stock)
	# 严格分开没有好档和有好档的路径，现场保持不变。
	var no_good:=Ledger.new(_new_book("damaged"))
	_expect(DirAccess.make_dir_recursive_absolute(no_good.directory)==OK,"独立坏档目录")
	_expect(_write_fault(no_good,"30_journey_000000000001.json",wrong),"只含坏档")
	var previous=main.journal
	main.journal=no_good
	var prior:Dictionary=main.record()
	_expect(not main.load_game() and prior==main.record(),"所有分册损坏也不清空当前蜂场")
	main.journal=previous
	_expect(main.save_game() and main.journal.opened=="30_journey_000000000008.json","恢复后续写，保留原始坏卷")
	_expect(main.load_game() and main.journal.rejected.is_empty(),"续写卷可以重读")
	_expect(sim.act("use",P+"first").ok,"谢花后原地补种")
	t.advance(8.7)
	_expect(sim.resident(P+"arch").stock==7 and sim.s.honey==17,"补种恢复生产，不改旧库存")
	# 真正的 60 Hz 物理步和任意视角，验证浮点末位不会误伤磁盘摘要。
	for j in 6:
		t.advance(1./60.)
		main.turn=-.9057014286518097+j*.31
		var snapshot:Dictionary=sim.snapshot()
		var yaw:float=main.turn
		_expect(main.save_game(),"任意视角落盘 "+main.journal.error)
		t.advance(2.8)
		_expect(main.load_game() and snapshot==sim.s and absf(main.turn-yaw)<.0000001,"六分之一拍落盘进度 "+str(j))
	print("原文校验  六个连续 60 Hz 位置逐一写盘回读")
	await _finish_trial()

func _winter_transit() -> void:
	# 带着待封蜜进休花期，重新打开场景后，旧蜜只能封完一次。
	t=Trial.new(self,_new_book("winter_move"))
	if not await t.enter():
		await _finish_trial()
		return
	var game=t.scene
	var sim=game.region.sim
	var arch:String=P+"arch"
	var lean:String=P+"lean"
	var bed:String=P+"first"
	for i in 3: sim.act("use",P+"seasons")
	for k in sim.gardens: sim.act("use",k)
	sim.act("use",P+"marten")
	for i in 2: sim.act("choose")
	sim.act("use",bed)
	t.advance(8.7)
	_expect(sim.act("move",arch).ok and sim.in_hand().stock==5,"冬铃一趟后带走整箱")
	_expect(game.save_game(),"冬铃首趟落盘")
	var good:Dictionary=sim.snapshot()
	var corrupt:Dictionary=game.record()
	var repeat:Dictionary=corrupt.district.ecology.colonies[0]
	repeat.pending=1
	repeat.tick=21
	repeat.stage=2
	var raw:=JSON.stringify(corrupt,"",true,true)
	var tampered:=JSON.stringify({"payload":raw,"sha256":raw.sha256_text()})
	_expect(_write_fault(game.journal,"30_journey_000000000002.json",tampered),"只向独立试册写入一趟两封反例")
	_expect(game.load_game() and sim.s==good,"逐字段恢复冬铃提箱前卷")
	_expect(game.journal.rejected.size()==1 and game.journal.rejected[0].contains("ecology.colonies[0].stock"),"账错仍能定位到群与字段")
	print("冬铃复计反例  ",game.journal.rejected,"  回退 ",game.journal.opened)
	_expect(sim.act("move",lean).ok,"移至修箱台")
	t.advance(6.5)
	_expect(sim.act("move",lean).ok and sim.in_hand().pending==1 and sim.in_hand().stock==5,"第二趟归来再提起")
	for i in 4: sim.act("choose")
	_expect(sim.act("use",bed).ok and not sim.blooming(sim.s.bed[bed]),"携巢途中换成冬季休花的金盏葵")
	t.advance(.05)
	_expect(game.save_game() and game.journal.opened=="30_journey_000000000003.json","绕过坏卷提交缺花期手持卷")
	var held:Dictionary=sim.snapshot()
	await t.leave()
	if not await t.enter():
		await _finish_trial()
		return
	game=t.scene
	sim=game.region.sim
	_expect(sim.s==held and sim.s.subtick==.5,"缺花期携巢半拍重开，所有字段一致")
	t.advance(360.)
	_expect(sim.s==held and sim.total_honey()==14,"休花静置六分钟，手持群及其余两群逐字段不变")
	_expect(sim.act("move",arch).ok and sim.s.migrations==2,"原台可安放")
	t.advance(2.149)
	var g:Dictionary=sim.resident(arch)
	_expect(g.stock==5 and g.pending==1 and g.tick==21,"半拍恢复后最后一毫秒尚未结算")
	t.advance(.001)
	_expect(g.stock==6 and g.pending==0 and sim.s.made==2,"最后一毫秒只封一份旧蜜")
	_expect(sim.act("use",arch).ok and not sim.act("use",arch).ok and g.stock==4 and sim.s.honey==2,"只取两趟冬铃，四份留种")
	t.advance(360.)
	_expect(sim.s.made==2 and sim.total_honey()==14 and sim.s.bed[bed].left==6 and sim.s.bed[bed].visits==0,"换种后休花不扣新畦、不再增产")
	print("冬季迁箱  三群  两趟  休花前后各 360 模拟秒  已封 ",sim.s.made,"  随身 ",sim.s.honey,"  巢内 ",sim.total_honey()-sim.s.honey,"  新畦余 ",sim.s.bed[bed].left)
	await _finish_trial()

func _controls() -> void:
	t=Trial.new(self,_new_book("controls"))
	if not await t.enter():
		await _finish_trial()
		return
	var main=t.scene
	var region=main.region
	_expect(main.lens.current and main.walker.get_node("ExternalRig").get_child_count()==0,"演示层有主相机，未创建替身")
	_expect(region.find_children("*","Camera3D").is_empty() and region.find_children("*","WorldEnvironment").is_empty(),"运行模块不接管主机与环境")
	_expect(main.sound.clips.size()==22 and main.sound.loops.size()==3 and not main.sound.audio_output,"无窗口读取音频与三条循环，不报告听感")
	_scene_inventory(main)
	for clip in main.sound.clips.values():
		_expect(clip.mix_rate==24000 and not clip.stereo and clip.data.size()>1024,"单声道样本 "+clip.resource_name)
		if clip.loop_mode!=AudioStreamWAV.LOOP_DISABLED:
			var data:PackedByteArray=clip.data
			_expect(clip.loop_end*2==data.size() and absi(data.decode_s16(0)-data.decode_s16(data.size()-2))<512,"循环边界 "+clip.resource_name)
	var key:=InputEventKey.new()
	key.keycode=KEY_W
	key.pressed=true
	main._input(key)
	for j in 28:
		main._physics_process(1./60.)
		await physics_frame
	_expect(main.walker.position.z<B.z-1.2 and main.walker.is_on_floor(),"开局可走且有物理支撑")
	var tap:=InputEventScreenTouch.new()
	tap.position=Vector2(152,614)
	tap.index=4
	tap.pressed=true
	main._input(tap)
	tap=InputEventScreenTouch.new()
	tap.position=Vector2(906,633)
	tap.index=7
	tap.pressed=true
	main._input(tap)
	var drag:=InputEventScreenDrag.new()
	drag.index=4
	drag.position=Vector2(167,540)
	main._input(drag)
	_expect(main.walk_finger==4 and main.look_finger==7 and main.hud.touch_stick.length()>.78,"双触点独立归属")
	var stick:=InputEventJoypadMotion.new()
	stick.axis=JOY_AXIS_LEFT_X
	stick.axis_value=.86
	main._input(stick)
	_expect(main._axis(JOY_AXIS_LEFT_X)>.77,"手柄响应")
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_expect(main.walk_finger==-1 and main.look_finger==-1 and main.hud.touch_stick.is_zero_approx() and main.key_state.is_empty() and main.axes.is_empty(),"失焦清理键鼠、触摸及手柄")
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_expect(main.menu and not region.is_physics_processing(),"失焦暂停蜂场")
	await process_frame
	_expect(main.hud.buttons.size()==10,"行记有十项控制")
	main.act("menu")
	region.set_physics_process(false)
	main.act("mute")
	_expect(main.sound.silent,"静音开关")
	# 通过键盘而非直接调用模拟分册写入和恢复。
	var at_press:Vector3=main.walker.position
	key.keycode=KEY_F5
	main._input(key)
	_expect(main.journal.opened!="","F5 创建第一卷")
	main._spawn(B)
	key.keycode=KEY_F9
	main._input(key)
	_expect(main.walker.position.distance_to(at_press)<.006,"F9 恢复安全脚底")
	main._spawn(B+Vector3(11,0,-17.08))
	main.turn=PI*.5
	main.tilt=-.14
	main.arm=7.2
	main._camera(0.,true)
	# 在一侧有墙的位置，球形探针应在侧墙之前停下。
	_expect(main.current_arm<6.1 and main.current_arm>.09,"镜头遇墙收臂 "+str(main.current_arm))
	main._spawn(B)
	main._camera(.05)
	_expect(main.current_arm>1. and main.current_arm<=main.arm,"开阔处回臂")
	await _contact(main)
	var keep:Dictionary=region.snapshot()
	for state in [true,false]:
		region.set_low_detail(state)
		region.set_night(1. if state else 0.)
		region.village.animate(.1)
		_expect(region.village.count<=(5 if state else 12) and region.snapshot()==keep,"画质切换不改变库存")
		await process_frame
	print("开场输入  物理贴地、双触点、手柄、失焦、行记、镜头、三路声音结构")
	await _boundaries(region)
	await _finish_trial()

func _scene_inventory(main: Node3D) -> void:
	# 实例化只认已挂在运行树上的曲面。同一模型的多处摆放、隐藏件不算作额外原件。
	var region=main.region
	var lookup:={}
	for key in region.atlas.cache:
		lookup[region.atlas.cache[key]]=key
	var names:=PackedStringArray()
	var errors:=0
	for kind in ["MeshInstance3D","MultiMeshInstance3D"]:
		for node in region.find_children("*",kind,true,false):
			var mesh:Mesh=node.mesh if node is MeshInstance3D else node.multimesh.mesh
			if mesh==null or not lookup.has(mesh) or mesh.get_surface_count()==0 or mesh.surface_get_material(0)!=region.atlas.material:
				errors+=1
				continue
			var id:String=lookup[mesh]
			if not names.has(id): names.append(id)
	names.sort()
	_expect(errors==0 and names.has("hive") and names.has("crown") and names.has("stove"),"入口实例归属与蜜蜡材质")
	_expect(region.atlas.misses.is_empty() and region.atlas.material.shader!=null,"入口加载无缺件")
	print("入口挂载曲面  ",",".join(names))
	var samples:=PackedStringArray(main.sound.clips.keys())
	samples.sort()
	print("入口声音资源  ",",".join(samples))

func _contact(main: Node3D) -> void:
	# 一直推到器物真实碰撞面再动手，模拟按键未提前松开的常见玩法。
	main.turn=0.
	for pair in [["first",Vector3(-2.1,0,-5.)],["arch",Vector3(2.75,0,-8.34)],["meal",Map.RET]]:
		var id:String=P+pair[0]
		main._spawn(B+pair[1])
		var p:Vector3=main.region.places[id].p
		var rel:Vector3=p-pair[1]
		var stick:=Vector2(rel.x,rel.z).normalized()
		for j in 38:
			main._tick_movement(1./60.,stick,false)
			await physics_frame
		var foot:Vector3=main.walker.position
		_expect(main.region.nearest(foot)==id,"抵近目标 "+pair[0])
		_expect(not main.region.blocked(foot),"站稳时能操作 "+pair[0]+" "+str(foot-B))
		_expect(main.journal.validate(main.record(),main.region)=="","贴近也能留档 "+pair[0])
		if pair[0]=="first":
			var action:=InputEventKey.new()
			action.keycode=KEY_E
			action.pressed=true
			main._input(action)
			_expect(main.region.sim.s.bed[id].plant==0,"靠畦按 E 真正种花 "+main.hud.note)
	main._spawn(B)

func _boundaries(region: Node3D) -> void:
	var spot:Vector3=region.get_node("Spawn").position
	var home:Vector3=region.get_node("Return").position
	_expect(spot==B and spot.distance_to(home)>=4. and spot.distance_to(home)<=12.,"Spawn 与 Return")
	for radius in [0.,1.,2.,3.,4.]:
		for j in 48:
			var p:=B+Vector3(sin(TAU*j/48.)*radius,0,cos(TAU*j/48.)*radius)
			_expect(not region.blocked(p) and absf(region.floor_height(p)-B.y)<.001,"安全地坪 "+str(p))
	for h in [0.,-14.]:
		var p:=B+Vector3(-126,h,0)
		_expect(absf(region.floor_height(p)-p.y)<.001,"桥上下双层")
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.4,p-Vector3.UP,1)
		var hit:=region.get_world_3d().direct_space_state.intersect_ray(ray)
		_expect(hit.has("position") and absf(hit.position.y-p.y)<.006,"物理命中双层 "+str(h))
	_expect(region.floor_height(Vector3(10240,-228,4096))==-INF and region.blocked(Vector3(8192,-96,4096)),"半开上界")
	var ground=region.ground
	for id in Map.GATES:
		var seam:Vector3=Map.GATES[id][0]
		var dir:Vector3=Map.GATES[id][1]
		_expect(ground.gate_profile(id)=="" and region.get_node(id).position==seam,"冻结边口 "+id)
		_expect(region.blocked(seam-dir*9.) and not region.blocked(seam-dir*11.) and region.nearest(seam-dir*11.)==P+"stop_"+id,"十米止步 "+id)
		var arrival:Vector3=seam-dir*11.
		var cue:Array=t.scene.guide.choose(region.sim,arrival-B)
		var back:Vector3=cue[1]+B-arrival
		_expect(back.dot(dir)< -5. and cue[0].begins_with("返程"),"方向标指向岩廊内部 "+id)
		region.set_gate_open(id,true)
		for j in range(1,17):
			var origin:=seam-dir*j
			_expect(not region.blocked(origin) and absf(region.floor_height(origin)-seam.y)<.00015,"口内十六米 "+id)
		region.set_gate_open(id,false)
		_expect(region.blocked(seam-dir*9.) and not ground.barriers[id].disabled,"重新关闭 "+id)
	# 故意移动内存中所有共享该顶点的查询三角形，不改原件。
	var seam_point:Vector3=Map.GATES.D29_30[0]-B
	var real:PackedVector3Array=ground.floor_faces
	var altered:=real.duplicate()
	var changed:=0
	for j in altered.size():
		if altered[j]==seam_point:
			altered[j]+=Vector3.UP*.001
			changed+=1
	ground.floor_faces=altered
	var diagnosis:String=ground.gate_profile("D29_30")
	ground.floor_faces=real
	_expect(changed>0 and diagnosis.contains("D29_30") and diagnosis.contains("偏移 0") and ground.gate_profile("D29_30")=="","一毫米能定位且可恢复")
	print("接缝反例  Y 加 1 毫米  ",diagnosis,"  已恢复")
	# 校核演示行记使用的每一段路心；采样不计入实走。
	var defects:=0
	var count:=0
	for route in region.atlas.country.routes:
		var previous:=Vector3.INF
		for q in route.p:
			var p:=B+Vector3(q[0],q[1],q[2])
			if previous.is_finite():
				var steps:=ceili(previous.distance_to(p)/1.4)
				for j in steps:
					var here:=previous.lerp(p,float(j)/steps)
					count+=1
					if region.blocked(here) or absf(region.floor_height(here)-here.y)>.14:
						if defects<4: print("路心疑点  ",route.label,"  ",here)
						defects+=1
			previous=p
	_expect(defects==0,"行记路线采样异常 "+str(defects))
	print("行记  ",region.atlas.country.routes.size()," 段  ",count," 个路心样点  异常 ",defects,"  不计实走里程")

func run() -> void:
	var start:=Time.get_ticks_msec()
	print("30_主场景验收  驱动 ",DisplayServer.get_name(),"  引擎 ",Engine.get_version_info().string)
	var inventory:=Famine.new()
	fail+=inventory.run()
	total+=inventory.tests
	t=Trial.new(self,_new_book("trip"))
	await t.write_phase()
	await t.leave()
	if t.fails==0: await t.read_phase()
	_expect(t.walked>65. and t.checks>=70,"主场景短线完整执行")
	print("短线脚底累计 %.3f 米，含折返"%t.walked)
	await _finish_trial()
	await _winter_disk()
	await _winter_transit()
	await _controls()
	_expect(total>550,"检查项未提前退出")
	print("30_验收结束  检查 ",total,"  历时 ",Time.get_ticks_msec()-start," 毫秒  失败 ",fail)
	quit(1 if fail!=0 else 0)
