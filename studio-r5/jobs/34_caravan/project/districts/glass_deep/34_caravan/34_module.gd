extends Node3D
## GT-D1.0 · 34_caravan。所有公开坐标为岛内米；外部宿主只平移根节点。
const R=preload("34_roads.gd")
const Ground=preload("34_ground.gd")
const Sites=preload("34_sites.gd")
const Stage=preload("34_stage.gd")
const STATE_ID:="34_caravan/entry"
const SCHEMA:=1
const EMPTY:="empty"
const HELD:="wrapped"
const HOME:="returned"

var routes:=R.new()
var ground:=Ground.new(routes)
var sites:=Sites.new()
var stage:=Stage.new(self,ground,sites)
var focus:=R.ORIGIN
var night:=.17
var low:=false
var parcel:=EMPTY
var last_problem:=""
var _gates:={"D33_34":false,"D34_35":false,"D29_34":false}
var _loaded:=false

func _ready() -> void:
	_loaded=true
	set_night(night)
	set_focus(focus)

func set_focus(p: Vector3) -> void:
	if not p.is_finite(): return
	focus=p
	if _loaded: stage.focus(p,low,_gates)

func set_night(amount: float) -> void:
	if not is_finite(amount): return
	night=clampf(amount,0.,1.)
	stage.coat.set_shader_parameter("dusk",night)

func set_low_detail(enabled: bool) -> void:
	if low==enabled: return
	low=enabled
	set_focus(focus)

func floor_height(p: Vector3) -> float:
	if not p.is_finite(): return -INF
	return ground.floor_at(p)

func blocked(p: Vector3) -> bool:
	return not can_fit(p,.37)

func can_fit(p: Vector3,radius: float) -> bool:
	var y:=floor_height(p)
	if not is_finite(y): return false
	var on_floor:=Vector3(p.x,y,p.z)
	if sites.obstacle(on_floor,radius): return false
	for foot in stage.stakes:
		if absf(foot.y-y)<4.31 and R.xz(foot).distance_squared_to(R.xz(p))<pow(.315+radius,2):
			return false
	for id in _gates:
		if _gates[id]: continue
		var seam: Array=R.SEAMS[id]
		var q: Vector3=seam[0]-on_floor
		if q.dot(seam[1])<=Stage.SPAN+radius and absf(q.dot(seam[2]))<=6.+radius and absf(q.y)<7.0:
			return false
	return true

func anchors() -> Array:
	var result:=[
		{"id":Sites.PREFIX+"spawn","position":$Spawn.position,"kind":"spawn"},
		{"id":Sites.PREFIX+"return","position":$Return.position,"kind":"return"}
	]
	for id in R.SEAMS:
		var link: Dictionary=ground.seams[id].duplicate(true)
		link["position"]=get_node(NodePath(id)).position
		link["kind"]="gate"
		link["open"]=_gates[id]
		result.append(link)
	for code in sites.spots:
		if code=="return": continue
		result.append(sites.spots[code].duplicate(true))
	return result

func set_gate_open(id: String,enabled: bool) -> void:
	if not _gates.has(id): return
	_gates[id]=enabled
	stage.gate(id,enabled)
	set_focus(focus)

func snapshot() -> Dictionary:
	# 开口权限只来自宿主；新实例永远不从玩家存档开启邻接。
	return {"id":STATE_ID,"version":SCHEMA,"parcel":parcel,"night":night,"low":low}

static func state_problem(state: Dictionary) -> String:
	for k in ["id","version","parcel","night","low"]:
		if not state.has(k): return "缺字段 "+k
	if typeof(state.id)!=TYPE_STRING or state.id!=STATE_ID: return "归属错误 id"
	if typeof(state.version) not in [TYPE_INT,TYPE_FLOAT] or state.version!=SCHEMA: return "版本错误 version"
	if typeof(state.parcel)!=TYPE_STRING or state.parcel not in [EMPTY,HELD,HOME]: return "状态错误 parcel"
	if typeof(state.night) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(state.night) or state.night<0 or state.night>1:
		return "明暗错误 night"
	if typeof(state.low)!=TYPE_BOOL: return "画质错误 low"
	return ""

func restore(state: Dictionary) -> void:
	last_problem=state_problem(state)
	if not last_problem.is_empty(): return
	parcel=state.parcel
	set_night(state.night)
	set_low_detail(state.low)
	stage.return_lamp(parcel==HOME)
	set_focus(focus)

func nearby(p: Vector3) -> String:
	var best:=""
	var distance:=INF
	for code in sites.spots:
		var spot: Dictionary=sites.spots[code]
		if spot.verb not in ["fruit","return","story","border"]: continue
		if spot.verb=="border" and _gates[spot.site]: continue
		var r:=p.distance_squared_to(spot.position)
		if r>spot.distance*spot.distance or r>=distance: continue
		best=code
		distance=r
	return best

func interact(p: Vector3) -> String:
	if blocked(p): return ""
	var code:=nearby(p)
	match code:
		"fruit":
			if parcel==HOME: return "新挂的枣灯照着回程路。"
			if parcel==HELD: return "枣脯已包好。把它带回双灯下。"
			parcel=HELD
			return "竹叶裹住了枣香。回到身后的双灯下吧。"
		"return":
			if parcel==HELD:
				parcel=HOME
				stage.return_lamp(true)
				set_focus(focus)
				return "第二盏枣灯亮了。今夜归来的人多了一盏灯。"
			return "枣脯已入席，回灯还亮着。" if parcel==HOME else "双灯旁还空着一只灯钩。"
		"":
			return ""
		_:
			return sites.spots[code].hint
