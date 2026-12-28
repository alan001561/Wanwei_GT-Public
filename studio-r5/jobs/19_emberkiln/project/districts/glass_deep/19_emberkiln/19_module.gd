extends Node3D

# 可移植分区。所有方法接收岛内米，灯只影响近处，不在此接管输入、档案、相机或环境。
const P = preload("19_plan.gd")
const Batch = preload("19_batch.gd")
const Materials = preload("19_materials.gd")
const Ground = preload("19_ground.gd")
const Pottery = preload("19_pottery.gd")
const Joinery = preload("19_joinery.gd")
const Tools = preload("19_tools.gd")
const Kilns = preload("19_kilns.gd")
const Air = preload("19_air.gd")
const Geology = preload("19_geology.gd")
const HomeLamp = preload("19_home_lamp.gd")
const Memories = preload("19_memories.gd")
const Sound = preload("19_sound.gd")
const Banks = preload("19_banks.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
signal action_done(id: String, phase: int, revision: int)
signal condition_changed(phase: int, revision: int)
signal recall_issue(problem: String)

var batch := Batch.new()
var materials := Materials.new()
var ground: Ground
var pottery: Pottery
var rooms: Tools
var stairs: Kilns
var air: Air
var geology: Geology
var home_lamp: HomeLamp
var memories: Memories
var sound: Sound
var banks: Banks
var hearth: Node3D
var workpiece: MeshInstance3D
var broth_wisp: MeshInstance3D
var carry: Node3D
var saucer: MeshInstance3D
var served_dishes: Dictionary = {}
var hand_socket: Node3D
var palm_offset := Transform3D.IDENTITY
var focus := P.O
var night := 0.0
var low := false
var last_error := ""
var _gate_request: Dictionary = {}
var _last_form_step := -1
var _interlude := 0.0
var _show_tray := false
var _carry_pose := Transform3D.IDENTITY
var _ready_local := false

func _ready() -> void:
	ground = Ground.new(self,materials)
	pottery = Pottery.new(materials)
	hearth = Node3D.new()
	hearth.name = "19_窑街"
	add_child(hearth)
	stairs = Kilns.new(hearth,materials)
	rooms = Tools.new(hearth,materials,Joinery.new(materials,ground),pottery)
	air = Air.new(materials,rooms,stairs)
	geology = Geology.new(self,materials,ground,air)
	home_lamp = HomeLamp.new()
	home_lamp.build(hearth,materials,ground)
	memories = Memories.new(self,materials,ground)
	memories.sync(batch.seen)
	banks = Banks.new(self,materials,ground,geology)
	sound = Sound.new()
	sound.build(self,ground)
	workpiece = MeshInstance3D.new()
	workpiece.name = "19_本炉唯一在制品"
	workpiece.position = P.O
	add_child(workpiece)
	broth_wisp = air.plume(workpiece,Vector3.ZERO,0,0.48,3)
	broth_wisp.name = "19_盅上热气"
	broth_wisp.visible = false
	carry = Node3D.new()
	carry.name = "19_携行挂点"
	carry.position = P.O
	add_child(carry)
	saucer = MeshInstance3D.new()
	saucer.mesh = pottery.tray()
	saucer.name = "19_携行托"
	carry.add_child(saucer)
	for key in _gate_request:
		ground.gate(key,_gate_request[key])
	_ready_local = true
	set_low_detail(low)
	set_focus(focus)
	_refresh()
	sound.restore(batch,night)

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	if _ready_local:
		hearth.visible = focus.distance_squared_to(P.O)<(370.0 if low else 620.0)**2
		geology.focus(p,low)
		banks.focus(p,low)
		memories.focus(p,low)
		sound.set_ear(p)
		_position_work()

func set_night(amount: float) -> void:
	if is_finite(amount):
		night = clampf(amount,0.0,1.0)
	materials.lighting(night,low)

func set_low_detail(enabled: bool) -> void:
	low = enabled
	materials.lighting(night,low)
	if _ready_local:
		stairs.set_detail(enabled)
		rooms.detail(enabled)
		air.detail(enabled)
		home_lamp.detail(enabled)
		banks.focus(focus,low,true)
		memories.focus(focus,low,true)
		geology.focus(focus,low,true)
		set_focus(focus)

func floor_height(p: Vector3) -> float:
	return ground.floor_height(p) if ground else -INF

func blocked(p: Vector3) -> bool:
	return ground.blocked(p) if ground else true

func anchors() -> Array:
	var result := [
		{"id":P.PREFIX+"spawn","position":P.O,"kind":"spawn"},
		{"id":P.PREFIX+"return","position":P.HOME,"kind":"return"},
	]
	for id in P.SEAMS:
		result.append({"id":id,"position":P.SEAMS[id][0],"kind":"gate","normal":P.SEAMS[id][1]})
	for row in P.WORK:
		result.append({"id":P.PREFIX+row[0],"position":P.site(row)*Vector3(0,0,1.47),"kind":"craft","title":row[1]})
	for i in range(Memories.ROWS.size()):
		result.append({"id":P.PREFIX+"story_%02d"%(i+1),"position":Memories.stop(i),"kind":"story","title":Memories.title(i)})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if not P.SEAMS.has(id):
		return
	_gate_request[id] = enabled
	if ground:
		ground.gate(id,enabled)

func snapshot() -> Dictionary:
	return batch.snapshot()

func restore(state: Dictionary) -> void:
	if not batch.restore(state):
		last_error = batch.diagnostic
		recall_issue.emit(last_error)
		return
	last_error = ""
	_interlude = 0.0
	if _ready_local:
		home_lamp.settle()
		memories.sync(batch.seen)
		_refresh()
		sound.restore(batch,night)

func carrying() -> bool:
	return batch.phase in [Batch.Phase.CLAY,Batch.Phase.SHAPED,Batch.Phase.DIPPED,Batch.Phase.HELD,Batch.Phase.FULL]

func inspect_site(i: int) -> bool:
	if not _ready_local or i<0 or i>=Memories.ROWS.size() or carrying() or blocked(focus):
		return false
	if memories.near(focus)!=i or not batch.inspect(i):
		return false
	memories.reveal(i,batch.seen)
	sound.emit_cue(Memories.ROWS[i][7],memories.targets[i])
	condition_changed.emit(batch.phase,batch.revision)
	return true

# 仅在归灯处主动近看时记一次。路过、结束旅途、换炉及恢复都不代替玩家读信。
func inspect_home() -> bool:
	if not _ready_local or carrying() or home_lamp.item<0 or not home_lamp.in_reach(focus) or blocked(focus):
		return false
	if not batch.inspect(HomeLamp.MEMORY):
		return false
	home_lamp.swing()
	sound.emit_cue("铃",home_lamp.focus_point(),0.96 if batch.last%2 else 1.04,-10.6)
	condition_changed.emit(batch.phase,batch.revision)
	return true

func active_site(p: Vector3) -> int:
	for i in range(P.WORK.size()):
		var local: Vector3 = P.site(P.WORK[i]).affine_inverse()*p
		if absf(local.x)<1.87 and absf(local.y)<1.16 and local.z>0.27 and local.z<=2.62:
			return i
	return -1

func gate_near(p: Vector3) -> String:
	for id in P.SEAMS:
		var loc := p-P.inward(id)
		if ground and not ground.open[id] and absf(loc.dot(P.along(id)))<6 and absf(loc.dot(P.SEAMS[id][1]))<4.8 and absf(loc.y)<1.0:
			return id
	return ""

func act(id: String, revision: int) -> bool:
	var idx := active_site(focus)
	if idx<0 or id != P.PREFIX+P.WORK[idx][0] or blocked(focus) or _interlude>0.0:
		return false
	if not batch.commit(id,revision):
		return false
	_interlude = 0.64 if idx==2 or idx==5 else 0.0
	_refresh()
	sound.act(idx,batch)
	action_done.emit(id,batch.phase,batch.revision)
	condition_changed.emit(batch.phase,batch.revision)
	return true

func choose(option: String, step := 1) -> bool:
	var idx := active_site(focus)
	var changed := false
	if option=="form" and idx in [0,1]:
		changed = batch.choose_shape(step)
	elif option=="glaze" and idx in [0,1,2]:
		changed = batch.choose_glaze()
	if changed:
		_refresh()
		condition_changed.emit(batch.phase,batch.revision)
	return changed

# 外部角色提供掌心承托面。记录引用，不移动或修改宿主骨链。
func bind_hand(anchor: Node3D, offset := Transform3D.IDENTITY) -> void:
	hand_socket = anchor
	palm_offset = offset
	_position_work()

# 无人体时由独立试玩层提交托盘姿态，模块本身不伪造手或角色。
func tray_pose(pose: Transform3D, show_it: bool) -> void:
	_show_tray = show_it
	_carry_pose = pose
	_position_work()

func _refresh() -> void:
	_last_form_step = -1
	match batch.phase:
		Batch.Phase.EMPTY:
			workpiece.mesh = null
		Batch.Phase.CLAY:
			workpiece.mesh = pottery.raw(0.0,batch.form)
		Batch.Phase.TURN:
			workpiece.mesh = pottery.raw(batch.progress(),batch.form)
		Batch.Phase.SHAPED:
			workpiece.mesh = pottery.bowl(batch.form,-1)
		_:
			workpiece.mesh = pottery.bowl(batch.form,batch.glaze,batch.phase==Batch.Phase.FULL)
	if batch.phase != Batch.Phase.TURN:
		rooms.seek(0.0)
	rooms.wet_patches.visible = batch.phase != Batch.Phase.EMPTY or batch.served>0
	rooms.new_seam.visible = batch.served>0
	rooms.glint.visible = batch.phase==Batch.Phase.REST
	broth_wisp.visible = batch.phase==Batch.Phase.FULL
	broth_wisp.position = Y*(Pottery.dimensions(batch.form).y*0.87)
	_sync_meal()
	home_lamp.sync(batch.served,batch.last,pottery)
	_motion(0.0)

func _sync_meal() -> void:
	# 每种器形在席上最多摆一只。持有但未落席的当前一件不可预支到桌上。
	for shape in range(12):
		var chosen := -1
		for glaze in range(2):
			var n := shape*2+glaze
			var count := batch.shelf[n]-int(batch.phase>=Batch.Phase.HELD and n==batch.item())
			if count>0 and (chosen<0 or n==batch.last):
				chosen = n
		if chosen<0:
			continue
		var dish: MeshInstance3D
		if served_dishes.has(shape):
			dish = served_dishes[shape]
		else:
			dish = MeshInstance3D.new()
			dish.name = "19_共席_"+str(P.FORMS[shape][0])
			dish.position = rooms.table_spots[shape]
			rooms.benches[6].add_child(dish)
			served_dishes[shape] = dish
		dish.mesh = pottery.bowl(shape,chosen%2,true)

func _position_work() -> void:
	if not _ready_local:
		return
	carry.visible = false
	workpiece.visible = batch.phase!=Batch.Phase.EMPTY
	match batch.phase:
		Batch.Phase.EMPTY:
			return
		Batch.Phase.TURN:
			workpiece.transform = rooms.benches[1].transform*rooms.wheel.transform*Transform3D(Basis.IDENTITY,Vector3(0,0.03706,0))
		Batch.Phase.DRY, Batch.Phase.GLOW, Batch.Phase.SOAK:
			workpiece.transform = P.site(P.WORK[3])*Transform3D(Basis.IDENTITY,Vector3(0,0.594,-0.35))
		Batch.Phase.REST, Batch.Phase.READY:
			workpiece.transform = P.site(P.WORK[4])*Transform3D(Basis.IDENTITY,Vector3(0,0.899,0.046))
		_:
			if _interlude>0.0:
				var d := sin(PI*_interlude/0.64)
				var pos := Vector3(-0.57+batch.glaze*1.14,1.135-0.157*d,-0.048)
				var spot := 2
				if batch.phase==Batch.Phase.FULL:
					pos = Vector3(0.667,0.77+0.21*(1.0-d),0.287)
					spot = 5
				workpiece.transform = P.site(P.WORK[spot])*Transform3D(Basis(X,0.18*d),pos)
			elif is_instance_valid(hand_socket) and hand_socket.is_inside_tree():
				workpiece.global_transform = hand_socket.global_transform*palm_offset
			elif _show_tray:
				carry.visible = true
				carry.transform = _carry_pose
				workpiece.transform = _carry_pose*Transform3D(Basis.IDENTITY,Y*0.0021)
			else:
				workpiece.visible = false

func _motion(delta: float) -> void:
	if batch.phase==Batch.Phase.TURN:
		var t := batch.progress()
		rooms.seek(t)
		var step := roundi(t*38.0)
		if step!=_last_form_step:
			workpiece.mesh = pottery.raw(t,batch.form)
			_last_form_step = step
	if batch.phase==Batch.Phase.REST:
		rooms.glint.scale = Vector3.ONE*maxf(0.08,1.0-batch.progress())
	_position_work()
	if hearth.visible:
		stairs.tick(delta,batch.intensity(),batch.glaze==1,night)
		air.update(batch.intensity(),batch.phase==Batch.Phase.REST)

func advance_local(delta: float) -> void:
	if not _ready_local or delta<=0.0 or not is_finite(delta):
		return
	home_lamp.advance(delta)
	memories.advance(delta)
	_interlude = maxf(0.0,_interlude-delta)
	if batch.advance(delta):
		_refresh()
		sound.advance_phase(batch)
		condition_changed.emit(batch.phase,batch.revision)
	else:
		_motion(delta)
	sound.update(delta,batch,night)

func _process(delta: float) -> void:
	advance_local(delta)
