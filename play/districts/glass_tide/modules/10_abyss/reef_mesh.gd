extends RefCounted

## 顺时针三角面只生成一次。渲染、静态碰撞、岛内高度查询共用顶点。
const CELL := 8.0
var _cells := {}
var _patches: Array = []
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _solid := 0
var _collides := true
var _sections := PackedVector2Array()
var _growth := PackedVector2Array()
var _root := Vector3.ZERO
var _axis := Vector3.UP
var _size := Vector2.ZERO
var _seed := 0.0


func begin_solid(collides := true) -> void:
	_solid += 1
	_collides = collides
	_size = Vector2.ZERO


# 每根晶柱仅存一套截面与生长坐标；不拆面、不开第二层透明壳。
func begin_prism(collides: bool, root: Vector3, axis: Vector3, radius: float, height: float, spin: float) -> void:
	begin_solid(collides)
	_root = root
	_axis = axis
	_size = Vector2(1.0 / radius, 1.0 / height)
	_seed = fposmod(spin / TAU, 1.0)


func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, outside: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.00000001:
		return
	if n.dot(outside) < 0.0:
		var swap := b
		b = c
		c = swap
		n = -n
	n = n.normalized()
	for v in [a, b, c]:
		_vertices.append(v)
		_normals.append(n)
		_colors.append(tint)
		if _size.x > 0.0:
			var offset: Vector3 = v - _root
			var lengthwise := offset.dot(_axis)
			var radial := offset - _axis * lengthwise
			_sections.append(Vector2(radial.x, radial.z) * _size.x)
			_growth.append(Vector2(lengthwise * _size.y, _seed))
	if not _collides or absf(n.y) < 0.00001:
		return
	var xz := Vector2(a.x, a.z)
	var u := Vector2(b.x, b.z) - xz
	var v := Vector2(c.x, c.z) - xz
	var det := u.cross(v)
	var index := _patches.size()
	_patches.append([xz, Vector2(v.y, -v.x) / det, Vector2(-u.y, u.x) / det,
		a.y, b.y - a.y, c.y - a.y, n.y, _solid])
	var first := Vector2i((xz.min(xz + u).min(xz + v) / CELL).floor())
	var last := Vector2i((xz.max(xz + u).max(xz + v) / CELL).floor())
	for row in range(first.y, last.y + 1):
		for col in range(first.x, last.x + 1):
			var key := Vector2i(col, row)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(index)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, outside: Vector3) -> void:
	tri(a, b, c, tint, outside)
	tri(a, c, d, tint, outside)


func flush(parent: Node3D, label: String, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	if not _sections.is_empty():
		assert(_sections.size() == _vertices.size())
		arrays[Mesh.ARRAY_TEX_UV] = _sections
		arrays[Mesh.ARRAY_TEX_UV2] = _growth
		_sections = PackedVector2Array()
		_growth = PackedVector2Array()
	_size = Vector2.ZERO
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = mesh
	visual.material_override = material
	parent.add_child(visual)
	if _collides:
		var body := StaticBody3D.new()
		body.name = label + "Body"
		parent.add_child(body)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(_vertices)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
	else:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	return visual


func sample(p: Vector3, obstruction: bool):
	var xz := Vector2(p.x, p.z)
	var key := Vector2i((xz / CELL).floor())
	var best := -INF
	# 同一柱中各个闭合实体分别取头顶最近交点。朝下的面表示人在拱下。
	var above := {}
	for index in _cells.get(key, []):
		var t: Array = _patches[index]
		var delta: Vector2 = xz - t[0]
		var u := delta.dot(t[1])
		var v := delta.dot(t[2])
		if u < -0.00002 or v < -0.00002 or u + v > 1.00002:
			continue
		var y: float = t[3] + u * t[4] + v * t[5]
		if obstruction:
			if y > p.y + 0.025 and (not above.has(t[7]) or y < above[t[7]].x):
				above[t[7]] = Vector2(y, t[6])
		elif t[6] > 0.55 and y <= p.y + 0.4:
			best = maxf(best, y)
	if obstruction:
		for hit in above.values():
			if hit.y > 0.0:
				return true
		return false
	return best
