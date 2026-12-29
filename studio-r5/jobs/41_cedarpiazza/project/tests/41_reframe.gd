extends SceneTree
# 无窗口模式只复核相机变换，绝不读帧。总控取得图形排期后每个进程最多复拍一张。
const Views=preload("41_views.gd")
var game
var pose:=-1
var weather:=-1
var low:=false
var capture:=false

func _initialize() -> void:
	call_deferred("_run")

func _request() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg=="--scheduled41":capture=true
		elif arg=="--low41":low=true
		elif arg.begins_with("--pose41=") and arg.trim_prefix("--pose41=").is_valid_int():pose=int(arg.trim_prefix("--pose41="))
		elif arg.begins_with("--weather41=") and arg.trim_prefix("--weather41=").is_valid_int():weather=int(arg.trim_prefix("--weather41="))
		elif arg!="--guest":return false
	if not "--guest" in OS.get_cmdline_user_args():return false
	if not capture:return DisplayServer.get_name()=="headless"
	return DisplayServer.get_name()!="headless" and pose>=0 and pose<Views.CASES.size() and weather>=0 and weather<6

func _place(id: int, detail: bool) -> bool:
	var pawn=game.pawn
	var city=game.city
	var lens: Camera3D=pawn.lens
	pawn.position=city.ORIGIN
	pawn.view_update(0.,true)
	var row: Array=Views.CASES[id]
	var f:=Views.frame(game,row)
	if f.is_empty():return false
	pawn.position=f.foot
	city.set_low_detail(detail)
	game.get_node("Sun").shadow_enabled=not detail
	city.set_focus(f.foot)
	lens.global_transform=Transform3D(f.basis,f.eye)
	if not lens.current or lens.global_position.distance_to(f.eye)>.002 or not lens.is_position_in_frustum(f.aim):return false
	print("复拍位 ",id," ",row[0],"  ",("低档" if detail else "近景"),"  眼位 ",f.eye,"  朝向 ",-f.basis.z)
	return true

func _run() -> void:
	if not _request():
		print("复拍参数不符。无窗口只允许访客校核机位，图形复拍须获排期并指定单一机位和天色。")
		quit(2)
		return
	if not capture:root.size=Vector2i(1280,720)
	var entry: PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
	game=entry.instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	game.set_process_input(false)
	game.city.set_process(false)
	game.city.view.set_process(false)
	game.city.view.wheel.rotation.x=0
	game.guide.visible=false
	await physics_frame
	await process_frame
	if not game.booted or not game.guest or game.city.journey.step!=0 or absf(root.get_visible_rect().size.aspect()-16.0/9.0)>.003:
		print("复拍需要新访客入口与 16 比 9 的视口。")
		quit(3)
		return
	if not capture:
		var count:=0
		for detail in [false,true]:
			for id in Views.CASES.size():
				if not _place(id,detail):
					quit(4)
					return
				var at: Transform3D=game.pawn.lens.global_transform
				for setting in game.SUN.size():
					game.set_weather(setting)
					if game.weather!=setting or game.pawn.lens.global_transform!=at:
						quit(5)
						return
					count+=1
		print("41_FRAME_PLAN_OK  机位与天色参数 ",count,"  无窗口，未渲染或保存图片")
		await game.stop_scene()
		quit(0)
		return
	if not _place(pose,low) or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		quit(6)
		return
	game.set_weather(weather)
	for i in 5:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty() or image.get_width()<960:
		quit(7)
		return
	var folder:String=game.Stay.workspace().path_join("scratch/41_frames")
	var stem:="41_%02d_%s_%s_%s.png"%[pose,game.SUN[weather][0],"低档" if low else "近景",OS.get_process_id()]
	var path:=folder.path_join(stem)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK or FileAccess.file_exists(path) or image.save_png(path)!=OK:
		quit(8)
		return
	print("41_FRAME_SAVED  scratch/41_frames/",stem,"  像素 ",image.get_size())
	await game.stop_scene()
	quit()
