extends RefCounted
## 门槛的独立定位用例与从出生点连续走完全程的主线分开记。
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
var bot
var land
var rider
var guest
var checked: Array=[]
var story_count:=0
var flights:=0
var camera_checks:=0
var compressed:=0
var scene_before: Dictionary={}
var failed:=""
var animation_lag:=0
var min_distance:=1000.0

func _fail(msg: String) -> bool:
	failed=msg+"，"+str(bot.where())
	print("✘ ",failed)
	return false

func _ray(a:Vector3,b:Vector3,mask:int) -> Dictionary:
	var req:=PhysicsRayQueryParameters3D.create(a+land.START,b+land.START,mask)
	req.hit_back_faces=true
	return rider.get_world_3d().direct_space_state.intersect_ray(req)

func spin() -> bool:
	var at:Vector3=bot.where()
	for j in 19:
		bot.aim(.361*j,-.173+.37*sin(1.17*j))
		bot.idle(4)
		var cam:Vector3=rider.eye.global_position-land.START
		var eye:Vector3=at+Vector3.UP*rider.eye_height
		camera_checks+=1
		if rider.last_camera_hit: compressed+=1
		min_distance=minf(min_distance,rider.camera_distance)
		var hit:=_ray(eye,cam,15)
		if not hit.is_empty() and hit.position.distance_to(eye+land.START)>.069:
			return _fail("转镜遮挡射线穿过实体 "+str(hit.position-land.START))
	return true

func run(replay) -> bool:
	bot=replay
	guest=bot.guest
	land=bot.land
	rider=bot.rider
	scene_before=land.snapshot()
	land.restore(guest.empty)
	for d in land.doors.values():
		var n:=Vector3.BACK.rotated(Vector3.UP,d.angle)
		var base: Vector3=d.base
		var front:=base+n*2.064
		var rear:=base-n*2.263
		var key:String=d.id
		rider.teleport_pose(front+land.START,d.angle,-.137)
		bot.idle(3)
		if land.blocked(rider.position):return _fail(key+" 门外定位阻挡")
		if not land.blocked(base+land.START):return _fail(key+" 闭门未挡")
		# 中缝留有 16 毫米合扇余隙，逐片命中约半扇宽处。
		for sign37 in [-1,1]:
			var sample:=Vector3(.702*sign37,1,0).rotated(Vector3.UP,d.angle)
			if _ray(front+sample,rear+sample,4).is_empty():return _fail(key+" 闭门物理缺失")
		if not bot.do_at("door"):return _fail(key+" 无法推开")
		if land.blocked(base+land.START) or not _ray(front+Vector3.UP,rear+Vector3.UP,4).is_empty():
			return _fail(key+" 打开后仍有残留碰撞")
		for j in 2:
			var pivot:Node3D=d.pivots[j]
			var real:Vector3=d.bodies[j].global_transform*Vector3(.781,1.542,0)-land.START
			var nominal:Vector3=land.walk.moving[key][1][j][0]
			if real.distance_to(nominal)>.002:animation_lag+=1
			if absf(pivot.position.y)>.0001:return _fail(key+" 枢轴不接地")
		if not bot.go(rear):return _fail(key+" 正进失败")
		if not spin():return false
		if key.ends_with("_0_front"):
			var no:=key.split("_")[3].to_int()
			var note:Dictionary={}
			for mark in land.district.marks:
				if mark.id=="37_carvedbeam_note_"+str(no):note=mark
			if note.is_empty():return _fail("留物缺少对应记录 "+key)
			var q:=Walk.vec(note.p)
			q.y=0
			q.x+=1.437
			if not bot.go(q) or not bot.do_at("story"):return _fail("无法读取 "+note.title)
			var count:int=land.seen.size()
			if not bot.do_at("story") or land.seen.size()!=count:return _fail("旧物重复计数")
			story_count+=1
			if not bot.go(rear):return false
		if not bot.go(front,true):return _fail(key+" 倒退过门失败")
		if not spin():return false
		if not bot.do_at("door") or not land.blocked(land.START+base):return _fail(key+" 回掩未恢复")
		checked.append(key)
	print("  门扇正进倒退 ",checked.size()," 处，旧物 ",story_count," 个，转镜 ",camera_checks," 次，收镜 ",compressed," 次")
	for idx in [3,4,5]:
		var h:Array=land.district.houses[idx]
		var p:=Vector3(h[1],0,h[2])
		var points:=[p+Vector3(0,0,6.444),p+Vector3(5.8,0,6.444),p+Vector3(5.8,4.2,-5.443),
			p+Vector3(2.5,4.2,-5.443),p+Vector3(2.5,8.4,6.485),p+Vector3(0,8.4,6.485),p+Vector3(0,8.4,2.132)]
		rider.teleport_pose(points.front()+land.START,0.0,-.1)
		if not bot.chain(points):return _fail(h[0]+" 无法上楼")
		flights+=2
		if not spin():return false
		points.reverse()
		if not bot.chain(points,true):return _fail(h[0]+" 无法倒退下楼")
	print("  三层楼实走 ",flights," 段折梯，最低镜距 %.3f 米，门枢碰撞超差 %d"%[min_distance,animation_lag])
	var ok:bool=checked.size()==19 and story_count==12 and land.seen.size()==12 and flights==6 and animation_lag==0
	land.restore(scene_before)
	rider.teleport_pose(land.START,0,-.14)
	return ok

func result() -> Dictionary:
	return {"doors":checked,"stories":story_count,"flights":flights,"camera_rays":camera_checks,
		"pull_ins":compressed,"minimum_distance":min_distance,"pivot_mismatch":animation_lag,"error":failed}
