extends SceneTree

## 两份源件共用的镜头单。无窗口只测投影、碰撞和状态，不生成伪截图。
const DEMO := preload("res://demo/demo.tscn")
const LANDMARK := preload("res://districts/glass_tide/modules/03_streets/festival/landmark.gd")
const SHOTS := {
	"landing":[Vector3(-66,4.4,64),Vector3(-94,3.4,64),58.],
	"load":[Vector3(-95.1,2.84,63.8),Vector3(-92.7,2.32,59.26),56.],
	"gangway":[Vector3(-91.5,2.83,65.85),Vector3(-76,2.65,64),62.],
	"lane":[Vector3(-40,4.35,54.12),Vector3(-16,6.4,41),58.],
	"inn":[Vector3(-13.3,5.09,52.2),Vector3(-16,6.4,40.7),54.],
	"inn_post":[Vector3(-16.2,4.38,42.16),Vector3(-14.665,4.21,40.525),43.],
	"soup":[Vector3(-18.31,4.44,44.09),Vector3(-19.48,4.47,41.63),59.],
	"market":[Vector3(40.3,6.9,39.1),Vector3(44,8.04,27.45),54.],
	"net":[Vector3(46.23,6.29,30.65),Vector3(48,6.42,27.52),57.],
	"fish":[Vector3(41.52,6.29,29.58),Vector3(40,5.94,27.59),52.],
	"roof":[Vector3(-27,15.9,49),Vector3(-16,11.55,36.5),56.],
	"summit":[Vector3(203,59,-141),Vector3(210,64,-159),58.],
	"sweet_bridge":[Vector3(-54.2,4.94,65.06),Vector3(-34,8.4,63.9),59.]
}
var demo
var street
var lens: Camera3D
var viewport: SubViewport
var bridge
var failed := 0
var checks := 0
var emit_png := OS.get_cmdline_user_args().has("r5-capture")
var tag := "before" if OS.get_cmdline_user_args().has("before") else "after"


func verify(ok: bool,what: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<14:
			print("FAIL: ",what)


func _initialize() -> void:
	if emit_png and DisplayServer.get_name()=="headless":
		print("FAIL: real rendering context required")
		quit(1)
		return
	viewport=SubViewport.new()
	viewport.size=Vector2i(1600,900)
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	demo=DEMO.instantiate()
	viewport.add_child(demo)
	await process_frame
	street=demo.get_node("StreetModule")
	lens=demo._camera
	bridge=LANDMARK.new()
	demo.add_child(bridge)
	await physics_frame
	await physics_frame
	_bridge_checks()
	_arm()
	await _sheets()
	verify(checks>450,"all orbit and projection cases completed")
	print("R5_VIEWS_","PASS" if not failed else "FAIL"," checks=",checks," failures=",failed," real_capture=",emit_png)
	quit(0 if not failed else 1)


func _bridge_checks() -> void:
	var path: PackedVector3Array=bridge.trail()
	verify(path.size()==9 and bridge.anchors().size()==2,"bridge preserved")
	for p in path:
		verify(absf(bridge.floor_height(p)-p.y)<.01 and not bridge.blocked(p+Vector3.UP),"bridge trail "+str(p))
	verify(path[-1]==Vector3(-22,3.42,62.3),"festival stamp")
	for key in ["H01","H06","H02","H06","H01"]:
		var target: Vector3=street._doors[key]
		street.set_focus(target)
		bridge.set_focus(target)
		var close: MeshInstance3D=street.get_node("Buildings").find_child(key+"_*",false,false).get_node("TileEndsAndLattice")
		verify(close.visible,"fast focus "+key)
	bridge.set_focus(Vector3(620,0,250))
	verify(bridge._market==null,"bridge far release")
	bridge.set_focus(bridge.CENTER)
	verify(bridge._market!=null and bridge.trail()==path,"bridge reload")


func _arm() -> void:
	# 只校验可供第三人称弹簧臂使用的净空间，不控制总装的角色或相机。
	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius=.16
	params.shape=sphere
	params.margin=.02
	var world := lens.get_world_3d().direct_space_state
	for id in ["H01","H02"]:
		var min_arm := INF
		var clips := 0
		var count := 0
		for dx: float in [-.58,0.,.58]:
			var eye: Vector3=street._doors[id]+Vector3(dx,1.49,.15)
			params.transform=Transform3D(Basis.IDENTITY,eye)
			for deg in range(0,360,10):
				var a := deg_to_rad(deg)
				params.motion=Vector3(sin(a)*3.35,.68,cos(a)*3.35)
				var cast := world.cast_motion(params)
				var reach := cast[0]*params.motion.length()
				count+=1
				min_arm=minf(min_arm,reach)
				if cast[0]<1.:
					clips+=1
				verify(reach>.36,id+" collapsed spring arm")
				if deg==0 or deg==180:
					verify(cast[0]>=.999,id+" straight shoulder view")
		verify(clips>0,id+" unshortened side camera should hit wall")
		print(id," orbit sweeps=",count," needs retraction=",clips," minimum safe boom=%.4f m"%min_arm)


func _sheets() -> void:
	var path: String = get_script().resource_path.get_base_dir().get_base_dir().path_join("build/r5/frames/"+tag)
	if emit_png:
		verify(DirAccess.make_dir_recursive_absolute(path)==OK,"capture folder")
	var matrix := 0
	street.rain(true)
	street._process(.2)
	for low in [false,true]:
		viewport.size=Vector2i(854,480) if low else Vector2i(1600,900)
		street.set_low_detail(low)
		bridge.set_low_detail(low)
		for weather in ["day","night","rain","backlight"]:
			demo.set_weather(weather)
			demo._sun.rotation_degrees=Vector3(-14,152,0) if weather=="backlight" else Vector3(-52,-32,0)
			bridge.set_night(1. if weather=="night" else 0.)
			street.rain(weather=="rain")
			# 固定干湿终态，不依赖入口时残留的模拟帧数。
			street._process(12. if weather=="rain" else 320.)
			verify(absf(street._finish.get_shader_parameter("rain")-(1. if weather=="rain" else 0.))<.001,"rain state")
			verify(street._finish.get_shader_parameter("night")==(1. if weather=="night" else 0.),"light state")
			if tag=="after":
				verify(street._finish.get_shader_parameter("lamp_fill")==float(low),"fill mode")
			for key: String in SHOTS:
				var shot: Array=SHOTS[key]
				street.set_focus(shot[1])
				bridge.set_focus(shot[1])
				lens.fov=shot[2]
				lens.look_at_from_position(shot[0],shot[1])
				var center := lens.unproject_position(shot[1])
				var err := center.distance_to(Vector2(viewport.size)*.5)
				verify(err<.5 and lens.is_position_in_frustum(shot[1]),key+" center projection "+str(center))
				verify(lens.global_position.distance_to(shot[0])<.003,key+" locked camera")
				matrix+=1
				if emit_png:
					viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
					await RenderingServer.frame_post_draw
					var image := viewport.get_texture().get_image()
					var name := "%s_%s_%d.png"%[key,weather,viewport.size.x]
					verify(image!=null and image.get_size()==viewport.size and image.save_png(path.path_join(name))==OK,"PNG "+name)
			print("projection ",weather," ",viewport.size," low=",low," shots=",SHOTS.size()," captures=",emit_png)
	print("camera matrix=",matrix," projection only=",not emit_png)
