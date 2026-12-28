extends RefCounted

const Profile = preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")
const SHELLS = preload("res://districts/glass_tide/modules/02_harbor/reef_life.gdshader")
const PER_REEF := 3
const MAX_TRIANGLES := 5800
const OFFSETS := [Vector2(-0.07,-0.06),Vector2(0.065,-0.04),Vector2(-0.015,0.077)]
var _st := SurfaceTool.new()
var _root := Vector3.ZERO
var _occupied := {}
var _rng := RandomNumberGenerator.new()
var _counts := {"barnacle":0,"mussel":0,"kelp":0}

# All colonies belong to x063_z064. No extra body, particle or per-frame script.
func build(grid: Dictionary, paving: PackedVector2Array, night: float) -> MeshInstance3D:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in Profile.REEFS.size():
		var reef: Vector4 = Profile.REEFS[index]
		_rng.seed = 23841 + 137 * index
		var colonies := 0
		for trial in range(36):
			var angle := trial * 2.39996 + index * 0.89
			var radial := 0.38 + 0.43 * fmod(trial * 0.37,1.0)
			var offset := (Vector2.from_angle(angle) * Vector2(1.0,0.55)).rotated(-0.4)
			var pos := Vector2(reef.x,reef.y) + offset * radial * reef.z
			if _plant(pos,grid,paving,(colonies + index) % 3):
				colonies += 1
				if colonies >= PER_REEF:
					break
	if _occupied.is_empty():
		return null
	var material := ShaderMaterial.new()
	material.shader = SHELLS
	material.set_shader_parameter("night",night)
	_st.set_material(material)
	_st.index()
	var result := MeshInstance3D.new()
	result.name = "IntertidalColonies"
	result.mesh = _st.commit()
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.visibility_range_end = 128.0
	result.visibility_range_end_margin = 4.0
	result.set_meta("species",_counts)
	result.set_meta("colonies",_occupied.size())
	return result

func _plant(p: Vector2,grid: Dictionary,paving: PackedVector2Array,kind: int) -> bool:
	var xs: PackedFloat32Array = grid.xs
	var zs: PackedFloat32Array = grid.zs
	var x := xs.bsearch(p.x) - 1
	var z := zs.bsearch(p.y) - 1
	if x < 0 or z < 0 or x+1 >= xs.size() or z+1 >= zs.size():
		return false
	var i := z * xs.size() + x
	if _occupied.has(i) or xs[x+1] - xs[x] != 1.0 or zs[z+1] - zs[z] != 1.0:
		return false
	# The original grid diagonal divides the unit cell at (1,0) → (0,1).
	# The centroid leaves 23.5 cm of clearance from every triangle edge.
	var k := i + xs.size()
	var upper := (p.x - xs[x]) + (p.y - zs[z]) <= 1.0
	var third := i if upper else k + 1
	var verts: PackedVector3Array = grid.vertices
	var a := verts[third]
	var b := verts[i+1]
	var c := verts[k]
	_root = (a + b + c) / 3.0
	if _root.y < 0.06 or _root.y > 1.28:
		return false
	var uv := (paving[third] + paving[i+1] + paving[k]) / 3.0
	if uv.x < 1.5 or uv.y < 0.62:
		return false
	var point := Vector2(_root.x,_root.z)
	if Profile._section(point,Profile.HARBOR_CHANNEL,[],28.0).x < 26.5:
		return false
	var n := (c-a).cross(b-a).normalized()
	if not upper:
		n = -n
	if n.y < 0.47:
		return false
	var along := (b - a).normalized().rotated(n,_rng.randf_range(-PI,PI))
	var across := n.cross(along)
	_occupied[i] = true
	if kind == 2 and _root.y < 0.64:
		_kelp(along,across,n)
	else:
		for offset: Vector2 in OFFSETS:
			var scatter := 0.83 + 0.14 * sin(offset.x * 72.0 + i)
			var stem := _root + scatter * (offset.x * along + offset.y * across)
			var u := along.rotated(n,_rng.randf_range(-0.48,0.48))
			if kind == 1 and _root.y < 0.94:
				_mussel(stem,u,n.cross(u),n)
			else:
				_barnacle(stem,u,n.cross(u),n)
	return true

func _vertex(point: Vector3, color: Color) -> void:
	_st.set_color(color)
	_st.set_uv(Vector2(_root.x,_root.z))
	_st.set_uv2(Vector2(_root.y,clampf((point.y - _root.y) * 8.0 + 0.45,0.0,1.0)))
	_st.add_vertex(point)

func _triangle(a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color) -> void:
	_st.set_normal((b-a).cross(c-a).normalized())
	_vertex(a,ca)
	_vertex(c,cc)
	_vertex(b,cb)

func _strip(a: Vector3,b: Vector3,c: Vector3,d: Vector3,base: Color,tip: Color) -> void:
	_triangle(a,b,c,base,base,tip)
	_triangle(a,c,d,base,tip,tip)

# Dark, scalloped holdfast. Its perimeter sinks through the supporting plane
# so the contact is not a coplanar decal. One fan shares the shell material.
func _holdfast(p: Vector3,u: Vector3,v: Vector3,n: Vector3) -> void:
	var core := Color(0.021,0.041,0.034,0.91)
	var rim := Color(0.124,0.183,0.082,0.8)
	var phase := p.z * 2.7 - p.x
	for i in range(9):
		var t := float(i) * TAU / 9.0
		var s := float(i+1) * TAU / 9.0
		var a := p + (cos(t)*u + sin(t)*v) * (1.0 + 0.17 * sin(t * 4.0 + phase))
		var b := p + (cos(s)*u + sin(s)*v) * (1.0 + 0.17 * sin(s * 4.0 + phase))
		_triangle(p+n*0.013,a-n*0.001,b-n*0.001,core,rim,rim)

# Six unequal calcareous plates, folded lips, recessed operculum.
func _barnacle(p: Vector3,u: Vector3,v: Vector3,n: Vector3) -> void:
	_counts.barnacle += 1
	var r := _rng.randf_range(0.037,0.064)
	_holdfast(p,u*r*1.39,v*r*1.32,n)
	var top := p + n * r * _rng.randf_range(0.83,1.4) + u * r * 0.16
	var base := Color(0.19,0.147,0.113,0.87)
	var mouth := Color(0.065,0.044,0.035,0.62)
	var lip := Color(0.91,0.79,0.57,0.64)
	for i in range(6):
		var t := TAU * i / 6.0
		var s := TAU * (i+1) / 6.0
		var a := u * cos(t) + v * sin(t)
		var b := u * cos(s) + v * sin(s)
		var c := top + a * r * 0.59 + n * r * 0.1 * cos(t*3.0)
		var d := top + b * r * 0.59 + n * r * 0.1 * cos(s*3.0)
		var facet := lip.lerp(Color(0.54,0.41,0.34,0.7),0.33 * (i%2))
		_strip(p+a*r-n*0.005,p+b*r-n*0.005,d,c,base,facet)
		_strip(c,d,top+b*r*0.33,top+a*r*0.33,facet,lip)
		_triangle(top+a*r*0.33,top+b*r*0.33,top-n*r*0.41,mouth,mouth,base)

# Tapered hinge to pearled edge. The two valves meet along a blue-black keel.
func _mussel(p: Vector3,u: Vector3,v: Vector3,n: Vector3) -> void:
	_counts.mussel += 1
	var length_m := _rng.randf_range(0.064,0.091)
	_holdfast(p,u*length_m*1.18,v*length_m*0.7,n)
	var dark := Color(0.026,0.034,0.084,0.43)
	var opal := Color(0.126,0.347,0.418,0.37)
	var bands := [0.14,0.55,0.77,0.62,0.12]
	for side: float in [-1.0,1.0]:
		var last: PackedVector3Array
		for i in range(5):
			var mid := p + u * length_m * (i * 0.50 - 1.0)
			var width: float = length_m * bands[i]
			var edge := mid + v * side * width * 0.65 - n * 0.004
			var rib := mid + (v * side * 0.39 + n * 0.67) * width
			var keel := mid + n * width * 0.82
			if i:
				var glint := opal.lerp(dark,0.25 if i == 3 else 0.61)
				_strip(last[0],edge,rib,last[1],dark,glint)
				_strip(last[1],rib,keel,last[2],glint,dark)
			last = PackedVector3Array([edge,rib,keel])

# A tuft of twisted ribbons. Ochre tips follow the blade; no alpha blending.
func _kelp(u: Vector3,v: Vector3,n: Vector3) -> void:
	_counts.kelp += 1
	_holdfast(_root,u*0.068,v*0.063,n)
	var base := Color(0.026,0.082,0.036,0.68)
	var olive := Color(0.135,0.293,0.081,0.56)
	var ochre := Color(0.61,0.43,0.112,0.48)
	for i in range(6):
		var t := TAU * float(i)/6.0 + _rng.randf_range(-0.23,0.23)
		var outwards := u * cos(t) + v * sin(t)
		var across := n.cross(outwards)
		var scale := _rng.randf_range(0.68,1.0)
		var start := _root + outwards * 0.021 - n * 0.005
		var bend := start + (n * 0.111 + outwards * 0.039) * scale
		var end := start + (n * 0.166 + outwards * 0.101) * scale
		var edge := (across * 0.027 + outwards * 0.012) * scale
		_strip(start-across*0.008,start+across*0.008,bend+edge,bend-edge,base,olive)
		var roll := (across * 0.016 + n * 0.02) * scale
		_strip(bend-edge,bend+edge,end+roll,end-roll,olive,ochre)
		_triangle(end-roll,end+roll,end+outwards*0.047+n*0.024,ochre,ochre,olive)
