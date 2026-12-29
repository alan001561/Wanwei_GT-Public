extends RefCounted
## 可行走面的岛内查询。与物理的 ConcavePolygonShape3D 使用完全相同的顶点。

const SHIFT := Vector3(-8192,0,8192)
const CELL := 16.0
const TOLERANCE := 0.00024
var faces: PackedVector3Array
var cells: Dictionary = {}
var obstacles: Array = []
var walls: Dictionary = {}

func _init(data) -> void:
	faces=data.floor_faces
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		var start := a.min(b).min(c)
		var end := a.max(b).max(c)
		for x in range(floori((start.x-.001)/CELL),floori((end.x+.001)/CELL)+1):
			for z in range(floori((start.z-.001)/CELL),floori((end.z+.001)/CELL)+1):
				var key := Vector2i(x,z)
				if not cells.has(key):
					cells[key]=[]
				cells[key].append(i)
	for row in data.atlas.solids:
		var c := vec(row[1])
		var extent := vec(row[2])*.5
		var idx := obstacles.size()
		obstacles.append([row[0],c,extent,Basis(Vector3.UP,-float(row[3]))])
		var radius := extent.length()+.5
		for x in range(floori((c.x-radius)/CELL),floori((c.x+radius)/CELL)+1):
			for z in range(floori((c.z-radius)/CELL),floori((c.z+radius)/CELL)+1):
				var key := Vector2i(x,z)
				if not walls.has(key):
					walls[key]=[]
				walls[key].append(idx)

static func vec(t) -> Vector3:
	return Vector3(t[0],t[1],t[2])

static func contains(p: Vector3) -> bool:
	return p.is_finite() and p.x>=-10240 and p.x< -6144 and p.z>=6144 and p.z<10240 and p.y>=-680 and p.y< -96

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

func floor_at(p: Vector3, allow_seam := false) -> float:
	if not contains(p) and not allow_seam:
		return -INF
	var v := p-SHIFT
	var ids: Array=cells.get(Vector2i(floori(v.x/CELL),floori(v.z/CELL)),[])
	var answer := -INF
	for i in ids:
		var a := faces[i]
		var b := faces[i+1]-a
		var c := faces[i+2]-a
		var u := v-a
		var det := b.x*c.z-b.z*c.x
		if absf(det)<1e-8:
			continue
		var f := (u.x*c.z-u.z*c.x)/det
		if f< -TOLERANCE or f>1.+TOLERANCE:
			continue
		var g := (b.x*u.z-b.z*u.x)/det
		if g< -TOLERANCE or f+g>1.+TOLERANCE:
			continue
		var y := a.y+b.y*f+c.y*g
		if y<=v.y+.62 and y>answer:
			answer=y
	return answer

func obstacle(p: Vector3, radius := .285, height := 1.74) -> String:
	var v := p-SHIFT
	var ids: Array=walls.get(Vector2i(floori(v.x/CELL),floori(v.z/CELL)),[])
	for i in ids:
		var row: Array=obstacles[i]
		var size: Vector3=row[2]
		var local: Vector3=row[3]*(v-row[1])
		if local.y>=size.y-.01 or local.y+height<=-size.y+.01:
			continue
		if absf(local.x)<size.x+radius and absf(local.z)<size.z+radius:
			return row[0]
	return ""
