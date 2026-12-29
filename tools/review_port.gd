extends SceneTree
## Reproducible in-engine lighting comparisons. Uses the live harbor, sky and camera.
var game
var directory:String
var shots:=0
var failed:=false
var last_frame:Image

func _initialize() -> void:
	run.call_deferred()

func capture(tag:String,frames:=9) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if not image or image.save_png(directory.path_join(tag+".png"))!=OK:
		push_error("不能读取相机画面 "+tag)
		failed=true
		return
	shots+=1
	last_frame=image
	var over:=0
	var under:=0
	var sum:=0.
	var count:=0
	for y in range(0,image.get_height(),5):
		for x in range(0,image.get_width(),5):
			var c:=image.get_pixel(x,y)
			var value:=c.get_luminance()
			over+=int(value>.98)
			under+=int(value<.025)
			sum+=value
			count+=1
	print("EXPOSURE ",tag," mean=",snappedf(sum/count,.001)," dark=",under," white=",over," samples=",count)
	if tag=="feast" and over>8:
		push_error("夜市灯纸或食材高光溢出")
		failed=true

func steam_coverage() -> void:
	# 同相机开关蒸汽，限制其强遮挡范围，避免公告板忽略粒子尺寸。
	var lit:=last_frame
	var plumes:=game.store.find_children("*","CPUParticles3D",true,false) as Array
	for plume in plumes:
		plume.hide()
	await capture("steam-control",2)
	for plume in plumes:
		plume.show()
	var visible:=0
	var opaque:=0
	for y in range(280,376):
		for x in range(391,727):
			var difference:=lit.get_pixel(x,y).get_luminance()-last_frame.get_pixel(x,y).get_luminance()
			visible+=int(difference>.035)
			opaque+=int(difference>.31)
	print("STEAM visible=",visible," dense=",opaque," samples=",336*96)
	if visible<15 or visible>4800 or opaque>330:
		push_error("蒸汽缺失或遮挡摊位")
		failed=true

func run() -> void:
	directory=OS.get_cmdline_user_args()[0]
	game=load("res://voyage/harbor.tscn").instantiate()
	game.save_path="user://journey_test_shore.cfg"
	root.add_child(game)
	game._apply_sky(0)
	await capture("harbor",65)
	game.chart.hidden_hud=true
	for index in [0,2,4]:
		game._apply_sky(index)
		game._place(game.SPAWN,game.WALK,PI*.5,-.08)
		game._update_camera(1.)
		await capture("gate-"+str(index),90 if index==4 else 12)
		game._place(Vector3(-69.36,2.4,61.13),game.WALK,1.36,.44)
		game._update_camera(1.)
		await capture("lamp-"+str(index))
		game._place(Vector3(-76.8,1.90,65.2),game.WALK,1.67,-.32)
		game._update_camera(1.)
		await capture("bridge-"+str(index))
	game._apply_sky(2)
	game._place(Vector3(-21.9,2.8,46.6),game.WALK,.17,-.12)
	game._update_camera(1.)
	await capture("feast",26)
	await steam_coverage()
	game._place(game.store.to_global(Vector3(.12,0,1.44)),game.WALK,.29,-.29)
	game._update_camera(1.)
	await capture("supper",18)
	for table in ["窗下双席","过菜台","品茶席","分秤案"]:
		var subject:Node3D=game.rooms.find_child(table,true,false)
		if not subject:
			push_error("没有实物 "+table)
			failed=true
			continue
		var focus:=subject.global_position+Vector3.UP*.17
		game._apply_sky(1)
		game._place(focus+Vector3.BACK*1.48,game.WALK,0.,-.45)
		game._update_camera(1.)
		game.set_process(false)
		game.eye.position=focus+Vector3(0,.63,1.43)
		game.eye.look_at(focus)
		await capture(table)
		game.set_process(true)
	game.home()
	game.board()
	game._apply_sky(1)
	game._update_camera(1.)
	await capture("sailing",18)
	game.queue_free()
	await create_timer(.35).timeout
	failed=failed or shots!=18
	print("PORT ", "FAIL" if failed else "PASS"," frames=",shots)
	quit(int(failed))
