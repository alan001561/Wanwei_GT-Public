extends SceneTree

const DIR := "res://districts/glass_tide/modules/02_harbor/"
const Scene = preload(DIR + "module.tscn")
const Profile = preload(DIR + "terrain_profile.gd")
var port
var cold
var out := {}
var errors: Array[String] = []
var observations: Array[String] = []
var baseline := false
var step: int
var rays := 0
var max_ray_delta := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String, regression := false) -> void:
	if not ok:
		var dest := observations if baseline and regression else errors
		if text not in dest:
			dest.append(text)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	baseline = args[0] == "baseline"
	step = int(args[1])
	out = {"phase":args[0],"step_m":step,"godot":Engine.get_version_info().string,
		"display":DisplayServer.get_name(),"sources":{}}
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".uid"):
			out.sources[file] = FileAccess.get_sha256(DIR + file)
	port = Scene.instantiate()
	cold = Scene.instantiate()
	for obj in [port,cold]:
		obj.build_runtime_mesh = false
		obj.terrain_step_m = step
		obj.set_low_detail(true)
		obj.set_night(1.0)
		obj.set_focus(Vector3(-66,2.4,64))
		obj.use_shared_ocean(true)
	port._init_materials()
	root.add_child(port)
	var shared: Variant = port._water_material.get_shader_parameter("river_only")
	out["shared_before_init"] = shared == true
	_check(shared == true,"共享海面在材质就绪前设置后丢失",true)
	port.use_shared_ocean(true)
	port._prepare_tiles()
	_meshes()
	await physics_frame
	await physics_frame
	_pads()
	_streets(args[3])
	_route()
	_navigation()
	_states()
	_turns()
	_cameras()
	cold.free()
	port.free()
	if step==8:
		_startup()
	out["ray_count"] = rays
	out["max_ray_mesh_error_m"] = max_ray_delta
	_check(rays > 200 and max_ray_delta < 0.001,"碰撞射线与查询地坪不一致")
	out["observations"] = observations
	out["errors"] = errors
	out["passed"] = errors.is_empty() and observations.is_empty()
	var f := FileAccess.open(args[2],FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify(out,"\t",true,true))
	f.close()
	print(JSON.stringify({"phase":args[0],"step":step,"errors":errors,"observations":observations,
		"mesh":out.mesh,"rays":rays,"max_ray_delta_m":max_ray_delta}))
	quit(0 if errors.is_empty() else 1)

func _ray(p: Vector3) -> float:
	var request := PhysicsRayQueryParameters3D.create(Vector3(p.x,230,p.z),Vector3(p.x,-25,p.z))
	var hit := root.get_world_3d().direct_space_state.intersect_ray(request)
	if hit.is_empty():
		_check(false,"射线未命中 "+str(p))
		return -999.0
	rays += 1
	var y: float = hit.position.y
	max_ray_delta = maxf(max_ray_delta,absf(y-port.floor_height(p)))
	return y

func _pads() -> void:
	out["pads"] = {}
	var pads: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR+"pads.json")).pads
	for pad in pads:
		var poly: PackedVector2Array = []
		for q in pad.build_polygon_xz_m:
			poly.append(Vector2(q[0],q[1]))
		var worst := 0.0
		var spot := Vector2.ZERO
		for i in 4:
			for j in 65:
				var p := poly[i].lerp(poly[(i+1)%4],float(j)/64.0)
				var v := Vector3(p.x,pad.floor_y_m,p.y)
				var dy := absf(port.floor_height(v)-v.y)
				if j%8 == 0:
					_ray(v)
				if dy > worst:
					worst = dy
					spot = p
		var door := Vector3(pad.position_xz_m[0],pad.floor_y_m,pad.position_xz_m[1])
		out.pads[pad.id] = {"door_y":_ray(door),"pad_edge_error_m":worst,"worst_xz":[spot.x,spot.y]}
		_check(absf(port.floor_height(door)-door.y)<0.001 and not port.blocked(door),pad.id+" 门槛错位")
		_check(worst<0.001,pad.id+" 地坪外沿偏差超过1毫米",true)

func _meshes() -> void:
	var seams := {}
	var metrics := {"tiles":0,"triangles":0,"seams":0,"edge_vertices":0,"wet_triangles":0,
		"dry_water_triangles":0,"water_draws":0,"shared_draws":0,"shared_faces":0,
		"max_center_error_m":0.0,"wet_missed":0,"mixed_triangles":0,
		"cold_worst_m":0.0,"cold_samples":0,"collision_delta_m":0.0,"winding_errors":0}
	for k in port._tiles.size():
		port._sample_tile(k,port._tiles)
		var t: Dictionary = port._tiles[k]
		var node: Node3D = port._build_tile(t)
		var g: Mesh = node.get_node("Ground").mesh
		var arrays := g.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var shape: ConcavePolygonShape3D = node.get_node("Collision").get_child(0).shape
		var faces := shape.get_faces()
		metrics.tiles += 1
		metrics.triangles += idx.size()/3
		_check(g.surface_get_material(0) == port._terrain_material and g.surface_get_material(0) is ShaderMaterial,"地材丢失")
		_check(faces.size()==idx.size() and verts==t.vertices and idx==t.indices,"网格数据或碰撞面数不符")
		for j in idx.size():
			var d := faces[j]-verts[idx[j]]
			if d.x!=0 or d.z!=0:
				_check(false,"碰撞顶点或剖分平面顺序不同")
			metrics.collision_delta_m = maxf(metrics.collision_delta_m,absf(d.y))
		for j in range(0,idx.size(),3):
			var a := faces[j]
			var b := faces[j+1]
			var c := faces[j+2]
			if (c-a).cross(b-a).y<=0:
				metrics.winding_errors += 1
			if j%39 == 0:
				var p := (a+b+c)/3.0
				metrics.max_center_error_m = maxf(metrics.max_center_error_m,absf(port.floor_height(p)-p.y))
				if j%273 == 0:
					var diff := absf(cold.floor_height(p)-p.y)
					metrics.cold_samples += 1
					if diff>metrics.cold_worst_m:
						metrics.cold_worst_m = diff
						metrics.cold_worst_xz = [p.x,p.z]
		_check(metrics.collision_delta_m < 0.001 and metrics.winding_errors==0,"碰撞高度或翻面异常")
		_edges(t,seams,metrics)
		if t.ix==64 and t.iz==63:
			_topology(t)
		if node.has_node("TidalWater"):
			var tide: MeshInstance3D = node.get_node("TidalWater")
			if tide.visible:
				metrics.shared_draws += 1
				metrics.shared_faces += t.wet.size()/3
			_water(t,tide.mesh,metrics)
			port.use_shared_ocean(false)
			_check(tide.visible,"独立海面恢复失败")
			port.use_shared_ocean(true)
			if not tide.visible:
				for n in t.wet:
					if t.water[n].y>=0.025:
						_check(false,"共享海面误删河道")
		if t.ix in [63,64,65] and t.iz in [63,64]:
			port.add_child(node)
		else:
			node.free()
		port._tiles[k] = {}
	port._tiles.clear()
	out["mesh"] = metrics
	_check(metrics.tiles==64 and metrics.seams==112 and seams.is_empty(),"64块共享边覆盖不完整")
	_check(metrics.max_center_error_m<0.001,"网格剖分插值错位")
	_check(metrics.cold_worst_m<0.001,"未建块时高度与三角面不一致",true)
	_check(metrics.dry_water_triangles==0,"水面含完全干燥三角形",true)
	_check(metrics.wet_missed==0,"有水三角面缺失")
	_check(metrics.shared_draws<metrics.water_draws and metrics.shared_draws>0,"共享海面仍提交全海水块",true)

func _edges(t: Dictionary, seams: Dictionary, metrics: Dictionary) -> void:
	var w: int = t.xs.size()
	var h: int = t.zs.size()
	for side in 4:
		var x: int = t.ix + int(side==1)
		var z: int = t.iz + int(side==3)
		if (x in [60,68] if side<2 else z in [60,68]):
			continue
		var key := Vector3i(x,z,int(side>=2))
		var values := []
		for j in (h if side<2 else w):
			var i: int = [j*w,j*w+w-1,j,(h-1)*w+j][side]
			values.append([t.vertices[i],t.normals[i],t.water[i],t.paving[i],t.depths[i]])
		if seams.has(key):
			_check(seams[key]==values,"地表/法线/水位/材质接缝 "+str(key))
			metrics.seams += 1
			metrics.edge_vertices += values.size()
			seams.erase(key)
		else:
			seams[key] = values

func _water(t: Dictionary, water: Mesh, metrics: Dictionary) -> void:
	var a := water.surface_get_arrays(0)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var depth: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	_check(water.surface_get_material(0)==port._water_material and depth==t.depths,"水面深度不符")
	metrics.wet_triangles += idx.size()/3
	metrics.water_draws += 1
	var seen := {}
	for i in range(0,idx.size(),3):
		seen[Vector3i(idx[i],idx[i+1],idx[i+2])] = true
		if maxf(depth[idx[i]].x,maxf(depth[idx[i+1]].x,depth[idx[i+2]].x))<=0:
			metrics.dry_water_triangles += 1
		elif minf(depth[idx[i]].x,minf(depth[idx[i+1]].x,depth[idx[i+2]].x))<=0:
			metrics.mixed_triangles += 1
	var g: PackedInt32Array = t.indices
	for i in range(0,g.size(),3):
		if maxf(depth[g[i]].x,maxf(depth[g[i+1]].x,depth[g[i+2]].x))>0:
			if not seen.has(Vector3i(g[i],g[i+1],g[i+2])):
				metrics.wet_missed += 1

func _topology(t: Dictionary) -> void:
	var used := {}
	var idx: PackedInt32Array = t.indices
	for j in range(0,idx.size(),3):
		for k in 3:
			var a := idx[j+k]
			var b := idx[j+(k+1)%3]
			var key := Vector2i(mini(a,b),maxi(a,b))
			used[key] = used.get(key,0)+1
	var boundary := 0
	for edge in used:
		if used[edge]==1:
			boundary += 1
		elif used[edge]!=2:
			_check(false,"台明三角面重复")
	_check(boundary==2*(t.xs.size()+t.zs.size()-2),"台明网格内部出现开边")
	out["court_mesh"] = {"edges":used.size(),"boundary":boundary,"extra_vertices":t.vertices.size()-t.xs.size()*t.zs.size()}

func _streets(path: String) -> void:
	if path == "-":
		out["streets"] = "未提供03只读接口"
		return
	var hashes := {}
	for file in ["buildings.json","street_module.gd","shophouse.gd","joinery.gd","dockyard.gd"]:
		hashes[file] = FileAccess.get_sha256(path.path_join(file))
	var source: Array = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("buildings.json"))).buildings
	var survey := {"inputs":hashes,"feet":0,"rim_samples":0,"inside_samples":0,"exposed_foot_ids":[],
		"interior_alerts":[],"closed_alerts":[],"sites":{}}
	for spec in source:
		var site := Transform3D(Basis(Vector3.UP,spec.yaw),Vector3(spec.position[0],spec.base_y,spec.position[1]))
		var gallery: bool = spec.id in ["H17","H18"]
		var width: float = spec.width/2.0
		var depth: float = spec.depth
		var high := -INF
		var low := INF
		var step_y := _ray(site.origin)
		var delta := -INF
		var worst := Vector3.ZERO
		var inside := -INF
		var spot := Vector3.ZERO
		for ix in 9:
			for iz in 9:
				var p := site*Vector3(lerpf(.36-width,width-.36,ix/8.0),0,lerpf(-.36,.36-depth,iz/8.0))
				var h := _ray(p)-site.origin.y
				survey.inside_samples += 1
				if h>inside:
					inside = h
					spot = p
		if inside>.001:
			if spec.entrance:
				survey.interior_alerts.append(spec.id)
			else:
				survey.closed_alerts.append(spec.id)
		for i in 4:
			for j in 33:
				var u := float(j)/32.0
				var x := lerpf(-width-.24,width+.24,u) if i<2 else (width+.24)*(2*i-5)
				var z := .27-i*(depth+.54) if i<2 else lerpf(.27,-depth-.27,u)
				var sample := _ray(site*Vector3(x,0,z))
				high = maxf(high,sample)
				low = minf(low,sample)
				survey.rim_samples += 1
		var base := -16.0 if gallery else -2.46
		var radius := .68 if gallery else .52
		var span := width-(.42 if gallery else .18)
		for x: float in ([-span,0.0,span] if gallery else [-span,span]):
			for row in 3:
				var offset := .35 if gallery else 0.0
				var z := lerpf(-offset,offset-depth,row*.5)
				var foot: Vector3 = site*Vector3(x,0,z)
				survey.feet += 1
				for j in (11 if gallery else 9):
					var q := Vector2.ZERO if j==0 else Vector2.from_angle(TAU*(j-1)/(10.0 if gallery else 8.0))*radius
					var p := foot + site.basis*Vector3(q.x,0,q.y)
					var gap := base-_ray(p)
					if gap > delta:
						delta = gap
						worst = p
		if delta>0.001:
			survey.exposed_foot_ids.append(spec.id)
		survey.sites[spec.id] = {"deck_y":site.origin.y,"door_ground_y":step_y,"ground_range":[low,high],
			"inside_over_deck_m":inside,"inside_peak_xz":[spot.x,spot.z],"open":spec.entrance,
			"ground_over_deck_m":high-site.origin.y,"bottom_y":base,"bottom_above_ground_max_m":delta,
			"worst_xz":[worst.x,worst.z]}
	out["streets"] = survey
	_check(survey.feet==366 and survey.exposed_foot_ids.is_empty(),"柱脚采样露空或清单版本已变化")
	for id in ["H01","H02","H03","H04","H05","H06"]:
		_check(survey.sites[id].inside_over_deck_m<.001,id+"主港地表侵入上层")

func _route() -> void:
	var dock := Profile.DOCK_DECK
	var nav := {"dock_bed":_ray(dock),"spawn_y":_ray(Vector3(-66,2.4,64)),
		"walk_points":0,"cold_step_error_m":0.0,"blocked":0}
	for i in range(161):
		var p := Vector3(-66-i*.1,0,85)
		var h := _ray(p)
		nav.cold_step_error_m = maxf(nav.cold_step_error_m,absf(h-cold.floor_height(p)))
		if i%10==0:
			_check(absf(h-(2.4-.016*i))<.001,"触水阶错位")
		nav.blocked += int(port.blocked(p))
	for path in [[Profile.SPAWN,Profile.FRONT_WALK[0]],Profile.FRONT_WALK,Profile.QUAY]:
		for i in range(1,path.size()):
			var start: Vector2 = path[i-1]
			var end: Vector2 = path[i]
			var n := ceili(start.distance_to(end)*4)
			for j in range(n+1):
				var q := start.lerp(end,float(j)/n)
				var p := Vector3(q.x,0,q.y)
				p.y = port.floor_height(p)
				nav.blocked += int(port.blocked(p))
				nav.walk_points += 1
	_check(nav.blocked==0 and nav.dock_bed < -3.0 and absf(nav.spawn_y-2.4)<.001,"主路阻挡或码头吃水不足")
	_check(nav.cold_step_error_m<.001,"触水阶装载前后脚高跳变",true)
	out["arrival"] = nav

func _navigation() -> void:
	var channel: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR+"waterways.json")).channels[1].points_xz_m
	var n := 0
	var minimum := INF
	for k in range(1,channel.size()):
		var a := Vector2(channel[k-1][0],channel[k-1][1])
		var b := Vector2(channel[k][0],channel[k][1])
		var side := (b-a).normalized().orthogonal()
		var length := ceili(a.distance_to(b))
		for i in range(length+1):
			var c := a.lerp(b,float(i)/length)
			for m in range(-24,25):
				var q := c+side*m
				if q.x>=-1024:
					minimum = minf(minimum,-port.floor_height(Vector3(q.x,0,q.y)))
					n+=1
	var clearance := INF
	for x in 45:
		for z in range(60,69):
			var p := Vector3(-83+x*.25,0,z)
			var y := lerpf(1.25,2.4,x/44.0)
			clearance = minf(clearance,y-.36*sqrt(1.0+pow(1.15/11,2))-_ray(p))
	out["navigation"] = {"points":n,"minimum_depth":minimum,"ramp_clearance":clearance}
	_check(n>45000 and minimum>=3 and clearance>0,"航道或靠岸坡板侵入")

func _states() -> void:
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors"]:
		_check(port.has_method(method),"缺失接口 "+method)
	_check(port.anchors().size()==9,"挂点数量")
	_check(port.floor_height(Vector3(1024,0,0)) == -INF and not port.blocked(Vector3(-1025,0,0)),"半开归属")
	port.set_low_detail(false)
	port.set_night(0.0)
	_check(is_instance_valid(port._colonies) and port._colonies.visible,"近礁没有附生物")
	port.set_low_detail(true)
	_check(not port._colonies.visible,"低档未隐藏附生物")
	var shells: Mesh = port._colonies.mesh
	_check(shells.surface_get_material(0) is ShaderMaterial,"附生物没有正式材质")
	var detail_faces: int = shells.surface_get_array_index_len(0)/3
	out["detail"] = {"colonies":port._colonies.get_meta("colonies"),"species":port._colonies.get_meta("species"),
		"faces":detail_faces,"surfaces":shells.get_surface_count()}
	_check(detail_faces<=5800 and shells.get_surface_count()==1,"附生物超预算")
	for i in 8:
		port.set_night(2.0 if i%2 else -1.0)
		port.set_low_detail(i%2==0)
		port.use_shared_ocean(i%2!=0)
		_check(port._colonies.mesh==shells and port._colonies.visible==(i%2!=0),"高低档切换丢失或重建")
		for mat in [port._terrain_material,port._water_material,shells.surface_get_material(0)]:
			_check(mat.get_shader_parameter("night")==float(i%2),"昼夜钳位错误")

func _turns() -> void:
	var track := PackedVector3Array()
	for i in range(401):
		track.append(Vector3(-66-i*.04,0,85))
	for i in range(-80,81):
		track.append(Vector3(i*.05,0,40.2-i*.0175))
		track.append(Vector3(84,0,i*.05))
	for a: Vector2 in [Vector2(214,-172),Vector2(128,-58),Vector2(198,-174),Vector2(-71,84)]:
		for u in range(1,20):
			for epsilon: float in [-.0001,0.0,.0001]:
				track.append(Vector3(a.x+u*.05,0,a.y+1.0-u*.05+epsilon))
	var y := PackedFloat64Array()
	var max_error := 0.0
	for p in track:
		y.append(port.floor_height(p))
		max_error = maxf(max_error,absf(y[-1]-cold.floor_height(p)))
		_ray(p)
	# 不接触玩家档案；释放实例，重开指定地块并在临界值反向复走。
	cold.free()
	cold = Scene.instantiate()
	cold.build_runtime_mesh = false
	cold.terrain_step_m = step
	cold.set_low_detail(true)
	cold._init_materials()
	var reject: float = cold.floor_height(Vector3(1024,0,64))
	_check(reject==-INF and is_finite(cold.floor_height(track[0])),"越界拒绝后重试异常")
	cold._prepare_tiles()
	for k in cold._tiles.size():
		var t: Dictionary = cold._tiles[k]
		if t.ix in [63,64] and t.iz in [63,64]:
			cold._sample_tile(k,cold._tiles)
			cold.add_child(cold._build_tile(cold._tiles[k]))
	cold._tiles.clear()
	var reverse_error := 0.0
	for j in range(track.size()-1,-1,-1):
		cold.set_focus(track[j])
		reverse_error = maxf(reverse_error,absf(cold.floor_height(track[j])-y[j]))
	_check(reverse_error<.00001,"重载后倒走不一致")
	_check(max_error<.0001,"对角线或跨页往返时冷查询跳高",true)
	out["turns"] = {"points_each_way":track.size(),"max_cold_m":max_error,"max_reload_m":reverse_error,
		"reloaded_tiles":cold.get_child_count(),"rejected_boundary":reject==-INF}

func _cameras() -> void:
	var views = load(get_script().resource_path.get_base_dir().path_join("views.gd"))
	var camera := Camera3D.new()
	root.add_child(camera)
	out["views"] = {}
	for key in views.VIEWS:
		var v: Array = views.VIEWS[key]
		var eye: Vector3 = v[0]
		var target: Vector3 = v[1]
		var ground := _ray(eye)
		var req := PhysicsRayQueryParameters3D.create(eye,eye.lerp(target,.91))
		var clear := root.get_world_3d().direct_space_state.intersect_ray(req).is_empty()
		for i in 4:
			views.frame(camera,port,key,float(i%2),i>=2)
			_check(camera.position==eye and (-camera.basis.z).dot(eye.direction_to(target))>.9999,"机位漂移")
		out.views[key] = {"ground_gap_m":eye.y-ground,"sight_91pct":clear,"fov":v[2]}
		_check(eye.y-ground>.3 and clear,"机位被地形遮挡："+key)
	camera.free()

func _startup() -> void:
	# 总装的调用顺序；只生成本组源件，不预载室内、街道或海洋。
	var m = Scene.instantiate()
	m.use_shared_ocean(true)
	m.set_low_detail(true)
	m.begin_terrain_sampling()
	root.add_child(m)
	var query := Vector3(-469.3333435,0,88.3333359)
	var before: float = m.floor_height(query)
	var threaded: bool = m.finish_terrain_sampling()
	var after: float = m.floor_height(query)
	var again: bool = m.finish_terrain_sampling()
	var count := 0
	for tile in m.get_children():
		if tile.has_node("TidalWater") and tile.get_node("TidalWater").visible:
			count += 1
	out["startup"] = {"worker":threaded,"tile_nodes":m.get_child_count(),"retry":again,
		"height_delta":absf(before-after),"visible_water":count}
	_check(m.get_child_count()==64 and not again,"总装采样重入")
	_check(count==out.mesh.shared_draws and absf(before-after)<.001,"加载期间的高程或海面不一致",true)
	m.free()
