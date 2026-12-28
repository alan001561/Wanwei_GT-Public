extends RefCounted
## 内部只在泉埠旁的小数值上做几何运算。接口统一进出岛内坐标。

const O := Vector3(4096, -228, 4096)
const SIDES := {
	"D28_29": [Vector3(-2048,-48,416), Vector3.LEFT, Vector3.BACK, "西 · 沉梭关"],
	"D29_30": [Vector3(2048,-84,160), Vector3.RIGHT, Vector3.BACK, "东 · 千灯汊"],
	"D24_29": [Vector3(-288,-84,-2048), Vector3.FORWARD, Vector3.RIGHT, "北 · 霜绡隘"],
	"D29_34": [Vector3(-288,-96,2048), Vector3.BACK, Vector3.RIGHT, "南 · 芦雪渡"]
}
const SECTION := [Vector2(-6,0), Vector2(-6,7), Vector2(-4,9), Vector2(0,10), Vector2(4,9), Vector2(6,7), Vector2(6,0)]
const SEAM_MAT := "deep_slate_01"
const GRID := 24.0
const DECKS := [
	[-5.0,29.0,-56.0,28.0,"泉埠东市"],
	[-39.0,-13.0,-56.0,28.0,"西滩廊院"]
]

var strips := []
var panels := []
var cells := {}
var triangles := []
var barriers := []
var solid_cells := {}
var unlocked := {}
var seams := {}
var branches := {}
var endpoints := {}
var city_limits := []

func _init() -> void:
	for id in SIDES:
		unlocked[id] = false
	for d in DECKS:
		_flat(d[0], d[1], d[2], d[3], 0.0, d[4])
	_crossing("来客桥", 0)
	_crossing("晒绫桥", -34)
	# 北岩层先下切，南面接回驮盐路。上层横桥绕过下层泉沟。
	_road("飞梭梁", [[-39,0,0],[-51,0,0],[-66,0,0],[-82,0,0],[-97,-1,4],[-117,-3,18]], 7.0, 0, "", false)
	_road("水脚巷", [[-39,0,-48],[-49,-1,-48],[-60,-3.2,-44],[-65,-5.4,-34],[-64,-7.3,-21],[-63,-9,-10],[-63,-9,0],[-63,-9,12],[-68,-8.6,23],[-80,-7,30],[-97,-5,28],[-117,-3,18]],5.0,1)
	_road("沉梭道", [[-117,-3,18],[-181,-8,55],[-308,-13,70],[-423,-17,147],[-551,-21,182],[-739,-26,162],[-911,-31,257],[-1080,-34,300],[-1240,-39,407],[-1433,-41,449],[-1624,-43,394],[-1810,-47,413],[-1952,-48,416],[-2008,-48,416],[-2032,-48,416]], 10.4,2,"D28_29")
	_road("千灯道", [[29,0,4],[58,-0.5,4],[109,-4,19],[198,-9,8],[288,-13,-34],[404,-19,-14],[522,-23,48],[719,-32,94],[898,-43,58],[1055,-47,93],[1220,-52,189],[1398,-56,206],[1591,-63,133],[1768,-74,114],[1929,-84,160],[2000,-84,160],[2032,-84,160]], 10.0,3,"D29_30")
	_road("霜绡道", [[4,0,-56],[4,0,-78],[13,-1.5,-106],[29,-5,-158],[-4,-10,-240],[-89,-16,-352],[-108,-24,-500],[-50,-29,-670],[-34,-35,-812],[-90,-41,-986],[-193,-48,-1110],[-212,-54,-1285],[-307,-63,-1454],[-339,-69,-1634],[-305,-78,-1834],[-288,-84,-1958],[-288,-84,-2002],[-288,-84,-2032]], 9.2,4,"D24_29")
	_road("芦雪道", [[0,0,28],[0,-0.2,54],[-12,-3,105],[2,-7,203],[54,-11,298],[61,-18,437],[-27,-24,568],[-48,-30,720],[-10,-40,900],[-74,-45,1024],[-188,-52,1158],[-264,-62,1348],[-212,-69,1548],[-236,-80,1735],[-284,-88,1873],[-288,-96,1970],[-288,-96,2004],[-288,-96,2032]], 10.6,5,"D29_34")
	_road("悬泉栈", [[-551,-21,182],[-540,-24,97],[-564,-26,18],[-555,-30,-118],[-475,-30,-196],[-402,-28,-323],[-285,-25,-404],[-150,-24,-442],[-108,-24,-500]], 6.4,6)
	_road("银杏坡", [[-89,-16,-352],[7,-12,-374],[96,-9,-318],[207,-11,-290],[296,-13,-225],[359,-17,-113],[404,-19,-14]], 6.6,7)
	_road("灯穗堤", [[522,-23,48],[494,-26,140],[489,-27,228],[430,-25,300],[321,-23,329],[226,-19,405],[157,-17,459],[61,-18,437]], 7.0,8)
	_road("苇根湾", [[-27,-24,568],[-162,-25,588],[-304,-22,516],[-326,-18,408],[-402,-21,340],[-390,-19,215],[-423,-17,147]], 6.2,9)
	_register_junctions()
	_build_lips()

static func inside(q: Vector3) -> bool:
	return q.is_finite() and q.x >= -2048.0 and q.x < 2048.0 and q.z >= -2048.0 and q.z < 2048.0 and q.y >= -452 and q.y < 132

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 16384) / 256.0), floori((p.z + 16384) / 256.0))

func _grid(v: Vector3) -> Vector2i:
	return Vector2i(floori(v.x / GRID), floori(v.z / GRID))

func _index(dict: Dictionary, lo: Vector3, hi: Vector3, idx: int) -> void:
	var a := _grid(lo)
	var b := _grid(hi)
	for x in range(a.x, b.x+1):
		for z in range(a.y, b.y+1):
			var key := Vector2i(x,z)
			if not dict.has(key):
				dict[key] = []
			dict[key].append(idx)

func _triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	var u := b - a
	var v := c - a
	var det := u.x * v.z - u.z * v.x
	if absf(det) < 0.000001:
		return
	var id := triangles.size()
	triangles.append([a,Vector3(v.z/det,-v.x/det,u.y),Vector3(-u.z/det,u.x/det,v.y)])
	_index(cells, a.min(b).min(c), a.max(b).max(c), id)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, kind: int, strip: int, meter: float, name: String) -> void:
	_triangle(a,b,c)
	_triangle(a,c,d)
	panels.append([a,b,c,d,kind,strip,meter,name])

func _flat(w: float, e: float, n: float, s: float, y: float, label: String) -> void:
	_quad(Vector3(w,y,n),Vector3(e,y,n),Vector3(e,y,s),Vector3(w,y,s),-1,-1,0.0,label)

func _crossing(name: String, z: float) -> void:
	var pts := []
	for k in 9:
		var x := -13.0 + float(k)
		pts.append([x,0.26*sin(PI*k/8.0),z])
	_road(name,pts,5.4,10,"",false)

func _vec(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])

func _road(label: String, controls: Array, width: float, kind: int, gate: String="", smooth: bool=true) -> void:
	var points := PackedVector3Array()
	var knots := []
	for i in range(controls.size()-1):
		var b := _vec(controls[i])
		var c := _vec(controls[i+1])
		var a := _vec(controls[i-1]) if i>0 else b*2-c
		var d := _vec(controls[i+2]) if i+2<controls.size() else c*2-b
		knots.append(points.size())
		var n := maxi(1,ceili(b.distance_to(c) / (4.5 if kind < 2 else 14.5)))
		for j in n:
			var f := float(j)/n
			if smooth and (gate.is_empty() or i < controls.size()-3):
				points.append(b.cubic_interpolate(c,a,d,f))
			else:
				points.append(b.lerp(c,f))
	knots.append(points.size())
	points.append(_vec(controls.back()))
	if not gate.is_empty():
		points.append(SIDES[gate][0])
	# 上下两路在盐道合流，平段覆盖三条带面的重叠区域。
	if kind in [0,1,2]:
		var node := Vector3(-117,-3,18)
		for j in points.size():
			var offset := points[j]-node
			offset.y=0
			var y := lerpf(-3.0,points[j].y,smoothstep(11.0,24.0,offset.length()))
			points[j]=Vector3(points[j].x,y,points[j].z)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var distances := PackedFloat32Array()
	var meter := 0.0
	for i in points.size():
		var fwd := points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		fwd.y = 0
		fwd = fwd.normalized()
		if i>0:
			meter += points[i].distance_to(points[i-1])
		var w := width * 0.5
		if kind >= 2 and kind != 10:
			w += 0.42*sin(meter * 0.021+kind) + 0.27*sin(meter*0.043)
		if not gate.is_empty():
			var to_seam := points[i].distance_to(SIDES[gate][0])
			w = lerpf(6.0,w,smoothstep(24.0,78.0,to_seam))
			if to_seam <= 24:
				fwd = SIDES[gate][1]
		var side := Vector3(-fwd.z,0,fwd.x) * w
		left.append(points[i] - side)
		right.append(points[i] + side)
		distances.append(meter)
		if i>0:
			var material := SEAM_MAT if i == points.size()-1 and not gate.is_empty() else label
			_quad(left[i-1],right[i-1],right[i],left[i],kind,strips.size(),distances[i-1],material)
	if not gate.is_empty():
		var edge := []
		var axis: Vector3 = SIDES[gate][2]
		for j in range(-6,7,3):
			edge.append({"position":points[-1]+axis*j,"normal":Vector3.UP,"mat":panels[-1][7]})
		seams[gate] = {"edge":edge,"left":left[-1],"right":right[-1],"start":points[-2],"end":points[-1]}
		endpoints[gate] = strips.size()
	strips.append({"title":label,"center":points,"left":left,"right":right,"distances":distances,
		"length":meter,"kind":kind,"knots":knots,"gate":gate,"lips":[]})

func _register_junctions() -> void:
	for route in strips:
		for idx in route.knots:
			var key: Vector3 = route.center[idx]
			if not branches.has(key):
				branches[key] = []
			branches[key].append([route.kind,idx])
	for q in branches.keys():
		if branches[q].size() == 1:
			branches.erase(q)

func _lip(a: Vector3,b: Vector3,out: Vector3,into: Array) -> void:
	var n := ceili(a.distance_to(b)/2.25)
	for i in n:
		var v0 := a.lerp(b,float(i)/n)
		var v1 := a.lerp(b,float(i+1)/n)
		var v := (v0+v1)*0.5
		if floor_y(v + out*0.5) == -INF and floor_y(v0 + out*0.28) == -INF and floor_y(v1 + out*0.28) == -INF:
			into.append([v0,v1,out])

func _build_lips() -> void:
	for d in DECKS:
		var a := Vector3(d[0],0,d[2])
		var b := Vector3(d[1],0,d[2])
		var c := Vector3(d[1],0,d[3])
		var e := Vector3(d[0],0,d[3])
		_lip(a,b,Vector3.FORWARD,city_limits)
		_lip(b,c,Vector3.RIGHT,city_limits)
		_lip(c,e,Vector3.BACK,city_limits)
		_lip(e,a,Vector3.LEFT,city_limits)
	for s in strips:
		for i in range(1,s.center.size()):
			var side: Vector3 = ((s.right[i]+s.right[i-1]-s.left[i]-s.left[i-1])*0.5).normalized()
			var span := []
			_lip(s.left[i-1],s.left[i],-side,span)
			_lip(s.right[i-1],s.right[i],side,span)
			s.lips.append(span)

func floor_y(q: Vector3) -> float:
	if not inside(q):
		return -INF
	var key := _grid(q)
	if not cells.has(key):
		return -INF
	var best := -INF
	var diff := INF
	for idx in cells[key]:
		var t: Array = triangles[idx]
		var d: Vector3 = q - t[0]
		var u: Vector3 = t[1]
		var v: Vector3 = t[2]
		var i := u.x * d.x + u.y * d.z
		if i < -0.00001 or i > 1.00001:
			continue
		var j := v.x * d.x + v.y * d.z
		if j < -0.00001 or i+j > 1.00001:
			continue
		var y: float = t[0].y + i*u.z + j*v.z
		if y - q.y > 0.82 or q.y - y > 3.0:
			continue
		if absf(y-q.y) < diff:
			diff = absf(y-q.y)
			best = y
	return best

func add_solid(center: Vector3, size: Vector3, yaw: float, tag: String) -> void:
	var radius := 0.5*size.length()+1.0
	_index(solid_cells,center-Vector3.ONE*radius,center+Vector3.ONE*radius,barriers.size())
	barriers.append({"center":center,"half":size*0.5,"inv":Basis(Vector3.UP,-yaw),"tag":tag})

func hits_solid(q: Vector3,r: float=0.32,h: float=1.76) -> bool:
	var key := _grid(q)
	if solid_cells.has(key):
		for i in solid_cells[key]:
			var box: Dictionary = barriers[i]
			var d: Vector3 = box.inv * (q-box.center)
			var half: Vector3 = box.half
			if d.y < half.y and d.y + h > -half.y and absf(d.x)<half.x+r and absf(d.z)<half.z+r:
				return true
	for id in SIDES:
		if unlocked[id]:
			continue
		var g: Array = SIDES[id]
		var d: Vector3 = q-g[0]
		if d.dot(g[1]) >= -10.0-r and absf(d.dot(g[2])) < 6.0+r:
			return true
	return false

func blocked_at(q: Vector3) -> bool:
	var h := floor_y(q)
	if h == -INF:
		return true
	return hits_solid(Vector3(q.x,h,q.z))

func footing(q: Vector3, r: float=0.32) -> float:
	var y := floor_y(q)
	if y == -INF or absf(y-q.y)>0.38 or hits_solid(Vector3(q.x,y,q.z),r):
		return -INF
	for dir in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var near := floor_y(Vector3(q.x,y,q.z)+dir*r)
		if near == -INF or absf(y-near)>0.42:
			return -INF
	return y

func walk(q: Vector3, delta: Vector3) -> Vector3:
	var p := q
	delta.y = 0
	var steps := maxi(1,ceili(delta.length()/0.24))
	var v := delta/float(steps)
	for i in steps:
		for d in [v,Vector3(v.x,0,0),Vector3(0,0,v.z)]:
			if d.length_squared() < 0.0000001:
				continue
			var n: Vector3 = p + d
			var y := footing(n)
			if y != -INF:
				p = Vector3(n.x,y,n.z)
				break
	return p

func seam_report() -> Array:
	var errors := []
	for id in SIDES:
		var g: Array = SIDES[id]
		var actual: Dictionary = seams[id]
		for i in 5:
			var offset := i * 3 - 6
			var v: Dictionary = actual.edge[i]
			var expected: Vector3 = g[0]+g[2]*offset
			var gap: float = v.position.distance_to(expected)
			if gap > 0.00011:
				errors.append("%s/地坪[%+d]/XYZ 偏差 %.3f 毫米" % [id,offset,gap*1000.0])
			if v.mat != SEAM_MAT or v.normal != Vector3.UP:
				errors.append("%s/地坪[%+d]/材质或法线" % [id,offset])
		if actual.start != g[0]-16*g[1] or actual.end != g[0]:
			errors.append(id+"/接应段")
		var ends := [actual.left,actual.right]
		if not g[0]+g[2]*6 in ends or not g[0]-g[2]*6 in ends:
			errors.append(id+"/净宽")
	return errors
