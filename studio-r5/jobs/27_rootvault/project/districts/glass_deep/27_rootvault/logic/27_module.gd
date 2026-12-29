extends Node3D
## GT-D1.0。对外一律使用岛内坐标，父级的世界偏移不参与逻辑。
const BASE := "res://districts/glass_deep/27_rootvault/"
const Ground := preload("27_ground.gd")
const Garden := preload("27_garden.gd")
const Art := preload("27_art.gd")
const ORIGIN := Ground.ORIGIN
const ZONE := "27_rootvault"
signal action_27(site: Dictionary, result: Dictionary)
signal plant_27(index: int, stage: int)
var geometry: Dictionary
var flowers: Array
var land := Ground.new()
var garden: Garden
var art: Art
var focus := ORIGIN
var low_detail := false
var night := 0.
var lookup := {}
var nearby := {}
var site_points:=PackedVector3Array()
var tick_elapsed := 0.
var last_stages := PackedInt32Array()
var suspended := false

func _ready() -> void:
	geometry=JSON.parse_string(FileAccess.get_file_as_string(BASE+"data/27_terrain.json"))
	flowers=JSON.parse_string(FileAccess.get_file_as_string(BASE+"data/27_flora.json"))
	garden=Garden.new(flowers)
	land.setup(load(BASE+"art/27_walkable.res"),geometry)
	for site in geometry.sites:
		lookup[site.id]=site
		var q:=Ground.vec(site.p)
		var v:=Vector3.ONE*float(site.r)
		land.register(nearby,Ground.cell(q-v),Ground.cell(q+v),site_points.size())
		site_points.append(q+ORIGIN)
	art=Art.new()
	art.position=ORIGIN
	art.name="27_盘根药圃"
	add_child(art)
	art.setup(geometry,land)
	set_low_detail(low_detail)
	set_night(night)
	set_focus(focus)
	refresh()

func set_focus(p: Vector3) -> void:
	if not p.is_finite():return
	focus=p
	if not art:return
	var before:=art.near_position
	art.update_focus(p-ORIGIN)
	if before!=art.near_position:art.garden_refresh(garden)

func set_night(amount: float) -> void:
	night=clampf(amount,0.,1.) if is_finite(amount) else 0.
	if art:art.set_time(night)

func set_low_detail(enabled: bool) -> void:
	low_detail=enabled
	if art:
		art.configure_low(enabled)
		art.update_focus(focus-ORIGIN,true)
		art.garden_refresh(garden)

func floor_height(p: Vector3) -> float:
	return land.height(p)

func blocked(p: Vector3) -> bool:
	return land.blocked(p)

func anchors() -> Array:
	var out: Array=[
		{"id":ZONE+".spawn","position":$Spawn.position,"kind":"spawn"},
		{"id":ZONE+".return","position":$Return.position,"kind":"return"}]
	for id in land.gates:
		out.append({"id":id,"position":get_node(NodePath(id)).position,"kind":"gate","outward":land.gates[id][1],"material":"deep_slate_01"})
	for a in geometry.sites:
		if a.kind not in ["return","gate"]:
			out.append({"id":a.id,"position":ORIGIN+Ground.vec(a.p),"kind":a.kind})
	return out

func set_gate_open(id: String,enabled: bool) -> void:
	if not land.enabled.has(id):return
	land.enabled[id]=enabled
	art.set_gate(id,enabled)

func snapshot() -> Dictionary:
	return garden.snapshot()

func restore(state: Dictionary) -> void:
	if garden.restore(state):
		art.cancel_responses()
		refresh()

func _process(_delta: float) -> void:
	if suspended:
		garden.clock_ms=-1
		return
	# 仅推进本次运行的单调时钟，系统钟回拨和离线时间都不计生长
	tick_elapsed+=garden.tick_ms(Time.get_ticks_msec())
	if tick_elapsed>=.139:
		tick_elapsed=0.
		refresh()

func refresh() -> void:
	art.garden_refresh(garden)
	if last_stages.size()!=8:
		last_stages.resize(8)
		last_stages.fill(-1)
	for i in 8:
		var st:=garden.stage(garden.state.plots[i])
		if st!=last_stages[i]:
			last_stages[i]=st
			plant_27.emit(i,st)

func site_at(p: Vector3,facing: Vector3=Vector3.ZERO) -> Dictionary:
	var best:=INF
	var target: Dictionary={}
	if not Ground.contains(p):return target
	for index in nearby.get(Ground.cell(p-ORIGIN),[]):
		var site: Dictionary=geometry.sites[index]
		if site.kind=="gate" and land.enabled.get(site.title,false):continue
		var v:=site_points[index]-p
		if absf(v.y)>1.52:continue
		var dist:=v.length()
		if dist>float(site.r):continue
		var cost:=dist-.72*facing.dot(v.normalized())
		if site.kind=="return" and dist<1.78:cost-=.8
		if cost<best:
			target=site
			best=cost
	return target

func interact_27(id: String,action: String,p: Vector3,ticket: String="") -> Dictionary:
	if not lookup.has(id) or not Ground.contains(p):return garden.reply(false,"请先到圃内。")
	var site: Dictionary=lookup[id]
	if (Ground.vec(site.p)+ORIGIN).distance_to(p)>float(site.r)+.07 or blocked(p):
		return garden.reply(false,"再近一点，站稳后再动手。")
	if site.kind=="gate" and land.enabled.get(site.title,false):return garden.reply(false,"山口已接通。")
	var r:=garden.perform(site,action,ticket)
	if r.ok:
		refresh()
		art.response(site,r,p-ORIGIN)
	action_27.emit(site,r)
	return r
