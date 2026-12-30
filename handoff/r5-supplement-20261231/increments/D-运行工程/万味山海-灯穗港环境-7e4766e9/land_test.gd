extends SceneTree

const PROFILE:=preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")
const CORRIDOR:=[Vector2(-940,-251),Vector2(-832,-224),Vector2(-512,-96),Vector2(-320,32),Vector2(-192,64),Vector2(-128,64),Vector2(-96,64)]
var out:={}
var errors:=PackedStringArray()
func _initialize() -> void:
	run.call_deferred()
func expect(ok:bool,description:String) -> void:
	if not ok and errors.size()<30: errors.append(description)
func run() -> void:
	var private_dir:=OS.get_environment("VISUAL_PRIVATE").replace("\\","/")
	if not OS.get_user_data_dir().replace("\\","/").begins_with(private_dir+"/"):
		quit(2)
		return
	seed(91837)
	set_meta("voyage_test_save","user://journey_test_shelf.cfg")
	var legacy:=GDScript.new()
	legacy.source_code=FileAccess.get_file_as_string(private_dir.get_base_dir().path_join("farsource/districts/glass_tide/modules/02_harbor/terrain_profile.gd")).replace("class_name HarborTerrainProfile","")
	if legacy.reload()!=OK: quit(4);return
	var game=preload("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	await physics_frame
	var district=game.island.get_module_by_id("02")
	var cap=district._headland
	var raised:=0
	var wet:=0
	var points:=0
	var peak:=0.
	var nearest:=INF
	var error:=0.
	var channel:=0
	for x in range(-690,-136,4):
		for z in range(-540,341,4):
			var q:=Vector2(x,z)
			var old:Vector4=legacy.call("surface",q)
			var new:Vector4=PROFILE.surface(q)
			points+=1
			if old.x<=maxf(.86,old.y+.65):
				wet+=1
				expect(old==new,"wet "+str(q))
			if old.x!=new.x:
				raised+=1
				peak=maxf(peak,new.x)
				var dist:=PROFILE._section(q,PROFILE.HARBOR_CHANNEL,[],2048.).x
				nearest=minf(nearest,dist)
				expect(new.x>old.x and old.x>.86 and new.y==old.y and new.z==old.z and new.w==old.w and dist>49.,"land "+str(q))
	for i in range(1,CORRIDOR.size()):
		var a:Vector2=CORRIDOR[i-1]
		var b:Vector2=CORRIDOR[i]
		var norm:=(b-a).normalized().orthogonal()
		var steps:=ceili(a.distance_to(b))
		for j in steps:
			var eye:=a.lerp(b,float(j)/steps)
			for offset in [-24.,-16.,-8.,0.,8.,16.,24.]:
				var q:Vector2=eye+norm*offset
				var old:Vector4=legacy.call("surface",q)
				var new:Vector4=PROFILE.surface(q)
				channel+=1
				expect(old==new,"soundings "+str(q))
				if offset==0.:
					var water:float=district.floor_height(Vector3(q.x,0.,q.y))
					expect(water< -1.25,"clearance "+str(q,water))
	var nearest_tree:=INF
	for p:Vector3 in cap.sample_positions:
		var h:float=district.floor_height(p)
		error=maxf(error,absf(h-p.y))
		var d:=PROFILE._section(Vector2(p.x,p.z),PROFILE.HARBOR_CHANNEL,[],2048.).x
		nearest_tree=minf(nearest_tree,d)
		expect(p.y>.2 and d>34.,"placement "+str(p))
	var contacts:=0
	for item:Vector4 in cap.trees.values():
		if cap.trunk_at(Vector3(item.x,item.y,item.z)): contacts+=1
	expect(contacts==cap.trees.size(),"tree contact")
	expect(error<.001 and raised>1000 and nearest>49. and wet>1000 and peak>40.,"coverage")
	var visible:=0
	var full:=0
	var light:=0
	for m:MultiMeshInstance3D in cap.get_children():
		var tri:int=m.multimesh.instance_count*m.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
		full+=tri
		
		if m.visible:visible+=1
	game.island.set_low_detail(true)
	for m:Node3D in cap.light_batches:expect(not m.visible,"low LOD")
	for m:MultiMeshInstance3D in cap.get_children():
		if m.visible:light+=m.multimesh.instance_count*m.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	expect(light>0 and light<full*.62,"coarse mesh budget")
	game.island.set_low_detail(false)
	for m:Node3D in cap.light_batches:expect(m.visible,"normal LOD")
	var ray_count:=0
	var ray_error:=0.
	# 让受检区域完整落入原 Streamer 的 3×3 可碰撞分块。
	game._place(Vector3(-350,8,-96),game.VIEW,1.,-.03)
	game.island.set_focus(Vector3(-350,8,-96))
	for step in 8:await physics_frame
	var ws=game.get_world_3d().direct_space_state
	var eligible:=0
	print("FRAME ",district.global_transform)
	for x in range(-627,-178,14):
		for z in range(-320,226,15):
			var p:=Vector3(x+.4,0,z+.5)
			var where:float=district.floor_height(p)
			if where<6.:continue
			eligible+=1
			var query:=PhysicsRayQueryParameters3D.create(district.to_global(p+Vector3.UP*(where+1.)),district.to_global(p+Vector3.UP*(where-1.)))
			var result:Dictionary=ws.intersect_ray(query)
			if result.is_empty():continue
			ray_count+=1
			ray_error=maxf(ray_error,absf(district.to_local(result.position).y-where))
	expect(ray_count>30 and ray_count==eligible and ray_error<.002,"ray contact "+str(ray_count,"/",eligible," ",ray_error))
	out={"terrain_samples":points,"raised":raised,"max_sampled_height":peak,"unchanged_wet_or_low":wet,"nearest_raised_to_channel":nearest,"corridor_unchanged":channel,"trees":contacts,"total_instances":cap.sample_positions.size(),"instances_min_distance":nearest_tree,"max_root_error":error,"mesh_batches":visible,"forest_triangles_full":full,"forest_triangles_low":light,"attempted":eligible,"rays":ray_count,"ray_error":ray_error,"errors":Array(errors)}
	var f:=FileAccess.open(OS.get_environment("VISUAL_OUTPUT").path_join("ground.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(out,"\t"));f.close()
	print("GROUND ","PASS" if errors.is_empty() else "FAIL"," ",out)
	game.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)