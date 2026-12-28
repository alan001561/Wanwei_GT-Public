extends RefCounted

## h23_craft.sprig 的一片叶由两张沿中脉合拢的弯曲四边面组成。
## 原坯沿根尖方向做扇形剖分时，一侧可能向内翻。改沿等高的叶脉横切，
## 两个外点分别取面法线，折线上的两个点取平分法线。四顶点与两面数量不变。
static func rebuild(arrays: Array, kind: String) -> int:
	if not (kind in ["leaf","city","close","hero","obj_sample_5"] or kind.begins_with("obj_dish_")):
		return 0
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var paint: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var tri: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var total := 0
	var i := 0
	while i+5 < tri.size():
		var a := tri[i]
		if tri[i+3] != a or tri[i+4] != a+3 or tri[i+5] != a+2 or tri[i+1] != a+2 or tri[i+2] != a+1 \
				or (i+6 < tri.size() and tri[i+6] == a):
			i += 3
			continue
		i += 6
		var family := int(paint[a].y)>>8
		if family != 7 and family != 11:
			continue
		var b := a+1
		var c := a+2
		var d := a+3
		if absf(p[a].y-p[c].y)<.00004:
			# 母件因法线方向翻转过顶点次序。循环一次，确保 b-d 始终为等高线。
			a = d
			d = c
			c = b
			b -= 1
		if absf(p[b].y-p[d].y) > .00004 or absf(p[c].y-p[a].y) < .001:
			continue
		var width := p[d]-p[b]
		var spine := p[c]-p[a]
		if absf(width.normalized().dot(spine.normalized())) > .003:
			continue
		var n0 := (p[b]-p[a]).cross(p[d]-p[a]).normalized()
		var n1 := (p[c]-p[b]).cross(p[d]-p[b]).normalized()
		if n0.y*n1.y <= 0.0:
			continue
		if n0.y < 0.0:
			var tmp := b
			b = d
			d = tmp
			n0 = -n0
			n1 = -n1
		tri[i-6] = a
		tri[i-5] = d
		tri[i-4] = b
		tri[i-3] = b
		tri[i-2] = d
		tri[i-1] = c
		normal[a] = n0
		normal[c] = n1
		normal[b] = (n0+n1).normalized()
		normal[d] = normal[b]
		total += 1
	if total > 0:
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_INDEX] = tri
	return total
