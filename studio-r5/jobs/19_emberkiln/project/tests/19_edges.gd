extends RefCounted

const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const EXPECT := {
	"D18_19":[Vector3(2048,-252,-3680),Vector3.LEFT],
	"D19_20":[Vector3(6144,-288,-3936),Vector3.RIGHT],
	"D19_24":[Vector3(3808,-300,-2048),Vector3.BACK]
}
const SHAPE := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]

static func audit(ground: RefCounted, id: String) -> Array[String]:
	var faults: Array[String] = []
	var shore: Vector3 = EXPECT[id][0]
	var normal: Vector3 = EXPECT[id][1]
	var tangent := Vector3.RIGHT if id == "D19_24" else Vector3.BACK
	var board: MeshInstance3D = ground.seam_nodes[id]
	var geom: ArrayMesh = board.mesh
	var arrays := geom.surface_get_arrays(0)
	if geom.surface_get_material(0).resource_name != "deep_slate_01":
		faults.append(id+" 接缝材质")
	var grid := {}
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for j in range(verts.size()):
		# 先减去岸线，保留单精度顶点上 1 毫米的差异。
		var relative := verts[j] + (board.position-shore)
		var depth := -relative.dot(normal)
		if depth < -0.0001:
			faults.append(id+" 地坪越界")
		if absf(depth) < 0.0001 or absf(depth-16.0)<0.0001:
			var offset := relative.dot(tangent)
			grid[Vector2i(roundi(offset),roundi(depth))] = true
			if absf(relative.y)>0.00012:
				faults.append("%s 地坪 顶点 %d 偏移 %.3f 内距 %.3f ΔY=%+.3f mm" % [id,j,offset,depth,relative.y*1000.0])
			if norms[j].dot(Vector3.UP)<0.99999:
				faults.append("%s 法线 %d" % [id,j])
	for depth in [0,16]:
		for offset in [-6,-3,0,3,6]:
			if not grid.has(Vector2i(offset,depth)):
				faults.append("%s 缺地坪采样 %d / %d" % [id,offset,depth])
	var real: PackedVector3Array = ground.seam_shapes[id].shape.get_faces()
	if real.size() != verts.size():
		faults.append(id+" 物理面顶点数")
	for p in real:
		var r: Vector3 = p + (board.position-shore)
		if -r.dot(normal)<=16.0 and absf(r.y)>0.00012:
			faults.append(id+" 碰撞接应段非水平")
	var arch: MeshInstance3D = ground.doors[id][2]
	var section: PackedVector3Array = arch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for depth in [0.0,16.0]:
		for xy in SHAPE:
			var expected: Vector3 = tangent * xy.x + Vector3.UP*xy.y - normal*depth
			if not section.has(expected):
				faults.append("%s 缺拱点 %s" % [id,expected])
	for v in section:
		if v.dot(normal)>0.0001:
			faults.append(id+" 拱越界")
	return faults

static func deform(ground: RefCounted, id: String) -> Array[String]:
	var board: MeshInstance3D = ground.seam_nodes[id]
	var original: ArrayMesh = board.mesh
	var damaged := ArrayMesh.new()
	var surface := original.surface_get_arrays(0)
	var verts: PackedVector3Array = surface[Mesh.ARRAY_VERTEX].duplicate()
	var at := -1
	for j in range(verts.size()):
		if (verts[j]+board.position).distance_to(EXPECT[id][0]) < 0.0001:
			at = j
			break
	if at < 0:
		return ["无法选择故障顶点"]
	verts[at].y += 0.001
	surface[Mesh.ARRAY_VERTEX] = verts
	damaged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	damaged.surface_set_material(0,original.surface_get_material(0))
	board.mesh = damaged
	var result := audit(ground,id)
	board.mesh = original
	return result
