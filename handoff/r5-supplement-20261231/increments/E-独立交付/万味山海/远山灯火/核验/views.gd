extends SceneTree
var game
var output := OS.get_environment("RIDGE_EVIDENCE").replace("\\","/")
var method := OS.get_environment("RIDGE_MODE")
var records := []

func _initialize()->void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").begins_with(OS.get_environment("RIDGE_HOME").replace("\\","/")+"/"):
		print("FAIL: isolated renderer");quit(2);return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,true)
	root.set_disable_input(true)
	_main.call_deferred()

func _aim(p:Vector3,target:Vector3)->void:
	var dir:=(target-p).normalized()
	game._place(p,game.VIEW,atan2(-dir.x,-dir.z),asin(dir.y))

func _set_camera(tag:String,t:=0.)->void:
	var id:=tag.get_slice("-",0)
	match id:
		"pass":_aim(Vector3(-156,6.1,58),Vector3(-200,12,3))
		"shore":_aim(Vector3(-126,2.7,52),Vector3(-152,5,7))
		"bay":_aim(Vector3(-118,4,53),Vector3(-146,8,106))
		"deck":game._place(Vector3(-91,1.25,64),game.WALK,1.49,-.18)
		"right":game._place(Vector3(-90.9,1.25,60.3),game.WALK,.54,-.26)
		"aerial":_aim(Vector3(-82,48,112),Vector3(-131,3,50))
		"tower":_aim(Vector3(-88,18,57),Vector3(-199,13,0))
		"village":_aim(Vector3(-213,19,42),Vector3(-295,18,-29))
		"west":_aim(Vector3(-265,6,55),Vector3(-575,32,20))
		"east":_aim(Vector3(-390,9,0),Vector3(-16,34,42))
		"high":_aim(Vector3(-182,179,238),Vector3(-207,12,-80))
		"channel":_aim(Vector3(-525,8,-99),Vector3(-233,21,70))
		"blue":_aim(Vector3(-4100,6,-850),Vector3(-10240,400,0))
		"crossing":_aim(Vector3(-620,6,-139).lerp(Vector3(-165,6,61),t),Vector3(-120,17,18))
		"orbit":_aim(Vector3(-207+120*cos(.02+t*1.58),12.+19.*t,4.+120*sin(.02+t*1.58)),Vector3(-207,16,4))
		"walk":game._place(Vector3(-66-25*t,lerpf(2.4,1.25,t),64),game.WALK,lerpf(PI/2,1.13,t),-.066)
		"vista":_aim(Vector3(-137,43,106),Vector3(-203,17,5))
		"hill":_aim(Vector3(726,198,-725),Vector3(-60,34,59))
		"long":_aim(Vector3(-1000,18,-267),Vector3(-100,46,33))
		_:game.home()
	game._update_camera(1.)

func _main()->void:
	seed(91837)
	set_meta("voyage_test_save","user://journey_test_ridge.cfg")
	game=preload("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.get_node("Overlay/Chart").hide()
	await process_frame
	await process_frame
	if not game.automated or not game.soundings.active or game.save_path!="user://journey_test_ridge.cfg":
		print("FAIL: isolation");quit(3);return
	var list:=OS.get_cmdline_user_args()
	if list.is_empty():list=PackedStringArray(["gate","pass","pass-night","deck-dusk","aerial","right","gate-night","west","village","channel","gate-fog","pass-low","gate-rain"])
	for tag:String in list:
		game.site=0;game.phase=0
		game.low=tag.contains("low");game.island.set_low_detail(game.low);game.neighbors.refresh()
		var idx:=0
		for word:String in ["dusk","night","fog","rain"]:
			if tag.contains(word):idx=["day","dusk","night","fog","rain"].find(word)
		_set_camera(tag)
		game._apply_sky(idx);game._update_camera(1.)
		var watch=game.island.get_module_by_id("03")._watch
		if "-peak" in tag or "-cross" in tag or "-back" in tag:
			var origin:Vector3=watch.LIGHT;var dest:Vector3=game.eye.global_position-origin
			var angle:=atan2(dest.z,dest.x)+(PI/2. if "-cross" in tag else PI if "-back" in tag else 0.)
			watch.set_process(false);watch.elapsed=fposmod(angle-2.64,TAU)*18./TAU;watch._rotate_light()
			print("PHASE ",tag," ",watch.elapsed)
		var snapshot:Transform3D=game.eye.global_transform
		for i in (48 if method=="perf" else 14):await RenderingServer.frame_post_draw
		var rec:={"name":tag,"view":str(game.eye.global_transform),"weather":game.weather,"low":game.low,"fov":game.eye.fov,"tower":str(game.eye.unproject_position(Vector3(-207,24.18,4))),"lens_behind":game.eye.is_position_behind(Vector3(-207,24.18,4)),"method":RenderingServer.get_current_rendering_method(),"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"tris":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))}
		if method=="perf":
			var samples:=PackedFloat64Array();var last:=Time.get_ticks_usec()
			for frame in 160:
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec();samples.append((now-last)/1000.);last=now
			rec["times"]=Array(samples);samples.sort();rec["p50"]=samples[79];rec["p95"]=samples[151]
			print("TIMING ",tag," ",rec.p50," ",rec.p95)
		elif method=="sweep":
			for i in 144:
				_set_camera(tag,float(i)/143.)
				await RenderingServer.frame_post_draw
				if not _save(tag+"_%03d"%i,true):quit(4);return
		else:
			if not game.eye.global_transform.is_equal_approx(snapshot) or not _save(tag,false):quit(5);return
		print(tag," ",rec.draws," draws ",rec.tris," primitives")
		records.append(rec)
		var f:=FileAccess.open(output.path_join("views.json"),FileAccess.WRITE);f.store_string(JSON.stringify(records,"\t"));f.close()
	game.queue_free();await process_frame;await process_frame
	print("RIDGE VIEWS PASS ",records.size());quit(0)

func _save(tag:String,movie:bool)->bool:
	var im:=root.get_texture().get_image()
	if im.get_size()!=Vector2i(1280,720):return false
	if movie:return im.save_jpg(output.path_join(tag+".jpg"),.957)==OK
	return im.save_png(output.path_join(tag+".png"))==OK
