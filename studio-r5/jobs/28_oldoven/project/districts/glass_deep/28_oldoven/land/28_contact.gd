extends RefCounted

# 胶囊底为查询点。接近一步高的面才可向上取到，重叠层沿玩家高度筛选。
const HEIGHT := 1.74
const RADIUS := 0.32
const STEP := 0.365
const DROP := 0.61
const GRID := 8.0
const EXTENT := Rect2(-2048,2048,4096,4096)
var floors := {}
var solids := {}
var overlays := {}
var cells := {}
var rock_bases:=[]

class Face:
	var a:Vector3
	var u:Vector3
	var v:Vector3
	var inv:float
	var label:String
	var normal:Vector3
	func _init(p:Vector3,q:Vector3,r:Vector3,kind:String) -> void:
		a=p
		u=q-p
		v=r-p
		var det:=u.x*v.z-u.z*v.x
		assert(absf(det)>0.000001)
		inv=1.0/det
		label=kind
		normal=u.cross(v).normalized()
		if normal.y<0.0:normal=-normal
	func sample(p:Vector3) -> float:
		var x:=p.x-a.x
		var z:=p.z-a.z
		var bu:float=(x*v.z-z*v.x)*inv
		if bu<-.00005 or bu>1.00005:return -INF
		var bv:float=(z*u.x-x*u.z)*inv
		if bv<-.00005 or bv+bu>1.00005:return -INF
		return a.y+bu*u.y+bv*v.y

class Barrier:
	var p:Vector3
	var half:Vector3
	var yaw:float
	var c:float
	var s:float
	var top:float
	var bottom:float
	var owner:String
	var grade:=0.0
	var bottom_grade:=0.0
	var walk_top:=false
	func _init(at:Vector3,size:Vector3,angle:float,who:String) -> void:
		p=at
		half=size*.5
		yaw=angle
		c=cos(yaw)
		s=sin(yaw)
		bottom=p.y-half.y
		top=p.y+half.y
		owner=who
	func hits(a:Vector3,r:float,h:float) -> bool:
		var z_delta:=a.z-p.z
		if a.y>=top+grade*z_delta-.009 or a.y+h<=bottom+bottom_grade*z_delta+.003:return false
		var x:=a.x-p.x
		var z:=a.z-p.z
		var dx:=maxf(absf(c*x-s*z)-half.x,0)
		var dz:=maxf(absf(s*x+c*z)-half.z,0)
		# 仅邻接的可踏面允许预抬脚，中心未跨界前仍由原剖面给出实际高度。
		if walk_top and h>=HEIGHT-.01 and (dx>0. or dz>0.):
			# 半径大于单级进深时，脚心尚未踏入第一级，圆弧就触到第二级。
			# 两级均可在一步内接触，抬脚只由实际落点决定。
			var front:=.2 if minf(half.x,half.z)<=.181 else 0.
			if top+grade*z_delta-a.y<=STEP+front:return false
		return dx*dx+dz*dz < maxf(0.000001,r*r)

class CliffBase extends Barrier:
	var contour:PackedVector2Array
	func _init(points:PackedVector2Array,lo:Vector3,hi:Vector3) -> void:
		super((lo+hi)*.5,hi-lo,0.,"28_谷壁岩脚")
		contour=Geometry2D.convex_hull(points)
	func hits(a:Vector3,r:float,h:float) -> bool:
		if not super.hits(a,r,h):return false
		var xz:=Vector2(a.x,a.z)
		if Geometry2D.is_point_in_polygon(xz,contour):return true
		for i in range(1,contour.size()):
			if Geometry2D.get_closest_point_to_segment(xz,contour[i-1],contour[i]).distance_squared_to(xz)<r*r:return true
		return false

func rock(parent:Node3D,faces:PackedVector3Array,level:float) -> void:
	# 只把与脚下相交的岩层投影为轮廓，空中挑出的岩檐不扩大脚下碰撞。
	var pts:=PackedVector2Array()
	var lower:=Vector3.INF
	var upper:=-Vector3.INF
	for i in faces.size():
		var a:=faces[i]
		var b:=faces[i-i%3+(i+1)%3]
		lower=lower.min(a)
		upper=upper.max(a)
		if a.y>=level-.04 and a.y<=level+HEIGHT:pts.append(Vector2(a.x,a.z))
		for y in [level-.04,level+HEIGHT]:
			if (a.y-y)*(b.y-y)<0:
				var pos:=a.lerp(b,(y-a.y)/(b.y-a.y))
				pts.append(Vector2(pos.x,pos.z))
	if pts.size()<3:return
	var item:=CliffBase.new(pts,lower,upper)
	rock_bases.append(item)
	index_rect(solids,item,lower-Vector3.ONE,upper+Vector3.ONE)
	var body:=StaticBody3D.new()
	body.name="28_谷壁实岩"
	var col:=CollisionShape3D.new()
	var shape:=ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision=true
	col.shape=shape
	body.add_child(col)
	parent.add_child(body)

static func address(p:Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.)/256.),floori((p.z+16384.)/256.))

static func inside(p:Vector3) -> bool:
	return p.is_finite() and p.x>=-2048 and p.x<2048 and p.y>=-680 and p.y< -96 and p.z>=2048 and p.z<6144

static func key(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/GRID),floori(p.z/GRID))

static func index_rect(bucket:Dictionary, obj, low:Vector3, high:Vector3) -> void:
	var l:=key(low)
	var r:=key(high)
	for i in range(l.x,r.x+1):
		for j in range(l.y,r.y+1):
			var k:=Vector2i(i,j)
			if not bucket.has(k):bucket[k]=[]
			bucket[k].append(obj)

func triangle(p:Vector3,q:Vector3,r:Vector3,kind:String,group:="") -> void:
	var f:=Face.new(p,q,r,kind)
	if group.is_empty():
		index_rect(floors,f,p.min(q).min(r)-Vector3(.002,0,.002),p.max(q).max(r)+Vector3(.002,0,.002))
	else:
		var layer=overlay(group)
		index_rect(layer.floors,f,p.min(q).min(r)-Vector3(.002,0,.002),p.max(q).max(r)+Vector3(.002,0,.002))
	var cell:=address((p+q+r)/3.0)
	cells[cell]=true

func overlay(group:String) -> Dictionary:
	if not overlays.has(group):overlays[group]={"floors":{},"solids":{}}
	return overlays[group]

func clear(group:String) -> void:
	overlays.erase(group)

func plane(center:Vector3,w:float,d:float,angle:float,group:String,kind:="28_timber") -> void:
	var side:=Vector3(w*.5,0,0).rotated(Vector3.UP,angle)
	var back:=Vector3(0,0,d*.5).rotated(Vector3.UP,angle)
	triangle(center-side-back,center+side-back,center+side+back,kind,group)
	triangle(center-side-back,center+side+back,center-side+back,kind,group)

func box(parent:Node3D,p:Vector3,size:Vector3,yaw:=0.0,who:="28_wall",group:="") -> Barrier:
	var obj:=Barrier.new(p,size,yaw,who)
	var reach:=Vector3(absf(obj.c)*obj.half.x+absf(obj.s)*obj.half.z+.75,0,absf(obj.s)*obj.half.x+absf(obj.c)*obj.half.z+.75)
	index_rect(solids if group=="" else overlay(group).solids,obj,p-reach,p+reach)
	if parent!=null:
		physical_box(parent,p,size,yaw,who)
	return obj

static func physical_box(parent:Node3D,p:Vector3,size:Vector3,yaw:float,who:String) -> StaticBody3D:
	var body:=StaticBody3D.new()
	body.name="28_body_"+who
	var shape:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	bounds.size=size
	shape.shape=bounds
	body.add_child(shape)
	parent.add_child(body)
	body.position=p
	body.rotation.y=yaw
	return body

func pick_floor(p:Vector3,base_only:=false,ceiling:=STEP) -> float:
	if not inside(p):return -INF
	var k:=key(p)
	var best:float=-INF
	for f in floors.get(k,[]):
		var y:float=f.sample(p)
		if y>best and y<=p.y+ceiling:best=y
	if not base_only:
		for layer in overlays.values():
			for f in layer.floors.get(k,[]):
				var y:float=f.sample(p)
				if y>best and y<=p.y+ceiling:best=y
	return best

func material_at(p:Vector3) -> String:
	var best:float=-INF
	var label:=""
	var k:=key(p)
	var lists:=[floors]
	for layer in overlays.values():lists.append(layer.floors)
	for src in lists:
		for f in src.get(k,[]):
			var y:float=f.sample(p)
			if y>best and y<=p.y+STEP:
				best=y
				label=f.label
	return label

func obstacle(p:Vector3,r:=RADIUS,h:=HEIGHT,skip:="") -> String:
	var cell:=key(p)
	for o in solids.get(cell,[]):
		if o.owner!=skip and o.hits(p,r,h):return o.owner
	for layer in overlays.values():
		for o in layer.solids.get(cell,[]):
			if o.owner!=skip and o.hits(p,r,h):return o.owner
	return ""

func blocked(p:Vector3) -> bool:
	var y:=pick_floor(p)
	if not is_finite(y) or y<p.y-DROP:return true
	p.y=y
	return obstacle(p)!=""

func step_to(p:Vector3,delta:Vector3,slide:=true) -> Vector3:
	delta.y=0
	var steps:=maxi(1,ceili(delta.length()/.186))
	var step:=delta/float(steps)
	for _i in steps:
		var dest:=p+step
		var y:=pick_floor(dest)
		if y>=p.y-DROP:
			dest.y=y
			if obstacle(dest).is_empty():
				p=dest
				continue
		if not slide:return p
		# 贴墙移动仍逐轴复验，禁止对角线越过墙脚。
		for edge in [Vector3(step.x,0,0),Vector3(0,0,step.z)]:
			dest=p+edge
			y=pick_floor(dest)
			if y>=p.y-DROP:
				dest.y=y
				if obstacle(dest).is_empty():p=dest
	return p

func shorten_camera(origin:Vector3,offset:Vector3,radius:=.23) -> float:
	var dist:=offset.length()
	if dist<.01:return 0.
	var samples:=maxi(1,ceili(dist/(radius*.54)))
	for i in range(1,samples+1):
		var pos:=origin+offset*(float(i)/samples)
		var foot:=pos-Vector3.UP*radius
		if obstacle(foot,radius,2*radius)!="" or pick_floor(pos,false,.01)>foot.y:
			return maxf(0.,dist*float(i-1)/samples-.032)
	return dist
