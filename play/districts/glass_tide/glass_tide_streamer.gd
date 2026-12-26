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

class Piece:
	var source: MeshInstance3D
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

func configure(root: Node3D) -> void:
	if island:
		return
	island = root
	for id in island.call("module_state").accepted:
		if id in ["13_sailing", "14_skyline"]:
			continue # Global sea and skyline manage their own LOD via set_focus.
		var module: Node = island.call("get_module_by_id", id)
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
	var host := parent if String(parent.name).begins_with("Tile_") else mesh
	var body := host.get_node_or_null("Collision") as StaticBody3D
	if body:
		_bind_body(piece, body)
	mesh.visible = false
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
		if piece.target != piece.layer or piece.needs_collision != piece.colliding:
			piece.priority = distance * 2 + int(actual > distance)
			_pending.append(piece)
	_pending.sort_custom(func(a: Piece, b: Piece): return a.priority < b.priority)

func _process(_delta: float) -> void:
	for _job in range(mini(JOBS_PER_FRAME, _pending.size())):
		_apply(_pending.pop_front())

func _apply(piece: Piece) -> void:
	if not is_instance_valid(piece.module):
		return
	if piece.needs_collision != piece.colliding:
		_set_collision(piece, piece.needs_collision)
	if piece.target == piece.layer:
		return
	piece.layer = piece.target
	if not piece.original:
		piece.module.visible = piece.layer == Layer.VISIBLE
		return
	piece.source.visible = piece.layer != Layer.OFF
	piece.source.mesh = _proxy(piece) if piece.layer == Layer.PROXY else piece.original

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
	# Downsample only a known terrain footprint. A gap in the height provider
	# means we keep the original mesh, never interpolate invented land over it.
	const CELLS := 4
	var to_mesh := piece.source.global_transform.affine_inverse() * island.global_transform
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(piece.original.surface_get_material(0))
	for z in range(CELLS + 1):
		for x in range(CELLS + 1):
			var p := piece.bounds.position + piece.bounds.size * Vector3(x, 0, z) / CELLS
			var sample := p.min(piece.bounds.end - Vector3(0.01, 0.0, 0.01))
			p.y = piece.module.call("floor_height", sample)
			if not is_finite(p.y) or p.y < -1.0e9:
				return piece.original
			surface.set_uv(Vector2(x, z) / CELLS)
			surface.add_vertex(to_mesh * p)
	for z in range(CELLS):
		for x in range(CELLS):
			var i := z * (CELLS + 1) + x
			for index in [i, i + 1, i + CELLS + 1, i + 1, i + CELLS + 2, i + CELLS + 1]:
				surface.add_index(index)
	surface.generate_normals()
	return surface.commit()

func stream_state() -> Dictionary:
	var result := {
		"center": _center, "ahead": _ahead, "pending": _pending.size(),
		"total": _pieces.size(), "collision": 0, "visible": 0, "proxy": 0
	}
	for piece in _pieces:
		if piece.colliding:
			result.collision += 1
		if piece.layer == Layer.VISIBLE:
			result.visible += 1
		elif piece.layer == Layer.PROXY:
			result.proxy += 1
	return result
