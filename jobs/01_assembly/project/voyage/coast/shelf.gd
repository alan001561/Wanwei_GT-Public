extends RefCounted
## Pure data work. The worker never touches the scene tree, rendering server or pilot.
const Chart = preload("res://voyage/soundings.gd")
const PACKAGE := "res://voyage/coast/shoals.bin"
const SAMPLES := 257 * 257

static func verified(bytes: PackedByteArray, digest: String) -> bool:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode() == digest

static func heights(c: Vector2i, digest: String) -> PackedInt32Array:
	var path := "res://" + Chart.tile_path(c)
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f and f.get_length() == SAMPLES * 4:
			var bytes := f.get_buffer(SAMPLES * 4)
			if bytes.size() == SAMPLES * 4 and verified(bytes, digest):
				return bytes.to_int32_array()
	return PackedInt32Array()

static func read_patch(entry: Dictionary) -> Dictionary:
	var f := FileAccess.open(PACKAGE, FileAccess.READ)
	if not f:
		return {}
	f.seek(int(entry.offset))
	var bytes := f.get_buffer(int(entry.size))
	if bytes.size() != int(entry.size) or not verified(bytes, entry.digest):
		return {}
	var raw := bytes.decompress(int(entry.raw), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(entry.raw) or raw.size() < 16:
		return {}
	var count := raw.decode_u32(0)
	var faces := raw.decode_u32(4)
	var join := raw.decode_u32(8)
	var rows := raw.decode_u32(12)
	var offset := 16 + 24 * count
	var end := offset + 4 * faces
	var rim := end + 12 * join
	var span := rim + 4 * 257 * 12
	if count > SAMPLES or span + 4 * rows != raw.size() or rows % 3 or join % 3 or faces % 3:
		return {}
	return {
		"points": raw.slice(16, 16 + 12 * count).to_vector3_array(),
		"normals": raw.slice(16 + 12 * count, offset).to_vector3_array(),
		"indices": raw.slice(offset, end).to_int32_array(),
		"seam": raw.slice(end, rim).to_vector3_array(),
		"border": raw.slice(rim, span).to_vector3_array(),
		"rows": raw.slice(span).to_int32_array()
	}

static func normal(i: int, x: int, z: int, h: PackedInt32Array, border: PackedVector3Array) -> Vector3:
	if x == 0:
		return border[z]
	if x == 256:
		return border[257 + z]
	if z == 0:
		return border[514 + x]
	if z == 256:
		return border[771 + x]
	return Vector3(h[i-1]-h[i+1], 2000, h[i-257]-h[i+257]).normalized()

# A few ice folds have an unusually large mixed derivative. The outer
# four edges must remain unsplit, including across a tile boundary.
const INSET := [.0625, .1875, .3125, .4375, .5, .5625, .6875, .8125, .9375]

static func fold(points: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array,
		a: int, b: int, e: int, d: int) -> void:
	var first := points.size()
	for z: float in INSET:
		for x: float in INSET:
			var j := points.size()
			points.append(points[a].lerp(points[b],x).lerp(points[d].lerp(points[e],x),z))
			normals.append(normals[a].lerp(normals[b],x).lerp(normals[d].lerp(normals[e],x),z).normalized())
			if x != INSET[0] and z != INSET[0]:
				idx.append_array(PackedInt32Array([j-10,j-9,j, j-10,j,j-1]))
	var corners := [a,b,e,d,a]
	for k in 4:
		var start: int = first + [0,8,80,72][k]
		var stride: int = [1,9,-1,-9][k]
		idx.append_array(PackedInt32Array([corners[k],corners[k+1],start+4*stride]))
		for t in 8:
			idx.append(corners[k] if t<4 else corners[k+1])
			idx.append(start+(t+1)*stride)
			idx.append(start+t*stride)

static func detail(c: Vector2i, h: PackedInt32Array, rows: PackedInt32Array,
		border: PackedVector3Array) -> Dictionary:
	var origin := (c - Vector2i(64, 64)) * 256
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var ids := PackedInt32Array()
	var indices := PackedInt32Array()
	ids.resize(SAMPLES)
	ids.fill(-1)
	for k in range(0, rows.size(), 3):
		var z := rows[k]
		var left := rows[k+1]
		var right := rows[k+2]
		for v in range(z, z+2):
			for x in range(left, right+2):
				var i := v*257+x
				if ids[i] >= 0:
					continue
				ids[i] = points.size()
				points.append(Vector3(origin.x+x, h[i]*.001, origin.y+v))
				normals.append(normal(i, x, v, h, border))
		for x in range(left, right+1):
			var i := z*257+x
			var a := ids[i]
			var b := ids[i+1]
			var d := ids[i+257]
			var e := ids[i+258]
			# At saddle points the two triangles can miss the bilinear centre.
			var mixed := absi(h[i]+h[i+258]-h[i+1]-h[i+257])
			if mixed > 160:
				fold(points,normals,indices,a,b,e,d)
			elif mixed > 40:
				var m := points.size()
				var y := (h[i]+h[i+1]+h[i+257]+h[i+258])*.00025
				points.append(Vector3(origin.x+x+.5, y, origin.y+z+.5))
				normals.append((normals[a]+normals[b]+normals[d]+normals[e]).normalized())
				indices.append_array(PackedInt32Array([a,b,m, b,e,m, e,d,m, d,a,m]))
			else:
				indices.append(a)
				indices.append(b)
				indices.append(e)
				indices.append(a)
				indices.append(e)
				indices.append(d)
	return {"points":points, "normals":normals, "indices":indices}

static func make_mesh(arrays: Dictionary, seam: PackedVector3Array) -> ArrayMesh:
	var v: PackedVector3Array = arrays.points
	var n: PackedVector3Array = arrays.normals
	var idx: PackedInt32Array = arrays.indices
	if not seam.is_empty():
		var first := v.size()
		v.append_array(seam)
		for i in seam.size():
			n.append(Vector3.UP)
			idx.append(first+i)
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = v
	surface[Mesh.ARRAY_NORMAL] = n
	surface[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return mesh

## A request owns the result until the main thread observes completion.
class Request:
	var cell: Vector2i
	var record: Dictionary
	var data: Dictionary
	var mm: PackedInt32Array
	var fine := false
	var duration := 0

static func compute(job: Request) -> void:
	var start := Time.get_ticks_usec()
	if job.fine:
		if job.mm.is_empty():
			job.mm = heights(job.cell, job.record.source)
		if not job.mm.is_empty():
			job.data = detail(job.cell, job.mm, job.record.rows, job.record.border)
	else:
		job.data = read_patch(job.record)
	job.duration = Time.get_ticks_usec()-start
