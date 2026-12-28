extends Node3D

signal event(line: String, sound: String)
signal revised
signal journey_end

const DIR := "res://districts/glass_deep/23_hearth/"
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Feast = preload("res://districts/glass_deep/23_hearth/23_banquet.gd")
const View = preload("res://districts/glass_deep/23_hearth/23_gallery.gd")
const Sound = preload("res://districts/glass_deep/23_hearth/23_sound.gd")
const Workshop = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")
const Arch = preload("res://districts/glass_deep/23_hearth/23_arch.gd")
var walker := Walk.new()
var table := Feast.new()
var gallery := View.new()
var audio := Sound.new()
var atlas: Dictionary
var focus_point := Vector3(-32,-228,116)
var night := .61
var low := false
var last_error := ""
var initialized := false
var landmarks := []
var meal_at := {}
var seat_keys := {}
var by_id := {}
var replay_lock := false

func _ready() -> void:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(DIR+"23_hearth.atlas23")) != OK:
		last_error = "23_hearth.atlas23 解码失败 " + json.get_error_message()
		push_error(last_error)
		return
	atlas = json.data
	if atlas.get("owner") != "23_hearth" or atlas.get("contract") != "GT-D1.0":
		last_error = "本区索引归属错误"
		push_error(last_error)
		return
	if not Arch.align_indices(atlas):
		last_error = "水市牌楼母件已变，需复核外观和门柱位置"
		push_error(last_error)
		return
	var rigid := Node3D.new()
	rigid.name = "H23_Structures"
	add_child(rigid)
	walker.setup(atlas,rigid)
	table.setup(atlas)
	gallery.name = "H23_Quarter"
	add_child(gallery)
	gallery.setup(atlas)
	audio.name = "H23_Mix"
	add_child(audio)
	audio.prepare()
	audio.listen(focus_point)
	event.connect(func(_text,key): audio.play(key))
	for key in ["Spawn","Return"]:
		landmarks.append({"id":"23_hearth_" + key.to_lower(),"kind":key.to_lower(),"position":get_node(key).position})
	for port in atlas.ports:
		var code: String = port.id
		landmarks.append({"id":code,"kind":"gate","position":get_node(code).position,"normal":Walk.vec(port.normal)})
	for s in atlas.sites:
		if s.kind == "seat":
			seat_keys[int(s.seat)] = s
		if s.kind == "stove":
			meal_at = s
		by_id[s.id] = s
		if s.kind != "return":
			landmarks.append({"id":s.id,"kind":s.kind,"position":Walk.vec(s.position)})
	initialized = true
	gallery.change_night(night)
	gallery.detail(low,focus_point)
	_update_state()

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus_point = p
	if initialized:
		gallery.focus(p)
		audio.listen(p)

func set_night(amount: float) -> void:
	night = clampf(amount,0,1) if is_finite(amount) else .5
	if initialized:
		gallery.change_night(night)

func set_low_detail(enabled: bool) -> void:
	low = enabled
	if initialized:
		gallery.detail(enabled,focus_point)

func floor_height(p: Vector3) -> float:
	return walker.height(p)

func blocked(p: Vector3) -> bool:
	return walker.blocked(p)

func anchors() -> Array:
	return landmarks.duplicate(true)

func set_gate_open(id: String, enabled: bool) -> void:
	if initialized and walker.opened.has(id):
		walker.gate(id,enabled)
		gallery.latches[id].visible = not enabled

func snapshot() -> Dictionary:
	return table.snapshot()

func restore(state: Dictionary) -> void:
	if not initialized:
		last_error = "23_hearth 未初始化"
		return
	last_error = table.restore(state)
	if last_error.is_empty():
		gallery.workshop.restore(table.ledger.stories)
		_update_state(true)

func _update_state(restored := false) -> void:
	gallery.show_meal(table.ledger, restored)
	revised.emit()

func _process(delta: float) -> void:
	if initialized and not replay_lock:
		advance(delta)

func advance(dt: float) -> void:
	if not initialized or dt <= 0 or not is_finite(dt):
		return
	if table.advance(dt):
		_update_state()
		var dish: Dictionary = atlas.recipes[table.ledger.dish]
		event.emit("出锅 · " + str(dish.name) + "　" + str(dish.voice), "plate")
	gallery.animate(dt,table.ledger)

func walk(p: Vector3, displacement: Vector3) -> Vector3:
	if not initialized or not Walk.within(p) or not displacement.is_finite():
		return p
	return walker.step(p,displacement)

func closest(p: Vector3, reach := 3.55) -> Dictionary:
	if table.ledger.seat >= 0:
		return seat_keys[table.ledger.seat]
	var best := {}
	var d := reach * reach
	for a in atlas.sites:
		if a.kind == "border" and walker.opened[a.port]:
			continue
		var to := Walk.vec(a.position) - p
		if absf(to.y) > 1.7:
			continue
		if to.length_squared() < d:
			if a.kind == "story" and walker.obstruction(p + to*.5,.16) == "wall":
				continue
			best = a
			d = to.length_squared()
	return best

func _send(result: Dictionary) -> Dictionary:
	if result.changed:
		_update_state()
	event.emit(result.line,result.sound)
	return result

func interact(p: Vector3) -> Dictionary:
	var a := closest(p)
	if a.is_empty():
		return _send({"changed":false,"line":"再走近一点。","sound":""})
	var result := table.act(a)
	if a.kind == "story" and result.changed:
		gallery.workshop.touch(int(a.story), table.ledger.stories)
		result.sound = Workshop.SOUNDS[int(a.story)]
	if a.kind == "return":
		journey_end.emit()
	return _send(result)

func offered_at(a: Dictionary) -> Dictionary:
	if a.get("kind") != "story":
		return {}
	var id := int(a.story)
	var idx: int = Workshop.GIFTS[id]
	if idx < 0 or (table.ledger.stories & (1 << id)) == 0 or (table.ledger.pantry & (1 << idx)) != 0:
		return {}
	return by_id["23_hearth_crop_" + str(idx)]

func take_offering(p: Vector3) -> Dictionary:
	# 与摊位共用食材收据，回看旧事和取案上馈赠是两个独立动作。
	var offer := offered_at(closest(p))
	if offer.is_empty():
		return _send({"changed":false, "line":"此处没有待取的食材。", "sound":""})
	return _send(table.act(offer))

func pack_leftovers() -> Dictionary:
	return _send(table.pack())

func leave_seat() -> Dictionary:
	return _send(table.stand_up())

func select_dish(index: int) -> void:
	table.select(index)

func new_visit() -> void:
	table.clear()
	last_error = ""
	gallery.workshop.restore(0)
	_update_state(true)
