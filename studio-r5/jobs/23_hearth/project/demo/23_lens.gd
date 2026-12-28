extends RefCounted

## 行走用结构碰撞，镜头还须避开檐梁、灯和桌面的细节。
## 仅为镜头附近的分块建三角查询，沿原焦点朝相机缩距，离开后释放。
const RADIUS := 10.0
const OFFSETS := [Vector2.ZERO,Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]
var last := Vector3.INF
var serial := -1
var pool := {}
var targets := []
var fixed := {}
var checks := 0
var clipped := 0
var peak := 0

func _include(node: MeshInstance3D, center: Vector3, moving: bool) -> void:
	if node.mesh == null:
		return
	var transform := node.global_transform
	var box := (transform * node.mesh.get_aabb()).grow(.115)
	if center.distance_squared_to(center.clamp(box.position,box.end)) > RADIUS*RADIUS:
		return
	var id := node.mesh.get_instance_id()
	targets.append([node, id, box, transform.affine_inverse(), moving])
	fixed[id] = true

func _refresh(g, center: Vector3) -> void:
	last = center
	serial = g.metric
	targets.clear()
	fixed.clear()
	for index in g.scenery:
		var kind: String = g.atlas.groups[index].kind
		# 水波、雾汽和洞顶不在可近看的实心遮挡范围。
		if kind not in ["city","close","hero","trim","leaf","deck","artery","border"]:
			continue
		var part: MeshInstance3D = g.scenery[index]
		_include(part,center,false)
		if kind == "close":
			for accessory in part.get_children():
				if accessory is MeshInstance3D:
					_include(accessory,center,true)
	for item in g.samples + g.returns + g.keepsakes + g.offers.values() + g.latches.values():
		_include(item,center,false)
	for id in pool.keys():
		if not fixed.has(id):
			pool.erase(id)

func _query(node: MeshInstance3D, id: int) -> TriangleMesh:
	if not pool.has(id):
		var tree := TriangleMesh.new()
		if not tree.create_from_faces(node.mesh.get_faces()):
			return null
		pool[id] = tree
		peak = maxi(peak,pool.size())
	return pool[id]

func clip(g, center: Vector3, dir: Vector3, distance: float) -> float:
	if g.metric != serial or last.distance_squared_to(center) > 2.25:
		_refresh(g,center)
	var safe := distance
	var side := Vector3.UP.cross(dir).normalized()*.08
	var up := dir.cross(side).normalized()*.052
	for entry in targets:
		if not is_instance_valid(entry[0]):
			continue
		var node: MeshInstance3D = entry[0]
		if not node.visible:
			continue
		var box: AABB = entry[2]
		var inv: Transform3D = entry[3]
		if entry[4]:
			box = (node.global_transform * node.mesh.get_aabb()).grow(.115)
			inv = node.global_transform.affine_inverse()
		if box.intersects_segment(center, center+dir*safe) == null:
			continue
		var tree := _query(node,entry[1])
		if tree == null:
			continue
		var start := inv*center
		for offset in OFFSETS:
			var tip: Vector3 = center + dir*safe + side*offset.x + up*offset.y
			var hit := tree.intersect_segment(start,inv*tip)
			checks += 1
			if hit.is_empty():
				continue
			var point: Vector3 = node.global_transform * hit.position
			var hit_distance := (point-center).dot(dir)
			if hit_distance > .001 and hit_distance < safe:
				safe = maxf(.15,hit_distance-.13)
	if safe < distance:
		clipped += 1
	return safe
