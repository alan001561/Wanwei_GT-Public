extends Node3D
## Island-local coast. The pilot and the shared water keep their own soundings.
const Shelf = preload("shelf.gd")
const Chart = preload("res://voyage/soundings.gd")
const STONE = preload("shore.gdshader")
const TEXTURES := "res://districts/glass_tide/modules/03_streets/surfaces/"
const CACHE_LIMIT := 8
const FINE_LIMIT := 5
const UPLOAD_US := 1100
const MAPS := {
	"cliff": TEXTURES+"rock_face_03/Diffuse.jpg",
	"pits": TEXTURES+"rock_pitted_mossy/Diffuse.jpg",
	"fractures": TEXTURES+"rock_face_03/nor_gl.jpg",
	"lichen": TEXTURES+"rock_pitted_mossy/nor_gl.jpg",
}

var _cells := {}
var _visible_cells: Array[Vector2i] = []
var _cache := {}
var _missing := {}
var _patches := {}
var _proxies := {}
var _wanted := {}
var _near := {}
var _jobs := {}
var _materials := {}
var _textures := {}
var _loading := {}
var _focus := Vector3.INF
var _night := 0.0
var _low := false
var _initialized := false

func _ready() -> void:
	if not _catalog():
		push_error("海岸索引与采样不符，请重新校验海图")
		return
	for region: int in [2, 6, 7, 8]:
		var mat := ShaderMaterial.new()
		mat.shader = STONE
		mat.set_shader_parameter("region", region)
		mat.set_shader_parameter("night", _night)
		mat.set_shader_parameter("low_detail", _low)
		_materials[region] = mat
	_initialized = true
	if _focus.is_finite():
		_plan()
	else:
		set_process(false)

func _catalog() -> bool:
	var f := FileAccess.open(Shelf.PACKAGE, FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii() != "COA5":
		return false
	var size := f.get_32()
	if size > 1024*1024:
		return false
	var doc: Variant = JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
	if not doc is Dictionary or not doc.get("cells") is Array:
		return false
	if doc.get("index") != FileAccess.get_sha256("res://tiles_index.json"):
		return false
	var cells := {}
	var draws: Array[Vector2i] = []
	for entry: Dictionary in doc.cells:
		var c := Vector2i(int(entry.x), int(entry.z))
		if cells.has(c) or not entry.source is String:
			return false
		cells[c] = entry
		if entry.has("offset"):
			entry.offset = int(entry.offset)+size+8
			if entry.offset+entry.size > f.get_length() or entry.raw > 8388608:
				return false
			draws.append(c)
	_cells = cells
	_visible_cells = draws
	return true

func _remember(c: Vector2i, h: PackedInt32Array) -> void:
	if h.is_empty():
		_missing[c] = true
		return
	if _cache.has(c):
		_cache.erase(c)
	elif _cache.size() >= CACHE_LIMIT:
		_cache.erase(_cache.keys()[0])
	_cache[c] = h

func _height_data(p: Vector3) -> PackedInt32Array:
	if not p.is_finite() or absf(p.x) >= 16384 or absf(p.z) >= 16384:
		return PackedInt32Array()
	var c := Chart.cell(p.x, p.z)
	if _cache.has(c):
		return _cache[c]
	if not _cells.has(c) or _missing.has(c):
		return PackedInt32Array()
	var h := Shelf.heights(c, _cells[c].source)
	_remember(c, h)
	return h

func floor_height(p: Vector3) -> float:
	var h := _height_data(p)
	if h.is_empty():
		return -INF
	var x := floori(p.x)
	var z := floori(p.z)
	var i := (x & 255) + (z & 255)*257
	return .001*lerpf(lerpf(h[i], h[i+1], p.x-x),
			lerpf(h[i+257], h[i+258], p.x-x), p.z-z)

func blocked(p: Vector3) -> bool:
	# Walk queries arrive at the proposed foot height. A boat at y=0
	# never inherits a ground slope test or a second draft rule.
	if p.y < .04:
		return false
	var h := _height_data(p)
	if h.is_empty():
		return false
	var x := floori(p.x)
	var z := floori(p.z)
	var i := (x & 255) + (z & 255)*257
	var a := lerpf(h[i], h[i+1], p.x-x)
	var b := lerpf(h[i+257], h[i+258], p.x-x)
	var dx := lerpf(h[i+1]-h[i], h[i+258]-h[i+257], p.z-z)
	return lerpf(a,b,p.z-z) < 40.0 or dx*dx + (b-a)*(b-a) > 1000000.0

func anchors() -> Array:
	return []

func set_focus(p: Vector3) -> void:
	if not p.is_finite() or (_focus.is_finite() and p.distance_squared_to(_focus) < 64.0):
		return
	_focus = p
	if _initialized:
		_plan()

func set_night(value: float) -> void:
	if is_finite(value):
		_night = clampf(value, 0, 1)
		for mat: ShaderMaterial in _materials.values():
			mat.set_shader_parameter("night", _night)

func set_low_detail(value: bool) -> void:
	if _low == value:
		return
	_low = value
	for mat: ShaderMaterial in _materials.values():
		mat.set_shader_parameter("low_detail", value)
	if _initialized and _focus.is_finite():
		_plan()

func _plan() -> void:
	var wanted := {}
	var near := {}
	var p := Vector2(_focus.x, _focus.z)
	for c in _visible_cells:
		var v := (Vector2(c)-Vector2(63.5,63.5))*256.0
		var d := ((v-p).abs()-Vector2(128,128)).max(Vector2.ZERO).length()
		if d > 1140.0 + (40.0 if _wanted.has(c) else 0.0):
			continue
		wanted[c] = d
		if d < (90.0 if _low else 172.0) + (38.0 if _near.has(c) else 0.0):
			near[c] = d
	_wanted = wanted
	_near = near
	for c: Vector2i in _patches.keys():
		var patch: Dictionary = _patches[c]
		if patch.fine and not near.has(c):
			patch.node.mesh = patch.coarse
			patch.fine = false
		if not wanted.has(c):
			patch.node.hide()
			_patches.erase(c)
	# Only the bounded set of small, already visited overview meshes survives
	# a jump. This avoids re-uploading the whole shoreline during a return.
	for c: Vector2i in wanted:
		if not _patches.has(c) and _proxies.has(c):
			_patches[c] = _proxies[c]
			_patches[c].node.show()
	if not wanted.is_empty() and _textures.is_empty() and _loading.is_empty():
		for key: String in MAPS:
			if ResourceLoader.load_threaded_request(MAPS[key], "Texture2D") == OK:
				_loading[key] = MAPS[key]
	set_process(true)
	_schedule()

func _schedule() -> void:
	while _jobs.size() < 2:
		var best := INF
		var cell := Vector2i.ZERO
		var count := 0
		for p: Dictionary in _patches.values():
			count += int(p.fine)
		for running: Shelf.Request in _jobs:
			count += int(running.fine)
		for c: Vector2i in _wanted:
			if _missing.has(c):
				continue
			var fine := _patches.has(c)
			if fine and (not _near.has(c) or _patches[c].fine or count >= FINE_LIMIT):
				continue
			var score: float = _wanted[c] + (480.0 if fine else 0.0)
			if score >= best:
				continue
			var busy := false
			for work: Shelf.Request in _jobs:
				if work.cell == c:
					busy = true
			if not busy:
				best = score
				cell = c
		if not is_finite(best):
			return
		var job := Shelf.Request.new()
		job.cell = cell
		job.fine = _patches.has(cell)
		if job.fine:
			job.record = {"rows":_patches[cell].rows, "border":_patches[cell].border,
				"source":_cells[cell].source}
			if _cache.has(cell):
				job.mm = _cache[cell]
		else:
			job.record = _cells[cell]
		_jobs[job] = WorkerThreadPool.add_task(Shelf.compute.bind(job), false, "Island coast")

func _commit(job: Shelf.Request) -> void:
	var c := job.cell
	if not _wanted.has(c) or (job.fine and (not _near.has(c) or not _patches.has(c))):
		return
	if job.data.is_empty():
		_missing[c] = true
		push_error("海岸数据无效 %s" % c)
		return
	if job.fine:
		_remember(c, job.mm)
		var patch: Dictionary = _patches[c]
		patch.node.mesh = Shelf.make_mesh(job.data, patch.seam)
		patch.fine = true
	else:
		var node := MeshInstance3D.new()
		node.name = "Shore_%03d_%03d" % [c.x,c.y]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.mesh = Shelf.make_mesh(job.data, job.data.seam)
		node.material_override = _materials[int(_cells[c].region)]
		add_child(node)
		_proxies[c] = {"node":node, "coarse":node.mesh, "fine":false, "rows":job.data.rows,
			"border":job.data.border, "seam":job.data.seam}
		_patches[c] = _proxies[c]

func _process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	for key: String in _loading.keys():
		var path: String = _loading[key]
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_loading.erase(key)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			_textures[key] = ResourceLoader.load_threaded_get(path)
			for mat: ShaderMaterial in _materials.values():
				mat.set_shader_parameter(key, _textures[key])
				mat.set_shader_parameter("textured", _textures.size()==MAPS.size())
	for job: Shelf.Request in _jobs.keys():
		var task: int = _jobs[job]
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_jobs.erase(job)
			_commit(job)
			if Time.get_ticks_usec()-start >= UPLOAD_US:
				break
	_schedule()
	if _jobs.is_empty() and _loading.is_empty():
		set_process(false)

func _exit_tree() -> void:
	for task: int in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(task)
	_jobs.clear()
	for path: String in _loading.values():
		ResourceLoader.load_threaded_get(path)
	_loading.clear()
