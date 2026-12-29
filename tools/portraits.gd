extends SceneTree
## 角色审片只改变镜头和天气，不重新布置光源或调换材质。
var game
var folder:String
var shots:=0
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool,where:String) -> bool:
	if not ok:
		push_error(where)
		failures+=1
	return ok

func capture(label:String,frames:=4) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if expect(frame!=null and frame.save_png(folder.path_join(label+".png"))==OK,"保存 "+label):
		shots+=1

func run() -> void:
	folder=OS.get_cmdline_user_args()[0]
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.save_path="user://portrait_test.cfg"
	game.chart.hidden_hud=true
	game._apply_sky(0)
	await physics_frame
	var actors=game.neighbors
	for j in 15:
		var i:=mini(j,13)
		game.winter=j!=14
		var name:String=actors.asset(i).get_file().get_basename()
		var root_at:Vector3=actors.feet[i]
		var heading:float=actors.FACING[i]
		var forward:=Vector3.BACK.rotated(Vector3.UP,heading)
		var mark:=root_at+forward*2.04
		mark.y=game.island.floor_height(mark)
		game._place(mark,game.WALK,heading,-.13)
		game._update_camera(1.)
		for tick in 600:
			if actors.live.has(i) and actors.live[i].file==actors.asset(i) and actors.current==i:
				break
			await process_frame
		if not expect(actors.live.has(i) and actors.live[i].file==actors.asset(i) and actors.current==i,"演员未到位 "+name):
			continue
		var actor:Node3D=actors.live[i].node
		var rig:=actor.find_children("*","Skeleton3D",true,false)
		var body:=actor.find_children("*","MeshInstance3D",true,false)
		expect(rig.size()==1 and rig[0].get_bone_count()>=20 and body.size()>0,name+" 骨架与外形")
		var surfaces:=0
		for part:MeshInstance3D in body:
			expect(part.skin!=null,name+" 缺少蒙皮")
			for surface in part.mesh.get_surface_count():
				var mat:=part.get_active_material(surface)
				expect(mat is BaseMaterial3D and mat.vertex_color_use_as_albedo,name+" 未使用彩绘材质 "+str(surface))
				surfaces+=1
		var player:AnimationPlayer=actors.live[i].anim
		expect(player.is_playing() and player.current_animation=="idle" and player.get_animation("idle").loop_mode==Animation.LOOP_LINEAR,name+" 待机")
		print("PORTRAIT ",name," rig=",rig[0].get_bone_count()," surfaces=",surfaces," feet=",root_at," camera=",mark)
		await capture(name+"-street",7)
		game.eye.fov=50.
		game.set_process(false)
		var view:Camera3D=game.eye
		for k in 3:
			var azimuth:=heading+float([0.,1.57,PI][k])
			var radius:=2.54
			if k==2 and i in [2,3]:
				# 锅盔与粽叶身后紧贴灯座、树冠，就地用短焦复核背饰。
				radius=1.45
				view.fov=80.
			view.position=root_at+Vector3.BACK.rotated(Vector3.UP,azimuth)*radius+Vector3.UP*1.04
			view.look_at(root_at+Vector3.UP*.95)
			await capture(name+"-"+str(k))
		var head:float=[1.62,1.5,1.67,1.57,1.38,1.34,1.31,1.41,1.27,1.48,1.44,1.25,1.46,1.35][i]
		view.fov=46.
		view.position=root_at+Vector3.BACK.rotated(Vector3.UP,heading+.25)*1.01+Vector3.UP*(head+.05)
		view.look_at(root_at+Vector3.UP*head)
		await capture(name+"-face")
		game.set_process(true)
		game.eye.fov=69
		game._update_camera(1.)
		if i==13:
			game.chart.hidden_hud=false
			game.chart.toast=""
			while game.running_time<actors.lock_until:
				await process_frame
			game.neighbors.greet()
			await create_timer(.34).timeout
			expect(actors.talking==13 and actors.live[13].anim.current_animation=="greet","问候未生效")
			await capture(name+"-greet",4)
			game.chart.hidden_hud=true
	game.chart.hidden_hud=false
	game.home()
	game.chart.toast=""
	game._apply_sky(1)
	await capture("crowd",18)
	game.chart.help=true
	for k in 4:
		game.chart.zoom_map(1)
	await capture("market",30)
	await capture("market-settled",25)
	game.chart.browse()
	await create_timer(.34).timeout
	await capture("roster-new")
	game.chart.selected=13
	game.chart.browse()
	await create_timer(.34).timeout
	await capture("roster-known")
	game.chart.book_key(KEY_E)
	await create_timer(.4).timeout
	await capture("guide")
	game.queue_free()
	await create_timer(.32).timeout
	expect(shots==83,"完整机位数量 "+str(shots))
	print("REVIEW ", "PASS" if not failures else "FAIL", " portraits=",shots," failures=",failures)
	quit(int(failures!=0))
