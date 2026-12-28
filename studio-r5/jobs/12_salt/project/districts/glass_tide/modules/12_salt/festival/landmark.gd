extends Node3D

## 桂蜜台 · 一勺秋。位置相对本区四块交点，公开接口只收发岛内坐标。
const Batch := preload("sugar_mesh.gd")
const Oven := preload("confection.gd")
const Finish := preload("festival.gdshader")
const ORIGIN := Vector3(-10240,0,10496)
const WEST := [Vector3(-82,1.955,44.5),Vector3(-82,2.43,46),Vector3(-82,3.6,54),
	Vector3(-82,6.2,74),Vector3(-82,8,94)]
const SPAN := [Vector3(-79,8,97),Vector3(-63,8,97),Vector3(-56,10.1,97),
	Vector3(-49,11.15,97),Vector3(-42,10.1,97),Vector3(-35,8,97),Vector3(-27,8,97)]
const EAST := [Vector3(-15,1.955,44.5),Vector3(-15,2.43,46),Vector3(-15,4.6,64),
	Vector3(-15,7.4,84),Vector3(-15,8,90)]
const STAMP := Vector3(-22,8,102.5)
const WOOD := Color("93402b",0.9)
const DARK := Color("542c30",0.9)
const JADE := Color("227570",0.8)
const GOLD := Color("e9a447",0.8)
const ICING := Color("ffe3af",0.7)
const LIGHT := Color("ffb34b",0.5)
const BERRY := Color("dc3040",0.6)
const CHECK := Rect2(-105,44,180,152)

var _panels: Array[Rect2] = []
var _levels: Array[Vector3] = []
var _rails: Array[Rect2] = []
var _solids: Array[Vector3] = []
var _night := 0.0
var _low := false
var _focus := ORIGIN
var _surface := ShaderMaterial.new()
var _near: Node3D
var _body: StaticBody3D
var _site: Node3D
var _deck := Batch.new()
var _main := Batch.new()
var _fine := Batch.new()
var _flow := Batch.new()

func _init() -> void:
	for path: Array in [WEST,SPAN,EAST]:
		for i in range(1,path.size()):
			var a: Vector3 = path[i-1]
			var b: Vector3 = path[i]
			var side := Vector2(2.2,0) if a.x == b.x else Vector2(0,2.2)
			_panels.append(Rect2(Vector2(a.x,a.z)-side,Vector2(b.x-a.x,b.z-a.z)+side*2))
			var slope := (b.y-a.y)/(b.x-a.x+b.z-a.z)
			_levels.append(Vector3(0,a.y,slope) if a.x == b.x else Vector3(slope,a.y,0))
	_panels.append(Rect2(-85,94,6,6))
	_panels.append(Rect2(-27,90,15,15))
	_levels.append_array([Vector3(0,8,0),Vector3(0,8,0)])

func trail() -> PackedVector3Array:
	var route := PackedVector3Array(WEST)
	route.append(Vector3(-82,8,97))
	route.append_array(PackedVector3Array(SPAN))
	route.append(Vector3(-22,8,97))
	route.append(STAMP)
	return _island(route)

func return_walk() -> PackedVector3Array:
	var route := PackedVector3Array([STAMP,Vector3(-15,8,97)])
	for i in range(EAST.size()-1,-1,-1):
		route.append(EAST[i])
	return _island(route)

func _island(path: PackedVector3Array) -> PackedVector3Array:
	for i in path.size():
		path[i] += ORIGIN
	return path

func vista() -> PackedVector3Array:
	return _island(PackedVector3Array([Vector3(-111,37,53),Vector3(-37,21,119)]))

func anchors() -> Array:
	return []

func _height(rect: Rect2,level: Vector3,p: Vector2) -> float:
	return level.y+level.x*(p.x-rect.position.x)+level.z*(p.y-rect.position.y)

func floor_height(p: Vector3) -> float:
	var q := Vector2(p.x-ORIGIN.x,p.z-ORIGIN.z)
	if not CHECK.has_point(q):
		return -INF
	for i in _panels.size():
		var r := _panels[i]
		if q.x >= r.position.x and q.x <= r.end.x and q.y >= r.position.y and q.y <= r.end.y:
			return _height(r,_levels[i],q)
	return -INF

func blocked(p: Vector3) -> bool:
	var q := Vector2(p.x-ORIGIN.x,p.z-ORIGIN.z)
	if not CHECK.has_point(q):
		return false
	for rail in _rails:
		if rail.has_point(q):
			return true
	if is_finite(floor_height(p)):
		return false
	for s in _solids:
		if q.distance_squared_to(Vector2(s.x,s.z)) < s.y*s.y:
			return true
	return Oven.in_river(q)

func set_night(t: float) -> void:
	_night = clampf(t,0.0,1.0)
	if _surface.shader:
		_surface.set_shader_parameter("dusk",_night)

func set_low_detail(low: bool) -> void:
	_low = low
	set_focus(_focus)

func set_focus(p: Vector3) -> void:
	_focus = p
	if not _near:
		return
	var d := p.distance_squared_to(ORIGIN+Vector3(-42,12,111))
	var close := not _low and d < 240.0*240.0
	if _near.visible != close:
		_near.visible = close
		_surface.set_shader_parameter("simple",not close)

func _ready() -> void:
	_surface.shader = Finish
	_surface.set_shader_parameter("simple",false)
	_site = Node3D.new()
	_site.name = "GuimiFestival"
	_site.position = ORIGIN
	add_child(_site)
	_near = Node3D.new()
	_near.name = "NearGarnish"
	_site.add_child(_near)
	_body = StaticBody3D.new()
	_body.name = "Promenade"
	_site.add_child(_body)
	_walkway()
	var bakery := Oven.new(_main,_fine,_flow)
	_town(bakery)
	bakery.build()
	var banks := ConcavePolygonShape3D.new()
	banks.backface_collision = true
	banks.set_faces(bakery.banks)
	_collision(banks,Vector3.ZERO)
	for solid: Vector4 in bakery.obstacles:
		_round_solid(Vector3(solid.x,0,solid.z),solid.y,solid.w)
	var floor_mesh := _mount(_deck,_site,"BridgeDeck")
	_collision(floor_mesh.create_trimesh_shape(),Vector3.ZERO)
	_mount(_main,_site,"SugarMountains")
	_mount(_flow,_site,"CaramelAndCream",false)
	_mount(_fine,_near,"SeedsAndFiligree",false)
	_deck = null
	_main = null
	_fine = null
	_flow = null
	set_night(_night)
	set_focus(_focus)

func _mount(batch: Batch,parent: Node3D,label: String,shadow := true) -> ArrayMesh:
	var mesh := batch.bake()
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = _surface
	if not shadow:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return mesh

func _collision(shape: Shape3D,p: Vector3) -> CollisionShape3D:
	var hit := CollisionShape3D.new()
	hit.position = p
	hit.shape = shape
	_body.add_child(hit)
	return hit

func _round_solid(p: Vector3,r: float,h: float) -> void:
	_solids.append(Vector3(p.x,r,p.z))
	var cylinder := CylinderShape3D.new()
	cylinder.radius = r
	cylinder.height = h+4
	_collision(cylinder,p+Vector3.UP*(h*0.5-2))

func _walkway() -> void:
	# 踏板的三角网本身就是碰撞面，坡折点与 floor_height 共享参数。
	for i in _panels.size():
		var r := _panels[i]
		var ring := PackedVector3Array()
		for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			var q := r.position+uv*r.size
			ring.append(Vector3(q.x,_height(r,_levels[i],q),q.y))
		var deck_tint := Color("c77c45",0.95) if r.position.y > 94 else Color("d99e64",0.95)
		_deck.face(ring[0],ring[1],ring[2],ring[3],deck_tint,Vector3.UP)
		for j in 4:
			var a := ring[j]
			var b := ring[(j+1)%4]
			_main.face(a,b,b-Vector3.UP*0.4,a-Vector3.UP*0.4,DARK,Vector3.UP.cross(b-a))
		_main.face(ring[0]-Vector3.UP*0.4,ring[1]-Vector3.UP*0.4,ring[2]-Vector3.UP*0.4,ring[3]-Vector3.UP*0.4,WOOD,Vector3.DOWN)
	for path: Array in [WEST,SPAN,EAST]:
		for i in range(1,path.size()):
			var a: Vector3 = path[i-1]
			var b: Vector3 = path[i]
			var along_x := a.z == b.z
			var crossway := Vector3.BACK if along_x else Vector3.RIGHT
			for sign_side: float in [-1,1]:
				var off := crossway*sign_side*2.08
				var start := a if a.z > 45 else a.lerp(b,0.92)
				_rail(start+off,b+off)
				var mark := crossway*sign_side*1.61
				_main.beam(a+mark,b+mark,0.11,0.032,GOLD)
				var pieces := ceili(a.distance_to(b)/6.5)
				for k in pieces:
					var point := a.lerp(b,float(k)/pieces)
					if point.z < 46.0 or (along_x and point.x > -63 and point.x < -35):
						continue
					_pier(point+off*0.84)
			if a.z > 45 and (not along_x or i in [1,2,4,6]):
				for sign_side: float in [-1,1]:
					_lantern(a+crossway*sign_side*2.08,along_x or a.z < 55)
	# 转角与留印台只在非入口侧围栏。
	_rail(Vector3(-84.9,8,94),Vector3(-84.9,8,99.9))
	_rail(Vector3(-84.9,8,99.9),Vector3(-79,8,99.9))
	_rail(Vector3(-84.9,8,94),Vector3(-84.08,8,94))
	_rail(Vector3(-79.92,8,94),Vector3(-79,8,94))
	_rail(Vector3(-79,8,94),Vector3(-79,8,94.92))
	_rail(Vector3(-79,8,99.08),Vector3(-79,8,99.9))
	_rail(Vector3(-26.9,8,90.1),Vector3(-17.2,8,90.1))
	_rail(Vector3(-12.92,8,90.1),Vector3(-12.1,8,90.1))
	_rail(Vector3(-26.9,8,90.1),Vector3(-26.9,8,94.8))
	_rail(Vector3(-26.9,8,99.2),Vector3(-26.9,8,104.9))
	_rail(Vector3(-26.9,8,104.9),Vector3(-12.1,8,104.9))
	_rail(Vector3(-12.1,8,104.9),Vector3(-12.1,8,90.1))
	for x in [-83,-26,-20,-13]:
		for z in ([96,99] if x == -83 else [91,98,104]):
			_pier(Vector3(x,8,z))
	_arch()
	_lantern(Vector3(-84.9,8,99.9),true)
	_lantern(Vector3(-26.9,8,104.9),true)
	_lantern(Vector3(-12.1,8,90.1),true)
	_medallion()

func _pier(p: Vector3) -> void:
	_main.rod(Vector3(p.x,-2.5,p.z),p-Vector3.UP*0.24,0.47,0.29,DARK,8,false)
	_main.rod(p-Vector3.UP*1.0,p-Vector3.UP*0.39,0.34,0.63,WOOD,8)
	_main.rod(p-Vector3.UP*0.88,p-Vector3.UP*0.77,0.43,0.48,GOLD,8,false)

func _rail(a: Vector3,b: Vector3) -> void:
	var r := Rect2(Vector2(a.x,a.z),Vector2(b.x-a.x,b.z-a.z)).abs().grow(0.22)
	_rails.append(r)
	var box := BoxShape3D.new()
	var diff := b-a
	if a.z == b.z:
		box.size = Vector3(diff.length()+0.08,1.1,0.3)
	else:
		box.size = Vector3(0.3,1.1,diff.length()+0.08)
	var c := _collision(box,(a+b)*0.5+Vector3.UP*0.54)
	if a.z == b.z:
		c.rotation.z = atan(diff.y/diff.x)
	else:
		c.rotation.x = -atan(diff.y/diff.z)
	var count := ceili(a.distance_to(b)/2.45)
	for i in range(count+1):
		var p := a.lerp(b,float(i)/count)
		_main.beam(p-Vector3.UP*0.3,p+Vector3.UP*1.18,0.16,0.16,WOOD)
		_main.rod(p+Vector3.UP*1.15,p+Vector3.UP*1.31,0.145,0.056,GOLD,6)
		if i < count:
			var q := a.lerp(b,float(i+1)/count)
			var mid := (p+q)*0.5
			for end: Vector3 in [p,q]:
				_fine.beam(end+Vector3.UP*0.43,mid+Vector3.UP*0.93,0.068,0.074,WOOD)
	for h: float in [0.38,1.0]:
		_main.beam(a+Vector3.UP*h,b+Vector3.UP*h,0.14,0.115,WOOD if h<0.5 else DARK)

func _arch() -> void:
	for z: float in [94.99,99.01]:
		var last := Vector3(-63,4.58,z)
		for i in range(1,17):
			var f := i/8.0-1.0
			var v := Vector3(-49+14*f,9.58-5*f*f,z)
			_main.beam(last,v,0.53,0.64,WOOD)
			_main.beam(last-Vector3.UP*0.31,v-Vector3.UP*0.31,0.54,0.11,GOLD)
			var top := floor_height(ORIGIN+v)-0.37
			_main.beam(v,Vector3(v.x,top,z),0.245,0.24,DARK)
			if i%2 == 0 and z < 97:
				_main.beam(v,Vector3(v.x,v.y,194-z),0.21,0.24,JADE)
			last = v

func _lantern(p: Vector3,warm: bool) -> void:
	_main.rod(p,p+Vector3.UP*2.05,0.096,0.067,DARK,6)
	var bulb := p+Vector3.UP*2.33
	var col := LIGHT if warm else Color("62f0da",0.1)
	_main.rod(bulb-Vector3.UP*0.38,bulb-Vector3.UP*0.30,0.17,0.26,GOLD,8)
	_main.rod(bulb-Vector3.UP*0.31,bulb,0.2,0.35,col,10,false)
	_main.rod(bulb,bulb+Vector3.UP*0.3,0.35,0.2,col,10,false)
	_main.rod(bulb+Vector3.UP*0.29,bulb+Vector3.UP*0.49,0.44,0.09,JADE,8)
	_main.rod(bulb+Vector3.UP*0.47,bulb+Vector3.UP*0.63,0.09,0.035,GOLD,6)
	for j in 5:
		var side := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/5)
		for s: float in [-1,1]:
			_fine.rod(bulb+side*0.35,bulb+side*0.21+Vector3.UP*(0.3*s),0.015,0.013,WOOD,4,false)

func _medallion() -> void:
	var center := STAMP+Vector3.UP*0.009
	_main.rod(STAMP,center,1.32,1.3,JADE,32)
	for i in 8:
		var v := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8)
		var w := v.rotated(Vector3.UP,PI/4)
		_main.beam(center+v*1.19,center+w*1.19,0.07,0.017,LIGHT)
		var a := center+Vector3.UP*0.008
		_main.face(a+v*0.18,a+v*0.61+w*0.21,a+v*1.01,a+v*0.61-w*0.21,GOLD,Vector3.UP)

func _town(bakery: Oven) -> void:
	for row in [[-4,97,7.0,8.0,3],[-23.5,82,5.5,8,2],[-3,77,5.8,6.9,1],
			[-65,110,6.3,10.2,2],[-92,86,5.5,6.4,1],[-91,140,6.1,9.3,2]]:
		var site := Vector3(row[0],0,row[1])
		var r: float = row[2]
		var h: float = row[3]
		bakery.cake(site,r,-3,h,Color("b55d38"),ICING,36)
		for i in int(row[4]):
			var p := site+Vector3.UP*(h+i*3.93)
			var w := r*(0.59-i*0.09)
			_storey(p,w,i)
			_roof(p+Vector3.UP*3.57,w+1.24,1.51)
		var finial := site+Vector3.UP*(h+(int(row[4])-1)*3.93+5.08)
		_main.rod(finial,finial+Vector3.UP*0.87,0.22,0.042,GOLD)
	# 从桥脊看去，牌楼的空窗正好框住镇内灯火。
	var arch := Vector3(-25.2,8,97)
	for s: float in [-1,1]:
		var foot := arch+Vector3.BACK*2.22*s
		_main.rod(foot,foot+Vector3.UP*4.4,0.21,0.155,WOOD,10)
		_main.rod(foot,foot+Vector3.UP*0.48,0.32,0.26,JADE)
		_main.beam(foot+Vector3.UP*2.96,arch+Vector3(0,4,1.23*s),0.22,0.24,GOLD)
		_rails.append(Rect2(foot.x-0.33,foot.z-0.33,0.66,0.66))
		var post := CylinderShape3D.new()
		post.radius = 0.26
		post.height = 4.4
		_collision(post,foot+Vector3.UP*2.2)
	_main.beam(arch+Vector3(0,4,-2.77),arch+Vector3(0,4,2.77),0.44,0.42,DARK)
	_roof(arch+Vector3.UP*4.3,2.96,1.46)

func _storey(p: Vector3,w: float,level: int) -> void:
	for j in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP,j*PI/2)
		var axis := out.cross(Vector3.UP)
		var face := p+out*w
		var a := face-axis*w
		var b := face+axis*w
		var h := Vector3.UP*3.63
		_main.face(a,b,b+h,a+h,ICING,out)
		_main.rod(a,a+h,0.19,0.15,DARK)
		for y: float in [0.26,0.91,2.78,3.36]:
			_main.beam(a+Vector3.UP*y,b+Vector3.UP*y,0.28,0.16,WOOD)
		for k in 3:
			var center := face+out*0.055+axis*(k-1)*w*0.61+Vector3.UP*1.85
			var pane := axis*w*0.222
			var rise := Vector3.UP*0.89
			var tint := LIGHT.darkened(0.085*((k+level+j)%4))
			_main.face(center-pane-rise,center+pane-rise,center+pane+rise,center-pane+rise,tint,out)
			for sign_side: float in [-1,1]:
				var jamb := center+pane*sign_side+out*0.04
				_main.beam(jamb-rise,jamb+rise,0.114,0.13,DARK)
			_main.beam(center-rise,center+rise,0.083,0.082,WOOD)
			_fine.beam(center-pane,center+pane,0.079,0.079,DARK)
			for s: float in [-1,1]:
				_fine.beam(center+rise*s,center+pane,0.046,0.05,GOLD)
				_fine.beam(center+rise*s,center-pane,0.046,0.05,GOLD)

func _roof(p: Vector3,w: float,h: float) -> void:
	# 四面攒尖，内圈陡、外圈缓，四角单独挑高。糖釉包住檐口。
	for j in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP,j*PI/2)
		var axis := out.cross(Vector3.UP)
		var previous := PackedVector3Array()
		for i in range(11):
			var u := (i-5)/5.0
			var v := out+axis*u
			var curve := PackedVector3Array([p+v*0.09+Vector3.UP*h,
				p+v*w*0.48+Vector3.UP*h*0.33,
				p+v*w+Vector3.UP*(0.62*pow(u,4))])
			if i:
				for k in 2:
					_main.face(previous[k],curve[k],curve[k+1],previous[k+1],JADE.darkened((i%3)*0.04),Vector3.UP)
				var lip := Vector3.DOWN*0.24
				_main.face(previous[2],curve[2],curve[2]+lip,previous[2]+lip,WOOD,out)
				_main.beam(previous[2],curve[2],0.091,0.103,ICING)
				_main.beam(previous[2]+lip,curve[2]+lip,0.097,0.084,GOLD)
			if i == 0:
				_main.beam(curve[0],curve[1],0.18,0.18,GOLD)
				_main.beam(curve[1],curve[2],0.18,0.18,GOLD)
				_main.rod(curve[2],curve[2]+v*0.29+Vector3.UP*0.41,0.15,0.035,GOLD)
			elif i < 10:
				_fine.beam(curve[0],curve[1],0.071,0.094,JADE.lightened(0.27))
				_fine.beam(curve[1],curve[2],0.079,0.12,JADE.lightened(0.23))
			previous = curve
	_main.rod(p+Vector3.UP*(h-0.14),p+Vector3.UP*(h+0.23),0.26,0.084,GOLD,8)
