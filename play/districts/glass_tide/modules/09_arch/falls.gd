extends RefCounted

const Carving := preload("carving.gd")
const STREAMS := [Vector3(28.6, 2.9, 0.2), Vector3(35.0, 8.4, 2.1), Vector3(41.6, 2.4, -0.4)]
var materials: Array[ShaderMaterial] = []
var spray: MeshInstance3D


func _point(stream: Vector3, u: float, t: float) -> Vector3:
	var fall := maxf(0.0, (t - 0.2) / 0.8)
	var x := stream.x + (u - 0.5) * stream.y * (1.0 + 0.23 * fall)
	var z := -9.0 - minf(t * 65.0, 13.0) - fall * (8.9 + stream.z)
	return Vector3(x + 0.28 * sin(9 * fall + stream.x), 43.24 - 43.22 * fall * fall,
		z + 0.27 * sin(1.3 * x + 3 * t) + 0.19 * cos(3.1 * x - t))


func build(parent: Node3D, sections: Array) -> void:
	var curtain := Carving.new()
	var foam := Carving.new()
	var drops := Carving.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9066
	for stream in STREAMS:
		for i in 12:
			var u := i / 12.0
			var v := (i + 1) / 12.0
			for j in 20:
				var t := j / 20.0
				var s := (j + 1) / 20.0
				curtain.quad(_point(stream, u, t), _point(stream, v, t), _point(stream, v, s),
					_point(stream, u, s), Color.WHITE, Vector2(u, t), Vector2(v, t), Vector2(v, s), Vector2(u, s))
		var base := _point(stream, 0.5, 1.0)
		for i in 48:
			var a := TAU * i / 48
			var b := TAU * (i + 1) / 48
			var ra := Vector3(cos(a) * (stream.y * 0.54 + 2.75), 0, sin(a) * (3.75 + sin(5 * a) * 0.4))
			var rb := Vector3(cos(b) * (stream.y * 0.54 + 2.75), 0, sin(b) * (3.75 + sin(5 * b) * 0.4))
			var c := base + Vector3.UP * 0.49
			foam.quad(c + ra * 0.04, c + rb * 0.04, base + rb, base + ra, Color.WHITE,
				Vector2(a, 0), Vector2(b, 0), Vector2(b, 1), Vector2(a, 1))
		for i in int(stream.y * 18):
			var center := _point(stream, rng.randf(), 1.0) + Vector3.UP * 0.21
			var uv := Vector2(rng.randf(), rng.randf_range(0, TAU))
			var tint := Color(rng.randf(), rng.randf(), rng.randf())
			var radius := rng.randf_range(0.035, 0.126)
			var rise := Vector3.UP * radius * 1.85
			for axis in [Vector3.RIGHT, Vector3.BACK]:
				var w: Vector3 = axis * radius
				drops.quad(center - w, center + rise, center + w, center - rise, tint, uv, uv, uv, uv)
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
			foam.quad(a, b, pb, pa, Color.WHITE, Vector2(i, 0), Vector2(i + 1, 0),
				Vector2(i + 1, 1), Vector2(i, 1))
	for mode in 3:
		var mat := ShaderMaterial.new()
		mat.shader = preload("spindrift.gdshader")
		mat.set_shader_parameter("mode", mode)
		mat.render_priority = mode + 1
		materials.append(mat)
	curtain.bake(parent, "WaterfallRibbons", materials[0]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.bake(parent, "ShoalFoam", materials[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray = drops.bake(parent, "WaterfallSpray", materials[2])
	spray.extra_cull_margin = 5
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
