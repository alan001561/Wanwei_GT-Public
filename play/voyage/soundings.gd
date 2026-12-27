extends RefCounted
## 逻辑测深以米为单位，不读相机贴图。开放海面必须由海图明确声明。
const EXTENT := 16384
const SIDE := 513
const SOURCE := "res://"
const MASK := "OSACG"
const UNKNOWN := -1
const OPEN := 0
const SITE := 1
const APRON := 2
const CHANNEL := 3
const GATE := 4
const TYPES := ["open","site","apron","channel","gate"]

var mask := PackedByteArray()
var hashes := {}
var grid := PackedInt32Array()
var cache := {}
var failures := {}
var active := false
var base := SOURCE
var chart_error := ""
var reads := 0

func _bytes(rel: String, size: int) -> PackedByteArray:
	var raw := PackedByteArray()
	var path := base.path_join(rel)
	if not hashes.has(rel) or not FileAccess.file_exists(path):
		return raw
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length() != size:
		return raw
	var bytes := f.get_buffer(size)
	f.close()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	if bytes.size()!=size or ctx.finish().hex_encode()!=hashes[rel]:
		return raw
	return bytes

func _verified(rel: String, count: int) -> PackedInt32Array:
	return _bytes(rel,count*4).to_int32_array()

func load_chart(path := SOURCE) -> bool:
	active = false
	base = path
	_clear_chart()
	chart_error = "海图未就绪，请校验游戏文件"
	if not _read_chart():
		# 错误也可能发生在装入部分索引后；旧图、半张图均不可留下。
		_clear_chart()
		return false
	chart_error = ""
	active = true
	return true

func _clear_chart() -> void:
	cache.clear()
	hashes.clear()
	failures.clear()
	grid = PackedInt32Array()
	mask = PackedByteArray()

func _read_chart() -> bool:
	var file := FileAccess.open(base.path_join("ready.json"), FileAccess.READ)
	if not file:
		return false
	var info: Variant = JSON.parse_string(file.get_as_text())
	if not info is Dictionary or not info.get("files") is Array or not info.get("hydrography") is String:
		return false
	var addresses: String = info.hydrography
	if addresses.length()!=128*128:
		return false
	var index_size := 0
	for item in info.files:
		if not item is Dictionary or not item.get("path") is String or not item.get("sha256") is String:
			return false
		if hashes.has(item.path):
			return false
		hashes[item.path] = item.sha256
		if item.path=="tiles_index.json" and typeof(item.get("bytes")) in [TYPE_INT,TYPE_FLOAT]:
			index_size=int(item.bytes)
	if index_size<=0 or index_size>32*1024*1024:
		return false
	var index: Variant=JSON.parse_string(_bytes("tiles_index.json",index_size).get_string_from_utf8())
	if not index is Dictionary or not index.get("tiles") is Array or index.tiles.size()!=addresses.length():
		return false
	if not index.get("sea") is Dictionary or index.sea.get("sha256")!=hashes.get("sea_lattice.i32"):
		return false
	mask.resize(128*128)
	for i in mask.size():
		var kind := MASK.find(addresses[i])
		var record: Variant=index.tiles[i]
		if kind<0 or not record is Dictionary or record.get("source")!=TYPES[kind]:
			return false
		var cell_id := Vector2i(i%128,i>>7)
		var rel := tile_path(cell_id)
		if record.get("ix")!=cell_id.x or record.get("iz")!=cell_id.y:
			return false
		if hashes.has(rel)!=(kind!=OPEN):
			return false
		mask[i] = kind
		if kind!=OPEN and record.get("height_sha256")!=hashes[rel]:
			return false
	grid = _verified("sea_lattice.i32",SIDE*SIDE)
	return not grid.is_empty()

static func tile_path(c: Vector2i) -> String:
	return "tiles/x%03d_z%03d/height_mm.i32"%[c.x,c.y]

static func cell(x: float,z: float) -> Vector2i:
	return Vector2i(floori(x/256.0)+64,floori(z/256.0)+64)

func kind_at(c: Vector2i) -> int:
	if not active or c.x<0 or c.y<0 or c.x>=128 or c.y>=128:
		return UNKNOWN
	return mask[c.x+c.y*128]

func tile(c: Vector2i) -> PackedInt32Array:
	if cache.has(c):
		return cache[c]
	if failures.has(c) or kind_at(c)<=OPEN:
		return PackedInt32Array()
	var mm := _verified(tile_path(c),257*257)
	reads += 1
	if mm.is_empty():
		failures[c] = true
		return mm
	if cache.size()>=9:
		var far := c
		for key: Vector2i in cache:
			if key.distance_squared_to(c)>far.distance_squared_to(c):
				far = key
		cache.erase(far)
	cache[c]=mm
	return mm

func offshore(x: float,z: float) -> float:
	if not active or not is_finite(x) or not is_finite(z) or x < -EXTENT or x >= EXTENT or z < -EXTENT or z >= EXTENT:
		return NAN
	var ix := floori(x/64.0)
	var iz := floori(z/64.0)
	var p := ix+256+(iz+256)*SIDE
	var u := smoothstep(1,63,x-ix*64)
	var v := smoothstep(1,63,z-iz*64)
	return -.001*lerpf(lerpf(grid[p],grid[p+1],u),lerpf(grid[p+SIDE],grid[p+SIDE+1],u),v)

func bed(x: float,z: float) -> float:
	if not is_finite(x) or not is_finite(z):
		return NAN
	var c := cell(x,z)
	var kind := kind_at(c)
	if kind==UNKNOWN:
		return NAN
	if kind==OPEN:
		return offshore(x,z)
	var mm := tile(c)
	if mm.is_empty():
		return NAN
	var i := floori(x)
	var j := floori(z)
	var p := (i&255)+(j&255)*257
	return .001*lerpf(lerpf(mm[p],mm[p+1],x-i),lerpf(mm[p+257],mm[p+258],x-i),z-j)
