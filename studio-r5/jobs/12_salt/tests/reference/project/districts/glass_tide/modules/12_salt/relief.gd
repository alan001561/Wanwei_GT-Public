extends RefCounted

## 桂蜜台四块共用一张采样网。下列平面坐标以四块交点为中心，单位为米。
const ORIGIN := Vector3(-10240, 0, 10496)
const LIMIT := 256
const STEP := 2
const SIDE := 257
const LANES := [Vector2(-54, 2), Vector2(0, 3), Vector2(40, 5)]
const BASINS := [-86, -56, -26]
const ROWS := [-38, -14, 14]
const PAN := Vector2(12.0, 9.5)
const CORNER := 2.0
const LIFTS := [12, 40, 68, 96, 124]
const BASE := 1.9
const RISE := 4.4
const TOP := BASE + 5.0 * RISE
const MILL := Vector2(26, -13)
const VIEW := Vector3(-10368, 43, 10578)
const LOOK := Vector3(-10228, 9, 10486)

var samples := PackedFloat32Array()

func _init() -> void:
	samples.resize(SIDE * SIDE)
	for j in SIDE:
		for i in SIDE:
			samples[j * SIDE + i] = snappedf(elevation(i * STEP - LIMIT, j * STEP - LIMIT), 0.001)

static func ramp(x: float) -> float:
	return BASE + (TOP - BASE) * clampf(x / 136.0, 0.0, 1.0)

static func brine(column: int) -> float:
	return BASE + (2 - column) * 0.48 + 0.16

static func shore(z: float) -> float:
	return -104.0 - smoothstep(53.0, 122.0, absf(z)) * (14.0 + 13.0 * sin(z * 0.09) + 9.0 * cos(z * 0.17))

static func lane_distance(z: float) -> float:
	return minf(absf(z + 54.0) - 2.0, minf(absf(z) - 3.0, absf(z - 40.0) - 5.0))

static func elevation(x: float, z: float) -> float:
	var bend := smoothstep(60.0, 116.0, absf(z))
	var rolling := sin(z * 0.063 + x * 0.036) * 2.3 + sin(x * 0.084 - z * 0.031) * 1.7
	var bank := x + bend * (13.0 * sin(z * 0.074) + 3.0 * rolling)
	var level := BASE + 0.48 * (2.0 - smoothstep(-74, -68, x) - smoothstep(-44, -38, x))
	# 码头和下街齐平，留出宽车道。
	level = lerpf(level, BASE, smoothstep(30, 36, z))
	if x > -48:
		var ledges := BASE
		for edge in LIFTS:
			ledges += RISE * smoothstep(edge - 2.0, edge + 2.0, bank)
		level = lerpf(level, ledges, smoothstep(-38, -12, x))
		var cut := 1.0 - smoothstep(1.0, 9.0, lane_distance(z))
		level = lerpf(level, ramp(x), cut * smoothstep(-10, -4, x))
	# 外坡与海风侵蚀的山脊。
	var crown := 16.0 * exp(-pow((x - 181.0) / 38.0, 2)) * (0.74 + 0.26 * cos(z * 0.058))
	level += crown * smoothstep(148, 176, x)
	level += rolling * (bend + smoothstep(148, 202, x)) * smoothstep(-106, 4, x)
	# 末池暗闸下沉，尾水明渠从北向南汇入堰下暗涵。
	if x >= -10 and x <= -8 and z >= -40 and z <= 26:
		level = 1.56 - (z+40)*0.0025
	var beach := smoothstep(0.0, 12.0, x - shore(z) + 8.0)
	var coast := 1.0 - smoothstep(158.0, 246.0, maxf(absf(z) + rolling * 4.0, x + 4.0 * rolling))
	return lerpf(-12.0, lerpf(-5.0, level, beach), coast)

static func contains(x: float, z: float) -> bool:
	return x >= -LIMIT and x < LIMIT and z >= -LIMIT and z < LIMIT

func height(x: float, z: float) -> float:
	if not contains(x, z):
		return -INF
	var u := (x + LIMIT) / STEP
	var v := (z + LIMIT) / STEP
	var a := floori(v) * SIDE + floori(u)
	u -= floorf(u)
	v -= floorf(v)
	# 沿地面网格的西北到东南对角线插值，坡肩也用相同切分。
	if u >= v:
		return samples[a] * (1.0 - u) + samples[a + 1] * (u - v) + samples[a + SIDE + 1] * v
	return samples[a] * (1.0 - v) + samples[a + SIDE] * (v - u) + samples[a + SIDE + 1] * u

func normal_at(i: int, j: int) -> Vector3:
	var k := j * SIDE + i
	var dx := samples[k - int(i > 0)] - samples[k + int(i < SIDE - 1)]
	var dz := samples[k - SIDE * int(j > 0)] - samples[k + SIDE * int(j < SIDE - 1)]
	return Vector3(dx, 2 * STEP, dz).normalized()

func ground_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for j in SIDE:
		var z := j * STEP - LIMIT
		for i in SIDE:
			var k := j * SIDE + i
			var x := i * STEP - LIMIT
			var y := samples[k]
			var n := normal_at(i, j)
			var variation := 0.5 + 0.25 * sin(0.18 * x + 0.07 * z) + 0.25 * cos(0.15 * z - 0.051 * x)
			var tint := Color("789053").lerp(Color("bac274"), variation)
			var court := smoothstep(76, 118, absf(z)) + smoothstep(144, 176, x)
			tint = Color("dec39c").lerp(tint, clampf(court, 0, 1))
			tint = Color("628d89").lerp(tint, smoothstep(-2.0, 1.3, y))
			tint = Color("786d62").lerp(tint, smoothstep(0.68, 0.97, n.y))
			vertices.append(Vector3(x, y, z))
			normals.append(n)
			colors.append(tint.darkened(variation * 0.09))
			if i < SIDE - 1 and j < SIDE - 1:
				indices.append_array(PackedInt32Array([k, k + 1, k + SIDE + 1, k, k + SIDE + 1, k + SIDE]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
