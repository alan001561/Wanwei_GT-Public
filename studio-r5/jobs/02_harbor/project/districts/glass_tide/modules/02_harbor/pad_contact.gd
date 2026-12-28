extends RefCounted

const Profile = preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")

# H04、H06 的旋转建造界及一圈收口。全部落在原两米网段内，外框仍只留原角点。
const COURTS := [Rect2(124,-62,24,24),Rect2(198,-176,24,24)]
const STEP := 2.0
const DIV := 4
const CORNERS := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]

static func contains(a: Vector2) -> bool:
	return COURTS[0].has_point(a) or COURTS[1].has_point(a)

# 坐标唯一、顺时针。收口格以中心为扇心；与普通格相邻的边只连两个原角点。
static func _pattern(a: Vector2) -> PackedVector2Array:
	var rect: Rect2 = COURTS[0] if COURTS[0].has_point(a) else COURTS[1]
	var border := a.x==rect.position.x or a.y==rect.position.y or a.x+STEP==rect.end.x or a.y+STEP==rect.end.y
	var pts := PackedVector2Array()
	if border:
		var middle := a + Vector2.ONE * (STEP*.5)
		for k in 4:
			var b: Vector2 = a+CORNERS[k]*STEP
			var c: Vector2 = a+CORNERS[(k+1)%4]*STEP
			var neighbor := middle + (b+c-middle*2.0)
			var n := DIV if rect.has_point(neighbor) else 1
			for i in n:
				pts.append(middle)
				pts.append(b.lerp(c,float(i)/n))
				pts.append(b.lerp(c,float(i+1)/n))
	else:
		var scale := STEP/DIV
		for z in DIV:
			for x in DIV:
				var p := a+Vector2(x,z)*scale
				var b := p+Vector2.RIGHT*scale
				var c := p+Vector2.DOWN*scale
				pts.append_array(PackedVector2Array([p,b,c,b,p+Vector2.ONE*scale,c]))
	return pts

static func cold_height(a: Vector2,p: Vector2) -> float:
	var ids := PackedInt32Array()
	var verts := PackedVector3Array()
	for q in _pattern(a):
		ids.append(verts.size())
		verts.append(Vector3(q.x,0,q.y))
	return height(ids,verts,p,true)

static func height(ids: PackedInt32Array, verts: PackedVector3Array, p: Vector2, cold := false) -> float:
	for i in range(0,ids.size(),3):
		var a := verts[ids[i]]
		var b := verts[ids[i+1]]
		var c := verts[ids[i+2]]
		var d := p-Vector2(a.x,a.z)
		var ab := Vector2(b.x-a.x,b.z-a.z)
		var ac := Vector2(c.x-a.x,c.z-a.z)
		var det := ab.cross(ac)
		var u := d.cross(ac)
		var v := ab.cross(d)
		if u>=0 and v>=0 and u+v<=det:
			if cold:
				a.y = Profile.surface(Vector2(a.x,a.z)).x
				b.y = Profile.surface(Vector2(b.x,b.z)).x
				c.y = Profile.surface(Vector2(c.x,c.z)).x
			return a.y+((b.y-a.y)*u+(c.y-a.y)*v)/det
	# 仅防御非有限输入；正常格必须覆盖到边，测试以碰撞面为准。
	return Profile.surface(p).x

# 仅在原网格已完整生成后追加；复用角点与相邻格的边点，不创建叠面。
static func append_cells(t: Dictionary, cells: PackedInt32Array) -> void:
	var known := {}
	var stride: int = t.xs.size()
	var verts: PackedVector3Array = t.vertices
	for i in cells:
		for k: int in [i,i+1,i+stride,i+stride+1]:
			known[Vector2(verts[k].x,verts[k].z)] = k
	# 内部原角点也按相同半径计算法线，收口外框仍与低密度母网共用法线。
	for q: Vector2 in known:
		for rect: Rect2 in COURTS:
			if rect.grow(-1.0).has_point(q):
				var k: int = known[q]
				t.normals[k] = Profile.normal_at(verts[k],0.5)
	for i in cells:
		var ids := PackedInt32Array()
		for q in _pattern(Vector2(verts[i].x,verts[i].z)):
			if not known.has(q):
				var s := Profile.surface(q)
				var p := Vector3(q.x,s.x,q.y)
				known[q] = verts.size()
				verts.append(p)
				t.normals.append(Profile.normal_at(p,0.5))
				t.water.append(Vector3(q.x,s.y,q.y))
				t.paving.append(Vector2(s.z,s.w))
				t.depths.append(Vector2(s.y-s.x,s.w))
			ids.append(known[q])
		t.indices.append_array(ids)
		t.patches[i] = ids
		for j in range(0,ids.size(),3):
			if t.depths[ids[j]].x>0 or t.depths[ids[j+1]].x>0 or t.depths[ids[j+2]].x>0:
				t.wet.append_array(ids.slice(j,j+3))
	t.vertices = verts
