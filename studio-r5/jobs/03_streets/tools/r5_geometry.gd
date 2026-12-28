extends SceneTree

## 在引擎实际生成的网格上量，不从制作代码取理想坐标。
const BASE := "res://districts/glass_tide/modules/03_streets/"
var before := OS.get_cmdline_user_args().has("before")
var failures := 0
var checks := 0
var street


func verify(ok: bool,key: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<18:
			print("FAIL: ",key)


func _initialize() -> void:
	street=load(BASE+"module.tscn").instantiate()
	root.add_child(street)
	await process_frame
	await physics_frame
	var count := 0
	for gate in get_nodes_in_group("independent_entrances"):
		var site: Node3D = gate.get_parent()
		var id: String = site.get_meta("building_id")
		_hardware(site,id)
		if id in ["H01","H02"]:
			_facade(site,id)
			_sill(site,id)
		count+=1
	verify(count==20,"all doors")
	_deck()
	if not before:
		_lids()
	print("R5_GEOMETRY_","PASS" if not failures else "FAIL"," checks=",checks," failures=",failures," before=",before)
	quit(1 if failures else 0)


func _hardware(site: Node3D,id: String) -> void:
	var mesh: ArrayMesh = site.get_node("TileEndsAndLattice").mesh
	var arrays := mesh.surface_get_arrays(0)
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var gap := INF
	var left := AABB()
	var right := AABB()
	var count := 0
	for i in p.size():
		if roundi(tags[i].x)!=18 or p[i].y>2.:
			continue
		gap=minf(gap,absf(p[i].x)-1.2)
		if p[i].x<0:
			left=AABB(p[i],Vector3.ZERO) if left==AABB() else left.expand(p[i])
		else:
			right=AABB(p[i],Vector3.ZERO) if right==AABB() else right.expand(p[i])
		count+=1
	if before:
		verify(count==0,"baseline without post rings")
		return
	verify(count>0 and gap>=0.,id+" hardware outside clear width")
	for box in [left,right]:
		verify(box.position.z<=.435 and box.position.z>=.42,id+" backplate in jamb")
		verify(box.size.x>.212 and box.size.y>.27 and box.end.z>.55,id+" closed projecting loop")
		verify(box.position.z>.08,id+" outside door sweep")
	if id in ["H01","H02"]:
		print(id," post hardware min_extra_width=%.4f m"%gap," right=",right," vertices=",count)


func _facade(site: Node3D,id: String) -> void:
	var canopy: MeshInstance3D = site.get_node("SoupAndNoren" if id=="H01" else "FishAndBaskets")
	var arrays: Array = site.get_node("BentEavesAndFrame").mesh.surface_get_arrays(0)
	var p: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var k: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var cloth: Array=canopy.mesh.surface_get_arrays(0)
	var support: PackedVector3Array=cloth[Mesh.ARRAY_VERTEX]
	var material: PackedVector2Array=cloth[Mesh.ARRAY_TEX_UV2]
	var normals: PackedVector3Array=cloth[Mesh.ARRAY_NORMAL]
	var inverted := 0
	var rim := 0.
	for i in support.size():
		if roundi(material[i].x)==(5 if before else 17) and support[i].y>2.75:
			rim=maxf(rim,support[i].z)
			if normals[i].y<-.5:
				inverted+=1
	verify(inverted>0 if before else inverted==0,id+" awning normals")
	for s: float in [-1.,1.]:
		var lamp := AABB()
		var range_u := Vector2(INF,-INF)
		for i in p.size():
			if (roundi(k[i].x)!=(6 if before else 14) or p[i].z<.92 or p[i].x*s<3.6):
				continue
			lamp=AABB(p[i],Vector3.ZERO) if lamp==AABB() else lamp.expand(p[i])
			range_u.x=minf(range_u.x,uv[i].x)
			range_u.y=maxf(range_u.y,uv[i].x)
		var lamp_center := lamp.get_center()
		var crossing := false
		for point: Variant in _hits(cloth,lamp_center+Vector3.UP*1.3,lamp_center-Vector3.UP*1.3):
			if lamp.has_point(point):
				crossing=true
		var bulb_error := INF
		for light in street._lights:
			bulb_error=minf(bulb_error,light.position.distance_to(site.transform*lamp_center))
		print(id," side=",s," lamp=",lamp," / fascia gap=%.4f"%[lamp.position.z-rim]," intersects=",crossing," source offset=%.5f"%bulb_error," flipped awning vertices=",inverted)
		verify(crossing==before,id+" canopy through bulb")
		if not before:
			verify(lamp.position.z-rim>.17 and lamp.position.y>2.56,id+" lamp clearance")
			verify(bulb_error<.003 and range_u.x==0 and range_u.y>=.999,id+" continuous silk + light position")


func _hits(arrays: Array,a: Vector3,b: Vector3) -> Array:
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var t: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var result := []
	for i in range(0,t.size(),3):
		var point = Geometry3D.segment_intersects_triangle(a,b,p[t[i]],p[t[i+1]],p[t[i+2]])
		if point!=null:
			result.append(point)
	return result


func _sill(site: Node3D,id: String) -> void:
	var arrays: Array = street._network.get_node("DoorWalk_"+id+"_Surface").mesh.surface_get_arrays(0)
	var levels := []
	for z: float in [.003,.23,.457]:
		var p := site.position+Vector3(0,0,z)
		var hits := _hits(arrays,p+Vector3.UP*.1,p-Vector3.UP*.1)
		verify(hits.size()>0,id+" no gap")
		if hits.is_empty():
			continue
		var offset: float = hits[0].y-street.floor_height(p)
		verify(absf(offset-(.025 if before else .025*z/.46))<.0001,id+" sill grade")
		levels.append(snappedf(offset,.00001))
	print(id," visual sill minus floor (m) @ z .003/.23/.457 = ",levels)


func _deck() -> void:
	var arrays: Array = street._network.get_node("MooringTimbersAndStone").mesh.surface_get_arrays(0)
	var west := INF
	for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		west=minf(west,p.x)
	var supported := 0
	for x: float in [-95.68,-92.5,-89.5,-86.5,-83.3]:
		var p := Vector3(x+.021,1.25,64.2)
		var hits := _hits(arrays,p+Vector3.UP*.13,p-Vector3.UP*.25)
		var levels := []
		for hit: Vector3 in hits:
			levels.append(snappedf(hit.y,.001))
		levels.sort()
		verify(levels.size()>=2 and is_equal_approx(levels.back(),1.25),"top of deck")
		if levels.size()>=4 and levels[0]<=1.20 and levels[-2]>=1.22:
			supported+=1
		print("beam x=",x," surfaces y=",levels)
	print("west limit=",west," seated beams=",supported)
	verify(supported==(0 if before else 5),"plank support")
	verify(west< -96. if before else west>=-96.,"visual shipping line")


func _lids() -> void:
	for key in ["Cask0","Cask1","Hoop0"]:
		var barrels: MultiMesh = street._network.get_node(key).multimesh
		var arrays: Array=barrels.mesh.surface_get_arrays(0)
		var heights := []
		for x: float in [0.,.08,.16,.22,.245,.266,.28,.295,.31,.33,.34]:
			var peak := -INF
			var p := Vector3(x,0,.011)
			for q: Vector3 in _hits(arrays,p+Vector3.UP*1.4,p+Vector3.UP*.52):
				peak=maxf(peak,q.y)
			heights.append(snappedf(peak,.0001))
		print("actual lid ",key," h=",heights," bottom=",barrels.mesh.get_aabb().position.y)
