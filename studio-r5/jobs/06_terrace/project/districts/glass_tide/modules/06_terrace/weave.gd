extends RefCounted

## 小坐标建模。按材质合批，三角形同时供显示、碰撞和分层落脚查询使用。
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var cells := {}

func tri(a: Vector3, b: Vector3, c: Vector3, ink: Color, fade := 1.0) -> void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	colors.append(ink)
	colors.append(ink.lightened(0.035))
	colors.append(ink.darkened(0.045))
	uv.append(Vector2(0, 0))
	uv.append(Vector2(1, 0))
	uv.append(Vector2(1, fade))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color) -> void:
	tri(a, b, c, ink)
	tri(a, c, d, ink)
	uv[uv.size()-2] = Vector2.ONE
	uv[uv.size()-1] = Vector2(0, 1)

func mapped(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color,
		start: Vector2, end: Vector2) -> void:
	var i := vertices.size()
	quad(a,b,c,d,ink)
	uv[i] = start
	uv[i+1] = Vector2(end.x,start.y)
	uv[i+2] = end
	uv[i+3] = start
	uv[i+4] = end
	uv[i+5] = Vector2(start.x,end.y)
	for j in range(i,i+6):
		colors[j] = ink

func rod(a: Vector3, b: Vector3, r: float, tip: float, ink: Color, n := 6, cap := true) -> void:
	var axis := (b-a).normalized()
	var s := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var t := axis.cross(s)
	for j in n:
		var u := s*cos(TAU*j/n) + t*sin(TAU*j/n)
		var v := s*cos(TAU*(j+1)/n) + t*sin(TAU*(j+1)/n)
		quad(a+r*u, b+tip*u, b+tip*v, a+r*v, ink.lightened((j%3)*0.033))
		if cap:
			tri(b, b+tip*v, b+tip*u, ink)
			tri(a, a+r*u, a+r*v, ink)

func leaf(a: Vector3, b: Vector3, w: float, ink: Color) -> void:
	var mid := a.lerp(b, 0.43) + Vector3.UP*w
	var side := (b-a).cross(Vector3.UP).normalized()*w
	var i := uv.size()
	tri(a, mid+side, b, ink)
	tri(a, b, mid-side, ink.darkened(0.13))
	uv[i+1] = Vector2(0.43,1)
	uv[i+2] = Vector2.RIGHT
	uv[i+5] = Vector2(0.43,-1)

func finish(parent: Node3D, label: String, mat: Material, collision := false) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in vertices.size():
		surface.set_color(colors[i])
		surface.set_uv(uv[i])
		surface.add_vertex(vertices[i])
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = surface.commit()
	node.material_override = mat
	parent.add_child(node)
	if collision:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		# 岛内一万米处的单精度射线可在拼边舍入到相邻三角形外。
		# 仅为步道碰撞外扩约 2 毫米。显示网和分层查询仍共用原顶点。
		var faces := vertices.duplicate()
		if not cells.is_empty():
			for i in range(0,faces.size(),3):
				var center := (vertices[i]+vertices[i+1]+vertices[i+2])/3.0
				for j in range(i,i+3):
					faces[j] += (vertices[j]-center).normalized()*0.003
		shape.set_faces(faces)
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		hit.shape = shape
		node.add_child(body)
		body.add_child(hit)
	return node

func index_steps() -> void:
	# 把共享顶点对齐到岛内坐标的浮点精度，避免狭缝落在物理量化点两侧。
	for j in vertices.size():
		vertices[j] = vertices[j].snapped(Vector3(1.0/1024,0.0001,1.0/1024))
	for i in range(0, vertices.size(), 3):
		var low := vertices[i].min(vertices[i+1]).min(vertices[i+2])
		var high := vertices[i].max(vertices[i+1]).max(vertices[i+2])
		for x in range(floori(low.x/4), floori(high.x/4)+1):
			for z in range(floori(low.z/4), floori(high.z/4)+1):
				var key := Vector2i(x,z)
				if not cells.has(key):
					cells[key] = []
				cells[key].append(i)

func top(p: Vector3, ceiling: float) -> float:
	var height := -INF
	for i in cells.get(Vector2i(floori(p.x/4),floori(p.z/4)), []):
		var a := vertices[i]
		var u := vertices[i+1]-a
		var v := vertices[i+2]-a
		var d := p-a
		var det := u.x*v.z-u.z*v.x
		if absf(det) < 0.00001:
			continue
		var f := (d.x*v.z-d.z*v.x)/det
		var g := (u.x*d.z-u.z*d.x)/det
		if minf(f,g) >= -0.0001 and f+g <= 1.0001:
			var y := a.y+f*u.y+g*v.y
			if y <= ceiling:
				height = maxf(height,y)
	return height
