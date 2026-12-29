extends SceneTree

## 动态装配测量。以岛内米读取实际节点变换，碰撞层、材质、母件挂点分别验。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Mill := preload("res://districts/glass_deep/43_hearthwheel/43_module.gd")
const Feed := preload("res://districts/glass_deep/43_hearthwheel/43_feed.gd")
const O := Road.ORIGIN
const U := Vector3.UP
const ENTRY := "res://districts/glass_deep/43_hearthwheel/module.tscn"
var mill: Mill
var bad := 0
var checks := 0
var largest := 0.0
var contacts := 0
var footings := 0
var biggest_lift := 0.0
var pair_worst := 0.0
var slack := INF
var arm_error := 0.0

func _initialize() -> void:
	call_deferred("_run")

func want(ok: bool,text: String) -> void:
	checks += 1
	if not ok:
		if bad<14:
			printerr("43 装配失败  ",text)
		bad += 1

func close(a: Vector3,b: Vector3,label: String,limit:=.002) -> void:
	var d := a.distance_to(b)
	largest = maxf(d,largest)
	contacts += 1
	want(d<=limit,"%s 相差 %.6f 米" % [label,d])

func _foot(p: Vector3,who: String) -> void:
	var surface := mill.floor_height(p)
	var d := absf(surface-p.y)
	biggest_lift = maxf(d,biggest_lift)
	want(d<.006,who+" 基脚悬空 "+str(p-O))
	var ray := PhysicsRayQueryParameters3D.create(p+U*.36,p-U*.39,1)
	ray.hit_back_faces = true
	var hit := mill.get_world_3d().direct_space_state.intersect_ray(ray)
	want(not hit.is_empty() and absf(hit.position.y-surface)<.002,who+" 基脚缺少同层实碰撞")
	footings += 1

func _sites() -> void:
	var w := mill.works
	var a := mill.art
	var by_kind := {}
	for item in w.assets:
		var k := str(item.get_meta("source43")).trim_prefix("43_")
		by_kind[k] = by_kind.get(k,0)+1
		want(item.mesh.surface_get_material(0)==a.surface and item.transform.is_finite(),"材质未指定 "+k)
		if k=="crate":
			close(item.transform*a.hook("crate","箱底中线"),item.position+U*.094,"箱内底厚")
		if k=="gantry":
			for side in [-1,1]:
				var ankle := item.transform*Vector3(1.16*side,0,0)
				_foot(ankle-U*w.PIER,k)
				var rim := ankle+item.basis*Vector3(.251,0,.59)
				var ray := PhysicsRayQueryParameters3D.create(rim+U*.18,rim-U*.22,2)
				ray.hit_from_inside = false
				var hit := mill.get_world_3d().direct_space_state.intersect_ray(ray)
				want(not hit.is_empty() and absf(hit.position.y-ankle.y)<.002,"索架桩脚贴座")
		if k not in ["crate","board","millbase","kiln","mortar","bollard","jar","brake","lampstand","sack","press","spindle","conveyor","railing","hall","rest","handpress","sieve"]:
			continue
		if item.position.distance_to(O)>175.0:
			var smallest := INF
			for place in w.rests.values():
				if place[0].distance_to(item.position)<3.4:
					smallest = minf(smallest,absf(item.position.y-place[0].y))
			want(smallest<.002,"小栈持平 "+item.name)
			continue
		var box := item.mesh.get_aabb()
		_foot(item.transform*Vector3(0,box.position.y,0),k)
		if k in ["crate","board","millbase","hall","press","sieve"]:
			for sign_x in [-1,1]:
				for sign_z in [-1,1]:
					var v := Vector3(sign_x*(box.size.x*.5-.144),0,sign_z*(box.size.z*.5-.145))
					if k=="hall":
						v = Vector3(sign_x*4.83,0,sign_z*3.861)
					_foot(item.transform*v,k)
	want(by_kind.size()==69 and by_kind.gantry==6 and by_kind.hall==9,"实例和母件应齐全")
	want(by_kind.crate>=2 and by_kind.board>=4,"箱底与案脚实物")
	for pair in w.journals:
		close(pair[0].transform*a.hook("journal","脚榫"),pair[1].transform*a.hook("trestle","瓦座"),"对开瓦脚榫")
	for key in ["catch","foot"]:
		var stamp: MeshInstance3D = w.machines[key]
		var p: Vector3 = mill.road.shops[key][0]+Vector3(0,.14,-1.58).rotated(U,mill.road.shops[key][1])
		close(stamp.position,p,key+" 杵底落臼")
	var feed := w.feed
	close(feed.frame.transform*a.hook("conveyor","首辊"),feed.drums[0].position,"首辊安装")
	close(feed.frame.transform*a.hook("conveyor","尾辊"),feed.drums[1].position,"尾辊安装")
	want(feed.chain.size()==29 and feed.chain[0].mesh.surface_get_array_len(0)>20,"活动链板")
	var radial := feed.auger.mesh.get_aabb()
	var tip: float = feed.auger.position.y-feed.trough.position.y+radial.position.y
	want(tip>.08 and tip<.105,"拨料轴与溜槽底碰撞")
	print("43 贴地  逐件 ",by_kind.size()," 型  引用 ",w.assets.size(),"  基脚/箱角/台脚 ",footings,"  地坪最大差 %.6f 米  槽底净空 %.4f 米" % [biggest_lift,tip-.08])

func _drive() -> void:
	var w := mill.works
	var g := w.gear
	var a := mill.art
	var stock := mill.snapshot()
	for id in [["g36","g24","gear36","gear24"],["g30","g20","gear30","gear20"]]:
		var d: float = g[id[0]].position.distance_to(g[id[1]].position)
		var r: float = a.models["43_"+id[2]].radius+a.models["43_"+id[3]].radius
		want(absf(d-r)<.00001,"分度圆距 "+id[0])
		want(absf(g[id[0]].position.z-g[id[1]].position.z)<.0001,"齿宽同面 "+id[0])
		print("43 轮对 ",id[0],"/",id[1],"  轴心距 %.6f 米" % d)
	# 水轮扫掠外沿与二、三轴后支座的轴向间隙，不能只取静止时的横向包围。
	for j in [2,4]:
		var leg: MeshInstance3D = w.journals[j][1]
		var envelope: AABB = leg.transform*leg.mesh.get_aabb()
		var edge: float = envelope.position.z-g.wheel.position.z-a.models["43_paddle"].H.max[2]
		slack = minf(slack,edge)
		want(edge>.08,"二、三轴后支架侵入轮叶")
	for k in 81:
		if k==40:
			mill.set_low_detail(true)
		var turn := TAU*float(k)/80
		var state := stock.duplicate(true)
		state.phase = [turn,turn,turn,turn]
		state.speed = [1.0,1.0,1.0,1.0]
		w.sync(state,1.0/60,true)
		for q in [[g.g36,g.g24,36,24],[g.g30,g.g20,30,20]]:
			var gap := absf(wrapf(q[0].rotation.z*q[2]+q[1].rotation.z*q[3]-PI,-PI,PI))
			pair_worst = maxf(pair_worst,gap)
		var node: MeshInstance3D = w.machines["catch"]
		var pin: Node3D = w.linkages["catch"]
		var local := node.transform.affine_inverse()*(pin.position+U*.871)
		arm_error = maxf(arm_error,absf(local.y-1.49))
		want(absf(local.y-1.49)<.002 and local.x>-.262 and local.x<-.082,"销与杵耳未对应 "+str(local))
		for j in Feed.N:
			var transform := w.feed.chain[j].transform
			if k==0 and j==1:
				print("43 链节回读  引擎 ",transform,"  期望 ",Feed.link(Feed.PITCH))
			var pos := transform.origin
			var pivot := Vector3(0,0,clampf(pos.z,0,Feed.D))
			want(absf(pivot.distance_to(pos)-Feed.R)<.0013 and absf(transform.basis.determinant()-1.0)<.0001,"链板偏离闭合行程")
	mill.set_low_detail(false)
	want(pair_worst<.00006,"齿面相位锁定")
	print("43 传动  双档 81 相位  齿相位误差上界 %.7f 弧度  支座与轮叶轴向间隔 %.4f 米  举杵偏差 %.6f 米" % [pair_worst,slack,arm_error])
	mill.restore(stock)

func _rigging() -> void:
	var a := mill.art
	var w := mill.works
	var state := mill.snapshot()
	for pair in w.clamps:
		close(pair[0].transform*a.hook("gantry","承载轴"),pair[1].position,"滑轮轴心")
		close(pair[0].basis.x,pair[1].basis.z,"滑轮轴向")
	for i in 3:
		var cord: Array = w.cord_ends[i]
		var v: Array = w.suspended[i]
		var direction: Vector3 = cord[0].direction_to(cord[1])
		var normal := (U-direction*direction.y).normalized()
		close(v[2].basis.y,normal,"绳面法线")
		close(-v[2].basis.z,direction,"滑车顺坡")
		for j in 2:
			close(cord[2][j].position+normal*.302,cord[j],"承载轮槽与绳半径")
		var margin := INF
		for step in 161:
			var current := state.duplicate(true)
			current.line = i
			current.travel = step/160.0
			current.reserve -= 1
			want(mill.restore(current),"装篮中断恢复")
			for z in [-.189,.189]:
				var center: Vector3 = v[2].transform*Vector3(0,0,z)
				var d := Geometry3D.get_closest_point_to_segment(center,cord[0],cord[1])
				close(center-normal*.134,d,"双滚轮踏面贴索")
			close(v[2].transform*a.hook("trolley","提吊环"),v[3].transform*a.hook("carrier","提环"),"绳篮环扣")
			close(v[3].transform*a.hook("carrier","盛放面"),v[4].position,"双糕贴篮底")
			want(v[4].visible and v[4].get_child_count()==2 and v[3].basis.y.dot(U)>.999,"两份糕随篮保直")
			for edge in [Vector3.ZERO,Vector3.FORWARD*.54,Vector3.BACK*.54,Vector3.LEFT*.54,Vector3.RIGHT*.54]:
				var from: Vector3 = v[3].position+edge
				var ray := PhysicsRayQueryParameters3D.create(Vector3(from.x,O.y+14,from.z),Vector3(from.x,O.y-3,from.z),1)
				ray.hit_back_faces = true
				var hit := mill.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():
					margin = minf(margin,from.y-hit.position.y)
		want(margin>2.18 and is_finite(margin),"运篮下方净空")
		print("43 承索 ",i,"  161 停位各 5 射线  吊篮采样最小净高 %.3f 米" % margin)
	mill.restore(state)

func _limits() -> void:
	var gallery := mill.ground.gallery
	var sides := 0
	for id in Road.PORTS:
		for segment in gallery.sections[id]:
			for v in segment.arch:
				sides += 1
				if not Road.valid(v):
					want(false,"拱壁越界 "+str(v))
		var last: Dictionary = gallery.sections[id][-1]
		for pos in mill.road.profile[id].arch:
			var target: Vector3 = pos-Road.PORTS[id][1]*16.0
			var closest := INF
			for v in last.arch:
				closest = minf(closest,v.distance_to(target))
			want(closest<.0005,"接应段衔接 "+id)
	var count := 0
	for entry in gallery.clusters:
		count += entry[0].multimesh.instance_count
		want(entry[0].multimesh.mesh.surface_get_material(0)!=null,"岸边实例材质")
	want(gallery.alcoves.size()==9 and gallery.panels.size()>50,"外廊分区")
	want(mill.ground.foundation.arches==3 and mill.ground.foundation.piers>50,"地基和厅口")
	print("43 全区  岩廊断面点 ",sides,"  分段 ",gallery.panels.size(),"  近岸批量实例 ",count,"  挑岩 ",gallery.strata,"  水岸 ",gallery.rills,"  植株 ",gallery.leaves,"  岸桩 ",mill.ground.foundation.piers)

func _edges() -> void:
	var ray := PhysicsRayQueryParameters3D.create(O+U,O-U,1)
	ray.hit_back_faces = true
	var space := mill.get_world_3d().direct_space_state
	var gallery := mill.ground.gallery
	var total := 0
	var misses := 0
	var near_misses := 0
	var largest_d := 0.0
	for id in Road.PORTS:
		var rings: Array = gallery.sections[id]
		for j in range(1,rings.size()-1):
			var mid: Vector3 = rings[j].c
			var aim: Vector3 = rings[j-1].c.direction_to(rings[j+1].c)
			for side in [-1,0,1]:
				var p := mid+aim*float(side)*.025
				p.y = mill.floor_height(p)
				total += 1
				ray.from = p+U*.76
				ray.to = p-U*.44
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					misses += 1
					if side!=0:
						near_misses += 1
					if misses<=5 or (id=="D38_43" and j==93):
						print("43 断面单射线未中  ",id,"  节点 ",j,"  偏移 ",side,"  ",p)
				else:
					largest_d = maxf(largest_d,hit.position.distance_to(p))
	want(misses==0 and largest_d<.003,"中线与实际碰撞接缝")
	print("43 外廊断面落点  射线 ",total,"  未中 ",misses,"  离缝 25 毫米未中 ",near_misses,"  已中最大偏差 %.6f 米" % largest_d)

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	mill = load(ENTRY).instantiate()
	root.add_child(mill)
	await physics_frame
	await physics_frame
	_sites()
	_drive()
	_rigging()
	_limits()
	_edges()
	print("43 装配结束  挂点比对 ",contacts,"  最大差 %.6f 米  断言 %d  失败 %d" % [largest,checks,bad])
	mill.queue_free()
	await process_frame
	quit(1 if bad else 0)
