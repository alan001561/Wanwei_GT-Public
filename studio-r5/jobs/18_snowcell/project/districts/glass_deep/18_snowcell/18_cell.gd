extends Node3D
## 白绒冰坊的岛内坐标接口。输入、相机、文件读写与全局环境归演示层或宿主。

signal response(action: String, message: String, success: bool)
const Ground = preload("res://districts/glass_deep/18_snowcell/18_ground.gd")
const Assets = preload("res://districts/glass_deep/18_snowcell/18_mesh.gd")
const OWNER := "18_snowcell"
const START := Vector3(0,-228,-4096)
const HOOK := 1.54
const EMPTY := 0
const MILK := 1
const SERVED := 2
const OPEN_LID := 1.16
const FIELDS := ["owner","schema","position","sled","heading","pushing","stage","warmth","melt","dew","tea","sips","home","ended"]

var ground := Ground.new()
var art := Assets.new()
var chart := {}
var service := {}
var sites := {}
var routes := {}
var closed_ropes := {}
var lamps: Array[OmniLight3D] = []
var light_data: Array = []
var floor_valid := false
var low := false
var night := 0.0
var focus := START
var sled_position := START
var heading := Vector3.FORWARD
var pushing := false
var stage := EMPTY
var warmth := 0.88
var melt := 0.0
var dew := 0.0
var tea := 0.0
var sips := 0
var guide_home := false
var ended := false
var restore_note := ""
var sled_model: MeshInstance3D
var lid: MeshInstance3D
var cargo: MeshInstance3D
var sash: MeshInstance3D
var platter: MeshInstance3D
var _clock := 0.0
var _drop_time := 0.0
var _serve_time := 0.0
var _last_wet := -1.0
var _last_sector := Vector2i(-1,-1)
var _near_lights := []

func _ready() -> void:
	var layout = JSON.parse_string(FileAccess.get_file_as_string(Assets.ART+"chart.json"))
	var additions = JSON.parse_string(FileAccess.get_file_as_string(Assets.ART+"service.json"))
	if typeof(layout) != TYPE_DICTIONARY or typeof(additions) != TYPE_DICTIONARY:
		push_error("18_snowcell 缺失地层数据或送乳实物清单")
		return
	chart = layout
	service = additions
	chart.solids.append_array(service.solids)
	chart.spots.append_array(service.spots)
	if not ground.build(chart,get_node("18_body")):
		push_error(ground.error)
		return
	for item in chart.spots:
		var key := String(item.hint) if item.kind == "gate" else String(item.kind)
		sites[key] = item
	for path in chart.routes:
		var points := PackedVector3Array()
		for point in path.p:
			points.append(Ground.vec(point))
		routes[path.key] = points
	_build_craft()
	floor_valid = art.issues.is_empty()
	if floor_valid:
		new_trip()

func _build_craft() -> void:
	var local := get_node("18_local") as Node3D
	var rock := get_node("18_rock") as Node3D
	var groups := {"local":local,"fine":get_node("18_fine"),"rock":rock}
	art.instance(rock,"path")
	for piece in service.pieces:
		var model := art.instance(groups[piece[2]],piece[0])
		model.position = Ground.vec(piece[1])
		if piece[2] == "fine":
			model.visibility_range_end = 66.
			model.visibility_range_end_margin = 4.
	for g in chart.gates:
		var rope := art.instance(local,"rope","stop_"+g.id)
		var v := Ground.vec(g.out)
		rope.position = Ground.vec(g.p)-10.0*v
		rope.rotation.y = atan2(v.x,v.z)
		closed_ropes[g.id] = rope
	for i in service.lamps.size():
		var ent: Array = service.lamps[i]
		var node := art.instance(local,"route_lamp","lantern_%02d" % i)
		node.position = Ground.vec(ent[0])
		node.position.y = ground.height(node.position)
		node.rotation.y = ent[1]
		node.visibility_range_end = 174.
		node.visibility_range_end_margin = 6.
	for entry in service.lights:
		var lamp := OmniLight3D.new()
		lamp.name = "18_fire_%02d" % lamps.size()
		lamp.position = Ground.vec(entry[0])
		lamp.light_color = Color.from_string(entry[1],Color("ffc27b"))
		lamp.omni_range = entry[3]
		lamp.omni_attenuation = 1.65
		lamp.light_energy = entry[2]
		lamp.shadow_enabled = false
		local.add_child(lamp)
		lamps.append(lamp)
		light_data.append(entry)
	sled_model = art.instance(local,"sled")
	lid = art.instance(sled_model,"lid")
	lid.position = Vector3(0,.877,-.6)
	cargo = art.instance(sled_model,"cargo")
	cargo.position = Vector3(0,.444,-.092)
	cargo.scale = Vector3(.96,.79,.96)
	sash = art.instance(sled_model,"seal")
	sash.position = Vector3(0,.804,.478)
	platter = art.instance(local,"sherbet")
	platter.position = Ground.vec(service.items.served)

func new_trip() -> void:
	if not floor_valid:
		return
	sled_position = Ground.vec(service.items.sled)
	heading = Vector3.FORWARD
	pushing = false
	stage = EMPTY
	warmth = .88
	melt = 0.
	dew = 0.
	tea = 0.
	sips = 0
	ended = false
	guide_home = false
	restore_note = ""
	_drop_time = 0.
	_serve_time = 0.
	_last_wet = -1.
	set_focus(START)
	_update_craft()
	_sync_effects()

# 冻结接口。坐标全在模块局部空间，宿主平移不参与查询。
func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	get_node("18_actor_socket").position = p
	var sector := Ground.cell(p)
	if sector != _last_sector:
		_last_sector = sector
		_select_lights()

func set_night(amount: float) -> void:
	night = clampf(amount,0.,1.) if is_finite(amount) else 0.
	art.params(night,low)
	_select_lights()

func set_low_detail(enabled: bool) -> void:
	low = enabled
	get_node("18_fine").visible = not enabled
	art.params(night,low)
	_select_lights()

func floor_height(p: Vector3) -> float:
	return ground.height(p) if floor_valid and p.is_finite() else -INF

func blocked(p: Vector3) -> bool:
	return not floor_valid or not p.is_finite() or ground.blocked(p) or (not pushing and _parked_overlap(p))

func anchors() -> Array:
	var result := [
		{"id":OWNER+".spawn","position":get_node("Spawn").position,"kind":"spawn"},
		{"id":OWNER+".return","position":get_node("Return").position,"kind":"return"}
	]
	for g in ground.gates:
		result.append({"id":g.id,"position":get_node(g.id).position,"kind":"gate","out":Ground.vec(g.out)})
	for spot in sites.values():
		if spot.kind != "return":
			result.append({"id":spot.id,"position":Ground.vec(spot.p),"kind":"stop" if spot.kind == "gate" else spot.kind})
	result.append({"id":OWNER+".sled","position":sled_position,"kind":"sled"})
	return result

func set_gate_open(id: String, enabled: bool) -> void:
	if not ground.gate_open.has(id):
		return
	ground.enable(id,enabled)
	closed_ropes[id].visible = not enabled

static func _xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func snapshot() -> Dictionary:
	return {"owner":OWNER,"schema":1,"position":_xyz(focus),"sled":_xyz(sled_position),
		"heading":_xyz(heading),"pushing":pushing,"stage":stage,"warmth":warmth,"melt":melt,
		"dew":dew,"tea":tea,"sips":sips,"home":guide_home,"ended":ended}

static func _num(v: Variant) -> bool:
	return (typeof(v)==TYPE_INT or typeof(v)==TYPE_FLOAT) and is_finite(float(v))

func validate_state(state: Dictionary) -> String:
	for key in FIELDS:
		if not state.has(key):
			return "缺字段 "+key
	if state.owner != OWNER or state.schema != 1:
		return "非本区档案或版本不符"
	for field in ["position","sled","heading"]:
		var v = state[field]
		if not v is Array or v.size()!=3 or not _num(v[0]) or not _num(v[1]) or not _num(v[2]):
			return "坐标格式 "+field
		if not Ground.vec(v).is_finite():
			return "坐标非有限 "+field
	for key in ["pushing","home","ended"]:
		if typeof(state[key]) != TYPE_BOOL:
			return "开关格式 "+key
	for key in ["warmth","dew","melt","tea","sips","stage"]:
		if not _num(state[key]) or state[key]<0.:
			return "数值越界 "+key
		if key in ["warmth","dew","melt"] and state[key]>1.0:
			return "数值越界 "+key
	# JSON 解码的整数为 float。先核验整值和上下界，再做类型转换。
	var phase := float(state.stage)
	if phase>2. or floorf(phase)!=phase or state.tea>90.0 or state.sips>1000000 or floorf(state.sips)!=float(state.sips):
		return "步骤或汤量不符"
	var p := Ground.vec(state.position)
	var s := Ground.vec(state.sled)
	var h := Ground.vec(state.heading)
	if absf(h.length()-1.)>.002 or absf(h.y)>.001:
		return "橇向不符 heading"
	if ground.blocked(p) or absf(ground.height(p)-p.y)>.15:
		return "位置不可达 position"
	if not sled_fits(s,h) or absf(ground.height(s)-s.y)>.15:
		return "冰橇不可达 sled"
	if state.pushing and (p.distance_to(s)>HOOK+.58 or p.distance_to(s)<.85):
		return "推杆脱离 pushing"
	if state.pushing and Vector2(p.x+h.x*HOOK-s.x,p.z+h.z*HOOK-s.z).length()>.02:
		return "推杆方向与位置不符 heading"
	if not state.pushing and _overlaps_runner(p,s,h):
		return "位置与停橇重叠 position"
	if state.ended and (p.distance_to(get_node("Return").position)>2.41 or state.pushing):
		return "返程位置不符 ended"
	return ""

func restore(state: Dictionary) -> void:
	# 先验证整本档案。损坏的请求不会改写上一帧、宿主开口权或其他状态。
	restore_note = validate_state(state)
	if not restore_note.is_empty():
		return
	set_focus(Ground.vec(state.position))
	sled_position = Ground.vec(state.sled)
	heading = Ground.vec(state.heading).normalized()
	pushing = state.pushing
	stage = int(state.stage)
	warmth = state.warmth
	melt = state.melt
	dew = state.dew
	tea = state.tea
	sips = int(state.sips)
	guide_home = state.home
	ended = state.ended
	_drop_time = 0.
	_serve_time = 0.
	_last_wet = -1.
	_update_craft()
	_sync_effects()

# 送乳交互均以玩家实际落点判定，不信任外部请求传入的距离或奖励。
func station(key: String) -> Vector3:
	if key == "sled":
		return sled_position
	return Ground.vec(sites[key].p) if sites.has(key) else Vector3.INF

func in_range(key: String) -> bool:
	return reachable_from(focus,key)

func reachable_from(at: Vector3, key: String) -> bool:
	if key!="sled" and (not sites.has(key) or ground.gate_open.get(key,false)):
		return false
	var delta := station(key)-at
	var reach := 2.64 if key=="sled" else float(sites[key].reach)
	if absf(delta.y)>=1.18 or delta.length()>reach:
		return false
	# 在台面上方检查伸手路径，防止从暖房外墙或冷窖背面越墙领取。
	var steps := maxi(1,ceili(delta.length()/.12))
	for i in range(1,steps):
		var point := at+delta*(float(i)/steps)+Vector3.UP*1.33
		if not ground.solid_at(point,.048,.08).is_empty():
			return false
	return true

func nearby() -> String:
	if ended:
		return ""
	for key in sites:
		if in_range(key):
			return key
	return "sled" if not pushing and in_range("sled") else ""

func objective() -> String:
	if guide_home or stage == SERVED:
		return "return"
	if not pushing:
		return "sled"
	return "fill" if stage == EMPTY else "serve"

func prompt_for(key: String) -> String:
	if key == "sled":
		return "松开推杆" if pushing else "推上保冷冰橇"
	if key == "fill" and stage != EMPTY:
		return "冰乳已装好" if stage == MILK else "今日份已送达"
	if key == "serve" and stage == SERVED:
		return "看看桌上的雪酪"
	if sites.has(key):
		return sites[key].name
	return ""

func _feedback(key: String, msg: String, ok: bool) -> bool:
	response.emit(key,msg,ok)
	return ok

func interact(key: String) -> bool:
	if not floor_valid or ended:
		return _feedback(key,"这一程已歇脚。重新入坊后可继续。",false)
	if not in_range(key) or ground.blocked(focus):
		return _feedback(key,"靠近实物再动手。",false)
	match key:
		"sled":
			if pushing:
				return _feedback(key,"推杆已经握在手里。",false)
			var offset := sled_position-focus
			offset.y = 0.
			if offset.length()<.74:
				return _feedback(key,"退开半步，握住橇后的横杆。",false)
			var forward := offset.normalized()
			var at := _clean_x(focus+forward*HOOK)
			at.y = ground.height(at)
			if not sled_fits(at,forward):
				return _feedback(key,"推杆被挡住了，换到空旷的一边。",false)
			sled_position = at
			heading = forward
			pushing = true
			guide_home = false
			_update_craft()
			return _feedback(key,"沿双灯上冰梁，去眠乳冷窖。" if stage == EMPTY else "箱扣已系好，再走一程。",true)
		"fill":
			if stage != EMPTY:
				return _feedback(key,"这一罐已经领过了。",false)
			if not pushing or sled_position.distance_to(station(key))>4.85:
				return _feedback(key,"把保冷箱推到接乳台前。",false)
			stage = MILK
			melt = 0.
			guide_home = false
			_drop_time = .72
			_update_craft()
			return _feedback(key,"冰乳钻进箱里。带它回暖房，留一碗给后来人。",true)
		"serve":
			if stage == SERVED:
				return _feedback(key,"两碗已摆齐。另一把匙，留给送炭的人。",false)
			if stage != MILK:
				return _feedback(key,"木桶还空着。冷窖里有今晨的冰乳。",false)
			if sled_position.distance_to(station(key))>4.75 or not in_range("sled"):
				return _feedback(key,"把装乳的冰橇带到铜箍木桶边。",false)
			stage = SERVED
			pushing = false
			guide_home = true
			_serve_time = .39
			_update_craft()
			return _feedback(key,"冰乳醒了。两碗白绒雪酪，添一把木匙。",true)
		"soup":
			if tea>86.:
				return _feedback(key,"汤还热着，先暖暖手。",false)
			sips += 1
			tea = 90.
			warmth = minf(1.,warmth+.28)
			return _feedback(key,"一口姜汤下肚，暖意能陪你过冰梁。",true)
		"return":
			pushing = false
			ended = true
			return _feedback(key,"已到归灯下。",true)
		_:
			if closed_ropes.has(key):
				guide_home = true
				return _feedback(key,"到此收橇。顺返程灯回问火暖房。",true)
	return _feedback(key,"这里没有可操作的器物。",false)

func park() -> bool:
	if not pushing or ended:
		return false
	pushing = false
	_update_craft()
	return _feedback("park","冰橇停稳了。回到横杆旁可以再推。",true)

func sled_fits(p: Vector3, facing: Vector3) -> bool:
	if not p.is_finite() or ground.blocked(p,.57):
		return false
	var across := Vector3(-facing.z,0.,facing.x)
	for end in [-.71,.88]:
		var q := p+facing*float(end)
		if not ground.solid_at(q,.52,1.28).is_empty():
			return false
		for sign_x in [-.41,.41]:
			var h := ground.height(q+across*float(sign_x))
			if not is_finite(h) or absf(h-p.y)>.44:
				return false
	return true

static func _clean_x(p: Vector3) -> Vector3:
	# 冰梁中心线在 x=0。连续转向留下的负零邻域残差会使窄相位剔除两侧的面。
	# 只在步进提交时消去 0.001 毫米以内的残差，不扩大地坪、角色或物理探针。
	if absf(p.x)<.000001:
		p.x = 0.
	return p

func _move_sled(at: Vector3, direction: Vector3, dt: float) -> bool:
	# 有限角速度推移。窄处可向后拉，避开掉头时扫过墙壁。
	var angle := heading.signed_angle_to(direction,Vector3.UP)
	var candidate := heading.rotated(Vector3.UP,clampf(angle,-5.4*dt,5.4*dt)).normalized()
	for v in [candidate,heading]:
		var forward: Vector3 = v
		var q := _clean_x(at+forward*HOOK)
		q.y = ground.height(q)
		if sled_fits(q,forward) and absf(q.y-sled_position.y)<.56:
			sled_position = q
			heading = forward
			return true
	return false

func walk(displacement: Vector3, dt: float) -> float:
	if not floor_valid or ended or not displacement.is_finite() or dt<=0. or not is_finite(dt):
		return 0.
	displacement.y = 0.
	var remaining := displacement.limit_length(minf(dt,.25)*9.5)
	if remaining.length_squared()<.00000001:
		return 0.
	var distance := 0.
	var count := maxi(1,ceili(remaining.length()/.16))
	var delta := remaining/count
	for i in count:
		var directions := [delta]
		if absf(delta.x)>.0001 and absf(delta.z)>.0001:
			directions.append(Vector3(delta.x,0,0))
			directions.append(Vector3(0,0,delta.z))
		for attempt in directions:
			var step: Vector3 = attempt
			var q := _clean_x(focus+step)
			q.y = ground.height(q)
			if not is_finite(q.y) or absf(q.y-focus.y)>.31 or not ground.walkable(q):
				continue
			if pushing and not _move_sled(q,step.normalized(),dt/count):
				continue
			if not pushing and _parked_overlap(q):
				continue
			distance += q.distance_to(focus)
			set_focus(q)
			break
	if pushing:
		_align_runners()
	return distance

func _parked_overlap(p: Vector3) -> bool:
	return _overlaps_runner(p,sled_position,heading)

static func _overlaps_runner(p: Vector3, center: Vector3, facing: Vector3) -> bool:
	if absf(p.y-center.y)>1.22:
		return false
	var v := p-center
	return absf(v.dot(facing))<1.273 and absf(v.dot(Vector3(-facing.z,0,facing.x)))<.805

func _align_runners() -> void:
	var f := heading
	var right := f.cross(Vector3.UP).normalized()
	var front := ground.height(sled_position+f*.52)
	var back := ground.height(sled_position-f*.52)
	var left := ground.height(sled_position-right*.41)
	var r := ground.height(sled_position+right*.41)
	if is_finite(front) and is_finite(back):
		f.y = (front-back)/1.04
	if is_finite(left) and is_finite(r):
		right.y = (r-left)/.82
	var up := right.cross(f).normalized()
	sled_model.transform = Transform3D(Basis(right.normalized(),up,-f.normalized()).orthonormalized(),sled_position)

func _update_craft() -> void:
	_align_runners()
	cargo.visible = stage == MILK
	sash.visible = stage == MILK and _drop_time<.26
	platter.visible = stage == SERVED
	_pose()

func _pose() -> void:
	var open := 0.0
	if stage == EMPTY:
		open = .59 if not pushing else .0
	elif stage == MILK:
		open = smoothstep(0.,.28,_drop_time)
	elif stage == SERVED:
		open = .78
	lid.rotation.x = -OPEN_LID*open
	cargo.position.y = .444+.76*smoothstep(.18,.69,_drop_time)
	sash.visible = stage == MILK and _drop_time<.17
	platter.position.y = float(service.items.served[1])+.22*pow(_serve_time/.39,2.)
	platter.rotation.y = -.15*(_serve_time/.39)

func _select_lights() -> void:
	_near_lights.clear()
	for i in lamps.size():
		var active := lamps[i].position.distance_squared_to(focus)<1450. and (not low or i in [0,1,4])
		lamps[i].visible = active
		if active:
			_near_lights.append(i)

func _sync_effects() -> void:
	art.wet(focus,dew,melt)
	_last_wet = _clock

func climate(p: Vector3) -> float:
	var north := -p.z-4096.
	# 依次跨过门槛、坡脚、梁顶、蓝芯冷窖。低处背风，绕行的西岸较暖。
	var target := .96-.28*smoothstep(4.,14.,north)
	target -= .22*smoothstep(31.,63.,north)
	target -= .28*smoothstep(70.,99.,north)
	target -= .14*smoothstep(158.,217.,north)
	var lee := smoothstep(1.,11.,-228.-p.y)*.18
	var west := smoothstep(54.,91.,-p.x)*.43
	var distance := Vector2(p.x,p.z+4096.).length()
	target = lerpf(target,minf(target,.55),smoothstep(12.,32.,distance))
	return clampf(target+lee+west,.035,1.)

func advance(seconds: float) -> void:
	if not floor_valid or ended or seconds<=0. or not is_finite(seconds):
		return
	var dt := minf(seconds,.25)
	_clock += dt
	tea = maxf(0.,tea-dt)
	var exposure := climate(focus)
	var target := minf(1.,exposure+smoothstep(0.,18.,tea)*.43)
	warmth = lerpf(warmth,target,1.-exp(-dt*(.16 if target>warmth else .061)))
	var outside := climate(sled_position)
	var insulation := .33 if stage == MILK else .96
	melt = clampf(melt+dt*(maxf(outside-.43,0.)*.038*insulation-maxf(.38-outside,0.)*.041),0.,1.)
	dew = lerpf(dew,clampf((outside-.14)*(1.22-warmth*.42)+melt*.45,0.,1.),1.-exp(-dt*.31))
	if _drop_time>0. or _serve_time>0.:
		_drop_time = maxf(_drop_time-dt,0.)
		_serve_time = maxf(_serve_time-dt,0.)
		_pose()
	if _last_wet<0. or _clock-_last_wet>.12:
		_sync_effects()
	for i in _near_lights:
		lamps[i].light_energy = float(light_data[i][2])*(1.+night*.16+.039*sin(_clock*4.7+i*2.93)+.022*sin(_clock*8.2))
