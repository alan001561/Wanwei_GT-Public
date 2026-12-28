extends SceneTree
## 只测本组。沿项目真实主场景加载，使用正式输入分发、碰撞体、双槽和账本。
const WALKER = preload("20_walker.gd")
const CAMERA_PROBE = preload("res://demo/20_camera.gd")
const STORE = preload("res://demo/20_store.gd")
const DEMO := "res://demo/20_saffron_demo.tscn"
const PREFIX := "20_saffron_"
var scene: PackedScene
var demo
var area
var walk := WALKER.new()
var test_key := ""
var issues := []
var checks := 0
var start_time := 0
var temps := []
var ui_steps := 0
var stand_count := 0
var path_lengths := {}

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool,note: String) -> bool:
	checks += 1
	if not value:
		issues.append(note)
		print("未通过 · ",note)
	return value

func _open() -> bool:
	if is_instance_valid(demo):
		demo.queue_free()
		await process_frame
		await process_frame
	demo = scene.instantiate()
	if not check(demo!=null and demo.get_script()!=null and demo.has_method("command"),"主场景必须挂接独立控制脚本"):
		return false
	demo.test_key = test_key
	root.add_child(demo)
	current_scene = demo
	await physics_frame
	await physics_frame
	await process_frame
	if not check(demo.ready_for_play and demo.area._loaded and demo.area.build_error=="","主场景初始化"):
		return false
	area = demo.area
	if not demo.store.diagnostics.is_empty():
		for warning in demo.store.diagnostics:
			print("读回诊断 · ",warning.get_slice(" · ",1))
	walk.body = demo.feet
	walk.area = area
	walk._ray.collision_mask = 1
	walk._ray.hit_back_faces = true
	for i in 2:
		var file: String = demo.store.filename(i)
		if file not in temps and file.begins_with(STORE.TEST_DIR):
			temps.append(file)
	return check(demo.store.folder==STORE.TEST_DIR and demo.feet.position==area.ORIGIN,"独立读档槽和冻结出生点")

func _input_key(code: Key,down: bool,echo: bool=false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	e.echo = echo
	root.push_input(e,true)
	ui_steps += 1

func tap(code: Key=KEY_E) -> void:
	_input_key(code,true)
	_input_key(code,false)

func _touch(index: int,p: Vector2,down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = p
	touch.pressed = down
	root.push_input(touch,true)

func _drag(index: int,p: Vector2,relative: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = p
	drag.relative = relative
	root.push_input(drag,true)

func _controls() -> void:
	var yaw: float = demo.rig.yaw
	var span: Vector2 = demo.hud.size
	var left := Vector2(span.x*.19,span.y*.53)
	var right := Vector2(span.x*.61,span.y*.51)
	_touch(5,left,true)
	_touch(6,right,true)
	_drag(5,left+Vector2(0,-50),Vector2(0,-50))
	_drag(6,right+Vector2(34,0),Vector2(34,0))
	check(demo.stick.y<0 and demo.look_id==6 and yaw!=demo.rig.yaw,"双指移动与环视分开处理")
	_touch(6,right,false)
	check(demo.look_id==-1 and demo.stick_id==5,"释放右手不中断左手")
	tap(KEY_M)
	check(demo.stick_id==-1 and demo.stick.is_zero_approx(),"切图清除指针")
	_touch(5,left,false)
	tap(KEY_ESCAPE)
	demo.rig.yaw = yaw
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	root.push_input(pad,true)
	check(demo.menu=="map","手柄北键打开行图")
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	pad.pressed = true
	root.push_input(pad,true)
	check(demo.menu=="" and demo.held.is_empty(),"手柄东键取消")
	demo._choose_pad()
	demo.touch_mode = false
	var old_arm: float = demo.rig.distance
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel,true)
	check(demo.rig.distance>old_arm,"鼠标滚轮调整视距")
	demo.rig.distance = old_arm

func _reach(suffix: String,via: Array=[]) -> bool:
	var id := PREFIX+suffix
	var arr := [demo.feet.position]
	for point in via:
		arr.append(area.island(point))
	arr.append(area.sites[id].stand)
	if not check(walk.line(suffix,arr,false,.166,true),"%s 连续走到实物前" % id):
		print(walk.failures.back())
		return false
	area.set_focus(demo.feet.position)
	demo.refresh()
	stand_count += 1
	return check(demo.nearby.get("id","")==id,"实物识别 "+id)

func _entry() -> void:
	check(demo.get_viewport().get_camera_3d()==demo.cam,"演示相机为主相机")
	check(demo.lights.env!=null and demo.hud.font!=null and demo.nav.target==PREFIX+"harvest","主光、中文字体和初始邀约")
	check(demo.store.generation==0 and demo.store.status=="新档" and area.snapshot().serial==0,"缺档时创建空白体验")
	check(area.position==Vector3.ZERO and area.ORIGIN==Vector3(8192,-228,-4096),"岛内原点不重复偏移")
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		check(area.has_method(method),"模块接口 "+method)
	var back: Vector3 = area.get_node("Return").position
	check(back.distance_to(area.ORIGIN)>=4.0 and back.distance_to(area.ORIGIN)<=12.0,"归灯台距离")
	for j in 24:
		var p: Vector3 = area.ORIGIN+Vector3(cos(j*TAU/24),0,sin(j*TAU/24))*4
		check(not area.blocked(p) and is_equal_approx(area.floor_height(p),p.y),"出生安全盘 "+str(j))
	check(area.floor_height(area.ORIGIN+Vector3(302,0,1338))==-INF,"无面返回负无穷")
	var posts := 0
	for site in area.sites.values():
		posts += int(site.kind=="post")
	check(area.sites.size()-posts==36 and posts==12 and area.index.houses.size()==24,"原 36 处交互、24 户和新增 12 处驿记均接入")
	check(area.sound.tracks.size()==17 and area.sound.mix.size()==3 and area.sound.tracks.has_all(["market","water","song","harvest","dry","mill","blend","taste","trade","story","return","cancel","foot","ready","wind","salt","post"]),"原十四轨与风、盐、点灯三轨的分路混合")
	var base: int = area.cached_bytes
	tap(KEY_L)
	check(demo.lite and area._low and area.cached_bytes<base and not demo.lights.sun.shadow_enabled,"低配档卸载装饰且同步主光")
	tap(KEY_N)
	check(area._night==1.0 and demo.lights.night==1.0,"昼夜同步到区域和演示照明")
	tap(KEY_T)
	check(area.sound.muted and area.sound.channels.song.volume_db< -80,"静音覆盖音乐声道")
	tap(KEY_L)
	tap(KEY_N)
	tap(KEY_T)
	check(not demo.lite and area.cached_bytes==base and area._night==0.0 and not area.sound.muted,"画质、昼夜、声音可逆")
	tap(KEY_M)
	await process_frame
	await process_frame
	check(demo.menu=="map" and not demo.big_map,"城图打开")
	tap(KEY_RIGHT)
	check(demo.big_map,"城图切换商道")
	tap(KEY_M)
	tap(KEY_B)
	check(demo.menu=="journal","空香簿可开")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	check(demo.menu=="help","手记可进")
	tap(KEY_ESCAPE)
	_input_key(KEY_W,true)
	for i in 9:
		await physics_frame
	_input_key(KEY_W,false)
	check(demo.feet.position.z<area.ORIGIN.z-.02,"实际键盘输入驱动脚步")
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(demo.held.is_empty() and demo.feet.speed.is_zero_approx() and not demo.focused,"失焦清除移动")
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	var before: float = demo.rig.yaw
	tap(KEY_RIGHT)
	check(demo.rig.yaw!=before,"环视输入")
	tap(KEY_LEFT)
	check(demo.cam.global_position.is_finite() and demo.rig.arm>1.0,"镜头扫掠取到有限视距")
	for i in range(1,7):
		tap(KEY_G)
		check(demo.nav.mode==i and demo.nav.path.size()>1,"主城引导可连接 "+str(i))
	tap(KEY_G)
	check(demo.nav.target=="" and demo.nav.path.is_empty(),"关闭指引不封路")
	tap(KEY_G)
	check(demo.nav.mode==0 and demo.nav.target==PREFIX+"harvest","恢复随香走")
	_controls()
	print("入口 · 九接口、初次行走、失焦、行图、香簿、昼夜、低高档和声音切换已执行")

func _craft() -> bool:
	if not _reach("harvest",[[0,0,-4.71]]):
		return false
	tap()
	check(area.snapshot().fresh==1 and "cut" in area.active_tags(),"采蕊扣取和花圃变化")
	var picked := int(area.ledger.data.serial)
	_input_key(KEY_E,true,true)
	tap()
	check(area.snapshot().serial==picked and area.snapshot().fresh==1,"按键回声和冷却期间不重复采收")
	if not _reach("dry_0"):
		return false
	var low: Vector3 = area.sites[PREFIX+"dry_3"].stand
	check(area.site_at(low).id==PREFIX+"dry_3" and demo.nearby.id==PREFIX+"dry_0","上下层同坐标分开识别")
	var wrong: Dictionary = area.use_site(PREFIX+"dry_3",demo.feet.position)
	check(not wrong.ok and area.snapshot().serial==picked,"上层操作不能消耗到下层")
	tap()
	check(area.snapshot().racks[0]>0 and area.snapshot().fresh==0 and "dry_0" in area.active_tags(),"风匣装筛")
	tap()
	check(area.snapshot().dried==0,"未干不得提前取货")
	# 推进与实玩相同的计时处理，避免把逻辑时间误作真机时长。
	for i in 61:
		area._process(.1)
	check(area.snapshot().racks[0]==0 and "bloom" in area.active_tags(),"风干到时和花圃恢复")
	tap()
	check(area.snapshot().dried==1 and "dry_0" not in area.active_tags(),"收回晾筛")
	if not _reach("mill",[[-13.42,0,-9.28],[-13.42,0,-16.87]]):
		return false
	tap()
	check(area.snapshot().powder==3 and area.snapshot().dried==0,"研磨产出三份粉")
	if not _reach("blend"):
		return false
	tap()
	check(demo.menu=="blend" and demo.recipes[demo.recipe_index]==[2,2,2],"调配从均分开始")
	tap(KEY_RIGHT)
	tap(KEY_ESCAPE)
	check(area.snapshot().powder==3 and area.ledger.count()==0,"取消配香不扣粉")
	tap()
	tap()
	check(area.ledger.count()==1 and area.snapshot().powder==2,"完成第一批")
	var toward_table := [[.52,0,-17.08],[.52,0,-11.64]]
	var toward_blend := [[.52,0,-11.64],[.52,0,-17.08]]
	if not _reach("taste",toward_table):
		return false
	tap()
	var d: Dictionary = area.snapshot()
	if not check(d.tastes.size()==1,"第一包送到共桌"):
		return false
	check(not d.tastes[0].exact and d.tastes[0].note.contains("金蕊") and "served" in area.active_tags(),"试味反馈和空碗变化")
	if not _reach("blend",toward_blend):
		return false
	tap()
	tap(KEY_RIGHT)
	tap()
	if not _reach("taste",toward_table):
		return false
	tap()
	d = area.snapshot()
	check(d.tastes.size()==2 and d.perfect==1 and d.guest==1 and "perfect" in area.active_tags(),"按反馈再调合味并亮灯")
	var decoded: Dictionary = demo.store.decode(demo.store.encode(d,1))
	if not check(not decoded.has("error"),"合味档案可序列化并回读"):
		print("合味存档诊断 · ",decoded.get("error")," · 本地配方 ",d.batches[-1].mix," · JSON 配方 ",JSON.parse_string(JSON.stringify(d.batches[-1].mix)))
	if not _reach("blend",toward_blend):
		return false
	tap()
	tap(KEY_RIGHT)
	tap()
	if not _reach("trade",[[.52,0,-17.08],[.52,0,-11.64],[0,0,-4.71],[3.2,0,-4.23]]):
		return false
	tap()
	check(demo.menu=="trade" and demo.offer.get("batch",0)==3,"第三批只看价")
	var before: Dictionary = area.snapshot()
	tap(KEY_ESCAPE)
	check(area.snapshot()==before and demo.offer.is_empty(),"交易取消库存与货签不变")
	tap()
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(area.snapshot()==before and demo.menu=="" and demo.offer.is_empty(),"失焦收起交易且不吞货")
	tap()
	if not check(demo.menu=="trade" and demo.store.generation>0,"预览中重新进入的前置状态"):
		return false
	print("交互 · 采晾研配、试味再调、合味亮灯、第三批预览取消已执行，反馈为「",d.tastes[0].note,"」")
	if not await _open():
		return false
	if not check(area.snapshot()==before and area.ledger.count()==1 and demo.menu=="","预览中重进保留第三包且不自动成交"):
		var now: Dictionary = area.snapshot()
		print("重进诊断 · 行囊 ",area.ledger.count()," · 菜单 ",demo.menu)
		for key in before:
			if before[key]!=now.get(key) or typeof(before[key])!=typeof(now.get(key)):
				print("字段 ",key," 存前 ",before[key]," 读后 ",now.get(key))
	if not _reach("trade",[[3.2,0,-4.23]]):
		return false
	tap()
	var q: Dictionary = demo.offer.duplicate(true)
	if not check(q.has_all(["batch","price","serial"]),"重进得到有效货签"):
		return false
	tap()
	var sold: Dictionary = area.snapshot()
	check(sold.trades.size()==1 and sold.coins==7 and sold.rotation==1 and "sale_1" in area.active_tags() and area.ledger.count()==0,"确认后只交一包并换摊")
	var again: Dictionary = area.use_site(PREFIX+"trade",demo.feet.position,{"quote":q},int(q.serial))
	check(not again.ok and sold==area.snapshot(),"重放已成交票号不重复扣货")
	tap(KEY_B)
	check(demo.menu=="journal" and demo.journal_index==2,"香簿停在最新批次")
	tap(KEY_LEFT)
	check(demo.journal_index==1,"香簿可回查合味批次")
	tap(KEY_ESCAPE)
	if not _reach("return",[[3.2,0,-4.23],[0,0,0]]):
		return false
	tap()
	check(demo.menu=="return","归灯台询问留档")
	tap()
	if not check(demo.menu=="finished" and demo.store.generation>=2,"归灯留档并到达旅程结束页"):
		print("留档提示 ",demo.store.status," ",demo.store.diagnostics)
		return false
	if not await _open():
		return false
	check(sold==area.snapshot() and "perfect" in area.active_tags() and "sale_1" in area.active_tags(),"结束后重进批次、试吃与环境一致")
	print("重进 · 批次 ",sold.batches.size(),"，试吃 ",sold.tastes.size(),"，成交 ",sold.trades.size(),"，茶钱 ",sold.coins,"，存档代际 ",demo.store.generation)
	return true

func _bad_state() -> void:
	var before: Dictionary = area.snapshot()
	var fractions := before.duplicate(true)
	fractions.batches[0].mix = [2.5,1.5,2.0]
	check(not area.restore(fractions) and area.error.contains("batches[0]") and area.snapshot()==before,"先拒绝非整勺的坏配方，禁止强制截整")
	var broken := before.duplicate(true)
	broken.erase("tastes")
	check(not area.restore(broken) and area.error.contains("tastes") and area.snapshot()==before,"缺字段拒绝覆盖场内好档")
	var trial = STORE.new(test_key+"_fault")
	for i in 2:
		temps.append(trial.filename(i))
	if not check(trial.write(before),"单独故障槽写入基线"):
		return
	var f := FileAccess.open(trial.filename(1),FileAccess.WRITE)
	if not check(f!=null,"可写隔离故障槽"):
		return
	f.store_string(trial.encode(broken,2))
	f.close()
	var recovered: Dictionary = trial.read()
	check(recovered==before and trial.generation==1 and trial.diagnostics.size()==1 and trial.diagnostics[0].contains("tastes"),"更高代际缺字段时回退到完好副本")
	print("故障 · ",area.error,"，",trial.status,"，原档未接触")
	check(area.restore(recovered) and area.error.is_empty(),"恢复后再次通过账本校验")

func _both_slots_invalid() -> void:
	# 用另一把测试键走完整的启动、归灯和继续行走。前面测得的完好双槽保持原样。
	test_key += "_both_invalid"
	var trial = STORE.new(test_key)
	var broken: Dictionary = area.snapshot()
	broken.erase("tastes")
	var shell: Dictionary = JSON.parse_string(trial.encode(area.snapshot(),2))
	shell.payload += " "
	var originals := [trial.encode(broken,1),JSON.stringify(shell)]
	for i in 2:
		var path: String = trial.filename(i)
		if not check(path.begins_with(STORE.TEST_DIR+"20_saffron_test_") and not FileAccess.file_exists(path),"双坏档只使用新建的隔离槽"):
			return
		var file := FileAccess.open(path,FileAccess.WRITE)
		if not check(file!=null,"双坏档样本写入 "+str(i)):
			return
		temps.append(path)
		file.store_string(originals[i])
		file.close()
	if not await _open():
		return
	var warnings: Array = demo.store.diagnostics
	if not check(warnings.size()==2 and "tastes" in warnings[0] and "字节校验" in warnings[1],"分别定位两份无效档案"):
		return
	check(demo.store.generation==0 and area.snapshot().serial==0 and not demo.hud.successful and "暂停写入" in demo.hud.notice,"启动时告知玩家两槽不可用，不伪报成功")
	if not _reach("return"):
		return
	var before: Dictionary = area.snapshot()
	tap()
	check(demo.menu=="return","坏档下仍能就地打开归灯台")
	tap()
	check(demo.menu=="" and not demo.hud.successful and "未能留档" in demo.hud.notice and demo.store.generation==0,"保存失败留在场内，不跳到旅程结束页")
	for i in 2:
		check(FileAccess.get_file_as_bytes(trial.filename(i))==originals[i].to_utf8_buffer(),"保留故障槽原始字节 "+str(i))
	var first: Vector3 = demo.feet.position
	_input_key(KEY_W,true)
	for i in 9:
		await physics_frame
	_input_key(KEY_W,false)
	check(first.distance_to(demo.feet.position)>.02 and area.snapshot()==before,"保存失败后键盘仍能行走且账本不变")
	print("归灯异常 · 拒绝覆盖两份无效测试档，提示「",demo.hud.notice,"」，继续行走 %.3f 米" % first.distance_to(demo.feet.position))

func _guide_walk(label: String) -> bool:
	var arr := [demo.feet.position]
	for p in demo.nav.path:
		if p.distance_to(arr[-1])>.001:
			arr.append(p)
	if not check(arr.size()>1 and arr[-1].distance_to(demo.nav.destination)<.03,"引导终点 "+label):
		return false
	if not check(walk.line(label,arr,false,.225,true),"引导线实体通行 "+label):
		print(walk.failures.back())
		return false
	path_lengths[label] = walk.report[label]
	area.set_focus(demo.feet.position)
	demo.refresh()
	return true

func _gate_journeys() -> void:
	# 场景重进后从 Spawn 出发，第二趟从归灯台继续。按行图给出的路径步进，不插入传送。
	var snap: Dictionary = area.snapshot()
	for gate in ["D19_20","D20_25"]:
		for i in 8:
			if demo.nav.target==PREFIX+"end_"+gate:
				break
			tap(KEY_G)
		if not _guide_walk(gate+" 去程"):
			return
		await physics_frame
		if not check(demo.nearby.get("gate","")==gate,"实物终点 "+gate):
			return
		tap()
		check(demo.menu=="end","关口可交互 "+gate)
		tap()
		check(demo.menu=="" and demo.nav.mode==1 and demo.nav.target==PREFIX+"return","确认只指引归途 "+gate)
		if not _guide_walk(gate+" 回程"):
			return
		await physics_frame
		check(demo.nearby.get("kind","")=="return" and area.snapshot()==snap,"实走回到归灯台且货物未变 "+gate)
	print("行图实走 · 各程米数 ",path_lengths,"。往返不计入路网去重。")

func _camera_turns() -> void:
	# 利用真实店门、墙角与双层市场。逆向跨出门槛，连续转动肩后镜头。
	var space: PhysicsDirectSpaceState3D = demo.feet.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1|8
	ray.hit_back_faces = true
	var counts := 0
	var short := 0
	var bad := 0
	var farthest := 0.0
	var clip := CAMERA_PROBE.new()
	for i in [0,1,2]:
		var h: Dictionary = area.index.houses[i]
		for j in 48:
			var pos: Vector3 = area.island(h.center).lerp(area.island(h.outer),j/47.0)
			clip.yaw = j*TAU/24.0
			clip.pitch = -.31+.17*sin(j*.4)
			var result := clip.sample(space,pos,1.0/60)
			ray.from = clip.pivot
			ray.to = result.origin
			if not result.origin.is_finite() or (clip.arm>.001 and not space.intersect_ray(ray).is_empty()):
				bad += 1
			if clip.clipped:
				short += 1
			farthest = maxf(farthest,clip.arm)
			counts += 1
	check(short>0 and bad==0 and farthest>1.0,"倒走跨店门，支点到镜头无穿墙射线")
	print("镜头 · ",counts," 次扫掠，缩臂 ",short," 次，穿墙射线 ",bad)

func _seam_issue(gate: String,profile: Dictionary) -> String:
	var edge := Vector3(6144,-288,-3936) if gate=="D19_20" else Vector3(7648,-252,-2048)
	var normal := Vector3.LEFT if gate=="D19_20" else Vector3.BACK
	var axis := Vector3.BACK if gate=="D19_20" else Vector3.RIGHT
	if area.get_node(gate).position!=edge or area.island(profile.position)!=edge or area.vec(profile.normal)!=normal or profile.material!="deep_slate_01":
		return gate+" 中心、法向或材质"
	for label in ["floor","at16"]:
		for i in 5:
			var goal: Vector3 = edge+axis*(i*3-6)-normal*(16 if label=="at16" else 0)
			var delta: Vector3 = area.island(profile[label][i])-goal
			if delta.length()>.0001:
				return "%s.%s[%d] 高差 %.3f 毫米" % [gate,label,i,delta.y*1000.0]
	var crown := [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
	for i in 7:
		var wanted: Vector3 = edge+axis*crown[i][0]+Vector3.UP*crown[i][1]
		if area.island(profile.arch[i])!=wanted:
			return "%s.arch[%d]" % [gate,i]
	return ""

func _seams() -> void:
	for gate in area.PORTS:
		var profile: Dictionary = area.index.profiles[gate]
		check(_seam_issue(gate,profile).is_empty(),"接缝剖面 "+gate)
		var outward: Vector3 = area.vec(profile.normal)
		var center: Vector3 = area.island(profile.position)
		check(area.blocked(center-outward*8) and not area.blocked(center-outward*13),"两侧终点默认关闭 "+gate)
		area.set_gate_open(gate,true)
		await physics_frame
		await physics_frame
		check(not area.blocked(center-outward*8) and area._locks[gate].disabled,"显式开启门禁 "+gate)
		for i in 16:
			var p := center-outward*(i+.5)
			check(absf(area.floor_height(p)-center.y)<.0001,"接应段平缓 "+gate+str(i))
		area.set_gate_open(gate,false)
		await physics_frame
		await physics_frame
		check(area.blocked(center-outward*8) and not area._locks[gate].disabled,"恢复终点碰撞 "+gate)
	var wrong: Dictionary = area.index.profiles.D19_20.duplicate(true)
	wrong.floor[2][1] += .001
	var issue := _seam_issue("D19_20",wrong)
	check(issue.begins_with("D19_20.floor[2]") and _seam_issue("D19_20",area.index.profiles.D19_20)=="","1 毫米接缝偏差定位和原始剖面恢复")
	print("故障 · 内存副本注入 1 毫米，定位为 ",issue,"，原剖面复验完成")

func _finish() -> void:
	if is_instance_valid(demo):
		demo.queue_free()
		await process_frame
		await process_frame
	for file in temps:
		# 仅回收本次用唯一键创建的测试文件。试玩档和其他运行的测试档不在此列表。
		if file.begins_with(STORE.TEST_DIR+"20_saffron_test_") and FileAccess.file_exists(file):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file))==OK,"本次测试档回收")
	print("主场景实测 · 输入事件 ",ui_steps,"，实物抵达 ",stand_count," 次，步进 ",walk.steps,"，地面射线 ",walk.rays,"，脚底最大偏差 %.6f 米" % walk.worst_floor)
	print("耗时 ",Time.get_ticks_msec()-start_time," 毫秒，Godot 静态内存峰值 ",OS.get_static_memory_peak_usage()," 字节。无窗口，未验 GPU 画面和音频外放。")
	print("20_saffron 验证结束 · 断言 ",checks,"，失败 ",issues.size())
	quit(0 if issues.is_empty() else 1)

func _run() -> void:
	start_time = Time.get_ticks_msec()
	test_key = "20_verify_%s_%s_%s" % [OS.get_process_id(),Time.get_unix_time_from_system(),Time.get_ticks_usec()]
	var configured: String = ProjectSettings.get_setting("application/run/main_scene","")
	if not check(configured==DEMO and FileAccess.file_exists("res://demo/20_demo.gd"),"项目主入口或控制脚本缺失"):
		await _finish()
		return
	scene = load(configured)
	if not check(scene!=null,"主场景可解析") or not await _open():
		await _finish()
		return
	await _entry()
	if await _craft():
		_bad_state()
		await _seams()
		_camera_turns()
		await _gate_journeys()
		await _both_slots_invalid()
	else:
		check(false,"试玩流程未完成")
	await _finish()
