extends RefCounted
## 从新档实际制作四味，给同机位检查保留工序前、中、后快照。
const Scene=preload("res://demo/26_walk.tscn")
const Surface=preload("res://districts/glass_deep/26_saltchime/26_surface.gd")
const Salt=preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
var world: Node3D
var demo: Node3D
var shots: Array=[]
var states:={}
var failed:=[]
var contacts:=0
var actor_available:=false

func check(ok: bool, issue: String) -> bool:
	if not ok:
		printerr("取景失败 · ",issue)
		failed.append(issue)
	return ok

func transact(op: String, i: int=0) -> void:
	var k: RefCounted=world.workshop
	var result: Dictionary=k.transact(op,i,k.s.serial+1)
	check(result.ok,op+" "+str(i)+" "+result.message)

func cook() -> void:
	world.restore(world.workshop.fresh())
	states["新旅"]=world.snapshot()
	transact("build")
	for i in 2:
		transact("draw")
		transact("boil",i)
		world.advance_time(12.)
		transact("lift")
		for fruit in 2:
			transact("pick",fruit)
			transact("pickle",i*2+fruit)
			transact("serve",i*2+fruit)
	check(world.workshop.s.sold==[1,1,1,1],"四盘未齐")
	for i in 9:
		transact("draw")
		transact("cut",i)
		transact("pour",i)
	states["积液"]=world.snapshot()
	world.advance_time(12.)
	states["蒸发"]=world.snapshot()
	world.advance_time(9.)
	states["结晶"]=world.snapshot()
	transact("rake")
	states["干池"]=world.snapshot()
	transact("cook",0)
	world.advance_time(1.)
	states["文火"]=world.snapshot()
	transact("turn")
	states["旺火"]=world.snapshot()
	for key in states: check(world.workshop.validate(states[key])=="","工序 "+key)

func setup(parent: Node) -> void:
	demo=Scene.instantiate()
	demo.test_mode=true
	demo.camera_override=true
	parent.add_child(demo)
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	world=demo.region
	demo.set_physics_process(false)
	demo.set_process(false)
	demo.active_input=false
	demo.hud.hide()
	demo.score.silence(true)
	world.set_process(false)
	actor_available=is_instance_valid(demo.player.actor)
	check(world.loaded and demo.installed,"演示未就绪")
	cook()
	var standard:=["新旅","干池","干池","干池","旺火","干池","干池","干池","干池","干池"]
	for i in world.layout.views.size():
		var v: Array=world.layout.views[i]
		shots.append([v[0],Surface.vec(v[1]),Surface.vec(v[2]),standard[i]])
	for phase in ["积液","蒸发","结晶"]:
		shots.append(["燕尾"+phase,shots[3][1],shots[3][2],phase])
	shots.append(["文火比照",shots[4][1],shots[4][2],"文火"])
	shots.append(["摆摊之前",shots[5][1],shots[5][2],"新旅"])
	shots.append(["近看盐花",Vector3(-7.81,.21,-9.54),Vector3(-8.17,-.17,-10.26),"结晶"])
	shots.append(["九池全貌",Vector3(-26.,24.,-1.8),Vector3(-19.,0.,-23.),"蒸发"])
	shots.append(["东口封缆",Vector3(2023.5,-58.21,-543.),Vector3(2038.,-56.41,-544.),"干池"])
	shots.append(["北口封缆",Vector3(672.,-58.21,-2023.5),Vector3(672.,-56.41,-2038.),"干池"])
	shots.append(["南口封缆",Vector3(672.,-70.21,2023.5),Vector3(672.,-68.41,2038.),"干池"])
	demo.camera_override=false
	demo.rig(.016,true)
	demo.camera_override=true
	var eye: Vector3=demo.camera.position-world.HOME
	shots.append(["初到盐渡",eye,eye-demo.camera.basis.z*4.7,"新旅"])
	if actor_available:
		for q in [Vector3.ZERO,Vector3(-7.,-.37,-11.),Vector3(11.,0.,-13.78),Vector3(0.,1.18,-112.),Vector3(0.,-12.,-112.)]:
			q.y=world.floor_height(world.HOME+q)-world.HOME.y
			var back:=Vector3(1.25,1.63,3.07)
			if q.x==11.: back=Vector3(.95,1.46,2.14)
			shots.append(["角色接地"+str(contacts),q+back,q+Vector3.UP*.82,"干池",q])
			contacts+=1

func set_view(i: int, low: bool, night: bool) -> void:
	var view: Array=shots[i]
	world.restore(states[view[3]])
	check(world.restore_fault.is_empty(),"机位读档 "+view[0])
	world.set_low_detail(low)
	world.set_night(1. if night else 0.)
	var p: Vector3=world.HOME+view[1]
	world.set_focus(p)
	demo.apply_lighting()
	demo.camera.position=p
	demo.camera.look_at(world.HOME+view[2],Vector3.UP)
	demo.camera.reset_physics_interpolation()
	if actor_available:
		demo.player.actor.visible=view.size()>4
		if view.size()>4:
			var foot: Vector3=world.HOME+view[4]
			check(not world.blocked(foot),"人物脚点 "+view[0])
			demo.player.feet_at(foot)
			demo.player.locomotion(0.,Vector3.ZERO,.1)
	check(world.inside(p) and world.inside(world.HOME+view[2]),"机位越界 "+view[0])

func close() -> void:
	demo.score.stop_streams()
	if demo.score.enabled: await demo.get_tree().create_timer(.17).timeout
	demo.score.shutdown()
	demo.queue_free()
