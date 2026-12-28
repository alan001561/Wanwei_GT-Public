extends SceneTree

## 仅总控错峰在测试副本使用。无图形设备或没有明确请求时，不写出图片。
const Cameras := preload("views.gd")
const Demo := preload("res://demo/lagoon_demo.tscn")
const Controller := preload("res://demo/lagoon_demo.gd")

func _initialize() -> void:
	take.call_deferred()

func take() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or not FileAccess.file_exists("res://probe.gd"):
		printerr("需要总控的图形测试副本")
		quit(2)
		return
	if args.size()!=6 or args[0]!="R5_MASTER_VIEW" or not Cameras.SHOTS.has(args[1]) or not args[2] in ["-0.35","0","0.45"] or not args[3] in ["0","1"] or not args[4] in ["0","1"] or not args[5] in ["1280","640"]:
		printerr("参数：R5_MASTER_VIEW 镜名 潮位 夜间 低档 画宽")
		quit(2)
		return
	var target := "res://%s_%s_%s_%s_%s.png"%[args[1],args[2],args[3],args[4],args[5]]
	if FileAccess.file_exists(target):
		printerr("该镜已有证据，请新建验证副本")
		quit(2)
		return
	var view := SubViewport.new()
	view.size = Vector2i(args[5].to_int(),args[5].to_int()*9/16)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var demo: Controller = Demo.instantiate()
	view.add_child(demo)
	demo.process_mode = Node.PROCESS_MODE_DISABLED
	demo.status_label.get_parent().visible = false
	demo.night_amount = args[3].to_float()
	demo._apply_sky()
	demo.lagoon.set_low_detail(args[4]=="1")
	demo.lagoon.set_tide(args[2].to_float())
	var shot: Array = Cameras.SHOTS[args[1]]
	demo.camera.position = shot[0]
	demo.camera.look_at(shot[1])
	demo.camera.make_current()
	demo.lagoon.set_focus(shot[0])
	for _i in 4:
		await RenderingServer.frame_post_draw
	var frame := view.get_texture().get_image()
	if frame==null or frame.is_empty() or frame.get_size()!=view.size or frame.save_png(target)!=OK:
		printerr("采集失败")
		quit(1)
		return
	print("实绘 ",target," ",shot)
	quit(0)
