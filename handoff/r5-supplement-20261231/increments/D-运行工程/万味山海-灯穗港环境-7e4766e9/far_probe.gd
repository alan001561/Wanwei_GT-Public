extends SceneTree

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
	var looks := ["harbor","dock","waterfront","night","low","rain","mooring","landing","night_port","headland","ridge","channel","channel_low","view"]
	if mode=="perf": looks=["harbor","dock","low","waterfront","channel"]
	if mode=="preview": looks=["harbor","dock","waterfront","headland","ridge"]
	if mode=="clay":
		looks=["harbor","dock","night"]
		var clay := StandardMaterial3D.new()
		clay.albedo_color=Color(.78,.77,.73,1.0)
		clay.roughness=1.
		# 仅替换港口路面、建筑、灯座等 03 实体材质，避开水面、反射代理和远景透明网格。
		var focus:Node3D=game.island.get_module_by_id("03")
		for m:MeshInstance3D in focus.find_children("*","MeshInstance3D",true,false):
			if m.mesh and m.mesh.get_surface_count()>0 and m.get_active_material(0)==focus.get("_finish"):
				m.material_override=clay
	if mode=="move": looks=["turn","glide"]
	for label in looks:
		place(label)
		var anchor: Transform3D = game.eye.global_transform
		var warmup:=48 if mode=="perf" else 12
		for _f in range(warmup): await RenderingServer.frame_post_draw
		var rec := {"view":label,"position":str(game.eye.global_position),"rotation":str(game.eye.rotation),
			"fov":game.eye.fov,"weather":game.weather,"weather_name":game.SKIES[game.weather],"low":game.low,
			"sun":str(game.get_node("Sun").global_basis.z),"resolution":str(root.get_texture().get_size()),
			"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
			"godot":Engine.get_version_info().string,"msaa":root.msaa_3d,"warmup":warmup,
			"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"triangles":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))}
		if mode=="perf":
			var sample := PackedFloat64Array()
			var last := Time.get_ticks_usec()
			for i in 240:
				await RenderingServer.frame_post_draw
				var finish := Time.get_ticks_usec()
				sample.append((finish-last)/1000.0)
				last=finish
			rec["frames"]=Array(sample)
			sample.sort()
			rec["median_ms"]=(sample[119]+sample[120])*.5
			rec["p95_ms"]=sample[227]
			rec["p99_ms"]=sample[237]
			print("VISUAL ",label," p50=",rec.median_ms," p95=",sample[227]," p99=",sample[237])
		elif mode=="move":
			var seen := []
			for i in 60:
				var alpha:=float(i)/59.
				if label=="turn": game._place(Vector3(-91.0,1.25,64.0),game.WALK,lerpf(1.49,2.55,alpha),-.18)
				else: game._place(Vector3(lerpf(-86.,-94.,alpha),1.25,64.),game.WALK,1.49,-.24)
				game._update_camera(1)
				await RenderingServer.frame_post_draw
				if i in [0,15,30,45,59]:
					var name:=str(label,"_",i)
					if not capture(name): quit(3);return
					seen.append({"name":name,"position":str(game.eye.global_position),"rotation":str(game.eye.rotation)})
			rec["motion"]=seen
		elif not capture(label):
			quit(3)
			return
		if mode!="move" and not anchor.is_equal_approx(game.eye.global_transform):
			print("VISUAL FAIL moved camera ",label)
			quit(4)
			return
		records.append(rec)
		var file:=FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
		if file==null: quit(3);return
		file.store_string(JSON.stringify(records,"\t"))
		file.close()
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
	game.low=label.begins_with("low") or label.ends_with("_low")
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
		"view":
			game.view(0)
		"headland":
			game._place(Vector3(-112.0,4.0,64.0),game.VIEW,1.145,-.055)
		"ridge":
			game._place(Vector3(-170.0,14.5,67.0),game.VIEW,-.805,-.010)
		"channel","channel_low":
			game._place(Vector3(-234.,5.5,53.5),game.VIEW,1.318,-.062)
		"landing":
			game._place(Vector3(-69.8,2.4,62.2),game.WALK,1.86,-.40)
	game._apply_sky(light)
	game._update_camera(1)