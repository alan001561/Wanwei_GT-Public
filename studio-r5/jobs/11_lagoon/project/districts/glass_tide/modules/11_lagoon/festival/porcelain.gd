extends RefCounted

## One indexed surface per finish. No CSG, per-prop nodes or external textures.
var positions := PackedVector3Array()
var colors := PackedColorArray()
var normals := PackedVector3Array()
var st := PackedVector2Array()
var indices := PackedInt32Array()

func point(p: Vector3, n: Vector3, tint: Color, uv := Vector2.ZERO) -> void:
	positions.append(p)
	normals.append(n)
	colors.append(tint)
	st.append(uv)

func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	var i := positions.size()
	point(a, n, ca)
	point(b, n, cb, Vector2.RIGHT)
	point(c, n, cc, Vector2.ONE)
	indices.append_array(PackedInt32Array([i,i+1,i+2]))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, lo: Color, hi: Color) -> void:
	if a == b:
		tri(a,c,d,lo,hi,hi)
		return
	if c == d:
		tri(a,b,c,lo,lo,hi)
		return
	var n := (c-a).cross(b-d).normalized()
	if n.is_zero_approx():
		return
	var i := positions.size()
	point(a, n, lo)
	point(b, n, lo, Vector2.RIGHT)
	point(c, n, hi, Vector2.ONE)
	point(d, n, hi, Vector2.DOWN)
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func grid(start: int, width: int, rows: int, flip := false) -> void:
	for k in rows:
		for j in width:
			var i := start + k*(width+1) + j
			var t := i + width+1
			if flip:
				indices.append_array(PackedInt32Array([i,t+1,i+1,i,t,t+1]))
			else:
				indices.append_array(PackedInt32Array([i,i+1,t+1,i,t+1,t]))

func stem(a: Vector3, b: Vector3, r: float, s: float, low: Color, high: Color, count := 6) -> void:
	var tangent := (b-a).normalized()
	if tangent.is_zero_approx():
		return
	var x := tangent.cross(Vector3.RIGHT if absf(tangent.x)<0.9 else Vector3.UP).normalized()
	var z := x.cross(tangent)
	var start := positions.size()
	for i in count+1:
		var t := TAU*i/count
		var dir := x*cos(t)+z*sin(t)
		var n := (dir+tangent*((r-s)/a.distance_to(b))).normalized()
		point(a + dir*r,n,low)
		point(b + dir*s,n,high,Vector2.DOWN)
		if i:
			var j := start + i*2
			indices.append_array(PackedInt32Array([j-2,j,j+1]))
			if s > 0.0:
				indices.append_array(PackedInt32Array([j-2,j+1,j-1]))

func lathe(base: Vector3, rings: Array, tones: Array, sides := 12, scale := Vector3.ONE, phase := 0.0) -> void:
	for k in range(1,rings.size()):
		var a: Vector2 = rings[k-1]
		var b: Vector2 = rings[k]
		var last := Vector3(cos(phase),0,sin(phase))*scale
		var lo := base + Vector3.UP*a.y*scale.y
		var hi := base + Vector3.UP*b.y*scale.y
		for j in range(1,sides+1):
			var t := phase + TAU*j/sides
			var dir := Vector3(cos(t),0,sin(t))*scale
			quad(lo+last*a.x,lo+dir*a.x,hi+dir*b.x,hi+last*b.x,tones[k-1],tones[k])
			last = dir

func mount(root: Node3D, title: String, finish: Material, shadows := true) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = st
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,finish)
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	if not shadows:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(item)
	return item
