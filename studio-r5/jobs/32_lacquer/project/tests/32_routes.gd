extends SceneTree

const G=preload("../districts/glass_deep/32_lacquer/art/32_galleries.gd")
const W=preload("../districts/glass_deep/32_lacquer/core/32_walk.gd")
const S=preload("../districts/glass_deep/32_lacquer/shaders/32_craft.gdshader")
const Q=preload("../districts/glass_deep/32_lacquer/art/32_quay.gd")
const Water=preload("../districts/glass_deep/32_lacquer/shaders/32_canal.gdshader")

func _initialize() -> void:
	call_deferred("probe")

func probe() -> void:
	var nav=W.new()
	var g=G.new()
	var mat=ShaderMaterial.new()
	mat.shader=S
	var slate=mat.duplicate()
	slate.resource_name="deep_slate_01"
	var origin=Node3D.new()
	root.add_child(origin)
	g.build(origin,mat,slate,nav)
	var surface=ShaderMaterial.new()
	surface.shader=Water
	var basin=Q.new()
	basin.build(origin,mat,surface,nav)
	var err=nav.seam_report()
	print("接缝复核 ",err," 中段 ",g.chunks.size()," 近件段 ",g.details.size())
	var sum_len:=0.
	for id: String in nav.routes:
		var pts: PackedVector3Array=nav.routes[id]
		var p: Vector3=pts[0].move_toward(pts[1],.8)
		var length:=0.
		for i in range(1,pts.size()):
			var end: Vector3=pts[i]
			if i==pts.size()-2 and id.begins_with("D"):
				end=end.move_toward(pts[i-1],1.)
			elif i==pts.size()-1:
				if id.begins_with("D"): break
				end=end.move_toward(pts[i-1],.8)
			var a:=p
			var diff:=end-a
			diff.y=0
			p=nav.step(a,diff)
			length+=p.distance_to(a)
			if p.distance_to(end)>.011:
				err.append([id,i,p,end])
				break
		sum_len+=length
		print(id," 中心连续检查 ",length," 米，停在 ",p)
	print("路径检查 ",sum_len," 米，故障 ",err)
	origin.free()
	quit(0 if err.is_empty() and sum_len>=6000 else 1)
