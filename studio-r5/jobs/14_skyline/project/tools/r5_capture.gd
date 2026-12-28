extends SceneTree

## 默认仅排演机位。只有总控真绘时显式传入许可开关才允许读取像素。
const Demo := preload("res://demo/demo.tscn")
const Skyline := preload("res://districts/glass_tide/modules/14_skyline/module.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var capture := OS.get_cmdline_user_args().has("controller-render")
	var job := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var folder := job.path_join("build/r5/frames/%d" % Time.get_ticks_usec())
	if capture:
		if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(job.path_join("R5_START.md")) \
				or job.get_file() != "14_skyline" or DirAccess.dir_exists_absolute(folder):
			push_error("真绘须在本组独立副本及总控的真实图形环境进行")
			quit(1)
			return
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			quit(1)
			return
	var frames := 0
	var plan: Array = []
	for station in 5:
		var pose := Transform3D.IDENTITY
		for low in [false, true]:
			# 每一档从同一初始空气状态起步，避免上轮阵雨的水膜混入晴天对照。
			var host := Demo.instantiate()
			root.add_child(host)
			host.set_process(false)
			host.get_node("HUD").visible = false
			var sky: Skyline = host.get_node("SkylineModule")
			sky.set_process(false)
			var camera: Camera3D = host.get_node("Camera")
			host.set("_focus_index", station)
			host.call("_update_camera")
			sky.set_focus(camera.position - Vector3.UP*1.65)
			if not low:
				pose = camera.transform
			sky.set_low_detail(low)
			for preset in Skyline.PRESET_ORDER:
				sky.set_preset(preset)
				var label := "%02d_%s_%s" % [station, preset, "low" if low else "normal"]
				if pose != camera.transform or not pose.is_finite():
					quit(1)
					return
				var entry := {"key": label, "pose": str(pose), "fov": camera.fov, "clip": camera.far,
					"axis": str(sky.lighting_sample(camera.position).direction_to_light)}
				if capture:
					for warmup in 3:
						await RenderingServer.frame_post_draw
					var image := root.get_texture().get_image()
					if image == null or image.is_empty() or image.save_png(folder.path_join(label + ".png")) != OK:
						quit(1)
						return
					entry["draw_calls"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					frames += 1
				plan.append(entry)
				print("R5_VIEW ", JSON.stringify(entry))
			host.free()
	if capture:
		var index := FileAccess.open(folder.path_join("frames.json"), FileAccess.WRITE)
		if not index:
			quit(1)
			return
		index.store_string(JSON.stringify(plan, "\t"))
		index.close()
	print("R5_VIEWS count=%d captured=%d" % [plan.size(), frames])
	quit(0 if plan.size() == 50 else 1)
