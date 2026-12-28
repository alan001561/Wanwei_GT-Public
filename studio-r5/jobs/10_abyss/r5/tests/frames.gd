extends SceneTree

## 无窗口只登记机位和检查视线；总控的独占渲染时段才取帧。
const L := preload("../districts/glass_tide/modules/10_abyss/reef_layout.gd")
const Demo := preload("res://demo/view.tscn")
const O := Vector3(9482,0,10182)
const UP := Vector3.UP
var views := []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var draw := DisplayServer.get_name() != "headless"
	var stage := Demo.instantiate()
	root.add_child(stage)
	await physics_frame
	await physics_frame
	var eye := stage.get_node("Camera") as Camera3D
	var scene := stage.get_node("Abyss")
	for i in L.VIEWS.size():
		views.append([["far","mouth","salt"][i],L.VIEWS[i][0],L.VIEWS[i][1],[51.0,56.0,63.0][i]])
	for side in [-1,1]:
		var axis: Vector3 = L.F*side
		var shore: Vector3 = O+axis*21.5-L.R*4.7
		var name_tag := "port" if side < 0 else "court"
		views.append([name_tag+"_water",O+axis*6.4-L.R*6.6+UP*1.44,shore+UP*2.26,60.0])
		views.append([name_tag+"_return",O+axis*21.5-L.R*0.76+UP*3.88,
			O+axis*14.5-L.R*4.7+UP*0.73,62.0])
		views.append([name_tag+"_bowl",O+axis*19.35-L.R*3.63+UP*3.34,
			O+axis*22.44-L.R*5.69+UP*(3.07 if side < 0 else 3.46),53.0])
	var count := 0
	var occluded := []
	var failed := []
	var trace := []
	for view in views:
		var ray := PhysicsRayQueryParameters3D.create(view[1],view[2])
		var hit := eye.get_world_3d().direct_space_state.intersect_ray(ray)
		var aim_at_lamp: bool = args[0] == "after" and view[0].ends_with("_bowl")
		if not hit.is_empty():
			var gap: float = hit.position.distance_to(view[2])
			occluded.append([view[0],str(hit.collider.name),str(hit.position),gap])
			if not aim_at_lamp or hit.collider.name != "SaltLandingsBody" or gap > 0.5:
				failed.append(view[0])
		elif aim_at_lamp:
			failed.append(view[0])
		for state in [["day_low",false,false,0],["night_high",true,false,96],["cheap_mid",true,true,64]]:
			var tag: String = view[0]+"_"+state[0]
			eye.position = view[1]
			eye.look_at(view[2])
			eye.fov = view[3]
			stage.night = state[1]
			stage._light()
			stage.get_node("Sun").shadow_enabled = not state[2]
			scene.set_focus(eye.position)
			scene.set_low_detail(state[2])
			scene.set_tide_minute(state[3])
			trace.append([tag,str(view[1]),str(view[2]),view[3],state[3]])
			if draw:
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var frame := root.get_texture().get_image()
				if not frame or frame.is_empty() or frame.save_png(args[1].path_join(args[0]+"_"+tag+".png")) != OK:
					quit(1)
					return
				count += 1
	if not draw:
		if args[0] == "after":
			var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1].path_join("before_views.json")))
			# JSON 读回整数会变成浮点数；将两边均按 JSON 数字比较。
			if previous["机位"] != JSON.parse_string(JSON.stringify(trace)):
				failed.append("改前改后机位参数不一致")
		var manifest := FileAccess.open(args[1].path_join(args[0]+"_views.json"),FileAccess.WRITE)
		manifest.store_string(JSON.stringify({"机位":trace,"中心射线命中_末列距目标米":occluded,"异常":failed,"真实截图":0},"\t"))
		manifest.close()
	print("机位检查完成 ",trace.size()," 实拍 ",count," 中心射线命中 ",occluded," 异常 ",failed)
	quit(0 if failed.is_empty() and trace.size() == 27 and (not draw or count == trace.size()) else 1)
