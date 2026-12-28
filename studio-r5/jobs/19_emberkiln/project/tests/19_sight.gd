extends RefCounted

# 无窗口用场景的真实提交三角面判断视线。透明空气、视距外与隐藏节点不算挡墙。
# 不模拟像素色调、透明混合和屏幕内实际亮度。
var pool: Dictionary = {}
var world: Node3D
var candidates: Array = []
var narrow := 0

func _init(zone: Node3D) -> void:
	world = zone
	for item: MeshInstance3D in world.find_children("*","MeshInstance3D",true,false):
		if not item.mesh or item.material_override!=null:
			continue
		candidates.append(item)

func trace(start: Vector3, target: Vector3, ignore: Node3D = null) -> Dictionary:
	var closest := start.distance_to(target)
	var record := {}
	for node: MeshInstance3D in candidates:
		if not node.is_visible_in_tree() or not node.mesh or (ignore!=null and (node==ignore or ignore.is_ancestor_of(node))):
			continue
		var region := node.get_aabb()
		var view := node.visibility_range_end
		if view>0.0 and start.distance_to(node.to_global(region.get_center()))>view+node.visibility_range_end_margin:
			continue
		var a := node.to_local(start)
		var b := node.to_local(target)
		if region.intersects_segment(a,b)==null:
			continue
		var key := node.mesh.get_instance_id()
		if not pool.has(key):
			pool[key] = node.mesh.get_faces()
		var tris: PackedVector3Array = pool[key]
		for i in range(0,tris.size(),3):
			var p := tris[i]
			var q := tris[i+1]
			var r := tris[i+2]
			if minf(p.y,minf(q.y,r.y))>maxf(a.y,b.y) or maxf(p.y,maxf(q.y,r.y))<minf(a.y,b.y):
				continue
			narrow += 1
			var at: Variant = Geometry3D.segment_intersects_triangle(a,b,p,q,r)
			if at!=null:
				var hit := node.to_global(at)
				var length := start.distance_to(hit)
				if length<closest-0.004:
					closest = length
					record = {"p":hit,"name":str(world.get_path_to(node)),"distance":length,
						"face":[node.to_global(p),node.to_global(q),node.to_global(r)]}
	return record
