extends SceneTree

const BASE := "res://districts/glass_tide/modules/04_rooms/"
var assets: Array[PackedScene] = []
var rooms
var failed := 0

func _init() -> void:
	call_deferred("run")

# 不启编辑器，不写导入缓存。直接读取快照内嵌的 GLB、材质、纹理，保持资源引用。
func cache_models() -> bool:
	for file in DirAccess.get_files_at(BASE+"tableware"):
		if file.get_extension()!="glb":
			continue
		var path := BASE+"tableware/"+file
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
		if doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state)!=OK:
			return false
		var native := doc.generate_scene(state)
		var packed := PackedScene.new()
		if not native or packed.pack(native)!=OK:
			return false
		native.free()
		packed.take_over_path(path)
		assets.append(packed)
	print("内存加载 GLB=",assets.size()," 无编辑器导入")
	return assets.size()==12

func run() -> void:
	if not cache_models():
		push_error("餐具内存加载失败")
		quit(1)
		return
	var mode := OS.get_cmdline_user_args()[0]
	var joinery := load(BASE+"joinery.gd") as GDScript
	if not joinery or not joinery.can_instantiate():
		quit(1)
		return
	if mode=="smoke":
		set_script(load("res://demo/room_smoke.gd"))
		return
	rooms = load(BASE+"module.tscn").instantiate()
	rooms.position = Vector3(17,-2,29)
	root.add_child(rooms)
	await physics_frame
	if rooms.room_nodes.size()!=20:
		quit(1)
		return
	rooms.set_physics_process(false)
	rooms.set_process(false)
	if mode=="probe":
		await probe()
	elif mode=="verify":
		await stairs()
		await doors()
		await corners()
		await lighting()
		await sight()
	elif mode in ["views","capture"]:
		await views(mode=="capture")
	else:
		failed+=1
	print("R5 ",mode," ", "PASS" if failed==0 else "FAIL"," failures=",failed)
	quit(0 if failed==0 else 1)

func probe() -> void:
	var key := "04_rooms/H01/door"
	var r: Dictionary = rooms._rooms[key]
	var existing := {}
	for item: Dictionary in rooms.anchors():
		if item.kind!="star_deck":
			existing[item.id]=[item.kind,item.interior_id,item.door_id,item.position.x,item.position.y,item.position.z]
	print("旧挂点=",existing.size()," SHA256=",JSON.stringify(existing,"",true,true).sha256_text())
	check(existing.size()==247,"旧挂点缺失")
	var leaf_meshes := {}
	for body: AnimatableBody3D in rooms.door_nodes.values():
		leaf_meshes[body.get_node("铜扣透花门").mesh]=true
	print("门叶网格资源数=",leaf_meshes.size())
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.74
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	rooms.set_focus(r.origin+Vector3.BACK*1.6)
	for q: Vector3 in [Vector3(0,0,0.34),Vector3(0.88,0,0.41),Vector3(-2.9,0,-3.38),Vector3(2.83,0,-4.0),Vector3(1.49,0,-5.08)]:
		query.transform = Transform3D(Basis.IDENTITY,rooms.to_global(r.origin+q)+Vector3.UP*0.87)
		var hit: bool = not rooms.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
		print("脚底 ",q," 实体=",hit," 查询=",rooms.blocked(r.origin+q))
	rooms.set_door_open(key,true,0.0)
	rooms.set_focus(r.origin+Vector3(0,0,-1.0))
	var result: bool = rooms.set_door_open(key,false,0.0)
	print("有人占据扫掠区时瞬关 接受=",result," 角度=",rooms.runtime_state[key].angle)
	print("侧墙后互动 ",rooms.nearest_door(r.origin+Vector3(1.59,0,0.55)))
	print("H06 踏步实体 ",rooms.room_nodes.H06.has_node("StarSteps")," 门内专属框深实体 ",r.node.has_node("InnerJamb"))
	print("灯影材料 ",r.node.find_children("*格影*","MeshInstance3D",true,false).size())
	await physics_frame

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		if failed<25:
			printerr("FAIL ",label)

func actor() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.74
	shape.radius = 0.32
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position.y = 0.87
	body.add_child(holder)
	root.add_child(body)
	return body

func stairs() -> void:
	var r: Dictionary = rooms._rooms["04_rooms/H06/door"]
	var body := actor()
	var base: Vector3 = rooms.to_global(r.origin)
	var start := failed
	await physics_frame
	var state := root.world_3d.direct_space_state
	for z in [-7.82,-8.64,-9.75]:
		var point := Vector3(0,0,z)
		var ray := PhysicsRayQueryParameters3D.create(base+point+Vector3.UP,base+point)
		var hit := state.intersect_ray(ray)
		var height: float = rooms.floor_height(r.origin+point)-r.origin.y
		check(not hit.is_empty() and absf(hit.position.y-base.y-height)<0.001,"踏面射线 "+str(z))
		check(not rooms.blocked(r.origin+point+Vector3.UP*height),"贴面自阻 "+str(z))
		print("H06 踏面 Z=",z," 查询=",height," 实体=",hit.get("position",base).y-base.y)
	check(rooms.walk_height(r.origin+Vector3(1.38,0,-9.8))==-INF,"高侧抄近路")
	var moves := 0
	for x in [-0.65,0.0,0.65]:
		body.position = base+Vector3(x,0.002,-7.0)
		await physics_frame
		for count: int in [23,-9,42,-56]:
			for i in absi(count):
				var q: Vector3 = rooms.to_local(body.position)
				var dz := -signi(count)*0.05
				var next := q+Vector3.BACK*dz
				var support: float = rooms.walk_height(next)
				check(is_finite(support),"落点 "+str(next))
				if not is_finite(support):
					break
				next.y = support+0.002
				check(not rooms.blocked(next),"踏步脚底 "+str(next))
				var rise := next.y-q.y
				var delta := Vector3.UP*rise
				if rise>0.0001:
					check(not body.move_and_collide(delta),"上抬")
				check(not body.move_and_collide(Vector3.BACK*dz),"水平行走")
				if rise< -0.0001:
					check(not body.move_and_collide(delta),"下降")
				moves+=1
			if count==42:
				check(absf(body.position.y-base.y-0.452)<0.001,"抵达观星台")
		check(body.position.distance_to(base+Vector3(x,0.002,-7.0))<0.001,"回到原点")
	body.free()
	print("H06 正反踏步与中途折返 moves=",moves," errors=",failed-start)

func advance(frames: int) -> void:
	for i in frames:
		rooms._physics_process(1.0/60)

func doors() -> void:
	var a := actor()
	var b := actor()
	var before := failed
	var original: Dictionary = rooms.serialize_state()
	var attempts := 0
	for row in rooms.interior_manifest():
		var key: String = row.door_id
		var base: Vector3 = rooms.to_global(row.threshold)
		var door: AnimatableBody3D = rooms.door_nodes[key]
		var outside: Vector3 = row.threshold+Vector3.BACK*1.6
		var inside: Vector3 = row.threshold+Vector3.FORWARD*2.85
		rooms.set_focus(outside)
		a.position = base+Vector3(0,0,1.6)
		b.position = base+Vector3(0,0,-3.1)
		await physics_frame
		check(rooms.nearest_door(row.threshold+Vector3(1.59,0,0.55)).is_empty(),key+" 隔墙")
		check(rooms.interact_nearest(outside),key+" 首次开门")
		check(not rooms.interact_nearest(outside),key+" 交互去重")
		advance(16)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(rooms.serialize_state()))
		var mid: float = saved[key].angle
		check(mid>0.1 and mid<1.4 and absf(door.rotation.y-mid)<0.0001,key+" 中间态")
		check(absf(rooms._rooms[key].rings.rotation.z)>0.002,key+" 门扣反馈")
		advance(30)
		rooms.restore_state(saved)
		check(absf(door.rotation.y-mid)<0.0001,key+" 存退重载")
		advance(45)
		await physics_frame
		check(is_equal_approx(door.rotation.y,PI/2),key+" 重入完成")
		for side in [-1,1]:
			a.position = base+Vector3(side*0.73,0,0.85)
			await physics_frame
			for z in [-1.09,0.59,-1.11,1.61]:
				check(not a.move_and_collide(Vector3.BACK*z),key+" 临界折返")
				check(not rooms.blocked(rooms.to_local(a.position)),key+" 折返查询")
				attempts+=1
		a.position = base+Vector3(0,0,1.6)
		b.position = base+Vector3(-0.1,0,-1.10)
		await physics_frame
		check(not rooms.interact_nearest(outside),key+" 同伴占位")
		check(not rooms.set_door_open(key,false,0),key+" 瞬关防夹")
		rooms.restore_state({key:original[key]})
		check(is_equal_approx(door.rotation.y,PI/2),key+" 防读档瞬夹")
		advance(85)
		check(is_equal_approx(door.rotation.y,PI/2),key+" 回开")
		b.position = base+Vector3(0,0,-3.1)
		await physics_frame
		check(not rooms.interact_nearest(row.threshold+Vector3(0,0,-1.1)),key+" 坐标调用者防夹")
		rooms.set_focus(inside)
		check(rooms.interact_nearest(inside),key+" 退出重试")
		advance(48)
		await physics_frame
		check(rooms.blocked(row.threshold) and a.test_move(a.transform,Vector3.FORWARD*2.0),key+" 重试闭门")
	a.free()
	b.free()
	print("20 户动态门、占位、快照、重试与门槛折返 moves=",attempts," errors=",failed-before)

func corners() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.74
	capsule.radius = 0.32
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	var world := root.world_3d.direct_space_state
	var before := failed
	var attempts := 0
	var contacts := 0
	await physics_frame
	for id in ["H01","H02"]:
		var r: Dictionary = rooms._rooms["04_rooms/"+id+"/door"]
		rooms.set_focus(r.origin+Vector3.BACK*1.6)
		for box: AABB in r.obstacles:
			for dx: int in [-1,1]:
				for dz: int in [-1,1]:
					var vertex := box.get_center()+box.size*Vector3(dx,0,dz)/2
					vertex.y = 0.0
					for angle in [0.07,0.41,PI/4,1.18,1.49]:
						for radius in [0.28,0.36]:
							var q: Vector3 = vertex+Vector3(dx*cos(angle),0,dz*sin(angle))*radius
							if absf(q.x)>r.half-0.34 or q.z< -r.depth+0.34:
								continue
							var p: Vector3 = r.origin+q
							query.transform = Transform3D(Basis.IDENTITY,rooms.to_global(p)+Vector3.UP*0.87)
							var hit := not world.intersect_shape(query,1).is_empty()
							check(hit==rooms.blocked(p),id+" 家具狭角 "+str(q))
							attempts+=1
							contacts+=int(hit)
		for angle in [0.0,0.26,0.52,PI/4,1.08,1.34,PI/2]:
			rooms.restore_state({r.key:{"open":true,"angle":angle}})
			await physics_frame
			var leaf: Node3D = rooms.door_nodes[r.key]
			for x in [0.57,1.13,1.72,2.08]:
				for z in [-0.51,-0.43,-0.37,0.37,0.43,0.51]:
					var q := Vector3(-1.2,0,0)+Vector3(x,0,z).rotated(Vector3.UP,angle)
					if absf(q.x)>0.85 and q.z> -0.67:
						continue
					var p: Vector3 = r.origin+q
					query.transform = Transform3D(Basis.IDENTITY,rooms.to_global(p)+Vector3.UP*0.87)
					var hit := not world.intersect_shape(query,1).is_empty()
					check(absf(leaf.rotation.y-angle)<0.0001 and hit==rooms.blocked(p),id+" 随动门 "+str(q))
					attempts+=1
					contacts+=int(hit)
		rooms.set_door_open(r.key,false,0)
	check(contacts>100 and attempts-contacts>100,"正反样本")
	print("家具狭角与七档门角胶囊 samples=",attempts," contacts=",contacts," errors=",failed-before)

func lighting() -> void:
	var before := failed
	for id in ["H01","H02"]:
		var r: Dictionary = rooms._rooms["04_rooms/"+id+"/door"]
		rooms.set_focus(r.origin+Vector3.FORWARD*3.0)
		rooms.set_low_detail(false)
		rooms.set_night(0.0)
		var day: float = r.glow.emission_energy_multiplier
		var paper: ShaderMaterial = r.glazing[0].light
		check(r.glazing.size()==5 and paper.get_shader_parameter("warmth_mix")==0.0,id+" 日间窗纸")
		rooms.set_night(1)
		check(day<r.glow.emission_energy_multiplier and paper.get_shader_parameter("warmth_mix")==1.0,id+" 入夜灯色")
		var keep: Dictionary = rooms.serialize_state()
		rooms.restore_state({r.key:{"lamp_state":"off","fire_state":"cold"}})
		check(not r.lamp.visible and r.glow.emission_energy_multiplier==0.0,id+" 灯灭")
		check(r.node.get_node("琥珀纸灯").is_visible_in_tree() and r.glazing[0].face.is_visible_in_tree(),id+" 灯骨与透纸")
		for src: Dictionary in r.lights:
			check(not src.light.is_visible_in_tree(),id+" 无漏光")
		if id=="H01":
			check(r.steam.size()==2 and not r.steam[0].visible and not r.steam[1].visible,"冷灶停汽")
		rooms.restore_state(keep)
		rooms.set_low_detail(true)
		check(not r.trim.visible and r.simple.visible and not r.glazing[-1].face.visible,id+" 低档遮影")
		for src: Dictionary in r.lights:
			check(not src.light.shadow_enabled,id+" 低档阴影")
		rooms.set_low_detail(false)
		check(r.trim.visible and not r.simple.visible and r.glazing[-1].face.visible,id+" 高档复位")
		rooms.set_focus(r.origin+Vector3.BACK*17)
		check(not r.trim.visible,id+" 远档")
		rooms.set_focus(r.origin+Vector3.BACK*15)
		check(not r.trim.visible,id+" 回滞")
		rooms.set_focus(r.origin+Vector3.BACK*13)
		check(r.trim.visible,id+" 回近")
		print(id," 灯罩昼/夜=",day,"/",r.glow.emission_energy_multiplier," 窗光=",r.glazing.size())
	await physics_frame
	print("灯火、窗纸、蒸汽、分档 errors=",failed-before)

func budget(node: Node3D) -> Dictionary:
	# 统计整间房可见层的基准网格，不把它当作裁剪和阴影后的 GPU 绘制次数。
	var triangles := 0
	var surfaces := 0
	var sources := {}
	for instance: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false):
		if not instance.is_visible_in_tree():
			continue
		var mesh: Mesh
		var count := 1
		if instance is MultiMeshInstance3D:
			mesh = instance.multimesh.mesh
			count = instance.multimesh.instance_count
		elif instance is MeshInstance3D:
			mesh = instance.mesh
		else:
			continue
		for index in mesh.get_surface_count():
			var mat := mesh.surface_get_material(index)
			check(mat!=null,"缺材质 "+str(instance.get_path()))
			if mat and not mat.resource_name.is_empty():
				sources[mat.resource_name] = true
		triangles += int(mesh.get_faces().size()/3)*count
		surfaces += mesh.get_surface_count()
	return {"triangles":triangles,"surfaces":surfaces,"sources":sources}

func views(capture: bool) -> void:
	if capture and DisplayServer.get_name()=="headless":
		check(false,"无图形设备，拒绝写占位截图")
		return
	var camera := Camera3D.new()
	camera.fov = 62
	camera.near = 0.055
	root.add_child(camera)
	camera.current = true
	var demo := load("res://demo/demo.gd") as GDScript
	check(demo.can_instantiate(),"演示脚本编译")
	var seen := {}
	for id in ["H01","H02"]:
		var r: Dictionary = rooms._rooms["04_rooms/"+id+"/door"]
		rooms.set_focus(r.origin+Vector3.BACK*1.6)
		rooms.set_door_open(r.key,true,0)
		var near_eye := Vector3(1.24,1.52,-4.32) if id=="H01" else Vector3(-1.14,1.59,-3.04)
		var near_target := Vector3(2.83,0.97,-5.65) if id=="H01" else Vector3(-3.37,1.0,-4.35)
		var shots := [
			[Vector3(0.29,1.86,4.86),Vector3(0,1.52,-0.2)],
			[Vector3(0.21,1.73,-1.3),Vector3(0,1.18,-5.7)],
			[near_eye,near_target]]
		for low in [false,true]:
			rooms.set_low_detail(low)
			for night in [0,1]:
				rooms.set_night(night)
				for index in shots.size():
					var shot: Array = shots[index]
					rooms.set_focus(r.origin+shot[0]-Vector3.UP*1.52)
					camera.position = rooms.to_global(r.origin+shot[0])
					var target: Vector3 = rooms.to_global(r.origin+shot[1])
					camera.look_at(target)
					await physics_frame
					check(not camera.is_position_behind(target),id+" 构图方向")
					var label := "%s_L%d_N%d_D%d"%[id,int(low),night,index]
					print(label," 眼位=",shot[0]," 目标=",shot[1]," FOV=",camera.fov)
					if capture:
						await RenderingServer.frame_post_draw
						var png := root.get_texture().get_image()
						check(not png.is_empty() and png.save_png(OS.get_cmdline_user_args()[1].path_join(label+".png"))==OK,label+" 真绘")
			var totals := budget(r.node)
			seen.merge(totals.sources)
			print(id," 低配=",low," 整户可见层三角面=",totals.triangles," 材质表面=",totals.surfaces)
	for file in DirAccess.get_files_at(BASE+"tableware"):
		if file.get_extension()=="glb":
			check(seen.has(file.get_basename()),"模型未在场景中找到 "+file)
	print("双户昼夜远中近×双档机位=24 实际真绘=",capture)

func sight() -> void:
	var tested := 0
	var before := failed
	for row in rooms.interior_manifest():
		var key: String = row.door_id
		var eye: Vector3 = row.threshold+Vector3(0.13,1.64,-0.82)
		var street := eye+Vector3.BACK*2.4
		rooms.set_focus(row.threshold+Vector3.BACK*1.6)
		rooms.set_door_open(key,false,0)
		check(rooms.camera_safe_position(eye,street).z<row.threshold.z-0.23,key+" 闭门挡镜")
		rooms.set_door_open(key,true,0)
		await physics_frame
		check(rooms.camera_safe_position(eye,street).is_equal_approx(street),key+" 越槛视野")
		for i in 24:
			var desired := eye+Vector3.BACK.rotated(Vector3.UP,TAU*i/24)*3.6
			var actual: Vector3 = rooms.camera_safe_position(eye,desired)
			var ray := PhysicsRayQueryParameters3D.create(rooms.to_global(eye),rooms.to_global(actual))
			check(root.world_3d.direct_space_state.intersect_ray(ray).is_empty(),key+" 转镜 "+str(i))
			tested+=1
		rooms.set_door_open(key,false,0)
	print("跨门镜头及门框转镜 samples=",tested," errors=",failed-before)
