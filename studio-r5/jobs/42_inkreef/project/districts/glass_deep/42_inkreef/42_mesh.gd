extends RefCounted

## 小规模静态合批。法线朝向与测量方向一致，输出时改为 Godot 顺时针面。
var vertices:=PackedVector3Array()
var colors:=PackedColorArray()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var unit:=1.26

func _tex(a:Vector3,n:Vector3) -> Vector2:
	if absf(n.y)>.57: return Vector2(a.x,a.z)/unit
	if absf(n.x)>absf(n.z): return Vector2(a.z,-a.y)/unit
	return Vector2(a.x,-a.y)/unit

func tri(a:Vector3,b:Vector3,c:Vector3,tint:=Color.WHITE,side:=Vector3.ZERO) -> void:
	var n:=(b-a).cross(c-a)
	if n.length_squared()<.000000001: return
	n=n.normalized()
	if side.dot(n)<0.:
		var d:=b
		b=c
		c=d
		n=-n
	for p:Vector3 in [a,c,b]:
		vertices.append(p)
		normals.append(n)
		colors.append(tint)
		uv.append(_tex(p,n))

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:=Color.WHITE,side:=Vector3.ZERO) -> void:
	tri(a,b,c,tint,side)
	tri(a,c,d,tint,side)

func slab(poly:PackedVector3Array,depth:float,col:Color,bevel:=.021) -> void:
	var center:=Vector3.ZERO
	for p in poly: center+=p
	center/=float(poly.size())
	for i in poly.size():
		var a:=poly[i]
		var b:=poly[(i+1)%poly.size()]
		var down:=Vector3.DOWN*depth
		var aa:=a.move_toward(center,bevel)+Vector3.UP*bevel*.54
		var bb:=b.move_toward(center,bevel)+Vector3.UP*bevel*.54
		tri(center+Vector3.UP*bevel*.54,aa,bb,col,Vector3.UP)
		quad(aa,a,b,bb,col*.87,Vector3.UP)
		quad(a,a+down,b+down,b,col*.57,a-center)

func beam(a:Vector3,b:Vector3,r1:float,r2:float,col:=Color.WHITE,sides:=6) -> void:
	var d:=(b-a).normalized()
	var s:=d.cross(Vector3.UP if absf(d.y)<.91 else Vector3.BACK).normalized()
	var t:=s.cross(d)
	for j in sides:
		var u:=j*TAU/sides
		var v:=(j+1)*TAU/sides
		var q:=s*cos(u)+t*sin(u)
		var w:=s*cos(v)+t*sin(v)
		quad(a+q*r1,b+q*r2,b+w*r2,a+w*r1,col,q)
		tri(a,a+q*r1,a+w*r1,col,-d)
		tri(b,b+w*r2,b+q*r2,col,d)

func as_mesh(mat:Material) -> ArrayMesh:
	if vertices.is_empty(): return null
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if mat!=null: mesh.surface_set_material(0,mat)
	return mesh

func instance(parent:Node3D,label:String,mat:Material,cast:=true) -> MeshInstance3D:
	if vertices.is_empty(): return null
	var node:=MeshInstance3D.new()
	node.name="42_"+label
	node.mesh=as_mesh(mat)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func pages(parent:Node3D,label:String,mat:Material,cast:=true) -> int:
	# 跨公里的网格若共用一个 AABB，将使所有远处护索与岩壁常驻绘制队列。
	# 按三角形重心分组，不裁边、不插值，保持与原碰撞完全相同的顶点。
	var bins:={}
	for i in range(0,vertices.size(),3):
		var p:Vector3=(vertices[i]+vertices[i+1]+vertices[i+2])/3.
		var cell:=Vector2i(floori(p.x/192.),floori(p.z/192.))
		if not bins.has(cell): bins[cell]=PackedInt32Array()
		bins[cell].append(i)
	for key:Vector2i in bins:
		var brush=get_script().new()
		for i:int in bins[key]:
			for j in range(i,i+3):
				brush.vertices.append(vertices[j])
				brush.colors.append(colors[j])
				brush.normals.append(normals[j])
				brush.uv.append(uv[j])
		var tile:MeshInstance3D=brush.instance(parent,label+"_%d_%d"%[key.x,key.y],mat,cast)
		tile.visibility_range_end=592.
		tile.visibility_range_end_margin=9.
	return bins.size()
