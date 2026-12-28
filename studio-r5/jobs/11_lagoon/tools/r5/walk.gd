extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/11_lagoon/module.tscn")
const Module := preload("res://districts/glass_tide/modules/11_lagoon/lagoon_module.gd")
const Garden := preload("res://districts/glass_tide/modules/11_lagoon/festival/landmark.gd")
const U := Vector3.UP
var bay: Module
var garden: Garden
var actor := CharacterBody3D.new()
var findings := {}
var lengths := {}
var worst := 0.0
var section_errors := {}
var frames := 0

func _initialize() -> void:
	start.call_deferred()

func start() -> void:
	bay = Scene.instantiate()
	garden = Garden.new()
	root.add_child(bay)
	root.add_child(garden)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.45
	var body := CollisionShape3D.new()
	body.shape = capsule
	body.position.y = 0.9
	actor.add_child(body)
	actor.floor_snap_length = 0.25
	root.add_child(actor)
	await physics_frame
	await physics_frame
	var routes: Array = Module.PATHS.data.routes
	bay.set_tide(0.45)
	var loop := PackedVector3Array()
	for j in [1,2]:
		for p in routes[j].points:
			loop.push_back(bay._point(p))
	await travel("根林去回",loop)
	loop.reverse()
	bay.set_night(1.0)
	bay.set_low_detail(true)
	await travel("反向夜返",loop)
	var home_path := PackedVector3Array()
	for p in routes[0].points:
		home_path.push_back(bay._point(p))
	bay.set_tide(-0.35)
	await travel("回家环线",home_path)
	var gate := garden.trail()
	gate.insert(0,Vector3(-469,1.7,9991.5))
	await travel("甜汤溪谷入口至亭心",gate,true)
	gate.reverse()
	await travel("原亭折返",gate,true)
	var result := {"实际物理步":frames,"路径长米":lengths,"最大离地误差米":worst,"分段最高误差":section_errors,"失败":findings}
	var file := FileAccess.open("res://walk.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t"))
	file.close()
	print("WALK_DONE ",JSON.stringify(result))
	quit(0 if findings.is_empty() or OS.get_cmdline_user_args()[0]=="Before" else 1)

func travel(label: String, path: PackedVector3Array, festival := false) -> void:
	actor.position = path[0]+U*0.012
	actor.velocity = Vector3.ZERO
	var total := 0.0
	await physics_frame
	for j in range(1,path.size()):
		var target := path[j]
		var budget := ceili(path[j-1].distance_to(target)*16)+12
		while (target-actor.position).slide(U).length()>0.024:
			await physics_frame
			var old := actor.position
			var remaining := (target-old).slide(U)
			actor.velocity = remaining.limit_length(5.0/60.0)*60.0-U*2
			actor.move_and_slide()
			total += old.distance_to(actor.position)
			frames += 1
			budget -= 1
			var floor_y := bay.floor_height(actor.position)
			if festival:
				floor_y = maxf(floor_y,garden.floor_height(actor.position))
			var err := absf(actor.position.y-floor_y)
			worst = maxf(worst,err)
			if not section_errors.has(label) or err>section_errors[label].delta:
				section_errors[label] = {"delta":err,"pos":str(actor.position)}
			if budget<0 or err>0.045 or not actor.is_on_floor():
				findings[label] = {"位置":str(actor.position),"目标":str(target),"余步":budget,"误差":err,"在地面":actor.is_on_floor()}
				return
	lengths[label] = total
