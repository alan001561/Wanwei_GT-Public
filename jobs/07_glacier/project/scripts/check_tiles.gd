extends SceneTree

const B = preload("res://districts/glass_tide/modules/07_glacier/basin.gd")
const SIDES := ["N","E","S","W"]
var seen := {}
var pairs := 0
var failures := 0

func sha(data: PackedByteArray) -> String:
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(data)
	return hash_ctx.finish().hex_encode()

func even(v: float) -> int:
	var base := floori(v)
	return base + (1 if v-base>0.5 or (v-base==0.5 and base%2!=0) else 0)

func crossing(id: String,offset: float,width: float,y: float) -> Dictionary:
	return {"id":id,"offset_mm":roundi(1000*offset),"width_mm":roundi(1000*width),"y_mm":roundi(1000*y)}

func edge(ix: int,iz: int,side: String,raw: PackedByteArray) -> Dictionary:
	var along_x := side in ["N","S"]
	var ex := ix+int(side=="E")
	var ez := iz+int(side=="S")
	var west := ex*256-16384
	var north := ez*256-16384
	var key := ("%s%03d_%03d" % ["H" if along_x else "V",ex,ez])
	var normals := PackedByteArray()
	var states := PackedByteArray()
	var line := PackedByteArray()
	normals.resize(257*6)
	states.resize(257*4)
	line.resize(257*4)
	for i in 257:
		var x := west+(i if along_x else 0)
		var z := north+(0 if along_x else i)
		var offset := 4*((z-iz*256+16384)*257+x-ix*256+16384)
		var mm := raw.decode_s32(offset)
		var n := B.normal_at(x,z)
		line.encode_s32(i*4,mm)
		states.encode_u32(i*4,B.state(mm*0.001,n))
		for k in 3:
			normals.encode_s16(i*6+k*2,even(n[k]*32767.0))
	var roads := []
	var waterways := []
	if along_x:
		if north==-9728 and west==0:
			roads.append(crossing("07_glacier_gallery",44,4.5,lerpf(6,7.5,22.0/28)))
			roads.append(crossing("07_glacier_return",84.1,3.1*sqrt(1.0+0.325*0.325),38.8))
		if north>=-9868:
			var left := maxf(west,B.center(north)-B.width(north))
			var right := minf(west+256,B.center(north)+B.width(north))
			if right>left:
				waterways.append(crossing("07_glacier_channel",(left+right)*0.5-west,right-left,0))
	elif west==0:
		if north==-9728:
			roads.append(crossing("07_glacier_bridge",22,5.6,8.625))
		var first := -1
		for i in 257:
			var z := north+i
			var wet := i<256 and z>=-9868 and absf(B.center(z+0.5))<B.width(z+0.5)
			if wet and first<0:
				first = i
			elif not wet and first>=0:
				waterways.append(crossing("07_glacier_channel",(first+i)*0.5,i-first,0))
				first = -1
	var result := {"edge_id":key,"order":"+X" if along_x else "+Z","normal_sha256":sha(normals),
		"material_sha256":sha(states),"roads":roads,"waterways":waterways}
	var record := [sha(line),result]
	if seen.has(key):
		pairs += 1
		if seen[key]!=record:
			printerr("seam mismatch ",key)
			failures += 1
	seen[key] = record
	return result

func _initialize() -> void:
	var source := ProjectSettings.globalize_path("res://").get_base_dir().path_join("../terrain/tiles").simplify_path()
	var update := "--refresh-source" in OS.get_cmdline_user_args()
	for iz in [25,26]:
		for ix in [63,64]:
			var tile := "x%03d_z%03d" % [ix,iz]
			var folder := source.path_join(tile)
			var origin := Vector2i(ix*256-16384,iz*256-16384)
			var raw := PackedByteArray()
			raw.resize(264196)
			for row in 257:
				for col in 257:
					raw.encode_s32((row*257+col)*4,roundi(B.ground(origin.x+col,origin.y+row)*1000))
			var edges := {}
			for side in SIDES:
				edges[side] = edge(ix,iz,side,raw)
			var data := {"version":1,"tile_id":tile,"origin_xz_m":[origin.x,origin.y],"has_ground":true,"edges":edges}
			var binary := folder.path_join("height_mm.i32")
			var meta := folder.path_join("edges.json")
			if update:
				if not FileAccess.file_exists(source.path_join("../../../../.stage-open").simplify_path()) or not FileAccess.file_exists(binary):
					printerr("Closed stage or missing source ",source)
					quit(1)
					return
				var out := FileAccess.open(binary,FileAccess.WRITE)
				out.store_buffer(raw)
				out.close()
				out = FileAccess.open(meta,FileAccess.WRITE)
				out.store_string(JSON.stringify(data,"\t")+"\n")
				out.close()
			var expected = JSON.parse_string(JSON.stringify(data))
			var stored = JSON.parse_string(FileAccess.get_file_as_string(meta))
			if raw!=FileAccess.get_file_as_bytes(binary) or expected!=stored:
				printerr("source mismatch ",tile," ",folder)
				failures += 1
	print("07_glacier tiles=4 seam_pairs=",pairs," bytes_each=264196 failures=",failures)
	quit(0 if failures==0 and pairs==4 else 1)
