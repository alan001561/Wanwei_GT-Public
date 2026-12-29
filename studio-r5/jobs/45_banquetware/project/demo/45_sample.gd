extends RefCounted
## 给主控排期后使用。F8 只收当前视口的真实帧；绝不改动玩家位置、菜品阶段或光照。
var busy := false
var count := 0
var directory := ""
var sampling:=false
var survey_count:=0
var start_frame:=0
var last_usec:=0
var frame_ms:=PackedFloat32Array()
var start:Dictionary={}
var maxima:Dictionary={}
var slowest:Dictionary={}

func folder()->bool:
	if directory.is_empty():
		directory="res://.45_local/frames_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"/"
	return DirAccess.make_dir_recursive_absolute(directory)==OK

func _batches(g)->Dictionary:
	var tests:=0
	var bad:=0
	var s=g.yard.stream
	for rec in s.clusters.values():
		var mm:MultiMesh=rec[0].multimesh
		var j:=0
		for id in rec[1]:
			var real:=mm.get_instance_transform(j)
			var expected:Transform3D=s.bundled[id][1]
			if not real.is_equal_approx(expected):
				bad+=1
			tests+=1
			j+=1
	return {"count":tests,"different":bad}

func sample_frame(g):
	if not sampling or DisplayServer.get_name()=="headless":
		return
	var now:=Time.get_ticks_usec()
	if last_usec>0:
		var dt:float=(now-last_usec)/1000.
		frame_ms.append(dt)
		if slowest.is_empty() or dt>slowest.ms:
			slowest={"ms":dt,"frame":frame_ms.size(),"pose":metadata(g)}
	last_usec=now
	if frame_ms.size()%12==0:
		maxima.static_bytes=maxi(maxima.static_bytes,OS.get_static_memory_usage())
		maxima.video_bytes=maxi(maxima.video_bytes,int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))
		maxima.draw_calls=maxi(maxima.draw_calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if frame_ms.size()>=3600:
		toggle(g)

func toggle(g):
	if DisplayServer.get_name()=="headless" or busy or not g.capture_mode:
		return
	if not sampling:
		if not folder():
			g.hud.message("本组采样目录不可写")
			return
		start=metadata(g)
		start.batch=_batches(g)
		maxima={"static_bytes":0,"video_bytes":0,"draw_calls":0}
		slowest={}
		frame_ms.clear()
		start_frame=Engine.get_frames_drawn()
		last_usec=0
		sampling=true
		g.hud.message("已开始取样，F6 停止")
		return
	sampling=false
	var n:=frame_ms.size()
	var drawn:=Engine.get_frames_drawn()-start_frame
	if n<12 or drawn<12:
		g.hud.message("有效绘制帧不足，未记结果")
		return
	var sorted:=frame_ms.duplicate()
	sorted.sort()
	var row:={"start":start,"end":metadata(g),"end_batch":_batches(g),"drawn":drawn,
		"max_sampled":maxima,"p50_ms":sorted[n/2],"p95_ms":sorted[ceili(n*.95)-1],
		"p99_ms":sorted[ceili(n*.99)-1],"slowest":slowest,"interval_ms":Array(frame_ms),
		"scope":"逐帧回调的真实时钟间隔。每12帧抽取引擎计数，零值可能为驱动无数据。没有测量纯GPU耗时。"}
	var path:=directory+"45_timing_%03d.json"%survey_count
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		g.hud.message("取样文件写入失败")
		return
	file.store_string(JSON.stringify(row,"\t",true,true))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	survey_count+=1
	g.hud.message("已记录 %d 帧，P95 %.2f 毫秒"%[drawn,row.p95_ms] if ok else "取样写盘不完整")

func _v(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func metadata(g) -> Dictionary:
	var cam: Camera3D = g.eye
	var pose := cam.global_transform
	var sample := "行走"
	if g.inspect:
		sample = "凉透" if not g.service.hot() else ("入口后" if g.service.eaten else "出锅")
	return {"owner":"45_banquetware","kind":sample,"engine":Engine.get_version_info().string,
		"position":_v(pose.origin),"x":_v(pose.basis.x),"y":_v(pose.basis.y),"z":_v(pose.basis.z),
		"fov":cam.fov,"foot":_v(g.walker.position),"slot":_v(g.service.bowl.global_position),
		"rain":g.yard.rain,"dusk":g.yard.night,"reverse":g.reverse_light,"low":g.yard.low,
		"stage":g.service.stage,"seconds":g.service.age,"eaten":g.service.eaten,
		"actor":is_instance_valid(g.host_actor),"hands":is_instance_valid(g.host_hands),
		"hud":not g.hud.hidden_for_proof,"map":g.map_open,"detail":g.map_zoom,
		"course":g.service.index,"action":g.service.action,"guide":g.compass.goal(),
		"page":g.yard.stream.page_swaps,"rescues":g.rescues}

func capture(g):
	if busy or DisplayServer.get_name()=="headless" or not g.capture_mode:
		return
	if sampling:
		g.hud.message("先按 F6 结束帧时取样，再留影")
		return
	if g.camera_motion>0. or g.walker.velocity.length()>0.15 or not g.service.action.is_empty():
		g.hud.message("先停稳，等切镜结束再取样")
		return
	busy = true
	if not folder():
		g.hud.message("取样目录不可写")
		busy = false
		return
	await RenderingServer.frame_post_draw
	if not is_instance_valid(g):
		busy = false
		return
	var frame: Image = g.get_viewport().get_texture().get_image()
	if frame==null or frame.is_empty():
		g.hud.message("未读到图形帧，本次不记")
		busy = false
		return
	var entry := metadata(g)
	var name := directory+"45_%03d"%count
	entry.width = frame.get_width()
	entry.height = frame.get_height()
	entry.file = name.get_file()+".png"
	if frame.save_png(name+".png")!=OK:
		g.hud.message("图像写入失败")
		busy = false
		return
	var file := FileAccess.open(name+".json",FileAccess.WRITE)
	if file == null:
		g.hud.message("元数据写入失败，图像单独保留")
		busy = false
		return
	file.store_string(JSON.stringify(entry,"\t",true,true))
	file.close()
	count += 1
	busy = false
	print("45_CAPTURE | ",name," | ",entry.kind," | ",entry.position)
