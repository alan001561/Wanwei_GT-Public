extends RefCounted

const P = preload("19_plan.gd")
const MeshBook = preload("19_mesh.gd")
const M = preload("19_materials.gd")
const Y := Vector3.UP
const COLOR := Color("675965")
const CELL := 32.0

var parent: Node3D
var materials: RefCounted
var cuts: Array = []
var patches: Dictionary = {}
var floors: Dictionary = {}
var obstacle_cells: Dictionary = {}
var obstacles: Array = []
var open: Dictionary = {}
var doors: Dictionary = {}
var spans: Array = []
var seam_nodes: Dictionary = {}
var seam_shapes: Dictionary = {}
var body: StaticBody3D
var triangle_count := 0
var area := 0.0

func _init(node: Node3D, mat: RefCounted) -> void:
	parent = node
	materials = mat
	body = StaticBody3D.new()
	body.name = "19_梁柱与台案"
	body.collision_layer = 2
	body.collision_mask = 0
	parent.add_child(body)
	for i in range(P.PADS.size()):
		_platform(i)
	for i in range(P.PATHS.size()):
		_strip(i)
	for key in patches:
		var page: Dictionary = patches[key]
		var origin: Vector3 = page.origin
		var board: MeshInstance3D = page.mesh.mount(parent, "岩道_%d_%d" % [key.x,key.y],origin,540.0)
		board.set_meta("address",key)
		var collision := _collision("19_足面",page.faces,board,1)
		if page.has("id"):
			seam_nodes[page.id] = board
			seam_shapes[page.id] = collision
	patches.clear()
	for id in P.SEAMS:
		_gate(id)

func _collision(id: String, faces: PackedVector3Array, host: Node3D, layer: int) -> CollisionShape3D:
	var static_body := StaticBody3D.new()
	static_body.name = id
	static_body.collision_layer = layer
	static_body.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	hit.shape = shape
	static_body.add_child(hit)
	host.add_child(static_body)
	return hit

func _page(center: Vector3) -> Dictionary:
	var key := P.cell(center)
	if not patches.has(key):
		var origin := Vector3(key.x*256-16384+128,P.O.y,key.y*256-16384+128)
		var mesh := MeshBook.new(materials)
		mesh.xf.origin = -origin
		patches[key] = {"mesh":mesh,"origin":origin,"faces":PackedVector3Array()}
	return patches[key]

static func _bucket(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x/CELL),floori(z/CELL))

func _index(table: Dictionary, item: int, low: Vector3, high: Vector3) -> void:
	var a := _bucket(low.x-0.003,low.z-0.003)
	var b := _bucket(high.x+0.003,high.z+0.003)
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var key := Vector2i(x,z)
			if not table.has(key):
				table[key] = []
			table[key].append(item)

func _floor(page: Dictionary, a: Vector3, b: Vector3, c: Vector3, tint: Color = COLOR) -> void:
	if (b-a).cross(c-a).y < 0:
		var tmp := c
		c = b
		b = tmp
	var u := b-a
	var v := c-a
	var det := u.x*v.z-u.z*v.x
	if absf(det) < 0.00001:
		return
	area += absf(det)*0.5
	page.mesh.tri(M.SLATE,tint,a,b,c)
	var origin: Vector3 = page.origin
	page.faces.append(a-origin)
	page.faces.append(c-origin)
	page.faces.append(b-origin)
	_index(floors,cuts.size(),a.min(b).min(c),a.max(b).max(c))
	cuts.append([a,u,v,1.0/det])
	triangle_count += 1

func _platform(which: int) -> void:
	var center := P.O if which == 0 else P.O + Vector3(0,-3.6,-46)
	var poly: Array = P.PADS[which]
	var page := _page(center)
	for j in range(poly.size()):
		var p: Array = poly[j]
		var q: Array = poly[(j+1)%poly.size()]
		var a := Vector3(P.O.x+p[0],center.y,P.O.z+p[1])
		var b := Vector3(P.O.x+q[0],center.y,P.O.z+q[1])
		_floor(page,center,a,b,Color("796668") if which == 1 else Color("6e6067"))
		_scarp(page.mesh,a,b,2.9 if which == 0 else 7.5)

func _scarp(mesh: RefCounted, a: Vector3, b: Vector3, depth: float) -> void:
	var side := (b-a).cross(Y).normalized()
	var da := a-Y*0.29
	var db := b-Y*0.29
	mesh.quad(M.BASALT,Color("504451"),a,b,db,da)
	mesh.quad(M.BASALT,Color("433b4b"),da,db,b-Y*depth+side*0.22,a-Y*depth+side*0.22)

static func _junction_path(index: int) -> Array:
	var knots: Array = P.PATHS[index][2]
	var crossings: Array = []
	for i in [4,5,6]:
		crossings.append(P.PATHS[i][2][0])
		crossings.append(P.PATHS[i][2][-1])
	var result: Array = []
	for j in range(knots.size()):
		var center := P.place(knots[j])-P.O
		var shared: bool = knots[j] in crossings
		if shared and j>0:
			var approach := P.place(knots[j-1])-P.O-center
			approach.y = 0
			var p := center+approach.normalized()*minf(15.0,approach.length()*0.28)
			result.append([p.x,p.y,p.z])
		result.append(knots[j])
		if index==3 and knots[j]==[0,-11,153]:
			# 南汀在桥洞下是直坡。保留前四分之一段的正交断面，避免下一道
			# 西折的斜切边影响桥下三角面。此处仍在原中心线上，不增路程。
			var q := center.lerp(P.place(knots[j+1])-P.O,0.25)
			result.append([q.x,q.y,q.z])
		if shared and j+1<knots.size():
			var departure := P.place(knots[j+1])-P.O-center
			departure.y = 0
			var q := center+departure.normalized()*minf(15.0,departure.length()*0.28)
			result.append([q.x,q.y,q.z])
	return result

func _strip(index: int) -> void:
	var row: Array = P.PATHS[index]
	var path := _junction_path(index)
	var centerline: Array[Vector3] = []
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	var terminal := index >= 1 and index <= 3
	for v in path:
		centerline.append(P.place(v))
	for j in range(path.size()):
		var center := centerline[j]
		var f := (center-centerline[maxi(j-1,0)]).cross(Y).normalized()
		var g := (centerline[mini(j+1,path.size()-1)]-center).cross(Y).normalized()
		if j == 0:
			f = g
		if j == path.size()-1:
			g = f
		var width := 6.0 if terminal and j >= path.size()-2 else float(row[1])
		var offset := (f+g)*width/maxf(0.75,1.0+f.dot(g))
		left.append(center+offset)
		right.append(center-offset)
	for j in range(path.size()-1):
		var a := centerline[j]
		var b := centerline[j+1]
		var page := _page((a+b)*0.5)
		var end := terminal and j == path.size()-2
		if end:
			page.id = P.SEAMS.keys()[index-1]
		var count := 4 if end else 1
		for l in range(count):
			var f := float(l)/count
			var g := float(l+1)/count
			var p := left[j].lerp(right[j],f)
			var q := left[j].lerp(right[j],g)
			var r := left[j+1].lerp(right[j+1],g)
			var s := left[j+1].lerp(right[j+1],f)
			_floor(page,p,q,r)
			_floor(page,p,r,s)
		var depth := 0.68 if index == 4 or index == 0 else 2.25
		_scarp(page.mesh,left[j],left[j+1],depth)
		_scarp(page.mesh,right[j+1],right[j],depth)
		if index == 4 or index == 0:
			page.mesh.quad(M.BASALT,Color("443441"),right[j]-Y*depth,right[j+1]-Y*depth,left[j+1]-Y*depth,left[j]-Y*depth)
		spans.append([index,j,a,b,left[j],left[j+1],right[j],right[j+1],end])

func _gate(id: String) -> void:
	var edge: Vector3 = P.SEAMS[id][0]
	var outward: Vector3 = P.SEAMS[id][1]
	var along := P.along(id)
	var arch := MeshBook.new(materials)
	var faces := PackedVector3Array()
	for j in range(P.SECTION.size()-1):
		var a := along*float(P.SECTION[j][0]) + Y*float(P.SECTION[j][1])
		var b := along*float(P.SECTION[j+1][0]) + Y*float(P.SECTION[j+1][1])
		var c := b-outward*16.0
		var d := a-outward*16.0
		arch.quad(M.BASALT,Color("5e5664"),a,b,c,d)
		faces.append_array(PackedVector3Array([a,c,b,a,d,c]))
		var f := 1.0+0.06*float(j%2)
		arch.quad(M.BASALT,Color("554456"),d,c,c*f-outward*6.0,d*f-outward*6.0)
	var tube := arch.mount(parent,"拱_"+id,edge,320)
	_collision("19_拱内衬",faces,tube,2)
	var stopper := Node3D.new()
	stopper.name = "19_止步_" + id
	stopper.position = P.inward(id)
	stopper.basis = Basis(Vector3.UP,atan2(outward.x,outward.z))
	parent.add_child(stopper)
	var hit := StaticBody3D.new()
	hit.collision_layer = 2
	hit.collision_mask = 0
	stopper.add_child(hit)
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0,7.0,0.18)
	solid.position.y = 3.5
	solid.shape = box
	hit.add_child(solid)
	var frame := MeshBook.new(materials)
	for x in [-5.77,-2.84,0.0,2.84,5.77]:
		frame.beam(M.CEDAR,Color("673d31"),Vector3(x,0,0),Vector3(x,1.29,0),0.16,0.18)
		frame.spin(M.BRONZE,Color("d3a35e"),Vector3(x,1.26,0),[[0,0],[0.146,0],[0.12,0.08],[0,0.19]],8)
	for y in [0.36,0.96]:
		frame.beam(M.CEDAR,Color("994936"),Vector3(-5.97,y,0),Vector3(5.97,y,0),0.13,0.11)
	for j in range(24):
		var x := -5.75+j*0.5
		frame.quad(M.SILK,Color("b75439") if j%3 else Color("2d7779"),Vector3(x-0.22,6.97,-0.07),Vector3(x+0.22,6.97,-0.07),
			Vector3(x+0.2,4.93+0.22*sin(j),-0.09),Vector3(x-0.22,4.75+0.22*sin(j),-0.12))
	frame.mount(stopper,"旅尽",Vector3.ZERO,180)
	doors[id] = [stopper,solid,tube]
	open[id] = false

func gate(id: String, enabled: bool) -> void:
	if not doors.has(id):
		return
	open[id] = enabled
	doors[id][0].visible = not enabled
	doors[id][1].set_deferred("disabled",enabled)

func floor_height(p: Vector3) -> float:
	if not P.inside(p):
		return -INF
	var bucket := _bucket(p.x,p.z)
	if not floors.has(bucket):
		return -INF
	var best := -INF
	var nearest := 3.25
	for id in floors[bucket]:
		var tri: Array = cuts[id]
		var origin: Vector3 = tri[0]
		var dx: Vector3 = tri[1]
		var dz: Vector3 = tri[2]
		var d := p-origin
		var s: float = (d.x*dz.z-d.z*dz.x)*tri[3]
		var t: float = (d.z*dx.x-d.x*dx.z)*tri[3]
		if s < -0.000009 or t < -0.000009 or s+t > 1.000009:
			continue
		var y := origin.y + dx.y*s + dz.y*t
		var dy := absf(p.y-y)
		if dy < nearest and y-p.y < 1.15:
			nearest = dy
			best = y
	return best

func add_solid(xf: Transform3D, size: Vector3, id: String) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var hit := CollisionShape3D.new()
	hit.name = "19_%s_%d" % [id,obstacles.size()]
	hit.shape = shape
	hit.transform = xf
	body.add_child(hit)
	var reach := Vector3.ONE*(size.length()*0.5+0.32)
	_index(obstacle_cells,obstacles.size(),xf.origin-reach,xf.origin+reach)
	obstacles.append([xf.affine_inverse(),size*0.5])
	return hit

func blocked(p: Vector3) -> bool:
	var y := floor_height(p)
	if not is_finite(y):
		return true
	for id in open:
		if not open[id]:
			var d := p-P.inward(id)
			if d.dot(P.SEAMS[id][1]) >= -0.39 and absf(d.dot(P.along(id))) <= 6.3 and absf(d.y)<7.0:
				return true
	var key := _bucket(p.x,p.z)
	if obstacle_cells.has(key):
		for i in obstacle_cells[key]:
			var v: Array = obstacles[i]
			var rel: Vector3 = v[0] * Vector3(p.x,y+0.86,p.z)
			var size: Vector3 = v[1]
			if absf(rel.y) < size.y+0.855:
				var x := maxf(absf(rel.x)-size.x,0.0)
				var z := maxf(absf(rel.z)-size.z,0.0)
				if x*x+z*z <= 0.09:
					return true
	return false
