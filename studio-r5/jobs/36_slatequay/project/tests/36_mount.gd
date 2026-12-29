extends SceneTree

## 该用例在移除全部 demo 资源的副本运行。只装入本组可移植场景。
const ENTRY:="res://districts/glass_deep/36_slatequay/module.tscn"
const SPAWN:=Vector3(-8192,-228,-12288)
const MODULE_DIR:="res://districts/glass_deep/36_slatequay/"
var bad:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,text:String) -> void:
	if not ok:
		bad+=1
		print("独立挂载失配 ",text)

func _run() -> void:
	var packed:PackedScene=load(ENTRY)
	var host:=Node3D.new()
	# 小幅平移用于探测重复加偏移。模块自身始终在宿主原点下。
	host.position=Vector3(37.25,1.75,-13.625)
	root.add_child(host)
	var start_nodes:=get_node_count()
	var start_buses:=AudioServer.bus_count
	var game=packed.instantiate()
	game.set_focus(SPAWN)
	game.set_night(.76)
	game.set_low_detail(true)
	var anchor:=Marker3D.new()
	host.add_child(anchor)
	anchor.position=SPAWN+Vector3(.0,.86,-.17)
	game.bind_carry_hook(anchor)
	host.add_child(game)
	await physics_frame
	await physics_frame
	check(not DirAccess.dir_exists_absolute("res://demo"),"该用例须在无演示层的轻量副本运行")
	check(game.transform==Transform3D.IDENTITY,"本区根变换")
	check(game.get_node("Spawn").global_position==host.position+SPAWN,"只接受父节点一次平移")
	check(game.anchors()[0].position==SPAWN and game.floor_height(SPAWN)==SPAWN.y,"接口仍是岛内坐标")
	check(game.low_detail and is_equal_approx(game.night,.76) and game.view!=null,"挂载前设定")
	check(game.find_children("*","Camera3D",true,false).is_empty() and game.find_children("*","WorldEnvironment",true,false).is_empty(),"演示资源泄入")
	check(root.get_camera_3d()==null and start_buses==AudioServer.bus_count,"相机与声音所有权")
	check(not game.ground.opening.D36_41 and not game.ground.opening.D36_37,"初始关口")
	game.set_gate_open("D36_37",true)
	game.set_gate_open("D36_00",true)
	check(game.ground.opening.size()==2 and game.ground.opening.D36_37 and not game.ground.opening.D36_41,"只解除指定通口")
	var saved:Dictionary=game.snapshot()
	saved.stage=1
	saved.trail="D36_41"
	game.restore(saved)
	await process_frame
	check(game.view._shelf.visible and game.view._shelf.global_position.distance_to(anchor.global_position)<.002,"父变换下挂点跟随")
	check(game.snapshot()==saved,"快照回读")
	game.bind_carry_hook(null)
	game.queue_free()
	await process_frame
	await process_frame
	check(is_instance_valid(anchor) and anchor.get_parent()==host,"卸载保留宿主挂点")
	var again=packed.instantiate()
	host.add_child(again)
	await physics_frame
	check(again.stage==0 and not again.ground.opening.D36_37,"重新挂载默认独立关闭")
	again.restore(saved)
	check(again.stage==1 and again.trail=="D36_41" and not again.ground.opening.D36_37,"进度可复用，外口显式激活")
	check(not DirAccess.dir_exists_absolute("res://.slatequay36"),"模块自行访问档案")
	again.queue_free()
	anchor.queue_free()
	await process_frame
	await process_frame
	check(start_nodes==get_node_count() and start_buses==AudioServer.bus_count,"卸载残留")
	print("仅含 ",MODULE_DIR," 的工程挂载两次，卸载节点前后 ",start_nodes," / ",get_node_count(),"，总线 ",start_buses," / ",AudioServer.bus_count,"，独立挂载异常 ",bad)
	host.queue_free()
	await process_frame
	quit(0 if bad==0 else 1)
