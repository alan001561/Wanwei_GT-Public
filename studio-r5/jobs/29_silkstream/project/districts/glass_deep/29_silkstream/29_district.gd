extends Node3D
## 入口坐标均为岛内米。宿主的外层平移只在 to_global 用于材质摄像机测试。

signal feedback(note: String,cue: String)
signal travel_end(id: String)
signal ordered(stage: String)
signal returned

const M = preload("29_mesh.gd")
const Ways = preload("29_waterway.gd")
const Dye = preload("29_finishes.gd")
const Trade = preload("29_weaver.gd")
const Falls = preload("29_springyard.gd")
const Reaches = preload("29_reaches.gd")
const Houses = preload("29_houses.gd")
const Mill = preload("29_mill.gd")
const OWNER := "29_silkstream"
const OWNER_KEY := "29_silkstream/"
const CONTRACT := "GT-D1.0"
const O := Ways.O
const STATIONS := {
	"spring":[Vector3(-2.577,0,-7.7), "泉麻篓", "fiber", 2.13],
	"dye":[Vector3(10.07,0,-6), "染泉堂", "bath", 2.48],
	"reel":[Vector3(-1.621,0,-17), "水轮绞架", "reel", 2.37],
	"loom":[Vector3(10.02,0,-21), "听梭坊", "loom", 2.56],
	"hall":[Vector3(7.59,0,-36), "合席廊", "rack", 2.62],
	"inn":[Vector3(7.59,0,13.8), "暖食轩", "rack", 2.62],
	"market":[Vector3(-24.63,0,-10.8), "风秤铺", "rack", 2.62],
	"ferry":[Vector3(-24.63,0,-34), "归舟舍", "rack", 2.62],
	"return":[Vector3(0,0,8), "泉埠归灯", "return", 2.25]
}

var roads := Ways.new()
var finishes := Dye.new()
var work := Trade.new()
var reaches := Reaches.new()
var street := Houses.new()
var mill := Mill.new()
var yard := Falls.new()
var site: Node3D
var focus := O
var lens := O+Vector3(0,2.1,4)
var elapsed := 0.0
var wind := 0.62
var wind_bias := 0.0
var night := 0.0
var low := false
var archive_issue := ""
var initialized := false
var automatic_clock := true
var near_center := true
var status_revision := -1
var cues := {}
var place_list := []
var letter_index := {}
var cue_hz := 0.0
var pending_open := {}
var cached_night := -1.0

func _ready() -> void:
	if initialized:
		return
	site = M.group(self,"泉埠岛内小坐标",O)
	reaches.setup(site,roads,finishes)
	yard.make(site,finishes,roads)
	street.make(site,finishes,roads)
	mill.make(site,finishes,roads)
	_colliders()
	_cues()
	initialized = true
	for id in pending_open:
		reaches.unlock(id,pending_open[id])
	pending_open.clear()
	_apply_grade()
	set_focus(focus)
	_update_goods(true)
	tick(0.0)

func _colliders() -> void:
	var group := StaticBody3D.new()
	group.name = "29_实物碰撞"
	group.collision_layer = 1
	group.collision_mask = 0
	site.add_child(group)
	var i := 0
	for box in roads.barriers:
		var shape := BoxShape3D.new()
		shape.size = box.half*2.0
		var col := CollisionShape3D.new()
		col.name = "29_%03d_%s"%[i,box.tag]
		col.transform = Transform3D(box.inv.transposed(),box.center)
		col.shape = shape
		group.add_child(col)
		i+=1

func _cues() -> void:
	place_list.append({"id":OWNER_KEY+"spawn","position":$Spawn.position,"kind":"spawn"})
	for key in STATIONS:
		var a: Array = STATIONS[key]
		var at: Vector3 = O + a[0]
		_register(key,a[1],at,a[2],a[3])
	for id in Ways.SIDES:
		var g: Array = Ways.SIDES[id]
		place_list.append({"id":id,"position":get_node(id).position,"kind":"gate","normal":g[1]})
		var stop: Vector3 = O+g[0]-g[1]*11.96
		_register("end_"+id,g[3],stop,"terminus",3.65)
	for letter in street.letters:
		letter_index[letter.key] = letter
		_register(letter.key,letter.title,O+letter.at,"story",1.886)
	var vistas := [
		["lotus","倒悬莲泉",Vector3(-0.6,0,-51.43)],
		["bridge","飞梭梁",Vector3(-63,0,0)],
		["under","水脚巷",Vector3(-63,-9,0)],
		["silks","西滩晒绫",Vector3(-19.534,0,-21.53)]
	]
	for v in vistas:
		place_list.append({"id":OWNER_KEY+v[0],"position":O+v[2],"kind":"view","title":v[1]})

func _register(key: String,title: String,at: Vector3,kind: String,radius: float) -> void:
	var id := OWNER_KEY+key
	cues[key] = {"key":key,"id":id,"title":title,"position":at,"kind":kind,"radius":radius}
	place_list.append({"id":id,"position":at,"kind":kind,"title":title})
	if key!="return":
		var mark := Marker3D.new()
		mark.name = "29_"+key
		mark.position = at
		add_child(mark)

# 以下九个方法是宿主契约。
func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	if not initialized:
		return
	var rel := focus-O
	reaches.refresh(rel)
	var near := rel.length_squared() < (238.0 if low else 381.0)**2
	if near!=near_center:
		near_center = near
		street.court.visible = near
		mill.ground.visible = near
		yard.root.visible = near

func set_night(amount: float) -> void:
	if is_finite(amount):
		night = clampf(amount,0.0,1.0)
		if initialized and absf(night-cached_night)>0.0001:
			_apply_grade()

func set_low_detail(enabled: bool) -> void:
	var old := low
	low = enabled
	if initialized and old!=low:
		_apply_grade()
		reaches.refresh(focus-O,true)
		set_focus(focus)

func floor_height(p: Vector3) -> float:
	var h := roads.floor_y(p-O)
	return h+O.y if h!=-INF else -INF

func blocked(p: Vector3) -> bool:
	return roads.blocked_at(p-O)

func anchors() -> Array:
	return place_list.duplicate(true)

func set_gate_open(id: String,enabled: bool) -> void:
	if not Ways.SIDES.has(id):
		return
	if initialized:
		reaches.unlock(id,enabled)
	else:
		pending_open[id] = enabled

func snapshot() -> Dictionary:
	return {"contract":CONTRACT,"owner":OWNER,"version":2,"night":night,"loom":work.s.duplicate(true)}

func restore(state: Dictionary) -> void:
	archive_issue = validate_snapshot(state)
	if not archive_issue.is_empty():
		return
	work.restore(state.loom)
	set_night(state.night)
	mill.clutch = 0.0
	if initialized:
		_update_goods(true)
		mill.tick(0,elapsed,work)

func validate_snapshot(state: Dictionary) -> String:
	for k in ["contract","owner","version","night","loom"]:
		if not state.has(k):
			return "snapshot."+k
	if state.owner!=OWNER or state.contract!=CONTRACT or state.version!=2:
		return "snapshot.owner/contract/version"
	if not work._fraction(state.night):
		return "snapshot.night"
	if not state.loom is Dictionary:
		return "snapshot.loom"
	return work.validate(state.loom)

func _apply_grade() -> void:
	cached_night = night
	finishes.night = night
	finishes.low = low
	finishes.update_grade()
	mill.detail.visible = not low
	street.grade(low,night)
	yard.grade(low,night)

# 本组体验接入点。宿主可以使用自己的控制器、镜头、背包界面和存档层。
func view_eye(p: Vector3) -> void:
	if p.is_finite():
		lens = p

func stride(p: Vector3,delta: Vector3) -> Vector3:
	if not p.is_finite() or not delta.is_finite() or delta.length_squared()>4096:
		return p
	return O+roads.walk(p-O,delta)

func nearest(p: Vector3) -> Dictionary:
	var best := INF
	var which := ""
	for key in cues:
		var c: Dictionary = cues[key]
		if c.kind=="terminus" and roads.unlocked[key.trim_prefix("end_")]:
			continue
		var radius: float = c.radius
		var d: float = p.distance_squared_to(c.position)
		if d<radius*radius and d<best:
			which = key
			best = d
	return cues.get(which,{}).duplicate()

func interact(id: String,receipt: String="") -> Dictionary:
	var key := id.trim_prefix(OWNER_KEY)
	if not initialized or not cues.has(key):
		return {"ok":false,"note":"未找到本区工位","cue":""}
	var c: Dictionary = cues[key]
	if focus.distance_to(c.position)>c.radius:
		return {"ok":false,"note":"再靠近一点","cue":""}
	var reply := {}
	if c.kind=="terminus":
		var gate := key.trim_prefix("end_")
		if roads.unlocked[gate]:
			return {"ok":false,"note":"此口已接通","cue":""}
		travel_end.emit(gate)
		reply = {"ok":true,"note":"前路在此收束  ·  已指向归灯，沿来路可回泉埠","cue":"hang"}
	elif c.kind=="story":
		if not key in work.s.read:
			work.s.read.append(key)
			work.revision+=1
		reply = {"ok":true,"note":letter_index[key].text,"cue":"paper"}
	else:
		reply = work.act(key,receipt)
		if reply.ok:
			if key=="reel":
				mill.clutch = 2.55
			if key=="return":
				returned.emit()
	_update_goods(true)
	feedback.emit(reply.note,reply.cue)
	return reply

func select(field: String,step: int) -> bool:
	var changed := work.cycle(field,step)
	if changed:
		feedback.emit("", "paper")
	return changed

func _update_goods(force: bool=false) -> void:
	if not force and status_revision==work.revision:
		return
	status_revision = work.revision
	street.sync_items(work.s)
	yard.hemps.visible = work.s.stage!="fiber"
	ordered.emit(work.s.stage)

func _process(delta: float) -> void:
	if automatic_clock and initialized:
		tick(delta)

func tick(dt: float) -> void:
	elapsed = fposmod(elapsed+clampf(dt,0,0.2),8640)
	wind = clampf(0.59*sin(elapsed*0.379+0.91)+0.221*cos(elapsed*1.032)+wind_bias,-1.0,1.0)
	var key := "dye" if work.s.stage=="bath" else "loom"
	var change := work.advance(dt,focus.distance_to(cues[key].position)<3.95,wind)
	if not change.is_empty():
		feedback.emit(change.note,change.cue)
	_update_goods()
	if near_center:
		mill.tick(dt,elapsed,work)
		yard.animate(elapsed)
	cue_hz += dt
	if dt==0 or cue_hz>0.083:
		cue_hz=0
		street.sync_items(work.s)
	finishes.animate(elapsed,to_global(focus+Vector3.UP*1.34),to_global(lens),wind)
