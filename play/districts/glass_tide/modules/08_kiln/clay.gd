extends RefCounted

# 将同材质的小件直接烘入一个表面。正面按外法线描述，提交时转 Godot 顺时针。
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func tri(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.is_zero_approx(): return
	var i := vertices.size()
	vertices.append_array(PackedVector3Array([a,b,c]))
	normals.append_array(PackedVector3Array([n,n,n]))
	colors.append_array(PackedColorArray([tint,tint,tint]))
	indices.append_array(PackedInt32Array([i,i+2,i+1]))

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,upper := Color.TRANSPARENT) -> void:
	var n := (b-a).cross(d-a).normalized()
	if n.is_zero_approx(): return
	var i := vertices.size()
	var top := upper if upper.a > 0 else tint
	vertices.append_array(PackedVector3Array([a,b,c,d]))
	normals.append_array(PackedVector3Array([n,n,n,n]))
	colors.append_array(PackedColorArray([tint,tint,top,top]))
	indices.append_array(PackedInt32Array([i,i+2,i+1,i,i+3,i+2]))

func surface(parent: Node3D, label: String, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0,material)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	parent.add_child(part)
	return part

# 异径旋坯。内壁折返至碗心，剖面各道用不同釉带。
func turn(base: Vector3, profile: PackedVector2Array, tint: Color, sides := 12,
		bands := {}, drift := Vector3.ZERO, uneven := 0.0, polished := false) -> void:
	var last := PackedVector3Array()
	for k in profile.size():
		var row := PackedVector3Array()
		var v := profile[k]
		for i in sides:
			var a := TAU*i/sides
			var w := sin(i*41.3 + base.x*8 + base.z)
			var point := base + Vector3.UP*v.y + drift*v.y
			point += Vector3(cos(a),0,sin(a))*v.x*(1.0 + w*uneven)
			row.append(point)
		if k > 0:
			var shade: Color = bands.get(k, tint)
			for i in sides:
				var j := (i+1)%sides
				var color := shade.darkened((0.013 if polished else 0.035)*(1+cos(1.65*i+k*2.3)))
				if profile[k-1].x == 0:
					tri(last[i],row[i],row[j],color)
				elif v.x == 0:
					tri(last[i],row[i],last[j],color)
				else:
					quad(last[j],last[i],row[i],row[j],color.darkened(0.08),color)
					# 细瓷沿周向连续反光，但保留足、颈、口沿的剖面转折。
					if polished:
						var n := normals[-1]
						normals[-4] = n.rotated(Vector3.UP,-PI/sides)
						normals[-3] = n.rotated(Vector3.UP,PI/sides)
						normals[-2] = normals[-3]
						normals[-1] = normals[-4]
		last = row

# 圆木、瓦垄、金属箍与拉索共用变截面。
func rod(a: Vector3,b: Vector3,r: float,tint: Color,end_radius := -1.0,sides := 7) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y)<0.95 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var r2 := r if end_radius < 0 else end_radius
	var prev := u
	for i in range(1,sides+1):
		var angle := i*TAU/sides
		var next := u*cos(angle)+v*sin(angle)
		quad(a+prev*r, a+next*r, b+next*r2, b+prev*r2, tint.darkened(0.12),tint)
		tri(b,b+prev*r2,b+next*r2,tint.lightened(0.09))
		tri(a,a+next*r,a+prev*r,tint.darkened(0.2))
		prev = next

# 按顺时针俯视轮廓砌筑，上口内收，沿边形成切角。
func stone(ring: PackedVector3Array, deep: float, tint: Color, inset := 0.04) -> void:
	var center := Vector3.ZERO
	for p in ring: center += p
	center /= ring.size()
	var foot := Vector3.DOWN * deep
	for i in ring.size():
		var a := ring[i-1]
		var b := ring[i]
		var h := Vector3.DOWN*minf(0.09,deep*0.42)
		var u := a.lerp(center,inset)
		var v := b.lerp(center,inset)
		tri(center,v,u,tint)
		quad(b+foot,a+foot,a+h,b+h,tint.darkened(0.39),tint.darkened(0.15))
		quad(b+h,a+h,u,v,tint,tint.lightened(0.12))

func slab(p: Vector3, width: float, depth: float, thick: float, tint: Color) -> void:
	var x := width*0.5
	var z := depth*0.5
	var cut := minf(x,z)*0.25
	var ring := PackedVector3Array()
	for v in [Vector2(-x+cut,-z),Vector2(x-cut,-z),Vector2(x,-z+cut),Vector2(x,z-cut),
			Vector2(x-cut,z),Vector2(-x+cut,z),Vector2(-x,z-cut),Vector2(-x,-z+cut)]:
		ring.append(p+Vector3(v.x,0,v.y))
	stone(ring,thick,tint)

# 每片拱砖有独立的拱腹、外弧与侧缝。拱口向南，后端可沿山势抬高。
func arch(p: Vector3, radius: float, thick: float, a: float, b: float,
		back: Vector3, tint: Color) -> void:
	var d := Vector3(cos(a),sin(a),0)
	var e := Vector3(cos(b),sin(b),0)
	var l := p + radius*d
	var r := p + radius*e
	var u := l + d*thick
	var v := r + e*thick
	quad(l,u,v,r,tint,tint.lightened(0.06))
	quad(r+back,v+back,u+back,l+back,tint.darkened(0.2))
	quad(u,u+back,v+back,v,tint.darkened(0.13),tint)
	quad(r,r+back,l+back,l,tint.darkened(0.38))
	quad(l,l+back,u+back,u,tint.darkened(0.18))
	quad(v,v+back,r+back,r,tint.darkened(0.18))
