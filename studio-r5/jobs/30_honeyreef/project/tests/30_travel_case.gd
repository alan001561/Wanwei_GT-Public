extends RefCounted
## 主场景脚本化验收。使用真实 CharacterBody3D 运动，仅蜂场时间可精确单步。
const Journey=preload("res://demo/30_journey.tscn")
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const Eco=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const Ledger=preload("res://demo/30_journal.gd")
const P:=Map.NS
const B:=Map.BASE
var tree:SceneTree
var scene
var fails:=0
var checks:=0
var walked:=0.
var series:=""
var previous_buses:=0

func _init(owner: SceneTree, name: String) -> void:
	tree=owner
	series=name
	previous_buses=AudioServer.bus_count

func expect(ok: bool, desc: String) -> bool:
	checks+=1
	if not ok:
		fails+=1
		printerr("未通过 · ",desc)
	return ok

func enter() -> bool:
	scene=Journey.instantiate()
	if not expect(scene!=null and scene.has_method("save_game"),"主场景可实例化"): return false
	scene.test_id=series
	scene.can_quit=false
	tree.root.add_child(scene)
	if not expect(scene.region!=null and scene.region.initialized and scene.journal!=null,"模块与分册就绪"): return false
	scene.set_physics_process(false)
	scene.region.set_physics_process(false)
	if not expect(scene.journal.directory==Ledger.TEST+series,"隔离路径"): return false
	await tree.physics_frame
	await tree.physics_frame
	return true

func leave() -> void:
	if is_instance_valid(scene):
		scene.queue_free()
		await tree.process_frame
		await tree.process_frame
	scene=null
	expect(AudioServer.bus_count==previous_buses,"释放演示音轨")

func advance(sec: float) -> void:
	scene.region.sim.advance(sec)
	scene.region.village.animate(0.)
	scene._hud()

func walk(x: float, z: float, max_steps: int=350) -> bool:
	var goal:=Vector2(x,z)
	var hops:=0
	var prev:Vector3=scene.walker.position
	for step in max_steps:
		var rel:Vector3=scene.walker.position-B
		var towards:=goal-Vector2(rel.x,rel.z)
		if towards.length()<.166:
			scene.pace=Vector3.ZERO
			scene._camera(1./60.)
			scene._hud()
			return expect(not scene.region.blocked(scene.walker.position),"步行落点 "+str(goal))
		# 以脚底真实偏移作为移动量，碰撞、滑行、地面吸附与演示相同。
		var stick:=towards.normalized().rotated(scene.turn)
		scene._tick_movement(1./60.,stick,true)
		var now:Vector3=scene.walker.position
		var dd:=prev.distance_to(now)
		if dd>.196 or not now.is_finite(): return expect(false,"单步跳变 "+str(dd))
		walked+=dd
		hops=hops+1 if dd<.001 else 0
		if hops>12: break
		prev=now
		await tree.physics_frame
	return expect(false,"未走到 %s，停于 %s"%( [goal,scene.walker.position-B] ))

func use(id: String, verb: String="use", wanted:=true) -> bool:
	var near:String=scene.region.nearest(scene.walker.position)
	if not expect(near==P+id,"目标应为 "+id+"，实际为 "+near): return false
	var ok:bool=scene.act(verb)
	return expect(ok==wanted,id+" "+verb+" · "+scene.hud.note)

func write_phase() -> void:
	if not await enter(): return
	var sim=scene.region.sim
	if not expect(scene.startup=="新档" and scene.journal._files().is_empty(),"使用未写过的测试册"): return
	expect(not scene.load_game() and scene.walker.position==B,"缺档从出生点开始")
	expect(scene.region.anchors().size()>=8 and is_zero_approx(scene.walker.position.distance_to(B)),"出生位置与锚点")
	expect(not scene.finish(),"远离共食桌不得结束")
	if not await walk(-.76,-5.91): return
	if not use("first"): return
	if not await walk(1.,-11.7): return
	if not await walk(3.48,-13.08): return
	if not use("marten"): return
	if not await walk(1.031,-11.67): return
	if not await walk(1.192,-10.124): return
	advance(8.6)
	var g:Dictionary=sim.resident(P+"arch")
	expect(g.stage==2 and g.pending==3 and g.tick==21 and g.stock==4,"封盖前一拍")
	use("arch","use",false)
	if not use("arch","move"): return
	expect(not scene.region.village.hives[P+"arch"][0].visible,"提箱后旧台空置")
	if not await walk(-5.412,-10.27): return
	scene.turn=.384
	scene.tilt=-.327
	scene.arm=3.85
	scene.act("lighting")
	scene.act("low")
	scene.act("mute")
	var before:Dictionary=sim.snapshot()
	var point:Vector3=scene.walker.position
	expect(scene.save_game(),"实际写卷 "+scene.journal.error)
	expect(FileAccess.file_exists(scene.journal.directory.path_join(scene.journal.opened)),"已提交文件")
	expect(before==sim.s,"写卷不结算")
	print("留档  ",scene.journal.opened,"  脚底 ",point,"  手持 ",sim.s.carrying,"  群数 ",sim.s.colonies.size(),"  封蜜 ",g.stock,"  待封 ",g.pending,"  进度 ",g.tick,"/22")

func read_phase() -> void:
	if not await enter(): return
	var sim=scene.region.sim
	if not expect(scene.startup=="续行" and scene.journal.opened!="","新实例主动读卷 "+scene.journal.error): return
	var g:Dictionary=sim.in_hand()
	if not expect(not g.is_empty(),"重开后仍手持"): return
	expect(g.uid==P+"colony_00" and sim.resident(P+"arch").is_empty() and sim.s.colonies.size()==3,"不丢群、不复制")
	expect(g.stage==2 and g.stock==4 and g.pending==3 and g.tick==21,"重开进度精确")
	expect(not scene.region.village.pollen.visible,"手持巢箱时不再引向旧台")
	expect(scene.region.low and scene.region.night==1 and scene.sound.silent and absf(scene.turn-.384)<.0001 and absf(scene.arm-3.85)<.001,"视角、声音、昼夜与画质")
	expect(scene.walker.position.distance_to(B+Vector3(-5.412,0,-10.27))<.22,"重开脚底落点")
	var frozen:=g.duplicate(true)
	print("重进  ",scene.journal.opened,"  脚底 ",scene.walker.position,"  手持 ",g.uid,"  待封 ",g.pending,"  进度 ",g.tick,"/22")
	for i in 3:
		scene.region.set_focus(B+Vector3(-1301,-65,253))
		scene.region.set_low_detail(i%2==0)
		scene.region.set_focus(scene.walker.position)
		advance(20.)
		await tree.process_frame
	expect(g==frozen,"携箱经过 60 秒、切档换页，手持群逐字段一致")
	var rejected:Dictionary=sim.act("move",P+"east")
	expect(not rejected.ok and sim.in_hand()==frozen,"已有住户的台拒绝迁入")
	var reopen:bool=scene.load_game()
	expect(reopen and sim.in_hand()==frozen,"反复读卷保持封盖进度")
	if not await walk(-7.574,-9.39): return
	if not use("lean"): return
	expect(sim.s.carrying=="" and sim.s.migrations==1,"只安放一次")
	expect(not scene.region.village.hives[P+"arch"][0].visible and scene.region.village.hives[P+"lean"][0].visible,"新台和原台外观互斥")
	use("lean","use",false)
	advance(.099)
	var trail=scene.region.village.pollen
	var from:Vector3=scene.region.places[P+"first"].p
	var to:Vector3=scene.region.places[P+"lean"].p
	var follow:=0
	var path:PackedVector3Array=scene.region.village.pollen_path
	expect(path.size()==trail.multimesh.visible_instance_count and path.size()==14,"轻量档花粉实际送绘数量")
	for pos in path:
		if pos.distance_to(to)<pos.distance_to(from): follow+=1
		expect(pos.distance_to(Geometry3D.get_closest_point_to_segment(pos,from,to))<2.1,"花粉在新花路上")
	print("花粉路  送绘起点 ",scene.region.village.pollen_start,"  终点 ",scene.region.village.pollen_end,"  轨迹点 ",path.size(),"  靠近新巢 ",follow)
	expect(trail.visible and follow>=5 and follow<=9,"迁入后花粉引向修箱台")
	expect(sim.resident(P+"lean").stock==4 and sim.resident(P+"lean").pending==3,"封盖前 1 毫秒不可提前结算")
	advance(.001)
	expect(sim.resident(P+"lean").stock==7 and sim.resident(P+"lean").pending==0,"恰在最后一拍封好")
	if not use("lean"): return
	var token:int=sim.s.last
	expect(not scene.region.interact(scene.walker.position,"use",P+"lean",token).ok,"同一请求重放被拒绝")
	use("lean","use",false)
	expect(sim.s.honey==3 and sim.s.gathered==3 and sim.resident(P+"lean").stock==4,"只拿三份，留足四份")
	print("迁入  ",sim.resident(P+"lean").site,"  重复采集后随身蜜 ",sim.s.honey,"  季粮 ",sim.resident(P+"lean").stock,"  迁移 ",sim.s.migrations)
	if not await walk(-5.8,-15.947): return
	if not await walk(8.,-15.24): return
	if not await walk(10.951,-15.461): return
	if not await walk(11.,-19.615): return
	if not use("fire"): return
	if not await walk(11.,-15.13): return
	if not await walk(8.331,-7.913): return
	if not await walk(6.4,2.): return
	if not use("meal"): return
	expect(sim.s.sweet==1 and sim.s.honey==1 and sim.s.shared==1 and scene.region.village.sweets.visible,"分食盘有糖，行囊留一份")
	expect(scene.finish() and scene.ended,"返回点保存并结束")
	print("返桌  ",scene.journal.opened,"  随身糖 ",sim.s.sweet,"  随身蜜 ",sim.s.honey,"  共食 ",sim.s.shared)
	await leave()
	if not await enter(): return
	var restored=scene.region.sim
	expect(scene._near_home() and restored.s.shared==1 and restored.s.sweet==1 and restored.s.honey==1,"返桌存退重开")
	expect(restored.s.migrations==1 and restored.resident(P+"arch").is_empty() and restored.resident(P+"lean").stock==4,"箱址在返桌后保留")
	expect(scene.region.village.sweets.visible and scene.region.village.food.visible,"糖盘与石碟复现")
	use("meal","use",false)
	expect(restored.s.shared==1,"同锅不能反复分食")
