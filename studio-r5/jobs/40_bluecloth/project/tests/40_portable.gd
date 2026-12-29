extends SceneTree
## 供最小宿主复测。故意不装进演示端、音频、外部场景或自动加载。
const Zone=preload("res://districts/glass_deep/40_bluecloth/module.tscn")
const BASE:=Vector3(8192,-228,-12288)
var problems:=PackedStringArray()

func _initialize() -> void:
	call_deferred("_go")

func _check(pass_:bool,tag:String) -> void:
	if not pass_:problems.append(tag)

func _go() -> void:
	var wrapper:=Node3D.new()
	# 任意非零平移，只用于检验公开接口与场景变换相互独立。
	wrapper.position=Vector3(31.625,-3.5,-14.125)
	root.add_child(wrapper)
	var first=Zone.instantiate()
	first.set_low_detail(true)
	first.set_night(.29)
	first.set_focus(BASE+Vector3(0,0,-5))
	first.set_gate_open("D39_40",true)
	first.set_gate_open("无效口",true)
	wrapper.add_child(first)
	first.set_process(false)
	await physics_frame
	await physics_frame
	var where:=BASE+Vector3(-4.03,0.,-5.)
	_check(first.anchors()[0].position==BASE and first.get_node("Spawn").global_position==wrapper.position+BASE,"岛内位置随宿主平移错误")
	_check(first.floor_height(where)==BASE.y and not first.blocked(where),"未保持岛内查询")
	_check(first.floor_data.gate_shapes.D39_40.disabled and not first.floor_data.gate_shapes.D40_45.disabled,"宿主预启边口")
	_check(first.low_detail and not first.town.trim.visible and not first.basin.carving.visible and first.lit_count<=3,"接树前设置轻量档")
	_check(first.focus==Vector3(0,0,-5) and is_equal_approx(first.life.state.night,.29),"接树前设置焦点和夜色")
	_check(first.use_near(where).get("id","")=="furl","独立模块原地交互")
	var snapshot:Dictionary=first.snapshot()
	_check(snapshot.stage==1,"独立模块快照")
	var first_wick:Material=first.works.lamplight[0][0]
	first.queue_free()
	await process_frame
	await process_frame
	var second=Zone.instantiate()
	second.restore(snapshot)
	wrapper.add_child(second)
	second.set_process(false)
	await physics_frame
	_check(second.life.state.stage==1 and second.cloth[0]==0.,"接树前恢复进度")
	_check(not second.low_detail and not second.floor_data.opened.D39_40 and not second.floor_data.opened.D40_45,"宿主开口和画质不得随档继承")
	_check(second.works.lamplight[0][0]!=first_wick,"动态材质跨实例串用")
	_check(second.find_children("*","Camera3D",true,false).is_empty() and second.find_children("*","WorldEnvironment",true,false).is_empty(),"模块污染宿主镜头环境")
	var isolated:=not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://demo"))
	if OS.get_cmdline_user_args().has("--minimal40"):_check(isolated,"测试副本仍有演示层")
	print("40 独立模块 无演示目录 ",isolated," 先配置后接树，移除重建，宿主平移与存档恢复，缺陷 ",problems)
	wrapper.queue_free()
	await process_frame
	quit(0 if problems.is_empty() else 1)
