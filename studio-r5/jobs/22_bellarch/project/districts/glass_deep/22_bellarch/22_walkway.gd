extends RefCounted
## 桥、滩、外梯、码头和接缝共享同一份三角形。16 米查询桶仅用于检索。

const CELL := 16.0
var floors := PackedVector3Array()
var walls := PackedVector3Array()
var spans: Array = []
var bins: Dictionary = {}
var wall_bins: Dictionary = {}
var flags: Array[String] = []
var yielded := 0
var wall_start := 0
var bodies: Array[StaticBody3D] = []

static func _key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func _mark(index: Dictionary, lo: Vector3, hi: Vector3, n: int) -> void:
	var a := _key(lo-Vector3.ONE*.001)
	var b := _key(hi+Vector3.ONE*.001)
	for i in range(a.x,b.x+1):
		for j in range(a.y,b.y+1):
			var key := Vector2i(i,j)
			if not index.has(key):
				index[key] = []
			index[key].append(n)

func tri(a: Vector3, b: Vector3, c: Vector3, id: String) -> void:
	var area := (c-a).cross(b-a).y
	if absf(area)<.000001:
		return
	_mark(bins,a.min(b).min(c),a.max(b).max(c),floors.size())
	floors.push_back(a)
	floors.push_back(b if area>0 else c)
	floors.push_back(c if area>0 else b)
	flags.append(id)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, id := "22_bellarch/deck") -> void:
	tri(a,b,c,id)
	tri(a,c,d,id)

func rect(x0: float, x1: float, z0: float, z1: float, h: float, id := "22_bellarch/deck") -> void:
	quad(Vector3(x0,h,z0),Vector3(x1,h,z0),Vector3(x1,h,z1),Vector3(x0,h,z1),id)

func wall(a: Vector3, b: Vector3, height: float, half := .07) -> void:
	if (b-a).length_squared()<.00001:
		return
	var w := Vector3.UP*height
	var n := (b-a).cross(Vector3.UP).normalized()*half
	if n.length_squared() < .0000001:
		return
	_mark(wall_bins,a.min(b)-Vector3.ONE*(half+.5),a.max(b)+Vector3.ONE*(half+.5),spans.size())
	spans.append([a,b,height,half])
	for s in [1.0,-1.0]:
		var t: Vector3 = n*s
		walls.append_array(PackedVector3Array([a+t,b+t,b+t+w,a+t,b+t+w,a+t+w]))
	walls.append_array(PackedVector3Array([a+n,a-n,a-n+w,a+n,a-n+w,a+n+w,b+n,b-n,b-n+w,b+n,b-n+w,b+n+w]))

func solid(x: float, z: float, y: float, w: float, d: float, h: float) -> void:
	if w < d:
		wall(Vector3(x,y,z-d*.5),Vector3(x,y,z+d*.5),h,w*.5)
	else:
		wall(Vector3(x-w*.5,y,z),Vector3(x+w*.5,y,z),h,d*.5)

func commit(parent: Node3D, tag: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "22_实面_"+tag
	body.collision_layer = 1
	body.collision_mask = 0
	for i in 2:
		var data := floors.slice(yielded) if i==0 else walls.slice(wall_start)
		if data.is_empty():
			continue
		var collider := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(data)
		collider.name = "22_行路" if i==0 else "22_阻挡"
		collider.shape = shape
		body.add_child(collider)
	yielded = floors.size()
	wall_start = walls.size()
	parent.add_child(body)
	bodies.append(body)
	return body

func _height(p: Vector3, ind: int) -> float:
	var a := floors[ind]
	var b := floors[ind+1]-a
	var c := floors[ind+2]-a
	var d := p-a
	var delta := b.x*c.z-b.z*c.x
	var u := (d.x*c.z-d.z*c.x)/delta
	var v := (b.x*d.z-b.z*d.x)/delta
	if u<-.00002 or v<-.00002 or u+v>1.00002:
		return -INF
	return a.y+u*b.y+v*c.y

func height(p: Vector3, rise := 1.15, fall := 4.25) -> float:
	var h := -INF
	for ind in bins.get(_key(p),[]):
		var y := _height(p,ind)
		if y >= p.y-fall and y <= p.y+rise and absf(y-p.y) < absf(h-p.y):
			h = y
	return h

func obstructed(p: Vector3, radius := .32) -> bool:
	var s := Vector2(p.x,p.z)
	for i in wall_bins.get(_key(p),[]):
		var span: Array = spans[i]
		var a: Vector3 = span[0]
		var b: Vector3 = span[1]
		var v := Vector2(b.x-a.x,b.z-a.z)
		var w := s-Vector2(a.x,a.z)
		var t := clampf(w.dot(v)/v.length_squared(),0,1)
		var y := lerpf(a.y,b.y,t)
		if p.y + 1.78 < y or p.y > y+float(span[2])-.03:
			continue
		# 与上方矩形侧壁一致。端点只加胶囊半径，桌宽不向长边外延伸。
		var axis := v.normalized()
		var past := absf((w-v*t).dot(axis))
		var clearance := maxf(0,absf(w.cross(axis))-float(span[3]))
		if past*past+clearance*clearance < radius*radius:
			return true
	return false
