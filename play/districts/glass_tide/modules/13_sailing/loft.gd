extends RefCounted

# 同材质的船板、帆片和索具合并绘制，每个切面保留自己的明暗与顶点色。
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()

func tri(a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
    var normal := (c - a).cross(b - a)
    if normal.length_squared() < 1e-14:
        return
    normal = normal.normalized()
    for v: Vector3 in [a, b, c]:
        _points.append(v)
        _normals.append(normal)
        _colors.append(ink)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color) -> void:
    tri(a, b, c, ink)
    tri(a, c, d, ink)

func spar(a: Vector3, b: Vector3, radius: float, ink: Color, taper := 1.0, sides := 6) -> void:
    var axis := (b - a).normalized()
    if axis.is_zero_approx():
        return
    var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized() * radius
    var prev := u
    for i in range(1, sides + 1):
        var r := u.rotated(axis, TAU * i / sides)
        quad(a + prev, b + prev * taper, b + r * taper, a + r, ink)
        tri(a, a + prev, a + r, ink)
        tri(b, b + r * taper, b + prev * taper, ink)
        prev = r

func rope(a: Vector3, b: Vector3, droop: float, radius: float, ink: Color) -> void:
    var start := a
    for i in range(1, 7):
        var t := i / 6.0
        var end := a.lerp(b, t) + Vector3.DOWN * (droop * 4.0 * t * (1.0 - t))
        spar(start, end, radius, ink, 1.0, 4)
        start = end

func band(p: Vector3, r: float, h: float, ratio: float, ink: Color, sides := 10) -> void:
    spar(p, p + Vector3.UP * h, r, ink, ratio, sides)

func commit(mesh: ArrayMesh, material: StandardMaterial3D = null) -> void:
    if _points.is_empty():
        return
    if not material:
        material = StandardMaterial3D.new()
        material.roughness = 0.71
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.vertex_color_use_as_albedo = true
    material.vertex_color_is_srgb = true
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = _points
    arrays[Mesh.ARRAY_NORMAL] = _normals
    arrays[Mesh.ARRAY_COLOR] = _colors
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(mesh.get_surface_count() - 1, material)
    _points = PackedVector3Array()
    _normals = PackedVector3Array()
    _colors = PackedColorArray()
