extends SceneTree

const MODULE_SCENE := preload("res://districts/glass_tide/modules/04_rooms/module.tscn")

var errors := 0

func _init() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		printerr("FAIL ",message)

func actor() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.74
	shape.radius = 0.32
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3.UP*0.87
	body.add_child(col)
	root.add_child(body)
	return body

func inspect_meshes(module: Node3D, node: Node3D, window: Vector3) -> void:
	var ray := Vector3.RIGHT*signf(window.x-node.position.x)
	var start := window-ray*1.6
	var end := window+ray*0.25
	var faces := 0
	for model: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		var mesh := model.mesh
		check(mesh is ArrayMesh or mesh is QuadMesh or mesh is BoxMesh,node.name+" editable mesh")
		for idx in mesh.get_surface_count():
			var mat := model.get_active_material(idx)
			check(mat!=null and (not mat.resource_name.is_empty() or (mat is ShaderMaterial and mat.shader!=null) or (mat is BaseMaterial3D and mat.albedo_texture!=null)),node.name+" material "+model.name)
		var local := module.global_transform.affine_inverse()*model.global_transform
		var inv := local.affine_inverse()
		if not model.get_aabb().intersects_segment(inv*start,inv*end):
			continue
		var tris := mesh.get_faces()
		for i in range(0,tris.size(),3):
			var hit = Geometry3D.segment_intersects_triangle(inv*start,inv*end,tris[i],tris[i+1],tris[i+2])
			check(hit==null,node.name+" window blocked by "+model.name)
		faces += tris.size()
	check(faces>0,node.name+" window geometry missing")

func _run() -> void:
	var module = MODULE_SCENE.instantiate()
	module.position = Vector3(17,-2,29)
	root.add_child(module)
	await physics_frame
	module.set_physics_process(false)
	var manifest: Array = module.interior_manifest()
	check(manifest.size()==20,"count")
	var index := {}
	for a in module.anchors():
		check(not index.has(a.id) and a.id.begins_with("04_rooms/"),a.id)
		index[a.id] = a.position
	check(not module.interact_nearest(Vector3.ZERO),"far interaction")
	check(not module.blocked(Vector3.ZERO) and module.floor_height(Vector3.ZERO)==-INF,"ocean")
	var one := actor()
	var two := actor()
	var camera := Camera3D.new()
	root.add_child(camera)
	var snapshot: Dictionary = module.serialize_state()
	for row in manifest:
		var start := errors
		var key: String = row.door_id
		var origin: Vector3 = row.threshold
		var inside: Vector3 = index[row.safe_enter]
		var outside: Vector3 = index[row.safe_exit]
		var base: Vector3 = module.to_global(origin)
		var hinge: AnimatableBody3D = module.door_nodes[key]
		var shape: CollisionShape3D = hinge.get_child(0)
		var node: Node3D = hinge.get_parent()
		inspect_meshes(module,node,index[row.interior_id+"/window"])
		one.position = base+Vector3(-0.46,0,1.56)
		two.position = base+Vector3(0.46,0,-3.1)
		await physics_frame
		check(hinge.position.is_equal_approx(Vector3(-1.2,0,0)),key+" hinge")
		check(index[key]==origin and module.blocked(origin),key+" closed")
		check(one.test_move(one.transform,Vector3.FORWARD*3.9),key+" physical closed")
		check(not module.interact_nearest(origin+Vector3.UP*3.6),key+" upper")
		check(not module.interact_nearest(origin+Vector3.RIGHT*2.7),key+" wall")
		module.set_focus(outside)
		check(module.interact_nearest(outside),key+" outside")
		check(module.blocked(origin),key+" early clearance")
		for step in 14:
			module._physics_process(0.05)
			var sample: Vector3 = module.to_local(shape.global_position)
			check(module.blocked(sample),key+" moving collision")
		await physics_frame
		check(is_equal_approx(hinge.rotation.y,PI/2) and not module.blocked(origin),key+" open")
		check(module.blocked(origin+Vector3(-1.2,0,-1.7)),key+" door back")
		check(not module.blocked(inside) and not module.blocked(outside),key+" safe")
		for kind in row.facilities:
			var id: String = row.interior_id+"/"+kind
			check(index.has(id),id)
			if index.has(id) and kind!="seat":
				check(not module.blocked(index[id]) and is_finite(module.floor_height(index[id])),id+" approach")
		for step in 32:
			var motion := Vector3.FORWARD*0.145
			var hit_a := one.move_and_collide(motion)
			var hit_b := two.move_and_collide(-motion)
			check(hit_a==null and hit_b==null,key+" two-way")
			for body in [one,two]:
				var p: Vector3 = module.to_local(body.position)
				check(not module.blocked(p),key+" track")
				if p.z < origin.z:
					check(is_equal_approx(module.floor_height(p),origin.y),key+" floor")
		camera.position = one.position+Vector3.UP*1.55
		for i in 8:
			camera.rotation.y = TAU*i/8
			check(row.camera_bounds.has_point(module.to_local(camera.position+camera.basis.z*0.21)),key+" camera")
		module.set_focus(inside)
		check(module.interact_nearest(inside),key+" inside")
		for i in 15:
			module._physics_process(0.05)
		await physics_frame
		check(module.blocked(origin) and one.test_move(one.transform,Vector3.BACK*3.9),key+" close")
		check(module.interact_nearest(inside),key+" reopen")
		for i in 15:
			module._physics_process(0.05)
		two.position = base+Vector3(0.46,0,3)
		await physics_frame
		check(one.move_and_collide(Vector3.BACK*4.64)==null,key+" reverse")
		check(one.move_and_collide(Vector3.FORWARD*4.64)==null,key+" re-entry")
		two.position = base+Vector3(-0.12,0,-1.25)
		await physics_frame
		module.interact_nearest(inside)
		for i in 32:
			module._physics_process(0.05)
		check(is_equal_approx(hinge.rotation.y,PI/2),key+" anti-pinch")
		check(not module.set_door_open(key,false,0.0),key+" instant anti-pinch")
		two.position = base+Vector3(0.46,0,3)
		await physics_frame
		check(module.set_door_open(key,false,0.0),key+" clear retry")
		print(key," ",origin," ", "PASS" if errors==start else "FAIL")
	one.free()
	two.free()
	check(module.blocked(Vector3(-19.44,2.8,33.58)),"H01 stove")
	check(module.blocked(Vector3(40.63,4.6,21.65)),"H02 counter")
	module.set_night(1.0)
	module.set_low_detail(true)
	module.set_focus(manifest[0].threshold)
	check(module.room_nodes.H01.visible and not module.room_nodes.H02.visible,"visibility")
	check(module.blocked(Vector3(-19.44,2.8,33.58)),"low detail stove")
	check(module.ambience_at(manifest[1].threshold+Vector3.FORWARD*2).step=="stone","market surface")
	check(module.ambience_at(manifest[0].threshold+Vector3.FORWARD*2).step=="wood","ambience")
	snapshot[manifest[0].door_id].fire_state = "cold"
	snapshot[manifest[0].door_id].lamp_state = "off"
	module.restore_state(snapshot)
	check(not module._rooms[manifest[0].door_id].fire.visible and not module._rooms[manifest[0].door_id].lamp.visible,"lights")
	print("ROOM_SMOKE %s | rooms=%d anchors=%d errors=%d" % ["PASS" if errors==0 else "FAIL",manifest.size(),index.size(),errors])
	quit(0 if errors==0 else 1)
