extends "res://demo/test_abyss.gd"

## 独立探针只依赖既有挂点和实际物理面，不用施工脚本的高度函数来判通过。
const O := Vector3(9482,0,10182)
const PHASES := [-18.0,0.0,32.0,63.99,64.0,64.01,95.99,96.0,96.01,128.0,160.0]
const WATER := [-0.46,-0.62,-0.12,0.0,0.0,0.0,0.48,0.48,0.48,0.18,-0.05]
var steps := 0
var walks := 0
var transitions := 0
var turns := 0
var worst_rise := 0.0
var max_gap := 0.0
var dry_clearance := INF
var reports := {}
var evidence := ""


func point(side: int, distance: float, lateral: float) -> Vector3:
	return O + L.F * side * distance + L.R * lateral


func crossing(side: int, lane: float, reverse: bool, tide_y: float) -> void:
	var r := -4.70 + lane
	var nodes := [point(side,0,-8),point(side,7.0,-8),point(side,7.0,r),
		point(side,20,r),point(side,21.5,r),point(side,21.5,0),O]
	if reverse:
		nodes.reverse()
	var last := Vector3.ZERO
	var was_swimming := false
	var switches := 0
	for seg in range(nodes.size()-1):
		var a: Vector3 = nodes[seg]
		var b: Vector3 = nodes[seg+1]
		var n := ceili(a.distance_to(b)/0.22)
		for j in range(0 if seg == 0 else 1,n+1):
			var p := a.lerp(b,float(j)/n)
			var floor_hit := ray(p+UP*3.1,p-UP*3.0)
			var deck_y: float = floor_hit.position.y if floor_hit else -INF
			var swimming := deck_y < tide_y - 1.05
			p.y = maxf(deck_y,tide_y-1.05)
			if not swimming:
				var surface: float = stage.floor_height(p)
				var diff := absf(surface - deck_y)
				max_gap = maxf(max_gap,diff)
				check(diff < 0.025,"坡体与脚面不符",p)
				check(floor_hit.normal.y > 0.92,"可行坡度",p)
			var center := p + UP*0.978
			check(not stage.blocked(center),"身体判阻",p)
			body_query.motion = Vector3.ZERO
			body_query.transform = Transform3D(Basis.IDENTITY,center)
			check(space.intersect_shape(body_query,1).is_empty(),"静止胶囊重叠",p)
			if j or seg:
				if was_swimming != swimming:
					switches += 1
				var rise := absf(center.y - last.y)
				worst_rise = maxf(worst_rise,rise)
				check(rise <= 0.10,"落差过大",p)
				body_query.transform.origin = last
				body_query.motion = center - last
				check(space.cast_motion(body_query)[0] >= 0.999,"上下岸扫掠",p)
				# 临界接水处立即掉头；检查反向扫掠，不改碰撞层也不挪动原始路径。
				if was_swimming != swimming or j == n:
					body_query.transform.origin = center
					body_query.motion = last - center
					check(space.cast_motion(body_query)[0] >= 0.999,"掉头扫掠",p)
					turns += 1
			else:
				check(swimming != reverse,"起点介质",p)
			was_swimming = swimming
			last = center
			steps += 1
	check(switches == 1 and was_swimming == reverse,"单次有效水陆切换",last)
	transitions += switches
	walks += 1


func _run() -> void:
	evidence = OS.get_cmdline_user_args()[1]
	stage = Scene.instantiate()
	root.add_child(stage)
	await physics_frame
	await physics_frame
	space = stage.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.42
	body_query.shape = capsule
	for i in PHASES.size():
		stage.set_low_detail(i%2==0)
		stage.set_night(float(i%3)/2.0)
		stage.set_tide_minute(PHASES[i])
		var level: float = stage.get_node("Channel").position.y
		check(absf(level - WATER[i]) < 0.0001,"潮位插值")
		for side in [-1,1]:
			for lane in [-0.34,0.0,0.34]:
				for reverse in [false,true]:
					crossing(side,lane,reverse,level)
		print("分钟 ",PHASES[i]," 水位 ",level," 上下岸累计 ",walks," 异常 ",fails)
	reports["上岸与下水"] = {"双端总行程":walks,"采样":steps,"接水次数":transitions,
		"反扫":turns,"相邻脚高差上限":worst_rise,"高度与物理差上限":max_gap}
	reports["异常"] = fails
	var out := FileAccess.open(evidence.path_join("crossings.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(reports,"\t"))
	out.close()
	print("验收汇总 ",reports)
	quit(0 if fails.is_empty() else 1)
