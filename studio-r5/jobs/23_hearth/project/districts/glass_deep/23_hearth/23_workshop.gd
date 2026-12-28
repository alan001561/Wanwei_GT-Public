extends RefCounted

## 从原有工作台分离可动部分。坐标源为 h23_houses.special_tool，单位米。
## [首顶点, 末顶点后一个, 本地转轴, 原块摘要前缀]。修改母件后必须重新核对剖分。
const PARTS := [
	[72, 408, Vector3(-.69, .107, .08), "2ad5df149c97"],   # 桨杆、三道铜箍和上面的藕片
	[144, 1214, Vector3(0, 1.05, 0), "5dc956b24c1d"],     # 秤梁、吊线和秤盘
	[530, 642, Vector3(.49, .51, 0), "7faef4644850"],       # 悬露
	[440, 488, Vector3(.8, .193, .44), "a90d02a1da72"],     # 锤心
	[1548, 2268, Vector3(.41, 1.51, 0), "8399699e2b08"],   # 五枚栗铃连绳
	[1722, 1746, Vector3(.8, .934, -.07), "282b3239b894"],  # 右坛红签
	[0, 408, Vector3(.75, 0, 0), "0014a307fa41"],            # 右首茶盏
	[0, 552, Vector3(0, 0, 0), "1ca93efabbd3"],             # 竹尺及二十二道刻痕
	[396, 462, Vector3.ZERO, "a5373b845f56"],                  # 中心巢蜡
	[372, 676, Vector3(.49, .139, 0), "4d36c9022e36"],       # 反扣的碗
	[0, 1272, Vector3.ZERO, "39f38cc79b4d"],                   # 方纸、八行笔迹和汤印
	[1980, 2376, Vector3(.81, .286, -.04), "093407a4eef7"]   # 第三摞最上层的金缮碗
]
const DURATION := [.75, 1.1, .68, .82, 1.4, .86, .95, 1.0, .8, 1.03, .94, .89]
const GIFTS := [0, 1, 2, -1, 3, 4, 5, 7, 6, -1, -1, -1]
const SOUNDS := ["bowl", "move", "pick", "plate", "bowl", "pack",
	"bowl", "move", "pick", "bowl", "pack", "bowl"]
const RECIPES := [0, 1, 2, 3, 6, 4, 5, 7, 1, 0, 7, 5]
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
var sites := {}
var meshes := {}
var active := {}
var running := {}
var seen := 0
var counts := {}

func setup(data: Dictionary) -> void:
	for site in data.sites:
		if site.kind == "story":
			sites[int(site.story)] = Walk.vec(site.position) + Vector3(0, .864, -1.64)

func _which(group: Dictionary) -> int:
	for i in range(PARTS.size()):
		if group.digest.begins_with(PARTS[i][3]):
			return i
	return -1

func separate(group: Dictionary, arrays: Array, material: ShaderMaterial) -> bool:
	var id := _which(group)
	if id < 0 or not sites.has(id):
		return false
	var first: int = PARTS[id][0]
	var last: int = PARTS[id][1]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var start := indices.find(first)
	var end := indices.find(last)
	if start < 0 or end <= start or start % 3 != 0 or end % 3 != 0:
		return false
	if not meshes.has(id):
		var pivot: Vector3 = sites[id] + PARTS[id][2]
		var mobile := []
		mobile.resize(Mesh.ARRAY_MAX)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].slice(first, last)
		for j in range(points.size()):
			points[j] -= pivot
			if points[j].length() > 2.6:
				return false
		mobile[Mesh.ARRAY_VERTEX] = points
		for channel in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			mobile[channel] = arrays[channel].slice(first, last)
		var tri := indices.slice(start, end)
		for j in range(tri.size()):
			if tri[j] < first or tri[j] >= last:
				return false
			tri[j] -= first
		mobile[Mesh.ARRAY_INDEX] = tri
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mobile)
		mesh.surface_set_material(0, material)
		mesh.resource_name = "23_hearth_trade_%02d" % id
		meshes[id] = mesh
		counts[id] = tri.size() / 3
	var fixed := indices.slice(0, start)
	fixed.append_array(indices.slice(end))
	arrays[Mesh.ARRAY_INDEX] = fixed
	return true

func attach(group: Dictionary, parent: MeshInstance3D) -> void:
	var id := _which(group)
	if not meshes.has(id):
		return
	var item := MeshInstance3D.new()
	item.mesh = meshes[id]
	item.name = "H23_Trade_%02d" % id
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	active[id] = item
	_pose(id, 1.0 if seen & (1 << id) else 0.0)

func detach(group: Dictionary) -> void:
	var id := _which(group)
	active.erase(id)
	running.erase(id)

func restore(mask: int) -> void:
	running.clear()
	seen = mask
	for id in active:
		_pose(id, 1.0 if mask & (1 << id) else 0.0)

func touch(id: int, mask: int) -> void:
	seen = mask
	if active.has(id):
		running[id] = 0.0
		_pose(id, 0.0)

func advance(delta: float) -> void:
	if running.is_empty() or delta <= 0 or not is_finite(delta):
		return
	for id in running.keys():
		var t := minf(1.0, running[id] + delta / DURATION[id])
		_pose(id, t)
		if t == 1:
			running.erase(id)
		else:
			running[id] = t

func _pose(id: int, t: float) -> void:
	var item: MeshInstance3D = active[id]
	var position: Vector3 = sites[id] + PARTS[id][2]
	var eased := smoothstep(0.0, 1.0, t)
	var lift := sin(PI * t)
	var spin := Vector3.ZERO
	var size := Vector3.ONE
	match id:
		0:
			spin.z = .31 * lift
			position.y += .0475 + .25 * lift
			spin.y = -.075 * eased
		1:
			spin.z = -.09 * eased + .21 * sin(TAU * 2.2 * t) * (1.0 - t)
		2:
			var drop := minf(1.0, t / .64)
			var ripple := smoothstep(.64, 1.0, t)
			position.y -= .238 * drop * drop + .114 * ripple
			size = Vector3(1 + 1.8 * ripple, 1 - .95 * ripple, 1 + 1.8 * ripple)
		3:
			# 先离案，在砧面上方进锤，落到高 0.771 米的铜印边沿。锤头半高 0.195 米。
			var rise := smoothstep(0, .32, t)
			var reach := smoothstep(.30, .57, t)
			var hit := smoothstep(.56, .73, t)
			var rebound := sin(PI * smoothstep(.73, 1, t))
			spin.z = .29 * rise * (1.0 - hit)
			position += Vector3(-.61 * reach, .002 + 1.19 * rise - .419 * hit + .087 * rebound, .16 - .60 * reach)
		4:
			spin.x = .54 * sin(3.3 * TAU * t) * (1 - t)
			spin.y = .47 * eased
		5:
			var swing := smoothstep(.22, .65, t)
			spin.z = .42 * sin(PI * swing)
			position += Vector3(.68 * swing, .0615 + .3185 * smoothstep(0, .22, t) - 1.2885 * smoothstep(.65, 1, t), -.28 * swing)
		6:
			spin.y = PI * eased
			position += Vector3(-.17 * eased, .17 * lift, .29 * eased)
		7:
			position += Vector3(0, .34 * lift, -.24 * eased)
			spin.x = .72 * lift
		8:
			position += Vector3(.83 * eased, .75 * lift, .48 * eased)
			spin.y = PI * eased
		9:
			position.y += .53 * lift
			spin.x = PI * eased
		10:
			size.z = .24 + .76 * eased
			position.z += .36 * (1.0 - eased)
			position.y += .05 * lift
		11:
			spin.y = 1.15 * (1 - eased)
			position.y += .22 * lift
	item.transform = Transform3D(Basis.from_euler(spin).scaled(size), position)
