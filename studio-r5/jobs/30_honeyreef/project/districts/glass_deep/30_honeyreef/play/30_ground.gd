extends RefCounted
## 查询与物理共用同一份顺时针三角面。十六米桶仅为查询加速，与 256 米地址独立。

const DATA="res://districts/glass_deep/30_honeyreef/art/30_walk.h30"
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const TILE=16.
const MARGIN=.31
var floor_faces:=PackedVector3Array()
var walls:=PackedVector3Array()
var cells:={}
var boxes:={}
var obstacles:=[]
var open:={}
var barriers:={}
var body: StaticBody3D
var diagnostics:=[]

func _bucket(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/TILE),floori(p.z/TILE))

func _record(table: Dictionary, a: Vector3, b: Vector3, index: int) -> void:
	var i:=_bucket(a)
	var j:=_bucket(b)
	for x in range(i.x,j.x+1):
		for z in range(i.y,j.y+1):
			var key:=Vector2i(x,z)
			if not table.has(key): table[key]=[]
			table[key].append(index)

func _skin(name: String, points: PackedVector3Array, two: bool) -> void:
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=two
	shape.set_faces(points)
	var collider:=CollisionShape3D.new()
	collider.name=name
	collider.shape=shape
	body.add_child(collider)

func build(parent: Node3D) -> void:
	var raw:=FileAccess.open(DATA,FileAccess.READ)
	assert(raw!=null)
	assert(raw.get_buffer(6).get_string_from_ascii()=="WALK30")
	raw.seek(8)
	var nf:=raw.get_32()
	var nw:=raw.get_32()
	assert(raw.get_length()==16+(nf+nw)*36)
	floor_faces=raw.get_buffer(nf*36).to_vector3_array()
	walls=raw.get_buffer(nw*36).to_vector3_array()
	raw.close()
	for j in range(0,floor_faces.size(),3):
		var a:=floor_faces[j]
		var b:=floor_faces[j+1]
		var c:=floor_faces[j+2]
		_record(cells,a.min(b).min(c),a.max(b).max(c),j)
	body=StaticBody3D.new()
	body.name="30_岩台与立面"
	parent.add_child(body)
	_skin("30_分层走面",floor_faces,false)
	_skin("30_岩缘与桥底",walls,true)
	for id in Map.GATES:
		var c:Vector3=Map.GATES[id][0]-Map.BASE
		var d:Vector3=Map.GATES[id][1]
		var barrier:=_shape(c-d*9.965+Vector3.UP*4.95,Vector3(12.,9.9,.07),atan2(d.x,d.z))
		barrier.name=id+"_止步"
		barriers[id]=barrier
		open[id]=false

func _shape(mid: Vector3, size: Vector3, yaw: float) -> CollisionShape3D:
	var collider:=CollisionShape3D.new()
	var cube:=BoxShape3D.new()
	cube.size=size
	collider.shape=cube
	collider.position=mid
	collider.rotation.y=yaw
	body.add_child(collider)
	return collider

func solid(base: Vector3, size: Vector3, yaw: float=0., tag: String="物件") -> void:
	var index:=obstacles.size()
	var shape:=_shape(base+Vector3.UP*size.y*.5,size,yaw)
	shape.name="30_"+tag+"_%03d"%index
	var radius:=Vector3.ONE*(Vector2(size.x,size.z).length()*.5+MARGIN+.01)
	obstacles.append([base,size*.5,cos(yaw),sin(yaw),tag])
	_record(boxes,base-radius,base+radius,index)

func switch_gate(id: String, active: bool) -> void:
	if not open.has(id): return
	open[id]=active
	barriers[id].disabled=active

func height(p: Vector3) -> float:
	if p.x< -2048 or p.z< -2048 or p.x>=2048 or p.z>=2048 or p.y< -452 or p.y>=132 or not p.is_finite(): return -INF
	var best:=-INF
	var indices:Array=cells.get(_bucket(p),[])
	for j in indices:
		var a:=floor_faces[j]
		var u:=floor_faces[j+1]-a
		var v:=floor_faces[j+2]-a
		var off:=p-a
		var det:=u.x*v.z-u.z*v.x
		if absf(det)<.0000001: continue
		var s:=(off.x*v.z-off.z*v.x)/det
		var t:=(u.x*off.z-u.z*off.x)/det
		if s<-.000045 or t<-.000045 or s+t>1.000045: continue
		var h:=a.y+s*u.y+t*v.y
		if h<=p.y+.69 and h>best: best=h
	return best

func prop_at(p: Vector3, extra: float=MARGIN, tall: float=1.74) -> String:
	for index in boxes.get(_bucket(p),[]):
		var part:Array=obstacles[index]
		var d:Vector3=p-part[0]
		var half:Vector3=part[1]
		if d.y+tall<=0 or d.y>=half.y*2: continue
		var ax:=absf(d.x*part[2]-d.z*part[3])-half.x
		var az:=absf(d.x*part[3]+d.z*part[2])-half.z
		if ax<=extra and az<=extra and Vector2(maxf(ax,0.),maxf(az,0.)).length_squared()<=extra*extra+.0000001:
			return part[4]
	return ""

func forbidden(p: Vector3) -> bool:
	var h:=height(p)
	if not is_finite(h): return true
	if not prop_at(Vector3(p.x,h,p.z)).is_empty(): return true
	if minf(minf(p.x+2048.,2048.-p.x),minf(p.z+2048.,2048.-p.z))<11.:
		for id in Map.GATES:
			if open[id]: continue
			var offset:Vector3=Map.GATES[id][0]-Map.BASE-p
			var along:float=offset.dot(Map.GATES[id][1])
			if along>=0 and along<=10.07+MARGIN and Vector2(offset.x,offset.z).length()<13.: return true
	return false

func gate_profile(id: String, tolerance: float=.00015) -> String:
	if not Map.GATES.has(id): return id+" 未知口"
	var c:Vector3=Map.GATES[id][0]-Map.BASE
	var d:Vector3=Map.GATES[id][1]
	var axis:=Vector3.BACK if d.x!=0 else Vector3.RIGHT
	for inward in [0,16]:
		for x in [-6,-3,0,3,6]:
			var target:Vector3=c+axis*x-d*inward
			if not _has_xyz(floor_faces,target,tolerance):
				return "%s 地坪 偏移 %d 内进 %d 缺顶点 %s"%[id,x,inward,target+Map.BASE]
		for pt in [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]:
			if not _has_xyz(walls,c+axis*pt.x+Vector3.UP*pt.y-d*inward,tolerance): return "%s 拱线 %s 内进 %d"%( [id,pt,inward] )
	return ""

func _has_xyz(data: PackedVector3Array, p: Vector3, tolerance: float) -> bool:
	for v in data:
		if v.distance_squared_to(p)<=tolerance*tolerance: return true
	return false
