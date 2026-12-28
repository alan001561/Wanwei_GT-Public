extends SceneTree

const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const World = preload("res://districts/glass_deep/21_mossdelta/21_watershed.gd")
const Kit = preload("res://districts/glass_deep/21_mossdelta/21_mesh.gd")
const Court = preload("res://districts/glass_deep/21_mossdelta/21_court.gd")
var stage := Node3D.new()

func _initialize() -> void:
	call_deferred("check")

func check() -> void:
	var land = Land.new()
	land.initialise()
	root.add_child(stage)
	var w = World.new()
	var m := {}
	for k in ["craft","river","falls","mist","slate"]:
		m[k]=ShaderMaterial.new()
		var file := "current" if k in ["river","falls"] else ("veil" if k=="mist" else "craft")
		m[k].shader=load(Kit.PATH+"21_"+file+".gdshader")
	w.build(stage,land,m)
	m["steam"]=m.mist
	var court = Court.new()
	court.build(stage,land,m,w)
	court.refresh(0,true)
	print("灯位 ",court.glow_points.size(),"   近景批次 ",court.details.size(),"  共食桌 ",court.dish.position)
	await physics_frame
	await physics_frame
	var hits := 0
	var missing := 0
	for z in range(-140,140,7):
		for x in range(-140,140,7):
			var p := Vector3(x+.117,0,z+.541)
			var g:float = land.grid(p.x,p.z)
			var a := p+Vector3.UP*(g+.25)
			var b := a-Vector3.UP*.5
			var q := PhysicsRayQueryParameters3D.create(a,b)
			var result := stage.get_world_3d().direct_space_state.intersect_ray(q)
			if result.is_empty():
				if missing<6: print("缺地面 ",p)
				missing+=1
			else: hits+=1
	print("地形碰撞随机偏移格取样，命中 ",hits," 缺失 ",missing,"，河面 ",w.basins.size()," 桥 ",land.bridges.size()," 出口 ",w.ends.size())
	for p in [Vector2(-.65,-22),Vector2(-2,-21),Vector2(-3.4,-21),Vector2(1,-49),Vector2(2,-49),Vector2(2,-51),Vector2(3,-51),Vector2(4,-51),Vector2(4,-53),Vector2(6,-53),Vector2(7,-53),Vector2(7,-55)]:
		print("地形 ",p,"   高 %.3f  水深 %.3f" % [land.grid(p.x,p.y),land.depth_at(p.x,p.y)])
	stage.queue_free()
	await process_frame
	quit(0 if missing==0 else 1)
