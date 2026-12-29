extends RefCounted

# 船用索引网格。UV 留给帆面；其余构件 UV.x 为漆木、金属或灯纸的工艺编号。
enum { PAINT, TIMBER, BRASS, PAPER, BAMBOO, DECK }
var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()

func vertex(p: Vector3, n: Vector3, c: Color, uv: Vector2) -> int:
    _p.append(p)
    _n.append(n)
    _c.append(c)
    _uv.append(uv)
    return _p.size() - 1

func face(a: int, b: int, c: int) -> void:
    _indices.append(a)
    _indices.append(b)
    _indices.append(c)

func panel(a: int, b: int, c: int, d: int) -> void:
    face(a,b,c)
    face(a,c,d)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color, finish := PAINT) -> void:
    var n := (d - b).cross(c - a).normalized()
    var uv := Vector2(finish, 0)
    var first := vertex(a, n, ink, uv)
    vertex(b, n, ink, uv)
    if finish == DECK:
        uv.y = 1.
    vertex(c, n, ink, uv)
    vertex(d, n, ink, uv)
    panel(first, first + 1, first + 2, first + 3)

# 截面沿曲线平行传递，不在每个拐点重复封口或翻转绳股。
func tube(path: PackedVector3Array, radius: float, ink: Color, sides := 5,
        taper := 1.0, caps := false, finish := PAINT) -> void:
    var first := _p.size()
    var last := path.size() - 1
    var u := Vector3.ZERO
    var uv := Vector2(finish, 0)
    for i in path.size():
        var axis := (path[mini(i + 1, last)] - path[maxi(i - 1, 0)]).normalized()
        if i == 0:
            u = axis.cross(Vector3.UP if absf(axis.y) < .93 else Vector3.RIGHT).normalized()
        else:
            u = u.slide(axis).normalized()
        var v := axis.cross(u)
        var r := radius * lerpf(1., taper, float(i) / last)
        var start := _p.size()
        for j in sides:
            var a := TAU * j / sides
            var normal := u * cos(a) + v * sin(a)
            vertex(path[i] + r * normal, normal, ink, uv)
            if i:
                var left := start + j
                var right := start + (j + 1) % sides
                panel(left - sides, left, right, right - sides)
    if caps:
        var end := _p.size() - sides
        for j in range(1, sides - 1):
            face(first, first + j, first + j + 1)
            face(end, end + j + 1, end + j)

func spar(a: Vector3, b: Vector3, radius: float, ink: Color, taper := 1., sides := 6,
        finish := PAINT) -> void:
    tube(PackedVector3Array([a,b]), radius, ink, sides, taper, true, finish)

func band(p: Vector3, r: float, h: float, ratio: float, ink: Color, sides := 8,
        finish := PAINT) -> void:
    spar(p, p + Vector3.UP * h, r, ink, ratio, sides, finish)

func commit(mesh: ArrayMesh, mat: Material) -> void:
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = _p
    arrays[Mesh.ARRAY_NORMAL] = _n
    arrays[Mesh.ARRAY_COLOR] = _c
    arrays[Mesh.ARRAY_TEX_UV] = _uv
    arrays[Mesh.ARRAY_INDEX] = _indices
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
