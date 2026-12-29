extends RefCounted
## 脚下查询直接索引渲染与物理共用的三角面，交叠时只取邻近楼层。
const ORIGIN := Vector3(-4096,-228,4096)
const CELL := 16.0
const BODY_RADIUS := .32
const BODY_HEIGHT := 1.77

var tiles := {}
var obstructions := {}
var walls := []
var tris := PackedVector3Array()
var gates := {}
var enabled := {}
var routes: Array
var pads: Dictionary
var loaded_addresses := {}

static func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.)/256.),floori((p.z+16384.)/256.))

static func contains(p: Vector3) -> bool:
	return p.is_finite() and p.x>=-6144 and p.x< -2048 and p.z>=2048 and p.z<6144 and p.y>=-680 and p.y< -96

static func cell(q: Vector3) -> Vector2i:
	return Vector2i(floori(q.x/CELL),floori(q.z/CELL))

func register(table: Dictionary,a: Vector2i,b: Vector2i,k: int) -> void:
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var index:=Vector2i(x,z)
			if not table.has(index):table[index]=[]
			table[index].append(k)

func setup(mesh: ArrayMesh,geometry: Dictionary) -> void:
	tiles.clear()
	obstructions.clear()
	walls.clear()
	tris=mesh.get_faces()
	routes=geometry.paths
	pads=geometry.pads
	gates.clear()
	enabled.clear()
	for name in geometry.seams:
		var part: Dictionary=geometry.seams[name]
		gates[part.id]=[vec(part.p),vec(part.out),name]
		enabled[part.id]=false
	var eps := Vector3(.004,.004,.004)
	for i in range(0,tris.size(),3):
		var a:=tris[i]
		var b:=tris[i+1]
		var c:=tris[i+2]
		register(tiles,cell(a.min(b).min(c)-eps),cell(a.max(b).max(c)+eps),i)
	for b in geometry.boxes:
		var center:=vec(b)
		var half:=Vector3(b[3],b[4],b[5])*.5
		var radius:=Vector3.ONE*(half.length()+.7)
		register(obstructions,cell(center-radius),cell(center+radius),walls.size())
		walls.append([center,half,cos(b[6]),sin(b[6]),b[7]])

func layers(q: Vector3) -> PackedFloat32Array:
	var vals:=PackedFloat32Array()
	var candidates: Array=tiles.get(cell(q),[])
	for i in candidates:
		var a := tris[i]
		var u := tris[i+1]-a
		var v := tris[i+2]-a
		var x := q.x-a.x
		var z := q.z-a.z
		var det := u.x*v.z-u.z*v.x
		if absf(det)<.00001:continue
		var r := (x*v.z-z*v.x)/det
		if r<-.000037 or r>1.000037:continue
		var s := (z*u.x-x*u.z)/det
		if s<-.000037 or r+s>1.000037:continue
		var y := a.y+r*u.y+s*v.y
		vals.append(y)
	return vals

func level(q: Vector3,step: bool=false) -> float:
	var best := -INF
	var distance := 4.01
	var surfaces:=layers(q)
	for y in surfaces:
		var delta:=absf(y-q.y)
		if step and y>=q.y-.32 and y<=q.y+.32:
			if not is_finite(best) or absf(best-q.y)>.32 or y>best:
				best=y
				distance=delta
		elif delta<distance:
			distance=delta
			best=y
	# 登廊的缓坡下面也保留了坪面。横梁下缘比踏面低 0.49 米，净空不够时不许从侧边钻入。
	if surfaces.size()>1 and is_finite(best):
		for h in surfaces:
			if h>best+.32 and h<best+BODY_HEIGHT+.49:return -INF
	return best

func height(p: Vector3) -> float:
	if not contains(p):return -INF
	return level(p-ORIGIN)+ORIGIN.y

func obstacle(q: Vector3,radius: float=BODY_RADIUS) -> String:
	var candidates: Array=obstructions.get(cell(q),[])
	for i in candidates:
		var wall: Array=walls[i]
		var v: Vector3=q-wall[0]
		var h: Vector3=wall[1]
		if v.y+BODY_HEIGHT<=-h.y or v.y>=h.y-.042:continue
		var dx:=maxf(0.,absf(v.x*wall[2]-v.z*wall[3])-h.x)
		var dz:=maxf(0.,absf(v.x*wall[3]+v.z*wall[2])-h.z)
		if dx*dx+dz*dz<=radius*radius:return wall[4] if wall[4]!="" else "构件"
	return ""

func at_end(q: Vector3) -> bool:
	if maxf(absf(q.x),absf(q.z))<2037.:return false
	for id in gates:
		var v: Vector3=q-gates[id][0]
		if not enabled[id] and v.length_squared()<243. and -v.dot(gates[id][1])<9.999:return true
	return false

func blocked(p: Vector3) -> bool:
	if not contains(p):return true
	var q:=p-ORIGIN
	var floor_y:=level(q,true)
	if not is_finite(floor_y) or absf(floor_y-q.y)>.68:return true
	q.y=floor_y
	return at_end(q) or obstacle(q)!=""

func step_from(p: Vector3,motion: Vector3,foot_clearance: bool=true) -> Vector3:
	var next:=p+motion
	if not contains(next):return p
	var q:=next-ORIGIN
	if at_end(q):return p
	var h:=level(q,true)
	if not is_finite(h) or absf(h-q.y)>.39:return p
	q.y=h
	if obstacle(q)!="":return p
	if foot_clearance and maxf(absf(q.x),absf(q.z))<2047.4:
		var push:=Vector3(motion.x,0.,motion.z).normalized()*.33
		if absf(level(q+push)-h)>.46:return p
	return q+ORIGIN

func move(p: Vector3,motion: Vector3) -> Vector3:
	# 低帧率、快跑和自动返程都逐小步检测，不跨过门栏
	motion.y=0.
	var count:=maxi(1,ceili(motion.length()/.24))
	var delta:=motion/float(count)
	var q:=p
	for i in count:
		var r:=step_from(q,delta)
		if r==q and absf(delta.x)>.00001 and absf(delta.z)>.00001:
			r=step_from(q,Vector3(delta.x,0,0))
			if r==q:r=step_from(q,Vector3(0,0,delta.z))
		q=r
	return q

func gate_line(id: String) -> PackedVector3Array:
	var points:=PackedVector3Array()
	if not gates.has(id):return points
	var dir: String=gates[id][2]
	for path in routes:
		if [path.a,path.b] in [["A",dir+"1"],[dir+"1",dir+"2"],[dir+"2",dir]]:
			for xyz in path.line:
				var p:=vec(xyz)+ORIGIN
				if path.b==dir and p.distance_to(gates[id][0]+ORIGIN)<10.:continue
				if points.is_empty() or points[-1].distance_squared_to(p)>.01:points.append(p)
	return points
