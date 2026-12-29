extends SceneTree
## Never run this against the authoring project. run.py supplies an isolated project and log path.
const SITES := {
	"02": [Vector2(0,0),1024,"Ground"],
	"06": [Vector2(-9472,-10240),256,"四块连坡"],
	"07": [Vector2(0,-9728),256,"Snowline"],
	"08": [Vector2(10496,-10496),256,"CalderaGround"],
}
const VIEWS := {
	"02_east":[Vector3(1246,89,-251),Vector3(1031,50,-347),0,false],
	"02_north":[Vector3(222,25,-1190),Vector3(149,23,-1033),0,false],
	"06_south":[Vector3(-9537,57,-9814),Vector3(-9430,12,-9934),0,false],
	"06_meadow":[Vector3(-9542,30,-9959),Vector3(-9482,18,-10006),0,false],
	"07_inlet":[Vector3(-12,6,-9344),Vector3(-14,12,-9498),0,false],
	"07_ridge":[Vector3(473,143,-9622),Vector3(270,73,-9726),0,false],
	"08_west":[Vector3(10085,40,-10580),Vector3(10257,7,-10467),0,false],
	"08_low":[Vector3(10462,5,-10140),Vector3(10538,4,-10198),1,true],
	"07_night":[Vector3(-64,30,-9347),Vector3(-19,35,-9487),2,false],
	"02_shale":[Vector3(1136,4,-327),Vector3(1124,6,-316),0,false],
	"06_foot":[Vector3(-9518,5.593,-9924),Vector3(-9494,1,-9916),0,false],
	"06_edge":[Vector3(-9518,25.3,-9980),Vector3(-9482,20,-9988),0,false],
	"07_ice":[Vector3(-46,3.171,-9452),Vector3(-32,.6,-9440),0,false],
	"08_foot":[Vector3(10498,4.312,-10180),Vector3(10519,1,-10168),0,false],
	"08_edge":[Vector3(10498,16.5,-10236),Vector3(10530,13,-10246),0,false],
}
var game
var coast
var output: String
var mode: String
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			printerr("FAIL ",msg)

func write_report(filename: String, record: Variant) -> void:
	var f := FileAccess.open(output.path_join(filename),FileAccess.WRITE)
	f.store_string(JSON.stringify(record,"\t",true,true))
	f.close()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	mode=args[0]
	output=args[1]
	if not ProjectSettings.globalize_path("res://").replace("\\","/").contains("/build/coast-r5/"):
		quit(2)
		return
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.get_node("Overlay/Chart").hide()
	if mode not in ["baseline","original"]:
		coast=game.island.get_node_or_null("Coast")
		if not coast or not coast._initialized:
			printerr("FAIL main island did not attach coast")
			quit(2)
			return
	if mode in ["baseline","validate"]:
		dump_rims()
	match mode:
		"validate":
			await validate()
		"original","stress","stream":
			await stress()
		_:
			await shots(args[2] if args.size()>2 else "")
	game.queue_free()
	await process_frame
	await process_frame
	print("COAST ", "PASS" if failures==0 else "FAIL", " ", mode, " failures=", failures)
	quit(int(failures!=0))

func dump_rims() -> void:
	var rows := {}
	for id: String in SITES:
		var def: Array=SITES[id]
		var center: Vector2=def[0]
		var limit: float=def[1]
		var data := {}
		for m: MeshInstance3D in game.island.get_module_by_id(id).find_children(def[2],"MeshInstance3D",true,false):
			var tr: Transform3D=game.island.global_transform.affine_inverse()*m.global_transform
			var arrays:=m.mesh.surface_get_arrays(0)
			var v: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			for i in v.size():
				var p:=tr*v[i]
				if maxf(absf(p.x-center.x),absf(p.z-center.y))!=limit:
					continue
				var up: Vector3=(tr.basis*n[i]).normalized()
				data[Vector2(p.x,p.z)]=[p.x,p.z,p.y,up.x,up.y,up.z]
		rows[id]=data.values()
		print("real rim ",id," vertices=",data.size())
		check(data.size()>400,id+" rim")
	write_report("rims.json",rows)

func pose(view: Array) -> void:
	var p: Vector3=view[0]
	var d: Vector3=(view[1]-p).normalized()
	game._place(p,game.VIEW,atan2(-d.x,-d.z),asin(d.y))
	game.eye.position=p
	game.eye.look_at(view[1])
	if coast:
		coast.set_focus(p)

func shots(filter: String) -> void:
	for key: String in VIEWS:
		if not filter.is_empty() and not filter.split(",").has(key):
			continue
		var view: Array=VIEWS[key]
		game.island.set_low_detail(view[3])
		game._apply_sky(view[2])
		if coast:
			coast.set_low_detail(view[3])
			coast.set_night(game.LIGHT[view[2]])
		pose(view)
		for tick in 52:
			await process_frame
		if coast:
			check(coast._patches.size() > 0 and coast._patches.size() == coast._wanted.size(),key+" coverage")
			check(coast._textures.size()==4,key+" missing textures")
			print("active ", coast._patches.size()," fine ",coast._patches.values().filter(func(k): return k.fine).size())
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.save_png(output.path_join(key+".png"))==OK,key)
		print("shot ",key," ",image.get_size())

func validate() -> void:
	var chart=load("res://voyage/soundings.gd").new()
	check(chart.load_chart(),"reference chart")
	var original: int=game.soundings.reads
	var hits := 0
	var other := 0
	var probes := 0
	var max_error := 0.0
	var sea_pass := 0
	for z in 128:
		for x in 128:
			var c:=Vector2i(x,z)
			var base: Vector3=game.island.chunk_origin(c)
			if chart.kind_at(c)!=chart.APRON:
				var q:=base+Vector3(114.2,1.4,216.9)
				check(coast.floor_height(q)==-INF and not coast.blocked(q),"outside "+str(c))
				other+=1
				continue
			hits+=1
			# Exact edges follow half-open ownership. Test both sides at a
			# representable sub-metre distance even at the negative corners.
			for side in 4:
				for k in 257:
					for inward: float in [0.,.015625,-.015625]:
						var s: float=inward if side%2==0 else 256.-inward
						var q:=base+(Vector3(s,0,k) if side<2 else Vector3(k,0,s))
						var expected: float=chart.bed(q.x,q.z) if chart.kind_at(chart.cell(q.x,q.z))==chart.APRON else -INF
						var got: float=coast.floor_height(q)
						if expected==-INF:
							check(got==-INF,"foreign edge "+str(q))
						else:
							max_error=maxf(max_error,absf(got-expected))
							check(is_finite(got) and absf(got-expected)<.00001,"height "+str(q))
						check(not coast.blocked(q),"sea conflict "+str(q))
						probes+=1
			for j in 32:
				var q:=base+Vector3(fposmod(j*132.75+15.875,256.),0,fposmod(73.5*j+10.25,256.))
				var expected: float=chart.bed(q.x,q.z)
				var got: float=coast.floor_height(q)
				max_error=maxf(max_error,absf(got-expected))
				check(absf(got-expected)<.00001,"submetre "+str(q))
				probes+=1
			check(coast._cache.size()<=8,"height cache")
	check(hits==132 and other==16252,"cell coverage")
	check(game.soundings.reads==original,"coast touched navigation")
	check(coast._visible_cells.size()==46 and coast._missing.is_empty(),"visible mask")
	check(coast.anchors().is_empty(),"anchors")
	for bad: Vector3 in [Vector3.INF,Vector3(NAN,1,1),Vector3(0,NAN,0),Vector3(-16384,0,0),Vector3(16384,0,0)]:
		check(coast.floor_height(bad)==-INF and not coast.blocked(bad),"invalid guest")
		coast.set_focus(bad)
	print("cells=",hits," outside=",other," probes=",probes," max height error=",max_error)
	for c: Vector2i in coast._cells:
		var base: Vector3=game.island.chunk_origin(c)
		var best:=Vector3.ZERO
		var lowest:=INF
		for k in [24.,232.]:
			for v in [24.,232.]:
				var q:=base+Vector3(k,0,v)
				var h: float=chart.bed(q.x,q.z)
				if h<lowest:
					lowest=h
					best=q
		if game.pilot.clear(best,0.) and not coast.blocked(best):
			sea_pass+=1
	check(sea_pass==132,"boat clear")
	check(coast.blocked(Vector3(1114,25.347,-327)),"steep ground")
	var foot:=walk_test()
	var ship:=sail_test()
	var draws:=await mesh_test()
	write_report("validation.json",{"count":hits,"non_aprons":other,"queries":probes,
		"max_error_m":max_error,"pilot_clear":sea_pass,"walk":foot,"sail":ship,
		"geometry":draws,"failures":failures})

class FootTest:
	var ground
	var island

	func floor_height(p: Vector3) -> float:
		var y: float=ground.floor_height(p)
		return y if is_finite(y) else island.floor_height(p)

	func blocked(p: Vector3) -> bool:
		if is_finite(ground.floor_height(p)):
			return ground.blocked(p)
		return island.blocked(p)

func walk_test() -> Array:
	# Reuse Harbor.walk on a detached walker. Leave the scene's Island and Pilot alone.
	var walker=game.get_script().new()
	walker.island=FootTest.new()
	walker.island.ground=coast
	walker.island.island=game.island
	walker.store=game.store
	walker.score=game.score
	walker.site=2
	var results := []
	for path: Array in [[Vector3(170,38,-1020),-1,65],[Vector3(-9518,24,-9988),1,65],
				[Vector3(-46,4,-9476),1,21],[Vector3(10498,14,-10244),1,65]]:
		walker.pos=path[0]
		walker.pos.y=walker.island.floor_height(walker.pos)
		var start: Vector3=walker.pos
		var n:=0
		var max_step:=0.
		var last: Vector3=start
		for sign_z in [1,-1]:
			for i in int(path[2])*8:
				if not walker.walk(Vector3(0,0,.125*path[1]*sign_z)):
					check(false,"walk stopped "+str(walker.pos))
					break
				max_step=maxf(max_step,absf(walker.pos.y-last.y))
				n+=1
				last=walker.pos
		check(n==path[2]*16 and start.distance_to(last)<.001,"walk return "+str(start))
		results.append({"start":str(start),"steps":n,"max_step_m":max_step,"return":str(last)})
	walker.free()
	print("walk ",results)
	return results

func sail_test() -> Array:
	var result := []
	for start: Vector3 in [Vector3(-9518,0,-9848),Vector3(-15,0,-9320),Vector3(10498,0,-10098)]:
		game._place(start,game.SAIL,0.,-.24)
		var inlet:=start.x==-15
		var stopped:=false
		var clearance:=INF
		var steps:=0
		for i in (380 if inlet else 235):
			if not game.sail(Vector2(0,1),1./60.,true):
				stopped=true
				break
			steps+=1
			clearance=minf(clearance,game.pilot.under_keel)
		var end: Vector3=game.pos
		check(stopped!=inlet and steps>90,"sail "+str(end)+" "+game.pilot.reason)
		check(not inlet or end.z < -9472,"inlet crossing")
		check(game.pilot.unknown_count==0 and clearance>=0.,"water data")
		for i in 1200:
			if game.pos.z>=start.z:
				break
			if not game.sail(Vector2(0,-1),1./60.):
				check(false,"reverse "+str(game.pos))
				break
		check(game.pos.distance_to(start)<.26,"sail return "+str(game.pos))
		result.append({"start":str(start),"end":str(end),"shallow_stop":stopped,
			"return":str(game.pos),"under_keel_m":clearance,"full_sail_steps":steps})
	print("sail ",result)
	return result

func mesh_test() -> Dictionary:
	var records := {}
	var reads: int=game.soundings.reads
	for cell: Vector2i in coast._visible_cells:
		var p: Vector3=game.island.chunk_origin(cell)+Vector3(128,5,128)
		coast.set_low_detail((cell.x%2)==0)
		coast.set_focus(p)
		var start:=Time.get_ticks_usec()
		while Time.get_ticks_usec()-start<3000000:
			await process_frame
			if coast._patches.has(cell) and coast._patches[cell].fine:
				break
		if not coast._patches.has(cell) or not coast._patches[cell].fine:
			check(false,"fine timeout "+str(cell))
			continue
		var key: String="x%03d_z%03d"%[cell.x,cell.y]
		var patch: Dictionary=coast._patches[cell]
		var data: Dictionary={}
		for kind in ["near","far"]:
			var mesh: ArrayMesh=patch.node.mesh if kind=="near" else patch.coarse
			var surface:=mesh.surface_get_arrays(0)
			var v: PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array=surface[Mesh.ARRAY_INDEX]
			var ns: PackedVector3Array=surface[Mesh.ARRAY_NORMAL]
			var joined: int=patch.seam.size()
			var worst:=0.0
			var base:=p-Vector3(128,5,128)
			for i in v.size()-joined:
				var q:=v[i]
				if q.x<base.x+256 and q.z<base.z+256:
					var y: float=coast.floor_height(q)
					worst=maxf(worst,absf(y-q.y))
			check(worst<.0001,"height drift "+key)
			var file:=FileAccess.open(output.path_join(key+"_"+kind+".tri"),FileAccess.WRITE)
			file.store_32(v.size())
			file.store_32(idx.size())
			file.store_32(joined)
			file.store_buffer(v.to_byte_array())
			file.store_buffer(ns.to_byte_array())
			file.store_buffer(idx.to_byte_array())
			file.close()
			data[kind]={"v":v.size(),"triangles":idx.size()/3,"max_vertex_error":worst}
		records[key]=data
		check(coast._cache.size()<=8 and coast._jobs.size()<=2,"memory limit")
	coast.set_focus(Vector3(0,0,4400))
	for tick in 20:
		await process_frame
	check(unloaded(),"unload")
	check(game.soundings.reads==reads,"renderer touched active navigation")
	check(records.size()==46,"emitted patches")
	print("meshes ",records.size()," pairs")
	return records

func unloaded() -> bool:
	if not coast._patches.is_empty() or coast.get_child_count()>46:
		return false
	for m: MeshInstance3D in coast.get_children():
		if m.visible:
			return false
	for patch: Dictionary in coast._proxies.values():
		if patch.fine or patch.node.mesh!=patch.coarse:
			return false
	return true

func stress() -> void:
	var jumps := ["02_east","06_south","07_inlet","08_west","07_ridge","02_north",
		"08_foot","06_meadow","07_ice","02_shale","06_foot","08_edge"]
	var frames := []
	var events := []
	var initial := {}
	var total := 0
	var max_verts := 0
	if coast:
		# Measure just the shore callback. The scene continues rendering normally.
		coast.process_mode=Node.PROCESS_MODE_DISABLED
	for i in 35:
		await process_frame
	initial=memory()
	for cycle in 3:
		for id: String in jumps:
			var row: Array=VIEWS[id]
			var from: Vector3=row[0]
			var target: Vector3=row[1]
			var settled := -1
			var first := -1
			var nearest := -1
			var coarse := -1
			var workers := 0
			var time := Time.get_ticks_usec()
			for tick in 36:
				var at:=from+Vector3(.38*tick,0,-.12*tick)
				var d: Vector3=(target-at).normalized()
				var before:=Time.get_ticks_usec()
				if mode!="stream":
					game._place(at,game.VIEW,atan2(-d.x,-d.z),asin(d.y))
					game.eye.position=at
					game.eye.look_at(target)
				var host:=Time.get_ticks_usec()-before
				var focus:=0
				var commit:=0
				var patches:=0
				var fine:=0
				if coast:
					before=Time.get_ticks_usec()
					coast.set_focus(at)
					focus=Time.get_ticks_usec()-before
					before=Time.get_ticks_usec()
					if coast.is_processing():
						coast._process(0.)
					commit=Time.get_ticks_usec()-before
					patches=coast._patches.size()
					workers=maxi(workers,coast._jobs.size())
					if patches>0 and first==-1:
						first=tick
					if coast._patches.has(game.island.chunk_for_island(at)) and nearest==-1:
						nearest=tick
					if patches==coast._wanted.size() and coarse==-1:
						coarse=tick
					if not coast.is_processing() and settled==-1:
						settled=tick
					var verts:=0
					for patch: Dictionary in coast._patches.values():
						fine+=int(patch.fine)
						verts+=patch.node.mesh.surface_get_array_len(0)
					max_verts=maxi(max_verts,verts)
					check(fine<=5 and workers<=2 and coast._cache.size()<=8,"caps")
				await process_frame
				var now:=Time.get_ticks_usec()
				frames.append([total,tick,now-time,host,focus,commit,patches,fine])
				time=now
			events.append({"view":id,"cycle":cycle,"first":first,"local":nearest,"complete":coarse,
				"settled":settled,"workers":workers,"memory":memory()})
			total+=1
		print("cycle ",cycle," gpu ",RenderingServer.get_video_adapter_name()," mem ",memory())
	if coast:
		for tick in 24:
			coast.set_focus(VIEWS[jumps[tick%jumps.size()]][0])
			coast._process(0.)
			await process_frame
		coast.set_focus(Vector3(-13000,0,-3455))
		for tick in 30:
			if coast.is_processing():
				coast._process(0.)
			await process_frame
		check(unloaded() and coast._jobs.is_empty(),"rapid stale work")
	write_report("timing.json",{"gpu":RenderingServer.get_video_adapter_name(),"window":str(root.size),
		"records":frames,"columns":["jump","frame","total_us","host_us","focus_us","coast_process_us","patches","fine"],
		"events":events,"initial":initial,"final":memory(),"max_vertices":max_verts})
	for col in [2,3,4,5]:
		var seq:=frames.map(func(f): return f[col])
		seq.sort()
		print("time us [",col,"] ",seq[seq.size()/2]," ",seq[int(.95*seq.size())]," ",seq[int(.99*seq.size())]," ",seq[-1])

func memory() -> Dictionary:
	return {"static":Performance.get_monitor(Performance.MEMORY_STATIC),
		"video":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT)}
