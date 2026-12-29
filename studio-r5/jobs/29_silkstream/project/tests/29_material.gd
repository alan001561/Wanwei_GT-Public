extends SceneTree
const Surface = preload("res://districts/glass_deep/29_silkstream/29_finishes.gd")

func _initialize() -> void:
	call_deferred("_go")

func _go() -> void:
	var f := Surface.new()
	var g := Node3D.new()
	root.add_child(g)
	for j in 6:
		f.fabric(g,"织物"+str(j),Vector3(j*4,3,0),3.2,2.16,j,posmod(j,4),true)
	f.animate(2.2,Vector3.ZERO,Vector3(0,1.72,-1),0.75)
	for sh in [Surface.Ink,Surface.Spring,Surface.Silk]:
		var keys := []
		for info in sh.get_shader_uniform_list():
			keys.append(info.name)
		print(sh.resource_path, " 着色参数 ",keys)
	print("开帘 ",f.textiles[0].fx.get_shader_parameter("parting")," 远处 ",f.textiles[-1].fx.get_shader_parameter("parting"))
	g.free()
	quit()
