extends SceneTree

const SCENE=preload("res://districts/glass_deep/17_glassvine/module.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var d=SCENE.instantiate()
	root.add_child(d)
	if not d.get("prepared"):
		printerr("本区未能实例化")
		quit(1)
		return
	await physics_frame
	await physics_frame
	var start:Vector3=d.get_node("Spawn").position
	print("出生地坪 ",d.floor_height(start)," 受阻 ",d.blocked(start)," 锚点 ",d.anchors().size())
	print("网格引用 ",d.meshes.size()," 地坪三角 ",d.walk.points.size()/3," 实墙 ",d.walk.boxes.size())
	print("着色器参数 ",d.material17.shader.get_shader_uniform_list().map(func(p):return p.name))
	var okay:bool=not d.blocked(start) and d.floor_height(start)==-228
	for mode in [true,false]:
		d.set_low_detail(mode)
		d.set_night(1. if mode else 0.)
		for n in 5:await physics_frame
		okay=okay and d.floor_height(start)==-228
		print("低配 ",mode," 桥面取高 ",d.floor_height(start+Vector3(0,0,-20))," 下层 ",d.floor_height(start+Vector3(0,-13.5,-20)))
	d.queue_free()
	await process_frame
	if okay:print("17_LEAN_OK")
	quit(0 if okay else 1)
