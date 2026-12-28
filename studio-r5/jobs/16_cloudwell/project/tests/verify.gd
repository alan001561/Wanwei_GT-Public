extends SceneTree

const Base := "res://districts/glass_deep/16_cloudwell/"
const Scene = preload(Base+"module.tscn")
const P = preload(Base+"16_plan.gd")
const W = preload(Base+"16_water.gd")
const Seam = preload("res://tests/16_seams.gd")
const Journal = preload("res://demo/16_journal.gd")
var m
var count := 0
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, subject: String) -> void:
	count += 1
	if not condition:
		fails += 1
		if fails<45:
			printerr("未过 · ",subject)

func marker_check() -> void:
	for name in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		check(m.has_method(name),"缺接口 "+name)
	check(m.transform==Transform3D.IDENTITY and m.get_parent()==root,"原点")
	check(m.get_node("Spawn").position==P.SPAWN and m.get_node("Return").position.distance_to(P.SPAWN)==7.0,"出生与返回")
	check(m.find_children("*","Camera3D").is_empty() and m.find_children("*","WorldEnvironment").is_empty(),"仅演示层设相机和环境")
	var ids := {}
	for a in m.anchors():
		check(a.has("position") and a.has("kind") and not ids.has(a.id) and (a.id.begins_with("16_cloudwell") or a.id in Seam.Fixed),"锚点 "+a.id)
		ids[a.id]=a
	for x in range(-16,17):
		for z in range(-16,17):
			if x*x+z*z>256:
				continue
			var pos := P.SPAWN + Vector3(x*.25,0,z*.25)
			check(not m.blocked(pos) and m.floor_height(pos)==-228.0,"出生盘 "+str(pos))
	for x in range(-6,7):
		for z in range(0,29):
			check(not m.blocked(P.SPAWN+Vector3(.25*x,0,.25*z)),"返回通道")
	check(P.cell(Vector3(-10240,-228,-6144))==Vector2i(24,40),"首地址")
	check(P.cell(Vector3(-6144.01,-228,-2048.01))==Vector2i(39,55),"末地址")
	check(not P.inside(Vector3(-6144,-264,-4640)) and not P.inside(Vector3(-7520,-276,-2048)),"半开边")
	check(m.floor_height(P.SPAWN+Vector3(-680,0,-600))==-INF and m.blocked(P.SPAWN+Vector3(-680,0,-600)),"无面")
	for id in Seam.Fixed:
		var spec: Array=Seam.Fixed[id]
		var pos: Vector3 = spec[0]
		check(ids.has(id) and ids[id].position==pos and m.get_node(id).position==pos,"岛内标记 "+id)
		check((-m.get_node(id).basis.z).is_equal_approx(spec[1]),"标记朝外 "+id)
		var cut := Seam.read_mesh(id)
		var problem := Seam.diagnose(id,cut)
		check(problem=="",problem)
		var fault := cut.duplicate(true)
		var idx: int = fault.floor.find(pos)
		if idx>=0:
			fault.floor[idx] += Vector3.UP*.001
		var pinpoint := Seam.diagnose(id,fault)
		print("毫米故障注入 · ",pinpoint)
		check(pinpoint.contains(id) and pinpoint.contains("floor") and pinpoint.contains("毫米"),"接缝错检")
		check(Seam.diagnose(id,Seam.read_mesh(id)).is_empty(),"复原 "+id)
		var back: Vector3 = spec[1]
		check(m.blocked(pos-back*9.9) and not m.blocked(pos-back*11.1),"默认关闭 "+id)
		check(m.interact(pos-back*11.1).event=="home","终点返程引导")
		m.set_gate_open(id,true)
		for j in range(1,17):
			for k in range(-6,7):
				var q: Vector3 = pos-back*j+spec[2]*k
				check(not m.blocked(q) and m.floor_height(q)==pos.y,"接缝通行 "+str(q))
		check(not m.land.visible_items["screen_"+id].visible,"去帘")
		m.set_gate_open(id,false)
		check(m.blocked(pos-back*1.0),"撤销接缝")
	print("坐标 · ",ids.size()," 个唯一锚点，入口盘、返回线、两口开闭、断面和法线已核")

func physics_check() -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for p in [Vector3.ZERO,Vector3(-25,0,-47),Vector3(-25,-9,-47),Vector3(0,-5,-33),Vector3(0,-11,-59)]:
		var q: Vector3 = p + P.SPAWN
		var ray := PhysicsRayQueryParameters3D.create(q+Vector3.UP*1.52,q-Vector3.UP*1.37)
		var hit := space.intersect_ray(ray)
		check(not hit.is_empty() and absf(hit.position.y-q.y)<.012,"物理地高 "+str(q)+" "+str(hit.get("position")))
		check(absf(m.floor_height(q)-q.y)<.012 and not m.blocked(q),"查询地高 "+str(p))
	for g in P.GATES.values():
		var pos: Vector3 = P.SPAWN+g[0]+Vector3.UP*1.27
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos-g[1]*14,pos-g[1]*7))
		check(not hit.is_empty() and absf(pos.distance_to(hit.position)-10.18)<.025,"关闭碰撞竹帘")
	check(m.blocked(P.SPAWN+P.PLACES[4]+Vector3(0,0,-1.52)),"灶台碰撞")
	check(not m.blocked(P.SPAWN+P.PLACES[4]),"灶前净空")

func story(i: int) -> Dictionary:
	return m.interact(P.SPAWN+P.STORIES[i][1])

func plot(i: int) -> Dictionary:
	return m.interact(P.SPAWN+P.FIELDS[i].interaction)

func test_food() -> void:
	var before := fails
	var start: Dictionary = m.snapshot()
	check(not plot(3).ok and not story(5).ok,"未灌未割不能蒸")
	check(story(0).event=="join" and not story(0).ok,"断槽只接一次")
	check(m.land.visible_items.mended.visible and not m.land.visible_items.leak.visible,"接槽实物")
	m.step_ms(8250)
	check(plot(1).ok and not plot(1).ok and m.water.grain==1,"收割幂等")
	var second: Dictionary = m.snapshot()
	check(m.water.tier()==2 and second.wet[6]==0 and second.wet[3]>second.wet[4] and second.wet[4]>second.wet[5],"二级独立湿度")
	m.step_ms(4760)
	m.restore(JSON.parse_string(JSON.stringify(second)))
	check(m.snapshot()==second and not plot(1).ok and m.water.tier()==2,"二级回读不倒流不重复")
	check(m.land.gardens[1].cut and not m.land.gardens[0].cut and not m.land.visible_items.inlet_6.visible,"视图回读")
	var broken := second.duplicate(true)
	broken.erase("wet")
	m.restore(broken)
	print("缺字段故障注入 · ",m.last_problem)
	check(m.last_problem.contains("wet") and second==m.snapshot(),"坏档不污染旧值")
	m.restore(second)
	check(m.last_problem.is_empty(),"坏档恢复")
	m.step_ms(20000)
	check(m.water.tier()==4 and m.water.wet.count(1000)==12,"全田灌满")
	check(story(5).event=="cook" and not story(5).ok and m.water.grain==0,"投谷与防重")
	m.step_ms(4199)
	check(not story(5).ok and m.land.visible_items.rice_steam.visible,"锅里有汽，不可抢领")
	m.step_ms(1)
	check(story(5).event=="take" and not story(5).ok,"取饭一次")
	check(story(1).event=="share" and not story(1).ok and m.land.visible_items.second_setting.visible,"一饭相聚")
	var done: Dictionary = m.snapshot()
	m.restore(start)
	check(not m.land.visible_items.second_setting.visible and not m.land.visible_items.mended.visible,"清空视图")
	m.restore(done)
	check(m.land.visible_items.second_setting.visible and m.land.gardens[1].cut,"重进留有碗筷与割茬")
	for i in range(2,13):
		if i!=5:
			check(story(i).ok,"叙事点 "+str(i))
	print("实物链 · 连接、二级重入、割谷、蒸饭、携带、同席、环境回读，失败 ",fails-before)

func test_roads() -> void:
	var walked := 0.0
	for name in ["east","south","cut"]:
		var route: Array = P.ROADS[name].duplicate()
		if name!="cut":
			var id := "D16_17" if name=="east" else "D16_21"
			route.append(P.GATES[id][0]-P.GATES[id][1]*11.0)
		var pos: Vector3 = P.SPAWN+route[0]
		for run_idx in 2:
			for j in range(1,route.size()):
				var target: Vector3 = P.SPAWN+route[j]
				var step := target-pos
				step.y = 0
				pos = m.surface.walk(pos,step)
				if run_idx==0 and j<P.ROADS[name].size():
					walked += route[j-1].distance_to(route[j])
				check(pos.distance_to(target)<.046,"逐步行走 "+name+" "+str(j)+" "+str(pos.distance_to(target)))
			route.reverse()
		check(pos.distance_to(P.SPAWN+route[0])<.046,"折返 "+name)
	print("分段去重中心线 %.3f 米 · 子步上限 0.24 米，往返各一遍"%walked)
	check(walked>=6000,"去重长度")

func run() -> void:
	var t := Time.get_ticks_usec()
	m=Scene.instantiate()
	root.add_child(m)
	m.set_process(false)
	await physics_frame
	await physics_frame
	print("场景就绪 %.1f 毫秒，静态内存 %.2f MiB（无窗口）"%[(Time.get_ticks_usec()-t)*.001,OS.get_static_memory_usage()/1048576.0])
	marker_check()
	physics_check()
	test_food()
	for b in [true,false]:
		m.set_night(float(int(b)))
		m.set_low_detail(b)
		check(m.land.low==b and m.land.stone.low==b and m.land.stone.night==m.night,"昼夜档位")
		check(m.land.gardens[1].cut and m.floor_height(P.SPAWN)==P.SPAWN.y,"档位不改物理和进度")
		m.set_focus(P.SPAWN+P.ROADS.east[84])
		await process_frame
		m.set_focus(P.SPAWN)
		await process_frame
	test_roads()
	print("总校验 ",count,"，失败 ",fails,"，耗时 %.1f 毫秒，无窗口峰值 %.2f MiB"%[(Time.get_ticks_usec()-t)*.001,OS.get_static_memory_peak_usage()/1048576.0])
	m.queue_free()
	await process_frame
	quit(1 if fails else 0)
