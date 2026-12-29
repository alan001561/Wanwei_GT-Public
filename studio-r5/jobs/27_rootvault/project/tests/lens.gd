extends SceneTree
## 额外测量山路外缘、根拱、路歇和急转时的镜头。第 8 层只在此进程里装入供独立比对的原件。
const Scene:=preload("res://demo/27_visit.tscn")
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var demo
var witness:=StaticBody3D.new()
var models:={}
var labels:=[]
var samples:=[]
var attempts:=0
var rays:=0
var failures:=0
var first_faults:=[]
var contacts:={}
var shortest:=INF
var retracted:=0
var invisible_limits: Array[RID]=[]
var changes:=[]
var cloth_points:=0
var cloth_pick_difference:=0.

func _initialize()->void:
	run.call_deferred()

func reference(key: String,p: Vector3,angle: float,scale: float)->void:
	if not models.has(key):
		var surface: ConcavePolygonShape3D=demo.zone.art.asset(key).create_trimesh_shape()
		surface.backface_collision=true
		models[key]=surface
	var item:=CollisionShape3D.new()
	item.position=p
	item.rotation.y=angle
	item.scale=Vector3.ONE*scale
	item.shape=models[key]
	witness.add_child(item)
	labels.append(key)

func prepare()->void:
	witness.collision_layer=8
	witness.collision_mask=0
	witness.position=G.ORIGIN
	for entry in demo.zone.geometry.pieces:
		var key: String=entry[0]
		if key.begins_with("valley_") or key.begins_with("bowl_") or key.begins_with("arbor_") or key.begins_with("tale_") or key.begins_with("halt_") or key in ["tea_fire","guide"]:
			reference(key,G.vec(entry[1]),entry[2],entry[3])
	for site in demo.zone.geometry.sites:
		if site.kind=="plot":reference("shade_"+str(int(site.i)%3),G.vec(site.p),0.,1.)
	for id in demo.zone.land.gates:
		var entry: Array=demo.zone.art.gates[id]
		var limit: StaticBody3D=entry[1].get_parent()
		invisible_limits.append(limit.get_rid())
		var door: Node3D=entry[0]
		for node in door.get_children():
			if node is MeshInstance3D:reference("terminus",door.transform*node.position,door.rotation.y,1.)
	root.add_child(witness)

func test_point(p: Vector3,tag: String)->void:
	var y: float=demo.zone.floor_height(p)
	if not is_finite(y):return
	p.y=y
	if demo.zone.blocked(p):return
	demo.p=p
	demo.zone.set_focus(p)
	var space:=demo.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var ray:=PhysicsRayQueryParameters3D.create(p,p+Vector3.UP,15,invisible_limits)
	ray.hit_back_faces=true
	ray.hit_from_inside=true
	var faults:=failures
	var start:=attempts
	var reach:=9.
	for i in 12:
		demo.yaw=i*TAU/12.+.023
		for tilt in [-.427,.093,.627]:
			demo.pitch=tilt
			demo.distance=7.51
			demo.update_camera(.01667,true)
			var camera: Camera3D=demo.camera
			var eye: Vector3=demo.eye
			var path:=camera.position-eye
			reach=minf(reach,path.length())
			attempts+=1
			if path.length()<7.50:retracted+=1
			# 验中轴和 19.5:9 近裁面四角。视锥前方的物件无需回缩。
			var half_y:=camera.near*tan(deg_to_rad(camera.fov*.5))
			var half_x:=half_y*19.5/9.
			for corner in [Vector2.ZERO,Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
				ray.from=eye
				ray.to=camera.position
				if corner!=Vector2.ZERO:
					ray.to+=camera.basis*Vector3(corner.x*half_x,corner.y*half_y,-camera.near)
				var hit:=space.intersect_ray(ray)
				rays+=1
				if hit.is_empty():continue
				failures+=1
				var name: String=labels[hit.shape] if hit.collider==witness else str(hit.collider.name)
				contacts[name]=contacts.get(name,0)+1
				if failures<30:
					first_faults.append([tag,str(p),name,i,tilt,str(corner),eye.distance_to(hit.position),path.length()])
					if failures<=8:print("遮挡 ",first_faults[-1])
	shortest=minf(shortest,reach)
	samples.append([tag,p.x,p.y,p.z,attempts-start,failures-faults,reach])

func change_result(label: String,value: bool)->void:
	changes.append([label,value])
	if not value:
		failures+=1
		print("失败　",label)

func moving_surfaces()->void:
	var area:=demo.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for id in demo.zone.land.gates:
		var gate: Array=demo.zone.land.gates[id]
		var start: Vector3=G.ORIGIN+gate[0]-gate[1]*10.2
		demo.p=start
		demo.zone.set_focus(start)
		var query:=PhysicsRayQueryParameters3D.create(start+Vector3.UP*1.55,start+Vector3.UP*1.55+gate[1]*3.,4)
		for opened in [false,true,false]:
			demo.zone.set_gate_open(id,opened)
			demo.update_camera(.02,true)
			await physics_frame
			var hit:=area.intersect_ray(query)
			change_result(id+(" 撤去门面" if opened else " 门面就位"),hit.is_empty()==opened and demo.lens_gates[id].disabled==opened)
	for i in 8:
		var plot: Dictionary=demo.site("plot",i)
		demo.p=G.ORIGIN+G.vec(plot.access)
		demo.zone.set_focus(demo.p)
		for j in 3:
			var event: Dictionary=demo.zone.interact_27(plot.id,"shade",demo.p)
			demo.update_camera(.02,true)
			var actual: ConcavePolygonShape3D=demo.lens_shades[i].shape
			var shade: MeshInstance3D=demo.zone.art.garden_nodes[plot.id+"_shade"]
			var reference_faces: PackedVector3Array=shade.mesh.get_faces()
			var src:=shade.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array=src[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=src[Mesh.ARRAY_INDEX]
			var got:=actual.get_faces()
			var exact:=got.size()==indices.size() and got.size()==reference_faces.size()
			if exact:
				for n in got.size():
					# 碰撞面必须逐点等于渲染网格。拾取三角树的压缩误差单列。
					if got[n]!=vertices[indices[n]]:exact=false
					cloth_pick_difference=maxf(cloth_pick_difference,got[n].distance_to(reference_faces[n]))
					cloth_points+=1
			change_result("畦 %d 帘面 %d"%[i,j],event.ok and exact and shade.visible)
		await process_frame
	print("四口门面开合与八畦换帘　",changes.size()," 次　比对帘面顶点 ",cloth_points,
		"　拾取三角树最大差 %.8f 米"%cloth_pick_difference)

func run()->void:
	demo=Scene.instantiate()
	demo.test_mode=true
	root.add_child(demo)
	demo.set_physics_process(false)
	demo.zone.suspended=true
	prepare()
	await physics_frame
	await physics_frame
	for i in 16:
		var route: Array=demo.zone.geometry.paths[i].line
		for j in range(1,route.size()-1):
			if j%11!=1 and j<route.size()-7:continue
			var pivot:=G.vec(route[j])+G.ORIGIN
			if demo.zone.blocked(pivot):continue
			var along:=G.vec(route[j+1])-G.vec(route[j-1])
			var side:=along.cross(Vector3.UP).normalized()
			for sign_ in [-1,1]:
				var at:=pivot
				for step in 32:
					var to: Vector3=demo.zone.land.step_from(at,side*float(sign_)*.21)
					if to==at:break
					at=to
				test_point(at,"%02d_%03d_%d"%[i,j,sign_])
		await process_frame
	for site in demo.zone.geometry.sites:
		test_point(G.ORIGIN+G.vec(site.access),site.id)
		if site.has("segment") or site.kind=="gate":await process_frame
	await moving_surfaces()
	if samples.size()<300 or attempts!=samples.size()*36 or rays!=attempts*5:failures+=1
	print("独立三角面 ",models.size()," 种　站位 ",samples.size(),"　机位 ",attempts,"　回缩 ",retracted,
		"　近面与中轴 ",rays,"　最短 %.3f 米　失败 %d"%[shortest,failures])
	if not contacts.is_empty():print("接触分布 ",contacts)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var out:=FileAccess.open("res://.27_test/27_lens.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":rays+changes.size(),"rays":rays,"changes":changes,"failures":failures,"stations":samples.size(),"cameras":attempts,
		"retracted":retracted,"shortest":shortest,"models":models.size(),"contacts":contacts,"examples":first_faults,
		"cloth_vertices":cloth_points,"picking_tree_peak_difference_m":cloth_pick_difference,
		"columns":["label","x","y","z","views","intersections","shortest"],"samples":samples}))
	out.close()
	await demo.audio.drain()
	demo.queue_free()
	witness.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
