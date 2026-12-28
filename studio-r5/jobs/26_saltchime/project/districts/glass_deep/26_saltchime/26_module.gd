extends Node3D
## 千灶地海 26。公开九接口均收岛内位置；演示层拥有相机、输入、角色和隔离档。

signal activity(kind: String, at: Vector3, message: String)
signal season_changed
signal gate_changed(id: String, opened: bool)
signal batch_ready(kind: String, index: int, at: Vector3)
const OWNER := "26_saltchime"
const HOME := Vector3(-8192,-228,4096)
const GATE_AXES := {"D26_27":Vector3.RIGHT,"D21_26":Vector3.FORWARD,"D26_31":Vector3.BACK}
const Salt = preload("26_salt.gd")
const Grotto = preload("26_grotto.gd")
const Surface = preload("26_surface.gd")
const OPERATIONS := {
	"draw":["draw"],"pool":["cut","pour","reverse","rake"],
	"stove":["build","cook","boil","turn","lift","relay"],"pick":["pick"],
	"pickle":["pickle"],"serve":["serve"],"story":["read"]
}
var workshop := Salt.new()
var art := Grotto.new()
var layout := {}
var open_gates := {"D26_27":false,"D21_26":false,"D26_31":false}
var seals := {}
var loaded := false
var focus := HOME
var night := 0.
var low := false
var restore_fault := ""

func _ready() -> void:
	set_notify_transform(true)
	if not layout.is_empty():
		loaded=art.resume()
		if not loaded:
			push_error(art.fault)
			return
		for id in GATE_AXES:
			seals[id].disabled=open_gates[id]
			art.switch_gate(id,open_gates[id])
		art.sync(workshop.s)
		art.stream(focus-HOME,true)
		art.tune(night,low)
		return
	if not art.load_into(self,HOME):
		push_error(art.fault)
		return
	layout = art.layout
	for id in GATE_AXES:
		var marker: Marker3D = get_node(id)
		var body := StaticBody3D.new()
		body.name = "26_归程_"+id
		body.collision_layer = 2
		body.collision_mask = 0
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(12.,7.,.14)
		collision.shape = box
		body.transform = marker.transform
		body.position += Vector3.UP*3.5-GATE_AXES[id]*10.
		add_child(body)
		body.add_child(collision)
		collision.disabled = open_gates[id]
		seals[id] = collision
		art.switch_gate(id,open_gates[id])
	loaded = true
	art.sync(workshop.s)
	art.stream(focus-HOME,true)
	art.tune(night,low)

func _notification(what: int) -> void:
	if what==NOTIFICATION_TRANSFORM_CHANGED and loaded and is_inside_tree():
		art.follow_origin()
	elif what==NOTIFICATION_PREDELETE and art:
		art.close()

func _exit_tree() -> void:
	if loaded:
		art.suspend()
	loaded = false
	request_ready()

func _process(delta: float) -> void:
	if loaded:
		art.animate(delta)
	advance_time(delta)

func advance_time(delta: float) -> void:
	if not loaded or delta<=0. or not is_finite(delta): return
	var was_hot: bool=art.season.get("steam",false)
	var old: Dictionary=art.season
	if workshop.advance(delta):
		art.sync(workshop.s)
		if was_hot and not art.season.steam and art.season.done:
			for site in layout.sites:
				if site.kind=="stove":
					batch_ready.emit("stove",workshop.s.heat,HOME+Surface.vec(site.p))
					break
		for i in 9:
			if art.season["rime%d"%i] and not old.get("rime%d"%i,false):
				batch_ready.emit("pool",i,HOME+Surface.vec(layout.pools[i].p))
		season_changed.emit()

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	if loaded:
		art.stream(p-HOME)

func set_night(amount: float) -> void:
	if not is_finite(amount):
		return
	night = clampf(amount,0.,1.)
	if loaded:
		art.tune(night,low)

func set_low_detail(enabled: bool) -> void:
	low = enabled
	if loaded:
		art.tune(night,low)

static func inside(p: Vector3) -> bool:
	return p.x >= -10240. and p.x < -6144. and p.z >= 2048. and p.z < 6144. and p.y >= -680. and p.y < -96.

func floor_height(p: Vector3) -> float:
	if not loaded or not inside(p):
		return -INF
	return HOME.y + art.terrain.height(p-HOME)

func blocked(p: Vector3) -> bool:
	if not loaded or not inside(p):
		return true
	var y := floor_height(p)
	if y == -INF or absf(p.y-y)>2.46:
		return true
	for id in open_gates:
		if not open_gates[id]:
			var mark: Marker3D = get_node(id)
			var local := mark.transform.affine_inverse()*p
			if absf(local.x)<=6.01 and local.z<=10.07 and local.z>=-.001:
				return true
	return art.terrain.obstructed(p-HOME)

func anchors() -> Array:
	var result := [{"id":OWNER+"/Spawn","kind":"spawn","position":$Spawn.position},
		{"id":OWNER+"/Return","kind":"return","position":$Return.position}]
	for id in GATE_AXES:
		var marker: Marker3D = get_node(id)
		result.append({"id":id,"kind":"gate","position":marker.position,"normal":GATE_AXES[id],"open":open_gates[id]})
	if loaded:
		for site in layout.sites:
			result.append({"id":OWNER+"/"+site.kind+"/"+str(int(site.i)),"kind":site.kind,"position":HOME+Surface.vec(site.p)})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if not open_gates.has(id) or open_gates[id] == enabled:
		return
	open_gates[id] = enabled
	if loaded:
		seals[id].disabled = enabled
		art.switch_gate(id,enabled)
		gate_changed.emit(id,enabled)

func snapshot() -> Dictionary:
	return workshop.snapshot()

func restore(state: Dictionary) -> void:
	var ok := workshop.restore(state)
	restore_fault = workshop.fault
	if ok and loaded:
		art.sync(workshop.s)
		season_changed.emit()

func nearby(p: Vector3) -> Dictionary:
	if not loaded:
		return {}
	var best := INF
	var item := {}
	for site in layout.sites:
		var distance := (p-HOME).distance_to(Surface.vec(site.p))
		if distance <= site.reach and distance < best:
			best = distance
			item = site
	var ret: float = $Return.position.distance_to(p)
	if ret <= 2.78 and ret < best:
		return {"name":"归程石","kind":"return","i":0,"p":[0.,0.,7.5]}
	for id in open_gates:
		if not open_gates[id]:
			var end: Vector3 = get_node(id).position-GATE_AXES[id]*10.
			if p.distance_to(end)<6.5:
				return {"name":"到此歇脚","kind":"gate","i":0,"id":id,"p":[end.x-HOME.x,end.y-HOME.y,end.z-HOME.z]}
	return item

func interact(p: Vector3, action: String, index: int, request: int) -> Dictionary:
	var site := nearby(p)
	if site.is_empty() or not action in OPERATIONS.get(site.kind,[]):
		return {"ok":false,"message":"走近工位再动手","serial":workshop.s.serial}
	if site.kind in ["pool","story"] and site.i != index:
		return {"ok":false,"message":"已离开这一处","serial":workshop.s.serial}
	if action == "pour":
		var offset := p-HOME-Surface.vec(layout.pools[index].p)
		var poly := PackedVector2Array()
		for t in layout.pools[index].edge:
			poly.append(Vector2(t[0],t[1])*.99)
		if Geometry2D.is_point_in_polygon(Vector2(offset.x,offset.z),poly):
			return {"ok":false,"message":"先走上池岸再倒卤","serial":workshop.s.serial}
	var result := workshop.transact(action,index,request)
	if result.ok:
		art.sync(workshop.s)
		activity.emit(action,HOME+Surface.vec(site.p),result.message)
		season_changed.emit()
	return result
