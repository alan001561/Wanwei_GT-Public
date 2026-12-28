extends Node3D
class_name CeladonModule

const Shore := preload("shore.gd")
const Harbour := preload("harbour.gd")
const Village := preload("village.gd")
const Inlet := preload("inlet.gd")
const ENAMEL := preload("enamel.gdshader")
const ROOT := "res://districts/glass_tide/modules/05_celadon/"
const C := Shore.CENTER
const HUTS := [Vector3(-11,2.4,-57),Vector3(11,2.4,-57)]
const SHELTER := Vector3(12,2.4,-76)
const WELL := Vector3(-6,2.4,-70)
const FIRE := Vector3(6,2.4,-68)
const TREES := [Vector2(-5,-46),Vector2(-17,-40),Vector2(9,-39),Vector2(-7,-75),
	Vector2(6,-78),Vector2(21,-68),Vector2(-23,-64),Vector2(23,-52),Vector2(2,-30),
	Vector2(-22,-26),Vector2(-3,-19),Vector2(16,-25),Vector2(-28,-17),Vector2(7,-9),
	Vector2(-28,2),Vector2(23,0),Vector2(-21,11),Vector2(-37,-39),Vector2(34,-52)]

var _material := ShaderMaterial.new()
var _sand := ShaderMaterial.new()
var _foam := ShaderMaterial.new()
var _coast: Node3D
var _west: Node3D
var _bands: Array[Dictionary] = []
var _detail: Node3D
var _lights: Array[OmniLight3D] = []
var _focus := C
var _low := false
var _night := 0.0
var _anchors: Array = []
var _used := {}
var _props := {}
var _decks: Array[Dictionary] = []
var _blocks: Array[Rect2] = []
var _reefs: Array[Vector3] = []
var _body := StaticBody3D.new()
var _routes := {}

func _ready() -> void:
	_material.shader = ENAMEL
	_foam.shader = preload("tidal_lace.gdshader")
	_body.name = "PiersAndReefs"
	add_child(_body)
	_coast = Node3D.new()
	_coast.name = "CeladonInlet"
	_coast.position = C
	add_child(_coast)
	_sand.shader = ENAMEL
	_sand.set_shader_parameter("strand",true)
	_coast.add_child(Shore.make_land(_sand))
	_detail = Node3D.new()
	_detail.name = "CloseCraft"
	_coast.add_child(_detail)
	_build_piers(_coast)
	_build_village(_coast)
	_navigation()
	_load_anchors()
	set_focus(_focus)
	set_night(_night)

func set_focus(p: Vector3) -> void:
	_focus = p
	if not _coast: return
	_coast.visible = p.distance_squared_to(C) < 3050.0*3050.0
	_west.visible = p.distance_squared_to(Harbour.WEST) < 1880.0*1880.0
	var eye := Vector2(p.x,p.z)
	for band in _bands:
		var area: Rect2 = band.area
		var d := eye.distance_squared_to(eye.clamp(area.position,area.end))
		var near := 340.0 if _low else 720.0
		var close: bool = d < pow(near+(45 if band.close.visible else 0),2)
		band.close.visible = close
		band.far.visible = not close and d < (1375.0*1375.0 if _low else 2150.0*2150.0)
	if _detail:
		_detail.visible = p.distance_squared_to(C) < (170.0*170.0 if _low else 480.0*480.0)
	for lamp in _lights:
		lamp.visible = p.distance_squared_to(lamp.position) < (95.0*95.0 if _low else 260.0*260.0)

func set_night(amount: float) -> void:
	_night = clampf(amount,0,1)
	_material.set_shader_parameter("night",_night)
	_sand.set_shader_parameter("night",_night)
	for lamp in _lights:
		lamp.light_energy = lerpf(0.14,3.8,_night)

func set_low_detail(enabled: bool) -> void:
	_low = enabled
	_material.set_shader_parameter("simple",enabled)
	_sand.set_shader_parameter("simple",enabled)
	_foam.set_shader_parameter("simple",enabled)
	set_focus(_focus)

func floor_height(p: Vector3) -> float:
	var q := Vector2(p.x,p.z)
	for d in _decks:
		if d.area.has_point(q):
			return d.y
	var local := p-C
	if local.x < -256 or local.x >= 256 or local.z < -256 or local.z >= 256:
		return -INF
	return Shore.mm(local.x,local.z)*0.001

func blocked(p: Vector3) -> bool:
	var q := Vector2(p.x,p.z)
	for rect in _blocks:
		if rect.has_point(q): return true
	for reef in _reefs:
		if q.distance_squared_to(Vector2(reef.x,reef.z)) < reef.y*reef.y: return true
	return false

func anchors() -> Array:
	return _anchors.duplicate(true)

func _box(center: Vector3,size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	_body.add_child(collider)

func _deck(origin: Vector3,area: Rect2,y: float) -> void:
	var world_rect := Rect2(area.position+Vector2(origin.x,origin.z),area.size)
	_decks.append({"area":world_rect,"y":y})
	var q := world_rect.get_center()
	_box(Vector3(q.x,y-0.115,q.y),Vector3(area.size.x,0.23,area.size.y))

func _wall(p: Vector3,w: float,d: float,h: float) -> void:
	var center := C+p
	_blocks.append(Rect2(center.x-w/2,center.z-d/2,w,d))
	_box(center+Vector3.UP*h/2,Vector3(w,h,d))

func _reef(p: Vector3,r: float,h: float) -> void:
	_reefs.append(Vector3(p.x,r,p.z))
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = h+3
	var collider := CollisionShape3D.new()
	collider.position = p+Vector3.UP*(h-3)/2
	collider.shape = cyl
	_body.add_child(collider)

func _light(p: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc375")
	lamp.omni_range = 10
	lamp.position = p
	_lights.append(lamp)
	add_child(lamp)

func _build_piers(coast: Node3D) -> void:
	var pier := Harbour.new()
	pier.jetty(Harbour.PIER,true,true)
	pier.jetty(Harbour.HEAD,false,false)
	pier.moon_gate(Vector3(0,Shore.DECK,-102))
	pier.tide_staff(Vector3(2.5,0,-122.79))
	pier.skiff()
	_deck(C,Harbour.PIER,Shore.DECK)
	_deck(C,Harbour.HEAD,Shore.DECK)
	_deck(C,Rect2(-9.4,-125.6,6.8,2.6),1.54)
	for side in [-1,1]:
		_wall(Vector3(2.18*side,1.6,-102),0.74,0.74,4)
		for z in [-116,-96,-85]:
			pier.lantern(Vector3(side*2.24,2.79,z),0.68,Harbour.MINT if side>0 else Harbour.AMBER)
		var mark := Vector3(35*side,0,-149)
		pier.tower(mark,2.65,side>0)
		pier.daymark(mark,2.65,side>0,Vector3.RIGHT)
		_reef(C+mark,6,12)
		for i in range(7):
			var p := Vector3(side*(43+4*i),-0.38,-153-7*sin(i*0.9+side))
			var r := 2.5+1.45*sin(i*2.22)
			pier.mass(p,Vector3(r,1.6*r,r*0.76),Color("446270"),i+side)
			pier.surf(p+Vector3.UP*0.52,r*1.08,r,-1.5,3.6,0.5)
			_reef(C+Vector3(p.x,0,p.z),r,1.6*r)
	for i in range(9):
		pier.gull(Vector3(-19+i*3,9+sin(i*1.3),-128+6*cos(i*0.82)),1.15)
	pier.finish(coast,"OrioleGateAndBerth",_material)
	_light(C+Vector3(0,6.7,-102))
	_light(C+Vector3(-6,3.9,-121))
	var lee := Harbour.new()
	lee.jetty(Harbour.LEE,true,false)
	lee.lantern(Vector3(-1.72,2.42,-9.6),1.0,Harbour.AMBER)
	for i in range(6):
		var b := Vector3(-9-5*sin(i*0.65),0,-15+i*6)
		lee.mass(b,Vector3(5,6,5),Color("47686a"),i*0.7)
		_reef(Harbour.WEST+b,5.3,6)
	lee.lee_gauge()
	_west = lee.finish(self,"WesternLee",_material,Harbour.WEST)
	_deck(Harbour.WEST,Harbour.LEE,Shore.DECK)

func _build_village(coast: Node3D) -> void:
	var village := Village.new()
	var fine := Village.new()
	for h in HUTS:
		village.house(h,h.x>0)
		for side in [-1,1]:
			_wall(h+Vector3(side*5,0,0),0.3,8,3.9)
			_wall(h+Vector3(side*3.18,0,-4),3.64,0.29,3.9)
		_wall(h+Vector3(0,0,4),10,0.3,3.9)
		_light(C+h+Vector3(0,2.6,-2))
		_deck(C,Rect2(h.x-5,h.z-4.38,10,8.4),2.5)
	village.pavilion(SHELTER)
	for x in [-3,3]:
		for z in [-2,2]:
			_wall(SHELTER+Vector3(x,0,z),0.28,0.28,3)
	village.well(WELL)
	_wall(WELL,1.7,1.7,0.9)
	for i in range(TREES.size()):
		var t: Vector2 = TREES[i]
		var p := Vector3(t.x,Shore.height(t.x,t.y),t.y)
		village.citrus(p,i,fine)
		_wall(p,0.64,0.64,2.2)
	for i in range(31):
		var x := -44.0+sin(i*2.13)*13.0 if i%2 else 47.0+sin(i*2.13)*17.0
		var z := -68.0+i*3.7
		var p := Vector3(x,Shore.height(x,z),z)
		village.grove(p,i)
	fine.market()
	fine.firewood(FIRE)
	Inlet.build(coast,fine,_foam)
	var fire := Village.new()
	fire.flame(FIRE)
	var flames := fire.finish(coast,"Hearth",_material)
	flames.visible = false
	_props["05_celadon_campfire_01"] = flames
	village.finish(coast,"OrchardAndSaltLane",_material)
	fine.finish(_detail,"PeelAndSalt",_material)

func _navigation() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"route.json"))
	var west := PackedVector2Array()
	for item in data.points:
		west.append(Vector2(item.x,item.z))
		if item.id == data.west_end_id: break
	_routes["W0_WC"] = west
	for key in data.branches:
		var path := PackedVector2Array()
		for item in data.branches[key]:
			path.append(Vector2(item.x,item.z))
		_routes[key] = path
	for key in ["W0_WC","NW","WS","bay","lee"]:
		var path: PackedVector2Array = _routes[key]
		var strip := Node3D.new()
		strip.name = "Lights_"+key
		add_child(strip)
		var reaches := {}
		var index := 0
		for segment in range(1,path.size()):
			var a := path[segment-1]
			var b := path[segment]
			var reach := segment
			match key:
				"bay","lee","NW": reach = 1
				"WS": reach = 1 if segment<=3 else 2
				"W0_WC": reach = mini(segment,6)
			if not reaches.has(reach):
				reaches[reach] = {"origin":Vector3(a.x,0,a.y),"close":Harbour.new(),
					"far":Harbour.new(),"area":Rect2(a,Vector2.ZERO),"used":false}
			var group: Dictionary = reaches[reach]
			var origin: Vector3 = group.origin
			var guides: Harbour = group.close
			var horizon: Harbour = group.far
			group.area = group.area.expand(b)
			var side := (b-a).normalized().orthogonal()
			var count := ceili(a.distance_to(b)/415.0)
			for j in range(count):
				var center := a.lerp(b,(j+0.5)/count)
				if key == "W0_WC" and center.x < -15900: continue
				if key == "bay" and center.y > -270: continue
				if key == "lee" and segment == 1: continue
				var pair: bool = (key == "W0_WC" and (index%5 == 0 or segment==7)) or key=="bay"
				for signum in [-1,1]:
					if not pair and signum != (1 if index%2==0 else -1): continue
					var q: Vector2 = center+side*signum*(51.0+6.0*sin(index))
					if not _clear_of_routes(q,34.0): continue
					var p := Vector3(q.x,0,q.y)
					var size := 3.25 if pair else 1.88
					group.used = true
					guides.tower(p-origin,size,signum>0)
					horizon.distant_tower(p-origin,size,signum>0)
					_reef(p,2.22*size,5.4*size)
					if pair:
						var across := Vector3(side.x,0,side.y)
						guides.daymark(p-origin,size,signum>0,across)
						horizon.daymark(p-origin,size,signum>0,across)
						for bird in range(5):
							guides.gull(p-origin+Vector3(3*bird-5,18+sin(bird*1.2),-9+bird),1.8)
					if key=="W0_WC" and index%3==0:
						var spit: Vector2 = q+side*signum*23
						if _clear_of_routes(spit,52):
							var rock := Vector3(spit.x,0,spit.y)
							guides.mass(rock-origin,Vector3(21,4.2,12),Color("64928a"),index*0.7,0,13)
							horizon.mass(rock-origin,Vector3(21,4.2,12),Color("64928a"),index*0.7,0,7)
							guides.surf(rock-origin+Vector3.UP*0.13,22,13,0.3,5.6,1.4)
							_reef(rock,24,4.2)
				index += 1
		for reach in reaches:
			var group: Dictionary = reaches[reach]
			if group.used:
				_bands.append({
					"area":group.area.grow(85.0),
					"close":group.close.finish(strip,"Near%d"%reach,_material,group.origin),
					"far":group.far.finish(strip,"Far%d"%reach,_material,group.origin)
				})

# 仅供局部预演 / 外部水面显式同步。静态契约、地面采样和甲板不随视觉潮位移动。
func _preview_level(level: float) -> void:
	for mat in [_sand,_material,_foam]:
		mat.set_shader_parameter("tide_m",clampf(level,-0.45,0.45))

func _clear_of_routes(q: Vector2,margin: float) -> bool:
	if q.x < -15940 or q.x > -4208 or absf(q.y) > 3960: return false
	for path in _routes.values():
		for i in range(1,path.size()):
			var near := Geometry2D.get_closest_point_to_segment(q,path[i-1],path[i])
			if near.distance_to(q)<margin: return false
	return true

func _load_anchors() -> void:
	var records: Array = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"anchors.json"))
	for raw in records:
		var p := Vector3(raw.position[0],0,raw.position[2])
		p.y = floor_height(p)
		_anchors.append({"id":raw.id,"kind":raw.kind,"position":p})
		if raw.kind in ["shell_pickup","citrus_harvest"]:
			var item := Village.new()
			if raw.kind == "shell_pickup":
				item.shell(p-C)
			else:
				item.fruit(p-C+Vector3(0,1.76,0))
			_props[raw.id] = item.finish($CeladonInlet,raw.id,_material)

func activate_anchor(anchor_id: String) -> String:
	for record in _anchors:
		if record.id != anchor_id: continue
		if _props.has(anchor_id):
			if _used.has(anchor_id): return "营火正旺。" if record.kind=="temporary_campfire" else "已经收进竹篮了。"
			_used[anchor_id] = true
			_props[anchor_id].visible = record.kind=="temporary_campfire"
			if record.kind=="temporary_campfire":
				_light(C+FIRE+Vector3.UP)
				set_night(_night)
		match record.kind:
			"citrus_harvest": return "采得金柑，留两瓣佐饭。"
			"shell_pickup": return "拾起一枚青白扇贝。"
			"fresh_water": return "从井里打满一袋清水。"
			"rain_shelter": return "走进苫棚，等这阵雨过去。"
			"temporary_campfire": return "已点起营火，可以围炉吃饭了。"
			"boat_deck": return "靠好小艇，沿瓷门下的木桥进村。"
			"high_watch": return "循林间沙径下坡，双弧瓷门就是码头。"
			"return_beacon": return "东行时左青双灯，右橙单灯。西返时左右相反。"
	return "未找到挂点。"
