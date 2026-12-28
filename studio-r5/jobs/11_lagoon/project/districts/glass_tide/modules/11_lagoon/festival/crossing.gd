extends RefCounted

## Coordinates are metres in Island. All meshes and query triangles use these same points.
const HUB := Vector3(-474, 2.45, 9978)
const TEA := Vector3(-490, 3.95, 9953)
const HUB_HALF := 4.51453
const TEA_HALF := 6.15
const WIDTH := 1.87
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ENTRY := [
	Vector3(-469, 1.70, 9990.4), Vector3(-469, 1.70, 9988.95),
	Vector3(-469.38, 1.74, 9987.85), Vector3(-470.63, 1.86, 9986.43),
	Vector3(-472.40, 2.06, 9985.28), Vector3(-473.65, 2.28, 9984.08),
	HUB + Z * HUB_HALF,
]
const WEST := [
	HUB - X * HUB_HALF, Vector3(-482.30, 2.63, 9977.6),
	Vector3(-486.55, 2.99, 9976.15), Vector3(-490.78, 3.25, 9975.1),
	Vector3(-495.08, 3.48, 9974.55), Vector3(-499.25, 4.09, 9973.10),
	Vector3(-502.66, 4.84, 9970.32), Vector3(-504.65, 5.29, 9966.95),
	Vector3(-505.07, 5.42, 9962.9), Vector3(-503.97, 5.14, 9958.85),
	Vector3(-501.55, 4.57, 9955.66), Vector3(-498.93, 4.10, 9953.55),
	TEA - X * TEA_HALF,
]
const EAST := [
	TEA + X * TEA_HALF, Vector3(-480.4, 4.16, 9953.0),
	Vector3(-477.05, 4.71, 9954.3), Vector3(-474.67, 5.13, 9957.3),
	Vector3(-473.80, 5.19, 9961.05), Vector3(-474.24, 4.70, 9965.33),
	Vector3(-475.10, 3.82, 9969.25), Vector3(-474.74, 3.01, 9971.68),
	HUB - Z * HUB_HALF,
]

var strips: Array[Array] = []
var panels: Array[PackedVector3Array] = []
var edge: Array[Vector4] = []
var piers: Array[Vector3] = []
var platform_start := 0
var bank := PackedVector2Array()
var outcrops: Array[Vector4] = []

func _init() -> void:
	for i in 72:
		var v := water_edge(TAU*i/72)*1.09
		bank.append(Vector2(-495+v.x,9950+v.z))
	for path in [ENTRY, WEST, EAST]:
		_strip(path)
	platform_start = edge.size()
	_octagon(HUB, HUB_HALF, [0])
	_octagon(TEA, TEA_HALF, [2, 6])

func trail() -> PackedVector3Array:
	var points := PackedVector3Array(ENTRY)
	points.push_back(HUB)
	points.append_array(PackedVector3Array(WEST))
	points.push_back(TEA)
	return points

func vista() -> PackedVector3Array:
	var foot := WEST[5] + Vector3(0.69,0,-1.00)
	foot.y = height(foot)
	return PackedVector3Array([foot + U * 1.69, Vector3(-494.6, 6.16, 9951.0)])

static func radial(t: float) -> Vector3:
	return X * cos(t) + Z * sin(t)

static func water_edge(t: float) -> Vector3:
	return radial(t)*Vector3(30,1,29)*(1.0+0.026*sin(5*t)+0.039*cos(8*t+0.62))

static func side(v: Vector3) -> Vector3:
	return U.cross(v).normalized()

func _strip(path: Array) -> void:
	var rows := []
	for i in path.size():
		var a: Vector3 = path[i]
		var e := side(path[mini(i+1, path.size()-1)] - a) if i < path.size()-1 else Z
		var s := side(a - path[i-1]) if i else e
		if path == ENTRY and i == path.size()-1:
			e = -X
		elif path == EAST and i == path.size()-1:
			e = X
		elif path == WEST and (i == 0 or i == path.size()-1):
			e = Z if i == 0 else -Z
			s = e
		if i == path.size()-1:
			s = e
		var offset := (s+e) * (WIDTH / (1.0 + s.dot(e)))
		var row := PackedVector3Array([a-offset, a+offset])
		if i:
			var prev: PackedVector3Array = rows.back()
			panels.append(PackedVector3Array([prev[0], prev[1], row[1], row[0]]))
			if path != ENTRY or i > 1:
				_rail(prev[0], row[0])
				_rail(prev[1], row[1])
		rows.push_back(row)
	strips.append(rows)

func _rail(a: Vector3, b: Vector3) -> void:
	edge.append(Vector4(a.x, a.z, b.x, b.z))

func _octagon(center: Vector3, apothem: float, closed: Array) -> void:
	for i in 8:
		var axis := radial(PI*i/4.0)
		var wing := side(axis) * apothem * tan(PI/8)
		var a := center + axis*apothem - wing
		var b := center + axis*apothem + wing
		var open := i%2 == 0 and not closed.has(i)
		var gap := side(axis) * WIDTH
		# A flush bridge/hub joint must not generate a zero-length fence.
		if open:
			var d := center + axis*apothem
			if wing.length() > WIDTH+0.001:
				_rail(a, d-gap)
				_rail(d+gap, b)
		else:
			_rail(a, b)
		if center == TEA:
			piers.append(center + (a-center).normalized()*4.92)

func height(p: Vector3) -> float:
	if _inside_octagon(p, HUB, HUB_HALF):
		return HUB.y
	if _inside_octagon(p, TEA, TEA_HALF):
		return TEA.y
	for q in panels:
		var y := _triangle(p, q[0], q[1], q[2])
		if y != -INF:
			return y
		y = _triangle(p, q[0], q[2], q[3])
		if y != -INF:
			return y
	return -INF

static func _inside_octagon(p: Vector3, c: Vector3, r: float) -> bool:
	var x := absf(p.x-c.x)
	var z := absf(p.z-c.z)
	return maxf(x, z) <= r+0.002 and x+z <= r*sqrt(2.0)+0.003

static func _triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var u := Vector2(b.x-a.x, b.z-a.z)
	var v := Vector2(c.x-a.x, c.z-a.z)
	var w := Vector2(p.x-a.x, p.z-a.z)
	var area := u.cross(v)
	var s := w.cross(v)/area
	var t := u.cross(w)/area
	if s < -0.001 or t < -0.001 or t+s > 1.001:
		return -INF
	return a.y + (b.y-a.y)*s + (c.y-a.y)*t

func obstructed(p: Vector3) -> bool:
	# Only the edge of the new walkway and the raised basin are hazards.
	# Never cover the market deck; the first 90 cm lap its edge at identical y.
	if p.z >= 9989.5 or p.x < -535 or p.x > -458 or p.z < 9911:
		return false
	var point := Vector2(p.x, p.z)
	if height(p) != -INF:
		if point.distance_squared_to(Vector2(TEA.x,TEA.z+4.36)) < 1.36*1.36:
			return true
		for column in piers:
			if point.distance_squared_to(Vector2(column.x, column.z)) < 0.63*0.63:
				return true
		for r in edge:
			var a := Vector2(r.x, r.y)
			var b := Vector2(r.z, r.w)
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < 0.37*0.37:
				return true
		return false
	if Geometry2D.is_point_in_polygon(point,bank):
		return true
	for rock in outcrops:
		if absf(p.x-rock.x) <= rock.z and absf(p.z-rock.y) <= rock.w:
			var d := Vector2((p.x-rock.x)/rock.z,(p.z-rock.y)/rock.w)
			if d.length_squared() <= 1.0:
				return true
	# Keep an apron along the two bridge ends projecting past the basin.
	for i in range(1,ENTRY.size()):
		var start: Vector3 = ENTRY[i-1]
		var end: Vector3 = ENTRY[i]
		var q := Geometry2D.get_closest_point_to_segment(point,Vector2(start.x,start.z),Vector2(end.x,end.z))
		if q.distance_squared_to(point) < 2.56*2.56:
			return true
	return point.distance_squared_to(Vector2(HUB.x,HUB.z)) < 5.5*5.5
