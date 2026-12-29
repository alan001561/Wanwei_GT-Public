# 两座既有水道的装配净空。只在解码显示网格时配合接面，不写源文件、路面、物理或接缝。
extends RefCounted

# 东桥下两片谷壁在 Z=45 共用九个岩层端点。横向距谷心的米数、相对谷底的高度。
const WEST_BANK=[
	Vector2(4.2,-.075),Vector2(5.2,.23),Vector2(8.4,1.49),Vector2(10.2,3.52),Vector2(12.8,5.14),
	Vector2(15.9,6.11),Vector2(22.7,9.24),Vector2(29.6,13.41),Vector2(40.8,18.93)
]

static func _bank(key: String, points: PackedVector3Array, colors: PackedColorArray) -> Dictionary:
	# 原放样中两块的枢心分别是 (346,-32.5,-64) 和 (346,-32,133)。
	var seam_z:=109.0 if key=="road_valley11" else -88.0
	var bed_y:=-.5 if key=="road_valley11" else -1.0
	var outer: Array[int]=[]
	var sections: Array[float]=[]
	for i in points.size():
		var p:=points[i]
		if p.x> -4.199 or absf(p.z-seam_z)>37.0:continue
		var surface:=roundi(colors[i].a*32.0)
		if surface not in [14,15,16]:continue
		if p.x> -4.201 and p.y>bed_y-.04:continue
		outer.append(i)
		if absf(p.z-seam_z)<.001 and not p.x in sections:sections.append(p.x)
	if sections.size()!=WEST_BANK.size():
		push_error("41 东桥谷壁剖面已经改变，需重新检查 "+key)
		return {}
	sections.sort()
	var changed:={}
	for i in outer:
		var p:=points[i]
		var distance:=absf(p.z-seam_z)
		if distance<.001:
			var joint: Vector2=WEST_BANK[sections.size()-1-sections.find(p.x)]
			p.x=-joint.x
			p.y=bed_y+joint.y
		else:
			# 把高出桥面的岩背按横距收进券下。沿谷向在两侧 13 至 37 米内接回原坡。
			var roof:=bed_y+(-p.x-4.2)*.53
			p.y=lerpf(minf(p.y,roof),p.y,smoothstep(13.,37.,distance))
		if p!=points[i]:
			points[i]=p
			changed[i]=true
	return changed

static func fit(key: String, points: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array,
		colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var changed:={}
	var valley:=key in ["road_valley11","road_valley12"]
	if valley:
		changed=_bank(key,points,colors)
	elif key.trim_suffix("_lo") in ["waterway_east","waterway_north"]:
		# 贯穿桥宽的券心石顶面原先比铺装高。仅收回横跨通道的石顶，保留两侧栏杆与水槽。
		for i in points.size():
			var p:=points[i]
			if absf(p.x)>6.55 and p.y>-.046 and roundi(colors[i].a*32.) in [0,1]:
				p.y=-.046
				points[i]=p
				changed[i]=true
	if changed.is_empty():return
	# 对实际变动的硬边面重算法线，避免石纹沿坡拉长。沿用原石材的每米 UV 密度。
	for k in range(0,indices.size(),3):
		var a:=indices[k]
		var b:=indices[k+1]
		var c:=indices[k+2]
		if not (changed.has(a) or changed.has(b) or changed.has(c)):continue
		var normal:=(points[c]-points[a]).cross(points[b]-points[a]).normalized()
		if normal.is_zero_approx():continue
		for i in [a,b,c]:
			normals[i]=normal
			if not valley:continue
			var p:=points[i]
			var mat:=roundi(colors[i].a*32.)
			var scale:=.071 if mat==14 else (.28 if mat==15 else .66)
			match normal.abs().max_axis_index():
				Vector3.AXIS_X:uv[i]=Vector2(p.z,-p.y)*scale
				Vector3.AXIS_Y:uv[i]=Vector2(p.x,p.z)*scale
				Vector3.AXIS_Z:uv[i]=Vector2(p.x,-p.y)*scale
