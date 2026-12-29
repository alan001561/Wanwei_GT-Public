extends Node3D
## 岛内米制接口。模块内无相机、输入总控、WorldEnvironment、自动加载与存盘副作用。

signal reacted(kind: String, title: String, body: String)
signal changed(stage: int)
signal carry_changed(visible: bool, wood: int)
const Walk := preload("37_walk.gd")
const Fabric := preload("37_fabric.gd")
const Workshops := preload("37_workshops.gd")
const START := Vector3(-4096,-228,-12288)
const ID := "37_carvedbeam"
const GATES := ["D36_37","D37_38","D37_42"]
const TIMBER := ["赤杉","香楠","朱漆榆"]
const LABELS := ["在听泉前坊挑一块木料", "进如合工坊，合拢榫口", "从叠梁楼登高，过桥赴席", "带空匣走外廊，送回归程石", "家已留灯，随时可以再来"]
const NOTES := ["前坊就在牌楼后左手边", "穿过题着「如合工坊」的双扇门", "楼内先走右梯，再向左折返", "出团圆堂北门，向左沿栏下楼", "回程石可存档结束，也可继续走"]
const SCHEMA := 1
var walk := Walk.new()
var fabric := Fabric.new()
var crafts := Workshops.new()
var district := {}
var doors := {}
var terminals := {}
var stage := 0
var selected := 1
var seen: Array = []
var last_error := ""
var night := 0.0
var wet := 0.0
var low_detail := false
var local_focus := Vector3.ZERO
var _fixed: Node3D
var _meal: Node3D
var _rice: MeshInstance3D
var _signal_lamps: Node3D
var _lamp_out: ShaderMaterial
var lit_count := 0
var _valley_bell:MeshInstance3D
var _bell_time:=1.0
var _samples: Node3D
var _case_at_rest: Node3D
var _wood_stock: Node3D
var _choice: MeshInstance3D
var _curls: Node3D
var _join_time := 1.0
var _lamp_time := 1.0
var _lids: Array[Node3D]=[]
var _bails: Array[Node3D]=[]
var _clock := 0.0
var _reply := {}
var _door_in_motion := {}
var _host_actor: Node3D
var _grip: Node3D
var _host_item: MeshInstance3D
var _equipped:=false
var _equipment_wood:=-1

func _ready() -> void:
	_fixed = get_node("37_Local")
	district = Walk.data("district")
	walk.make(_fixed)
	fabric.name = "37_Fabric"
	_fixed.add_child(fabric)
	fabric.build(district)
	crafts.build(_fixed,fabric,district.workshops)
	for record in district.doors:
		_mount_door(record)
	for key in GATES:
		_mount_terminal(key)
	_mount_business()
	_refresh()
	fabric.focus(Vector3.ZERO,true)

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func inside(p: Vector3) -> bool:
	return p.is_finite() and p.x>=-6144 and p.x< -2048 and p.z>=-14336 and p.z< -10240 and p.y>=-680 and p.y< -96

func set_focus(p: Vector3) -> void:
	if not p.is_finite(): return
	local_focus=p-START
	if not fabric.is_inside_tree(): return
	fabric.focus(local_focus)
	crafts.set_focus(local_focus)
	if is_instance_valid(_valley_bell):_valley_bell.visible=local_focus.distance_squared_to(_valley_bell.position)<144400
	for d in doors.values():
		d.group.visible=local_focus.distance_squared_to(d.base)<102400.0
	for t in terminals.values():
		t.group.visible=not t.open and local_focus.distance_squared_to(t.p)<90000.0

func set_night(amount: float) -> void:
	night=clampf(amount,0.0,1.0) if is_finite(amount) else 0.0
	fabric.surface.set_shader_parameter("dusk",night)
	if _lamp_out!=null:_lamp_out.set_shader_parameter("dusk",night)

func set_low_detail(enabled: bool) -> void:
	low_detail=enabled
	fabric.quality(enabled)
	crafts.quality(enabled)
	if is_instance_valid(_valley_bell):_valley_bell.mesh=fabric.get_form("act_chime",int(enabled))
	if _lamp_out!=null:_lamp_out.set_shader_parameter("simple",enabled)
	for d in doors.values():
		for j in range(2):
			d.models[j].mesh=fabric.get_form("leaf"+str(d.style),1 if enabled else 0)
			d.fittings[j].mesh=fabric.get_form("pivot"+str(d.style),1 if enabled else 0)

func set_rain(amount: float) -> void:
	wet=clampf(amount,0,1) if is_finite(amount) else 0.0
	fabric.surface.set_shader_parameter("rain",wet)
	if _lamp_out!=null:_lamp_out.set_shader_parameter("rain",wet)

func bind_actor(actor: Node3D, palm: Node3D=null) -> bool:
	# 不改宿主场景树、骨架、输入和存档。掌心局部 +X 沿把手，+Y 为向上方向。
	if actor!=null and palm!=null and palm!=actor and not actor.is_ancestor_of(palm):
		return false
	_host_actor=actor
	_grip=palm if actor!=null else null
	if is_instance_valid(_host_item):
		_host_item.free()
		_host_item=null
	_equipment_wood=-1
	if is_node_ready():_sync_host_item()
	return true

func actor_interact() -> Dictionary:
	if not is_instance_valid(_host_actor) or not _host_actor.is_inside_tree():return {}
	return use_at(to_local(_host_actor.global_position))

func _sync_host_item() -> void:
	var holding:bool=(stage==2 and not is_joining()) or stage==3
	if holding!=_equipped or selected!=_equipment_wood:
		_equipped=holding
		_equipment_wood=selected
		carry_changed.emit(holding,selected)
	if not is_instance_valid(_grip) or not _grip.is_inside_tree() or not is_instance_valid(_host_actor):
		if is_instance_valid(_host_item):_host_item.visible=false
		return
	if is_instance_valid(_host_item):_host_item.visible=holding
	if not holding:return
	if not is_instance_valid(_host_item):_host_item=fabric.single(_fixed,"box"+str(selected),Vector3.ZERO)
	var form:=fabric.get_form("box"+str(selected),int(low_detail))
	if _host_item.mesh!=form:_host_item.mesh=form
	var grip_xf:=_grip.global_transform.orthonormalized()
	_host_item.global_transform=grip_xf.translated_local(Vector3(0,-.49,0))

func _process(_dt:float) -> void:
	if is_instance_valid(_host_actor) or is_instance_valid(_host_item):_sync_host_item()

func floor_height(p: Vector3) -> float:
	if not inside(p): return -INF
	return walk.height(p-START)+START.y

func blocked(p: Vector3) -> bool:
	var y:=floor_height(p)
	if not is_finite(y): return true
	return walk.solid(Vector3(p.x,y,p.z)-START)

func saved_pose_clear(p: Vector3,open_doors: Array) -> bool:
	# 记录中的门扇可能与当前帧完全不同。先校验静态结构与宿主口，再按该槽的终态试算门扇。
	var y:=floor_height(p)
	if not is_finite(y) or absf(y-p.y)>.024:return false
	var q:=Vector3(p.x,y,p.z)-START
	if walk.solid(q,Walk.RADIUS,true):return false
	for key in doors:
		var d:Dictionary=doors[key]
		if q.distance_squared_to(d.base)>25:continue
		for j in 2:
			if Walk.touches(_leaf_bounds(d,j,PI*.5 if key in open_doors else 0.0),q,Walk.RADIUS):
				return false
	return true

func anchors() -> Array:
	var result := [{"id":ID+"_spawn","kind":"spawn","position":$Spawn.position},
		{"id":ID+"_return","kind":"return","position":$Return.position}]
	for k in GATES:
		result.append({"id":k,"kind":"gate","position":get_node(k).position,
			"out":Walk.vec(district.joints[k].out),"open":terminals[k].open})
	for m in district.marks:
		if m.kind!="return":
			result.append({"id":m.id,"position":START+Walk.vec(m.p),"kind":m.kind})
	for d in doors.values():
		result.append({"id":d.id,"position":START+d.base,"kind":"door"})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if not terminals.has(id): return
	var t: Dictionary=terminals[id]
	t.open=enabled
	t.group.visible=not enabled
	t.collider.collision_layer=0 if enabled else 4
	if enabled:
		walk.moving.erase(id)
	else:
		walk.moving[id]=[t.p,[Walk.box(t.p+Vector3.UP*3.5,Vector3(12,7,.242),t.angle)]]

func snapshot() -> Dictionary:
	var open: Array = []
	for id in doors:
		if doors[id].want: open.append(id)
	return {"owner":ID,"schema":SCHEMA,"stage":stage,"wood":selected,"doors":open,"seen":seen.duplicate(),"works":crafts.worked.duplicate(),
		"meals":int(stage>=3),"returned":stage==4}

static func _integer(a: Variant) -> bool:
	return typeof(a)==TYPE_INT or (typeof(a)==TYPE_FLOAT and is_finite(a) and float(a)==floorf(a))

func validate_state(state: Dictionary) -> String:
	for field in ["owner","schema","stage","wood","doors","seen","meals","returned"]:
		if not state.has(field): return "缺字段 "+field
	if typeof(state.owner)!=TYPE_STRING or state.owner!=ID: return "owner 归属不符"
	for field in ["schema","stage","wood","meals"]:
		if not _integer(state[field]): return field+" 应为整数"
	if state.schema!=SCHEMA: return "schema 版本不支持"
	if state.stage<0 or state.stage>4: return "stage 超界"
	if state.wood<0 or state.wood>2: return "wood 超界"
	if state.meals!=int(state.stage>=3): return "meals 重复记席"
	if typeof(state.returned)!=TYPE_BOOL or state.returned!=(state.stage==4): return "returned 与进度不符"
	for field in ["doors","seen","works"]:
		if field=="works" and not state.has(field):continue
		if not state[field] is Array: return field+" 应为数组"
		var found := {}
		for key in state[field]:
			if typeof(key)!=TYPE_STRING or found.has(key): return field+" 编号损坏或重复"
			found[key]=true
			if field=="doors" and not doors.has(key): return "doors 非本区门扇"
			if field=="works" and not crafts.pieces.has(key):return "works 非本区工台"
			if field=="seen":
				var ok:=false
				for m in district.marks:
					if m.id==key and m.kind=="story": ok=true
				if not ok: return "seen 非本区留物"
	return ""

func restore(state: Dictionary) -> bool:
	last_error=validate_state(state)
	if not last_error.is_empty(): return false
	stage=int(state.stage)
	selected=int(state.wood)
	seen=state.seen.duplicate()
	crafts.restore(state.get("works",[]))
	_join_time=1.0
	_lamp_time=1.0
	_bell_time=1.0
	_valley_bell.rotation.z=0
	_door_in_motion.clear()
	for id in doors:
		var d: Dictionary=doors[id]
		d.want=state.doors.has(id)
		d.ratio=1.0 if d.want else 0.0
		_sync_door(d)
	_refresh()
	return true

func _child(parent: Node3D,key: String,p:=Vector3.ZERO) -> Node3D:
	var item:=Node3D.new()
	item.name=key
	item.position=p
	parent.add_child(item)
	return item

func _body(parent: Node3D, p: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer=4
	b.collision_mask=0
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	collider.shape=shape
	collider.position=p
	b.add_child(collider)
	parent.add_child(b)
	return b

func _mount_door(record: Dictionary) -> void:
	var p:=Walk.vec(record.p)
	var group:=_child(_fixed,record.id,p)
	group.rotation.y=record.angle
	var d:={"id":record.id,"style":int(record.style),"base":p,"angle":record.angle,"ratio":0.0,"want":false,
		"group":group,"pivots":[],"models":[],"fittings":[],"bodies":[]}
	for j in range(2):
		var pivot:=_child(group,"37_Hinge"+str(j),Vector3(-1.57 if j==0 else 1.57,0,0))
		d.pivots.append(pivot)
		d.models.append(fabric.single(pivot,"leaf"+str(d.style),Vector3.ZERO))
		d.fittings.append(fabric.single(pivot,"pivot"+str(d.style),Vector3.ZERO))
		d.bodies.append(_body(pivot,Vector3(.781,1.542,0),Vector3(1.562,3.084,.174)))
	doors[d.id]=d
	_sync_door(d)

func _sync_door(d: Dictionary) -> void:
	var boxes:=[]
	var f: float=d.ratio
	var turn:=PI*.5*(1.0-pow(1.0-f,3))
	for j in range(2):
		var pivot: Node3D=d.pivots[j]
		pivot.rotation.y=turn if j==0 else PI-turn
		d.bodies[j].force_update_transform()
		boxes.append(_leaf_bounds(d,j,turn))
	walk.moving[d.id]=[d.base,boxes]

func _leaf_bounds(d: Dictionary,j:int,turn:float) -> Array:
	var yaw:float=d.angle+(turn if j==0 else PI-turn)
	var center:Vector3=d.base+d.pivots[j].position.rotated(Vector3.UP,d.angle)+Vector3(.781,1.542,0).rotated(Vector3.UP,yaw)
	return Walk.box(center,Vector3(1.562,3.084,.174),yaw)

func _mount_terminal(key: String) -> void:
	var meta: Dictionary=district.joints[key]
	var p:=Walk.vec(meta.stop)
	var angle:=PI*.5 if key!="D37_42" else 0.0
	var group:=_child(_fixed,key+"_37_Stop",p)
	group.rotation.y=angle
	for j in 5:
		fabric.single(group,"rail",Vector3(-6.0+j*2.4,0,0))
	fabric.single(group,"sign",Vector3(0,0,0))
	var b:=_body(group,Vector3(0,3.5,0),Vector3(12,7,.242))
	terminals[key]={"group":group,"p":p,"angle":angle,"collider":b,"open":false}
	set_gate_open(key,false)

func _mount_business() -> void:
	_valley_bell=fabric.single(_fixed,"act_chime",Walk.vec(district.chime[0]))
	_valley_bell.rotation.y=district.chime[1]
	_valley_bell.visible=false
	_meal=_child(_fixed,"37_Dish",Vector3(-2.68,9.308,-86.6))
	_rice=fabric.single(_meal,"rice",Vector3.ZERO)
	_wood_stock=_child(_fixed,"37_Cuts",Vector3(-2.26,.9505,-10.46))
	_choice=fabric.single(_fixed,"choose",Vector3(-2.26,.761,-10.46))
	_samples=_child(_fixed,"37_Join",Vector3(-2.381,.962,-24.576))
	_curls=_child(_fixed,"37_Shavings",_samples.position)
	_case_at_rest=_child(_fixed,"37_Returned",Vector3(-2.628,.517,7.814))
	_signal_lamps=_child(_fixed,"37_FamilyLights")
	for j in 3:
		fabric.single(_wood_stock,"blank"+str(j),Vector3((j-1)*.692,0,0))
		var parts:=_child(_samples,"37_Case"+str(j))
		fabric.single(parts,"tray"+str(j),Vector3.ZERO)
		var lid:=_child(parts,"37_Lid",Vector3(0,.27,-.196))
		fabric.single(lid,"lid"+str(j),-lid.position)
		var bail:=_child(parts,"37_Pin",Vector3(0,.171,0))
		fabric.single(bail,"bail",-bail.position)
		_lids.append(lid)
		_bails.append(bail)
		fabric.single(_case_at_rest,"box"+str(j),Vector3.ZERO)
	for j in 7: fabric.single(_curls,"curl",Vector3.ZERO)
	_lamp_out=fabric.surface.duplicate(false)
	_lamp_out.set_shader_parameter("lantern_flame",0.0)
	# 保留没有点火的灯与铜钩。开席时从北端逐对点亮，最后轮到前坊。
	var row:Array=district.family.duplicate()
	row.sort_custom(func(a,b):return a[2]<b[2])
	for p in row: fabric.single(_signal_lamps,"lamp",Walk.vec(p))

func is_joining() -> bool:
	return stage==2 and _join_time<.402

func _craft_motion() -> void:
	var t:=0.0 if stage==1 else _join_time
	_samples.visible=stage==1 or is_joining()
	_lids[selected].rotation.x=-1.317*(1.0-smoothstep(0,.204,t))
	var k:=clampf((t-.12)/.226,0,1)
	_bails[selected].rotation.x=1.096*(1.0-k)*(1.0-k)*(1.0-1.24*k)
	_curls.visible=is_joining() and t>.107
	if _curls.visible:
		var u:=clampf((t-.107)/.294,0,1)
		for j in 7:
			var curl:Node3D=_curls.get_child(j)
			var a:=j*2.4
			curl.position=Vector3(cos(a)*(.159+.274*u),.068+1.13*u*(1-u),sin(a)*(.19+.173*u))
			curl.rotation=Vector3(j+u*3.37,a,u*4.157)
			curl.scale=Vector3.ONE*maxf(.001,(1-u*u)*.86)
	lit_count=0
	for j in _signal_lamps.get_child_count():
		var lit:=stage>=3 and _lamp_time>=.114*floorf(j*.5)
		var lamp:=_signal_lamps.get_child(j) as MeshInstance3D
		lamp.material_override=null if lit else _lamp_out
		if lit:lit_count+=1

func _refresh() -> void:
	if not is_instance_valid(_meal): return
	_meal.visible=stage>=3
	_choice.visible=stage==0
	_choice.position.x=-2.26+(selected-1)*.692
	_case_at_rest.visible=stage==4
	for j in range(3):
		_samples.get_child(j).visible=selected==j
		_case_at_rest.get_child(j).visible=selected==j
		_wood_stock.get_child(j).visible=stage==0 or selected!=j
	_craft_motion()
	fabric.surface.set_shader_parameter("reunion",float(stage>=3))
	_sync_host_item()
	changed.emit(stage)

func advance(dt: float) -> void:
	_clock+=dt
	crafts.advance(dt)
	if _bell_time<1.0:
		_bell_time=minf(1,_bell_time+dt/2.88)
		_valley_bell.rotation.z=.391*sin(_bell_time*TAU*3.16)*exp(-3.1*_bell_time)*(1-smoothstep(.839,1,_bell_time))
	if _join_time<1.0 or _lamp_time<1.0:
		_join_time=minf(1.0,_join_time+dt)
		_lamp_time=minf(1.0,_lamp_time+dt)
		_craft_motion()
		_sync_host_item()
	for id in _door_in_motion.keys():
		var d: Dictionary=doors[id]
		var goal:=1.0 if d.want else 0.0
		d.ratio=move_toward(d.ratio,goal,dt*2.48)
		_sync_door(d)
		if is_equal_approx(d.ratio,goal): _door_in_motion.erase(id)
	if stage>=3:
		var breath:=sin(_clock*2.31)
		_rice.scale=Vector3(1.0-breath*.018,1.0+breath*.038,1.0-breath*.018)
		_rice.rotation.z=breath*.055

func _physics_process(delta: float) -> void:
	advance(delta)

func target_at(p: Vector3) -> Dictionary:
	var local:=p-START
	var best:=INF
	var hit:={}
	for m in district.marks:
		var diff:=Walk.vec(m.p)-local
		var dist:=Vector2(diff.x,diff.z).length()
		if absf(diff.y) > 1.92 or dist>m.reach or dist>=best: continue
		if m.kind in ["select","fit","story","table","workshop"] and not _line_clear(local,Walk.vec(m.p)):
			continue
		if m.kind=="terminus":
			var gate:=str(m.id).trim_prefix(ID+"_").to_upper()
			if terminals[gate].open: continue
		best=dist
		hit=m.duplicate()
	for id in doors:
		var d: Dictionary=doors[id]
		var delta: Vector3=(local-d.base).rotated(Vector3.UP,-d.angle)
		if absf(delta.y)>.623 or absf(delta.x)>1.864 or absf(delta.z)>2.42: continue
		var score:=absf(delta.z)+(.863 if d.want else -.36)
		if score>=best: continue
		best=score
		hit={"kind":"door","title":"掩门" if d.want else "推门","id":id,"p":[d.base.x,d.base.y,d.base.z]}
	if not hit.is_empty() and hit.kind=="select" and stage==0:
		hit.title="取"+TIMBER[selected]+"  ·  可换木"
	if not hit.is_empty() and hit.kind=="return" and stage==3:
		hit.title="挂回空匣"
	if hit.get("id","")==ID+"_landing_2":hit.title="回声架 · 叩钟"
	if not hit.is_empty() and hit.kind=="workshop" and hit.id in crafts.worked:
		var label:String=crafts.pieces[hit.id].key
		hit.title={"chime":"再叩饭钟","stamp":"再记行程"}.get(label,crafts.LABELS[label])
	return hit

func _line_clear(p:Vector3,to:Vector3) -> bool:
	# 宿主可能把区域根整体平移。仅在送入物理查询时使用实际世界变换。
	var ray:=PhysicsRayQueryParameters3D.create(_fixed.to_global(p+Vector3.UP*1.484),
		_fixed.to_global(to+Vector3.UP*.561),2|4)
	ray.hit_back_faces=true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func shift_wood(p: Vector3, step: int) -> void:
	if stage==0 and target_at(p).get("kind","")=="select":
		selected=posmod(selected+step,3)
		_refresh()

func _say(kind: String,title: String,body: String) -> Dictionary:
	_reply={"kind":kind,"title":title,"body":body}
	reacted.emit(kind,title,body)
	return _reply.duplicate()

func use_at(p: Vector3) -> Dictionary:
	var hit:=target_at(p)
	if hit.is_empty(): return _say("guide",LABELS[stage],NOTES[stage])
	match hit.kind:
		"door":
			var d: Dictionary=doors[hit.id]
			if _door_in_motion.has(d.id): return _say("wait","门枢在转","稍候半步。")
			var q: Vector3=(p-START-d.base).rotated(Vector3.UP,-d.angle)
			if absf(q.z)<.46 or (q.z<0 and absf(q.z)<1.94 and absf(q.x)>.64):
				return _say("wait","让出门扇","退后一步，留出门枢的转幅。")
			d.want=not d.want
			_door_in_motion[d.id]=true
			return _say("door","门已轻启" if d.want else "门已掩上","")
		"story":
			if not seen.has(hit.id):
				seen.append(hit.id)
				changed.emit(stage)
			return _say("story",hit.title,hit.body)
		"workshop":
			var before:=crafts.worked.size()
			var action:=crafts.operate(hit.id)
			if action=="wait":return _say("wait","手上还忙着","稍等一下。")
			if action=="done":return _say("guide",hit.title,hit.body)
			if before!=crafts.worked.size():changed.emit(stage)
			return _say(action,crafts.LABELS[action],hit.body)
		"select":
			if stage==0:
				stage=1
				_refresh()
				return _say("wood",TIMBER[selected]+"入手","墨斗在前方，沿铜线走进工坊。")
			return _say("guide","这块木已经记下",LABELS[stage])
		"fit":
			if stage==1:
				stage=2
				_join_time=0.0
				_refresh()
				return _say("join","一声轻响，榫口合拢",TIMBER[selected]+"饭匣已提起。去叠梁楼的右手梯。")
			return _say("guide","如合工坊",LABELS[stage])
		"table":
			if stage==2:
				stage=3
				_lamp_time=0.0
				_refresh()
				return _say("dinner","饭醒了，开席！","桥灯一盏盏亮了。出北门左转，带空匣看一遍屋脊。")
			return _say("guide","席上给你留着位",LABELS[stage])
		"return":
			if stage==3:
				stage=4
				_refresh()
				return _say("return","空匣归架，灯火长明","再按一次可保存和结束，外廊仍可自由通行。")
			return _say("end","归程石","记下这一程，或继续看看山河。")
		"terminus":
			return _say("terminus",hit.title,hit.body)
		"view":
			if hit.id==ID+"_landing_2":
				if _bell_time<.81:return _say("wait","听一听","回声正从对岸传来。")
				_bell_time=0.0
				return _say("chime",hit.title,hit.body)
			return _say("view",hit.title,hit.body)
		_:
			return _say(hit.kind,hit.title,hit.body)
