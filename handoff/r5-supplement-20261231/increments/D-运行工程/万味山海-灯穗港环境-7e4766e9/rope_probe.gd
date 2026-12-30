extends SceneTree

class Host extends Node3D:
	var fixed := []
	var lamps := []
	var material: ShaderMaterial
	var geometry: MeshInstance3D
	func solid(_network:Node3D, label:String,t:Transform3D,dim:Vector3,deck:=false) -> void:
		fixed.append([label,str(t),str(dim),deck])
	func wall(_network:Node3D, label:String,p:Vector3,dim:Vector3) -> void:
		fixed.append([label,str(p),str(dim)])
	func add_lantern_light(p:Vector3) -> void:
		lamps.append(str(p))
	func batch(kit,parent:Node3D,label:String) -> void:
		geometry=kit.bake(parent,label,material)


var game
var folder := OS.get_environment("VISUAL_OUTPUT").replace("\\","/")
var mode := OS.get_environment("VISUAL_CASE")
var records := []

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,true)
	root.set_disable_input(true)
	run.call_deferred()

func run() -> void:
	var private_dir := OS.get_environment("VISUAL_PRIVATE").replace("\\","/")+"/"
	if not OS.get_user_data_dir().replace("\\","/").begins_with(private_dir) or not folder.is_absolute_path():
		print("VISUAL FAIL unrecognized user directory ",OS.get_user_data_dir())
		quit(2)
		return
	seed(91837)
	set_meta("voyage_test_save","user://journey_test_dengsui.cfg")
	game=preload("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.get_node("Overlay/Chart").hide()
	await process_frame
	await process_frame
	if not game.automated or not game.soundings.active or game.save_path!="user://journey_test_dengsui.cfg":
		print("VISUAL FAIL chart or save slot")
		quit(2)
		return
	var streets:=game.island.get_module_by_id("03") as Node3D
	var current:=streets.find_child("MooringTimbersAndStone",true,false) as MeshInstance3D
	var mat:=current.mesh.surface_get_material(0) as ShaderMaterial
	var baseline_mesh:=current.mesh
	var source:="res://districts/glass_tide/modules/03_streets/dockyard.gd"
	var builder:=GDScript.new()
	builder.source_code=FileAccess.get_file_as_string(source).replace('extends "joinery.gd"','extends "res://districts/glass_tide/modules/03_streets/joinery.gd"').replace("[left,right,left+SIDES,right,right+SIDES,left+SIDES]","[left,left+SIDES,right,right,left+SIDES,right+SIDES]")
	if builder.reload()!=OK or mat!=streets.get("_finish"):
		quit(9);return
	var dummy:=Host.new()
	dummy.material=mat
	var corrected=builder.new()
	corrected.build(dummy,dummy)
	var candidate_mesh:=dummy.geometry.mesh
	dummy.free()
	var src:=baseline_mesh.surface_get_arrays(0)
	var dst:=candidate_mesh.surface_get_arrays(0)
	for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		if src[key]!=dst[key]:quit(10);return
	var count:=0
	for i in range(0,src[Mesh.ARRAY_INDEX].size(),3):
		var left:PackedInt32Array=src[Mesh.ARRAY_INDEX].slice(i,i+3)
		var right:PackedInt32Array=dst[Mesh.ARRAY_INDEX].slice(i,i+3)
		if left!=right:
			count+=1
			if left[0]!=right[0] or left[1]!=right[2] or left[2]!=right[1]:quit(11);return
	if count!=1500:quit(12);return
	var debug_mat:=ShaderMaterial.new()
	debug_mat.shader=Shader.new()
	debug_mat.shader.code="""
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;
varying float up;
void vertex(){up=NORMAL.y;}
void fragment(){
	if(abs(UV2.x-5.)<.45){ALBEDO=FRONT_FACING?vec3(0.,1.,.50+.45*up):vec3(1.,0.,.50+.45*up);}
	else if(abs(UV2.x-8.)<.45){ALBEDO=FRONT_FACING?vec3(.0,.42,1.):vec3(.82,.33,.0);}
	else{ALBEDO=vec3(.12);}
}
"""
	place("mooring")
	var anchor:Transform3D=game.eye.global_transform
	for label in ["faces","clear","rain"]:
		game.process_mode=Node.PROCESS_MODE_INHERIT
		game._apply_sky(4 if label=="rain" else 0)
		game._update_camera(1)
		current.material_override=debug_mat if label=="faces" else null
		for i in 42:await RenderingServer.frame_post_draw
		game.process_mode=Node.PROCESS_MODE_DISABLED
		var sky=game.get_world_3d().environment
		var sunlight:float=game.get_node("Sun").light_energy
		var rain_amount:=1. if label=="rain" else 0.
		mat.set_shader_parameter("rain",rain_amount)
		for step in 2:
			current.mesh=baseline_mesh if step==0 else candidate_mesh
			for _f in range(6):
				game.get_node("Sun").light_energy=sunlight
				mat.set_shader_parameter("rain",rain_amount)
				await RenderingServer.frame_post_draw
			if not anchor.is_equal_approx(game.eye.global_transform):quit(13);return
			if label!="faces" and current.get_active_material(0)!=mat:quit(14);return
			var shot:=str(label,"-before" if step==0 else "-after")
			if not capture(shot):quit(15);return
			var record:={"shot":shot,"view":"mooring","position":str(game.eye.global_position),"rotation":str(game.eye.rotation),"fov":game.eye.fov,"sun":str(game.get_node("Sun").global_basis.z),"light":game.get_node("Sun").light_energy,"exposure":sky.tonemap_exposure if sky else 1.,"weather":game.SKIES[game.weather],"rain":mat.get_shader_parameter("rain"),"shader":"FRONT_FACING" if label=="faces" else "original","flipped_faces":1500 if step else 0}
			records.append(record)
			print("ROPE ",record)
	current.mesh=baseline_mesh
	var f:=FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(records,"\t"));f.close()
	game.queue_free()
	await process_frame
	await process_frame
	print("VISUAL PASS ",mode," views=",records.size())
	quit(0)

func capture(label:String) -> bool:
	var im:=root.get_texture().get_image()
	var target:=Vector2i(800,450) if mode=="preview" else Vector2i(1280,720)
	if im.get_size()!=target or im.save_png(folder.path_join(label+".png"))!=OK:
		print("VISUAL FAIL capture ",im.get_size())
		return false
	return true

func place(label: String) -> void:
	game.site=0
	game.phase=0
	var light:=0
	game.low=label.begins_with("low")
	game.island.set_low_detail(game.low)
	game.neighbors.refresh()
	match label:
		"harbor","low","rain","night_port":
			game.home()
			light=4 if label=="rain" else 2 if label=="night_port" else 0
		"dock","turn","glide":
			game._place(Vector3(-91.0,1.25,64.0),game.WALK,1.49,-.18)
		"waterfront":
			game._place(Vector3(-114.0,2.7,76.0),game.VIEW,-.94,-.11)
		"night":
			game.phase=1
			game._place(Vector3(-21.9,2.8,46.6),game.WALK,.17,-.12)
			light=2
		"mooring":
			game._place(Vector3(-92.4,1.25,65.2),game.WALK,2.48,-.32)
		"landing":
			game._place(Vector3(-69.8,2.4,62.2),game.WALK,1.86,-.40)
	game._apply_sky(light)
	game._update_camera(1)