extends SceneTree
const SCENE = preload("res://districts/glass_deep/29_silkstream/module.tscn")
const Routes = preload("res://guest/29_routes.gd")
const Ways = preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")
var fails := 0
var visited := {}
var length_walked := 0.0
var district

func _initialize() -> void:
	call_deferred("_go")

func _walk(path: PackedVector3Array,label: String) -> bool:
	if path.size()<2:
		print("断路 ",label)
		fails+=1
		return false
	var q := path[0]
	for i in range(1,path.size()):
		var target := path[i]
		var result: Vector3 = district.stride(q,target-q)
		var diff := result.distance_to(target)
		if diff>0.055:
			print("阻断 ",label," ",i," ",q-Ways.O," → ",target-Ways.O," 实 ",result-Ways.O)
			for item in district.roads.barriers:
				if item.center.distance_to(result-Ways.O)<4.1:
					print("  附近 ",item.tag," ",item.center," ",item.half)
			fails+=1
			return false
		var forward := str(q)+"/"+str(target)
		var reverse := str(target)+"/"+str(q)
		if not visited.has(forward) and not visited.has(reverse):
			visited[forward]=q.distance_to(result)
			length_walked+=q.distance_to(result)
		q=target
	return true

func _go() -> void:
	district=SCENE.instantiate()
	district.automatic_clock=false
	root.add_child(district)
	var routes := Routes.new()
	routes.build(district)
	print("图节点 ",routes.net.get_point_count()," 标记 ",routes.pins.size())
	for key in routes.pins:
		var line := routes.route(Ways.O,key)
		var hint := routes.hint(Ways.O,key)
		if _walk(line,key):
			print("往返 ",key," 单程 %.2f 米"%hint.remaining)
			line.reverse()
			_walk(line,key+"返")
	for strip in district.roads.strips:
		var path := PackedVector3Array()
		for pt in strip.center:
			path.append(Ways.O+pt)
		if not strip.gate.is_empty():
			path[-1] = district.cues["end_"+strip.gate].position
		_walk(path,strip.title)
		path.reverse()
		_walk(path,strip.title+"返")
	print("去重折线 %.3f 米"%length_walked," 异常 ",fails)
	district.free()
	quit(0 if fails==0 else 1)
