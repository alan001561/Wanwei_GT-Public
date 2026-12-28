extends SceneTree
## 只留给总控在有排期的可写验收副本执行。拒绝在定版根、无显示驱动或未明确指定时写出。
const Views=preload("24_views.gd")
const Walk=Views.Walk
var game:Walk
var out_dir:=""
var shots:=0

func _initialize() -> void: call_deferred("_capture")

func _finish(code:int) -> void:
	if is_instance_valid(game):
		game.zone.sound.cut()
		game.queue_free()
		await process_frame
		await process_frame
	quit(code)

func _capture() -> void:
	var flags:=OS.get_cmdline_user_args()
	var parent:=ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	if not flags.has("--24-master-capture") or DisplayServer.get_name()=="headless" or FileAccess.file_exists(parent.path_join("ready.json")):
		printerr("需要总控在有排期的图形验收副本执行，不得在定版内出图。")
		quit(2)
		return
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":
		printerr("请使用 Compatibility 图形后端")
		quit(2)
		return
	out_dir=parent.path_join(".scratch/frames/24_%d_%d"%[int(Time.get_unix_time_from_system()),OS.get_process_id()])
	if DirAccess.dir_exists_absolute(out_dir) or DirAccess.make_dir_recursive_absolute(out_dir)!=OK:
		quit(3)
		return
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	game.review_only=true
	root.add_child(game)
	game.set_physics_process(false)
	game.zone.set_physics_process(false)
	game.zone.sound.quiet(true)
	game.hud.visible=false
	await physics_frame
	await physics_frame
	if game.slot!=null or game.loaded:
		printerr("验收不能带试玩档")
		await _finish(3)
		return
	var baseline:=game.zone.snapshot()
	var log:=PackedStringArray(["机位,光档,文件,像素宽,像素高,字节,sha256,相机X,相机Y,相机Z,靶X,靶Y,靶Z,帧间隔中位毫秒,帧间隔P95毫秒"])
	for i in Views.NAMES.size():
		Views.stage(game,i,baseline)
		for mode in Views.MODES.size():
			var target:=Views.set_view(game,i,mode)
			if game.motor.recovery_count or not game.camera.is_position_in_frustum(target):
				printerr("机位被意外恢复或目标不在视锥 ",Views.NAMES[i])
				await _finish(1)
				return
			for warm in 12: await RenderingServer.frame_post_draw
			var sample:=PackedFloat64Array()
			var last:=Time.get_ticks_usec()
			for frame in (360 if flags.has("--24-long") else 24):
				await RenderingServer.frame_post_draw
				var stamp:=Time.get_ticks_usec()
				sample.append((stamp-last)*.001)
				last=stamp
			sample.sort()
			var photo:=root.get_texture().get_image()
			var name_:="24_%02d_%s.png"%[i,Views.MODES[mode][0]]
			var file:=out_dir.path_join(name_)
			if photo==null or photo.is_empty() or photo.get_width()<640 or photo.save_png(file)!=OK:
				printerr("未取得有效读回 ",name_)
				await _finish(1)
				return
			var cam:=game.camera.global_position
			var bytes:=FileAccess.open(file,FileAccess.READ).get_length()
			log.append("%s,%s,%s,%d,%d,%d,%s,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f"%[Views.NAMES[i],Views.MODES[mode][0],name_,photo.get_width(),photo.get_height(),bytes,FileAccess.get_sha256(file),cam.x,cam.y,cam.z,target.x,target.y,target.z,sample[sample.size()/2],sample[ceili(sample.size()*.95)-1]])
			shots+=1
			print("读回  ",Views.NAMES[i],"  ",name_)
	var index:=FileAccess.open(out_dir.path_join("24_frames.csv"),FileAccess.WRITE)
	if index==null:
		await _finish(1)
		return
	index.store_string("\n".join(log)+"\n")
	index.close()
	print("实际图形读回 ",shots," 张  目录 ",out_dir.get_file(),"  帧间隔含显示同步，不是纯 GPU 计时。外接角色和画质仍需人工复核。")
	await _finish(0)
