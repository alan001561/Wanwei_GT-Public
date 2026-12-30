extends SceneTree

var game
var folder:=OS.get_environment("TIDE_OUTPUT").replace("\\","/")
var mode:=OS.get_environment("TIDE_MODE")
var records:Array=[]
var views := ["gate", "gate-night", "walk", "deck", "deck-night", "pass", "pass-night", "return", "return-night", "inn-night", "gate-rain", "gate-low", "gate-fog"]
func _initialize() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,true)
	root.set_disable_input(true)
	main.call_deferred()

func main() -> void:
	var location:=OS.get_environment("TIDE_PROFILE").replace("\\","/")+"/"
	if not OS.get_user_data_dir().replace("\\","/").begins_with(location) or not folder.is_absolute_path():
		print("FAIL profile");quit(2);return
	seed(91837)
	set_meta("voyage_test_save","user://journey_test_tide.cfg")
	game=preload("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.get_node("Overlay/Chart").hide()
	await process_frame
	await process_frame
	if not game.automated or not game.soundings.active or game.save_path!="user://journey_test_tide.cfg":
		print("FAIL chart or save");quit(3);return
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():views=Array(args)
	for tag:String in views:
		place(tag)
		var pose:Transform3D=game.eye.global_transform
		for idx in (42 if mode=="frames" else 12): await RenderingServer.frame_post_draw
		var rec := {"name":tag,"camera":str(game.eye.global_position),"rotation":str(game.eye.rotation),"fov":game.eye.fov,"weather":game.weather,"low":game.low,
			"size":str(root.get_texture().get_size()),"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
			"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"triangles":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			"lantern":str(game.eye.unproject_position(Vector3(-207,24.18,4))),"dock":str(game.eye.unproject_position(game.DOCK)),"mooring":str(game.eye.unproject_position(game.MOORING))}
		if mode=="frames":
			var sample:=PackedFloat64Array()
			var last:=Time.get_ticks_usec()
			for i in 150:
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec();sample.append((now-last)/1000.0);last=now
			rec["times"]=Array(sample);sample.sort()
			rec["p50"]=sample[74];rec["p95"]=sample[142];rec["p99"]=sample[148]
			print("TIMES ",tag," ",rec.p50," ",rec.p95)
		elif mode=="sweep":
			for i in 240:
				if tag.begins_with("approach"):
					var t:=smoothstep(0.,1.,i/239.)
					var x:=lerpf(-66.,-94.,t)
					var p:=Vector3(x,0.,64.)
					p.y=game.island.floor_height(p)
					game._place(p,game.WALK,lerpf(PI/2,1.25,t),-.08)
					game._update_camera(1.)
				await RenderingServer.frame_post_draw
				if i%4==0 and not save("%s_%03d"%[tag,i/4]):quit(4);return
		else:
			if not pose.is_equal_approx(game.eye.global_transform) or not save(tag):quit(5);return
		print("VIEW ",tag," ",rec.lantern," ",rec.draws," ",rec.triangles)
		records.append(rec)
		var file:=FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(records,"\t"));file.close()
	game.queue_free()
	await process_frame
	await process_frame
	print("VISUAL PASS ",mode," ",records.size());quit(0)

func save(label:String)->bool:
	var im:=root.get_texture().get_image()
	if im.get_size()!=Vector2i(1280,720):print("FAIL size ",im.get_size());return false
	if mode=="sweep":return im.save_jpg(folder.path_join(label+".jpg"),.94)==OK
	return im.save_png(folder.path_join(label+".png"))==OK

func place(tag:String)->void:
	game.site=0;game.phase=0
	game.low="low" in tag;game.island.set_low_detail(game.low);game.neighbors.refresh()
	var light:=0
	for i in ["sun","dusk","night","fog","rain"].size():
		if ["sun","dusk","night","fog","rain"][i] in tag:light=i
	match tag.get_slice("-",0):
		"deck":game._place(Vector3(-91,1.25,64),game.WALK,1.49,-.18)
		"walk":game._place(Vector3(-78,1.78,64),game.WALK,PI/2,-.08)
		"inn":game._place(Vector3(-21.9,2.8,46.6),game.WALK,.17,-.12)
		"rail":game._place(Vector3(-92.4,1.25,65.2),game.WALK,2.48,-.32)
		"right":game._place(Vector3(-90.9,1.25,60.3),game.WALK,.54,-.26)
		"pass":aim(Vector3(-156,6.1,58),Vector3(-200,12,3))
		"shore":aim(Vector3(-126,2.7,52),Vector3(-152,5,7))
		"lens":aim(Vector3(-190,25,20),Vector3(-207,24.18,4))
		"base":aim(Vector3(-190,4,17),Vector3(-207,6,4))
		"aerial":aim(Vector3(-82,48,112),Vector3(-131,3,50))
		"return":game._place(Vector3(-114,2.7,76),game.VIEW,-.94,-.11)
		"bay":aim(Vector3(-118,4,53),Vector3(-146,8,106))
		"skiff":aim(Vector3(-125.6,2.7,38.75),Vector3(-130.4,1.1,30.9))
		"moor":aim(Vector3(-139.5,3.4,32.7),Vector3(-130.4,1.,30.8))
		"steps":aim(Vector3(-199,5.61,-9.7),Vector3(-204,4.38,-2.8))
		"wide":aim(Vector3(-99,3.56,56.1),Vector3(-159,6.2,20))
		"plaza":game._place(Vector3(-67,2.4,62),game.WALK,1.92,-.75)
		"quay":game._place(Vector3(-69,2.52,42),game.WALK,.54,-.25)
		"grass":at_ground(Vector2(-188.,-12.),Vector2(-271.,-18.),-.31)
		"road":at_ground(Vector2(-22.,43.5),Vector2(-68.,63.),-.29)
		"foothill":at_ground(Vector2(39.,92.),Vector2(397.,-328.),-.16)
		"west":aim(Vector3(-259.,9.,66.),Vector3(-453.,15.,-21.))
		"ridge":at_ground(Vector2(-281.,-34.),Vector2(-511.,-408.),-.08)
		"lowland":aim(Vector3(-119.,35.,49.),Vector3(-224.,7.,-110.))
		"hill":aim(Vector3(311.,53.,-253.),Vector3(-165.,20.,-123.))
		"beach":at_ground(Vector2(-159.,10.),Vector2(-205.,21.),-.28)
		"summit":at_ground(Vector2(737.,-734.),Vector2(-62.,64.),-.26)
		"boat":game.board()
		_:game.home()
	game._apply_sky(light);game._update_camera(1.)

func aim(pos:Vector3,at:Vector3)->void:
	var d:=(at-pos).normalized()
	game._place(pos,game.VIEW,atan2(-d.x,-d.z),asin(d.y))

func at_ground(xz:Vector2,target:Vector2,tilt:float)->void:
	var p:=Vector3(xz.x,0,xz.y)
	p.y=game.island.floor_height(p)
	game._place(p,game.WALK,atan2(xz.x-target.x,xz.y-target.y),tilt)
