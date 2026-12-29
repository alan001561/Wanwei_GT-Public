extends RefCounted

## 与碰撞共用 ArrayMesh 的最终三角面。分桶只做检索，不做高度栅格。
const ROOT="res://districts/glass_deep/35_reunion/"
const HOME=Vector3(8192,-228,8192)
const CELL=8.0
const RADIUS=.337
const HEIGHT=1.76
var triangles:=PackedVector3Array()
var bins: Dictionary={}
var covers: Dictionary={}
var obstacles: Array=[]
var flags: Dictionary={}
var shapes: Dictionary={}
var models: Dictionary={}
var area_meshes: Dictionary={}
var floor_body: StaticBody3D
var solid_body: StaticBody3D
var atlas: Dictionary
var last_fault: String=""

static func v(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

static func in_bounds(p: Vector3) -> bool:
	return p.is_finite() and p.x>=6144.0 and p.x<10240.0 and p.z>=6144.0 and p.z<10240.0 and p.y>=-680.0 and p.y< -96.0

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.)/256.),floori((p.z+16384.)/256.))

func model(key: String) -> ArrayMesh:
	if not models.has(key):
		models[key]=load(ROOT+"mesh/"+key+".res")
	return models[key]

func setup(parent: Node3D,chart: Dictionary) -> void:
	atlas=chart
	floor_body=StaticBody3D.new()
	floor_body.name="35_Walkable"
	floor_body.collision_layer=1
	floor_body.collision_mask=0
	parent.add_child(floor_body)
	solid_body=StaticBody3D.new()
	solid_body.name="35_Enclosure"
	solid_body.collision_layer=2
	solid_body.collision_mask=0
	parent.add_child(solid_body)
	for item in chart.areas:
		if item[1] not in ["walk","tunnel","rock"]:continue
		var mesh:=model(item[0])
		var vertices:=mesh.get_faces()
		var cs:=CollisionShape3D.new()
		cs.name=item[0]
		var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(vertices)
		shape.backface_collision=true
		cs.shape=shape
		area_meshes[item[0]]=mesh
		if item[1]=="walk":
			floor_body.add_child(cs)
			_index(vertices)
		else:solid_body.add_child(cs)
	for item in chart.solids:
		_add_solid(item)

func _put(bucket: Dictionary,a: float,b: float,c: float,d: float,index: int) -> void:
	for x in range(floori(a/CELL),floori(c/CELL)+1):
		for z in range(floori(b/CELL),floori(d/CELL)+1):
			var id:=Vector2i(x,z)
			if not bucket.has(id):bucket[id]=[]
			bucket[id].append(index)

func _index(faces: PackedVector3Array) -> void:
	var first:=triangles.size()
	triangles.append_array(faces)
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		_put(bins,minf(a.x,minf(b.x,c.x))-.003,minf(a.z,minf(b.z,c.z))-.003,
			maxf(a.x,maxf(b.x,c.x))+.003,maxf(a.z,maxf(b.z,c.z))+.003,i+first)

func _add_solid(item: Array) -> void:
	var p:=v(item[0])
	var dims:=Vector2(item[1][0],item[1][1])
	var h: float=item[2]
	var group: String=item[3]
	var angle: float=item[4]
	var cs:=CollisionShape3D.new()
	cs.name="35_Contact_"+str(obstacles.size())
	var r: float=dims.x
	if dims.y==0.:
		var shape:=CylinderShape3D.new()
		shape.radius=dims.x
		shape.height=h
		cs.shape=shape
	else:
		var shape:=BoxShape3D.new()
		shape.size=Vector3(dims.x,h,dims.y)
		cs.shape=shape
		r=dims.length()*.5
	cs.position=p+Vector3.UP*h*.5
	cs.rotation.y=angle
	if not shapes.has(group):shapes[group]=[]
	shapes[group].append(cs)
	if group!="base":
		cs.disabled=true
		flags[group]=false
	solid_body.add_child(cs)
	r+=.48
	_put(covers,p.x-r,p.z-r,p.x+r,p.z+r,obstacles.size())
	obstacles.append([p,dims,h,group,cos(angle),sin(angle)])

func enable(group: String,on: bool) -> void:
	if flags.get(group,false)==on:return
	flags[group]=on
	for cs in shapes.get(group,[]):
		cs.disabled=not on

func floor_height(p: Vector3) -> float:
	if not in_bounds(p):return -INF
	var q:=p-HOME
	var coord:=Vector2i(floori(q.x/CELL),floori(q.z/CELL))
	if not bins.has(coord):return -INF
	var best: float=-INF
	var nearest:=3.25
	for i: int in bins[coord]:
		var a:=triangles[i]
		var b:=triangles[i+1]-a
		var c:=triangles[i+2]-a
		var x:=q.x-a.x
		var z:=q.z-a.z
		var det:=b.x*c.z-b.z*c.x
		if absf(det)<.0000001:continue
		var u: float=(x*c.z-z*c.x)/det
		if u<-.00008 or u>1.00008:continue
		var w: float=(b.x*z-b.z*x)/det
		if w<-.00008 or u+w>1.00008:continue
		var y:=a.y+b.y*u+c.y*w
		var distance:=absf(y-q.y)
		if distance<nearest:
			nearest=distance
			best=y+HOME.y
	return best

func covered(local: Vector3,radius: float=RADIUS,group_only: String="") -> bool:
	var id:=Vector2i(floori(local.x/CELL),floori(local.z/CELL))
	if not covers.has(id):return false
	for i: int in covers[id]:
		var part: Array=obstacles[i]
		var center: Vector3=part[0]
		var dims: Vector2=part[1]
		var group: String=part[3]
		if group_only!="" and group!=group_only:continue
		if group!="base" and not flags.get(group,false):continue
		if local.y+HEIGHT<=center.y or local.y>=center.y+part[2]-.001:continue
		var x: float=local.x-center.x
		var z: float=local.z-center.z
		if dims.y==0.:
			if x*x+z*z<(radius+dims.x)*(radius+dims.x):return true
		else:
			var dx:=maxf(0.,absf(x*part[4]-z*part[5])-dims.x*.5)
			var dz:=maxf(0.,absf(z*part[4]+x*part[5])-dims.y*.5)
			if dx*dx+dz*dz<radius*radius:return true
	return false

func blocked(p: Vector3) -> bool:
	var y:=floor_height(p)
	if not is_finite(y):return true
	var q:=p-HOME
	q.y=y-HOME.y
	return covered(q)

func profile_report(id: String,override_vertices: PackedVector3Array=PackedVector3Array()) -> Array:
	var problems=[]
	var west:=id=="D34_35"
	var center:=Vector3(-2048,-96,160) if west else Vector3(-544,-48,-2048)
	var along:=Vector3.BACK if west else Vector3.RIGHT
	var inward:=Vector3.RIGHT if west else Vector3.BACK
	var stem: String="35_"+id
	if not area_meshes.has(stem+"_deck") or not area_meshes.has(stem+"_roof"):
		return [id+" 缺少剖面网格"]
	var deck: Array=area_meshes[stem+"_deck"].surface_get_arrays(0)
	var roof: Array=area_meshes[stem+"_roof"].surface_get_arrays(0)
	if area_meshes[stem+"_deck"].surface_get_name(0)!="deep_slate_01":
		problems.append(id+" 地坪材质标识")
	var vertices: PackedVector3Array=deck[Mesh.ARRAY_VERTEX] if override_vertices.is_empty() else override_vertices
	var normal: PackedVector3Array=deck[Mesh.ARRAY_NORMAL]
	var colors: PackedVector2Array=deck[Mesh.ARRAY_TEX_UV2]
	for depth in [0.,10.,16.]:
		for v0 in [-6.,-3.,0.,3.,6.]:
			var point: Vector3=center+along*v0+inward*depth
			var near:=INF
			var match_i: int=-1
			for j in vertices.size():
				if vertices[j].distance_to(point)<near:
					near=vertices[j].distance_to(point)
					match_i=j
			if near>.00045:
				problems.append("%s 深%.0f 偏移%+.0f 地坪 Δ%.3f毫米"%[id,depth,v0,near*1000])
			elif normal[match_i].distance_to(Vector3.UP)>.0002:
				problems.append(id+" 地坪法线 "+str(point))
			elif absf(colors[match_i].x)>.00001:
				problems.append(id+" deep_slate_01 "+str(point))
		for key in [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]:
			var point: Vector3=center+along*float(key[0])+inward*depth+Vector3.UP*float(key[1])
			if not roof[Mesh.ARRAY_VERTEX].has(point):problems.append(id+" 拱顶 "+str(point))
	return problems
