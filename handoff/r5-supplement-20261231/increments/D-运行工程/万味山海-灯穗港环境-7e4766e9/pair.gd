extends SceneTree

class Host extends Node3D:
	var fixed := []
	var lamps := []
	var material: ShaderMaterial
	var geometry: MeshInstance3D
	func solid(_network:Node3D, label:String,t:Transform3D,dim:Vector3,deck:=false) -> void:
		fixed.append([label,str(t),str(dim),deck])
	func wall(_network:Node3D, label:String,p:Vector3,dim:Vector3) -> void:
		fixed.append([label,str(p),str(dim)])
	func add_lantern_light(p:Vector3) -> void:
		lamps.append(str(p))
	func batch(kit,parent:Node3D,label:String) -> void:
		geometry=kit.bake(parent,label,material)


var game
var folder := OS.get_environment("VISUAL_OUTPUT").replace("\\","/")
var mode := OS.get_environment("VISUAL_CASE")
var records := []

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,true)
	root.set_disable_input(true)
	run.call_deferred()

func run() -> void:
	var private_dir := OS.get_environment("VISUAL_PRIVATE").replace("\\","/")+"/"
	if not OS.get_user_data_dir().replace("\\","/").begins_with(private_dir) or not folder.is_absolute_path():
		print("VISUAL FAIL unrecognized user directory ",OS.get_user_data_dir())
		quit(2)
		return
	seed(91837)
	set_meta("voyage_test_save","user://journey_test_dengsui.cfg")
	game=preload("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.get_node("Overlay/Chart").hide()
	await process_frame
	await process_frame
	if not game.automated or not game.soundings.active or game.save_path!="user://journey_test_dengsui.cfg":
		print("VISUAL FAIL chart or save slot")
		quit(2)
		return
	var streets:=game.island.get_module_by_id("03") as Node3D
	var current:=streets.find_child("MooringTimbersAndStone",true,false) as MeshInstance3D
	var mat:=current.mesh.surface_get_material(0) as ShaderMaterial
	var candidate_shader:=mat.shader
	var candidate_mesh:=current.mesh
	var source:=OS.get_environment("VISUAL_PRIVATE").replace("\\","/").get_base_dir().path_join("source/districts/glass_tide/modules/03_streets")
	var raw:=FileAccess.get_file_as_string(source.path_join("joinery.gd"))
	var baseline_shader:=Shader.new()
	baseline_shader.code=raw.split('"""')[1]
	var builder:=GDScript.new()
	builder.source_code=FileAccess.get_file_as_string(source.path_join("dockyard.gd")).replace('extends "joinery.gd"','extends "res://districts/glass_tide/modules/03_streets/joinery.gd"')
	if builder.reload()!=OK or baseline_shader.code.length()<3000 or mat!=streets.get("_finish"):
		print("PAIR FAIL setup")
		quit(10)
		return
	var dummy:=Host.new()
	dummy.material=mat
	var original=builder.new()
	original.build(dummy,dummy)
	var baseline_mesh:=dummy.geometry.mesh
	if original.indices.size()!=32512*3 or candidate_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()!=34012*3:
		print("PAIR FAIL geometry")
		quit(11)
		return
	dummy.free()
	var params:={}
	for key in ["timber_d","timber_n","timber_r","slate_d","slate_n","slate_r","quay_d","quay_n","quay_r","stall_lamps","night","rain"]:
		params[key]=mat.get_shader_parameter(key)
	var looks:=["harbor","dock","low"]
	for label in looks:
		place(label)
		var anchor: Transform3D = game.eye.global_transform
		for step in 4:
			var old:=step==0 or step==3
			mat.shader=baseline_shader if old else candidate_shader
			current.mesh=baseline_mesh if old else candidate_mesh
			for key in params:
				if params[key]!=null: mat.set_shader_parameter(key,params[key])
			var warmup:=48
			for _f in range(warmup): await RenderingServer.frame_post_draw
			var rec:={"view":label,"step":step,"variant":"before" if old else "after","position":str(game.eye.global_position),"rotation":str(game.eye.rotation),
				"fov":game.eye.fov,"weather":game.weather,"weather_name":game.SKIES[game.weather],"low":game.low,
				"sun":str(game.get_node("Sun").global_basis.z),"resolution":str(root.get_texture().get_size()),
				"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
				"godot":Engine.get_version_info().string,"msaa":root.msaa_3d,"warmup":warmup,
				"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				"triangles":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"start_usec":Time.get_ticks_usec()}
			var sample:=PackedFloat64Array()
			var last:=Time.get_ticks_usec()
			for i in 240:
				await RenderingServer.frame_post_draw
				var finish:=Time.get_ticks_usec()
				sample.append((finish-last)/1000.0)
				last=finish
			rec["frames"]=Array(sample)
			sample.sort()
			rec["median_ms"]=(sample[119]+sample[120])*.5
			rec["p95_ms"]=sample[227]
			rec["p99_ms"]=sample[237]
			print("PAIR ",label," ",step," ",rec.variant," draws=",rec.draws," tris=",rec.triangles," p50=",rec.median_ms," p95=",rec.p95_ms)
			if not anchor.is_equal_approx(game.eye.global_transform):
				print("PAIR FAIL camera")
				quit(4)
				return
			records.append(rec)
		var file:=FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
		if file==null: quit(3);return
		file.store_string(JSON.stringify(records,"\t"))
		file.close()
	mat.shader=candidate_shader
	current.mesh=candidate_mesh
	game.queue_free()
	await process_frame
	await process_frame
	print("VISUAL PASS ",mode," views=",records.size())
	quit(0)

func capture(label:String) -> bool:
	var im:=root.get_texture().get_image()
	var target:=Vector2i(800,450) if mode=="preview" else Vector2i(1280,720)
	if im.get_size()!=target or im.save_png(folder.path_join(label+".png"))!=OK:
		print("VISUAL FAIL capture ",im.get_size())
		return false
	return true

func place(label: String) -> void:
	game.site=0
	game.phase=0
	var light:=0
	game.low=label.begins_with("low")
	game.island.set_low_detail(game.low)
	game.neighbors.refresh()
	match label:
		"harbor","low","rain","night_port":
			game.home()
			light=4 if label=="rain" else 2 if label=="night_port" else 0
		"dock","turn","glide":
			game._place(Vector3(-91.0,1.25,64.0),game.WALK,1.49,-.18)
		"waterfront":
			game._place(Vector3(-114.0,2.7,76.0),game.VIEW,-.94,-.11)
		"night":
			game.phase=1
			game._place(Vector3(-21.9,2.8,46.6),game.WALK,.17,-.12)
			light=2
		"mooring":
			game._place(Vector3(-92.4,1.25,65.2),game.WALK,2.48,-.32)
		"landing":
			game._place(Vector3(-69.8,2.4,62.2),game.WALK,1.86,-.40)
	game._apply_sky(light)
	game._update_camera(1)