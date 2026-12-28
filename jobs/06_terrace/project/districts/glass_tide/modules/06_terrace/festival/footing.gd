extends RefCounted

const P = preload("plan.gd")
const UP := Vector3.UP
const MARGIN := 0.30
const NEAR := 0.003
var faces := PackedVector3Array()
var walls := PackedVector3Array()
var rails: Array = []
var solids: Array = []
var paths: Array = []

func _init() -> void:
	for c in P.COURTS:
		var a := Vector3(c[0],c[4],c[1])
		var b := Vector3(c[2],c[4],c[1])
		var d := Vector3(c[0],c[4],c[3])
		var e := Vector3(c[2],c[4],c[3])
		_panel(faces,a,b,e,d)
		for side in [[a,b],[b,e],[e,d],[d,a]]:
			_panel(walls,side[0],side[1],side[1]-UP*18,side[0]-UP*18)
	for edge in P.BORDERS:
		_fence(edge[0],edge[1],0.14,1.04)
	for i in P.SPANS.size():
		var s: Array = P.SPANS[i]
		var w: Vector3 = P.flank(s)*s[2]
		var dx: Vector3 = s[1]-s[0]
		dx.y = 0
		paths.append([s[0],dx/dx.length_squared(),w.normalized(),s[2],s])
		for j in int(s[4]):
			var p := P.spine(s,float(j)/s[4])
			var q := P.spine(s,float(j+1)/s[4])
			_panel(faces,p-w,p+w,q+w,q-w)
			if i != 0:
				for side in [w,-w]:
					_panel(walls,p+side,q+side,q+side+UP*1.02,p+side+UP*1.02)
	# 悬桥底下允许通行。仅在两端和引坡设墩。
	for t in P.TOWERS:
		_round(t[0],t[1]+0.17,t[2]+11.0)
	for hut in P.HUTS:
		_round(hut[0],hut[1]+0.12,hut[2]+5.0)
	for stall in P.STALLS:
		var lateral := Vector3.RIGHT.rotated(UP,stall[1])
		_fence(stall[0]-lateral*1.86,stall[0]+lateral*1.86,0.86,2.6)
	_round(P.PIT,1.63,2.2,0.0)
	_round(P.STOVE,1.01,1.65,0.0)
	for k in [2,3,4,8,9,10]:
		var v := P.direction(P.DOOR+TAU*k/12)
		var center := P.HOUSE+v*3.76
		var side := UP.cross(v)*0.97
		_fence(center-side,center+side,0.28,2.36)
	for j in 36:
		if j < 2 or j >= 34:
			continue
		var a := P.HOUSE+P.direction(P.DOOR+TAU*j/36.0)*4.35
		var b := P.HOUSE+P.direction(P.DOOR+TAU*(j+1)/36.0)*4.35
		_fence(a,b,0.34,4.6)
	for sign_x in [-1,1]:
		_fence(Vector3(sign_x*2.56,7,-49),Vector3(sign_x*5.15,7,-49),0.68,5.8)
		_round(Vector3(-41,P.LANDING.y*19/25,sign_x*1.98),0.19,5.3)
		_round(Vector3(-25,P.LANDING.y*3/25,sign_x*1.98),0.20,5.3)
	for k in [1,2,3,4,5]:
		var s: Array = P.SPANS[k]
		var stations := [0.0,1.0]
		if k==1:
			stations = [0.24,0.48,0.72,0.88]
		if k==2:
			stations = [0.33,0.66]
		for t in stations:
			for side in [-1,1]:
				var p: Vector3 = P.spine(s,t)+P.flank(s)*(s[2]-0.16)*side
				_round(p-UP*0.42,0.235,0.32)
	for v in P.RACKS:
		_round(v[0],v[1],1.27,0.0)

func _round(p: Vector3, r: float, top: float, bottom := -18.0) -> void:
	solids.append([p,(r+MARGIN)*(r+MARGIN),p.y+bottom,p.y+top])
	var n := 20 if r > 2.0 else 10
	for j in n:
		var a := p+P.direction(TAU*j/n)*r
		var b := p+P.direction(TAU*(j+1)/n)*r
		_panel(walls,a+UP*bottom,b+UP*bottom,b+UP*top,a+UP*top)

func _fence(a: Vector3, b: Vector3, r: float, h: float) -> void:
	var u := b-a
	rails.append([a,u,u/u.length_squared(),(MARGIN+r)*(MARGIN+r),h])
	var w := u.cross(UP).normalized()*r
	for s in [w,-w]:
		_panel(walls,a+s,b+s,b+s+UP*h,a+s+UP*h)
	for pt in [a,b]:
		_panel(walls,pt-w,pt+w,pt+w+UP*h,pt-w+UP*h)

func _panel(target: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	target.append_array(PackedVector3Array([a,b,c,a,c,d]))

func mount(parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "台基廊桥与护索"
	for data in [faces,walls]:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(data)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		body.add_child(hit)
	parent.add_child(body)

func _on_span(p: Vector3, info: Array, rail: bool) -> float:
	var d: Vector3 = p-info[0]
	var along := d.dot(info[1])
	if along < -0.0001 or along > 1.0001:
		return -INF
	var edge := absf(d.dot(info[2]))-float(info[3])
	if edge > (0.43 if rail else 0.0005) or (rail and edge < -0.46):
		return -INF
	# 和渲染板端完全相同的分段线性内插，桥中没有隐形平板。
	var s: Array = info[4]
	var n := float(s[4])
	var cell := clampf(along,0.0,1.0)*n
	var i := minf(floorf(cell),n-1)
	return lerpf(P.spine(s,i/n).y,P.spine(s,(i+1)/n).y,cell-i)

func height(p: Vector3) -> float:
	var top := p.y+0.60
	for c in P.COURTS:
		if p.x >= c[0] and p.x <= c[2] and p.z >= c[1] and p.z <= c[3] and c[4] <= top:
			return c[4]
	for span in paths:
		var h := _on_span(p,span,false)
		if is_finite(h) and h <= top:
			return h
	return -INF

func obstructed(p: Vector3) -> bool:
	for c in P.COURTS:
		if p.y < c[4]-0.60 and p.x >= c[0]-MARGIN and p.x <= c[2]+MARGIN and p.z >= c[1]-MARGIN and p.z <= c[3]+MARGIN:
			return true
	for item in solids:
		var d: Vector3 = p-item[0]
		if d.x*d.x+d.z*d.z < item[1] and p.y >= item[2]-0.6 and p.y <= item[3]:
			return true
	for wall in rails:
		var d: Vector3 = p-wall[0]
		if d.y < -0.60 or d.y > wall[4]+0.35:
			continue
		d.y = 0
		d -= wall[1]*clampf(d.dot(wall[2]),0,1)
		if d.length_squared() < wall[3]:
			return true
	for i in range(1,paths.size()):
		var h := _on_span(p,paths[i],true)
		if p.y >= h-0.64 and p.y <= h+1.50:
			return true
	return false
