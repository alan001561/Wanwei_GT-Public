extends RefCounted

const Carving := preload("carving.gd")
const STREAMS := [Vector3(28.6, 2.9, 0.2), Vector3(35.0, 8.4, 2.1), Vector3(41.6, 2.4, -0.4)]
var materials: Array[ShaderMaterial] = []
var spray: MeshInstance3D
var threads: MeshInstance3D
var edge_foam: MeshInstance3D
var fall_mesh: MeshInstance3D
var _fine: Mesh
var _distant: Mesh


func _point(stream: Vector3, u: float, t: float) -> Vector3:
	# t=0 岩泉，0.2 岩唇，1 水下。沿程参数随重力加速，三股保留各自的落点轴。
	var run := minf(t * 5.0, 1.0)
	var fall := maxf(0.0, (t - 0.2) / 0.8)
	var spread := 1.0 - 0.46 * (1.0 - run) + 0.13 * fall - 0.09 * sin(PI * fall)
	var course := (1.0 - run) * (35.0 - stream.x) * 0.19 + 0.53 * sin(PI * run + 0.18 * stream.x) * (1.0 - run)
	var x := stream.x + course + (u - 0.5) * stream.y * spread
	var z := -5.4 - 16.6 * run - fall * (8.9 + stream.z)
	var twist := sin(1.7 * stream.x + 18 * u + 3 * fall)
	var y := 43.24 + 0.47 * (1.0 - run) - 43.58 * fall * fall
	y += 0.044 * twist * (1.0 + fall) + 0.09 * sin(PI * run)
	return Vector3(x + 0.28 * sin(9 * fall + stream.x) + 0.22 * twist * sin(PI * fall), y,
		z + 0.27 * sin(1.3 * x + 3 * t) + 0.19 * cos(3.1 * x - t) + 0.37 * sin(PI * fall) * twist)


func _curtain(coarse: bool) -> Carving:
	var curtain := Carving.new()
	var depth := 10 if coarse else 25
	for stream in STREAMS:
		var count := (8 if coarse else 20) if stream.y > 5 else (4 if coarse else 8)
		for i in count:
			var u := float(i) / count
			var v := float(i + 1) / count
			for j in depth:
				var t := float(j) / depth
				var s := float(j + 1) / depth
				curtain.quad(_point(stream, u, t), _point(stream, u, s), _point(stream, v, s),
					_point(stream, v, t), Color(stream.y / 9.0, stream.x / 48.0, 0.0),
					Vector2(u, t), Vector2(u, s), Vector2(v, s), Vector2(v, t))
	return curtain


func build(parent: Node3D, sections: Array) -> void:
	var foam := Carving.new()
	var drops := Carving.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9066
	for stream in STREAMS:
		for i in int(stream.y * 7):
			var center := _point(stream, rng.randf(), 1.0)
			center.y = 0.25
			var uv := Vector2(rng.randf(), rng.randf_range(0, TAU))
			var tint := Color(rng.randf(), rng.randf(), rng.randf())
			var radius := rng.randf_range(0.035, 0.126)
			var rise := Vector3.UP * radius * 1.85
			for axis in [Vector3.RIGHT, Vector3.BACK]:
				var w: Vector3 = axis * radius
				drops.quad(center - w, center + rise, center + w, center - rise, tint, uv, uv, uv, uv)
	_impact(foam)
	var fringe := Carving.new()
	# 在潮间带按实际岩缘插值。泡带止于拱脚，航道中央保持通透。
	for bank in sections:
		var wave := PackedVector3Array()
		for i in range(24, 33):
			var a: Vector3 = bank[2][i % 32]
			wave.append(a.lerp(bank[3][i % 32], 0.46))
		for i in 8:
			var a := wave[i]
			var b := wave[i + 1]
			var pa := a + Vector3.FORWARD * (1.64 + 0.73 * sin(i * 1.97))
			var pb := b + Vector3.FORWARD * (1.64 + 0.73 * sin((i + 1) * 1.97))
			fringe.quad(a, b, pb, pa, Color.WHITE, Vector2(i, 0), Vector2(i + 1, 0),
				Vector2(i + 1, 1), Vector2(i, 1))
	for mode in 4:
		var mat := ShaderMaterial.new()
		mat.shader = preload("spindrift.gdshader")
		mat.set_shader_parameter("mode", mode)
		mat.render_priority = mode + 1
		materials.append(mat)
	fall_mesh = _curtain(false).bake(parent, "WaterfallRibbons", materials[0])
	fall_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall_mesh.extra_cull_margin = 0.28
	_fine = fall_mesh.mesh
	_distant = _curtain(true).as_mesh()
	edge_foam = fringe.bake(parent, "ErodedToe", materials[1])
	edge_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.bake(parent, "ShoalFoam", materials[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray = drops.bake(parent, "WaterfallSpray", materials[2])
	spray.extra_cull_margin = 5
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var strands := Carving.new()
	for stream in STREAMS:
		_breakers(strands, stream)
	threads = strands.bake(parent, "PlumeFilaments", materials[3])
	threads.extra_cull_margin = 0.35
	threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 共用一张无自交的浪床，表面从三条入水线回卷，外圈留破浪空隙。
func _wake(x: float, v: float) -> Vector3:
	var pool := exp(-pow((x - 35.3) / 5.1, 2))
	var throat := -30.26 - 3.13 * pool + 0.26 * sin(1.7 * x)
	var width := 3.4 + 1.42 * pool + 0.34 * sin(x * 2.4) + 0.53 * cos(x * 0.74)
	var roll := maxf(0, 1 - absf(v)) * smoothstep(0, 2.4, minf(x - 24.0, 46.5 - x))
	return Vector3(x, 0.085 + roll * roll * (0.49 + 0.14 * sin(x * 4.5)), throat + width * v)


func _impact(mesh: Carving) -> void:
	for i in 45:
		var x := 24.0 + i * 0.5
		for j in 6:
			var v := -1.0 + j / 3.0
			var w := -1.0 + (j + 1) / 3.0
			mesh.quad(_wake(x,v), _wake(x+0.5,v), _wake(x+0.5,w), _wake(x,w),
				Color(0.0, 1.0, 0.0), Vector2(x, absf(v)), Vector2(x+0.5, absf(v)),
				Vector2(x+0.5, absf(w)), Vector2(x, absf(w)))


func _breakers(mesh: Carving, stream: Vector3) -> void:
	var n := ceili(stream.y * 1.4)
	for i in n:
		var seed := stream.x + i * 2.39996
		var u := (i + 0.5 + 0.19 * sin(seed)) / n
		var prev: Vector3
		var side: Vector3
		var shade := Color(0.25 + 0.23 * sin(seed), u, 0)
		for j in 16:
			var t := 0.2 + j * 0.8 / 15.0
			var p := _point(stream, u, t)
			p.z -= 0.045 + (t - 0.2) * (1.01 + 0.63 * cos(seed))
			p.x += 0.21 * sin(seed + t * 5.2) * (t - 0.2)
			var w := Vector3.RIGHT * (0.056 + 0.032 * sin(seed + t * 13.0) + 0.13 * t * t)
			if j:
				var a := t - 0.8 / 15.0
				mesh.quad(prev-side, p-w, p+w, prev+side, shade, Vector2(0, a),
					Vector2(0, t), Vector2(1, t), Vector2(1, a))
			prev = p
			side = w


func detail(level: int) -> void:
	var choice := _distant if level == 2 else _fine
	if fall_mesh.mesh != choice:
		fall_mesh.mesh = choice
	spray.visible = level == 0
	threads.visible = level == 0
	edge_foam.visible = level < 2
