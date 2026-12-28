extends SceneTree
## GT-D1.0 轻量复核。接缝期望值独立记录，不由被测对象生成。
const Module = preload("res://districts/glass_deep/22_bellarch/module.tscn")
const D = preload("res://districts/glass_deep/22_bellarch/22_module.gd")
const Store = preload("res://demo/22_saves.gd")
const Pilot = preload("res://demo/22_walk.gd")
const S := Vector3(-4096,-228,0)
const CUTS := {
	"D21_22":[Vector3(-6144,-276,-544),Vector3.LEFT,Vector3.BACK],
	"D22_23":[Vector3(-2048,-312,672),Vector3.RIGHT,Vector3.BACK],
	"D17_22":[Vector3(-3680,-312,-2048),Vector3.FORWARD,Vector3.RIGHT],
	"D22_27":[Vector3(-3680,-324,2048),Vector3.BACK,Vector3.RIGHT]
}
const ARCH := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const T := 1.0/60
var world: D
var checks := 0
var fails: Array[String] = []
var pilot: Pilot
var stock: Dictionary
var step_frames := 0
var dropped := 0
var max_slip := .0
var member := false
var aboard := false
var clearance_samples := 0

func _initialize() -> void:
	call_deferred("_verify")

func ask(good: bool, why: String) -> void:
	checks += 1
	if not good:
		fails.append(why)
		if fails.size()<=14:
			print("22_FAIL ",why)

func _verify() -> void:
	print("22_轻验 ",Engine.get_version_info().string," 物理 ",ProjectSettings.get_setting("physics/3d/physics_engine")," 显示 ",DisplayServer.get_name())
	world = Module.instantiate()
	world.manual_step = true
	root.add_child(world)
	world.audio.mute(true)
	pilot = Pilot.new()
	root.add_child(pilot)
	pilot.setup(world)
	await physics_frame
	await physics_frame
	stock = world.snapshot()
	_contract()
	_seams()
	_spaces()
	_disk()
	await _threshold()
	await _elevator()
	pilot.free()
	world.free()
	print("22_断言 ",checks," 失败 ",fails.size()," 胶囊物理帧 ",step_frames," 离地 ",dropped," 平台脚高差峰值米 ",max_slip)
	print("22_RESULT ","PASS" if fails.is_empty() else "FAIL"," 22_接口与送饭风险")
	quit(0 if fails.is_empty() else 1)

func _contract() -> void:
	var methods := ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
	for method in methods:
		ask(world.has_method(method),"缺接口 "+method)
	ask(world.transform==Transform3D.IDENTITY and world.get_node("Spawn").position==S,"根变换或出生点")
	var ret: Vector3 = world.get_node("Return").position
	ask(ret.distance_to(S)>=4 and ret.distance_to(S)<=12 and not world.blocked(ret),"归铃点")
	ask(world.find_children("*","Camera3D",true,false).is_empty() and world.find_children("*","WorldEnvironment",true,false).is_empty(),"可移植层不得带主相机或环境")
	var keys := {}
	for entry in world.anchors():
		ask(entry.has_all(["id","position","kind"]) and not keys.has(entry.id),"锚点冲突 "+entry.id)
		ask(CUTS.has(entry.id) or entry.id.begins_with("22_bellarch/"),"锚点越权 "+entry.id)
		keys[entry.id] = entry
	for id in CUTS:
		ask(keys.has(id) and keys[id].kind=="gate" and keys[id].position==CUTS[id][0] and keys[id].direction==CUTS[id][1],"口锚不符 "+id)
		ask((world.get_node(id) as Marker3D).transform.basis.z.dot(CUTS[id][1])<-.9999,id+" 朝向")
	var addresses := {}
	for x in 16:
		for z in 16:
			var p := Vector3(-6144+256*x,-228,-2048+256*z)
			var cell := D.R.address(p)
			addresses[cell] = true
			ask(cell==Vector2i(x+40,z+56) and D.R.inside(p),"地址偏差 "+str(cell))
	ask(addresses.size()==256 and not D.R.inside(Vector3(-2048,-228,0)) and not D.R.inside(Vector3(-4096,-96,0)),"半开边界")
	ask(world.floor_height(S+Vector3(0,38,0))==-INF and world.blocked(S+Vector3(0,38,0)),"无法到达面")
	ask(world.floor_height(Vector3(-7000,-228,0))==-INF and world.blocked(Vector3(-7000,-228,0)),"越区采样")
	var failures := 0
	for r in range(1,17):
		for i in 96:
			var q := S+Vector3(cos(TAU*i/96),0,sin(TAU*i/96))*(r*.25)
			if world.blocked(q) or world.floor_height(q)!=S.y:
				if failures<2: print("22_出生坪不净 ",q-S)
				failures += 1
	ask(failures==0,"出生坪 4 米有 "+str(failures)+" 处受阻")
	for k in range(31):
		for i in 9:
			var off := (ret-S).normalized().cross(Vector3.UP)
			var at := S.lerp(ret,k/30.0)+off*(i-4)*.375
			ask(not world.blocked(at),"归铃 3 米线 "+str(at-S))
	print("22_契约 九接口 / 锚 ",keys.size()," / 地址 ",addresses.size()," / 归铃距离 ",S.distance_to(ret)," / 4 米安全坪坏点 ",failures)

func _cross(id: String) -> String:
	var survey: Dictionary = world.tunnels.profiles[id]
	var target: Vector3 = CUTS[id][0]
	var side: Vector3 = CUTS[id][2]
	var axis: Vector3 = CUTS[id][1]
	var view: MeshInstance3D = survey.mesh
	var attrs := view.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = attrs[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = attrs[Mesh.ARRAY_NORMAL]
	if survey.material!="deep_slate_01" or survey.axis!=side or survey.normal!=Vector3.UP:
		return id+" 材质或轴向异常"
	var reverse := world.global_transform.affine_inverse()*view.global_transform
	for k in 5:
		var delta := (k-2)*3
		for n in [0.0,16.0]:
			var desired: Vector3 = target+side*delta-axis*n
			var min_d := INF
			for j in vertices.size():
				if normals[j].dot(Vector3.UP)>.999:
					min_d = minf(min_d,desired.distance_to(reverse*vertices[j]))
			if min_d>.00025:
				return "%s 落脚面 偏移 %+d 进深 %.0f 误差 %.3f 毫米"%[id,delta,n,min_d*1000]
			if absf(world.floor_height(desired)-desired.y)>.00025:
				return id+" 碰撞面偏差 "+str(desired)
	for vertex in ARCH:
		var desired: Vector3 = target+side*vertex.x+Vector3.UP*vertex.y
		var delta := INF
		for p in vertices:
			delta = minf(delta,desired.distance_to(reverse*p))
		if delta>.00025:
			return id+" 拱形不符 "+str(vertex)+" 差米 "+str(delta)
	return ""

func _seams() -> void:
	for id in CUTS:
		var result := _cross(id)
		ask(result.is_empty(),result)
		var p: Vector3 = CUTS[id][0]
		var out: Vector3 = CUTS[id][1]
		var bar := p-out*10
		ask(world.blocked(bar) and world.tunnels.seals[id].collision_layer==1,"默认未闭 "+id)
		ask(world.action(bar-out*1.53)=="循标返程","终点提示 "+id)
		world.set_gate_open(id,true)
		ask(not world.blocked(bar) and world.tunnels.seals[id].collision_layer==0,"开启失败 "+id)
		for k in 16:
			var offset: Vector3 = CUTS[id][2]
			var at := p-out*(k+.48)
			for d in [-4,0,4]:
				var where: Vector3 = at+offset*d
				ask(absf(world.floor_height(where)-p.y)<.00025 and not world.blocked(where),id+" 接应段错误 "+str(where))
		world.set_gate_open(id,false)
		var lane: PackedVector3Array = D.R.access(id)
		lane.append_array(world.tunnels.roads[id].slice(1))
		lane[-1] -= out*10.86
		var blocked_count := 0
		var sampled := 0
		for sense in 2:
			for i in range(1,lane.size()):
				var m := ceili(lane[i-1].distance_to(lane[i])/.85)
				for j in m:
					var local := lane[i-1].lerp(lane[i],j/float(m))
					if world.blocked(S+local) or absf(world.floor_height(S+local)-S.y-local.y)>.04:
						if blocked_count==0: print("22_道路疑点 ",id," ",local)
						blocked_count += 1
					sampled += 1
			lane.reverse()
		ask(blocked_count==0,id+" 入返路径受阻 "+str(blocked_count))
		print("22_口 ",id," 栅门内 10 米 / 16 米接应 / 双向几何采样 ",sampled," 异常 ",blocked_count)
	var affected: MeshInstance3D = world.tunnels.profiles["D21_22"].mesh
	var saved := affected.transform
	affected.position.y += .001
	var report := _cross("D21_22")
	ask(report.contains("D21_22") and report.contains("误差"),"未识别一毫米偏差")
	affected.transform = saved
	ask(_cross("D21_22").is_empty(),"接缝恢复失败")
	print("22_实物偏移注入 +1 毫米 → ",report,"；复原后 ",_cross("D21_22")=="")

func _physical(p: Vector3) -> float:
	var params := PhysicsRayQueryParameters3D.create(S+p+Vector3.UP*1.3,S+p-Vector3.UP*1.2,3)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return -INF
	return hit.position.y-S.y

func _spaces() -> void:
	var routes: Array[Vector3] = [Vector3(51,D.R.bridge_y(51),0),Vector3(51,-12,0),Vector3(76,0,0),Vector3(68,12,11),Vector3(94.725,-6,26)]
	for sample in routes:
		var top := _physical(sample)
		var expected := world.floor_height(S+sample)-S.y
		ask(absf(top-expected)<.006 and absf(top-sample.y)<.006,"桥、桥下或多层碰撞 "+str(sample)+" 射线 "+str(top))
		print("22_分层实射 ",sample," 台面 ",top," 接口 ",expected)
	for spec in D.R.HOUSES:
		var c: Vector3 = spec[0]
		var v: Vector3 = [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD][spec[1]]
		for i in 39:
			var point := c+v*i*.21
			var open := not world.blocked(S+point) and absf(_physical(point)-c.y)<.012
			ask(open,spec[2]+" 门厅障碍 "+str(point))
			clearance_samples += 1
		ask(world.read_story(S+c)!="",spec[2]+" 近景不可读")
		ask(world.blocked(S+c-v*6),spec[2]+" 后墙无阻挡")
	for q in D.R.TALES:
		ask(world.read_story(S+q[0])!="","栈街旧事不可读 "+q[1])
	ask(world.marks.size()==12,"旧事去重不满十二")
	var hits := world.floors.floors.size()
	world.set_low_detail(true)
	world.set_night(.95)
	ask(world.book.mat.get_shader_parameter("spare") and world.book.mat.get_shader_parameter("dusk")>.94,"轻装与夜景")
	ask(not world.book.detail[0].visible and not world.book.local_lamps[0].visible,"低档细件隐藏")
	world.set_low_detail(false)
	world.set_night(.16)
	ask(world.book.detail[0].visible and world.book.local_lamps[0].visible and hits==world.floors.floors.size(),"高档恢复与实面保留")
	ask(world.book.objects.size()==9 and world.book.observed.size()==9 and world.audio.sounds.size()==10,"实例资源数")
	print("22_六仓门厅与门外射线 ",clearance_samples," / 旧事 ",world.marks.size()," / 高低档行走面 ",hits/3)

func _disk() -> void:
	var disk := Store.new("test_verify_%d_%d"%[Time.get_unix_time_from_system(),OS.get_process_id()])
	ask(disk.recover().is_empty() and disk.problem=="没有存档","缺档应可新开")
	var good := world.snapshot()
	ask(disk.commit(good),"隔离档首次落盘 "+disk.problem)
	var valid := disk.picked
	var bad := good.duplicate(true)
	bad.meal.erase("held_by")
	var payload := JSON.stringify(bad,"",true,true)
	var file := FileAccess.open(disk.folder+"/22_000000000002.sav",FileAccess.WRITE)
	if file==null:
		ask(false,"缺字段注入未落盘")
		return
	file.store_string(JSON.stringify({"body":payload,"sha256":payload.sha256_text()}))
	file.close()
	ask(not world.restore(bad) and world.last_error.contains("meal.held_by"),"缺字段没有定位")
	ask(world.snapshot()==good,"拒绝损坏档后污染运行中状态")
	var repaired := disk.recover()
	ask(disk.picked==valid and disk.rejected.size()==1 and disk.rejected[0].contains("meal.held_by"),"没有自动找到完整上一档")
	ask(world.restore(repaired) and world.marks.size()==12,"回读完整档仍失败")
	print("22_缺字段注入 ",disk.rejected," → 读回 ",disk.picked," 旧事 ",world.marks.size())
	ask(disk.commit(world.snapshot()) and disk.picked=="22_000000000003.sav","恢复后新号留档")
	for item in [["meal","seated",2],["lift","target",8],["lift","speed",INF],["lift","height",-12.005],["meal","held_by","双份"],["meal","id","未知"]]:
		var forged := good.duplicate(true)
		forged[item[0]][item[1]]=item[2]
		ask(not world.restore(forged),"异常档未拒绝 "+str(item))
	ask(world.restore(stock),"恢复初始实例")

func _tick(wish := Vector3.ZERO) -> void:
	await physics_frame
	world.advance(T)
	pilot.step(wish,T,false,true)
	step_frames += 1
	if not pilot.grounded:
		dropped += 1
	if pilot.on_car:
		max_slip = maxf(max_slip,absf(pilot.position.y-S.y-world.lift.center_y))

func _threshold() -> void:
	var start := S+Vector3(69,-12,24)
	pilot.place(start)
	await _tick()
	ask(world.act("捧起餐箱",pilot.position,"22_bellarch/grab"),"提梁未捧起")
	ask(not world.act("捧起餐箱",pilot.position,"22_bellarch/grab"),"提梁重复")
	for off in [Vector3(-3.04,-12,0),Vector3(3.04,-12,0),Vector3(1.34,-12,-1.925)]:
		var probe: Vector3 = S+D.R.PIER+off
		ask(world.action(probe)!="挂好餐箱" and not world.act("挂好餐箱",probe) and world.holder=="手提","门口或吊位错误挂箱 "+str(off))
	for i in 120:
		var delta := S+Vector3(72.48,-12,26)-pilot.position
		if delta.length()<.05: break
		await _tick(delta.normalized())
	ask(absf(pilot.position.x-S.x-72.48)<.071,"未抵达门槛")
	ask(world.call_stop(1,pilot.position),"门槛处选站失败")
	for i in 62:
		await _tick()
	ask(world.lift.guarded and world.lift.brake_for=="门槛有人" and world.lift.center_y== -12.0,"门槛未停台")
	print("22_防夹 脚在门槛 ",pilot.position-S," 请求后 62 帧 台面 ",world.lift.center_y," 护停 ",world.lift.brake_for)
	for i in 45:
		await _tick(Vector3.RIGHT)
	ask(pilot.on_car and not world.lift.guarded and world.lift.speed>0,"通过门槛没有恢复发车")
	for i in 390:
		await _tick()
		if world.lift.dock()==2: break
	ask(world.lift.dock()==2 and pilot.on_car,"待乘后未到桥街")
	ask(world.call_stop(0,pilot.position),"回水脚站失败")
	for i in 410:
		await _tick()
		if world.lift.dock()==0: break
	ask(world.lift.dock()==0 and pilot.on_car,"未降回水脚站")
	var before := pilot.position
	var handoff := S+D.R.PIER+world.lift.HANDOVER+Vector3.UP*world.lift.center_y
	for i in 30:
		if world.action(pilot.position)=="挂好餐箱":
			break
		await _tick((handoff-pilot.position).normalized())
	print("22_走近吊位 从 ",before-S," 至 ",pilot.position-S," 提示 ",world.action(pilot.position))
	ask(pilot.on_car and world.lift.at_hook(pilot.position-S) and not world.blocked(pilot.position),"未实走到可挂箱处")
	ask(world.act("挂好餐箱",pilot.position,"22_bellarch/latch"),"不能挂箱")
	ask(not world.lift.load_hit.disabled and world.blocked(world.box.position),"挂箱实体未接入")
	ask(not world.act("挂好餐箱",pilot.position,"22_bellarch/latch"),"重复挂箱")

func _elevator() -> void:
	var winch := world.lift
	var idle_acc := winch.acceleration(false)
	var load_acc := winch.acceleration(true)
	ask(idle_acc>load_acc and load_acc>0,"载货惯性")
	ask(world.call_stop(3,pilot.position),"未发车")
	ask(not world.call_stop(3,pilot.position),"重复选站")
	for i in 182:
		await _tick()
	var initial := winch.speed
	ask(initial>2.7,"上行过慢")
	ask(world.call_stop(0,pilot.position),"中途突然反向未响应")
	var inverted := false
	var change_max := 0.0
	var before := winch.speed
	var highest := winch.center_y
	for i in 280:
		await _tick()
		highest = maxf(highest,winch.center_y)
		change_max = maxf(change_max,absf(winch.speed-before))
		before = winch.speed
		if winch.speed<-.29:
			inverted = true
			break
	ask(inverted and change_max<=load_acc*T+.0001,"反向不连续，最大单帧速度差 "+str(change_max))
	var sum := winch.cables[0].scale.y+winch.returns[0].scale.y*4.0
	var top: float = winch.cables[0].position.y+winch.cables[0].scale.y
	ask(absf(top-winch.CROWN)<.001 and absf(sum-(winch.CROWN+12-1.9+4*.53))<.001,"绳轮行程不守恒")
	ask(absf(winch.sheaves[0].basis.x.y-sin((winch.center_y+12)/winch.RADIUS))<.001,"转轮脱离行程")
	print("22_反向实测 上行米秒 ",initial," 转折台面 ",highest," 下行米秒 ",winch.speed," 单帧最大变速 ",change_max," 索长守恒米 ",sum)
	for i in 500:
		await _tick()
		if winch.dock()==0: break
	ask(winch.station()==0 and pilot.recoveries==0,"反向后没有归站")
	ask(max_slip<.016 and dropped==0,"换向发生脚底漂移或脱离")
	# 站下保护为故障位置注入。真实正常路线不能进入封闭井道。
	var here := S+Vector3(76,-12,26)
	ask(world.call_stop(1,here),"防夹测试启动")
	for i in 480:
		await _tick()
		if winch.dock()==2: break
	ask(winch.request(0),"下降防夹测试")
	world.set_focus(S+Vector3(76,-2.6,26))
	for i in 55:
		await physics_frame
		world.advance(T)
	ask(winch.brake_for=="台下有人" and absf(winch.center_y)<.002 and absf(winch.speed)<.0001,"井下防夹未停台")
	print("22_台下故障注入 头顶至台底余量米 ",winch.center_y+2.6-Pilot.HEIGHT-.43," 状态 ",winch.brake_for)
