extends RefCounted

const C = preload("32_chart.gd")
const M = preload("../art/32_mesh.gd")
const BODY_RADIUS := 0.34
const BODY_HEIGHT := 1.74
const CELL := 16.0
var floor_faces := PackedVector3Array()
var barrier_faces := PackedVector3Array()
var grid := {}
var ob_grid := {}
var obstacles := []
var gate_open := {"D31_32":false,"D32_33":false,"D27_32":false}
var gates := {}
var profiles := {}
var routes := {}

func cell(x: float,z: float) -> Vector2i:
	return Vector2i(floori(x/CELL),floori(z/CELL))

func insert(hash_map: Dictionary,low: Vector2i,high: Vector2i,id: int) -> void:
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key := Vector2i(x,z)
			if not hash_map.has(key):
				hash_map[key]=[]
			hash_map[key].append(id)

func add_tri(a: Vector3,b: Vector3,c: Vector3) -> void:
	var id := floor_faces.size()
	var lo := a.min(b).min(c)
	var hi := a.max(b).max(c)
	var cross := (c-a).cross(b-a)
	if absf(cross.y)<0.000001:
		return
	insert(grid,cell(lo.x-.001,lo.z-.001),cell(hi.x+.001,hi.z+.001),id)
	floor_faces.append(a)
	floor_faces.append(b if cross.y>=0 else c)
	floor_faces.append(c if cross.y>=0 else b)

func patch(mesh, a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,k:=M.SLATE) -> void:
	mesh.quad(a,b,c,d,col,k)
	add_tri(a,b,c)
	add_tri(a,c,d)

func wall(a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	barrier_faces.append_array(PackedVector3Array([a,b,c,a,c,d]))

func box(pos: Vector3,size: Vector3,angle := 0.0, collision := true) -> void:
	var half := size*.5
	var basis := Basis(Vector3.UP,angle)
	var r := Vector2(half.x,half.z).length()+BODY_RADIUS+.04
	insert(ob_grid,cell(pos.x-r,pos.z-r),cell(pos.x+r,pos.z+r),obstacles.size())
	obstacles.append([pos,half,basis.transposed()])
	if not collision:
		return
	var a := pos-basis.x*half.x-basis.z*half.z-Vector3.UP*half.y
	var b := a+basis.x*size.x
	var d := a+basis.z*size.z
	var c := b+basis.z*size.z
	var h := Vector3.UP*size.y
	wall(a,b,c,d)
	wall(a+h,d+h,c+h,b+h)
	wall(a,a+h,b+h,b)
	wall(b,b+h,c+h,c)
	wall(c,c+h,d+h,d)
	wall(d,d+h,a+h,a)

func at_floor(p: Vector3,water_layer := true) -> float:
	var best := -INF
	var dist := 4.01
	if water_layer and C.water_at(Vector2(p.x,p.z)) and not C.pillar(Vector2(p.x,p.z)):
		if absf(p.y-C.WATER)<dist:
			best=C.WATER
			dist=absf(p.y-best)
	for i: int in grid.get(cell(p.x,p.z),[]):
		var a := floor_faces[i]
		var b := floor_faces[i+1]-a
		var c := floor_faces[i+2]-a
		var det := b.x*c.z-b.z*c.x
		var u := ((p.x-a.x)*c.z-(p.z-a.z)*c.x)/det
		var v := (b.x*(p.z-a.z)-b.z*(p.x-a.x))/det
		if u<-.00003 or v<-.00003 or u+v>1.00003:
			continue
		var y := a.y+u*b.y+v*c.y
		if absf(y-p.y)<dist:
			dist=absf(y-p.y)
			best=y
	return best

func on_barrier(p: Vector3, radius := BODY_RADIUS) -> bool:
	for i: int in ob_grid.get(cell(p.x,p.z),[]):
		var ob: Array=obstacles[i]
		var q: Vector3=ob[2]*(p-ob[0])
		var half: Vector3=ob[1]
		if q.y>=half.y-.01 or q.y+BODY_HEIGHT<=-half.y:
			continue
		var diff := Vector2(maxf(absf(q.x)-half.x,0),maxf(absf(q.z)-half.z,0))
		if diff.length_squared()<radius*radius:
			return true
	for id: String in C.GATES:
		var g: Array=C.GATES[id]
		var local: Vector3=p-g[0]
		if not gate_open[id] and local.dot(g[1])> -10.25-radius and absf(local.dot(g[2]))<6.5:
			return true
	return false

func can_stand(p: Vector3, radius := BODY_RADIUS) -> bool:
	var height := at_floor(p,false)
	if height == -INF or absf(height-p.y)>.38:
		return false
	if on_barrier(p,radius):
		return false
	# 圆足避岸并检验坡道两侧，不让角色从高层切到下层。
	for d: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var q := p+d*radius
		if absf(at_floor(q,false)-height)>.35:
			return false
	return true

func blocked_local(p: Vector3) -> bool:
	var y := at_floor(p)
	if y == -INF:
		return true
	if is_equal_approx(y,C.WATER) and C.water_at(Vector2(p.x,p.z)):
		return C.pillar(Vector2(p.x,p.z),BODY_RADIUS)
	return not can_stand(Vector3(p.x,y,p.z))

func step(p: Vector3,delta: Vector3) -> Vector3:
	var n := maxi(1,ceili(delta.length()/.31))
	var part := delta/n
	for j in n:
		var q := p+part
		if can_stand(q):
			q.y=at_floor(q,false)
			p=q
			continue
		var slide := false
		for alt: Vector3 in [Vector3(part.x,0,0),Vector3(0,0,part.z)]:
			if alt.length_squared()>.000001 and can_stand(p+alt):
				p+=alt
				p.y=at_floor(p,false)
				slide=true
				break
		if not slide:
			break
	return p

func install(parent: Node3D) -> void:
	M.solid(parent,"步面",floor_faces,1)
	M.solid(parent,"实墙",barrier_faces,2)

func set_port(id: String,value: bool) -> void:
	if not gate_open.has(id):
		return
	gate_open[id]=value
	if gates.has(id):
		gates[id].visible=not value
		gates[id].get_node("32_闸栓").collision_layer=0 if value else 2

func seam_report() -> Array:
	var errors := []
	for id: String in C.GATES:
		if not profiles.has(id):
			errors.append(id+" 缺剖面")
			continue
		var gate: Array=C.GATES[id]
		var test: Dictionary=profiles[id]
		if test.material!="deep_slate_01":
			errors.append(id+" 材质")
		for i in C.PROFILE.size():
			var goal: Vector3=gate[0]+gate[2]*C.PROFILE[i]
			var offset := goal.distance_to(test.floor[i])
			if offset>.0001:
				errors.append("%s 地坪[%d] 偏差 %.3f 毫米" % [id,i,offset*1000.])
			if not test.normal[i].is_equal_approx(Vector3.UP):
				errors.append("%s 法线[%d]" % [id,i])
			for depth in [0.,4.,8.,12.,16.]:
				var h := at_floor(goal-gate[1]*depth,false)
				if absf(h-goal.y)>.0001:
					errors.append("%s 内接 %d 米高度[%d]" % [id,depth,i])
		for j in C.RIM.size():
			var expected: Vector3=gate[0]+gate[2]*C.RIM[j].x+Vector3.UP*C.RIM[j].y
			if expected.distance_to(test.rim[j])>.0001:
				errors.append("%s 拱线[%d]" % [id,j])
	return errors
