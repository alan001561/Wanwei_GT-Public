extends Node3D

signal happened(event: String, position_island: Vector3)
signal finish_requested

const Plan = preload("16_plan.gd")
const Surface = preload("16_surface.gd")
const Water = preload("16_water.gd")
const Scenery = preload("16_land.gd")
const Sound = preload("16_sound.gd")
const PREFIX := "16_cloudwell/"
var surface := Surface.new()
var water := Water.new()
var land := Scenery.new()
var sound := Sound.new()
var last_problem := ""
var fraction := 0.0
var focus := Plan.SPAWN
var low := false
var night := 0.0
var world_ready := false
var points := []
var easing: Tween

func _init() -> void:
	surface.build()
	points.append({"id":PREFIX+"spawn","kind":"spawn","position":Plan.SPAWN,"title":"云井台"})
	points.append({"id":PREFIX+"return","kind":"return","position":Plan.SPAWN+Plan.BACK,"title":"保存并结束本地旅程"})
	for id in Plan.GATES:
		var g: Array = Plan.GATES[id]
		points.append({"id":id,"kind":"gate","position":Plan.SPAWN+g[0],"normal":g[1]})
		points.append({"id":PREFIX+"end/"+id,"kind":"end","position":Plan.SPAWN+g[0]-g[1]*10.0,
			"gate":id,"title":"旅途终点 · 查看返程"})
	for i in Plan.STORIES.size():
		var record: Array = Plan.STORIES[i]
		points.append({"id":PREFIX+"story/%02d"%i, "kind":"story","position":Plan.SPAWN+record[1],"index":i,"title":record[0]})
	for field in Plan.FIELDS:
		points.append({"id":PREFIX+"field/%02d"%field.id,"kind":"field","position":Plan.SPAWN+field.interaction,
			"index":field.id,"title":"第%d级 · %s槽"%[field.level+1,["近","中","远"][field.id%3]]})

func _ready() -> void:
	add_child(land)
	land.construct(surface)
	add_child(sound)
	sound.construct()
	happened.connect(sound.event)
	sound.update_flow(water.tier())
	world_ready = true
	set_night(night)
	set_low_detail(low)
	set_focus(focus)
	for id in Plan.GATES:
		set_gate_open(id,surface.gate_flags[id])
	land.update_water(water,true)

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	if world_ready:
		land.adjust_distance(p-Plan.SPAWN)
		sound.focus(p)

func set_night(amount: float) -> void:
	night = clampf(amount,0,1) if is_finite(amount) else 0.0
	if world_ready:
		land.set_night(night)

func set_low_detail(enabled: bool) -> void:
	low = enabled
	if world_ready:
		land.set_low_detail(low)
		land.update_water(water,true)

func floor_height(p: Vector3) -> float:
	return surface.floor_height(p)

func blocked(p: Vector3) -> bool:
	return surface.blocked(p)

func anchors() -> Array:
	return points.duplicate(true)

func set_gate_open(id: String, enabled: bool) -> void:
	if not Plan.GATES.has(id):
		return
	surface.open(id,enabled)
	if world_ready:
		land.visible_items["screen_"+id].visible = not enabled

func snapshot() -> Dictionary:
	return water.save_state()

func restore(state: Dictionary) -> void:
	if not water.load_state(state):
		last_problem = water.problem
		return
	last_problem = ""
	fraction = 0.0
	if world_ready:
		if easing and easing.is_valid():
			easing.kill()
		land.visible_items.mended.position = Vector3.ZERO
		land.update_water(water,true)
		land.carry(focus,0,false)
		sound.update_flow(water.tier())

func nearby(p: Vector3) -> Dictionary:
	var best := {}
	var score := INF
	for a in points:
		if a.kind in ["spawn","gate"] or (a.kind=="end" and surface.gate_flags[a.gate]):
			continue
		var delta: Vector3 = p-a.position
		var reach := 2.53 if a.kind=="end" else 2.15
		if absf(delta.y)>1.17 or delta.length_squared()>reach*reach or delta.length_squared()>=score:
			continue
		score = delta.length_squared()
		best = a
	return best.duplicate()

func title_for(a: Dictionary) -> String:
	if a.is_empty():
		return ""
	if a.kind=="field":
		var i: int = a.index
		var state: String = ["青穗","割取云谷","已留茬"][water.crop(i)]
		return "%s　%s · 湿度 %d%%" % [a.title,state,water.wet[i]/10]
	if a.kind=="story":
		match int(a.index):
			0: return "看水头" if water.joined else "把竹瓦扣回断槽"
			1:
				if water.meal==Water.Meal.CARRIED:
					return "把第一笼饭递给挑水人"
				if water.meal==Water.Meal.SHARED:
					return "再看一眼同席的碗筷"
			5:
				return ["添谷开蒸","听甑里的水声","揭盖取饭","饭还热着","灶火已收"][water.meal]
	return a.title

func _respond(ok: bool, text: String, event: String, p: Vector3) -> Dictionary:
	if ok and not event.is_empty():
		happened.emit(event,p)
	if world_ready:
		land.update_water(water,true)
		sound.update_flow(water.tier())
	return {"ok":ok,"text":text,"event":event}

func interact(p: Vector3, requested: String = "") -> Dictionary:
	var a := nearby(p)
	if blocked(p) or a.is_empty() or (requested and a.id!=requested):
		return {"ok":false,"text":"再走近些。","event":""}
	if a.kind=="return":
		finish_requested.emit()
		return _respond(true,"一路辛苦。","finish",p)
	if a.kind=="end":
		var way := "朝西沿石花退回，分岔取暖灯一侧。" if a.gate=="D16_17" else "朝北沿水声退回，见第一座竹楼就是井台。"
		return _respond(true,way,"home",p)
	var i: int = a.index
	if a.kind=="field":
		if water.harvest(i):
			return _respond(true,"割下一束云谷。低头的谷穗，留下了一圈浅金短茬。","harvest",a.position)
		return _respond(false,"这里已收过了。" if water.crop(i)==Water.Crop.STUBBLE else "叶梢还青，等水吃透泥土。","",p)
	var note: String = Plan.STORIES[i][2]
	water.seen |= 1 << i
	match i:
		0:
			if water.join():
				if world_ready and is_inside_tree():
					var piece: Node3D = land.visible_items.mended
					piece.position = Vector3(0,.148,.087)
					easing = create_tween()
					easing.tween_property(piece,"position",Vector3.ZERO,.265).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				return _respond(true,"竹瓦合住了。听，水已经进了头一道槽。","join",a.position)
			return _respond(false,"榫口贴合，水已到第 %d 级。"%water.tier(),"",p)
		1:
			if water.share():
				return _respond(true,"“等你呢。”挑水人把空碗往你这边推了推。云谷说，一起吃吧。","share",a.position)
			if water.meal==Water.Meal.SHARED:
				return _respond(false,"两副筷子还在，热气已经散了。","",p)
		2:
			note = "水尺停在第 %d 格。每口田都满了，水才会溢到下一层。"%water.tier()
		3:
			note = "轮叶正把水带回轴槽，听见木榫里咯吱作响。" if water.tier()>=2 else "轮槽还干着。可以从东侧旱埂绕过。"
		4:
			note = "挑出晒好的穗子。随身还有 %d 束云谷。"%water.grain
		5:
			if water.cook():
				return _respond(true,"云谷脱了金衣，藏进甑里。等一缕白汽。","cook",a.position)
			if water.take():
				return _respond(true,"捧稳这碗饭，回井台找那副水担。","take",a.position)
			if water.meal==Water.Meal.EMPTY:
				return _respond(false,"甑里还空着。去田边收一束熟透的云谷。","",p)
			if water.meal==Water.Meal.COOKING:
				return _respond(false,"竹盖轻轻跳着，还有 %.1f 秒。"%((Water.COOK_TIME-water.steam_ms)/1000.0),"",p)
			return _respond(false,"这一锅已盛好。","",p)
		6:
			var uncut := 0
			for k in 12:
				uncut += int(water.crop(k)==Water.Crop.RIPE)
			note = "拨过竹签，尚有 %d 口田可以收割。"%uncut
	return _respond(true,note,"read",a.position)

func step_ms(ms: int) -> void:
	var before: int = water.tier()
	var meal: int = water.meal
	water.advance(ms)
	if water.tier()>before:
		for i in range(before,water.tier()):
			happened.emit("spill",Plan.SPAWN+Plan.FIELDS[i*3].interaction)
	if meal==Water.Meal.COOKING and water.meal==Water.Meal.DONE:
		happened.emit("ready",Plan.SPAWN+Plan.PLACES[4])
	if world_ready:
		land.update_water(water)
		sound.update_flow(water.tier())

func _process(dt: float) -> void:
	if not world_ready:
		return
	if water.joined and (water.elapsed_ms<Water.LIMIT or water.meal==Water.Meal.COOKING):
		fraction += dt*1000.0
		var whole := floori(fraction)
		fraction -= whole
		step_ms(whole)
	land.animate(dt,water)
