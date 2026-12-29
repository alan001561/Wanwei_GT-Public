extends RefCounted
## 高度三角网是谷底。桥、洞顶和边口另有实体，不用高度图替代多层地形。
const DIR := "res://districts/glass_deep/33_flamehorn/"
const SIZE := 128
const WEST := -2048
const NORTH := 6144
const EAST := 2048
const SOUTH := 10240
const BRIDGE := Rect2(-3.33,8048.,6.66,56.)
const Y_DECK := -230.
const PROFILE := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const SEAMS := {
	"D32_33":[Vector3(-2048,-252,8864),Vector3.LEFT,Vector3.BACK],
	"D33_34":[Vector3(2048,-288,8608),Vector3.RIGHT,Vector3.BACK],
	"D28_33":[Vector3(160,-288,6144),Vector3.FORWARD,Vector3.RIGHT]
}
var xline: PackedFloat32Array
var zline: PackedFloat32Array
var heights: PackedFloat32Array
var coloring: PackedByteArray
var lut_x: PackedInt32Array
var lut_z: PackedInt32Array
var cols: int
var rows: int
var layout: Dictionary
var lib: RefCounted
var field: Node3D
var cells := {}
var active := Vector2i(-1000,-1000)
var low := false
var route_meshes := {}
var pending := []
var water_mark := 0
var mesh_count := 0

func _init(book: RefCounted, parent: Node3D):
	lib = book
	field = Node3D.new()
	field.name = "33_朱岩谷底"
	parent.add_child(field)
	var f := FileAccess.open(DIR+"33_strata.bin", FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii()!="F33L" or f.get_32()!=2:
		push_error("33_石庭地层缺失或格式不符")
		return
	cols = f.get_32()
	rows = f.get_32()
	xline = f.get_buffer(4*cols).to_float32_array()
	zline = f.get_buffer(4*rows).to_float32_array()
	heights = f.get_buffer(4*cols*rows).to_float32_array()
	coloring = f.get_buffer(cols*rows)
	assert(f.get_position()==f.get_length())
	f.close()
	for i in range(4097):
		lut_x.append(xline.bsearch(WEST+i,false)-1)
		lut_z.append(zline.bsearch(NORTH+i,false)-1)
	layout = JSON.parse_string(FileAccess.get_file_as_string(DIR+"33_paths.json"))
	for key in SEAMS: _arch(key)
	_ceiling()

static func contains(p: Vector3) -> bool:
	return p.x>=WEST and p.x<EAST and p.z>=NORTH and p.z<SOUTH and p.y>=-680. and p.y< -96.

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.)/256.),floori((p.z+16384.)/256.))

func sample(x: float, z: float) -> float:
	if x<WEST or x>EAST or z<NORTH or z>SOUTH: return -INF
	var i := mini(cols-2,lut_x[floori(x)-WEST])
	var j := mini(rows-2,lut_z[floori(z)-NORTH])
	var dx := (x-xline[i])/(xline[i+1]-xline[i])
	var dz := (z-zline[j])/(zline[j+1]-zline[j])
	var k := i+cols*j
	if dx+dz<=1.:
		var a := heights[k]
		return a+dx*(heights[k+1]-a)+dz*(heights[k+cols]-a)
	var d := heights[k+cols+1]
	return d+(1.-dx)*(heights[k+cols]-d)+(1.-dz)*(heights[k+1]-d)

func floor_at(p: Vector3) -> float:
	if not contains(p): return -INF
	if BRIDGE.has_point(Vector2(p.x,p.z)) and p.y>=Y_DECK-1.12:
		return Y_DECK
	var y := sample(p.x,p.z)
	if p.y<y-1.25: return -INF
	return y

func road(x: float, z: float) -> float:
	if x<WEST or x>=EAST or z<NORTH or z>=SOUTH:return 0.
	return coloring[lut_x[floori(x)-WEST]+cols*lut_z[floori(z)-NORTH]]/255.

func focus(p: Vector3, cheap: bool, immediate:=false) -> void:
	var c := Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	if c==active and low==cheap: return
	active = c
	low = cheap
	var radius := 1 if low else 2
	var wish: Dictionary = {}
	pending.clear()
	for dist in range(radius+1):
		for z in range(c.y-dist,c.y+dist+1):
			for x in range(c.x-dist,c.x+dist+1):
				var key := Vector2i(x,z)
				if x< -16 or x>15 or z<48 or z>79 or wish.has(key):continue
				wish[key] = true
				if not cells.has(key):
					if dist<2 or immediate: _tile(key)
					else: pending.append(key)
	for key in cells.keys():
		if not wish.has(key):
			var tile: Node3D = cells[key]
			field.remove_child(tile)
			tile.free()
			cells.erase(key)
	water_mark = maxi(water_mark,cells.size())

func stream_one() -> void:
	if pending.is_empty(): return
	_tile(pending.pop_front())
	water_mark = maxi(water_mark,cells.size())

func _normal(i: int, j: int) -> Vector3:
	var l := maxi(0,i-1)
	var r := mini(cols-1,i+1)
	var u := maxi(0,j-1)
	var b := mini(rows-1,j+1)
	return Vector3((heights[l+cols*j]-heights[r+cols*j])/(xline[r]-xline[l]),1.,(heights[i+cols*u]-heights[i+cols*b])/(zline[b]-zline[u])).normalized()

func _tile(key: Vector2i) -> void:
	var x0 := key.x*SIZE
	var z0 := key.y*SIZE
	var i0 := lut_x[x0-WEST]
	var j0 := lut_z[z0-NORTH]
	var w := 1+lut_x[x0+SIZE-WEST]-i0
	var h := 1+lut_z[z0+SIZE-NORTH]-j0
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var faces := PackedInt32Array()
	v.resize(w*h)
	n.resize(w*h)
	c.resize(w*h)
	faces.resize(6*(w-1)*(h-1))
	var k := 0
	var f := 0
	var at_border := key.x in [-16,15] or key.y==48
	for j in range(j0,j0+h):
		for i in range(i0,i0+w):
			var idx := j*cols+i
			v[k] = Vector3(xline[i]-x0,heights[idx],zline[j]-z0)
			n[k] = _normal(i,j)
			c[k] = Color(coloring[idx]/255.,0,0,1)
			if j<j0+h-1 and i<i0+w-1:
				var gap := false
				if at_border:
					var mx := .5*(xline[i]+xline[i+1])
					var mz := .5*(zline[j]+zline[j+1])
					gap = (mx< -2032. and absf(mz-8864.)<6.) or (mx>2032. and absf(mz-8608.)<6.) or (mz<6160. and absf(mx-160.)<6.)
				if not gap:
					faces[f]=k; faces[f+1]=k+1; faces[f+2]=k+w
					faces[f+3]=k+1; faces[f+4]=k+w+1; faces[f+5]=k+w
					f += 6
			k += 1
	faces.resize(f)
	var tile := _surface("33_层理_%d_%d"%[key.x,key.y],v,n,c,faces,"floor",true,Vector3(x0,0,z0))
	cells[key] = tile
	mesh_count += 1

func _surface(label: String, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, mat: String, solid: bool, at:=Vector3.ZERO) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=n
	if not c.is_empty(): arrays[Mesh.ARRAY_COLOR]=c
	arrays[Mesh.ARRAY_INDEX]=idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	m.surface_set_material(0,lib.glazes[mat])
	m.resource_name=label
	var mesh := MeshInstance3D.new()
	mesh.name=label
	mesh.mesh=m
	mesh.position=at
	if solid:
		var body := StaticBody3D.new()
		body.name="33_同剖面"
		body.collision_layer=1
		body.collision_mask=0
		var col := CollisionShape3D.new()
		col.shape=m.create_trimesh_shape()
		col.shape.backface_collision=true
		body.add_child(col)
		mesh.add_child(body)
	field.add_child(mesh)
	return mesh
# 顶点按独立面留法线，接缝的正轴始终由契约给定。
func _quad(v: PackedVector3Array, n: PackedVector3Array, ids: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	var k := v.size()
	v.append(a); v.append(b); v.append(c); v.append(d)
	for i in 4: n.append(normal)
	if (b-a).cross(c-a).dot(normal)>0:
		ids.append_array(PackedInt32Array([k,k+2,k+1,k,k+3,k+2]))
	else:
		ids.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))

func _arch(id: String) -> void:
	var start: Vector3 = SEAMS[id][0]
	var inside: Vector3 = -SEAMS[id][1]
	var axis: Vector3 = SEAMS[id][2]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ids := PackedInt32Array()
	for offset in [-6.,-3.,0.,3.]:
		var a := axis*float(offset)
		var b := a+axis*3.
		_quad(v,n,ids,a,b,b+inside*16.,a+inside*16.,Vector3.UP)
	for i in 6:
		var p: Vector2 = PROFILE[i]
		var q: Vector2 = PROFILE[i+1]
		var a := axis*p.x+Vector3.UP*p.y
		var b := axis*q.x+Vector3.UP*q.y
		var normal := (axis*(q.y-p.y)-Vector3.UP*(q.x-p.x)).normalized()
		_quad(v,n,ids,a,b,b+inside*16.,a+inside*16.,normal)
	var part := _surface("33_接应_"+id,v,n,PackedColorArray(),ids,"deep_slate_01",true,start)
	route_meshes[id] = part
	# 石门以上的封岩。加厚只向内延伸。
	v=PackedVector3Array(); n=PackedVector3Array(); ids=PackedInt32Array()
	for i in range(1,5):
		var a: Vector3=axis*PROFILE[i].x+Vector3.UP*PROFILE[i].y
		var b: Vector3=axis*PROFILE[i+1].x+Vector3.UP*PROFILE[i+1].y
		var top_a:=a;top_a.y=-101.-start.y
		var top_b:=b;top_b.y=top_a.y
		_quad(v,n,ids,a,b,top_b,top_a,inside)
		_quad(v,n,ids,a+inside*16.,b+inside*16.,top_b+inside*16.,top_a+inside*16.,inside)
	for s in [-1.,1.]:
		var a:=axis*6.*float(s)+Vector3.UP*7.
		var b:=a+inside*16.
		_quad(v,n,ids,a,b,b+Vector3.UP*(-108.-start.y),a+Vector3.UP*(-108.-start.y),axis*float(s))
	_surface("33_门上岩_"+id,v,n,PackedColorArray(),ids,"vault",true,start)

func _ceiling() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ids := PackedInt32Array()
	# 只在地址边缘形成封闭断崖。地下层最高点不越过 -96 米。
	for side in 4:
		var line := zline if side<2 else xline
		for j in range(line.size()-1):
			var s := line[j]
			var t := line[j+1]
			if side<3 and absf((s+t)*.5-[8864.,8608.,160.][side])<6.: continue
			var a := Vector3([-2048.,2048.,s,s][side],0,[s,s,6144.,10240.][side])
			var b := Vector3([-2048.,2048.,t,t][side],0,[t,t,6144.,10240.][side])
			a.y=sample(a.x,a.z)-2.;b.y=sample(b.x,b.z)-2.
			var normal: Vector3 = [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][side]
			_quad(v,n,ids,a,b,Vector3(b.x,-101,b.z),Vector3(a.x,-101,a.z),normal)
	_surface("33_合围山腹",v,n,PackedColorArray(),ids,"vault",true)
	v=PackedVector3Array(); n=PackedVector3Array(); ids=PackedInt32Array()
	for iz in range(129):
		for ix in range(129):
			var x := ix*32.-2048.
			var z := iz*32.+6144.
			var y := -121.+9.*cos(x*.021+z*.031)+5.*sin(z*.077)+4.*sin(.113*x+z*.097)
			v.append(Vector3(x,y,z))
			n.append(Vector3(.19*sin(x*.021+z*.031),-1.,.2*cos(z*.077)).normalized())
			var k := ix+iz*129
			if ix<128 and iz<128:ids.append_array(PackedInt32Array([k,k+129,k+1,k+1,k+129,k+130]))
	var roof := _surface("33_倒悬天穹",v,n,PackedColorArray(),ids,"vault",false)
	roof.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
