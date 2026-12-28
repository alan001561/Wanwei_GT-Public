extends RefCounted
## 商道的方向只决定游览次序。所有折点来自地面中线，回接处经过会口中心。
const ENDS := {
	"west_wind":["","west"],"west_gate":["west",""],
	"south_spring":["","water"],"south_cut":["water","salt"],"south_gate":["salt",""],
	"east_bend":["","water"],"salt_cut":["west","salt"]
}
const NAMES := ["风盐归泉","天窗回声","三脉长行","穿廊看染"]
const LINES := [
	"从西门循风廊转入红矾古道，经盐脉与染泉回到暗街。",
	"从南坡下到泉眼，沿天窗下的亮岩从东门回城。",
	"走东门，过天窗、沉水峡和盐脉，穿过风廊西门回城。",
	"登东坡，过两座高筛，从西坡绕到最低层，再沿南坡回城。"
]
const ORDER := [
	["west","west_wind","salt_cut","-south_cut","-south_spring","-south"],
	["south","south_spring","-east_bend","-east"],
	["east","east_bend","south_cut","-salt_cut","-west_wind","-west"],
	["up","high_to_low","home"]
]
var area
var links := {}
var walks := {}
var track := PackedVector3Array()
var remaining := PackedFloat64Array()
var cursor := 0
var selected := -1

func setup(module) -> void:
	area = module
	for key in ENDS:
		var lane: Dictionary = area.index.routes[key]
		var line: Array = lane.points.duplicate()
		var pair: Array = ENDS[key]
		if pair[0]!="":
			line.push_front(area.index.junctions[pair[0]])
		if pair[1]!="":
			line.append(area.index.junctions[pair[1]])
		if lane.gate!="":
			line.pop_back()
			line.pop_back()
			var p: Vector3 = area.sites["20_saffron_end_"+lane.gate].stand-area.ORIGIN
			line.append([p.x,p.y,p.z])
		links[key] = line
	walks = area.index.walks.duplicate()
	walks.up = walks.east.slice(0,4)+[[48,0,26]]+walks.roof.slice(0,3)+[walks.high_to_low[0]]
	# 从渠口沿低层回到南坡脚，反走同一条坡上到市场。
	var climb: Array = walks.south.slice(0,6)
	climb.reverse()
	walks.home = [walks.high_to_low[-1]]+climb

func leg(key: String) -> Array:
	var name := key.trim_prefix("-")
	var arr: Array = links[name] if links.has(name) else walks[name]
	var result := []
	for p in arr:
		result.append(area.island(p))
	if key.begins_with("-"):
		result.reverse()
	return result

func select(index: int,p: Vector3) -> void:
	selected = index
	track.clear()
	remaining.clear()
	cursor = 0
	if selected<0:
		return
	for key in ORDER[selected]:
		for q in leg(key):
			if track.is_empty():
				track.append(q)
			elif track[-1].distance_to(q)>.002:
				var from := track[-1]
				var n := ceili(from.distance_to(q)/5.0)
				for i in range(1,n+1):
					track.append(from.lerp(q,i/float(n)))
	var home: Vector3 = area.get_node("Return").position
	track.append(track[-1].lerp(home,.5))
	track.append(home)
	remaining.resize(track.size())
	var dist := 6.0
	for i in range(track.size()-2,-1,-1):
		remaining[i] = remaining[i+1]+track[i+1].distance_to(track[i])
	# 站在商道内选线，直接从所在段接入。城内统一由出生坪起行。
	var local: Vector3 = p-area.ORIGIN
	if absf(local.x)>78 or local.z>68:
		for i in track.size():
			var gap := p.distance_to(track[i])
			if gap<dist:
				cursor = i
				dist = gap

func advance(p: Vector3) -> void:
	# 靠近折点或已经沿本段越过折点才推进，不能跨层跳到同一投影的回程。
	while cursor+1<track.size():
		var delta := p-track[cursor]
		var onward := track[cursor+1]-track[cursor]
		if delta.length()>1.45 and (delta.length()>5.3 or delta.dot(onward)<0.0):
			break
		cursor += 1
