extends SceneTree
## 真正进入港口，把观察者从演员左侧移到右侧。测颈部相对转动，不把整个人转向计入。
var game
var out:String
var failed:=0
var samples:=0
var latest:=Basis.IDENTITY
var pos:=Vector3.ZERO
var drawn:=0
var visible_render:=false

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if not ok:
		print("MISS ",reason)
		failed+=1

func collect(rig:Skeleton3D,head:int) -> void:
	latest=rig.get_bone_global_pose(head).basis*rig.get_bone_global_rest(head).basis.inverse()
	pos=rig.get_bone_global_pose(head).origin
	samples+=1

func shot(label:String) -> void:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image!=null and image.save_png(out.path_join(label+".png"))==OK,"实拍 "+label)
	drawn+=1

func run() -> void:
	out=OS.get_cmdline_user_args()[0]
	visible_render=DisplayServer.get_name()!="headless"
	game=load("res://voyage/harbor.tscn").instantiate()
	game.save_path="user://journey_test_expression.cfg"
	root.add_child(game)
	game.chart.hidden_hud=true
	var group=game.neighbors
	for j in 15:
		var i:=mini(j,13)
		game.winter=j!=14
		var label:String=group.asset(i).get_file().get_basename()
		var anchor:Vector3=group.feet[i]
		var heading:float=group.FACING[i]
		var front:=Vector3.BACK.rotated(Vector3.UP,heading)
		game._place(anchor+front*1.75,game.WALK,heading,-.09)
		for f in 1500:
			if group.live.has(i) and group.live[i].file==group.asset(i):
				break
			await process_frame
		if not group.live.has(i) or group.live[i].file!=group.asset(i):
			check(false,label+" 未到位")
			continue
		var actor:Node3D=group.live[i].node
		var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
		var head:=rig.find_bone("head")
		var lid:=rig.find_bone("blink.L")
		if lid<0:
			lid=rig.find_bone("lidFall")
		check(lid>=0,label+" 无眼睑")
		var record:=collect.bind(rig,head)
		rig.skeleton_updated.connect(record)
		samples=0
		var yaw_values:Array[float]=[]
		var speed:=0.
		var prev:=0.
		var rest:=rig.get_bone_global_rest(head).origin
		var side:=Vector3.RIGHT.rotated(Vector3.UP,heading)
		var motion:=0.
		for angle:float in [-.68,.68]:
			game.pos=anchor+front.rotated(Vector3.UP,angle)*1.65
			game.yaw=heading+angle
			game.target_yaw=game.yaw
			for frame in 48:
				await process_frame
				var look:=latest*Vector3.BACK
				var rotation:=atan2(look.x,look.z)
				if samples>2:
					speed=maxf(speed,absf(angle_difference(prev,rotation)))
				prev=rotation
				motion=maxf(motion,absf(pos.x-rest.x))
			yaw_values.append(prev)
		rig.skeleton_updated.disconnect(record)
		var span:=angle_difference(yaw_values[0],yaw_values[1])
		print("ACT ",label," lid=",lid," n=",samples," span=",snappedf(span,.001)," max_step=",snappedf(speed,.001)," sway=",snappedf(motion,.0001))
		check(samples>60 and span>.34 and span<1.45,label+" 颈部独立追视")
		check(speed<.116,label+" 每帧颈部变化超过6.65度")
		check(motion>.004 and motion<.086,label+" 站姿横移幅度")
		if visible_render and j in [0,7,10,13]:
			game._place(anchor+front*1.74,game.WALK,heading,-.07)
			await create_timer(.7).timeout
			game.set_process(false)
			var target:=anchor+Vector3.UP*(rest.y+.049)
			game.eye.fov=36.
			game.eye.position=target+front*.93+side*.13+Vector3.UP*.03
			game.eye.look_at(target)
			await shot(label+"-idle")
			group.greet()
			for f in 42:
				await process_frame
				if f in [10,21,38]:
					await shot(label+"-reply-"+str(f))
			game.eye.fov=69.
			game.set_process(true)
	game.queue_free()
	await create_timer(.36).timeout
	check(not visible_render or drawn==16,"表情近景帧数")
	print("ACTING ", "FAIL" if failed else "PASS"," styles=15 shots=",drawn," failures=",failed)
	quit(int(failed!=0))
