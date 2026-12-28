extends SceneTree

const Demo := preload("res://demo.tscn")
const R := preload("res://districts/glass_tide/modules/12_salt/relief.gd")
const O := R.ORIGIN
const SHOTS := {
	"harbor":[R.VIEW-O,R.LOOK-O,46.0],
	"dike":[Vector3(-71,4.98,-7.2),Vector3(-70.2,3.53,-14),53.0],
	"water":[Vector3(-71,4.35,-11.15),Vector3(-67.02,2.98,-14),44.0],
	"mill":[Vector3(-3,11.5,-2.6),Vector3(19.1,18.4,-13.9),62.0],
	"quern":[Vector3(16.65,8.46,-12.42),Vector3(17,7.76,-16),46.0],
	"tea":[Vector3(139.57,25.86,3.9),Vector3(136.35,24.99,4.5),44.0]
}

func _initialize() -> void:
	call_deferred("run")

func press(demo: Node,key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	demo._unhandled_key_input(event)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var render := args.size()>0 and args[0]=="capture"
	var folder := ""
	if render:
		if DisplayServer.get_name()=="headless" or RenderingServer.get_rendering_device()==null and RenderingServer.get_video_adapter_name().is_empty():
			push_error("无窗口逻辑模式不生成真绘凭据。")
			quit(1)
			return
		var test_dir: String = get_script().resource_path.get_base_dir()
		if not test_dir.is_absolute_path() or test_dir.begins_with("res://"):
			quit(1)
			return
		folder = test_dir.path_join("logs/capture-"+str(Time.get_unix_time_from_system()))
		if DirAccess.make_dir_recursive_absolute(folder)!=OK:
			quit(1)
			return
	var demo = Demo.instantiate()
	root.add_child(demo)
	demo.set_process(false)
	demo.module.set_process(false)
	demo.hud.visible = false
	var cam: Camera3D = demo.camera
	await physics_frame
	await physics_frame
	var space := cam.get_world_3d().direct_space_state
	var count := 0
	if "view_id" in demo:
		for value: float in [0.52,1.0,0.0]:
			press(demo,KEY_N)
			if not is_equal_approx(demo.module.finishes.window.get_shader_parameter("dusk"),value):
				quit(1)
				return
		for low in [true,false]:
			press(demo,KEY_L)
			if demo.module.detail.visible==low:
				quit(1)
				return
		for i in SHOTS.size():
			var data: Array = SHOTS[SHOTS.keys()[i]]
			press(demo,KEY_1+i)
			if cam.position.distance_to(O+data[0])>0.003 or demo.focus.distance_to(O+data[1])>0.003 or cam.fov!=data[2]:
				quit(1)
				return
		press(demo,KEY_R)
		if demo.view_id!=0 or cam.position!=R.VIEW:
			quit(1)
			return
		print("demo simulated keys NNN LL 123456 R ok")
	for key: String in SHOTS:
		var shot: Array = SHOTS[key]
		cam.position = O+shot[0]
		cam.fov = shot[2]
		var to: Vector3 = O+shot[1]
		cam.look_at(to,Vector3.UP)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.position,to))
		var stop: float = hit.position.distance_to(to) if not hit.is_empty() else 0.0
		print(key," eye=",cam.position," target=",to," fov=",cam.fov," first_physics_hit_before_target_m=",stop)
		if not hit.is_empty() or cam.is_position_behind(to) or not cam.is_position_in_frustum(to):
			quit(1)
			return
		for mode: Array in [["day",0.0,false],["dusk",0.52,false],["night",1.0,false],["low",1.0,true]]:
			demo.module.set_focus(cam.position)
			demo.module.set_low_detail(mode[2])
			demo.module.set_process(false)
			demo.night_amount = mode[1]
			demo._light()
			demo.module.set_night(mode[1])
			if demo.module.detail.visible==mode[2] or not is_equal_approx(demo.module.finishes.window.get_shader_parameter("dusk"),mode[1]):
				quit(1)
				return
			if render:
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				if img==null or img.is_empty() or img.save_png(folder.path_join(key+"-"+mode[0]+".png"))!=OK:
					quit(1)
					return
			count += 1
	print("FRAMES_OK count=",count," render=",render," directory=",folder)
	quit(0)
