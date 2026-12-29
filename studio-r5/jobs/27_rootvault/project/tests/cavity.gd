extends SceneTree
## 只取实物地壳的双面三角面，排除器物、瀑布、路灯、雾与背景色，测量哪些方向会望穿。
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const Zone:=preload("res://districts/glass_deep/27_rootvault/module.tscn")
var geometry: Dictionary
var world
var shell:=Node3D.new()
var pieces:=[]
var gates:={}
var hits:=0
var gaps:=0
var mouths:=0
var furthest:=0.
var samples:=[]
var details:=[]
var shape_count:=0
var faces:=0
var quality:=[]
var clip_count:=0

func _initialize()->void:
	run.call_deferred()

func mount(entry: Array)->void:
	var piece: Array=entry[0]
	var id: String=piece[0]
	if not (id=="walkable" or id.begins_with("valley_") or id.begins_with("bowl_") or id.begins_with("arch_")):return
	var mesh: ArrayMesh=world.art.asset(id)
	var body:=StaticBody3D.new()
	# 本组正式碰撞只占低两位。每份实面各一位，按当前可见实例合并掩码。
	body.collision_layer=1<<(shape_count+2)
	body.collision_mask=0
	pieces.append(entry)
	var surface:=CollisionShape3D.new()
	var shape:=mesh.create_trimesh_shape()
	shape.backface_collision=true
	surface.shape=shape
	surface.position=G.vec(piece[1])
	surface.rotation.y=piece[2]
	surface.scale=Vector3.ONE*float(piece[3])
	body.add_child(surface)
	shell.add_child(body)
	shape_count+=1
	faces+=int(mesh.surface_get_array_index_len(0)/3.)

func through_gate(origin: Vector3,v: Vector3)->bool:
	for k in geometry.seams:
		var gate: Dictionary=geometry.seams[k]
		var out:=G.vec(gate.out)
		var den:=v.dot(out)
		if den<=0.:continue
		var q:=G.vec(gate.p)-origin
		var t:=q.dot(out)/den
		if t<0. or t>880.:continue
		var offset:=v*t-q
		var u:=absf(offset.z if k in ["W","E"] else offset.x)
		if u<=6.001 and offset.y>=-.001 and offset.y<=minf(10.-u*.25,13.-u)+.001:
			gates[gate.id]=gates.get(gate.id,0)+1
			return true
	return false

func station(label: String,p: Vector3)->void:
	world.set_focus(p+G.ORIGIN-Vector3.UP*1.55)
	var mask:=0
	for i in pieces.size():
		var node: MeshInstance3D=pieces[i][3]
		if node!=null and node.is_visible_in_tree():mask|=1<<(i+2)
	var space:=shell.get_world_3d().direct_space_state
	var query:=PhysicsRayQueryParameters3D.create(p,p+Vector3.UP,mask)
	query.hit_back_faces=true
	var far:=548. if world.low_detail else 880.
	var before:=gaps
	var passages:=mouths
	var local_peak:=0.
	var n:=0
	for elev in [-77.,-54.,-36.,-23.,-11.,-5.,-.75,.75,5.,11.,19.,28.,37.,48.,62.,75.,87.]:
		var theta:=deg_to_rad(float(elev))
		for i in 72:
			var a:=deg_to_rad(5.*i+.29)
			var v:=Vector3(cos(theta)*cos(a),sin(theta),cos(theta)*sin(a))
			query.to=p+v*880.
			var hit:=space.intersect_ray(query)
			if not hit.is_empty():
				hits+=1
				local_peak=maxf(local_peak,p.distance_to(hit.position))
				if p.distance_to(hit.position)>far:clip_count+=1
			elif through_gate(p,v):mouths+=1
			else:
				gaps+=1
				if gaps-before<=4:details.append([label,i*5+.29,elev])
			n+=1
	furthest=maxf(furthest,local_peak)
	samples.append([label,p.x,p.y,p.z,n,mouths-passages,gaps-before,local_peak,world.low_detail,mask])
	if gaps>before:print("未闭合　",label,"　",gaps-before," / ",n)

func run()->void:
	world=Zone.instantiate()
	root.add_child(world)
	world.suspended=true
	geometry=world.geometry
	for entry in world.art.bins:mount(entry)
	root.add_child(shell)
	await physics_frame
	await physics_frame
	var eye:=Vector3.UP*1.55
	for low in [false,true]:
		world.set_low_detail(low)
		var prev:=[hits,mouths,gaps,clip_count]
		gates.clear()
		for key in geometry.pads:station(key,G.vec(geometry.pads[key][0])+eye)
		for i in geometry.paths.size():
			var path: Dictionary=geometry.paths[i]
			var points: Array=path.line
			for j in [1,3,roundi(points.size()*.5),points.size()-4,points.size()-2]:
				station("%02d_%03d"%[i,j],G.vec(points[j])+eye)
			await process_frame
		var counts:={"low":low,"hits":hits-prev[0],"mouths":mouths-prev[1],"uncovered":gaps-prev[2],
			"beyond_far":clip_count-prev[3],"directions":gates.duplicate()}
		quality.append(counts)
		print("轻量" if low else "精细","　实面 ",counts.hits,"　保留口 ",counts.directions,"　未闭合 ",counts.uncovered,"　超出远裁 ",counts.beyond_far)
	var n:=hits+mouths+gaps
	var failures:=gaps+clip_count+int(shape_count!=30)+int(quality[0].directions.size()!=4)+int(quality[1].directions.size()!=4)
	print("洞壁测量　",shape_count," 件，",faces," 面，",samples.size()," 个站位，",n,
		" 条射线，实面 ",hits,"，D 口 ",mouths,"，其余未命中 ",gaps,"　失败 ",failures)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var out:=FileAccess.open("res://.27_test/27_cavity.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":n,"failures":failures,"meshes":shape_count,"faces":faces,
		"hits":hits,"gate_aperture":mouths,"uncovered":gaps,"max_hit_m":furthest,
		"columns":["station","x","y","z","rays","gate","uncovered","max_hit_m","low_detail","mask"],
		"samples":samples,"gaps":details,"quality":quality,"beyond_far":clip_count}))
	out.close()
	shell.queue_free()
	world.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
