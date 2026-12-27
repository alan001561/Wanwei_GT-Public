extends Node3D
class_name GlassTideStreamer

# The six-method modules construct their own terrain in _ready. Borrow those
# meshes, never duplicate a module or free one of its nodes. An authored mesh
# spanning several cells has exactly one lifetime, indexed by its whole AABB.
enum Layer { OFF, PROXY, VISIBLE }
const COLLISION_RADIUS := 1
const VISIBLE_RADIUS := 2
const PROXY_RADIUS := 4
const MAX_LEAD_M := 512.0
const FOOT_MARGIN := 1.0
const JOBS_PER_FRAME := 3
const OUTSIDE := Vector2i(-1, -1)
# 只缓存已退出远景的网格。正在使用的代理由当前地块持有，不在此重复计数。
const WARM_LIMIT := 32
const WARM_LIMIT_LOW := 12

class Piece:
	var source: MeshInstance3D
	var host: Node3D
	var original: Mesh
	var module: Node
	var bounds: AABB
	var first: Vector2i
	var last: Vector2i
	var body_modes := {}
	var generated: StaticBody3D
	var colliding := false
	var layer := Layer.OFF
	var target := Layer.OFF
	var needs_collision := false
	var keep_original := false
	var retiring_since := -1
	var priority := 0

	func distance(cell: Vector2i) -> int:
		return maxi(maxi(first.x - cell.x, cell.x - last.x),
			maxi(first.y - cell.y, cell.y - last.y))

	func touches_feet(p: Vector3) -> bool:
		return p.x >= bounds.position.x - FOOT_MARGIN and p.x <= bounds.end.x + FOOT_MARGIN \
			and p.z >= bounds.position.z - FOOT_MARGIN and p.z <= bounds.end.z + FOOT_MARGIN

var island: Node3D
var focus := Vector3.ZERO
var focus_velocity := Vector3.ZERO
var low_detail := false
var _center := OUTSIDE
var _ahead := OUTSIDE
var _last_sample_usec := 0
var _pieces: Array[Piece] = []
var _pending: Array[Piece] = []
var _warm := {}
var _hits := 0
var _builds := 0
var _evictions := 0
var _fallbacks := 0
var _resume := false
var _tick := 0

func _enter_tree() -> void:
	if _resume:
		# 整岛重入由主入口当帧恢复；只有加载器自己重挂时才需此后备调用。
		resume_stream.call_deferred()

func resume_stream() -> void:
	if not _resume or not is_inside_tree() or not get_parent().has_method("module_state"):
		return
	configure(get_parent())
	var state: Dictionary = island.call("module_state")
	set_low_detail(state.low_detail)
	set_focus(state.focus)

func _exit_tree() -> void:
	if not island:
		return
	_resume = true
	_pending.clear()
	_warm.clear()
	for piece in _pieces:
		if is_instance_valid(piece.host):
			piece.host.visible = true
		if is_instance_valid(piece.source):
			piece.source.mesh = piece.original
		for body in piece.body_modes:
			if is_instance_valid(body):
				body.process_mode = piece.body_modes[body]
		if is_instance_valid(piece.generated):
			piece.generated.free()
			piece.generated = null
	_pieces.clear()
	island = null
	_center = OUTSIDE
	_ahead = OUTSIDE
	_last_sample_usec = 0
	_tick = 0
	focus_velocity = Vector3.ZERO

func configure(root: Node3D) -> void:
	if island:
		return
	_resume = false
	island = root
	for id in island.call("module_state").accepted:
		if id in ["13_sailing", "14_skyline"]:
			continue # Global sea and skyline manage their own LOD via set_focus.
		var module: Node = island.call("get_module_by_id", id)
		if not is_instance_valid(module):
			continue
		var before := _pieces.size()
		var meshes := module.find_children("*", "MeshInstance3D", true, false)
		for mesh in meshes:
			var label := String(mesh.name)
			var tile_ground := label == "Ground" and String(mesh.get_parent().name).begins_with("Tile_")
			if tile_ground or label.begins_with("Ground_x") or label.begins_with("Tile_") or label in [
				"HandFinishedCeladonGround", "SteppedCoastalGround"
			] or mesh.get_meta("gt_terrain", false):
				_index_ground(module, mesh)
		if before == _pieces.size():
			_index_compound(module, meshes)

# Some modules batch many cells, doors and obstacles under one shared body.
# Keep them atomic: toggle the authored body, never clone it per cell.
func _index_compound(module: Node3D, meshes: Array) -> void:
	if not module.visible or meshes.is_empty():
		return
	var piece := Piece.new()
	piece.module = module
	piece.host = module
	var inverse := island.global_transform.affine_inverse()
	for mesh: MeshInstance3D in meshes:
		if not mesh.mesh:
			continue
		var box := inverse * mesh.global_transform * mesh.get_aabb()
		piece.bounds = piece.bounds.merge(box) if piece.bounds.has_surface() else box
	if not piece.bounds.has_surface() or not _set_cells(piece):
		return
	for body: StaticBody3D in module.find_children("*", "StaticBody3D", true, false):
		_bind_body(piece, body)
	module.visible = false
	_pieces.append(piece)

func _bind_body(piece: Piece, body: StaticBody3D) -> void:
	piece.body_modes[body] = body.process_mode
	body.process_mode = Node.PROCESS_MODE_DISABLED

func _set_cells(piece: Piece) -> bool:
	var inset := Vector3(0.01, 0.0, 0.01)
	piece.first = island.call("chunk_for_island", piece.bounds.position + inset)
	piece.last = island.call("chunk_for_island", piece.bounds.end - inset)
	return piece.first != OUTSIDE and piece.last != OUTSIDE

func _index_ground(module: Node, mesh: MeshInstance3D) -> void:
	if not mesh.mesh or not mesh.visible:
		return
	var piece := Piece.new()
	piece.source = mesh
	piece.original = mesh.mesh
	piece.module = module
	var local := island.global_transform.affine_inverse() * mesh.global_transform
	piece.bounds = local * mesh.get_aabb()
	if not _set_cells(piece):
		return
	# Harbor tiles keep their authored collision as a sibling of Ground.
	var parent := mesh.get_parent()
	# 港区的潮水、潮间带生物和地面属于同一块；对子节点各自的昼夜/低配开关不作覆盖。
	var host := parent as Node3D if mesh.name == &"Ground" and String(parent.name).begins_with("Tile_") else mesh
	if not host or not host.visible:
		return
	piece.host = host
	var body := host.get_node_or_null("Collision") as StaticBody3D
	if body:
		_bind_body(piece, body)
	host.visible = false
	_pieces.append(piece)

func set_focus(p: Vector3) -> void:
	if not island or not p.is_finite():
		return
	var now := Time.get_ticks_usec()
	var elapsed := (now - _last_sample_usec) * 0.000001
	var cell: Vector2i = island.call("chunk_for_island", p)
	var moved := p - focus
	moved.y = 0.0
	focus_velocity = Vector3.ZERO
	if _center != OUTSIDE and elapsed < 1.0 and moved.length() <= MAX_LEAD_M:
		focus_velocity = moved / maxf(elapsed, 1.0 / 120.0)
	focus = p
	_last_sample_usec = now
	var prediction := p + (focus_velocity * 0.8).limit_length(MAX_LEAD_M)
	var ahead: Vector2i = island.call("chunk_for_island", prediction)
	if cell == OUTSIDE or ahead == OUTSIDE:
		ahead = cell
	if cell == _center and ahead == _ahead:
		for i in range(_pending.size() - 1, -1, -1):
			var piece := _pending[i]
			if piece.needs_collision and not piece.colliding and piece.touches_feet(p):
				_apply(piece)
				_pending.remove_at(i)
		return
	_center = cell
	_ahead = ahead
	_rebuild_requests()

func set_low_detail(enabled: bool) -> void:
	if low_detail != enabled:
		low_detail = enabled
		_trim_cache()
		_rebuild_requests()

func _rebuild_requests() -> void:
	# Replacing the plan cancels stale loads AND stale unloads on a reversal.
	_pending.clear()
	for piece in _pieces:
		var actual := maxi(0, piece.distance(_center))
		var distance := mini(actual, maxi(0, piece.distance(_ahead)))
		if _center == OUTSIDE:
			distance = PROXY_RADIUS + 1
		piece.needs_collision = distance <= COLLISION_RADIUS and (piece.original != null or not piece.body_modes.is_empty())
		piece.target = Layer.OFF
		if distance <= (1 if low_detail else VISIBLE_RADIUS):
			piece.target = Layer.VISIBLE
		elif piece.original and distance <= (3 if low_detail else PROXY_RADIUS):
			piece.target = Layer.PROXY
		# Never defer the current tile behind prediction, even on a teleport.
		if piece.target == Layer.VISIBLE and (actual == 0 or piece.touches_feet(focus)):
			_apply(piece)
		# 只有连续待回卸的请求保留原排队时间，真正折返时撤销，不执行旧计划。
		if (piece.target==Layer.OFF and piece.layer!=Layer.OFF) or (piece.colliding and not piece.needs_collision):
			if piece.retiring_since < 0:
				piece.retiring_since = _tick
		else:
			piece.retiring_since = -1
		if piece.target != piece.layer or piece.needs_collision != piece.colliding:
			piece.priority = distance * 2 + int(actual > distance)
			_pending.append(piece)
	_pending.sort_custom(func(a: Piece, b: Piece): return a.priority < b.priority)

func _process(_delta: float) -> void:
	if _pending.is_empty():
		return
	_tick += 1
	var budget := JOBS_PER_FRAME
	if _pending.size() > budget:
		# 首两帧先补近景；之后三项内给最早仍需回卸的块一席。
		var oldest := _tick - 2
		var retire := -1
		for i in _pending.size():
			var since := _pending[i].retiring_since
			if since >= 0 and since < oldest:
				oldest = since
				retire = i
		if retire >= 0:
			_apply(_pending.pop_at(retire))
			budget -= 1
	for _job in range(mini(budget, _pending.size())):
		_apply(_pending.pop_front())

func _apply(piece: Piece) -> void:
	piece.retiring_since = -1
	if not is_instance_valid(piece.host) or (piece.original and not is_instance_valid(piece.source)):
		return
	if piece.needs_collision != piece.colliding:
		_set_collision(piece, piece.needs_collision)
	if piece.target == piece.layer:
		return
	if piece.original:
		if piece.layer == Layer.PROXY and piece.source.mesh != piece.original:
			_warm[piece] = piece.source.mesh
			_trim_cache()
		piece.source.mesh = _proxy(piece) if piece.target == Layer.PROXY else piece.original
	piece.layer = piece.target
	piece.host.visible = piece.layer != Layer.OFF

func _trim_cache() -> void:
	var limit := WARM_LIMIT_LOW if low_detail else WARM_LIMIT
	while _warm.size() > limit:
		_warm.erase(_warm.keys()[0])
		_evictions += 1

func _set_collision(piece: Piece, enabled: bool) -> void:
	if not piece.body_modes.is_empty():
		for body in piece.body_modes:
			if is_instance_valid(body):
				body.process_mode = piece.body_modes[body] if enabled else Node.PROCESS_MODE_DISABLED
	elif enabled:
		var shape := piece.original.create_trimesh_shape()
		if not shape:
			return
		shape.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.shape = shape
		piece.generated = StaticBody3D.new()
		piece.generated.add_child(collider)
		piece.generated.transform = global_transform.affine_inverse() * piece.source.global_transform
		add_child(piece.generated)
	elif piece.generated:
		remove_child(piece.generated)
		piece.generated.queue_free()
		piece.generated = null
	piece.colliding = enabled

func _proxy(piece: Piece) -> Mesh:
	if piece.keep_original:
		return piece.original
	if _warm.has(piece):
		var cached: Mesh = _warm[piece]
		_warm.erase(piece)
		_hits += 1
		return cached
	# 仅对港区已知的无孔矩形网格做索引抽稀。其余不按包围盒补地。
	if piece.host != piece.source and piece.module.get_meta("module_id","") == "02_harbor":
		var reduced := _coast_mesh(piece.original)
		if reduced:
			_builds += 1
			return reduced
	# H04/H06 等精细收口不满足整齐网格约束。本次索引生命周期内只做一次判定。
	piece.keep_original = true
	_fallbacks += 1
	return piece.original

func _coast_mesh(mesh: Mesh) -> ArrayMesh:
	if not mesh is ArrayMesh or mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:
		return null
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if points.size()<25 or arrays[Mesh.ARRAY_INDEX]==null:
		return null
	var width := 1
	while width < points.size() and points[width].z==points[0].z:
		width += 1
	var rows := points.size() / width
	if width<5 or rows<5 or width*rows!=points.size() or arrays[Mesh.ARRAY_INDEX].size()!=6*(width-1)*(rows-1):
		return null
	for channel in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		if arrays[channel]==null or arrays[channel].size()!=points.size():
			return null
	var indices := _coast_indices(width,rows)
	var selected := {}
	for i in indices.size():
		var source := indices[i]
		if not selected.has(source):
			selected[source] = selected.size()
		indices[i] = selected[source]
	var reduced := []
	reduced.resize(Mesh.ARRAY_MAX)
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		var values: Variant = arrays[channel]
		var compact: Variant = values.slice(0,0)
		compact.resize(selected.size())
		for index in selected:
			compact[selected[index]] = values[index]
		reduced[channel] = compact
	reduced[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,reduced)
	result.surface_set_material(0,mesh.surface_get_material(0))
	return result

# 内部按原有采样列/行选点；最外一圈不抽点。以格内侧角为扇心，
# 顺时针连接两条对边，连四角也不产生零面积三角形或 T 形接缝。
func _coast_indices(width: int, rows: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var sx := clampi(width/16,2,8)
	var sz := clampi(rows/16,2,8)
	for z in range(0,rows-1,sz):
		var bottom := mini(z+sz,rows-1)
		for x in range(0,width-1,sx):
			var right := mini(x+sx,width-1)
			var a := z*width+x
			var b := z*width+right
			var c := bottom*width+x
			var d := bottom*width+right
			if x>0 and z>0 and right<width-1 and bottom<rows-1:
				indices.append_array(PackedInt32Array([a,b,c,b,d,c]))
				continue
			var pivot := (bottom if z==0 else z)*width+(right if x==0 else x)
			if z==0:
				_fan(indices,a,b,1,pivot)
			else:
				_fan(indices,d,c,-1 if bottom==rows-1 else c-d,pivot)
			if x==0:
				_fan(indices,c,a,-width,pivot)
			else:
				_fan(indices,b,d,width if right==width-1 else d-b,pivot)
	return indices

func _fan(indices: PackedInt32Array, first: int, last: int, step: int, pivot: int) -> void:
	for v in range(first,last,step):
		indices.append(v)
		indices.append(v+step)
		indices.append(pivot)

func stream_state() -> Dictionary:
	var result := {
		"center": _center, "ahead": _ahead, "pending": _pending.size(),
		"total": _pieces.size(), "collision": 0, "visible": 0, "proxy": 0,
		"warm": _warm.size(), "warm_limit": WARM_LIMIT_LOW if low_detail else WARM_LIMIT,
		"hits": _hits, "builds": _builds, "evictions": _evictions, "fallbacks": _fallbacks
	}
	for piece in _pieces:
		if piece.colliding:
			result.collision += 1
		if piece.layer == Layer.VISIBLE:
			result.visible += 1
		elif piece.layer == Layer.PROXY:
			result.proxy += 1
	return result
