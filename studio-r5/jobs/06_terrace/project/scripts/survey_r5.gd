extends SceneTree

const M = preload("../districts/glass_tide/modules/06_terrace/terrace_module.gd")
const Landmark = preload("../districts/glass_tide/modules/06_terrace/festival/landmark.gd")
const Plan = preload("../districts/glass_tide/modules/06_terrace/festival/plan.gd")
const UP := Vector3.UP
var scene: M
var errors := {}
var baseline := false
var bridge := PackedVector3Array()
var streams := PackedVector3Array()
var hidden_by_water := 0

func _initialize() -> void:
	baseline = OS.get_cmdline_user_args().has("baseline")
	call_deferred("_survey")

func verify(ok: bool, description: String, point = null) -> void:
	if ok:
		return
	if not errors.has(description):
		print("不符 ",description," ",point)
	errors[description] = int(errors.get(description,0))+1

func _survey() -> void:
	scene = load("res://districts/glass_tide/modules/06_terrace/module.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	_signatures()
	_seams()
	_cost()
	_measure_bridge()
	_banks()
	_coverage()
	if not baseline:
		_slope_and_shade()
		_supper()
	_street()
	if not errors.is_empty():
		print("FAILED ",errors)
		quit(1)
		return
	print("06 地表勘验结束")
	quit()

func _signatures() -> void:
	var manifest := {}
	for tile in scene._read("tile_index").tiles:
		for file in ["edges.json","height_mm.i32"]:
			var path: String = tile.tile_id+"/"+file
			manifest[path] = FileAccess.get_sha256("res://../terrain/tiles/"+path)
	for key in ["routes","waterways","anchors","tile_index"]:
		manifest[key] = FileAccess.get_sha256(M.ROOT+key+".json")
	for key in ["landmark.gd","footing.gd","plan.gd","grain.res","filigree.res","hearth.res","embers.res","vapor.res"]:
		manifest[key] = FileAccess.get_sha256(M.ROOT+"../festival/"+key)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for data in [scene.anchors(),scene.route_records(),scene.waterway_records(),scene.recovery,scene.steps.vertices,scene.barriers]:
		ctx.update(var_to_bytes(data))
	manifest["行走与接口"] = ctx.finish().hex_encode()
	for k in manifest:
		verify(manifest[k].length()==64,"缺失源件",k)
	print("行走与接口 SHA256 ",manifest["行走与接口"])
	var path := ProjectSettings.globalize_path("res://").path_join("../build/r5/original.json").simplify_path()
	if baseline and not FileAccess.file_exists(path):
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify(manifest,"\t"))
		f.close()
	verify(JSON.parse_string(FileAccess.get_file_as_string(path))==manifest,"原地形、地标或接口发生变动")

func _cost() -> void:
	for state in [[false,M.CENTER],[true,M.CENTER],[false,Vector3.ZERO]]:
		scene.set_low_detail(state[0])
		scene.set_focus(state[1])
		var triangles := 0
		var batches := 0
		for node: MeshInstance3D in scene.land.find_children("*","MeshInstance3D",true,false):
			if not node.is_visible_in_tree() or not node.mesh:
				continue
			verify(node.material_override != null,"缺专用材质",node.name)
			for i in node.mesh.get_surface_count():
				var mesh: ArrayMesh = node.mesh
				triangles += maxi(mesh.surface_get_array_index_len(i),mesh.surface_get_array_len(i))/3
				batches += 1
		print("可见结构 ",state," 面 ",triangles," 材质表面 ",batches)
	scene.set_focus(M.CENTER)

func _seams() -> void:
	var edges := {}
	var sampled := 0
	var mismatch := 0
	for tile in scene._read("tile_index").tiles:
		var path := ProjectSettings.globalize_path("res://../terrain/tiles/"+tile.tile_id+"/").simplify_path()
		var data := FileAccess.get_file_as_bytes(path.path_join("height_mm.i32"))
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("edges.json")).trim_prefix("\ufeff"))
		for edge in meta.edges.values():
			edges[edge.edge_id] = edge
		for z in 257:
			for x in 257:
				var mm := data.decode_s32((x+z*257)*4)
				var y := scene._bed(tile.origin_xz_m[0]+x-M.CENTER.x,tile.origin_xz_m[1]+z-M.CENTER.z)
				sampled += 1
				if absf(mm-1000.0*y)>0.501:
					mismatch += 1
	print("全地表公式核对 ",sampled," 点；异常 ",mismatch)
	verify(mismatch==0 and sampled==264196,"地表原公式")
	var crossings := []
	var lines := scene.route_records()+scene.waterway_records()
	lines.append({"id":"06_terrace_recovery","points":scene.recovery,"width_m":2.2})
	for line in lines:
		var field := "waterways" if line.has("levels_m") else "roads"
		for i in line.points.size()-1:
			var a: Vector3 = line.points[i]-M.CENTER
			var b: Vector3 = line.points[i+1]-M.CENTER
			for axis in [0,2]:
				if (a[axis]<0)==(b[axis]<0):
					continue
				var p := a.lerp(b,-a[axis]/(b[axis]-a[axis]))
				var along := p[2-axis]
				var key := ("V027_%03d"%(23+int(along>=0))) if axis==0 else ("H%03d_024"%(26+int(along>=0)))
				var width := float(line.width_m)
				if field=="waterways":
					var f := -a[axis]/(b[axis]-a[axis])
					width *= 1.0+0.11*lerpf(sin(i*0.17),sin((i+1)*0.17),f)
				crossings.append({"edge_id":key,"type":field,"id":line.id,
					"offset_mm":roundi(fposmod(along,256.0)*1000),"width_mm":roundi(width*1000),
					"y_mm":roundi(p.y*1000),"original_edge_entries":edges[key][field].size()})
	verify(not crossings.is_empty(),"未找到穿缝")
	var out := FileAccess.open(ProjectSettings.globalize_path("res://../build/r5/crossings.json").simplify_path(),FileAccess.WRITE)
	out.store_string(JSON.stringify(crossings,"\t"))
	out.close()
	print("运行中心线穿缝 ",crossings.size()," 处；仅另记，不改原摘要")

# 只对实际提交的三角形求垂线交点，桥下不拿桥面减常数替代横梁。
func _over(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var s := b-a
	var t := c-a
	var r := p-a
	var det := s.x*t.z-s.z*t.x
	if absf(det)<0.000001:
		return INF
	var u := (r.x*t.z-r.z*t.x)/det
	var v := (s.x*r.z-s.z*r.x)/det
	if u < -0.00001 or v < -0.00001 or u+v>1.00001:
		return INF
	return a.y+u*s.y+v*t.y

func _clearance(p: Vector3) -> float:
	var ceiling := INF
	for i in range(0,bridge.size(),3):
		var y := _over(p,bridge[i],bridge[i+1],bridge[i+2])
		if y > p.y+0.01:
			ceiling = minf(ceiling,y)
	return ceiling-p.y

func _measure_bridge() -> void:
	var sheet := (scene.land.get_node("分水渠") as MeshInstance3D).mesh.get_faces()
	for i in range(0,sheet.size(),3):
		if absf(sheet[i].x)<12 and absf(sheet[i].z-4)<7:
			streams.append_array(sheet.slice(i,i+3))
	var rendered := scene.land.get_node("竹木与石岸") as MeshInstance3D
	var geo := rendered.mesh.get_faces()
	for i in range(0,geo.size(),3):
		var q := geo[i]
		if absf(q.x)<14 and absf(q.z-4)<5 and q.y>30.0:
			bridge.append_array(geo.slice(i,i+3))
	var foot := INF
	var wet := INF
	var foot_count := 0
	var wet_count := 0
	for line in [scene.recovery,scene.streams[0].points]:
		var on_water: bool = line==scene.streams[0].points
		for i in line.size()-1:
			var p: Vector3 = line[i]-M.CENTER
			var q: Vector3 = line[i+1]-M.CENTER
			if absf(p.z-4)>5 or absf(p.x)>12:
				continue
			var side := (q-p).cross(UP).normalized()
			for step in 20:
				for k in range(-5,6):
					var loc := p.lerp(q,step/20.0)+side*k*(0.30 if on_water else 0.15)
					if absf(loc.z-4)>2.19:
						continue
					if not on_water:
						var g := loc+M.CENTER
						var ray := PhysicsRayQueryParameters3D.create(g+UP,g-UP)
						var hit := root.world_3d.direct_space_state.intersect_ray(ray)
						verify(not hit.is_empty(),"桥下溪径无落脚",g)
						loc.y = hit.position.y
					else:
						var surface := INF
						for j in range(0,streams.size(),3):
							surface = minf(surface,_over(loc,streams[j],streams[j+1],streams[j+2]))
						verify(is_finite(surface),"中心水带断开",loc)
						loc.y = surface
					var gap := _clearance(loc)
					verify(is_finite(gap) and gap>2.4,"桥下实隙",loc)
					if on_water:
						wet = minf(wet,gap)
						wet_count += 1
					else:
						foot = minf(foot,gap)
						foot_count += 1
	verify(foot_count>500 and wet_count>500,"穿桥采样不足")
	print("实梁净空：溪径 ±0.75 m = %.3f m / %d；水面中心带 ±1.50 m = %.3f m / %d" % [foot,foot_count,wet,wet_count])

func _banks() -> void:
	var lip := {}
	var covered := {}
	for row in scene.fields:
		for p in [row[0],row[-1]]:
			lip[p] = true
	var geo := scene.forms.vertices
	for i in range(0,geo.size(),3):
		for j in 3:
			var a := geo[i+j]
			var b := geo[i+(j+1)%3]
			if lip.has(a) and absf(b.y-a.y-0.025)<0.001 and absf(a.x-b.x-a.z+b.z)<0.001:
				covered[a] = true
			if lip.has(b) and absf(a.y-b.y-0.025)<0.001 and absf(a.x-b.x-a.z+b.z)<0.001:
				covered[b] = true
	print("端面共边 ",covered.size(),"/",lip.size())
	if not baseline:
		verify(covered.size()==42,"未封闭田梢")

func _coverage() -> void:
	var v := scene.water.vertices
	var uv := scene.water.uv
	var restarts := 0
	var joins := 0
	for j in range(6,v.size()-5,6):
		if v[j]==v[j-5] and v[j+5]==v[j-4]:
			joins += 1
			if uv[j]!=uv[j-5] or uv[j+5]!=uv[j-4]:
				restarts += 1
	print("邻接水段纹理重置 ",restarts,"/",joins,"；水面三角 ",v.size()/3)
	if not baseline:
		verify(joins>600 and restarts==0,"水纹沿程断点")
	for path in [scene.routes[0].points,scene.routes[1].points,scene.recovery]:
		var wet := 0
		var deepest := 0.0
		for p in path:
			var q: Vector3 = p-M.CENTER
			for j in range(0,v.size(),3):
				if q.distance_squared_to(v[j])>100:
					continue
				var level := _over(q,v[j],v[j+1],v[j+2])
				if is_finite(level) and level>q.y:
					wet += 1
					deepest = maxf(deepest,level-q.y)
					break
		print("水面覆盖路点 ",wet," 最大水高差 %.3f m"%deepest)
		hidden_by_water += wet

func _street() -> void:
	var festival := Landmark.new()
	root.add_child(festival)
	festival.set_focus(Plan.ORIGIN)
	verify(festival._detail.mesh!=null and festival._detail.visible,"百味蒸街近景")
	festival.set_low_detail(true)
	festival.set_night(1.0)
	festival.set_focus(Vector3.ZERO)
	festival.set_focus(Plan.ORIGIN)
	verify(not festival._detail.visible and festival._court.visible,"百味蒸街低配")
	print("原有独立地标：百味蒸街，登街坐标 ",Plan.ORIGIN+Plan.ENTRY)
	festival.free()

func _slope_and_shade() -> void:
	var checks := 0
	var min_water := INF
	var gap_at := Vector3.ZERO
	var v := scene.water.vertices
	var uv := scene.water.uv
	for i in range(0,v.size(),3):
		for p in [v[i],v[i+1],v[i+2],(v[i]+v[i+1]+v[i+2])/3.0]:
			var gap: float = p.y-scene._bed(p.x,p.z)
			if gap<min_water:
				min_water = gap
				gap_at = p
			checks += 1
		if uv[i].y>=0:
			verify(uv[i].x<uv[i+1].x and v[i].y>=v[i+1].y,"沿程米数或水面倒坡",v[i])
	print("全渠与泉池水土抽验 ",checks," 最小水土高差 %.4f m "%min_water,gap_at)
	verify(min_water>0.0,"坡土冒出水面",gap_at)
	var first_mask: Texture2D = scene.paints[0].get_shader_parameter("grove")
	for mat in scene.paints:
		verify(mat.get_shader_parameter("grove")==first_mask,"道路与地表竹影不共源")
	var roots := 0
	for layer in [scene.leaves,scene.canopy]:
		for i in range(0,layer.uv.size(),6):
			verify(layer.uv[i]==Vector2.ZERO and layer.uv[i+3]==Vector2.ZERO and
				layer.uv[i+2]==Vector2.RIGHT and layer.uv[i+4]==Vector2.RIGHT,"竹叶根或叶尖接缝")
			roots += 1
	var covered := 0
	var peak := 0
	var peak_pos := Vector3.ZERO
	for path in scene.routes:
		for p in path.points:
			var q: Vector3 = p-M.CENTER
			var weight := scene.shade[(floori(q.z)+256)*512+floori(q.x)+256]
			if weight>12:
				covered += 1
			if weight>peak:
				peak = weight
				peak_pos = p
	verify(roots>1000 and covered>5 and peak>80,"路中无有效竹影")
	print("竹叶根尖配对 ",roots," 路中投影采样 ",covered," 最深 ",peak," @ ",peak_pos)

func _supper() -> void:
	var seat := scene.supper_at+M.CENTER
	scene.set_focus(seat)
	verify(scene.meal!=null and scene.meal.visible,"近席未加载")
	var meal_faces := scene.meal.mesh.get_faces()
	var foot := INF
	for p in meal_faces:
		foot = minf(foot,p.y-scene.floor_height(p+M.CENTER))
	verify(absf(foot)<0.005,"托盘离地",foot)
	print("茶寮留饭 ",seat," 近景新增三角 ",meal_faces.size()/3," 表面 1 接地差 %.4f m"%foot)
	scene.set_low_detail(true)
	verify(not scene.meal.visible,"低配仍绘制餐具")
	scene.set_low_detail(false)
	scene.set_focus(Vector3.ZERO)
	verify(scene.meal==null,"远距未释放")
	scene.set_focus(seat)
	verify(scene.meal.visible,"回茶寮没有重建餐具")
	for mark in scene.anchors():
		if mark.kind=="pier":
			var p: Vector3 = mark.position
			verify(not scene.blocked(p+UP*0.8) and absf(scene.floor_height(p)-p.y)<0.01,"返舟台脚下",p)
			print("返舟台岛内 ",p," 总装世界 ",p+Vector3(28672,-0.15,8192))
