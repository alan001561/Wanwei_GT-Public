extends SceneTree

const M = preload("../districts/glass_tide/modules/06_terrace/terrace_module.gd")
const ENTRY := "res://districts/glass_tide/modules/06_terrace/module.tscn"
const UP := Vector3.UP
var scene: M
var walker: CharacterBody3D
var ticks := 0
var worst := 0.0
var longest_air := 0
var failures := {}
var step_count := 0

func _initialize() -> void:
	call_deferred("_start")

func check(ok: bool, key: String, sample = null) -> void:
	if not ok:
		if not failures.has(key):
			print("不符 ",key," ",sample)
		failures[key] = int(failures.get(key,0))+1

func _spawn() -> void:
	scene = load(ENTRY).instantiate()
	root.add_child(scene)
	await physics_frame
	await physics_frame

func _start() -> void:
	await _spawn()
	walker = CharacterBody3D.new()
	walker.floor_snap_length = 0.26
	walker.floor_max_angle = deg_to_rad(40)
	walker.floor_constant_speed = true
	walker.safe_margin = 0.003
	var hit := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.80
	shape.radius = 0.32
	hit.shape = shape
	hit.position.y = 0.90
	walker.add_child(hit)
	root.add_child(walker)
	print("无窗口实体步测：胶囊高 1.80 半径 0.32，物理频率 ",Engine.physics_ticks_per_second," Hz")
	for path in scene.routes:
		await _roundtrip(path.points,path.kind)
	await _roundtrip(scene.recovery,"桥下溪径")
	await _turn_under()
	await _reload()
	print("步测累计帧 ",ticks," 完成路点 ",step_count," 最大脚底误差 %.4f m 最长连续离地 %d 帧"%[worst,longest_air])
	if not failures.is_empty():
		print("FAILED ",failures)
		quit(1)
		return
	print("06 双向行走通过")
	quit()

func _land(p: Vector3, height := 0.18) -> void:
	walker.position = p+UP*height
	walker.velocity = Vector3.ZERO
	for i in 90:
		await physics_frame
		walker.velocity.y -= 22.0/60
		walker.move_and_slide()
		if walker.is_on_floor():
			break
	check(walker.is_on_floor() and absf(walker.position.y-p.y)<0.16,"恢复落点",walker.position)

func _roundtrip(line: Array, title: String) -> void:
	var points: Array = line.duplicate()
	await _land(points[0])
	scene.set_night(0.0)
	scene.set_low_detail(false)
	await _walk(points,title+" 正")
	# 转向与换档在同一帧，回程不重设角色位置。
	points.reverse()
	scene.set_night(1.0)
	scene.set_low_detail(true)
	await _walk(points,title+" 返")

func _walk(points: Array, title: String) -> void:
	var first := ticks
	var distance := 0.0
	var air := 0
	var lateral := 0.0
	for i in range(1,points.size()):
		var target: Vector3 = points[i]
		var prev: Vector3 = points[i-1]
		var limit := ceili((target.distance_to(prev)+0.85)*18)+12
		var remaining := INF
		for j in limit:
			await physics_frame
			var here := walker.position
			var delta := target-here
			delta.y = 0
			remaining = delta.length()
			if remaining<=0.074:
				break
			walker.velocity = delta.normalized()*minf(5.7,remaining*60.0)-UP*1.8
			walker.move_and_slide()
			var p := walker.position
			var foot := scene.floor_height(p)
			var err := absf(p.y-foot)
			worst = maxf(worst,err)
			air = 0 if walker.is_on_floor() else air+1
			longest_air = maxi(longest_air,air)
			var expected := Geometry3D.get_closest_point_to_segment(p,prev,target)
			lateral = maxf(lateral,p.distance_to(expected))
			check(not scene.blocked(p+UP*0.9),title+" 误阻挡",p)
			check(err<0.15 and air<=5,title+" 悬空或错层",[p,foot,air])
			check(absf(p.y-expected.y)<0.18,title+" 跳到另一层",p)
			ticks += 1
			if ticks%30==0:
				scene.set_focus(p)
			distance += p.distance_to(here)
		if remaining>0.074:
			check(false,title+" 卡住",[walker.position,target,i])
			return
		step_count += 1
	check(lateral<0.24,title+" 偏离中线",lateral)
	print("%s %.2f m / %d 帧，最大三维离径 %.3f m" % [title,distance,ticks-first,lateral])

func _turn_under() -> void:
	for deck in [true,false]:
		var line: Array = scene.routes[0].points if deck else scene.recovery
		for side in [-1.0,1.0]:
			var turns := []
			for i in range(1,line.size()-1):
				var p: Vector3 = line[i]
				if absf(p.x+9469.0)>13 or absf(p.z+10236.0)>8:
					continue
				var along: Vector3 = line[i+1]-line[i-1]
				p += along.cross(UP).normalized()*side*(1.68 if deck else 0.59)
				p.y = scene.floor_height(p)
				turns.append(p)
				if (deck and p.x>=-9469) or (not deck and p.z>=-10236):
					break
			check(turns.size()>=4,"回头样本数",turns)
			await _land(turns[0])
			var back := turns.duplicate()
			back.reverse()
			turns.append_array(back.slice(1))
			await _walk(turns,("桥面" if deck else "桥下")+" 侧缘掉头 "+str(side))
	for hazard in scene.hazard_records():
		for mark in scene.anchors():
			if mark.id==hazard.recovery:
				await _land(mark.position,3.25)
				print("跌落恢复点测试 ",mark.id," → ",walker.position)

func _reload() -> void:
	var at := scene.routes[0].points[20] as Vector3
	scene.set_gate(true)
	scene.set_focus(Vector3.ZERO)
	scene.set_low_detail(true)
	scene.set_night(1.0)
	scene.set_focus(at)
	for i in 28:
		await physics_frame
	check(scene.open and scene.current.get_shader_parameter("release")==1.0,"离场后闸水状态")
	# 仅在内存中模拟总装保存与恢复参数，不接触任何存档。
	var state := [scene.open,scene.low,scene.night,scene.focus,scene.anchors()]
	scene.free()
	await _spawn()
	check(not scene.open and not scene.low and scene.night==0,"重建默认态")
	scene.set_gate(state[0])
	scene.set_low_detail(state[1])
	scene.set_night(state[2])
	scene.set_focus(state[3])
	check(scene.anchors()==state[4] and scene.open and not scene.sparse.visible,"重建挂点与恢复态")
	for i in 3:
		scene.set_gate(false)
		await physics_frame
		scene.set_gate(true)
		await physics_frame
	scene.set_gate(false)
	for i in 28:
		await physics_frame
	check(scene.blocked(M.CENTER+M.SILL) and scene.current.get_shader_parameter("release")==0.0,"急切闸后收水")
	print("离场、重建与快速反向开闸；仅内存，不测用户存档")
