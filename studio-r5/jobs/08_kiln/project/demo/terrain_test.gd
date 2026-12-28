extends SceneTree

const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const TILES := "res://districts/glass_tide/modules/08_kiln/data/tiles/"
const STEP := 256
var roads := Ring.paths()
var shared := {}
var checked := 0
var errors := 0

func _initialize() -> void:
	var rebuild := "--rebuild" in OS.get_cmdline_user_args()
	for iz in [22,23]:
		for ix in [104,105]:
			var id := "x%03d_z%03d"%[ix,iz]
			var start := Vector2(ix-105,iz-23)*STEP
			var data := PackedByteArray()
			data.resize(264196)
			for z in 257:
				for x in 257:
					data.encode_s32(4*(z*257+x),mm(start+Vector2(x,z)))
			var edges := {}
			for face in ["N","E","S","W"]:
				var along := Vector2.RIGHT if face in ["N","S"] else Vector2.DOWN
				var o := start+Vector2(STEP if face=="E" else 0,STEP if face=="S" else 0)
				var key := ("H" if along.x else "V")+"%03d_%03d"%[105+roundi(o.x/256),23+roundi(o.y/256)]
				var e := edge(key,o,along)
				edges[face] = e
				if shared.has(key):
					checked += 1
					if shared[key]!=e: errors+=1
				shared[key] = e
			var doc := {"version":1,"tile_id":id,"has_ground":true,
				"origin_xz_m":[int(start.x+10496),int(start.y-10496)],"edges":edges}
			var bin := TILES+id+"/height_mm.i32"
			var meta := TILES+id+"/edges.json"
			if rebuild:
				var marker := ProjectSettings.globalize_path("res://../../../.stage-open").simplify_path()
				if not FileAccess.file_exists(marker):
					printerr("窗口已关闭")
					quit(2)
					return
				var file := FileAccess.open(bin,FileAccess.WRITE)
				file.store_buffer(data)
				file.close()
				file = FileAccess.open(meta,FileAccess.WRITE)
				file.store_string(JSON.stringify(doc,"  ")+"\n")
				file.close()
			if FileAccess.get_file_as_bytes(bin)!=data:
				print("height mismatch ",id)
				errors+=1
			# JSON 读回的数值统一为浮点，按解析后的树逐项比较。
			if JSON.parse_string(FileAccess.get_file_as_string(meta))!=JSON.parse_string(JSON.stringify(doc)):
				print("edge mismatch ",id)
				errors+=1
	if checked!=4: errors+=1
	print("08_kiln terrain: samples=264196 seams=",checked," failures=",errors)
	quit(1 if errors else 0)

func mm(q: Vector2) -> int:
	return roundi(1000.0*Ring.height(q))

func even(n: float) -> int:
	if absf(n-floorf(n))==0.5: return floori(n)+(floori(n)&1)
	return roundi(n)

func digest(bytes: PackedByteArray) -> String:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	return sha.finish().hex_encode()

func edge(id: String,start: Vector2,axis: Vector2) -> Dictionary:
	var normals := PackedByteArray()
	var materials := PackedByteArray()
	normals.resize(257*6)
	materials.resize(257*4)
	for i in 257:
		var p := start+i*axis
		var x := mm(p+Vector2.LEFT)-mm(p+Vector2.RIGHT)
		var z := mm(p+Vector2.UP)-mm(p+Vector2.DOWN)
		var scale := 32767.0/sqrt(x*x+4000000.0+z*z)
		materials.encode_u32(4*i,Ring.state(p))
		normals.encode_s16(6*i,even(x*scale))
		normals.encode_s16(6*i+2,even(2000*scale))
		normals.encode_s16(6*i+4,even(z*scale))
	var paths := []
	for road in roads:
		var points: PackedVector2Array = road.points
		for j in range(1,points.size()):
			var a := points[j-1]
			var b := points[j]
			var u := (a-start).cross(axis)
			var v := (b-start).cross(axis)
			if is_zero_approx(u-v): continue
			var t := u/(u-v)
			if t<0 or t>=1: continue
			var p := a.lerp(b,t)
			var offset := (p-start).dot(axis)
			if offset>=0 and offset<256:
				paths.append({"id":road.id,"offset_mm":roundi(1000*offset),"width_mm":roundi(1000*road.width),"y_mm":mm(p)})
	paths.sort_custom(func(a,b): return a.offset_mm<b.offset_mm)
	return {"edge_id":id,"order":"+X" if axis.x else "+Z","material_sha256":digest(materials),
		"normal_sha256":digest(normals),"roads":paths,"waterways":[]}
