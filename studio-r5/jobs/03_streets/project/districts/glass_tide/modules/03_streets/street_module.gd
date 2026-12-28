extends Node3D
class_name GlassTideStreetModule

## 只记录岛内坐标。门锁、室内装饰归 04，地形归 02。
const MODULE_ID := "03_streets"
const BASE := "res://districts/glass_tide/modules/03_streets/"
const Kit := preload("joinery.gd")
const House := preload("shophouse.gd")
const Dockyard := preload("dockyard.gd")
const DOCK := Vector3(-96,1.25,64)
const SPAWN := Vector3(-66,2.4,64)
const GRID := 16.0
var _focus := SPAWN
var _night_amount := 0.0
var _low_detail := false
var _finish: ShaderMaterial
var _anchors: Array[Dictionary] = []
var _details: Array[MeshInstance3D] = []
var _wharf_leaves: Array[MultiMeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _floors := {}
var _walls := {}
var _street_segments: Array[Dictionary] = []
var _doors := {}
var _network: Node3D
var _damp := 0.0
var _shower := false
var _trees: Node3D


func rain(enabled: bool) -> void:
	_shower = enabled


func _process(dt: float) -> void:
	var target := 1.0 if _shower else 0.0
	if is_equal_approx(target,_damp):
		return
	_damp = lerpf(_damp,target,1-exp(-dt*(.87 if _shower else .049)))
	_finish.set_shader_parameter("rain",_damp)


func _ready() -> void:
	_finish = Kit.finish_material()
	_network = Node3D.new()
	_network.name = "StreetNetwork"
	add_child(_network)
	var district := Node3D.new()
	district.name = "Buildings"
	add_child(district)
	var shells := {}
	for shell in _read("shells").shells:
		shells[shell.building_id] = shell
	for spec in _read("buildings").buildings:
		var site := Node3D.new()
		site.name = "%s_%s" % [spec.id,spec.name]
		site.position = Vector3(spec.position[0],spec.base_y,spec.position[1])
		site.rotation.y = spec.yaw
		site.set_meta("address",spec.address)
		site.set_meta("purpose",spec.purpose)
		site.set_meta("building_id",spec.id)
		site.add_to_group("building_roots")
		district.add_child(site)
		_anchor("building_"+spec.id,"building",site.position)
		if spec.entrance:
			_doors[spec.id] = site.position
		House.new().build(self,site,spec,shells.get(spec.id,{}))
	_build_roads()
	Dockyard.new().build(self,_network)
	preload("quay_stock.gd").new().build(self,_network)
	set_night(_night_amount)
	set_low_detail(_low_detail)

func plant_after_survey(terrain: Node3D) -> void:
	if terrain and not _trees:
		_trees=preload("orchard.gd").new()
		_trees.name="盐风林"
		add_child(_trees)
		_trees.build(self,terrain)
		_trees.set_low_detail(_low_detail)


func _read(stem: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(BASE+stem+".json"))


func set_focus(p: Vector3) -> void:
	if _focus.distance_squared_to(p) < 4.0:
		return
	_focus = p
	_refresh_detail()


func set_night(amount: float) -> void:
	_night_amount = clampf(amount,0,1)
	if _finish:
		_finish.set_shader_parameter("night",_night_amount)
	for light in _lights:
		light.light_energy = 1.7*_night_amount
	_refresh_detail()


func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	if _finish:
		_finish.set_shader_parameter("lamp_fill",1. if enabled else 0.)
	if _trees:
		_trees.set_low_detail(enabled)
	for leaf in _wharf_leaves:
		leaf.visible=not enabled
	_refresh_detail()


func _refresh_detail() -> void:
	for part in _details:
		var center: Vector3 = part.get_meta("center")
		part.visible = center.distance_squared_to(_focus) < (34.0**2 if _low_detail else 105.0**2)
	for light in _lights:
		light.visible = not _low_detail and _night_amount>.02 and light.position.distance_squared_to(_focus)<48.0**2


func add_lantern_light(p: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = Color("#ffb560")
	light.omni_range = 5.2
	light.shadow_enabled = false
	add_child(light)
	_lights.append(light)


func batch(kit: Kit, parent: Node3D, label: String, detail := false) -> void:
	var part := kit.bake(parent,label,_finish)
	if detail:
		part.set_meta("center",parent.transform * part.get_aabb().get_center())
		_details.append(part)


func anchors() -> Array:
	return _anchors.duplicate(true)


func _anchor(key: String,kind: String,p: Vector3) -> void:
	_anchors.append({"id":MODULE_ID+"_"+key,"kind":kind,"position":p})


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/GRID),floori(p.z/GRID))


## 顶面中心 = t.origin。斜坡使用实长，碰撞体沿面法线下沉半厚度。
func solid(parent: Node3D,label: String,t: Transform3D,size: Vector3,walk := false) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.transform = t.translated_local(Vector3.DOWN*size.y*.5) if walk else t
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	var local := parent.transform*t
	var bounds := local*AABB(-size*.5,size)
	var first := _cell(bounds.position-Vector3.ONE*.01)
	var last := _cell(bounds.end+Vector3.ONE*.01)
	var cells := _floors if walk else _walls
	var record := {"inv":local.inverse(),"half":size*.5,"top":local.origin,"n":local.basis.y}
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			var key := Vector2i(x,z)
			if not cells.has(key):
				cells[key] = []
			cells[key].append(record)


func wall(parent: Node3D,label: String,p: Vector3,size: Vector3) -> void:
	solid(parent,label,Transform3D(Basis.IDENTITY,p),size)


func floor_height(p: Vector3) -> float:
	var best := -INF
	for f in _floors.get(_cell(p),[]):
		var n: Vector3 = f.n
		var y: float = f.top.y-(n.x*(p.x-f.top.x)+n.z*(p.z-f.top.z))/n.y
		var q: Vector3 = f.inv*Vector3(p.x,y,p.z)
		if absf(q.x)<=f.half.x+.001 and absf(q.z)<=f.half.z+.001:
			best = maxf(best,y)
	return best


func blocked(p: Vector3) -> bool:
	if _trees and _trees.blocked(p):
		return true
	for box in _walls.get(_cell(p),[]):
		var q: Vector3 = (box.inv*p).abs()
		if q.x<=box.half.x+.001 and q.y<=box.half.y+.001 and q.z<=box.half.z+.001:
			return true
	return false


func _porch(id: int) -> Vector3:
	return _doors["H%02d"%id]+Vector3.BACK*(9 if id==17 else 5)


func _build_roads() -> void:
	var west := Vector3(-55,4.2,95)
	var east := Vector3(-16,4.2,95)
	var court := Vector3(149,18.4,-51)
	var fork := Vector3(185,38,-107)
	var bypass := Vector3(148,32,-97)
	_route("Landing",[DOCK,Vector3(-83,1.25,64),Vector3(-72,2.4,64),SPAWN],8.0,true)
	_route("MainArrivalStreet",[SPAWN,_porch(1),_porch(2),Vector3(53,4.85,31),_porch(3),Vector3(90.25,7.4,11),Vector3(95,7.4,11),_porch(4),
		Vector3(146,15.2,-39),court,_porch(15),Vector3(183,31,-84),fork,_porch(6)],6.4)
	_route("LowerHarborLoop",[SPAWN,Vector3(-58,3.4,83),west,Vector3(-55,5.2,121),_porch(5),
		Vector3(-16,5.2,121),east,_porch(1)],5.2)
	_route("WarehouseLane",[east,west],4.8)
	_route("TideGallery",[west,Vector3(-108,7.6,95),Vector3(-112,8.2,111),_porch(17),_porch(18)],4.6)
	_route("NetLane",[SPAWN,Vector3(-70,2.7,40),_porch(7),_porch(8),Vector3(-97,3.8,9),_porch(9)],4.6)
	_route("WestClimbPath",[_porch(9),Vector3(-74,4,-12),_porch(10),_porch(11),_porch(12),_porch(13),
		Vector3(101,10,-19),Vector3(101,16,-54),Vector3(118,19,-56)],4.8)
	_route("LanternAlley",[_porch(7),Vector3(-48,3.2,27),Vector3(-48,3.8,3),_porch(10)],4.0)
	_route("UpperHillLoop",[_porch(4),Vector3(125,15,-39),Vector3(118,19,-56),_porch(14),Vector3(142,25,-71),bypass,Vector3(155,37,-122),
		Vector3(173,48,-150),_porch(6)],5.0)
	_route("EastClimbPath",[Vector3(183,31,-84),_porch(16),Vector3(216,36,-97),_porch(19),Vector3(257,49,-129),
		Vector3(272,54,-148),_porch(20),Vector3(256,59,-175),Vector3(233,57,-160),_porch(6)],5.4)
	_route("InnerCourtyardBridge",[bypass,Vector3(161,32,-97),fork],4.2)
	# 02 的低处驳岸和山道与 04 的室内地板并非同一层。坡脚取路基
	# 折线上的点，坡顶退到门廊外；不在同一扇门下叠两层地面。
	_route("TideSteps",[Vector3(-58,3.4,83),Vector3(-61.48,3.4,84.16),Vector3(-64,2.4,85)],3.6)
	_route("FishLanding",[Vector3(53,4.85,31),Vector3(53,4.85,26.28),Vector3(53.6,2.48,21.2)],3.8)
	_route("SugarLanding",[Vector3(95,7.4,11),Vector3(92.6,7.4,11),Vector3(92.6,7.4,6.87),Vector3(93.9,2.46,-3.52)],3.8)
	_route("TeaLanding",[Vector3(101,10,-19),Vector3(104.1,10,-20.49),Vector3(119,3.01,-27.65)],3.8)
	_route("CargoLanding",[Vector3(-55,5.2,121),Vector3(-51.18,5.2,116.33),Vector3(-49,2.94,111)],3.8)
	_route("SummitLink",[_porch(20),Vector3(284,60,-175),Vector3(322,44,-272)],4.8)
	for i in range(1,21):
		var key := "H%02d"%i
		_route("DoorWalk_"+key,[_doors[key],_porch(i)],3.7)
	_light_string(Vector3(-42,2.6,54.88),Vector3(.355,0,.935))
	_light_string(Vector3(16,3.77,37.53),Vector3(.227,0,.974))
	_light_string(court,Vector3(.9,0,.435))
	_anchor("dock","fixed_dock",DOCK)
	_anchor("spawn_plaza","stone_plaza",SPAWN)
	_anchor("route_main","street_route",_porch(2))
	_anchor("route_west_climb","climb_path",_porch(12))
	_anchor("route_east_climb","climb_path",_porch(19))
	_anchor("lower_loop","street_loop",west)
	_anchor("upper_loop","street_loop",bypass)
	_anchor("lantern_court","courtyard",court)
	_anchor("observatory_lookout","lookout",_porch(6))


func _light_string(p: Vector3,across: Vector3) -> void:
	var art := Kit.new()
	var delta := across.normalized()*3.12
	for s: float in [-1.,1.]:
		var pole := p+delta*s
		art.rod(pole-Vector3.UP*.46,pole+Vector3.UP*5.92,.141,Kit.CEDAR,Kit.WOOD,8,.089)
		art.lathe(pole,[-.16,.28,.21,.28,.38,.2,.72,.19],Kit.ROCK,Kit.SLATE,8)
		art.lathe(pole,[5.6,.13,5.83,.27,6.03,.044],Kit.GOLD,Kit.BRASS,8)
		wall(_network,"LanternPost",pole+Vector3.UP*2.88,Vector3(.35,5.8,.35))
	for i in 8:
		var a := i*.25-1
		var b := a+.25
		var q := p+delta*a+Vector3.UP*(5.06+.56*a*a)
		var r := p+delta*b+Vector3.UP*(5.06+.56*b*b)
		art.rod(q,r,.027,Kit.CORD,Kit.LINEN,5)
		if i%2==1 or i==4:
			var scale := 1.11 if i==4 else .66
			art.hang(q-Vector3.UP*.82*scale,scale)
	batch(art,_network,"LanternCrossing")


func _route(label: String,waypoints: Array,width: float,landing := false) -> void:
	# 每个分叉先铺平坪，升坡从交叉区外起步，防止斜梁切进门口。
	var path := [waypoints[0]]
	for i in range(1,waypoints.size()):
		var p: Vector3 = waypoints[i-1]
		var q: Vector3 = waypoints[i]
		if p.y!=q.y and not landing:
			var axis := Vector3(q.x-p.x,0,q.z-p.z)
			var flat := minf(5.1,minf(axis.length()*.27,(axis.length()-absf(p.y-q.y)/.49)*.5))
			if flat>.25:
				path.append(p+axis.normalized()*flat)
				path.append(q-axis.normalized()*flat)
		path.append(q)
	var stones := Kit.new()
	for i in range(1,path.size()):
		var a: Vector3 = path[i-1]
		var b: Vector3 = path[i]
		var dir := (b-a).normalized()
		var across := dir.cross(Vector3.UP).normalized()
		var t := Transform3D(Basis(dir,across.cross(dir),across),(a+b)*.5)
		_street_segments.append({"a":a,"b":b,"width":width,"name":label})
		if landing and i!=2:
			continue # 甲板与石坪的表面和碰撞统一由码头母件提供
		# 搭接两端各 1.5 cm，避免物理引擎在坡头共边处漏判。
		solid(_network,"%s_%02d"%[label,i],t,Vector3(a.distance_to(b)+.03,.36,width),true)
		var wooden := landing or label in ["TideGallery","InnerCourtyardBridge"]
		var half := across*width*.5
		var color := Color("#aa7248") if wooden else Color("#64888a")
		var style := Kit.DECK if wooden else Kit.PAVING
		# 重叠的分岔路面分层铺设，避免三条齐平的路在出生点争用深度。
		var elevation := 0.009
		if label.begins_with("DoorWalk"):
			elevation = .025
		elif label == "MainArrivalStreet":
			elevation = .019
		elif label == "LowerHarborLoop" or label == "InnerCourtyardBridge":
			elevation = .014
		var lift := Vector3.UP*elevation
		if label.begins_with("DoorWalk") and i==1:
			# 门槛起点与 04 地板平齐，至门外 46 cm 渐升到原路面的 25 mm 饰层。
			var lip := a+dir*.46+lift
			var rail := across*1.19
			stones.quad(a+rail,lip+rail,lip-rail,a-rail,Color("#955935"),Kit.SILL)
			stones.quad(a+half,lip+half,lip+rail,a+rail,Kit.ROCK,Kit.PAVING)
			stones.quad(a-rail,lip-rail,lip-half,a-half,Kit.ROCK,Kit.PAVING)
			stones.quad(lip+half,b+half+lift,b-half+lift,lip-half,color,style,width)
		else:
			stones.quad(a+half+lift,b+half+lift,b-half+lift,a-half+lift,color,style,width)
		if landing:
			# 坡底封板接侧梁；板缝按坡面法线收口，不改变物理坡度。
			var n := t.basis.y
			stones.quad(a-half-n*.33,b-half-n*.33,b+half-n*.33,a+half-n*.33,Kit.INK)
			for j in 5:
				var foot := a.lerp(b,(j+.5)/5.)
				stones.bar(foot+half-n*.4,foot-half-n*.4,.28,.21,Kit.INK)
		var high := maxf(a.y,b.y)>7.0 and a.distance_to(b)>8
		var count := ceili(a.distance_to(b)/7.)
		for sign_x: float in [-1.,1.]:
			var offset := half*sign_x
			stones.bar(a+offset-Vector3.UP*.2,b+offset-Vector3.UP*.2,.14,.35,Kit.INK if wooden else Kit.ROCK,Kit.WOOD if wooden else Kit.SLATE)
			if label.begins_with("DoorWalk"):
				continue
			if a.distance_to(b)>6 and not wooden:
				var edge := offset*.95
				stones.bar(a+edge+dir*.4,b+edge-dir*.4,.23,.061,Color("#9caa94"),Kit.SLATE)
			if high and not (label=="InnerCourtyardBridge" and i==1):
				_balustrade(stones,a+offset+dir*1.6,b+offset-dir*1.6,t.basis)
			for j in count:
				var foot := a.lerp(b,(j+.5)/count)+offset*.91
				if foot.x < -92 and absf(foot.z-64)<25.0:
					continue
				stones.rod(foot-Vector3.UP*(foot.y+2.),foot-Vector3.UP*.18,.52 if high else .34,Kit.ROCK,Kit.SLATE,6,.33 if high else .25)
				if high and sign_x>0:
					var far := foot-offset*1.82
					stones.bar(foot-Vector3.UP*.52,far-Vector3.UP*.52,.51,.45,Kit.INK)
					for k in range(1,ceili(foot.y/6.0)):
						var drop := Vector3.DOWN*(k*6.)
						stones.bar(foot+drop,far+drop,.36,.36,Kit.INK)
						stones.bar(foot+drop,far+drop+Vector3.UP*5.5,.21,.21,Kit.CEDAR)
						stones.bar(far+drop,foot+drop+Vector3.UP*5.5,.21,.21,Kit.CEDAR)
	if not stones.points.is_empty():
		batch(stones,_network,label+"_Surface")


func _balustrade(art: Kit,a: Vector3,b: Vector3,basis: Basis) -> void:
	var n := ceili(a.distance_to(b)/2.85)
	var cap := Vector3.UP*1.06
	art.bar(a+cap,b+cap,.18,.145,Kit.CEDAR)
	art.bar(a+cap*.45,b+cap*.45,.11,.11,Kit.INK)
	for j in n+1:
		var p := a.lerp(b,float(j)/n)
		art.bar(p-Vector3.UP*.1,p+cap*1.15,.17,.17,Kit.INK)
		art.rod(p+cap*1.1,p+cap*1.22,.157,Kit.GOLD,Kit.BRASS,6,.064)
	solid(_network,"HillRail",Transform3D(basis,(a+b+cap)*.5),Vector3(a.distance_to(b),1.15,.2))
