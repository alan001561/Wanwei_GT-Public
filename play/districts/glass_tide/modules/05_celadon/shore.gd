extends RefCounted

# 以四块交点作建模基准。地形导出、碰撞、锚点和渲染共用这一份采样。
const CENTER := Vector3(-10240, 0, 0)
const DECK := 1.60
const LANE := [Vector2(0,-83), Vector2(0,-53), Vector2(-10,-34),
	Vector2(-16,-14), Vector2(-10,4), Vector2(8,14), Vector2(24,20)]

static func height(x: float, z: float) -> float:
	if absf(x) > 240 or absf(z) > 240:
		return -12.0
	var warp := sin(x*0.063 + z*0.025)*5.0 + sin(z*0.085-x*0.044)*3.6
	var bank := 157.0 - sqrt(x*x*0.81 + (z-19)*(z-19)) + warp
	var bay := z + 92.0 + smoothstep(3, 65, absf(x)) * (52.0 + 9.0*sin(x*0.125))
	var shore := minf(bank, bay)
	# 两道不对称的背风沙嘴，北端留出船只掉头水面。
	var west := 26.0 - Vector2((x+67)*0.95, (z+126)*0.48).length()
	var east := 20.0 - Vector2((x-73)*0.84, (z+110)*0.52).length()
	shore = maxf(shore, maxf(west, east) + warp*0.4)
	var base := clampf(shore*0.16, -12.0, 2.4)
	if shore < 0:
		return maxf(-12, base + 0.19*shore*smoothstep(0,28,-shore))
	var hill := maxf(0, 1.0 - Vector2((x-24)/112.0, (z-20)/66.0).length_squared())
	var ridge := maxf(0, 1.0 - Vector2((x+91)/60.0, (z-56)/96.0).length_squared())
	var rise := 23.0*hill*hill + 14.0*ridge*ridge
	rise += (warp*0.16 + sin(z*0.22)*0.4) * smoothstep(-46,-23,z)
	return base + rise*smoothstep(2,35,shore)

static func mm(x: float,z: float) -> int:
	return roundi(height(x,z)*1000)

static func normal_at(x: float,z: float) -> Vector3:
	return Vector3(mm(x-1,z)-mm(x+1,z),2000,mm(x,z-1)-mm(x,z+1)).normalized()

static func state(x: float,z: float,h: float) -> int:
	if h < -3: return 1
	if h < 0: return 2
	if h < 1.8: return 3
	if absf(x) < 28 and z >= -84 and z < 23:
		var p := Vector2(x,z)
		for i in range(1,LANE.size()):
			if Geometry2D.get_closest_point_to_segment(p,LANE[i-1],LANE[i]).distance_squared_to(p) < 5.29:
				return 4
		if z > -71 and z < -63 and absf(x) < 16: return 4
	return 5 if h < 12 else 6

static func make_land(material: Material) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var palette := [Color.BLACK, Color("266d70"),Color("78b6a1"),Color("ebd39c"),
		Color("cbad7d"),Color("7da458"),Color("58905f")]
	for j in range(257):
		for i in range(257):
			var x := i*2-256
			var z := j*2-256
			var y := mm(x,z)*0.001
			v.append(Vector3(x,y,z))
			n.append(normal_at(x,z))
			var color: Color = palette[state(x,z,y)]
			c.append(color * (0.95 + 0.055*sin(x*0.22+sin(z*0.23)) + 0.032*cos(z*0.44-x*0.3)))
			if j < 256 and i < 256:
				var a := j*257 + i
				idx.append_array(PackedInt32Array([a,a+1,a+257,a+257,a+1,a+258]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var land := MeshInstance3D.new()
	land.name = "WhiteSandAndOrchard"
	land.mesh = mesh
	land.material_override = material
	var shape := HeightMapShape3D.new()
	shape.map_width = 257
	shape.map_depth = 257
	var heights := PackedFloat32Array()
	for p in v:
		heights.append(p.y / 2.0)
	shape.map_data = heights
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.scale = Vector3.ONE*2
	body.add_child(collider)
	land.add_child(body)
	return land
