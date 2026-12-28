extends RefCounted
## 货站用 0/2/4/6，奇数为步梯接人的临停。所有运动量来自同一个米制行程。
const L = preload("22_loft.gd")
const C = preload("22_craft.gd")
const R = preload("22_routes.gd")
const LEVELS := [-12.0,-6.0,0.0,6.0,12.0,18.0,24.0]
const CENTER := R.PIER
const HALF := 3.51
# 东西门正中是通道。北舷留整套独立吊位，梁、销、餐箱和实体碰撞共用基准。
const HOOK := Vector3(1.34,0,-1.925)
const HANDOVER := HOOK+Vector3(0,0,1.26)
const POST := HOOK+Vector3(0,0,-1.09)
const CROWN := 32.58
const RADIUS := 1.105
const MAX_SPEED := 4.1

signal sound(key: String)
signal arrived(slot: int)
var root: Node3D
var deck: AnimatableBody3D
var sheaves: Array[Node3D] = []
var cables: Array[Node3D] = []
var returns: Array[Node3D] = []
var ballast: Array[Node3D] = []
var gates: Array = []
var shut: Array[Node3D] = []
var wings: Array[CollisionShape3D] = []
var book: C
var center_y := -12.0
var target := 0
var speed := 0.0
var prelude := 0.0
var step_y := 0.0
var last_open := -3
var guarded := false
var brake_for := ""
var carriage: Node3D
var load_hit: CollisionShape3D
var crank: Node3D
var awaiting_slot := -1

func _init(parent: Node3D, catalog: C) -> void:
	book = catalog
	root = Node3D.new()
	root.name = "22_绞盘井"
	root.position = CENTER
	parent.add_child(root)
	deck = AnimatableBody3D.new()
	deck.name = "22_轿台"
	deck.collision_layer = 2
	deck.collision_mask = 0
	deck.position.y = center_y
	deck.sync_to_physics = true
	root.add_child(deck)
	_add_box(deck,Vector3(0,-.215,0),Vector3(HALF*2,.43,HALF*2))
	var g := L.new()
	for j in 16:
		var z := -HALF+HALF*(j+.5)/8.0
		g.beam(Vector3(-HALF,-.108,z),Vector3(HALF,-.108,z),HALF/8.0-.006,.216,L.WORN if j%3 else L.ELM,true)
	for s in [-1,1]:
		var left := Vector3(-3.38,0,s*3.38)
		var right := Vector3(3.38,0,s*3.38)
		g.beam(left-Vector3.UP*.36,right-Vector3.UP*.36,.286,.493,L.DARK,true)
		g.beam(left+Vector3.UP*1.14,right+Vector3.UP*1.14,.18,.13,L.BRONZE,true)
		g.cable(left+Vector3.UP*.56,right+Vector3.UP*.56,.051,L.ROPE,6)
		_add_box(deck,Vector3(0,.61,s*3.38),Vector3(6.87,1.22,.19))
		var edge := Vector3(s*3.36,0,0)
		g.beam(edge-Vector3.BACK*3.39-Vector3.UP*.33,edge+Vector3.BACK*3.39-Vector3.UP*.33,.284,.44,L.DEEP,true)
		for j in [-1,1]:
			var foot: Vector3 = edge+Vector3.BACK*3.33*j
			var near: Vector3 = edge+Vector3.BACK*1.74*j
			g.cable(foot-Vector3.UP*.46,foot+Vector3.UP*1.74,.149,L.MOSS,9,true)
			g.ring(foot+Vector3.UP*1.72,Vector3.BACK,.182,.043,L.GOLD,12)
			g.beam(near,near+Vector3.UP*1.32,.125,.125,L.DEEP,true)
			g.beam(foot+Vector3.UP*1.14,near+Vector3.UP*1.14,.136,.138,L.ELM,true)
			g.cable(foot+Vector3.UP*.51,near+Vector3.UP*.51,.055,L.ROPE)
			_add_box(deck,(near+foot)*.5+Vector3.UP*.62,Vector3(.18,1.24,1.63))
		var door := _gate_panel(deck,edge,0.0)
		shut.append(door)
		wings.append(_add_box(deck,edge+Vector3.UP*.71,Vector3(.17,1.42,3.48)))
	for diag in [-1,1]:
		g.beam(Vector3(-3.33,-.46,-3.33*diag),Vector3(3.33,-.46,3.33*diag),.29,.225,L.BRONZE,true)
	g.ring(HOOK+Vector3.UP*.021,Vector3.UP,.674,.019,L.BRONZE,24)
	for k in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*PI*.5)
		var a := HOOK+Vector3.UP*.027+d*.58
		g.cable(a,a+d*.22,.031,L.GOLD)
	g.place(deck,book.mat,"四角合榫台",254)
	carriage = Node3D.new()
	carriage.name = "22_锁钩"
	deck.add_child(carriage)
	var rig := L.new()
	rig.beam(POST,POST+Vector3.UP*2.25,.146,.152,L.DEEP,true)
	rig.beam(POST+Vector3(0,2.17,-.1),HOOK+Vector3(0,2.17,.24),.13,.135,L.ELM,true)
	rig.cable(HOOK+Vector3.UP*2.13,HOOK+Vector3.UP,.038,L.ROPE)
	rig.ring(HOOK+Vector3.UP*.947,Vector3.RIGHT,.082,.019,L.BRONZE)
	rig.place(carriage,book.mat,"食笼钩架",69)
	_add_box(deck,POST+Vector3.UP*1.13,Vector3(.146,2.26,.152))
	_add_box(deck,HOOK+Vector3.UP*1.55,Vector3(.13,1.24,.13))
	load_hit = _add_box(deck,HOOK+Vector3.UP*.4865,Vector3(.827,.947,.736))
	load_hit.disabled = true
	for i in 7:
		for s in [-1,1]:
			if i%2==1 and s==-1:
				continue
			var threshold := StaticBody3D.new()
			threshold.name = "22_候门_%d_%d"%[i,s]
			threshold.position = Vector3(s*3.61,LEVELS[i],0)
			threshold.collision_mask = 0
			root.add_child(threshold)
			_gate_panel(threshold,Vector3.ZERO,.0)
			_add_box(threshold,Vector3.UP*.72,Vector3(.148,1.44,3.75))
			gates.append([threshold,i,s])
	_headframe()
	sync(true)

func _add_box(parent: CollisionObject3D, pos: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var hit := CollisionShape3D.new()
	hit.name = "22_护边"+str(parent.get_child_count())
	hit.shape = shape
	hit.position = pos
	parent.add_child(hit)
	return hit

func _gate_panel(parent: Node3D, pos: Vector3, angle: float) -> Node3D:
	var g := L.new()
	for y in [.44,1.19]:
		g.beam(Vector3(0,y,-1.78),Vector3(0,y,1.78),.13,.126,L.CIN,true)
	for j in range(-4,5):
		var c := Vector3(0.0,.79,j*.38)
		g.cable(c-Vector3.UP*.41,c+Vector3.UP*.49,.043,L.BRONZE,6,true)
		if j%2==0:
			g.quad(c+Vector3.UP*.238,c+Vector3.BACK*.144,c-Vector3.UP*.238,c-Vector3.BACK*.144,L.GOLD,Vector3.RIGHT)
	var panel := g.place(parent,book.mat,"绛栏"+str(parent.get_child_count()),133)
	panel.position = pos
	panel.rotation.y = angle
	return panel

func _headframe() -> void:
	var g := L.new()
	for s in [-1,1]:
		var z: float = 3.33*s
		g.beam(Vector3(-8.09,34.06,z),Vector3(8.09,34.06,z),.57,.73,L.DEEP,true)
		g.cable(Vector3(-7.89,34.48,z),Vector3(7.89,34.48,z),.119,L.BRONZE,10)
		for side in [-1,1]:
			var x: float = 3.36*side
			var w: float = x+side*RADIUS
			var pulley := book.mount(root,"复槽轮",Vector3(w,CROWN,z),1.0,0,290)
			sheaves.append(pulley)
			g.cable(Vector3(w,CROWN,z-.69),Vector3(w,CROWN,z+.69),.131,L.IRON,9,true)
			for dz in [-.54,.54]:
				g.beam(Vector3(w,CROWN,z+dz),Vector3(w+side*.41,34.08,z+dz),.24,.178,L.MOSS,true)
			var strand := L.new()
			strand.cable(Vector3.ZERO,Vector3.UP,.061,L.ROPE,8)
			var line := strand.place(root,book.mat,"牵索"+str(cables.size()),310)
			line.position = Vector3(x,CROWN,z)
			cables.append(line)
			var tail := strand.place(root,book.mat,"回索"+str(returns.size()),310)
			# 回索在井内壁外改向，经间隙入对重导轨。
			tail.position = Vector3(x+side*2*RADIUS,CROWN,z)
			returns.append(tail)
			var counter := L.new()
			counter.cable(Vector3.ZERO,Vector3.DOWN*1.42,.225,L.DARK,8,true)
			for j in 4:
				counter.cable(Vector3.DOWN*(j*.36+.07),Vector3.DOWN*(j*.36+.16),.264,L.BRONZE,8,true)
			var block := counter.place(root,book.mat,"平衡砣"+str(ballast.size()),172)
			block.position = tail.position
			ballast.append(block)
	for s in [-1,1]:
		g.beam(Vector3(s*3.9,33.45,-4.39),Vector3(s*3.9,33.45,4.39),.45,.45,L.CIN,true)
	crank = book.mount(root,"复槽轮",Vector3(-5.45,31.08,0),1.42,PI*.5,269)
	g.cable(Vector3(-8.06,31.08,0),Vector3(-3.88,31.08,0),.27,L.MOSS,12,true)
	g.beam(Vector3(-7.66,31.08,0),Vector3(-7.66,34.04,0),.4,.46,L.DEEP,true)
	g.beam(Vector3(-3.89,31.08,0),Vector3(-3.89,34.04,0),.4,.46,L.DEEP,true)
	g.place(root,book.mat,"复槽轮架",344)

func dock() -> int:
	if absf(speed)>.0001 or awaiting_slot>=0:
		return -1
	for i in 7:
		if absf(center_y-float(LEVELS[i]))<.0009:
			return i
	return -1

func station() -> int:
	var slot := dock()
	return slot/2 if slot>=0 and slot%2==0 else -1

func holds(local: Vector3, margin := 0.0) -> bool:
	var d := local-CENTER
	return maxf(absf(d.x),absf(d.z)) <= HALF-margin and absf(d.y-center_y)<.32

func at_hook(local: Vector3) -> bool:
	# 交接人在钩架南侧的台心操作。靠门或站在箱子本应落下的地方都不能交接。
	var offset := local-CENTER-HANDOVER
	return holds(local,.55) and Vector2(offset.x,offset.z).length()<=1.69 and not load_overlap(local)

func nearest_landing(local: Vector3) -> int:
	var rel := local-CENTER
	if absf(rel.x)>7.95 or absf(rel.z)>3.12:
		return -1
	for i in 7:
		if absf(rel.y-float(LEVELS[i]))<.67 and (i%2==0 or rel.x>0):
			return i
	return -1

func request(slot: int) -> bool:
	if slot<0 or slot>6 or slot==target:
		return false
	target = slot
	if absf(speed)<.0001:
		prelude = .39
	sound.emit("启程")
	return true

func request_mid(loaded: bool) -> bool:
	var dir := signf(float(LEVELS[target])-center_y)
	var distance := speed*speed/(2*acceleration(loaded))+.16
	var best := -1
	var cost := INF
	for i in [1,3,5]:
		var d: float = LEVELS[i]-center_y
		if absf(d)<.05:
			continue
		var score := absf(d)
		if dir!=0 and d*dir<distance:
			score += 64
		if score<cost:
			cost = score
			best = i
	return request(best)

func acceleration(loaded: bool) -> float:
	return 1.18 if loaded else 2.38

func _guard(feet: Vector3) -> String:
	var d := feet-CENTER
	var ahead := center_y-d.y
	if absf(d.x)<3.99 and absf(d.x)>3.02 and absf(d.z)<2.11 and absf(ahead)<.64:
		return "门槛有人"
	if absf(d.x)<3.92 and absf(d.z)<3.92 and ahead>.49 and ahead<2.74 and (speed<0 or LEVELS[target]<center_y):
		return "台下有人"
	return ""

func tick(dt: float, loaded: bool, feet: Vector3) -> void:
	# AnimatableBody3D 在物理求解结束后才提交目标变换。以已经落定的台面驱动乘客、
	# 挂件、绳长和存档，下一步目标单独下达。门锁与到站音等实际靠站后再触发。
	var actual := deck.position.y
	step_y = actual-center_y
	center_y = actual
	if awaiting_slot>=0 and absf(center_y-float(LEVELS[awaiting_slot]))<.0002:
		var settled := awaiting_slot
		awaiting_slot = -1
		speed = 0.0
		if target==settled:
			sync()
			sound.emit("到站" if target%2==0 else "接人")
			arrived.emit(target)
			return
	brake_for = _guard(feet)
	guarded = not brake_for.is_empty()
	if guarded:
		speed = 0.0
		sync()
		return
	if prelude>0:
		prelude = maxf(prelude-dt,0.0)
		sync()
		return
	var before := center_y
	var dest: float = LEVELS[target]
	var diff := dest-before
	if absf(diff)<.00001 and absf(speed)<.0001:
		sync()
		return
	var accel := acceleration(loaded)
	var wanted := minf(3.12 if loaded else MAX_SPEED,sqrt(1.91*accel*absf(diff)))*signf(diff)
	speed = move_toward(speed,wanted,accel*dt)
	var command := clampf(before+speed*dt,-12.0,24.0)
	var hit := (diff*(dest-command)<=0 or absf(dest-command)<.00045) and absf(diff)<.48
	if hit:
		command = dest
		awaiting_slot = target
	deck.position.y = command
	sync()

func sync(force := false) -> void:
	var slot := dock()
	if not force and absf(step_y)<.000001 and slot==last_open:
		return
	for i in sheaves.size():
		var s := signf(sheaves[i].position.x)
		sheaves[i].rotation.z = -s*(center_y+12.0)/RADIUS
		var length := CROWN-center_y-1.9
		cables[i].position.y = CROWN-length
		cables[i].scale.y = length
		# 井内机梁下使用四倍回索组，行程缩为轿程四分之一。
		var tail := .53+(center_y+12.0)*.25
		returns[i].position.y = CROWN-tail
		returns[i].scale.y = tail
		ballast[i].position.y = CROWN-tail
	crank.rotation.z = (center_y+12.0)/1.57
	if force or last_open!=slot:
		last_open = slot
		for gate in gates:
			var post: StaticBody3D = gate[0]
			post.visible = gate[1]!=slot
			post.collision_layer = 1 if post.visible else 0
		for i in 2:
			var locked := slot<0 or (i==0 and slot%2==1)
			shut[i].visible = locked
			wings[i].disabled = not locked

func blocked(local: Vector3) -> bool:
	var d := local-CENTER
	var slot := dock()
	if absf(d.z)>3.74 or absf(d.x)>4.06:
		return false
	if absf(d.z)>2.99 and absf(d.x)<3.85:
		return true
	if absf(d.x)>3.02:
		if absf(d.z)>1.345:
			return true
		return slot<0 or absf(center_y-d.y)>.69 or (slot%2==1 and d.x<0)
	if absf(d.x-POST.x)<.45 and absf(d.z-POST.z)<.47:
		return true
	if absf(d.x-HOOK.x)<.395 and absf(d.z-HOOK.z)<.395:
		return true
	return absf(d.y-center_y)>.84

func load_overlap(local: Vector3) -> bool:
	var d := (local-CENTER-HOOK).abs()
	var corner := Vector2(maxf(d.x-.4135,0),maxf(d.z-.368,0))
	return absf(local.y-center_y)<1.2 and corner.length_squared()<.326*.326

func state() -> Dictionary:
	return {"height":center_y,"target":target,"speed":speed,"prelude":prelude}

func load_state(data: Dictionary) -> void:
	center_y = data.height
	target = int(data.target)
	speed = data.speed
	prelude = data.prelude
	step_y = 0.0
	guarded = false
	brake_for = ""
	awaiting_slot = -1
	# 读档恢复时先重置当前变换，下一次物理回调才继续推进。
	deck.sync_to_physics = false
	deck.position.y = center_y
	deck.force_update_transform()
	deck.sync_to_physics = true
	sync(true)
