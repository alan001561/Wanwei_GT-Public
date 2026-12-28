extends SceneTree

## 23_hearth 独立验收。每次只实例化本区一次，整趟行走只有一个连续脚点。
const REGION = preload("res://districts/glass_deep/23_hearth/module.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Slot = preload("res://demo/23_slot.gd")
const SPAWN := Vector3(-32, -228, 116)
const RETURN := Vector3(-32, -228, 124)
const STRIDE := 0.20
const REQUIRED := 6000.0
const TOL := 0.00025
# 独立基准依次为冻结中心、外法线、本区外路起点。不得从待验索引推回基准。
const PORTS := {
	"D22_23": [Vector3(-2048, -312, 672), Vector3.LEFT, Vector3(-123, -228, 107)],
	"D23_24": [Vector3(2048, -264, 416), Vector3.RIGHT, Vector3(120, -218, 32)],
	"D18_23": [Vector3(160, -264, -2048), Vector3.FORWARD, Vector3(35, -198, -142)],
	"D23_28": [Vector3(160, -276, 2048), Vector3.BACK, Vector3(-32, -228, 138)]
}
const OFFSETS := [-6, -3, 0, 3, 6]
const ARCH := [Vector2(-6, 0), Vector2(-6, 7), Vector2(-4, 9), Vector2(0, 10),
	Vector2(4, 9), Vector2(6, 7), Vector2(6, 0)]
const METHODS := ["set_focus", "set_night", "set_low_detail", "floor_height", "blocked",
	"anchors", "set_gate_open", "snapshot", "restore"]

var r
var foot := Vector3.ZERO
var phase := "初始化"
var states := {}
var home := "未跑"
var endings := 0
var ports := {}
var roads := {}
var main := PackedVector3Array()
var steps := 0
var rays := 0
var edge_checks := 0
var traveled := 0.0
var unique := 0.0
var lower := 0.0
var reached := 0
var returned := 0
var started := 0

func _initialize() -> void:
	if DisplayServer.get_name() != "headless":
		print("23 校验仅允许 --headless")
		quit(2)
		return
	call_deferred("_run")

func _fail(reason: String) -> bool:
	print("23 失败　", phase, "　脚点 ", foot, "　", reason)
	return false

func _timeout() -> void:
	_fail("验收未正常结束，未完成项不计通过")
	print("23 中断　", states)
	quit(3)

func _run() -> void:
	for id in PORTS:
		states[id] = "未跑"
	create_timer(90.0, true, false, true).timeout.connect(_timeout)
	r = REGION.instantiate()
	r.low = true
	r.replay_lock = true
	r.journey_end.connect(func(): endings += 1)
	root.add_child(r)
	await physics_frame
	await physics_frame
	var ok: bool = await _verify()
	print("23 方向　", states, "　返回点与隔离档 ", home)
	print("23 地面复核　中心空射后由物理共边、两侧射线与足底接触共同证实 ", edge_checks, " 处")
	print("23 里程　实际累计 %.3f 米　双向外路去重 %.3f 米　共同轴向下限 %.3f 米　门槛 %.0f 米" % [
		traveled, unique, lower, REQUIRED])
	print("23 结果　已启动 %d/4　到达 %d/4　完成往返 %d/4　连续步 %d　地面射线 %d　Godot 静态内存峰值 %.1f MiB　%s" % [
		started, reached, returned, steps, rays, OS.get_static_memory_peak_usage() / 1048576.0,
		"本脚本通过" if ok else "失败或未完成"])
	r.queue_free()
	await process_frame
	quit(0 if ok else 1)

func _verify() -> bool:
	if not r.initialized or not r.gallery.bad_groups.is_empty():
		return _fail(str(r.last_error, r.gallery.bad_groups))
	var spawn := r.get_node_or_null("Spawn") as Marker3D
	if spawn == null:
		return _fail("缺少出生点")
	foot = spawn.position
	print("23 本区单实例　", DisplayServer.get_name(), "　出生点 ", foot, "　步长上限 ", STRIDE, " 米")
	if not _contract() or not _meter_test() or not _layers():
		return false
	for id in PORTS:
		# 一条断路后不重置出生点。后续各口保留未跑，避免误报。
		if not await _round_trip(id):
			return false
	phase = "去重门槛"
	if returned != PORTS.size() or unique < REQUIRED or lower < REQUIRED or lower > unique:
		return _fail("双向外路覆盖不足或去重结果不一致")
	phase = "返回点与隔离档"
	home = "未完成"
	if not _leg(PackedVector3Array([SPAWN, RETURN])) or r.closest(foot).get("kind") != "return":
		return _fail("未走回本区存退点")
	if endings != 0:
		return _fail("途中提前触发本区旅程结束")
	if not _save_test():
		return false
	var receipt: Dictionary = r.snapshot()
	var result: Dictionary = r.interact(foot)
	if endings != 1 or result.changed or receipt != r.snapshot():
		return _fail("返回点应仅触发一次本区旅程结束并保留账本")
	home = "读写恢复完成，返回点结束信号一次"
	if not r.gallery.bad_groups.is_empty():
		return _fail(str(r.gallery.bad_groups))
	return true

func _contract() -> bool:
	phase = "冻结坐标"
	if r.transform != Transform3D.IDENTITY:
		return _fail("根变换含偏移")
	for method in METHODS:
		if not r.has_method(method):
			return _fail("缺少接口 " + method)
	var anchors := {}
	for a in r.anchors():
		if anchors.has(a.id):
			return _fail("锚点编号重复 " + a.id)
		anchors[a.id] = a
	for key in ["Spawn", "Return"] + PORTS.keys():
		var gate := PORTS.has(key)
		var id: String = key if gate else "23_hearth_" + key.to_lower()
		var pos: Vector3 = PORTS[id][0] if gate else (SPAWN if key == "Spawn" else RETURN)
		var marker := r.get_node_or_null(NodePath(key)) as Marker3D
		var a: Dictionary = anchors.get(id, {})
		if marker == null or marker.position.distance_to(pos) > TOL or a.get("position") != pos:
			return _fail("%s Marker3D 或登记位置偏离 %s" % [id, pos])
		if a.get("kind") != ("gate" if gate else key.to_lower()):
			return _fail("锚点种类不符 " + id)
		if gate and (a.get("normal") != PORTS[id][1] or (-marker.basis.z).distance_to(PORTS[id][1]) > TOL):
			return _fail("朝向不符 " + id)
	for a in r.atlas.ports:
		if not PORTS.has(a.id) or ports.has(a.id):
			return _fail("边口多余或重复 " + a.id)
		ports[a.id] = a
	for link in r.atlas.links:
		if link[1] not in ["port", "main"]:
			continue
		var points := PackedVector3Array()
		for p in link[2]:
			points.append(Walk.vec(p))
		if points.size() < 2:
			return _fail("缺控制点 " + link[0])
		if link[1] == "main":
			if not main.is_empty() or points[0] != SPAWN:
				return _fail("接引主线重复或起点错误")
			main = points
		else:
			if roads.has(link[0]) or not PORTS.has(link[0]):
				return _fail("外路多余或重复 " + link[0])
			roads[link[0]] = points
	if ports.size() != 4 or roads.size() != 4 or main.is_empty():
		return _fail("缺主线、外路或断面")
	for id in PORTS:
		var err := _seam(id, ports[id])
		if not err.is_empty():
			return _fail(err)
		var path: PackedVector3Array = roads[id]
		var center: Vector3 = PORTS[id][0]
		var normal: Vector3 = PORTS[id][1]
		if path[0] != PORTS[id][2] or path[-2] != center - normal * 16 or path[-1] != center - normal * 10:
			return _fail(id + " 外路起点、16 米平段或 10 米终点偏移")
		if r.floor_height(center + normal * .5) != -INF or not r.blocked(center + normal * .5):
			return _fail(id + " 边外出现可走面")
		var included := center.x < 2048 and center.z < 2048
		var height: float = r.floor_height(center)
		if Walk.within(center) != included or height != (center.y if included else -INF):
			return _fail(id + " 半开边界归属或地坪高度错误 " + str(height))
	var copy: Dictionary = ports["D22_23"].duplicate(true)
	copy.samples[2][1] += .001
	var fault := _seam("D22_23", copy)
	if not fault.contains("D22_23.samples[2].Y") or not fault.contains("1.000 毫米"):
		return _fail("未定位一毫米错缝 " + fault)
	if not _seam("D22_23", ports["D22_23"]).is_empty():
		return _fail("错缝副本污染原件")
	print("23 冻结　根、九接口、出生与返回、四口登记及朝向、半开边界符合　负例 ", fault, "　原件复核正常")
	return _locks("")

func _seam(id: String, spec: Dictionary) -> String:
	var center: Vector3 = PORTS[id][0]
	var normal: Vector3 = PORTS[id][1]
	var along := Vector3.BACK if normal.x != 0 else Vector3.RIGHT
	if spec.get("kind") != "gate" or spec.get("surface") != "deep_slate_01":
		return id + " 边口种类或材质标识错误"
	var expected := {"position": center, "normal": normal, "stop": center - normal * 10}
	var data := spec.duplicate()
	for field in ["samples", "profile"]:
		var count := OFFSETS.size() if field == "samples" else ARCH.size()
		if not spec.get(field) is Array or spec[field].size() != count:
			return id + "." + field + " 点数不符"
		for i in range(count):
			var uv: Vector2 = Vector2(OFFSETS[i], 0) if field == "samples" else ARCH[i]
			var label := "%s[%d]" % [field, i]
			expected[label] = center + along * uv.x + Vector3.UP * uv.y
			data[label] = spec[field][i]
	for label in expected:
		if not data.get(label) is Array or data[label].size() != 3:
			return id + "." + label + " 缺少三维坐标"
		for axis in range(3):
			var delta := float(data[label][axis]) - float(expected[label][axis])
			if not is_finite(delta) or absf(delta) > TOL:
				return "%s.%s.%s 偏移 %.3f 毫米" % [id, label, "XYZ"[axis], delta * 1000.0]
	return ""

# 每口独立的里程表。扇区互斥且去程轴向严格递增时，三维路径不可能
# 自交或与其他计程路径重合。另合并实际覆盖区间，只取双向交集作保守下限。
class Trace:
	var axis: Vector3
	var points: Array[Vector3] = []
	var outbound: Array[Vector2] = []
	var inbound: Array[Vector2] = []
	var distance := 0.0

	static func cover(spans: Array[Vector2], a: float, b: float) -> void:
		var lo := minf(a, b)
		var hi := maxf(a, b)
		for i in range(spans.size() - 1, -1, -1):
			var other := spans[i]
			if hi < other.x or lo > other.y:
				continue
			lo = minf(lo, other.x)
			hi = maxf(hi, other.y)
			spans.remove_at(i)
		spans.append(Vector2(lo, hi))

	func common() -> float:
		var length := 0.0
		for a in outbound:
			for b in inbound:
				length += maxf(0, minf(a.y, b.y) - maxf(a.x, b.x))
		return length

	func record(a: Vector3, b: Vector3, reverse: bool) -> String:
		var start := axis.dot(a)
		var end := axis.dot(b)
		if start <= absf(a.x * axis.z - a.z * axis.x) or end <= absf(b.x * axis.z - b.z * axis.x):
			return "外路越出互斥扇区"
		if (start <= end if reverse else end <= start):
			return "轴向停滞或折返"
		if reverse:
			if points.is_empty() or b.distance_to(points.pop_back()) > .004:
				return "返程与去程脚点不重合"
			cover(inbound, start, end)
		else:
			points.append(a)
			distance += a.distance_to(b)
			cover(outbound, start, end)
		return ""

func _meter_test() -> bool:
	phase = "去重自检"
	var t := Trace.new()
	for pair in [Vector2(0, 5), Vector2(10, 8), Vector2(3, 7), Vector2(5, 0), Vector2(3, 7)]:
		Trace.cover(t.outbound, pair.x, pair.y)
	if t.common() != 0:
		return _fail("单向记录被计入共同覆盖")
	Trace.cover(t.inbound, 12, 1)
	Trace.cover(t.inbound, 4, 9)
	if t.common() != 8:
		return _fail("重复、反走、部分重叠或中间空段计数错误")
	Trace.cover(t.outbound, 8, 7)
	if t.common() != 9:
		return _fail("补齐空段后未正确合并")
	t.axis = Vector3.RIGHT
	if t.record(Vector3(2, 0, 0), Vector3.RIGHT, false).is_empty() or t.record(Vector3.RIGHT, Vector3(2, 0, 3), false).is_empty():
		return _fail("反向或跨扇区轨迹未被拒绝")
	print("23 去重自检　单向 0 米　重叠与折返交集 8 米　补齐空段 9 米　拒绝逆行和越扇区")
	return true

func _approach(id: String) -> PackedVector3Array:
	var path := PackedVector3Array([SPAWN])
	match id:
		"D22_23":
			path.append(Vector3(-32, -228, 107))
		"D23_28":
			path.append(RETURN)
		"D23_24", "D18_23":
			# 逐点经过实际坡桥，包含坡脚与坡顶的平段。
			var turn := Vector3(-32, -218, 47) if id == "D23_24" else Vector3(-32, -198, -81)
			var last := main.find(turn)
			if last < 1:
				return PackedVector3Array()
			path.append_array(main.slice(1, last + 1))
			if id == "D23_24":
				path.append(Vector3(-32, -218, 32))
			else:
				path.append(Vector3(-32, -198, -88.3))
				path.append(Vector3(35, -198, -88.3))
	path.append(PORTS[id][2])
	return path

func _leg(path: PackedVector3Array, reverse := false, trace: Trace = null) -> bool:
	if path.size() < 2 or foot.distance_to(path[-1] if reverse else path[0]) > .004:
		return _fail("断路或前段终点与本段起点不连续")
	for i in range(1, path.size()):
		var a := path[-i] if reverse else path[i - 1]
		var b := path[-i - 1] if reverse else path[i]
		var n := maxi(1, ceili(a.distance_to(b) / STRIDE))
		for k in range(1, n + 1):
			var target := b if k == n else a.lerp(b, float(k) / n)
			var next: Vector3 = r.walk(foot, target - foot)
			var stride := foot.distance_to(next)
			var y: float = r.floor_height(next)
			if not next.is_finite() or not is_finite(y) or absf(y - next.y) > .001 or r.blocked(next) \
					or stride <= 0 or stride > STRIDE + .003 or next.distance_to(target) > .003:
				return _fail("段 %d 步 %d 目标 %s 实到 %s 地坪 %.4f 阻挡 %s" % [
					i, k, target, next, y, r.walker.obstruction(target)])
			if trace != null:
				var issue := trace.record(foot, next, reverse)
				if not issue.is_empty():
					return _fail(issue + " 目标 " + str(target))
			# 只接收运行模块返回的脚点。检查点、回头和换口都不重置。
			foot = next
			traveled += stride
			steps += 1
			if steps % 20 == 0 or k == n:
				r.set_focus(foot)
				if r.focus_point != foot:
					return _fail("场景焦点未跟随实走脚点")
				if not _ground(foot, false, b - a):
					return false
				if not r.gallery.bad_groups.is_empty():
					return _fail(str(r.gallery.bad_groups))
	return true

func _round_trip(id: String) -> bool:
	started += 1
	phase = id + " 去程"
	states[id] = "去程未完成"
	var path := _approach(id)
	var meter := Trace.new()
	meter.axis = PORTS[id][1]
	var start := traveled
	var old_steps := steps
	var old_rays := rays
	if not _leg(path) or not _leg(roads[id], false, meter):
		return false
	var outward := traveled - start
	var stop: Vector3 = PORTS[id][0] - meter.axis * 10
	if foot.distance_to(stop) > .003:
		return _fail("未到 10 米终点 " + str(stop))
	reached += 1
	states[id] = "已到达，边口未完成"
	phase = id + " 边口"
	if not await _gate(id, stop):
		return false
	phase = id + " 返程"
	states[id] = "已到达，返程未完成"
	# 可选负对照只给测试实例的西口返程添加阻挡，复核中断和未跑路程不会记入。
	if id == "D22_23" and "--h23-block-return" in OS.get_cmdline_user_args():
		var p := stop - meter.axis * 2.5
		var cell := Walk.cell(p)
		var blocks: Array = r.walker.obstacles.get(cell, []).duplicate()
		blocks.append([p, Vector3(.2, 1, .5), 1.0, 0.0, "23_测试返程阻挡"])
		r.walker.obstacles[cell] = blocks
		print("23 负对照　仅本实例西口返程阻挡 ", p)
	var back_start := traveled
	if not _leg(roads[id], true, meter) or not _leg(path, true):
		return false
	var back := traveled - back_start
	var span := meter.common()
	var first: Vector3 = PORTS[id][2]
	if foot.distance_to(SPAWN) > .003 or not meter.points.is_empty() or absf(back - outward) > .02:
		return _fail("未沿原路回到出生点或往返距离不一致")
	if endings != 0:
		return _fail("边口提前触发旅程结束")
	if absf(span - meter.axis.dot(stop - first)) > .001 or span > meter.distance:
		return _fail("双向覆盖存在空段或轴向里程大于实际里程")
	unique += meter.distance
	lower += span
	returned += 1
	states[id] = "完成往返"
	print("23 %s　去程 %.3f 米　返程 %.3f 米　外路去重 %.3f 米　双向轴长 %.3f 米　步数 %d　地面射线 %d　回到 %s" % [
		id, outward, back, meter.distance, span, steps - old_steps, rays - old_rays, foot])
	return true

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, 1)
	return r.get_world_3d().direct_space_state.intersect_ray(query)

func _ground(p: Vector3, flat := false, direction := Vector3.ZERO) -> bool:
	rays += 1
	var hit := _ray(p + Vector3.UP * Walk.EYE, p + Vector3.DOWN * .15)
	if hit.is_empty() and not flat and direction != Vector3.ZERO:
		return _edge_support(p, direction)
	if hit.is_empty() or absf(hit.position.y - p.y) > .004 or hit.normal.y < .90 \
			or (flat and hit.normal.distance_to(Vector3.UP) > .001):
		return _fail("地面射线或净空异常 %s 命中 %s 法线 %s" % [p, hit.get("position"), hit.get("normal")])
	return true

func _edge_support(p: Vector3, direction: Vector3) -> bool:
	# 凹面碰撞的两片三角形可能都排除恰在共边上的单条射线。仅在实际
	# 碰撞面共享两个相同顶点、脚点压在该边且足底有接触时认可，不跨缝补点。
	var bed: StaticBody3D = r.get_node("H23_Structures/H23_StoneBed")
	var sides := PackedInt32Array()
	var side := direction.cross(Vector3.UP).normalized() * .002
	for q in [p - side, p + side]:
		var hit := _ray(q + Vector3.UP * Walk.EYE, q + Vector3.DOWN * .15)
		rays += 1
		if hit.is_empty() or hit.collider != bed or hit.face_index < 0 or hit.normal.y < .90 \
				or absf(hit.position.y - p.y) > .004:
			return _fail("中心空射且共边两侧物理面不完整 %s 命中 %s 面 %s" % [q, hit.get("position"), hit.get("face_index")])
		sides.append(hit.face_index)
	var faces: PackedVector3Array = bed.get_child(0).shape.get_faces()
	var shared := PackedVector3Array()
	for i in range(3):
		var v := faces[3 * sides[0] + i]
		for j in range(3):
			if v == faces[3 * sides[1] + j]:
				shared.append(v)
	if shared.size() != 2 or Geometry3D.get_closest_point_to_segment(p, shared[0], shared[1]).distance_to(p) > TOL:
		return _fail("中心空射且不能证明脚下为连续共边，面 %s 共有顶点 %s" % [sides, shared])
	var query := PhysicsShapeQueryParameters3D.new()
	var sole := SphereShape3D.new()
	sole.radius = .02
	query.shape = sole
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * .015)
	for contact in r.get_world_3d().direct_space_state.intersect_shape(query):
		if contact.collider == bed:
			edge_checks += 1
			print("23 共边复核　", phase, " ", p, "　两侧 2 毫米命中面 ", sides, "　共边 ", shared, "　足底接触成立")
			return true
	return _fail("中心空射且足底无物理接触")

func _layers() -> bool:
	phase = "出生地坪、进出线与上下层"
	var probes := PackedVector3Array([
		Vector3(33, -218, 32), Vector3(33, -228, 32),
		Vector3(65, -208, -33), Vector3(65, -228, -33), SPAWN, RETURN])
	for ring in range(1, 5):
		for i in range(32):
			probes.append(SPAWN + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32) * ring)
	for i in range(17):
		for offset in [-1.5, 0, 1.5]:
			probes.append(SPAWN + Vector3(offset, 0, .5 * i))
	for p in probes:
		if r.blocked(p) or absf(r.floor_height(p) - p.y) > .001:
			return _fail("错层或阻挡 %s 地坪 %s 障碍 %s" % [p, r.floor_height(p), r.walker.obstruction(p)])
		if not _ground(p, true):
			return false
	var original: Dictionary = r.snapshot()
	var start_night: float = r.night
	var batches := []
	for low in [true, false, true]:
		r.set_low_detail(low)
		var target := .25 if low else .75
		r.set_night(target)
		if r.gallery.low != low or r.low != low or r.gallery.amount != target or r.night != target or r.snapshot() != original \
				or r.blocked(SPAWN) or not r.gallery.bad_groups.is_empty():
			return _fail("档位切换改变账本、灯光、碰撞或分块读取异常")
		batches.append(r.gallery.scenery.size())
	r.set_night(start_night)
	if batches[1] <= batches[0] or batches[1] <= batches[2]:
		return _fail("高低档未引起分块变化 " + str(batches))
	print("23 地坪　出生半径与进出线、两处上下同投影共 ", probes.size(), " 点　低高低档分块 ", batches)
	return true

func _locks(open_id: String) -> bool:
	for id in PORTS:
		var enabled: bool = id == open_id
		var center: Vector3 = PORTS[id][0]
		var normal: Vector3 = PORTS[id][1]
		var bar: CollisionShape3D = r.walker.barriers.get(id)
		var latch: MeshInstance3D = r.gallery.latches.get(id)
		if bar == null or latch == null or latch.mesh == null or r.walker.opened.get(id) != enabled \
				or bar.disabled != enabled or latch.visible == enabled or r.blocked(center - normal * 8) == enabled:
			return _fail("%s 门闩、碰撞或通行状态与当前开放口 %s 不符" % [id, open_id])
		var stop := center - normal * 10 + Vector3.UP
		var hit := _ray(stop, stop + normal * 2)
		if (enabled and not hit.is_empty()) or (not enabled and (hit.is_empty() or hit.collider != bar.get_parent())):
			return _fail(id + " 物理闩未按预期生效")
	return true

func _section(id: String) -> bool:
	# 两端查网格顶点、地坪法线和实际碰撞面。净高射线落在本侧，避开侧墙棱线。
	var center: Vector3 = PORTS[id][0]
	var normal: Vector3 = PORTS[id][1]
	var along := Vector3.BACK if normal.x != 0 else Vector3.RIGHT
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var bed: StaticBody3D = r.get_node("H23_Structures/H23_StoneBed")
	var faces: PackedVector3Array = bed.get_child(0).shape.get_faces()
	for i in r.gallery.scenery:
		var group: Dictionary = r.atlas.groups[i]
		if group.kind != "border" or center != center.clamp(Walk.vec(group.lo), Walk.vec(group.hi)):
			continue
		var item: MeshInstance3D = r.gallery.scenery[i]
		if item.global_transform != Transform3D.IDENTITY or item.mesh.surface_get_material(0).resource_name != "deep_slate_01":
			return _fail(id + " 实际断面材质或变换有误")
		var arrays := item.mesh.surface_get_arrays(0)
		vertices = arrays[Mesh.ARRAY_VERTEX]
		normals = arrays[Mesh.ARRAY_NORMAL]
	if vertices.is_empty() or normals.size() != vertices.size():
		return _fail(id + " 终点没有加载对应断面或缺法线")
	var upward := {}
	for i in range(vertices.size()):
		if normals[i].distance_to(Vector3.UP) <= .001:
			upward[vertices[i]] = true
	for depth in [0, 16]:
		var origin: Vector3 = center - normal * depth
		for x in OFFSETS:
			var p: Vector3 = origin + along * x
			if not upward.has(p) or not faces.has(p):
				return _fail("地坪顶点、向上法线或碰撞面缺失 " + str(p))
		for uv in ARCH:
			var p: Vector3 = origin + along * uv.x + Vector3.UP * uv.y
			if not vertices.has(p):
				return _fail("拱顶网格缺点 " + str(p))
	for depth in [.5, 4, 8, 10, 12, 15.5]:
		for x in [-5.5, -3, 0, 3, 5.5]:
			var p: Vector3 = center - normal * depth + along * x
			if r.blocked(p) or absf(r.floor_height(p) - p.y) > TOL or not _ground(p, true):
				return _fail("16 米接应段地坪或碰撞异常 " + str(p))
			if not _ray(p + Vector3.UP * .01, p + Vector3.UP * 7).is_empty():
				return _fail("断面不足 7 米净高 " + str(p))
	return true

func _gate(id: String, stop: Vector3) -> bool:
	var normal: Vector3 = PORTS[id][1]
	var center: Vector3 = PORTS[id][0]
	var before: Dictionary = r.snapshot()
	var site: Dictionary = r.closest(foot)
	if site.get("kind") != "border" or site.get("port") != id or Walk.vec(site.position) != stop:
		return _fail("终点交互未指向本口 " + str(site))
	for attempt in range(2):
		var result: Dictionary = r.interact(foot)
		if result.changed or not result.line.contains("回城") or before != r.snapshot():
			return _fail("重复终点引导改变账本或未指示回城")
	# 独立探针尝试穿闩，探针位移不进入连续脚点与里程。
	var probe: Vector3 = r.walk(foot, normal * 2)
	if (probe - foot).dot(normal) > .4 or not r.blocked(stop + normal * 2):
		return _fail("闭闩仍能穿越 " + str(probe))
	r.set_gate_open(id, true)
	await physics_frame
	await physics_frame
	if not _locks(id) or not _section(id):
		return false
	if r.closest(foot).get("kind") == "border":
		return _fail("开闩后终点引导未解除")
	var probe_path := PackedVector3Array([stop, center - normal * .5])
	if not _leg(probe_path) or not _leg(probe_path, true):
		return false
	r.set_gate_open(id, false)
	await physics_frame
	await physics_frame
	if not _locks(""):
		return false
	if r.closest(foot).get("port") != id or r.snapshot() != before:
		return _fail("退回闭闩后未恢复终点交互或账本变化")
	print("23 %s　终点 %s　闭闩回城提示两次　单口解锁　16 米断面与净高抽检　到边内 0.5 米再退回复锁" % [id, stop])
	return true

func _save_test() -> bool:
	# 唯一测试键，绝不沿用既有档。先配置测试目录，再调用任何读写方法。
	var key := "verify_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var slot := Slot.new()
	slot.configure(true, key)
	if slot.folder != "res://.h23_test" or FileAccess.file_exists(slot.path(0)) or FileAccess.file_exists(slot.path(1)):
		return _fail("隔离目录或测试键不安全")
	if not slot.read(r).is_empty() or slot.error != "尚无本地档" or not slot.diagnostics.is_empty():
		return _fail("缺档未正确识别")
	var initial: Dictionary = r.snapshot()
	r.select_dish(3)
	var receipt: Dictionary = r.snapshot()
	if receipt.choice != 3 or not slot.save(r, foot, .5, .125):
		return _fail("隔离写档失败 " + slot.error)
	var clean := slot.read(r)
	if clean.is_empty() or clean.n != 0 or Walk.vec(clean.position) != RETURN or clean.hearth.choice != 3:
		return _fail("返回点首册重读异常")
	var broken := clean.duplicate(true)
	broken.n = 1
	broken.hearth.erase("seat")
	var f := FileAccess.open(slot.path(1), FileAccess.WRITE)
	if f == null:
		return _fail("无法写入本次负例")
	f.store_string(Slot.envelope(broken))
	f.close()
	r.restore(initial)
	r.restore(broken.hearth)
	if not r.last_error.contains("23_hearth.seat") or r.snapshot() != initial:
		return _fail("缺字段未定位或破坏内存账本")
	var reader := Slot.new()
	reader.configure(true, key)
	var fallback := reader.read(r)
	var why := " ".join(reader.diagnostics)
	if fallback != clean or reader.serial != 0 or reader.active != slot.path(0) \
			or not why.contains(slot.path(1).get_file()) or not why.contains("23_hearth.seat 缺字段"):
		return _fail("缺字段未定位到次册或未回退首册 " + why)
	for i in range(2):
		r.restore(fallback.hearth)
		if not r.last_error.is_empty() or r.snapshot() != receipt:
			return _fail("重复恢复后账本变化 " + r.last_error)
	if not reader.save(r, foot, .5, .125):
		return _fail("次册修复失败 " + reader.error)
	var repaired := reader.read(r)
	if repaired.is_empty() or repaired.n != 1 or repaired.hearth != clean.hearth \
			or reader.active != slot.path(1) or not reader.diagnostics.is_empty():
		return _fail("次册修复后重读异常")
	r.restore(initial)
	if r.snapshot() != initial or not r.last_error.is_empty():
		return _fail("测试结束后账本未恢复")
	print("23 返回点 ", foot, "　隔离缺档、首册写读　负例 ", why, "　回退首册、重复恢复、修复次册重读成功")
	return true
