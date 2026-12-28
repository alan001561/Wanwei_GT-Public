extends RefCounted

# 主控排期入口。无窗口仅可复核构图和场景状态，不生成空图或帧率。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
const Stories = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LABELS := ["入口","回望八火","七坊街口","小满席急转","手轮中段","照火保温","松石青","盛汤","归灯回礼","柿子红","柴埠回看","南汀桥下"]
const NAMES := ["entrance","vista","street","corner","turn","kiln","jade","soup","lamp","red","wharf","below"]
const SETS := ["明场高档","夜火高档","明场低档","夜火低档"]
const MODES := ["--19-capture","--19-bench","--19-contact"]
var album := ""
var guest: Node3D
var z: Node3D
var tree: SceneTree
var shot := -1
var poses: Array = []
var subject := Vector3.ZERO
var failed := false
var count := 0
var notes := []
var bench := PackedStringArray()

func setup(demo: Node3D) -> void:
	guest = demo
	z = demo.district
	tree = demo.get_tree()
	demo.set_physics_process(false)
	demo.set_process_input(false)
	z.set_process(false)
	guest.hud.visible = false
	guest._clear_controls()

func _frame(foot: Vector3, camera: Vector3, aim: Vector3, fov: float) -> void:
	guest.feet.position = foot
	z.set_focus(foot)
	guest.eye.transform = Transform3D(Basis.looking_at(aim-camera,Y),camera)
	guest.eye.fov = fov
	subject = aim

func _at(i: int) -> Vector3:
	return P.site(P.WORK[i])*Vector3(0,0,1.43)

func _station(i: int) -> bool:
	z.set_focus(_at(i))
	var ok: bool = z.act(P.PREFIX+P.WORK[i][0],z.batch.revision)
	if not ok:
		failed = true
		printerr("复跑工位没有按次序就绪 ",P.WORK[i][1])
	return ok

func _carry(i: int, full: bool) -> void:
	var at := _at(i)
	var frame := P.site(P.WORK[i]).basis
	var tray := Transform3D(frame,at+frame*Vector3(0.19,1.035,-0.39))
	z.tray_pose(tray,true)
	var aim := tray.origin+Y*(0.053 if full else 0.042)
	_frame(at,aim+frame*Vector3(0.21,0.189,0.403),aim,36.0)

func prepare(i: int) -> bool:
	if failed or i<0 or i>=LABELS.size() or i!=shot+1:
		return false
	shot = i
	var pose := P.site(P.WORK[1])
	match i:
		0:
			_frame(P.O,P.O+Vector3(0.15,2.22,3.15),P.O+Vector3(6.2,2.3,-54),58)
		1:
			_frame(Stories.stop(6),P.O+Vector3(-32.597,2.0191,156.186),P.O+Vector3(24.0,11.04,-82),32)
		2:
			_frame(P.place([0,-3.6,-32]),P.place([0,-1.1,-28.94]),P.place([-4.1,-2.11,-44.5]),55)
		3:
			# 七坊 2016 个急转姿态里镜距最短的一处。用相同控制器重新作碰撞收镜。
			guest.feet.position = P.site(P.WORK[6])*Vector3(-1.10,0,1.67)
			z.set_focus(guest.feet.position)
			guest.close_view = false
			guest.near_blend = 0.0
			guest.pitch = -0.21
			guest.yaw = -2.15984494934298
			guest.orbit = 5.8
			guest.distance = 5.8
			guest._pose(0.16,true)
			subject = guest.eye.position-guest.eye.basis.z*guest.distance
		4:
			_station(0)
			_station(1)
			z.advance_local(1.137)
			_frame(_at(1),pose*Vector3(0.53,1.24,1.01),z.workpiece.position+Y*0.032,44)
		5:
			z.advance_local(1.213)
			_station(2)
			z.advance_local(0.65)
			_station(3)
			z.advance_local(9.549)
			pose = P.site(P.WORK[3])
			_frame(_at(3),pose*Vector3(0.493,1.53,2.64),pose*Vector3(0,1.026,-0.4),52)
		6:
			z.advance_local(4.801)
			_station(4)
			_carry(4,false)
		7:
			_station(5)
			z.advance_local(0.65)
			_carry(5,true)
		8:
			_station(6)
			z.set_focus(P.HOME)
			if not z.inspect_home():
				return false
			z.advance_local(0.214)
			var aim: Vector3 = z.home_lamp.focus_point()
			_frame(P.HOME,aim+z.home_lamp.basis.z*1.10+Y*0.056,aim,38)
		9:
			z.set_focus(_at(0))
			if not z.choose("glaze"):
				return false
			for j in range(5):
				_station(j)
				z.advance_local(15.18 if j==3 else 2.5)
			_carry(4,false)
		10:
			var p := Stories.stop(7)
			var direction := Stories.heading(7)
			var at := p+direction.cross(Y)*1.9-direction*1.57
			at.y = z.floor_height(at)
			_frame(at,at+Y*2.37,z.banks.pool+P.O+Y*0.6,57)
		11:
			var at := P.O+Vector3(0,-11,153)
			_frame(at,at+Vector3(0.7,1.91,3.08),P.O+Vector3(0,-6,131),58)
	if z.blocked(guest.feet.position) or not guest.eye.transform.is_finite():
		printerr("机位脚下无效 ",LABELS[i])
		return false
	poses.append({"name":NAMES[i],"title":LABELS[i],"camera":guest.eye.position,"target":subject,
		"foot":guest.feet.position,"fov":guest.eye.fov,"phase":z.batch.phase,"elapsed":z.batch.elapsed})
	return not failed

func light(index: int) -> void:
	guest.dark = bool(index%2)
	guest.night = float(index%2)
	guest._illuminate()
	z.set_low_detail(index>=2)
	guest.eye.far = 355.0 if z.low else 620.0
	guest.sun.shadow_enabled = not z.low
	z.stairs.tick(0,z.batch.intensity(),z.batch.glaze==1,z.night)

func _save_text(path: String, data: String) -> bool:
	var out := FileAccess.open(album+path,FileAccess.WRITE)
	if out==null:
		printerr("不能写入本组复跑目录 ",path)
		return false
	out.store_string(data)
	out.flush()
	out.close()
	return true

func _shot(id: String) -> bool:
	for f in range(3):
		await RenderingServer.frame_post_draw
	var image := tree.root.get_texture().get_image()
	if image==null or image.is_empty() or minf(image.get_width(),image.get_height())<240:
		printerr("无有效图像 ",id)
		return false
	var low := 1.0
	var high := 0.0
	for row in range(1,18):
		for col in range(1,33):
			var pixel := image.get_pixel(image.get_width()*col/33,image.get_height()*row/18)
			low = minf(low,pixel.get_luminance())
			high = maxf(high,pixel.get_luminance())
	if high-low<0.017:
		printerr("画面采样缺乏变化 ",id)
		return false
	var name := "19_"+id+".png"
	if image.save_png(ProjectSettings.globalize_path(album+name))!=OK:
		return false
	var check := FileAccess.get_sha256(album+name)
	if check.length()!=64:
		return false
	notes.append({"image":name,"sha256":check,"width":image.get_width(),"height":image.get_height(),
		"sample_low":low,"sample_high":high,"pose":poses.back()})
	print("实际画面 ",name," ",check)
	return true

func _benchmark(code: String) -> void:
	# 每个机位和档位单独预热，保存逐帧原始样本，0 GPU 时间表示后端未给读数。
	for j in range(30):
		await RenderingServer.frame_post_draw
	var gpu := 0.0
	var cpu := 0.0
	var view := tree.root.get_viewport_rid()
	var costs: Array[float] = []
	var start := Time.get_ticks_usec()
	for i in range(300):
		await RenderingServer.frame_post_draw
		var stamp := Time.get_ticks_usec()
		var dt := (stamp-start)*0.001
		start = stamp
		costs.append(dt)
		gpu = RenderingServer.viewport_get_measured_render_time_gpu(view)
		cpu = RenderingServer.viewport_get_measured_render_time_cpu(view)
		bench.append("%s,%d,%.4f,%.4f,%.4f,%d,%d,%d" % [code,i,dt,cpu,gpu,OS.get_static_memory_usage(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	costs.sort()
	print(code," · 300 帧，帧间隔中位 %.4f ms，P95 %.4f ms，最大 %.4f ms" % [costs[149],costs[284],costs[-1]])

func _contact() -> bool:
	# 需宿主先调用原有 bind_hand。这里只消费真实挂点，无本组替身，空挂点不能产出接触证据。
	if not is_instance_valid(z.hand_socket) or not z.hand_socket.is_inside_tree():
		print("19_CONTACT_PENDING · 尚未接入获准的角色掌心，未创建接触画面")
		return false
	for i in range(8):
		if not prepare(i):
			return false
		if i in [6,7]:
			z.tray_pose(Transform3D.IDENTITY,false)
			var contact: Transform3D = z.hand_socket.global_transform*z.palm_offset
			if not z.workpiece.global_transform.is_equal_approx(contact) or z.carry.visible:
				return false
			subject = contact.origin+Y*0.041
			for angle: float in [-0.81,0.0,0.81]:
				guest.eye.global_position = subject+Basis(Y,angle)*Vector3(0,0.088,0.58)
				guest.eye.look_at(subject,Y)
				poses.append({"name":"contact","camera":guest.eye.global_position,"target":subject,"aim":contact})
				for k in range(2):
					light(k)
					if not await _shot("contact_%d_%d_%d"%[i,roundi(100*angle),k]):
						return false
	print("掌心对照仅供人工检查指腹、握持与穿插，挂点对齐不代替手碗验收")
	return true

func produce(demo: Node3D, mode: String) -> int:
	if DisplayServer.get_name()=="headless" or not demo.transient_run or not mode in MODES:
		return 2
	setup(demo)
	album = "res://.19_local/proof/19_view_%d_%d/" % [Time.get_unix_time_from_system(),OS.get_process_id()]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(album))!=OK:
		return 2
	print("19 排期复跑 ",mode,"，输出 ",album,"，后端 ",RenderingServer.get_current_rendering_method(),"，视口 ",tree.root.size)
	if mode=="--19-contact":
		if not await _contact():
			return 4
	else:
		if mode=="--19-bench":
			RenderingServer.viewport_set_measure_render_time(tree.root.get_viewport_rid(),true)
			bench.append("机位与档位,帧序,帧间隔毫秒,视口处理器毫秒,视口图形处理器毫秒或零,静态内存字节,绘制调用,图元数")
		for i in range(LABELS.size()):
			if not prepare(i):
				return 2
			for k in range(4):
				light(k)
				var id: String = NAMES[i]+"_%d"%k
				if mode=="--19-capture":
					if not await _shot(id):
						return 2
				else:
					await _benchmark(id)
		if mode=="--19-bench":
			RenderingServer.viewport_set_measure_render_time(tree.root.get_viewport_rid(),false)
			if not _save_text("19_frames.csv","\n".join(bench)+"\n"):
				return 2
	if not _save_text("19_views.json",JSON.stringify({"shots":notes,"sets":SETS,"poses":poses},"\t")):
		return 2
	print("19_REPLAY_COMPLETE · 实际文件请逐项人工复核")
	return 0
