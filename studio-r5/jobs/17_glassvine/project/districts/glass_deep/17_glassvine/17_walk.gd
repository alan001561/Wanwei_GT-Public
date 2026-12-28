extends RefCounted

# 局部坐标只用于计算。索引按包围盒收录全部相交网格，包含不同层。
const CELL := 12.
const BODY := .315
const HEAD := 1.82
const STEP := .42
var cells:Dictionary={}
var wall_cells:Dictionary={}
var boxes:Array[AABB]=[]
var labels:Array[String]=[]
var points:PackedVector3Array
var bridge
var gates:Dictionary={}
var unlocked:Dictionary={}
var last_hit:=""

static func vec(a:Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

static func key(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func _register(target:Dictionary,lower:Vector3,upper:Vector3,index:int) -> void:
	var start:=key(lower)
	var end:=key(upper)
	for x in range(start.x,end.x+1):
		for z in range(start.y,end.y+1):
			var cell:=Vector2i(x,z)
			if not target.has(cell):target[cell]=[]
			target[cell].append(index)

func configure(owner:Node3D,ground:ArrayMesh,walls:Array,span,ports:Dictionary) -> void:
	bridge=span
	gates=ports
	points=ground.get_faces()
	var body:=StaticBody3D.new()
	body.name="17_可走地层"
	body.collision_layer=1
	owner.add_child(body)
	var collider:=CollisionShape3D.new()
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(points)
	collider.shape=shape
	body.add_child(collider)
	for i in range(0,points.size(),3):
		var a:=points[i]
		var b:=points[i+1]
		var c:=points[i+2]
		_register(cells,a.min(b).min(c)-Vector3.ONE*.001,a.max(b).max(c)+Vector3.ONE*.001,i)
	var walls_body:=StaticBody3D.new()
	walls_body.name="17_建筑实墙"
	walls_body.collision_layer=1
	owner.add_child(walls_body)
	for row in walls:
		var center:=vec(row[1])
		var size:=vec(row[2])
		var box:=AABB(center-size*.5,size)
		_register(wall_cells,box.position-Vector3.ONE*.6,box.end+Vector3.ONE*.6,boxes.size())
		boxes.append(box)
		labels.append(row[0])
		var part:=CollisionShape3D.new()
		var s:=BoxShape3D.new()
		s.size=size
		part.shape=s
		part.position=center
		walls_body.add_child(part)
	for id in gates:unlocked[id]=false

func address(p:Vector3) -> Vector2i:
	# 转回岛内一次，再作向下取整。这里不做主机世界偏移。
	return Vector2i(floori((p.x+12288.)/256.),floori((p.z+12288.)/256.))

func inside(p:Vector3) -> bool:
	return p.is_finite() and p.x>=-2048 and p.z>=-2048 and p.x<2048 and p.z<2048 and p.y>=-452 and p.y<132

func _sample(p:Vector3,a:Vector3,b:Vector3,c:Vector3) -> float:
	var u:=b-a
	var v:=c-a
	var w:=p-a
	var den:=u.x*v.z-u.z*v.x
	if absf(den)<.0000001:return -INF
	var r:float=(w.x*v.z-w.z*v.x)/den
	var t:float=(u.x*w.z-u.z*w.x)/den
	if r<-.000024 or t<-.000024 or r+t>1.000024:return -INF
	return a.y+r*u.y+t*v.y

func height(p:Vector3) -> float:
	if not inside(p):
		# 口面可供剖面核验。端面以外没有地坪或寻址权。
		if p.is_finite() and ((p.x==2048. and absf(p.z-672.)<=6. and absf(p.y+72.)<2.5) or (p.z==2048. and absf(p.x-416.)<=6. and absf(p.y+84.)<2.5)):
			return -72. if p.x==2048. else -84.
		return -INF
	var best:float=bridge.sample(p)
	var diff:=minf(2.45,absf(p.y-best))
	if absf(p.y-best)>2.45:best=-INF
	var cell:=key(p)
	if not cells.has(cell):return best
	for index in cells[cell]:
		var h:=_sample(p,points[index],points[index+1],points[index+2])
		var gap:=absf(p.y-h)
		if gap<diff:
			best=h
			diff=gap
	return best

func wall_at(p:Vector3,radius:=BODY) -> bool:
	last_hit=""
	var cell:=key(p)
	if wall_cells.has(cell):
		for i in wall_cells[cell]:
			var box:=boxes[i]
			if p.y+.037>=box.end.y or p.y+HEAD<box.position.y:continue
			var dx:=clampf(p.x,box.position.x,box.end.x)-p.x
			var dz:=clampf(p.z,box.position.z,box.end.z)-p.z
			if dx*dx+dz*dz<radius*radius:
				last_hit=labels[i]
				return true
	if p.y>-3. and p.z<=-8 and p.z>=-60 and absf(p.x)>2.79-radius and absf(p.x)<3.28+radius and not (p.z>=-36 and p.z<=-32):
		last_hit="藤桥栏索"
		return true
	for id in gates:
		if unlocked[id]:continue
		var near:Vector3=p-gates[id].point
		var along:float=near.dot(gates[id].normal)
		if along>=-10.18-radius and (near-gates[id].normal*along).length_squared()<44.:
			last_hit=id
			return true
	return false

func blocked(p:Vector3) -> bool:
	if not inside(p):return true
	var floor_y:=height(p)
	if not is_finite(floor_y):return true
	p.y=floor_y
	return wall_at(p)

func supported(p:Vector3) -> bool:
	# 边缘至少留出一只脚。拒绝从桥面吸到下层或穿进斜坡背面。
	for offset in [Vector3(.20,0,0),Vector3(-.20,0,0),Vector3(0,0,.20),Vector3(0,0,-.20)]:
		if absf(height(p+offset)-p.y)>STEP:return false
	return true

func try_step(from:Vector3,delta:Vector3,check_edge:=true) -> Vector3:
	var p:=from+delta
	if not inside(p):return from
	var floor_y:=height(p)
	if not is_finite(floor_y) or absf(floor_y-from.y)>STEP:return from
	# 水巷两侧坡道在 |x|=35 与下层并排。只能在齐平的坡脚横向并道，
	# 不能把坡侧三十余厘米的断面当成一步台阶。
	if from.y< -5. and p.z> -56. and p.z< -12. and (absf(from.x)>=35.)!=(absf(p.x)>=35.):
		if absf(floor_y-from.y)>.038+absf(delta.z)*.33:return from
	p.y=floor_y
	if wall_at(p) or (check_edge and not supported(p)):return from
	return p

func move(from:Vector3,delta:Vector3) -> Vector3:
	if not from.is_finite() or not delta.is_finite():return from
	var n:=maxi(1,ceili(delta.length()/.25))
	var d:=delta/n
	for j in n:
		var next:=try_step(from,d)
		if next==from and d.x!=0 and d.z!=0:
			next=try_step(from,Vector3(d.x,0,0))
			if next==from:next=try_step(from,Vector3(0,0,d.z))
		from=next
	return from
