extends SceneTree

const Scene := preload("res://demo/main.tscn")
const Shore := preload("../districts/glass_tide/modules/05_celadon/shore.gd")
var issues := 0
var steps := 0
var probes := 0
var bed_samples := 0
var min_depth := INF
var coast
var walker

func _initialize() -> void:
	call_deferred("check_scene")

func check(ok: bool,reason: String) -> void:
	if not ok:
		issues += 1
		if issues <= 12: push_error(reason)

func check_scene() -> void:
	var demo := Scene.instantiate()
	root.add_child(demo)
	await process_frame
	coast = demo.get_node("CeladonModule")
	walker = demo.get_node("Player")
	check(coast.position==Vector3.ZERO,"根偏移")
	check(coast.floor_height(Vector3(-96,0,64))==-INF,"首港越界")
	check(coast.blocked(Vector3(-10246,0,-57)),"墙面反例")
	check(not coast.blocked(Vector3(-10251,0,-61)),"门洞")
	check(not coast._clear_of_routes(Vector2(-4352,-768),34),"灯位反例")
	check(coast._routes.size()==5,"航线数量")
	check(coast._routes.W0_WC[0]==Vector2(-16384,-1024) and coast._routes.W0_WC[-1]==Vector2(-4096,-768),"西航线端点")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(coast.ROOT+"route.json"))
	check(data.points[8].x==-3648 and data.points[8].z==-768 and data.points[-1].x==-96,"WC 接续到 Dock")
	for berth in data.berths:
		var p := Vector3(berth.deck_xz[0],0,berth.deck_xz[1])
		check(coast.floor_height(p)>0 and not coast.blocked(p),"接驳点 "+berth.id)
		var last: Vector2 = coast._routes[berth.from][-1]
		var known := 0
		var least := INF
		for t in range(51):
			var q := last.lerp(Vector2(berth.water_xz[0],berth.water_xz[1]),t/50.0)
			var sample := Vector3(q.x,0,q.y)
			var y: float = coast.floor_height(sample)
			check(not coast.blocked(sample),"泊位净空 "+str(sample))
			if is_finite(y):
				known += 1
				least = minf(least,-y)
				check(-y-0.45>=3.0,"泊位落潮水浅 "+str(sample))
			else:
				check(y==-INF,"无效水深 "+str(sample))
		check(known==(51 if berth.from=="bay" else 0),"泊位测深归属 "+berth.id)
		print(berth.id,"，实测 ",known,"，仅净空 ",51-known,"，基准最浅 ",
			"%.3f 米"%least if known else "缺测")
	var west_pair := 0
	var east_pair := 0
	for reef in coast._reefs:
		if reef.x==-15808 and reef.y<8: west_pair+=1
		if reef.x==-4224 and reef.y<8: east_pair+=1
	check(west_pair==2 and east_pair==2,"首尾双灯")
	for key in coast._routes:
		var path: PackedVector2Array = coast._routes[key]
		if key in ["NW","WS"]: check(path[-1] in coast._routes.W0_WC,"支路未合流")
		for k in range(1,path.size()):
			var a := path[k-1]
			var b := path[k]
			var side := (b-a).normalized().orthogonal()
			var count := ceili(a.distance_to(b)/4)
			for j in range(count+1):
				for t: int in [-24,-12,0,12,24]:
					var q := a.lerp(b,float(j)/count)+side*t
					var p := Vector3(q.x,0,q.y)
					var h: float = coast.floor_height(p)
					check(not coast.blocked(p),"%s 侵入 %s"%[key,p])
					if is_finite(h):
						bed_samples += 1
						min_depth = minf(min_depth,-h)
						check(h<=-3.0,"实测水浅 "+str(p))
					probes += 1
			for reef in coast._reefs:
				var q := Vector2(reef.x,reef.z)
				check(Geometry2D.get_closest_point_to_segment(q,a,b).distance_to(q)>=24+reef.y,"礁体侵入 "+str(q))
			for deck in coast._decks:
				var area: Rect2 = deck.area
				var bounds := area.grow(24)
				var volume := AABB(Vector3(bounds.position.x,-1,bounds.position.y),Vector3(bounds.size.x,2,bounds.size.y))
				check(volume.intersects_segment(Vector3(a.x,0,a.y),Vector3(b.x,0,b.y))==null,"栈桥侵入 "+str(area))
	check(bed_samples>0,"缺入湾测深")
	for i in range(1,coast._routes.W0_WC.size()):
		var a: Vector2 = coast._routes.W0_WC[-i]
		var b: Vector2 = coast._routes.W0_WC[-i-1]
		for j in range(101):
			var q := a.lerp(b,j*0.01)
			check(not coast.blocked(Vector3(q.x,0,q.y)),"反向回航受阻")
	for offset in range(-64,65):
		for x in range(-4192,-4095):
			var p := Vector3(x,0,-768+offset)
			check(coast.floor_height(p)==-INF and not coast.blocked(p),"WC 接口被占用")
	coast.set_low_detail(true)
	coast.set_focus(Vector3(-4096,0,-768))
	coast.set_night(1.0)
	check(coast.get_node("Lights_W0_WC").visible and not coast._detail.visible,"低配航标")
	check(coast._material.get_shader_parameter("night")==1.0,"夜间釉灯")
	coast.set_low_detail(false)
	coast.set_night(0.0)
	demo._snap_to_boat()
	view_test("小艇",Vector3(-10239,5.5,-101))
	for dest in [Vector2(-6,-121),Vector2(0,-121),Vector2(0,-82),Vector2(-4.5,-70),
			Vector2(-4.5,-67),Vector2(-11,-67),Vector2(-11,-56),Vector2(-11,-67),Vector2(11,-67),
			Vector2(11,-56),Vector2(11,-67),Vector2(12,-76),Vector2(0,-72),
			Vector2(0,-53),Vector2(-5,-47),Vector2(-6.5,-47),Vector2(-10,-34),Vector2(-16,-14),
			Vector2(-10,4),Vector2(8,14),Vector2(24,20),Vector2(8,14),Vector2(-10,4),
			Vector2(-16,-14),Vector2(-10,-34),Vector2(0,-53),Vector2(0,-82),Vector2(0,-121),
			Vector2(-6,-121),Vector2(-6,-124.5)]:
		if not walk_to(dest): break
	var ids := {}
	var anchor_data: Array = JSON.parse_string(FileAccess.get_file_as_string(coast.ROOT+"anchors.json"))
	for item in coast.anchors():
		check(item.id.begins_with("05_celadon") and not ids.has(item.id),"ID 重复")
		check(absf(item.position.y-anchor_data[ids.size()].position[1])<0.001,"挂点表高度 "+item.id)
		ids[item.id] = true
		check(item.position.y>0 and not coast.blocked(item.position),"挂点被挡 "+str(item))
		check(coast.activate_anchor(item.id)!="未找到挂点。","交互 "+item.id)
	check(ids.size()==12,"挂点缺失")
	check(coast._props["05_celadon_campfire_01"].visible and not coast._props["05_celadon_shell_01"].visible,"拾贝和营火")
	demo._snap_to_village()
	view_test("栈桥",Vector3(-10240,5.7,-91))
	demo._snap_to_high_watch()
	view_test("坡上",Vector3(-10240,4.5,-95))
	print("有海床 %d，最浅 %.3f 米，预留水面 %d，主线反向 707 点"%[bed_samples,min_depth,probes-bed_samples])
	print("航路采样 %d，WC 129×97，步行 %d，挂点 %d，碰撞体 %d，错误 %d"%[probes,steps,ids.size(),coast._body.get_child_count(),issues])
	quit(1 if issues else 0)

func view_test(label: String,target: Vector3) -> void:
	var eye: Vector3 = walker.camera.global_position
	var clearance := INF
	for k in range(101):
		var q := eye.lerp(target,k*0.01)
		clearance = minf(clearance,q.y-coast.floor_height(q))
	print("%s 眼位 %s 看向 %s，离地余量 %.2f"%[label,eye,target,clearance])
	check(clearance>0.1,"视线被山体挡住 "+label)

func walk_to(dest: Vector2) -> bool:
	var start: Vector3 = walker.position
	var end := Shore.CENTER+Vector3(dest.x,0,dest.y)
	var count := ceili(start.distance_to(end)/0.2)
	for i in range(1,count+1):
		var p := start.lerp(end,float(i)/count)
		if not walker.step_to(p):
			check(false,"步行断点 %s -> %s 地面 %s"%[walker.position,p,coast.floor_height(p)])
			return false
		steps += 1
	return true
