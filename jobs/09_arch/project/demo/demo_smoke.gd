extends SceneTree

const DEMO_SCENE := preload("res://demo/demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var demo := DEMO_SCENE.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	for i in 4:
		var key := InputEventKey.new()
		key.keycode = KEY_F1 + i
		key.pressed = true
		demo._unhandled_key_input(key)
		if demo.camera_mode != i:
			quit(2)
			return
		if i == 1:
			var target: Vector3 = demo.module.ARCH_CENTER + demo.module.TARGET
			var view: Vector3 = demo.module.ARCH_CENTER + demo.module.VIEW
			if not demo.camera.global_position.is_equal_approx(view) or \
					(-demo.camera.global_basis.z).dot(view.direction_to(target)) < 0.999:
				quit(3)
				return
			for key_point in [Vector3(-59, 2, -82), Vector3(-27, 1.5, -82), Vector3(0, 0, 0),
					Vector3(35, 0, -33), Vector3(35, 43.24, -22), Vector3(50, 64.5, 0)]:
				if not demo.camera.is_position_in_frustum(demo.module.ARCH_CENTER + key_point):
					printerr("主机位越界 ", key_point)
					quit(5)
					return
	for enabled in [true, false]:
		for code in [KEY_N, KEY_D]:
			var key := InputEventKey.new()
			key.keycode = code
			key.pressed = true
			demo._unhandled_key_input(key)
		if demo.module.night_amount != float(enabled) or demo.module.low_detail != enabled:
			quit(4)
			return
	print("09_arch demo scene: PASS")
	quit()
