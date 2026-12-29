extends RefCounted

## 从已有双档母件的三角形分出活动木板与辊筒，保留原材质、端部铁箍及销钉。
## 换档只替换网格。固定支座、轴心和链节的世界坐标均不会跟着变换。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const Art := preload("res://districts/glass_deep/43_hearthwheel/43_art.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const O := Road.ORIGIN
const R := .179
const N := 29
const D := 2.854
const LENGTH := D*2.0+TAU*R
const PITCH := LENGTH/N
const BASE := O+Vector3(-3.14,0,-20.63)
var variants := {}
var frame: MeshInstance3D
var shafts: Array[MeshInstance3D] = []
var drums: Array[MeshInstance3D] = []
var chain: Array[MeshInstance3D] = []
var auger: MeshInstance3D
var governor: MeshInstance3D
var bin: MeshInstance3D
var handful: MeshInstance3D
var inlet: MeshInstance3D
var trough: MeshInstance3D
var previous := -1.0
var coarse := false
var axle0 := Vector3.ZERO
var offset := 0.0
var advance := 0.0

func _part(master: ArrayMesh,kind: String) -> ArrayMesh:
	var source := master.surface_get_arrays(0)
	var vs: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0,ids.size(),3):
		var p := (vs[ids[i]]+vs[ids[i+1]]+vs[ids[i+2]])/3.0
		var wood := p.y>1.045 and absf(p.x)<.405
		var shaft := absf(p.x)<.398
		var accept := false
		match kind:
			"机架": accept = not wood
			"链节": accept = wood and absf(p.z)<.1165
			"辊筒": accept = shaft
			"轴座": accept = not shaft
		if accept:
			for j in 3:
				keep.append(ids[i+j])
	var b := Batch.new()
	var map := {}
	for id in keep:
		if not map.has(id):
			map[id] = b.vertices.size()
			var p := vs[id]
			if kind=="链节":
				# 链板在铜边圈内侧，收窄端头给半圆折返留出间隙。
				p = Vector3(p.x*.819,p.y-1.081,p.z*.745)
			b.vertices.append(p)
			b.normals.append(source[Mesh.ARRAY_NORMAL][id])
			b.texels.append(source[Mesh.ARRAY_TEX_UV][id])
			b.tags.append(source[Mesh.ARRAY_TEX_UV2][id])
		b.indices.append(map[id])
	assert(not b.vertices.is_empty())
	var result := b.finish(master.surface_get_material(0),master.resource_name+"_"+kind)
	var m: ArrayMesh = result.mesh
	result.free()
	return m

func detail(art: Art,low: bool) -> void:
	if not variants.has(low):
		var conveyor := art.mesh("43_conveyor",low)
		var roll := art.mesh("43_roller",low)
		var data := [_part(conveyor,"机架"),_part(conveyor,"链节"),_part(roll,"辊筒"),_part(roll,"轴座")]
		variants[low] = data
	coarse = low
	frame.mesh = variants[low][0]
	for plate in chain:
		plate.mesh = variants[low][1]
	for drum in drums:
		drum.mesh = variants[low][2]
	for support in shafts:
		support.mesh = variants[low][3]

func build(w) -> void:
	var art: Art = w.art
	var base := BASE
	frame = w._put("conveyor",base)
	frame.set_meta("split43",true)
	axle0 = base+art.hook("conveyor","首辊")
	for id in ["首辊","尾辊"]:
		var from := base+art.hook("conveyor",id)
		var seat: MeshInstance3D = w._put("roller",from)
		seat.set_meta("split43",true)
		shafts.append(seat)
		var drum := MeshInstance3D.new()
		drum.name = "43_"+id+"旋筒"
		drum.position = from
		drum.visibility_range_end = 89
		drums.append(drum)
		w.host.add_child(drum)
	var strip := Node3D.new()
	strip.name = "43_闭合榆木链板"
	strip.position = axle0
	w.host.add_child(strip)
	for i in N:
		var plate := MeshInstance3D.new()
		plate.name = "43_链板_%02d" % i
		plate.visibility_range_end = 69.0
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chain.append(plate)
		strip.add_child(plate)
	detail(art,art.low)
	var support := Batch.new(O)
	var trough_origin := base+Vector3(0,1.331,-2.69)
	trough = w._put("trough",trough_origin)
	auger = w._put("auger",trough_origin+U*.307)
	var top := trough_origin+Vector3(0,.592,-.79)
	inlet = w._put("hopper",top)
	for s in [-1,1]:
		for t in [-1,1]:
			var pad := trough_origin+Vector3(.304*s,-.0035,.919*t)
			support.prism(Vector3(pad.x,O.y,pad.z),pad,.12,.128,1)
			support.prism(pad-U*.23,pad-U*.177,.132,.149,4)
		var stand := top+Vector3(.411*s,0,0)
		support.prism(stand-U*.597,stand,.088,.091,1)
		support.prism(stand-U*.589,stand-U*.589-Z*.2-Vector3.RIGHT*s*.102,.092,.105,3)
		var pivot: Vector3 = auger.position+Z*s*1.163
		support.prism(pivot-U*.231,pivot-U*.072,.178,.092,1)
		support.rope(pivot-Z*.043,pivot+Z*.043,.094,4,12)
	w.road.add_obstacle(trough_origin-Vector3(0,.51,0),Vector3(.99,1.65,2.46),0,"榫槽与落谷斗脚")
	var bearing := O+Vector3(-2.28,0,-15.86)
	governor = w._put("governor",bearing+U*1.188)
	w._put("spindle",bearing)
	# 换向绳沿墙侧落到首辊，导向处设铜护环，不悬跨走道。
	for j in [-1,1]:
		var end := axle0+Vector3(.548,.053*j,0)
		var from := bearing+Vector3(-.10,.99+.053*j,-.027)
		var corner := Vector3(from.x,from.y,end.z)
		support.rope(from,corner,.018,9)
		support.rope(corner,end,.018,9)
	support.rope(axle0+Vector3(.67,.032,0),axle0+Vector3(.67,.032,-.086),.123,4,10)
	support.prism(axle0+Vector3(.469,-.14,0),axle0+Vector3(.692,0,0),.093,.12,1)
	bin = w._put("crate",base+Vector3(0,0,2.122))
	var drop := base+Vector3(0,1.057,1.647)
	for side in [-1,1]:
		var a := drop+Vector3(.279*side,0,0)
		support.prism(a,a+Vector3(0,-.324,.454),.047,.099,1)
		support.prism(a,a+Vector3(.189*side,-.263,-.111),.047,.063,3)
	var chute := Vector3(0,-.324,.454)
	var lip := Vector3.RIGHT*.269
	support.top(drop-lip,drop-lip+chute,drop+lip+chute,drop+lip,2)
	w.host.add_child(support.finish(art.surface,"43_谷斗托架与接料舌"))
	var grain := Batch.new()
	# 每粒有两侧弧面和谷脊，不用预绘的白斑。
	for i in 64:
		var theta := i*2.399963
		var r := .022*sqrt(i)
		var v := Vector3(cos(theta)*r,.003+.059*(1.0-r/.181),sin(theta)*r)
		var d := Z.rotated(U,theta*.654)*.019
		var x := Vector3.RIGHT.rotated(U,theta*.654)*.008
		grain.top(v-d,v+x,v+d,v+U*.009,11,.97)
		grain.top(v+d,v-x,v-d,v+U*.009,11,.86)
	handful = grain.finish(art.surface,"43_在途一捧米")
	handful.visibility_range_end = 48
	w.host.add_child(handful)

static func link(distance: float) -> Transform3D:
	var u := fposmod(distance,LENGTH)
	var angle := 0.0
	var z := 0.0
	if u<D:
		z = u
	elif u<D+PI*R:
		angle = (u-D)/R
		z = D
	elif u<2.0*D+PI*R:
		z = 2.0*D+PI*R-u
		angle = PI
	else:
		angle = PI+(u-2.0*D-PI*R)/R
	var basis := Basis(Vector3.RIGHT,angle)
	return Transform3D(basis,basis.y*R+Z*z)

func sync(s: Dictionary,near: bool,force:=false) -> void:
	var phase := float(s.phase[2])
	handful.visible = s.work=="catch"
	if handful.visible:
		var u := float(s.progress)
		if u<.3:
			handful.position = trough.position+Vector3(0,.089,lerpf(-.71,1.16,u/.3))
		elif u<.82:
			handful.position = axle0+Vector3(0,R+.039,D*(u-.3)/.52)
		else:
			var t := (u-.82)/.18
			var pos := axle0+Vector3(0,R+.039,D)
			handful.position = pos.lerp(bin.position+U*.099,t)+U*.473*sin(t*PI)
	if not force and (not near or previous==phase):
		return
	previous = phase
	advance = phase*LENGTH/TAU
	offset = fposmod(advance,PITCH)
	auger.rotation.z = -phase
	governor.rotation.y = phase*1.5
	for drum in drums:
		drum.rotation.x = advance/.147
	for j in N:
		chain[j].transform = link(j*PITCH+offset)
