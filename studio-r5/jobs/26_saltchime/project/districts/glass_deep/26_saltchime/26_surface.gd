extends RefCounted
## 以八米分桶只是三角形检索加速。没有高度图；同一格可含任意多个 Y 层。

const STEP := 8.0
const MARGIN := 0.002
var faces := PackedVector3Array()
var cells := {}
var blocks := []
var circles := []
var collision_count := [0,0]
var waters := []
var layout: Dictionary
var space: Node3D
var solid: StaticBody3D
var ground: StaticBody3D
var pools: StaticBody3D

func make_body(label: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = layer
	body.collision_mask = 0
	space.add_child(body)
	return body

func configure(parent: Node3D, data: Dictionary) -> void:
	layout = data
	space = parent
	ground = make_body("26_行走层",1)
	solid = make_body("26_岩壁与器物",2)
	pools = make_body("26_余卤",2)
	for pond in layout.pools:
		var body := CollisionShape3D.new()
		body.name = "26_水线%d" % pond.i
		body.disabled = true
		body.position = vec(pond.p)
		pools.add_child(body)
		waters.append({"shape":body,"water":-1,"outline":PackedVector2Array()})

static func vec(a: Array, start: int = 0) -> Vector3:
	return Vector3(a[start],a[start+1],a[start+2])

static func cell(v: Vector3) -> Vector2i:
	return Vector2i(floori(v.x / STEP),floori(v.z / STEP))

func index_triangles(points: PackedVector3Array) -> void:
	var base := faces.size()
	faces.append_array(points)
	for i in range(0,points.size(),3):
		var a := points[i]
		var b := points[i+1]
		var c := points[i+2]
		var first := cell(a.min(b.min(c)))
		var last := cell(a.max(b.max(c)))
		for z in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				var key := Vector2i(x,z)
				if not cells.has(key):
					cells[key] = []
				cells[key].append(base+i)

func add_piece(key: String, metadata: Array, raw: PackedByteArray, xf: Transform3D) -> void:
	var off := 0
	for kind in 2:
		var count := int(metadata[1][kind])
		if count == 0:
			continue
		var end := off + count*12
		var coordinates := raw.slice(off,end).to_float32_array()
		var points := PackedVector3Array()
		points.resize(count)
		for i in count:
			points[i] = xf * Vector3(coordinates[i*3],coordinates[i*3+1],coordinates[i*3+2])
		var form := ConcavePolygonShape3D.new()
		form.backface_collision = true
		form.set_faces(points)
		var cs := CollisionShape3D.new()
		cs.name = key+"_碰撞"+str(kind)+"_"+str(collision_count[kind])
		cs.shape = form
		if kind == 0:
			ground.add_child(cs)
			index_triangles(points)
		else:
			solid.add_child(cs)
		collision_count[kind] += count/3
		off = end
	var factor := xf.basis.get_scale().x
	for row in metadata[2]:
		var shape := Transform3D(xf.basis*Basis(Vector3.UP,row[6]),xf*vec(row))
		blocks.append([shape.affine_inverse(),Vector3(row[3],row[5],row[4]),shape.origin])
	for row in metadata[3]:
		circles.append([xf * vec(row),row[3]*factor,row[4]*factor])

func waterline(i: int, depth: int) -> void:
	var record: Dictionary = waters[i]
	if depth == record.water:
		return
	record.water = depth
	var body: CollisionShape3D = record.shape
	body.disabled = depth <= 0
	if depth <= 0:
		record.outline.clear()
		return
	var poly := PackedVector2Array()
	var factor := .49+.437*depth/9.
	for xy in layout.pools[i].edge:
		poly.append(Vector2(xy[0],xy[1])*factor)
	var wall := PackedVector3Array()
	for j in poly.size():
		var a := poly[j]
		var b := poly[(j+1)%poly.size()]
		var q := Vector3(a.x,-.41,a.y)
		var r := Vector3(b.x,-.41,b.y)
		var d := Vector3.UP*.91
		wall.append_array([q,q+d,r,r,q+d,r+d])
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(wall)
	body.shape = form
	record.outline = poly
	body.disabled = false

func height(q: Vector3) -> float:
	if not q.is_finite():
		return -INF
	var here: Array = cells.get(cell(q),[])
	var best := -INF
	var score := INF
	for k in here:
		var a := faces[k]
		var u := faces[k+1]-a
		var v := faces[k+2]-a
		var det := u.x*v.z-u.z*v.x
		if absf(det)<.000001:
			continue
		var d := q-a
		var b := (d.x*v.z-d.z*v.x)/det
		var c := (d.z*u.x-d.x*u.z)/det
		if b < -MARGIN*.1 or c < -MARGIN*.1 or b+c>1.+MARGIN*.1:
			continue
		var y := a.y+b*u.y+c*v.y
		if y > q.y+1.05:
			continue
		var gap := absf(y-q.y)
		if gap<score:
			best = y
			score = gap
	return best

func obstructed(p: Vector3, margin: float = 0.) -> bool:
	for item in blocks:
		if p.distance_squared_to(item[2]) > 256.:
			continue
		var q: Vector3 = item[0]*p
		var dim: Vector3 = item[1]
		if q.y < dim.y and q.y > -1.73 and absf(q.x) <= dim.x+margin and absf(q.z) <= dim.z+margin:
			return true
	for item in circles:
		var q: Vector3 = p-item[0]
		if q.y < item[2] and q.y > -1.73 and q.x*q.x+q.z*q.z <= (item[1]+margin)*(item[1]+margin):
			return true
	for record in waters:
		if record.water <= 0:
			continue
		var q: Vector3 = p-record.shape.position
		if absf(q.x) < 6. and absf(q.z) < 6. and absf(q.y)<1. and Geometry2D.is_point_in_polygon(Vector2(q.x,q.z),record.outline):
			return true
	return false
