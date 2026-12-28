extends Node3D
## glass_deep 可移植层。位置为岛内米，宿主变换只作用于物理查询和着色空间。
const A=preload("24_atlas.gd")
const P=preload("24_places.gd")
const Geo=preload("24_strata.gd")
const Kit=preload("24_craft.gd")
const Woods=preload("24_grove.gd")
const Pantry=preload("24_pantry.gd")
const Sound=preload("24_sound.gd")
signal feedback(key:String,text:String,point:Vector3)
signal close_trip(point:Vector3)
signal turn_back(id:String,point:Vector3)
var land:=Geo.new()
var craft:=Kit.new()
var grove:=Woods.new()
var bag:=Pantry.new()
var sound:Sound
var gate_state:Dictionary={}
var focus_point:=A.START
var dim:=0.0
var reduced:=false
var last_report:=PackedStringArray()
var actor:Node3D
var _body_query:=PhysicsShapeQueryParameters3D.new()
var _setup:=false
var _held_state:Dictionary={}
var _focus_changed:=true

func _ready() -> void:
	var cap:=CapsuleShape3D.new()
	cap.height=1.78
	cap.radius=.32
	_body_query.shape=cap
	_body_query.collision_mask=2|4
	_body_query.collide_with_areas=false
	_body_query.margin=.003
	land.build()
	craft.init(self)
	land.mount(craft.branch(self,"24_分层足下"),craft.mats)
	craft.homes()
	craft.waypoint_gates()
	grove.build(craft,land)
	sound=Sound.new()
	sound.name="24_风林声场"
	add_child(sound)
	sound.prepare()
	feedback.connect(sound.feedback)
	_setup=true
	for g in A.GATES:
		set_gate_open(g,gate_state.get(g,false))
	set_night(dim)
	set_low_detail(reduced)
	set_focus(focus_point)
	if not _held_state.is_empty():
		restore(_held_state)
		_held_state.clear()
	craft.sync(bag,0.0)

func _physics_process(delta:float) -> void:
	advance_mill(delta)

func _process(_delta:float) -> void:
	if is_instance_valid(actor):
		set_focus(to_local(actor.global_position))
	grove.update_drafts(focus_point,bag.clock)

func set_focus(p:Vector3) -> void:
	if not p.is_finite(): return
	focus_point=p
	if _setup:
		grove.focus(p)
		craft.update_focus(p)
		sound.at(p)

func set_night(amount:float) -> void:
	if not is_finite(amount): return
	dim=clampf(amount,0,1)
	if _setup: craft.night(dim)

func set_low_detail(enabled:bool) -> void:
	reduced=enabled
	if _setup:
		craft.low(enabled)
		grove.quality(enabled,focus_point)
		sound.reduced=enabled

func floor_height(p:Vector3) -> float:
	if not land.built: land.build()
	return land.height(p)

func stop_gate(p:Vector3,approach:=0.0) -> String:
	for g:String in A.GATES:
		if gate_state.get(g,false): continue
		var rel:=p-A.at(g)
		if rel.dot(A.GATES[g][1])>=-10.0-approach and absf(A.cross_axis(g).dot(rel))<=6.01 and absf(rel.y)<10:
			return g
	return ""

func blocked(p:Vector3) -> bool:
	var h:=floor_height(p)
	if not is_finite(h) or not stop_gate(p).is_empty(): return true
	if not _setup or not is_inside_tree(): return false
	_body_query.transform=global_transform*Transform3D(Basis.IDENTITY,Vector3(p.x,h+.907,p.z))
	var hits:=get_world_3d().direct_space_state.intersect_shape(_body_query,12)
	for hit in hits:
		if is_ancestor_of(hit.collider): return true
	return false

func anchors() -> Array:
	var out:Array=[
		{"id":A.KEY+"spawn","position":A.START,"kind":"spawn"},
		{"id":A.KEY+"return","position":A.START+Vector3.BACK*8,"kind":"return"}
	]
	for key:String in A.GATES:
		out.append({"id":key,"position":A.at(key),"kind":"gate","normal":A.GATES[key][1],
			"material":"deep_slate_01","open":gate_state.get(key,false)})
		out.append({"id":A.KEY+"end/"+key,"position":A.end_of_trip(key),"kind":"end"})
	for key:String in P.ROOMS:
		out.append({"id":A.KEY+"room/"+key,"position":A.at(key),"kind":"room","label":P.ROOMS[key][2]})
	for key:String in P.STOPS:
		out.append({"id":A.KEY+key,"position":P.point(key),"kind":P.kind(key),"label":P.STOPS[key][3]})
	if not land.built: land.build()
	for w in land.winds:
		out.append({"id":A.KEY+"draft/"+str(w.id),"kind":"wind","position":land.sample(w.road,w.f).p,"label":w.name})
	out.append({"id":A.KEY+"wonder","kind":"vista","position":grove.wonder,"label":"九骨悬泉"})
	return out

func set_gate_open(id:String,enabled:bool) -> void:
	if A.GATES.has(id):
		gate_state[id]=enabled
		if _setup: craft.open(id,enabled)

func snapshot() -> Dictionary:
	return bag.snapshot()

func restore(state:Dictionary) -> void:
	last_report.clear()
	if not _setup:
		_held_state=state.duplicate(true)
		return
	if not bag.restore(state):
		last_report=bag.report.duplicate()
		return
	var p:=bag.safe
	var y:=floor_height(p)
	if not is_finite(y) or absf(p.y-y)>.45 or blocked(p):
		last_report.append("24_fanwood.safe 落点异常，已回入口")
		bag.safe=A.START
	else:
		bag.safe.y=y
	set_focus(bag.safe)
	sound.cut()
	craft.sync(bag,0.0)

func attach_actor(existing:Node3D) -> void:
	# 角色的归属、动画和生命周期仍在宿主。
	actor=existing

func advance_mill(dt:float,drive:=1.0) -> void:
	if not _setup: return
	for ev:String in bag.advance(dt,drive):
		var stop:="mill" if ev=="powder" else "steam"
		var text:="磨满两圈，收下一碗扇穗粉。" if ev=="powder" else "笼开了。两只扇耳饼，留一只给归人。"
		craft.puff(P.point(stop))
		feedback.emit(ev,text,P.point(stop))
	craft.sync(bag,dt)
	sound.advance(bag,dt,drive)

func near(p:Vector3) -> String:
	if not A.owns(p): return ""
	var which:=""
	var nearest:=INF
	for key:String in P.STOPS:
		if bag.picked.has(key): continue
		var d:=p.distance_to(P.point(key))
		if d<nearest and d<=P.reach(key) and _reachable(p,key):
			nearest=d
			which=key
	if p.distance_to($Return.position)<minf(3.18,nearest): return "return"
	for g in A.GATES:
		if not gate_state.get(g,false) and p.distance_to(A.end_of_trip(g))<3.95:
			return g
	return which

func _reachable(p:Vector3,id:String) -> bool:
	if not _setup or not is_inside_tree(): return false
	var y:=floor_height(p)
	if not is_finite(y) or absf(p.y-y)>.12: return false
	var point:=P.point(id)
	if absf(point.y-y)>.9: return false
	var start:=to_global(p+Vector3.UP*1.22)
	var end:=to_global(point+Vector3.UP*.84)
	var ray:=PhysicsRayQueryParameters3D.create(start,end,1|2|4)
	ray.hit_back_faces=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	# 物件自身的把手、檐和斗可接触，隔柱和隔层不结算。
	return hit.is_empty() or craft.objects[id].is_ancestor_of(hit.collider)

func interact(p:Vector3,nonce:="") -> String:
	var id:=near(p)
	if id.is_empty() or not is_finite(floor_height(p)): return ""
	if id=="return":
		close_trip.emit(p)
		return "本地归程"
	if A.GATES.has(id):
		turn_back.emit(id,p)
		return "前路止步，已标出沿途岔口。"
	var before:=[bag.grain,bag.grinding,bag.steaming,bag.served,bag.read.size()]
	var text:=bag.action(id,nonce)
	var changed:=before!=[bag.grain,bag.grinding,bag.steaming,bag.served,bag.read.size()]
	var echo:=P.kind(id) if changed else "look"
	if changed: craft.puff(P.point(id))
	craft.sync(bag,0)
	feedback.emit(echo,text,P.point(id))
	return text
