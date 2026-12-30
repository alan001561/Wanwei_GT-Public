extends SceneTree

const Dockyard:=preload("res://districts/glass_tide/modules/03_streets/dockyard.gd")
const Kit:=preload("res://districts/glass_tide/modules/03_streets/joinery.gd")

class Host extends Node3D:
	var fixed := []
	var lamps := []
	var material: ShaderMaterial
	var geometry: MeshInstance3D
	func solid(_network:Node3D, label:String,t:Transform3D,dim:Vector3,deck:=false) -> void:
		fixed.append([label,str(t),str(dim),deck])
	func wall(_network:Node3D, label:String,p:Vector3,dim:Vector3) -> void:
		fixed.append([label,str(p),str(dim)])
	func add_lantern_light(p:Vector3) -> void:
		lamps.append(str(p))
	func batch(kit,parent:Node3D,label:String) -> void:
		geometry=kit.bake(parent,label,material)

func inspect_winding(obj) -> Dictionary:
	var out:={"positive":0,"negative":0,"degenerate":0,"min":1.,"max":-1.}
	for i in range(0,obj.indices.size(),3):
		var a:int=obj.indices[i]
		var b:int=obj.indices[i+1]
		var c:int=obj.indices[i+2]
		var raw:Vector3=(obj.points[b]-obj.points[a]).cross(obj.points[c]-obj.points[a])
		var smooth:Vector3=obj.normals[a]+obj.normals[b]+obj.normals[c]
		if raw.length_squared()<1.e-12 or smooth.length_squared()<1.e-12:
			out.degenerate+=1
			continue
		var agreement:=raw.normalized().dot(smooth.normalized())
		if agreement>0.:out.positive+=1
		if agreement<0.:out.negative+=1
		out.min=minf(out.min,agreement);out.max=maxf(out.max,agreement)
	return out

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var host:=Host.new()
	root.add_child(host)
	var dock:=Dockyard.new()
	host.material=Kit.finish_material()
	dock.build(host,host)
	var report:={"vertices":dock.points.size(),"triangles":int(dock.indices.size()/3.),"first_lamp":host.lamps[0],"lights":host.lamps.size(),"collision":host.fixed,"aabb":str(host.geometry.get_aabb()),"rope":false}
	var fails:=0
	if dock.indices.size()%3!=0 or dock.points.size()!=dock.normals.size() or dock.craft.size()!=dock.points.size(): fails+=1
	for i in dock.indices:
		if i<0 or i>=dock.points.size(): fails+=1
	for i in dock.points.size():
		if not dock.points[i].is_finite() or not dock.normals[i].is_finite() or not dock.uv[i].is_finite(): fails+=1
	if dock.has_method("_spare_warp"):
		var coil=Dockyard.new()
		coil.call("_spare_warp",Vector3(-94.96,1.25,67.69))
		var plain:=GDScript.new()
		var folder_src:=OS.get_environment("VISUAL_PRIVATE").replace("\\","/").get_base_dir().path_join("play/districts/glass_tide/modules/03_streets/dockyard.gd")
		plain.source_code=FileAccess.get_file_as_string(folder_src).replace('extends "joinery.gd"','extends "res://districts/glass_tide/modules/03_streets/joinery.gd"')
		if plain.reload()!=OK:quit(7);return
		var previous=plain.new()
		previous._spare_warp(Vector3(-94.96,1.25,67.69))
		var reference:=Kit.new()
		reference.quad(Vector3(-96,1.25,72),Vector3(-83,1.25,72),Vector3(-83,1.25,56),Vector3(-96,1.25,56),Color.WHITE,8,16)
		var unchanged:bool=previous.points==coil.points and previous.normals==coil.normals and previous.colors==coil.colors and previous.uv==coil.uv and previous.craft==coil.craft
		for i in range(0,coil.indices.size(),3):
			if coil.indices[i]!=previous.indices[i] or coil.indices[i+1]!=previous.indices[i+2] or coil.indices[i+2]!=previous.indices[i+1]:unchanged=false
		var before:=inspect_winding(previous)
		var after:=inspect_winding(coil)
		var deck:=inspect_winding(reference)
		if before.positive!=1500 or after.negative!=1500 or deck.negative!=2 or not unchanged:fails+=1
		report["winding"]={"before":before,"after":after,"deck":deck,"same_attributes_and_triangle_members":unchanged}
		print("WINDING ",report.winding)
		var floor_min:=INF
		var floor_max:=-INF
		var lane:=INF
		var stock_clearance:=INF
		var degenerate:=0
		for p:Vector3 in coil.points:
			floor_min=minf(floor_min,p.y-1.25)
			floor_max=maxf(floor_max,p.y-1.25)
			lane=minf(lane,p.z-67.)
			for barrel: Vector3 in [Vector3(-94.31,.77*.92*.5,69.32),Vector3(-93.50,.88*1.03*.5,69.48),Vector3(-93.95,.77*1.09*.5,68.68)]:
				stock_clearance=minf(stock_clearance,Vector2(p.x-barrel.x,p.z-barrel.z).length()-barrel.y)
		for i in range(0,coil.indices.size(),3):
			var a:Vector3=coil.points[coil.indices[i]]
			var b:Vector3=coil.points[coil.indices[i+1]]
			var c:Vector3=coil.points[coil.indices[i+2]]
			if (b-a).cross(c-a).length_squared()<1.e-12: degenerate+=1
		if absf(floor_min)>.0001 or lane<0. or stock_clearance<0. or degenerate!=0: fails+=1
		report["rope"]={"min_height":floor_min,"max_height":floor_max,"boarding_margin":lane,"cargo_clearance":stock_clearance,"triangles":int(coil.indices.size()/3.),"degenerate":degenerate}
		print("COIL ",report["rope"])
	var folder:=OS.get_environment("VISUAL_OUTPUT")
	var path:=folder.path_join("geometry-"+("after" if dock.has_method("_spare_warp") else "before")+".json")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(report,"\t"));f.close()
	else: fails+=1
	print("DOCK ","PASS" if fails==0 else "FAIL"," failures=",fails," triangles=",report.triangles," collisions=",host.fixed.size())
	host.queue_free()
	await process_frame
	quit(0 if fails==0 else 1)