extends SceneTree

const Craft = preload("res://districts/glass_deep/22_bellarch/22_craft.gd")
const City = preload("res://districts/glass_deep/22_bellarch/22_city.gd")
const Walkway = preload("res://districts/glass_deep/22_bellarch/22_walkway.gd")
const Hollow = preload("res://districts/glass_deep/22_bellarch/22_hollows.gd")
const Lift = preload("res://districts/glass_deep/22_bellarch/22_lift.gd")

func _initialize() -> void:
	call_deferred("_go")

func _go() -> void:
	var craft := Craft.new()
	print("22_母件读回 ", Engine.get_version_info().string)
	var ok := craft.objects.size()==9 and craft.triangles==15692
	var bad := 0
	var kinds := {}
	for key in craft.objects:
		var mesh: ArrayMesh = craft.objects[key]
		var a := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var color: PackedColorArray = a[Mesh.ARRAY_COLOR]
		ok = ok and v.size() == n.size() and n.size() == uv.size() and mesh.surface_get_material(0) == craft.mat
		for i in v.size():
			if not v[i].is_finite() or not uv[i].is_finite() or absf(n[i].length()-1) > .002:
				bad += 1
			kinds[color[i].a8] = true
			if i%3==0 and (v[i+1]-v[i]).cross(v[i+2]-v[i]).length_squared() < 1.0e-15:
				bad += 1
		print(key,"  三角 ",v.size()/3,"  包围 ",mesh.get_aabb())
	print("22_角点异常 ",bad,"  材质号 ",kinds.keys(),"  三角总数 ", craft.triangles)
	var local := Node3D.new()
	root.add_child(local)
	var ways := Walkway.new()
	var city := City.new(local,craft,ways)
	print("22_栈街 ",city.wharf.get_child_count()," 叙事 ",city.birds.size()," 地面三角 ",ways.floors.size()/3," 障碍 ",ways.spans.size()," 已挂件 ",craft.observed.size())
	ok = ok and city.birds.size()==12 and craft.observed.size()>=8
	var tunnel := Hollow.new(local,craft,ways)
	print("22_岩廊分页 ",tunnel.pages.size()," 路线 ",tunnel.roads.size()," 地面三角 ",ways.floors.size()/3," 障碍 ",ways.spans.size())
	var bad_y := 0
	var barriers := 0
	for id in tunnel.roads:
		var points: PackedVector3Array = tunnel.roads[id]
		var length := 0.0
		for k in range(1,points.size()):
			length += points[k].distance_to(points[k-1])
			for j in range(12):
				var x := points[k-1].lerp(points[k],j/12.0)
				if absf(ways.height(x)-x.y)>.035:
					if bad_y<5: print("缺面 ",id," ",x," ",ways.height(x))
					bad_y += 1
				if ways.obstructed(x):
					if barriers<5: print("阻拦 ",id," ",x)
					barriers += 1
		print("22_设计折线 ",id," 长度米 ",snappedf(length,.01)," 末端 ",points[-1])
	print("22_采样缺面 ",bad_y," 障碍 ",barriers)
	ok = ok and bad_y==0 and barriers==0
	var winch := Lift.new(local,craft)
	winch.request(6)
	for k in 1000:
		await physics_frame
		winch.tick(1.0/60,true,Vector3.ZERO)
		if winch.dock()==6:
			break
	print("22_升降终点 ",winch.center_y," 轮 ",winch.sheaves.size()," 门 ",winch.gates.size())
	ok = ok and winch.dock()==6
	local.free()
	print("22_RESULT ","PASS" if ok and bad==0 and kinds.size()>=8 else "FAIL"," 22_母件与空间采样")
	quit(0 if ok and bad==0 and kinds.size()>=8 else 1)
