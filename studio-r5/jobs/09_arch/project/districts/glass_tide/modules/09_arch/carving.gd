extends RefCounted
## 鲸鸣石门近景约定
## 泊位沿桩灯进汤铺，再循西崖折阶上回廊。海门中轴留白，东崖飞瀑偏置。
## 低潮岩根染青，片岩断口泛盐，油木顺纹磨亮。灯火只照泊位、门洞和铜钟。
## 低配保留可走面与航标。所有近景在同一个局部坐标系雕刻，碰撞随母件放置。

var points := PackedVector3Array()
var colors := PackedColorArray()
var normals := PackedVector3Array()
var coords := PackedVector2Array()
var distant := false


func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color,
		u := Vector2.ZERO, v := Vector2.RIGHT, w := Vector2.ONE) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.000000001:
		return
	n = n.normalized()
	points.append(a)
	points.append(b)
	points.append(c)
	coords.append(u)
	coords.append(v)
	coords.append(w)
	for i in 3:
		normals.append(n)
		colors.append(tint)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		u := Vector2.ZERO, v := Vector2.RIGHT, w := Vector2.ONE, t := Vector2.DOWN) -> void:
	triangle(a, b, c, tint, u, v, w)
	triangle(a, c, d, tint, u, w, t)


## 沿任意轴车削。每个截面用轴向比例和半径描述，支持绳、铜箍、钟口和桩帽。
func lathe(a: Vector3, b: Vector3, profile: Array, tint: Color, sides := 10, caps := true,
		head_grade := 0.0) -> void:
	if distant:
		sides = clampi(ceili(sides * 0.55), 4, 12)
	var axis := (b - a).normalized()
	var ex := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.BACK).normalized()
	var ez := axis.cross(ex)
	for i in sides:
		var angle := TAU * i / sides
		var next := TAU * (i + 1) / sides
		var r := ex * cos(angle) + ez * sin(angle)
		var s := ex * cos(next) + ez * sin(next)
		var head_r := r + Vector3.UP * r.x * head_grade
		var head_s := s + Vector3.UP * s.x * head_grade
		for j in range(1, profile.size()):
			var lo: Vector2 = profile[j - 1]
			var hi: Vector2 = profile[j]
			var l := a.lerp(b, lo.x)
			var h := a.lerp(b, hi.x)
			var final_ring := j == profile.size()-1
			quad(l + r * lo.y, h + (head_r if final_ring else r) * hi.y,
				h + (head_s if final_ring else s) * hi.y, l + s * lo.y, tint)
		if caps and i > 0 and i < sides - 1:
			var foot: float = profile[0].y
			var lip: float = profile[-1].y
			triangle(a + ex * foot, a + r * foot, a + s * foot, tint.darkened(0.16))
			var head_ex := ex + Vector3.UP * ex.x * head_grade
			triangle(b + head_ex * lip, b + head_s * lip, b + head_r * lip, tint.lightened(0.08))


func rod(a: Vector3, b: Vector3, radius: float, tint: Color, sides := 7, caps := true) -> void:
	if radius <= 0.1:
		sides = mini(sides, 5)
	lathe(a, b, [Vector2(0, radius), Vector2(1, radius)], tint, sides, caps)


func cable(a: Vector3, b: Vector3, sag: float, radius: float, tint: Color) -> void:
	var start := a
	for i in range(1, 9):
		var f := i / 8.0
		var end := a.lerp(b, f) + Vector3.DOWN * (4.0 * sag * f * (1.0 - f))
		rod(start, end, radius, tint, 5, false)
		start = end


## 板端倒棱，UV 以米计，长轴始终沿纹理。局部正 Z 为板宽方向。
func board(center: Vector3, size: Vector3, tint: Color, turn := false) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var cut := minf(0.09, minf(x, z) * 0.22)
	var ring := [Vector2(-x + cut, -z), Vector2(x - cut, -z), Vector2(x, -z + cut),
		Vector2(x, z - cut), Vector2(x - cut, z), Vector2(-x + cut, z),
		Vector2(-x, z - cut), Vector2(-x, -z + cut)]
	var top := center + Vector3.UP * size.y * 0.5
	var down := Vector3.DOWN * size.y
	var grain := Vector2(center.x, center.z) * 3.71
	var first := top + (Vector3(z, 0, -x + cut) if turn else Vector3(-x + cut, 0, -z))
	for i in 8:
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % 8]
		var a := top + (Vector3(-p.y, 0, p.x) if turn else Vector3(p.x, 0, p.y))
		var b := top + (Vector3(-q.y, 0, q.x) if turn else Vector3(q.x, 0, q.y))
		if i > 0 and i < 7:
			triangle(first, a, b, tint, grain + ring[0], grain + p, grain + q)
			triangle(first + down, b + down, a + down, tint.darkened(0.3),
				grain + ring[0], grain + q, grain + p)
		quad(b, a, a + down, b + down, tint.darkened(0.22),
			grain + q, grain + p, grain + p + Vector2.DOWN * size.y, grain + q + Vector2.DOWN * size.y)


func as_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coords
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func bake(parent: Node3D, label: String, material: Material, solid := false) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = as_mesh()
	visual.material_override = material
	parent.add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.name = label + "Body"
		var shape := CollisionShape3D.new()
		var hull := ConcavePolygonShape3D.new()
		hull.backface_collision = true
		hull.set_faces(points)
		shape.shape = hull
		body.add_child(shape)
		parent.add_child(body)
	return visual
