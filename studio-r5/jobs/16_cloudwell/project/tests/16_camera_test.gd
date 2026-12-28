extends "res://tests/16_live_test.gd"

# 只测无窗口几何和弹簧臂。镜头从输入改变，先到现场再检查，不移动出生点。
var samples := 0
var limited := 0
var tested_rays := 0
var blocked_rays := 0
var closest := INF
var farthest := 0.0

func button(id: MouseButton, down: bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=id
	e.pressed=down
	send(e)

func turn(yaw: float,pitch: float) -> void:
	button(MOUSE_BUTTON_RIGHT,true)
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(-angle_difference(g.yaw_target,yaw),g.pitch_target-pitch)/.0032
	send(motion)
	button(MOUSE_BUTTON_RIGHT,false)
	await tick_real(36)

func look_at_point(target: Vector3,reverse:=false) -> void:
	var delta: Vector3=(Plan.SPAWN+target-g.arm.global_position).normalized()
	if reverse:
		delta= -delta
	await turn(atan2(-delta.x,-delta.z),asin(delta.y))

func reach(where_local: Vector3) -> bool:
	for i in 1400:
		var delta: Vector3=Plan.SPAWN+where_local-g.pivot.position
		if delta.length()<.20:
			axis(JOY_AXIS_LEFT_X,0)
			axis(JOY_AXIS_LEFT_Y,0)
			await tick_real(12)
			return true
		aim_to(delta)
		await tick_real(1)
	check(false,"镜头测试走不到 "+str(where_local))
	return false

func ray(a: Vector3,b: Vector3) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b,g.arm.collision_mask)
	query.hit_back_faces=true
	var space: PhysicsDirectSpaceState3D=g.get_world_3d().direct_space_state
	return space.intersect_ray(query)

func sample_arm(label: String,report:=true) -> void:
	var a: Vector3=g.arm.global_position
	var b: Vector3=g.camera.global_position
	var length:=a.distance_to(b)
	check(is_finite(length) and length>.042 and length<=g.arm.spring_length+.002,"弹簧臂长度 "+label)
	check(absf(length-g.arm.get_hit_length())<.004,"位置与弹簧臂不一致 "+label)
	closest=minf(closest,length)
	farthest=maxf(farthest,length)
	samples+=1
	if length<g.arm.spring_length-.02:
		limited+=1
	# 从肩点向镜头和近裁剪面四角检查，坐标取实际视口。
	var v: Vector2=root.get_visible_rect().size
	var targets: Array=[b]
	for screen in [Vector2.ZERO,Vector2(v.x,0),v,Vector2(0,v.y)]:
		targets.append(g.camera.project_position(screen,g.camera.near))
	for endpoint in targets:
		var hit:=ray(a,endpoint)
		tested_rays+=1
		if not hit.is_empty():
			blocked_rays+=1
			check(false,"镜头线穿越实体 "+label+" @ "+str(hit.position-Plan.SPAWN))
	if report:
		print(label," · 支点 ",a-Plan.SPAWN,"，镜头 ",b-Plan.SPAWN,"，臂长 %.3f / %.3f，俯仰 %.2f°"%[length,g.arm.spring_length,rad_to_deg(g.pitch)])

func sight(label: String,local: Vector3) -> void:
	await look_at_point(local)
	sample_arm(label)
	var target:=Plan.SPAWN+local
	var view: Vector3=g.camera.global_position
	var projected: Vector2=g.camera.unproject_position(target)
	var offset:=projected.distance_to(root.get_visible_rect().get_center())
	var hit:=ray(view,target)
	check(not g.camera.is_position_behind(target) and offset<10.0,label+" 瞄准")
	check(hit.is_empty(),label+" 目标前实体遮挡 "+str(hit.get("position",Vector3.ZERO)-Plan.SPAWN))
	print(label," · 目标 ",local,"，投影偏心 %.2f 像素，物理视线通畅 "%offset,hit.is_empty())

func crosses_mesh(name: String) -> bool:
	var mi: MeshInstance3D=g.district.land.visible_items[name]
	var points:=mi.mesh.get_faces()
	var a:=mi.to_local(g.arm.global_position)
	var b:=mi.to_local(g.camera.global_position)
	for i in range(0,points.size(),3):
		if Geometry3D.segment_intersects_triangle(a,b,points[i],points[i+1],points[i+2])!=null:
			return true
	return false

func trough(name: String,target: Vector3) -> void:
	await look_at_point(target,true)
	sample_arm("贴槽 "+name)
	var clip:=crosses_mesh(name)
	print("竹槽网格实交 · ",name,"，肩至镜头穿越 ",clip)
	check(not clip,"镜头穿过可见竹片 "+name)

func survey() -> void:
	await enter()
	sample_arm("出生")
	if not await approach("16_cloudwell/story/00"):
		return
	await sight("断槽近看",Vector3(2.27,1.02,-10.71))
	await trough("bamboo_waterway",Vector3(2.27,.88,-9.1))
	operate("join")
	await tick_real(20)
	await trough("mended",Vector3(2.27,.72,-10.92))
	press(KEY_L)
	press(KEY_N)
	await tick_real(82)
	await trough("mended",Vector3(2.27,.72,-10.92))
	check(g.district.low and g.darkness==1,"低档夜间")
	press(KEY_L)
	press(KEY_N)
	if not await reach(Vector3(0,0,-11.7)):
		return
	await sight("井台望底",Vector3(0,-9.5,-59))
	if not await reach(Vector3(0,-11,-59)):
		return
	await sight("井底仰视",Vector3(16,123,-42))
	if not await reach(Plan.PLACES[4]):
		return
	for j in 10:
		button(MOUSE_BUTTON_WHEEL_DOWN,true)
	await tick_real(36)
	for p in [-.74,-.07,.51,1.23]:
		for j in 8:
			await turn(j*PI*.25,p)
			sample_arm("灶边 %d° / %.2f"%[j*45,p],false)
	for j in 17:
		button(MOUSE_BUTTON_WHEEL_UP,true)
	await tick_real(36)
	sample_arm("灶边近镜")
	check(g.arm.spring_length<.72 and limited>0,"缩放和碰撞收臂")

func test() -> void:
	before_visitor=fingerprint()
	await survey()
	check(before_visitor==fingerprint(),"访客卷不变")
	if is_instance_valid(g):
		await leave()
	print("镜头 · ",samples," 处，收臂 ",limited," 次，范围 %.3f 至 %.3f 米，%d 条物理探线，命中 %d"%[closest,farthest,tested_rays,blocked_rays])
	print("镜头几何 · 自动帧 ",frames,"，检查 ",checks,"，失败 ",errors,"。无窗口，未验证材质遮挡、人物接触和实际画面。")
	quit(1 if errors else 0)
