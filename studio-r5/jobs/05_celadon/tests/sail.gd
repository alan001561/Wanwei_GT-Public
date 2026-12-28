extends SceneTree

const Demo := preload("res://demo/main.tscn")
const Pilot := preload("res://demo/pilot.gd")
const Inlet := preload("res://districts/glass_tide/modules/05_celadon/inlet.gd")
const Shore := preload("res://districts/glass_tide/modules/05_celadon/shore.gd")
var demo
var boat
var coast
var errors := 0
var ticks := 0
var travel := 0.0
var gate_runs := 0
var lenses := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		if errors < 16: push_error(label)

func enter() -> void:
	demo = Demo.instantiate()
	root.add_child(demo)
	boat = demo.pilot
	coast = demo.module
	await physics_frame
	await physics_frame
	demo.set_physics_process(false)

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	demo._unhandled_input(ev)

func step(throttle := 1.0,helm := 0.0,brake := false) -> void:
	var last: Vector3 = boat.position
	boat.pilot_step(throttle,helm,brake,1.0/40.0)
	ticks += 1
	travel += last.distance_to(boat.position)
	if ticks%24 == 1:
		coast.set_focus(boat.position)
		demo._update_ui()

func run() -> void:
	await enter()
	print("无窗口船体试验；同一 pilot_step，40 Hz 固定输入步长，非帧率实测")
	check(boat.get_child(0).shape is ConvexPolygonShape3D,"缺少实船凸包")
	for level in [-0.45,0.0,0.45]:
		for low in [false,true]:
			if demo._low_detail!=low: key(KEY_L)
			if (demo._night_amount>0.5)!=low: key(KEY_N)
			for offset in [-22.8,0.0,22.8]:
				gate(1,offset,level)
				gate(-1,offset,level)
	test_turn()
	test_berths()
	test_failure()
	through(false)
	through(true)
	bed_check()
	physics_bed()
	key(KEY_1)
	check(demo.player.camera.current and not boat.active,"步行机位丢失")
	coast.activate_anchor("05_celadon_citrus_01")
	demo.free()
	await enter()
	check(not boat.active and demo.tide==0 and coast._used.is_empty(),"重建场景遗留输入、试潮或采集")
	key(KEY_4)
	step()
	check(boat.speed_mps>0,"重建后无法开船")
	print("双向过口 ",gate_runs," 趟，低眼投影 ",lenses,"，操舵 ",ticks," 步，累计航程 %.2f 米"%travel)
	print("试航错误 ",errors)
	quit(1 if errors else 0)

func gate(direction: int,offset: float,level: float) -> void:
	key(KEY_4)
	var x := -16401.0 if direction>0 else -15682.0
	boat.launch(Vector2(x,-1024+offset),-direction*PI/2.0,0)
	demo._level(level)
	check(is_equal_approx(boat.position.y,level) and boat.eye.current,"水位或镜头错误")
	check(is_equal_approx(demo.sea.position.y,level),"演示水面错层")
	var looked := false
	var crossed := false
	for j in 2520:
		step()
		if not looked and (boat.position.x>=-16384 or direction<0):
			looked = true
			look(direction)
		if direction*(boat.position.x+16384)>4:
			crossed = true
		if boat.contact_count>0: break
		if direction*(boat.position.x-(-15695 if direction>0 else -16397))>0: break
	check(looked and crossed and not boat.contact_count and direction*(boat.position.x-
		(-15695 if direction>0 else -16397))>0,"西口通行失败 "+str(boat.position)+" "+boat.warning)
	check(absf(boat.position.z+1024-offset)<0.015,"直航横漂")
	gate_runs+=1

func look(direction: int) -> void:
	coast.set_focus(boat.position)
	var cam: Camera3D = boat.eye
	var pos: Vector3 = cam.global_position
	check(absf(pos.y-demo.tide-1.48)<0.025,"低舵眼高度")
	var green := Vector3(-15808,11.5,-1075)
	var amber := Vector3(-15808,11.5,-973)
	var top := green+Vector3.UP*4.0
	for p in [green,amber,top]:
		check(cam.is_position_in_frustum(p),"首标不在视锥 "+str(p))
		var ray := PhysicsRayQueryParameters3D.create(pos,pos.lerp(p,0.91),1)
		var cover := cam.get_world_3d().direct_space_state.intersect_ray(ray)
		check(cover.is_empty(),"途中碰撞体遮住灯 "+str(p))
		lenses+=1
	var g := cam.unproject_position(green)
	var a := cam.unproject_position(amber)
	check((a.x-g.x)*direction>0.0,"灯号左右反转")
	var vp := cam.get_viewport().get_visible_rect().size
	var ratio := 360.0/vp.y
	if gate_runs<2:
		print("低舵眼 ",pos,"，640×360 等比投影：灯对水平距 %.1f px，双灯垂直距 %.2f px"%[
			absf(a.x-g.x)*ratio,absf(g.y-cam.unproject_position(top).y)*ratio])
	check(absf(a.x-g.x)*ratio > 38.0,"首标水平投影过近")

func test_turn() -> void:
	key(KEY_4)
	for i in 160: step()
	for i in 90: step(0,0,true)
	var start: Vector3 = boat.position
	for i in 300:
		if boat.basis.z.x>0.999: break
		step(0,1)
	for i in 12: step(0)
	check(boat.basis.z.x>0.993 and boat.position.distance_to(start)<0.04,"原地掉头漂移")
	for i in 215: step()
	check(boat.position.x<-16384 and boat.contact_count==0,"临界折返")
	demo._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(boat.speed_mps==0 and not demo.player.accepts_input,"失焦未停车")
	demo._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	key(KEY_7)
	for i in 680: step()
	check(boat.position.x<-4260 and boat.contact_count==0,"WC 反向无法过末标")
	print("临界掉头 ",start,"，WC 反向至 ",boat.position,"，失焦清舵")

func test_berths() -> void:
	for i in range(2):
		for level in [-0.45,0.45]:
			key(KEY_5 if i==0 else KEY_6)
			demo._level(level)
			key(KEY_F)
			check(boat.active,"离岸过远仍能系缆")
			for k in 650:
				var gap: float = boat.position.x+15610.0 if i==0 else -131.0-boat.position.z
				var brake: bool = gap < boat.speed_mps*boat.speed_mps/15.2+0.33
				step(1,0,brake)
				if brake and boat.speed_mps==0.0: break
			var p: Vector3 = boat.position
			check(boat.contact_count==0 and demo._near_berth()==i,"靠泊断点 "+str(p)+" "+boat.warning)
			key(KEY_F)
			check(not boat.active and demo.berthed==i and demo.player.camera.current,"系缆失败")
			var deck: Vector3 = demo.player.position
			check(not coast.blocked(deck) and is_finite(coast.floor_height(deck)),"登岸无地面")
			key(KEY_F)
			check(boat.active and boat.position.is_equal_approx(p),"复登漂移")
			for k in 125: step(-1)
			check(boat.position.distance_to(p)>9 and boat.contact_count==0,"泊位不能倒出")
			print("潮 ",level,"，泊位 ",i,"：",p," → ",deck,"；复登倒出 ",boat.position)

func test_failure() -> void:
	key(KEY_4)
	boat.launch(Vector2(-15852,-1075),-PI/2,0.0)
	for i in 270:
		step()
		if boat.contact_count>0: break
	var p: Vector3 = boat.position
	var gap := INF
	for reef: Vector3 in coast._reefs:
		for vertex in boat.get_child(0).shape.points:
			var v: Vector3 = boat.transform*vertex
			gap = minf(gap,Vector2(v.x-reef.x,v.z-reef.z).length()-reef.y)
	check(boat.contact_count==1 and boat.speed_mps==0.0 and gap>0 and gap<1.0,"撞礁未停 "+str(p))
	check(not boat.test_move(boat.transform,boat.basis.z*0.002,null,0.028,true),"停船仍需物理恢复")
	for i in 130: step(-1)
	check(boat.position.x<p.x-9.0 and boat.contact_count==1,"被礁困住")
	print("首标防擦停车 ",p,"，船壳剖面余隙 %.3f，倒出至 "%gap,boat.position)
	key(KEY_R)
	check(boat.contact_count==0 and boat.speed_mps==0 and boat.position.x==-16398,"重试未归位")
	key(KEY_6)
	boat.launch(Vector2(-10220,-149),PI,0)
	for i in 300:
		step()
		if boat.contact_count: break
	check(boat.contact_count==1 and not boat.warning.is_empty(),"浅滩未搁浅保护")
	print("浅滩停船 ",boat.position," ",boat.warning)

func bed_check() -> void:
	var n := 0
	var shallow := INF
	var mesh_min := INF
	var gap := 0.0
	var critical := Vector3.ZERO
	for j in range(409):
		for i in range(193):
			var q := Vector2(i*0.25-24,-256+j*0.25)
			var y := Shore.mm(q.x,q.y)*0.001
			var bed := Inlet.bed(q)
			if -bed < mesh_min: critical = Shore.CENTER+Vector3(q.x,bed,q.y)
			gap = maxf(gap,absf(y-bed))
			mesh_min = minf(mesh_min,-bed)
			shallow = minf(shallow,-y)
			n+=1
	check(minf(shallow,mesh_min)-0.45>=3,"低潮不足三米")
	print("果埠 48 m 走廊 0.25 m 方格 ",n," 点，最低水深：公式 %.3f、剖分 %.3f；低潮最小 %.3f"%[
		shallow,mesh_min,minf(shallow,mesh_min)-0.45],"，剖分临界 ",critical,"，最大差 %.4f"%gap)
	for p in [Vector3(-16384,0,-1024),Vector3(-15612,0,-1122),Vector3(-4096,0,-768)]:
		check(coast.floor_height(p)==-INF,"缺测水域被补写 "+str(p))

func physics_bed() -> void:
	var space: PhysicsDirectSpaceState3D = coast.get_world_3d().direct_space_state
	var minimum := INF
	var gap := 0.0
	var hits := 0
	var missed := 0
	for x in range(-24,25):
		for z in range(-255,-153):
			var p := Shore.CENTER+Vector3(x,0,z)
			var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP*16,1)
			var contact := space.intersect_ray(ray)
			if contact.is_empty():
				missed += 1
				continue
			var h: float = contact.position.y
			minimum = minf(minimum,-h)
			gap = maxf(gap,absf(Inlet.bed(Vector2(x,z))-h))
			hits+=1
	check(missed==0 and hits==4998 and minimum-0.45>=3.0,"物理海床缺面或落潮吃水不足")
	print("湾口碰撞体射线 ",hits,"，丢失 ",missed,"，物理低潮最浅 %.4f 米，较可视剖分最大差 %.5f 米"%[minimum-0.45,gap])

# 只输入油门与舵角；所有转折都由引航艇自己完成，不将连续航行偷换为坐标遍历。
func through(back: bool) -> void:
	var path: PackedVector2Array = coast._routes.W0_WC.duplicate()
	if back: path.reverse()
	if demo._low_detail!=back: key(KEY_L)
	if (demo._night_amount>0.5)!=back: key(KEY_N)
	key(KEY_7 if back else KEY_4)
	demo._level(-0.45 if back else 0.45)
	var start := travel
	var peak := 0.0
	var shifted := 0
	var last := -1
	for i in range(1,path.size()):
		var target := path[i]
		var line := (target-path[i-1]).normalized()
		var reached := false
		for tick in 8300:
			var pos := Vector2(boat.position.x,boat.position.z)
			var dir := Vector2(-boat.basis.z.x,-boat.basis.z.z)
			if pos.distance_to(target)<6.0:
				reached = true
				break
			peak = maxf(peak,absf((pos-target).cross(line)))
			step(1.0,clampf(dir.angle_to(target-pos)*2.6,-1,1))
			if boat.contact_count>0: break
			if ticks%24==1:
				var shown := 0
				for obj in coast.get_node("Lights_W0_WC").get_children():
					if obj.is_visible_in_tree(): shown+=1
				if shown!=last: shifted+=1
				last = shown
				check(shown>0,"连续航程主灯全隐 "+str(pos))
		check(reached,"连续航行未达 "+str(target)+" "+boat.warning)
		if not reached: break
	for i in 40: step()
	check(boat.contact_count==0 and peak+3.14<=24.0 and travel-start>12288.0,"全程偏航或碰撞")
	print("WC→W0 夜间低档" if back else "W0→WC 日间高档"," 实航 %.2f 米，最大横距 %.3f 米，灯组可见数变化 %d 次"%[
		travel-start,peak,shifted],"，终点 ",boat.position)
