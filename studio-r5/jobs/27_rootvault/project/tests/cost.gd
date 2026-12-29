extends SceneTree
## 无窗口 CPU 侧计量。单次更新不包含 GPU、系统合成、显示器等待。
const Scene:=preload("res://demo/27_visit.tscn")
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const Review:=preload("res://demo/27_review.gd")
var scene
var log_rows:=[]
var failures:=0
var site_checks:=0
var observations:=[]
var latency:=[]

func _initialize():
	run.call_deferred()

func grade(test: bool,why: String) -> void:
	site_checks+=1
	if test:return
	failures+=1
	if failures<25:print("失败　",why)

func measure(label: String) -> void:
	var art=scene.zone.art
	var unique:={}
	var triangles:=0
	var individual:=0
	var grouped:=0
	for child in art.get_children():
		if child is MeshInstance3D and child.visible:
			individual+=1
			unique[child.mesh.resource_name]=true
			triangles+=int(child.mesh.surface_get_array_index_len(0)/3.)
		elif child is MultiMeshInstance3D and child.visible:
			grouped+=child.multimesh.instance_count
			unique[child.multimesh.mesh.resource_name]=true
			triangles+=int(child.multimesh.mesh.surface_get_array_index_len(0)/3.)*child.multimesh.instance_count
	var memory:=OS.get_static_memory_usage()
	var line:={"caption":label,"low":scene.low,"static_bytes":memory,"cached_meshes":art.meshes.size(),"visible_keys":unique.size(),
		"individual":individual,"multimesh_instances":grouped,"before_frustum_faces":triangles,"addresses_near":art.land.loaded_addresses.size(),"nodes":get_node_count()}
	print(label,"　",("低" if scene.low else "高"),"　静态 %.2f MiB　候选面 %d　布景和群落 %d / %d"%[memory/1048576.,triangles,individual,grouped])
	log_rows.append(line)

func check_guide(end: String,seed: Vector3) -> Vector3:
	var guide=scene.travel
	guide.plan(seed,end,end)
	var p:=seed
	var steps:=0
	var t:=0.
	while guide.travelling and steps<15000:
		var direction: Vector3=guide.steer(p,.048)
		if not guide.travelling:break
		var remaining: Vector3=guide.follow[guide.next]-p
		remaining.y=0.
		var target: Vector3=scene.zone.land.move(p,direction*minf(.54,remaining.length()))
		t+=target.distance_to(p)
		p=target
		steps+=1
	var dist:=p.distance_to(guide.goal)
	grade(dist<.39,"循灯 "+end+" 距目标 "+str(dist)+" 停在 "+str(p))
	print("循灯到 ",end,"　输入步 ",steps,"　实际 %.2f 米　余距 %.3f 米"%[t,dist])
	return p

func shot_tests() -> void:
	var lenses:=0
	var positions:=Review.views(scene.zone.geometry)+Review.contacts()
	for row in positions:
		var at:=G.vec(row[1])+G.ORIGIN
		var to:=G.vec(row[2])+G.ORIGIN
		scene.camera.position=at
		scene.camera.look_at(to,Vector3.UP)
		scene.camera.fov=row[3]
		var query:=PhysicsRayQueryParameters3D.create(at,to,7)
		var hit: Dictionary=scene.get_world_3d().direct_space_state.intersect_ray(query)
		var record:={"view":row[0],"first_hit_m":-1.,"target_m":at.distance_to(to),
			"from":row[1],"target":row[2],"fov":row[3],"relative_to":"Spawn"}
		grade(G.contains(at) and G.contains(to),row[0]+" 在区内")
		if row.size()>4:
			var foot:=G.ORIGIN+G.vec(row[4])
			record.foot=row[4]
			grade(not scene.zone.blocked(foot) and absf(scene.zone.floor_height(foot)-foot.y)<.001,row[0]+" 空挂点落脚")
		if not hit.is_empty():
			record.first_hit_m=at.distance_to(hit.position)
			record.collision=hit.collider.name
		if row[0]=="03_八畦回看":
			grade(hit.is_empty(),"八畦回看中心未受帘面遮挡")
			for j in 8:
				var soil:=G.vec(scene.site("plot",j).p)+G.ORIGIN+Vector3.UP*.51
				grade(scene.camera.is_position_in_frustum(soil),"八畦回看纳入第 %d 畦"%j)
		if scene.camera.is_position_in_frustum(to):lenses+=1
		observations.append(record)
		print("机位　%s　中心射线 %.2f / %.2f 米"%[row[0],record.first_hit_m,record.target_m])
	grade(lenses==positions.size(),"复拍机位的轴线目标")
	scene.camera.fov=69.
	scene.p=G.ORIGIN
	scene.yaw=.082
	scene.update_camera(.04,true)
	var targets:=[Vector3(-2.72,.74,-5.93),Vector3(0,16.86,-33.1),Vector3(0,21.15,-33.1),G.vec(scene.site("brew",1).p)+Vector3.UP*1.15]
	for q in targets:
		grade(scene.camera.is_position_in_frustum(G.ORIGIN+q),"开局取景 "+str(q))
		var ray:=PhysicsRayQueryParameters3D.create(scene.camera.position,G.ORIGIN+q,7)
		var hit: Dictionary=scene.get_world_3d().direct_space_state.intersect_ray(ray)
		var gap:=0. if hit.is_empty() else (G.ORIGIN+Vector3(q)).distance_to(hit.position)
		grade(gap<1.2,"开局遮挡 "+str(q)+" 余距 "+str(gap))

func measure_tick(label: String,cross_cells: bool) -> void:
	var samples:=PackedFloat64Array()
	var route: PackedVector3Array=scene.zone.land.gate_line("D27_28")
	for k in 288:
		var mark:=Time.get_ticks_usec()
		if cross_cells:scene.p=route[mini(k,route.size()-1)]
		else:scene.p=G.ORIGIN+Vector3(.73*sin(k*.027),0,1.58*cos(k*.041))
		scene.yaw+=.091
		scene.update_walk(1./60.)
		scene.update_camera(1./60.)
		scene.zone.garden.advance(1./60.)
		if k%9==0:scene.zone.refresh()
		samples.append((Time.get_ticks_usec()-mark)*.001)
		if k%42==0:await process_frame
	var sorted:=samples.duplicate()
	sorted.sort()
	var row:={"label":label,"us_as_ms":Array(samples),"p50":sorted[144],"p95":sorted[273],"p99":sorted[285],"max":sorted[-1]}
	latency.append(row)
	print(label,"　逻辑 p50 / p95 / p99 / max　%.3f / %.3f / %.3f / %.3f 毫秒"%[row.p50,row.p95,row.p99,row.max])

func run() -> void:
	var mark:=Time.get_ticks_usec()
	var baseline:=OS.get_static_memory_usage()
	scene=Scene.instantiate()
	scene.test_mode=true
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.zone.suspended=true
	var startup:=(Time.get_ticks_usec()-mark)*.001
	await physics_frame
	await physics_frame
	print("仅无窗口 CPU 逻辑，启动 %.3f 毫秒，引擎静态内存基线 %.2f MiB"%[startup,baseline/1048576.])
	measure("入口")
	shot_tests()
	var travel_start:=G.ORIGIN
	for key in ["W","E","N","S"]:
		travel_start=check_guide(key,travel_start)
		travel_start=check_guide("A",travel_start)
	check_guide("A",G.ORIGIN+Vector3(0,8.8,-43))
	for s in scene.zone.geometry.sites:
		if not s.has("segment"):continue
		var at:=G.vec(s.access)+G.ORIGIN
		scene.zone.set_focus(at)
		var gates: Dictionary=scene.zone.art.moving_axles
		if s.kind in ["brew","mist"]:
			var moving:=false
			for wheel in gates:
				if wheel.visible and at.distance_to(wheel.global_position)<9.:
					var prior: Basis=wheel.basis
					scene.zone.art._process(.25)
					if not wheel.basis.is_equal_approx(prior):moving=true
			grade(moving,"轮轴 "+s.title)
		grade(not scene.zone.blocked(at) and scene.zone.site_at(at).id==s.id,s.title+" 近接")
		await process_frame
	scene.zone.set_focus(G.ORIGIN)
	for low in [false,true]:
		scene.apply_detail(low)
		scene.p=G.ORIGIN
		scene.zone.set_focus(G.ORIGIN)
		await process_frame
		measure("回圃")
		await measure_tick("圃内转向"+("低" if low else "高"),false)
		await measure_tick("地址压力"+("低" if low else "高"),true)
		measure("东口")
	await scene.audio.drain()
	var peak:=OS.get_static_memory_peak_usage()
	print("静态内存峰值 %.2f MiB　计量核对 %d　失败 %d"%[peak/1048576.,site_checks,failures])
	var data:={"tests":site_checks,"failures":failures,"headless_only":true,"startup_ms":startup,"baseline":baseline,"peak":peak,
		"measurements":log_rows,"lens":observations,"logic_samples":latency}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var f:=FileAccess.open("res://.27_test/27_cost.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"\t"))
	f.close()
	scene.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
