extends SceneTree
## 仅在总控获排期、具备实际图形后端时采集真实显示帧。禁止把无窗口步进时间当帧率。
const Guest = preload("res://demo/21_guest.tscn")
const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
var app

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name()=="headless" or not "--r5-bench" in OS.get_cmdline_user_args():
		print("预留 GPU 长测。无窗口仅检查脚本可加载，不记帧率。")
		quit(0)
		return
	app=Guest.instantiate()
	app.test_mode=true
	root.add_child(app)
	app.set_physics_process(false)
	app.audio.quiet(true)
	app.hud.visible=false
	await physics_frame
	var backend:=RenderingServer.get_video_adapter_name()
	print("21_实绘计时  ",Engine.get_version_info().string,"  图形设备 ",backend,"  视窗 ",root.size)
	for low in [false,true]:
		app.low_detail(low)
		var times:=PackedFloat32Array()
		var at_max:=Vector3.ZERO
		var peak:=0.
		var nodes:Array=app.zone.SHORT.duplicate()
		var back:Array=app.zone.SHORT.slice(2)
		back.reverse()
		nodes.append_array(back)
		nodes.append_array(app.zone.COOK)
		nodes.append_array(app.zone.HIGH)
		nodes.append(Vector2(0.,0.))
		app.feet.position=Land.O
		var cursor:=1
		var last:=Time.get_ticks_usec()
		for frame in range(7320):
			var p:Vector3=app.feet.position
			var q:Vector2=nodes[cursor]-Vector2(p.x-Land.O.x,p.z)
			if q.length()<.02:cursor=(cursor+1)%nodes.size()
			else:
				app.yaw=lerp_angle(app.yaw,atan2(-q.x,-q.y),.087)
				app.pitch=.22+.09*cos(frame*.024)
				app.feet.position=app.zone.stride(p,Vector3(q.x,0,q.y).limit_length(.097),false)
				if app.feet.position==p:
					print("实绘路线受阻 ",p-Land.O)
					quit(1)
					return
			app.zone.set_focus(app.feet.position)
			app._camera(.016)
			if frame%900==0:app.daylight(0. if frame%1800==0 else 1.)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			if frame>=120:
				var ms:=float(now-last)*.001
				times.append(ms)
				if ms>peak:peak=ms;at_max=app.feet.position
			last=now
		times.sort()
		print("低档 ",low," 帧 ",times.size(),"  P50 %.3f P95 %.3f P99 %.3f 最慢 %.3f ms"%[times[3600],times[6840],times[7128],peak]," 最差岛内坐标 ",at_max," 静态内存 MiB ",OS.get_static_memory_usage()/1048576.," 显存 MiB ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.)
	app.queue_free()
	await process_frame
	quit(0)
