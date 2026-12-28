extends SceneTree

const Shore := preload("../districts/glass_tide/modules/05_celadon/shore.gd")
const BASE := "res://districts/glass_tide/tiles/"
const ROUTE := "res://districts/glass_tide/modules/05_celadon/route.json"
var write_source := false
var errors := 0
var bay_x := 0.0

func _initialize() -> void:
	write_source = "--regenerate" in OS.get_cmdline_user_args()
	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROUTE))
	var a: Dictionary = route.branches.bay[-2]
	var b: Dictionary = route.branches.bay[-1]
	bay_x = lerpf(a.x,b.x,(-256.0-a.z)/(b.z-a.z))
	var index := []
	for iz in range(48,80):
		for ix in range(48):
			var id := "x%03d_z%03d"%[ix,iz]
			var measured := ix in [23,24] and iz in [63,64]
			index.append({"tile_id":id,"ix":ix,"iz":iz,"content":"ground" if measured else "ocean"})
			if measured:
				tile(id,ix,iz)
	check_data(BASE+"index.json",(JSON.stringify({"version":1,"contract":"GT-1.1","tiles":index})+"\n").to_utf8_buffer())
	print("四块高程与 16 条边，海域仅索引 %d 块，差异 %d"%[index.size()-4,errors])
	quit(0 if errors==0 else 1)

func check_data(path: String,data: PackedByteArray) -> void:
	if write_source:
		var out := FileAccess.open(path,FileAccess.WRITE)
		out.store_buffer(data)
		out.close()
	if FileAccess.get_file_as_bytes(path)!=data:
		errors += 1
		push_error("采样差异 "+path)

func tile(id: String,ix: int,iz: int) -> void:
	var x := ix*256-16384
	var z := iz*256-16384
	var heights := PackedByteArray()
	heights.resize(264196)
	for j in range(257):
		for i in range(257):
			heights.encode_s32(4*(j*257+i),Shore.mm(x+10240+i,z+j))
	check_data(BASE+id+"/height_mm.i32",heights)
	var edges := {
		"N":edge(ix,iz,true),"E":edge(ix+1,iz,false),
		"S":edge(ix,iz+1,true),"W":edge(ix,iz,false)}
	var meta := {"version":1,"tile_id":id,"has_ground":true,"origin_xz_m":[x,z],"edges":edges}
	check_data(BASE+id+"/edges.json",(JSON.stringify(meta,"  ")+"\n").to_utf8_buffer())

func hash_data(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()

func nearest_even(v: float) -> int:
	var base := floori(v)
	if v-base==0.5: return base+(base&1)
	return roundi(v)

func edge(ix: int,iz: int,horizontal: bool) -> Dictionary:
	var x := ix*256-6144
	var z := iz*256-16384
	var normals := PackedByteArray()
	var states := PackedByteArray()
	normals.resize(257*6)
	states.resize(257*4)
	var roads := []
	var waterways := []
	var start := -1
	for j in range(257):
		var u := x+j if horizontal else x
		var v := z if horizontal else z+j
		var h := Shore.mm(u,v)*0.001
		var state := Shore.state(u,v,h)
		states.encode_u32(j*4,state)
		var n := Shore.normal_at(u,v)
		for k in range(3):
			normals.encode_s16(j*6+2*k,nearest_even(n[k]*32767.0))
		if state==4 and start<0: start = j
		if start>=0 and (state!=4 or j==256):
			var mid := (start+j)*0.5
			var y := Shore.mm(x+mid,z) if horizontal else Shore.mm(x,z+mid)
			if start<j:
				roads.append({"id":"05_celadon_lane","offset_mm":roundi(mid*1000),"width_mm":1000*(j-start),"y_mm":y})
			start = -1
	if horizontal and iz==63:
		var lo := maxf(0,bay_x-24-(x-10240))
		var hi := minf(256,bay_x+24-(x-10240))
		if hi>lo:
			waterways.append({"id":"05_celadon_bay","offset_mm":roundi((lo+hi)*500),"width_mm":roundi((hi-lo)*1000),"y_mm":0})
	return {"edge_id":("H" if horizontal else "V")+"%03d_%03d"%[ix,iz],
		"order":"+X" if horizontal else "+Z","material_sha256":hash_data(states),
		"normal_sha256":hash_data(normals),"roads":roads,"waterways":waterways}
