extends RefCounted
## 无窗口取景核验与真绘用同一组站位、焦点和球扫参数。只接受演示场景及其自身碰撞世界。
const RIG = preload("res://demo/20_camera.gd")
var demo
var area
var crown: Vector3
var flower: Vector3
var space: PhysicsDirectSpaceState3D
var plans := []
var turns := 0
var clips := 0
var pierced := 0
var shortest := INF
var worst := {}

func setup(scene) -> void:
	demo = scene
	area = demo.area
	space = demo.get_world_3d().direct_space_state
	crown = area.island(area.index.landmarks[0].position)
	flower = area.sites["20_saffron_harvest"].position
	# 小数为弧度。这里的偏转以观察位置不变为前提，只调整朝向。
	plans = [
		{"id":"arrival","feet":area.ORIGIN,"target":crown,"preset":demo.cam.transform},
		{"id":"far","feet":area.island([-8,0,30]),"target":crown,"watch":true},
		{"id":"return","feet":area.get_node("Return").position,"target":crown,"watch":true},
		{"id":"near","feet":area.sites["20_saffron_harvest"].stand,"target":flower,"length":1.92,"pitch":-.316,"bias":.044},
		{"id":"roof","feet":area.sites["20_saffron_dry_1"].stand,"target":area.sites["20_saffron_dry_1"].position,"length":3.14,"pitch":-.24,"bias":.046},
		{"id":"dyer","feet":area.sites["20_saffron_story_9"].stand,"target":area.sites["20_saffron_story_9"].position,"length":2.75,"pitch":-.22,"bias":.043},
		{"id":"feast","feet":area.sites["20_saffron_taste"].stand,"target":area.sites["20_saffron_taste"].position,"length":2.67,"pitch":-.286,"bias":.067},
		{"id":"whorl","feet":area.island(area.index.junctions.water),"target":area.island(area.index.junctions.water)+Vector3(-8.12,2.9,0),"length":3.71,"pitch":-.197,"bias":.3},
		{"id":"salt","feet":area.island(area.index.junctions.salt),"target":area.island(area.index.junctions.salt)+Vector3(8.1,3.74,0),"length":3.65,"pitch":-.22,"bias":.35},
		{"id":"wind","feet":area.island(area.index.junctions.west),"target":area.island(area.index.junctions.west)+Vector3(0,4.52,-8.6),"length":4.47,"pitch":-.23,"bias":.36}
	]
	_scan()
	plans.append(worst)

func _scan() -> void:
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1|8
	ray.hit_back_faces = true
	for h in area.index.houses:
		var rig = RIG.new()
		for i in 64:
			var feet: Vector3 = area.island(h.center).lerp(area.island(h.outer),i/63.0)
			rig.yaw = i*TAU/32.0
			rig.pitch = -.31+.19*sin(i*.37)
			var transform: Transform3D = rig.sample(space,feet,1.0/60.0)
			ray.from = rig.pivot
			ray.to = transform.origin
			turns += 1
			if rig.clipped:
				clips += 1
			if not transform.origin.is_finite() or rig.arm<=.001 or not space.intersect_ray(ray).is_empty():
				pierced += 1
			if rig.arm<shortest:
				shortest = rig.arm
				worst = {"id":"corner","shop":h.id,"frame":i,"feet":feet,"target":rig.pivot,"preset":transform}

func camera(plan: Dictionary) -> Transform3D:
	if plan.has("preset"):
		return plan.preset
	var rig = RIG.new()
	if plan.get("watch",false):
		rig.watch(plan.feet,plan.target,true)
		return rig.sample(space,plan.feet,1/60.0,true)
	var axis: Vector3 = plan.target-plan.feet
	rig.yaw = atan2(-axis.x,-axis.z)
	rig.pitch = plan.pitch
	rig.distance = plan.length
	var frame: Transform3D = rig.sample(space,plan.feet,1/60.0,true)
	frame.basis = frame.basis*Basis(Vector3.RIGHT,float(plan.bias))
	return frame

func compose(plan: Dictionary,low: bool,dark: float) -> void:
	demo.clear_input()
	demo.feet.position = plan.feet
	area.set_focus(plan.feet)
	demo.lite = low
	area.set_low_detail(low)
	demo.night = dark
	area.set_night(dark)
	demo.lights.update(plan.feet,dark,low)
	demo.cam.transform = camera(plan)
	demo.refresh()

func occluder(target: Vector3) -> String:
	# 也检测没有物理碰撞的布帘、飞檐等。此处只检查基准三角面，不声称测出着色器位移后的遮挡。
	var eye: Vector3 = demo.cam.global_position
	for key in area._visual:
		var ob: MeshInstance3D = area._visual[key]
		var name: String = area.index.groups[key].name
		if name in ["20_saffron_wind_crown","20_saffron_dial"] or not ob.visible:
			continue
		var a := ob.to_local(eye)
		var b := ob.to_local(target)
		if ob.get_aabb().intersects_segment(a,b)==null:
			continue
		var faces := ob.mesh.get_faces()
		for k in range(0,faces.size(),3):
			if Geometry3D.segment_intersects_triangle(a,b,faces[k],faces[k+1],faces[k+2])!=null:
				return name
	return ""
