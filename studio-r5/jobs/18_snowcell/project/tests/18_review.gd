extends SceneTree
## 同一送乳场景的结构检查及总控复拍入口。无窗口检查不会抓屏或启动 GPU 测试。

const Visit = preload("res://demo/18_visit.gd")
const SHOTS := [
	["01_暖房出门",Vector3(0,-225.75,-4091.8),Vector3(.4,-226.44,-4106)],
	["02_握杆近景",Vector3(2.93,-226.45,-4102.5),Vector3(1.05,-227.38,-4104.65)],
	["03_冰窗远景",Vector3(-1.7,-224.4,-4131),Vector3(0,-207,-4187)],
	["04_梁下转角",Vector3(-8,-235.35,-4187),Vector3(0,-227.1,-4188)],
	["05_冷窖接乳",Vector3(11.3,-224.26,-4332.6),Vector3(13.35,-224.89,-4336)],
	["06_制酪桌面",Vector3(-2.53,-226.13,-4095.84),Vector3(-5.13,-227.0,-4097.2)],
]
var scene: Visit

func _initialize() -> void:
	call_deferred("_review")

func _review() -> void:
	var args := OS.get_cmdline_user_args()
	var interactive := args.has("--long")
	var capturing := args.has("--proof")
	if (interactive or capturing) and DisplayServer.get_name()=="headless":
		print("无窗口模式不能用于真绘与帧时间复测。")
		quit(2)
		return
	var main: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	scene = main.instantiate() as Visit
	# 复拍和人工长测各使用新隔离档，均不读取既有访客档。
	scene.test_slot = "check_"+str(int(Time.get_unix_time_from_system()*1000000.0))
	root.add_child(scene)
	await physics_frame
	await physics_frame
	if not scene.ready_ok:
		quit(1)
		return
	if args.has("--actor-check"):
		var present := is_instance_valid(scene.spectator)
		print("演示层发现已装入的外部骨骼。" if present else "未提供已获批准的本组人体，人物接触待验。")
		quit(0 if present else 2)
		return
	if args.has("--inspect"):
		var count := 0
		var tris := 0
		for key in scene.place.art.active:
			var mesh: ArrayMesh = scene.place.art.active[key]
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as ShaderMaterial
				var arrays := mesh.surface_get_arrays(i)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				if not mat or not mat.shader or not mat.shader.code.contains("shader_type spatial") or verts.is_empty() or verts.size()!=arrays[Mesh.ARRAY_NORMAL].size() or verts.size()!=arrays[Mesh.ARRAY_TEX_UV].size() or verts.size()!=arrays[Mesh.ARRAY_COLOR].size():
					print("材质或顶点属性缺失 ",key," ",i)
					quit(1)
					return
				tris += arrays[Mesh.ARRAY_INDEX].size()/3
				count += 1
		print("无窗口核图 | 可见源网格 ",scene.place.art.active.size()," | 表面 ",count," | 三角形 ",tris," | 顶点、法线、UV、颜色与着色器引用齐备")
		print("仅检查结构。未在图形驱动上编译或渲染。")
		quit(0)
		return
	if interactive:
		# 主控按键实走时的帧时间，包含场景模拟和绘制。无自动移动或跨区行为。
		scene.test_slot = ""
		var frames := PackedFloat32Array()
		var start := Time.get_ticks_usec()
		var previous := start
		while Time.get_ticks_usec()-start<180000000 and not scene.place.ended:
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append((now-previous)/1000.)
			previous = now
		frames.sort()
		if frames.size()>1:
			print("人工实走 | 帧数 ",frames.size()," | p50 / p95 / p99 毫秒 ",frames[frames.size()/2]," / ",frames[floori(frames.size()*.95)]," / ",frames[floori(frames.size()*.99)]," | 移动米数 ",scene.walking," | 静态内存峰值 ",OS.get_static_memory_peak_usage())
		quit(0 if frames.size()>1 else 1)
		return
	if not capturing:
		quit(2)
		return
	var path := "res://.18_review/"+str(int(Time.get_unix_time_from_system()*1000.))+"/"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))!=OK:
		quit(1)
		return
	var camera := Camera3D.new()
	camera.fov = 61.
	camera.near = .05
	camera.far = 820.
	root.add_child(camera)
	camera.current = true
	scene.overlay.visible = false
	for shot in SHOTS:
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		scene.place.set_focus(shot[1])
		for night in [0.,1.]:
			for low in [false,true]:
				scene.light(night)
				scene.place.set_low_detail(low)
				scene.key_light.shadow_enabled = not low
				for i in 4:
					await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				var dest := path+String(shot[0])+("_夜" if night>0. else "_昼")+("_低.png" if low else "_高.png")
				if not image or image.is_empty() or image.save_png(dest)!=OK:
					quit(1)
					return
				print("实拍 ",dest)
	quit(0)
