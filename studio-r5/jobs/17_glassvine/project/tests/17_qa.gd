extends SceneTree

# 检查主场景首圈的实物路标，近层卸载，极短退出，公用通道不被新增实物占用。
const VIEW=preload("res://demo/17_guest.tscn")
const O:=Vector3(-4096,-228,-4096)
var checks:=0
var failed:Array=[]
var game
var d
var summary:Dictionary={}

func _initialize() -> void:
	_go.call_deferred()

func probe(yes:bool,label:String) -> bool:
	checks+=1
	if not yes:
		if failed.size()<20:printerr("未通过 ",label)
		failed.append(label)
	return yes

func settle(count:int) -> bool:
	for n in 140:
		d.step_simulation(1./60.)
		if d.waiting.is_empty() and d.details.size()==count:return true
		await process_frame
	return false

func inventory() -> Dictionary:
	var resource_rows:Dictionary={}
	var audio_rows:Dictionary={}
	var hashes:Dictionary={}
	var mounted:=0
	for node in d.basin.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=node
		var source:String=mesh.mesh.resource_path
		var id:=source.get_file().get_basename()
		var xform:Transform3D=d.basin.global_transform.affine_inverse()*mesh.global_transform
		var box:AABB=xform*mesh.mesh.get_aabb()
		probe(source.begins_with(d.AREA+"assets/17_") and source.ends_with(".res"),"局部网格源 "+id)
		probe(mesh.material_override is ShaderMaterial and mesh.material_override.shader==d.material17.shader,"可见件统一材质 "+id)
		probe(box.position.y>=-452. and box.end.y<132.,"包围高度 "+id)
		mounted+=1
		if not resource_rows.has(id):
			var sha:=FileAccess.get_sha256(source)
			hashes[sha]=true
			resource_rows[id]={"instances":0,"sha256":sha,"vertices":mesh.mesh.surface_get_array_len(0),"triangles":mesh.mesh.surface_get_array_index_len(0)/3}
		resource_rows[id].instances+=1
	for key in game.audio17.streams:
		var sound:AudioStreamWAV=game.audio17.streams[key]
		var source:=sound.resource_path
		var sha:=FileAccess.get_sha256(source)
		hashes[sha]=true
		probe(source==d.AREA+"sound/17_"+key+".res","局部音源 "+key)
		probe(sound.format==AudioStreamWAV.FORMAT_16_BITS and sound.mix_rate==24000 and not sound.stereo and sound.data.size()>0,"单声道回读 "+key)
		audio_rows[key]={"sha256":sha,"samples":sound.data.size()/2,"loop":sound.loop_mode==AudioStreamWAV.LOOP_FORWARD}
	probe(resource_rows.size()==46 and audio_rows.size()==13,"首圈全部原生资源实例化")
	print("主场景网格源 ",resource_rows.size(),"　摆放数 ",mounted,"　声音资源 ",audio_rows.size(),"　不同文件摘要 ",hashes.size())
	return {"meshes":resource_rows,"audio":audio_rows,"instances":mounted,"different_hashes":hashes.size()}

func ramp_edges() -> void:
	for side in [-1.,1.]:
		var at:=Vector3(35.042*side,0.,-47.936 if side<0. else -20.064)
		at.y=-13.15
		var p:Vector3=O+at
		p.y=d.floor_height(p)
		var q:Vector3=d.walk_to(p,Vector3(-side*.047,0.,side*.059))
		probe(is_finite(p.y) and absf(q.y-p.y)<.038 and absf(q.x-O.x)>=35.,"两侧坡道边沿不能突然落下 "+str(side))
		at.z=-52. if side<0. else -14.36
		at.y=-13.5
		p=O+at
		q=d.walk_to(p,Vector3(-side*.26,0.,0.))
		probe(absf(q.x-O.x)<34.9 and q.y==p.y,"齐平坡脚仍可通行 "+str(side))

func _go() -> void:
	game=VIEW.instantiate()
	if not probe(game.get("test_slot")!=null,"演示脚本可用"):
		game.free()
		quit(1)
		return
	game.test_slot="17_route_check_sight_"+str(Time.get_ticks_usec())
	root.add_child(game)
	game.set_physics_process(false)
	d=game.district
	await physics_frame
	await physics_frame
	if not probe(await settle(5),"五件路引完成后台加载"):
		print("待取 ",d.waiting,"　已取 ",d.details.keys(),"　",d.last_issue)
		quit(1)
		return
	var catalogue:=inventory()
	ramp_edges()
	var mesh_detail:Dictionary={}
	var material_names:Dictionary={}
	var shape_faces:=PackedVector3Array()
	for key in d.details:
		var mi:MeshInstance3D=d.details[key]
		var label:String=mi.mesh.resource_name
		probe(mi.material_override is ShaderMaterial and mi.material_override.shader==d.material17.shader,"自制材质 "+label)
		probe(mi.mesh.get_surface_count()==1 and mi.mesh.get_aabb().size.y>.01,"网格高度与表面 "+label)
		var arrays:Array=mi.mesh.surface_get_arrays(0)
		var count:int=arrays[Mesh.ARRAY_VERTEX].size()
		for ch in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
			probe(arrays[ch].size()==count,"顶点属性 "+label+" "+str(ch))
		var length17:=0.
		for n in arrays[Mesh.ARRAY_NORMAL]:
			length17=maxf(length17,absf(n.length()-1.))
		probe(length17<.005,"单位法线 "+label)
		for uv in arrays[Mesh.ARRAY_TEX_UV2]:
			material_names[str(int(uv.x))]=true
		mesh_detail[key]={"vertices":count,"faces":mi.mesh.surface_get_array_index_len(0)/3,"max_normal_error":length17}
		shape_faces.append_array(mi.mesh.get_faces())
	# 头部净空按新增场景的真实三角形测试。装饰只在此测试构造专用物理层。
	var test_body:=StaticBody3D.new()
	test_body.collision_layer=16
	var collision:=CollisionShape3D.new()
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(shape_faces)
	collision.shape=shape
	test_body.add_child(collision)
	d.basin.add_child(test_body)
	await physics_frame
	await physics_frame
	var physical:=game.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var beams:=0
	var by_route:Dictionary={}
	for tag in ["bridge","undercroft","left_root","right_root","loft_-1","loft_1","D16_17","D17_18","D17_22"]:
		var line:Array=d.layout.routes[tag]
		var initial:=beams
		var offsets:=[-1.5,-1.,-.46,0.,.46,1.,1.5]
		if tag in ["undercroft","left_root","right_root","D16_17","D17_18","D17_22"]:
			offsets.append_array([-2.5,-2.,2.,2.5])
		for j in range(1,line.size()):
			var a:Vector3=d.WALK.vec(line[j-1])
			var b:Vector3=d.WALK.vec(line[j])
			if a.length_squared()>250.*250.:break
			var dif:Vector3=b-a
			if dif.length_squared()<.0001:continue
			var steps:=maxi(1,ceili(dif.length()/.43))
			var side:=Vector3(-dif.z,0.,dif.x).normalized()
			for i in steps:
				for off in offsets:
					var at:Vector3=a.lerp(b,i/float(steps))+side*off+O
					at.y=d.floor_height(at)
					if not is_finite(at.y):continue
					var q:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.039,at+Vector3.UP*2.13,16)
					q.hit_back_faces=true
					var r:=physical.intersect_ray(q)
					beams+=1
					probe(r.is_empty(),"%s 装饰占道 %s 命中 %s"%[tag,at-O,r.get("position","")])
		by_route[tag]=beams-initial
		probe(by_route[tag]>0,"实测路段 "+tag)
	var lamp_hits:=0
	for hull in d.layout.hulls:
		if not (hull[0].begins_with("灯座") or hull[0].begins_with("归途灯")):continue
		var center:Vector3=d.WALK.vec(hull[1])
		center.y=0.
		if probe(d.blocked(center+O),"实体灯座避让 "+hull[0]):lamp_hits+=1
	probe(lamp_hits==6,"两岸和归途灯座")
	test_body.queue_free()
	await physics_frame
	print("近层完成 ",mesh_detail.keys(),"　净空射线 ",beams,"　灯座 ",lamp_hits)
	var sample:Array=[]
	for n in 4:
		d.set_low_detail(true)
		d.set_night(1.)
		await process_frame
		probe(await settle(4) and not d.details.has("curtains"),"低配拆卸垂藤")
		probe(d.span.fruit.size()==12 and d.floor_height(O)==-228. and not d.blocked(O),"低配仍有田间操作")
		d.set_low_detail(false)
		d.set_night(0.)
		probe(await settle(5) and d.details.has("curtains"),"回高配加载")
		d.set_focus(O+Vector3(477,-22,140))
		d._visibility()
		await process_frame
		probe(await settle(0) and d.details.is_empty(),"离开首圈卸载")
		d.set_focus(O)
		d._visibility()
		probe(await settle(5),"重入首圈")
		await process_frame
		sample.append(OS.get_static_memory_usage())
	print("四次切换后的进程静态内存字节 ",sample)
	summary={"mode":"headless","inventory":catalogue,"meshes":mesh_detail,"material_ids":material_names.keys(),
		"checked_height_m":2.13,"clearance_rays":beams,"rays_per_route":by_route,"lamp_bases":lamp_hits,"memory_samples":sample}
	# 在动作状态闲置时，确认头尾通道未被后来添加的灯座截断。
	for x in [-1.5,-.75,0.,.75,1.5]:
		for j in 30:probe(not d.blocked(O+Vector3(x,0,j*.25)),"入口到归途净宽")
	game.queue_free()
	await process_frame
	await process_frame
	summary.assertions=checks
	summary.failures=failed
	var output:=FileAccess.open("res://isolated_17/17_sights_report.json",FileAccess.WRITE)
	if output:
		output.store_string(JSON.stringify(summary,"\t",true,true)+"\n")
		output.close()
	else:probe(false,"写入净空报告")
	print("可见路标与净空　",checks," 项断言　失败 ",failed.size())
	if failed.is_empty():print("17_SIGNS_OK")
	quit(0 if failed.is_empty() else 1)
