extends Node3D

## 可移植区只处理本地环境、碰撞和玩法。公开坐标始终为岛内米。
const Lib := preload("44_library.gd")
const Ground := preload("44_surface.gd")
const Display := preload("44_stream.gd")
const Music := preload("44_sound.gd")
const Weather := preload("44_weather.gd")
const AREA := "44_mirrorcourt"
const START := Vector3(4096,-228,-8192)
const GATES := ["D43_44","D44_45","D39_44"]
const HOME := 8
const SWING := 1.53589
const CAKE := "44_cake"
const SERIAL := 2
const TABLE_Y := 0.805
const NOTE_COUNT := 13
const ROWS := [-0.224,0.224]
const COLUMNS := [-0.636,-0.212,0.212,0.636]

var library := Lib.new()
var surface := Ground.new()
var display := Display.new()
var sound: Music
var weather: Weather
var stage: Node3D
var ready_for_play := false
var last_error := ""
var _focus := START
var _opened: Array = []
var _keys: Array[String] = []
var _swing: Dictionary = {}
var _gates: Dictionary = {}
var _night := 0.0
var _wet := 0.0
var _low := false
var _harvested := false
var _held := -1
var _basket: Array = []
var _notes: Array = []
var _plates: Array = []
var _dishes: Array[MeshInstance3D] = []
var _draft: MeshInstance3D
var _packing := false
var _work_timer := 0.0
var _work_id := -1
var _targets: Array[Dictionary] = []
var _mod_anchors: Array = []
var vistas: Array = []

func _ready() -> void:
	library.load_all()
	if library.catalog.is_empty() or library.terrain.is_empty():
		push_error("44_镜花食府缺少本区运行数据")
		return
	stage = Node3D.new()
	stage.name = "44_池岸测量原点"
	stage.position = START
	add_child(stage)
	surface.attach(stage,library)
	display.attach(stage,library)
	sound = Music.new()
	sound.name = "44_檐雨与弦"
	stage.add_child(sound)
	weather=Weather.new()
	weather.name="44_凝雨"
	stage.add_child(weather)
	weather.configure(display)
	display.low = _low
	display.night = _night
	display.wet = _wet
	_register()
	ready_for_play = true
	_refresh()
	display.animate(0.0)

func _register() -> void:
	# 保留十六个原构图的索引，另给每一厅对侧的花窗补一对真实内外机位。
	vistas = library.terrain.views.duplicate(true)
	for view in library.terrain.views:
		var other: Dictionary = view.duplicate(true)
		var c: Dictionary = library.terrain.courts[int(view.court)]
		var reverse := Basis(Vector3.UP,c.yaw)*Vector3(-6.638*float(view.side),0,0)
		for field in ["pos","target"]:
			var v := Ground.vec(other[field])+reverse
			other[field] = [v.x,v.y,v.z]
		other.side = -int(view.side)
		other.title = str(c.name)+(" · 隔棂望案" if other.side>0 else " · 梅影过屏") if other.outside else str(c.name)+" · 回看庭树"
		vistas.append(other)
	_mod_anchors.append({"id":AREA+"_spawn","position":$Spawn.position,"kind":"spawn"})
	_mod_anchors.append({"id":AREA+"_return","position":$Return.position,"kind":"return"})
	_target("return",$Return.position-START,2.26,-1,"存档与归程")
	_target("pod",display.marks.pod.v,2.39,-1,"采下莲房")
	for id in GATES:
		var g: Dictionary = library.terrain.gates[id]
		_mod_anchors.append({"id":id,"position":get_node(id).position,"kind":"gate","outward":Ground.vec(g.out)})
		_apply_gate(id,_gates.get(id,false))
		_target(id,Ground.vec(g.stop),3.68,-1,g.name+" · 回望归路")
	for i in 8:
		var row: Dictionary = library.terrain.courts[i]
		var cook := Ground.vec(row.cook)
		_target("cook_"+str(i),cook,2.35,i,str(library.terrain.craft[i][0])+" · "+str(row.flavor)+"糕")
		_mod_anchors.append({"id":AREA+"_court_"+str(i),"position":START+Ground.vec(row.door),"kind":"court"})
		for side in ["l","r"]:
			var key: String = "window_"+str(i)+"_"+side
			var m: Dictionary = display.marks[key]
			_keys.append(key)
			_opened.append(false)
			_set_leaf(key,0.0)
			var center: Vector3 = m.v+Basis(Vector3.UP,m.a)*Vector3(1.3,1.23,0)
			_target(key,center,2.28,_keys.size()-1,"推窗借景")
	for i in 9:
		_target(_table(i),display.marks[_table(i)].v+Vector3.UP*TABLE_Y,2.52,i,"自由摆席")
	for i in library.terrain.stories.size():
		var note: Array = library.terrain.stories[i]
		_notes.append(false)
		_target("story_"+str(i),Ground.vec(note[0]),2.12,i,note[1])

func _target(id: String, q: Vector3, radius: float, idx: int, title: String) -> void:
	_targets.append({"id":id,"p":q,"radius":radius,"i":idx,"title":title})

func _process(delta: float) -> void:
	if not ready_for_play:return
	display.animate(delta)
	sound.ambience(delta,_focus-START,display,under_roof(_focus-START))
	weather.update(delta,_focus-START,_wet,_night,_low,surface)
	if _work_timer>0:
		_work_timer = maxf(0.0,_work_timer-delta)
		var f := 1.0-_work_timer/0.67
		var key := "mold_"+str(_work_id)
		if display.live.has(key):
			var pose := display.transform_for(display.marks[key])
			var lift := sin(PI*minf(f*1.64,1.0))
			pose.origin.y += lift*0.086
			pose.basis *= Basis(Vector3.UP,-0.126*lift)
			display.live[key].transform = pose
	for key in _swing.keys():
		var state: Dictionary = _swing[key]
		state.t = minf(1.0,state.t+delta/0.46)
		_set_leaf(key,lerpf(state.a,state.b,smoothstep(0.0,1.0,state.t)))
		if state.t>=1.0:_swing.erase(key)

func under_roof(q: Vector3) -> bool:
	if absf(q.x)>98 or absf(q.z)>98:return false
	if absf(q.x-8.873)<3.7 and absf(q.z-4.311)<3.32:return true
	if q.y< -1.8 and absf(q.x-1.3)<1.8 and absf(q.z+23.1)<2:return true
	for c in library.terrain.courts:
		var local := Basis(Vector3.UP,-float(c.yaw))*(q-Ground.vec(c.p))
		if absf(local.x)<6.4 and absf(local.z)<4.77:return true
	return false

# 宿主九接口
func set_focus(p: Vector3) -> void:
	if not p.is_finite():return
	_focus = p
	if ready_for_play:
		display.update(p-START)

func set_night(amount: float) -> void:
	if not is_finite(amount):return
	_night = clampf(amount,0.0,1.0)
	display.night = _night
	if ready_for_play:
		display.animate(0.0)
		display._sync_lights()

func set_low_detail(enabled: bool) -> void:
	if _low==enabled:return
	_low = enabled
	display.low = enabled
	if ready_for_play:
		_refresh()
		display.animate(0.0)

func floor_height(p: Vector3) -> float:
	if not ready_for_play or not p.is_finite():return -INF
	return START.y+surface.floor_at(p-START)

func blocked(p: Vector3) -> bool:
	return not ready_for_play or not p.is_finite() or surface.blocked_at(p-START) or in_swing(p-START)

func anchors() -> Array:
	return _mod_anchors.duplicate(true)

func set_gate_open(id: String, enabled: bool) -> void:
	if id not in GATES:return
	_gates[id] = enabled
	if ready_for_play:
		_apply_gate(id,enabled)
		display.update(_focus-START,true)

func snapshot() -> Dictionary:
	return {"owner":AREA,"version":SERIAL,"harvested":_harvested,"held":_held,
		"basket":_basket.duplicate(),"notes":_notes.duplicate(),"plates":_plates.duplicate(true),
		"windows":_opened.duplicate(),"night":_night,"wet":_wet}

func restore(state: Dictionary) -> void:
	last_error = validate_state(state)
	if not last_error.is_empty():return
	if not ready_for_play:
		last_error = "44_mirrorcourt 未挂树"
		return
	hide_preview()
	weather.reset()
	_swing.clear()
	_work_timer = 0.0
	if _work_id>=0:
		var key := "mold_"+str(_work_id)
		if display.live.has(key):display.live[key].transform = display.transform_for(display.marks[key])
	_harvested = state.harvested
	_held = int(state.held)
	_basket.clear()
	for flavor in state.get("basket",[]):_basket.append(int(flavor))
	_notes.fill(false)
	if state.has("notes"):_notes = state.notes.duplicate()
	# JSON 数字会还原为浮点。重新建立席位、口味、朝向的整数约定和毫米网格。
	_plates = []
	for d in state.plates:
		_plates.append(_canonical_plate(d))
	_opened = state.windows.duplicate()
	for j in _keys.size():
		_set_leaf(_keys[j],_angle(j) if _opened[j] else 0.0)
	set_night(state.night)
	set_rain(state.wet)
	_refresh()

func _apply_gate(id: String, enabled: bool) -> void:
	var g: Dictionary = library.terrain.gates[id]
	_gates[id] = enabled
	display.gates[id] = enabled
	var d := Ground.vec(g.out)
	surface.movable(id,Ground.vec(g.stop)+Vector3.UP*1.494,Vector3(12,2.988,0.319),atan2(d.x,d.z),not enabled)

func _set_leaf(key: String, a: float) -> void:
	display.change(key,a)
	var m: Dictionary = display.marks[key]
	var yaw := float(m.a)+a
	var center: Vector3 = m.v+Basis(Vector3.UP,yaw)*Vector3(1.3,1.35,0)
	surface.movable(key,center,Vector3(2.6,2.7,0.245),yaw)

func _angle(i: int) -> float:
	return SWING if i%2==0 else -SWING

func set_rain(amount: float) -> void:
	if not is_finite(amount):return
	_wet = clampf(amount,0.0,1.0)
	display.wet = _wet
	if ready_for_play:display.animate(0.0)

func _refresh() -> void:
	display.special.harvested = _harvested
	display.special.feast = not _plates.is_empty()
	display.special.cooked = flavors()
	display.update(_focus-START,true)
	for obj in _dishes:
		obj.visible = false
		obj.queue_free()
	_dishes.clear()
	for dish in _plates:
		_dishes.append(_make_plate(dish))

func flavors() -> Dictionary:
	var found := {}
	if _held>=0:found[_held] = true
	for flavor in _basket:found[int(flavor)] = true
	for d in _plates:found[int(d.flavor)] = true
	return found

func cycle_carry() -> bool:
	if _held<0 or _basket.is_empty():return false
	_basket.append(_held)
	_held = int(_basket.pop_front())
	return true

func collect_from_table(p: Vector3) -> bool:
	var t := nearby(p)
	if not str(t.get("id","")).begins_with("table_"):return false
	var index := _last_dish(int(t.i))
	if index<0:return false
	if _held>=0:_basket.append(_held)
	_held = int(_plates[index].flavor)
	_plates.remove_at(index)
	_refresh()
	return true

static func _table(idx: int) -> String:
	return "table_home" if idx==HOME else "table_"+str(idx)

static func _number(val: Variant) -> bool:
	return typeof(val) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(val))

static func _whole(val: Variant,lo: int,hi: int) -> bool:
	return _number(val) and val>=lo and val<=hi and floorf(float(val))==float(val)

static func _canonical_plate(d: Dictionary) -> Dictionary:
	return {"table":int(d.table),"flavor":int(d.flavor),"x":snappedf(d.x,0.001),
		"z":snappedf(d.z,0.001),"turn":int(d.turn)}

static func _plate_error(dish: Dictionary, before: Array) -> String:
	for field in ["table","flavor","x","z","turn"]:
		if not dish.has(field):return field+" 缺字段"
	if not _whole(dish.table,0,HOME):return "table 越界"
	if not _whole(dish.flavor,0,7):return "flavor 越界"
	if not _whole(dish.turn,0,7):return "turn 越界"
	if not _number(dish.x) or not _number(dish.z):return "摆放坐标无效"
	var pos := Vector2(dish.x,dish.z)
	# 留出真实碟缘、茶壶、茶盏和花瓶的占地。
	if absf(pos.y)>0.351 or absf(pos.x)>0.812:return "碟缘越界"
	if int(dish.table)==HOME:
		if pos.x< -0.650:return "碰到茶托"
		if pos.x>0.808:return "碰到茶盏"
	else:
		if absf(pos.x)>0.417:return "碰到壶盏或花瓶"
	for other in before:
		if int(other.table)==int(dish.table) and pos.distance_to(Vector2(other.x,other.z))<0.411:
			return "与已有糕碟重叠"
	return ""

static func validate_state(data: Dictionary) -> String:
	for key in ["owner","version","harvested","held","plates","windows","night","wet"]:
		if not data.has(key):return key+" 缺字段"
	if typeof(data.owner)!=TYPE_STRING or data.owner!=AREA:return "owner 不符"
	if not _whole(data.version,1,SERIAL):return "version 不符"
	if data.version>=2:
		for key in ["basket","notes"]:
			if not data.has(key):return key+" 缺字段"
	elif data.has("basket") or data.has("notes"):return "version 与扩展字段不符"
	if typeof(data.harvested)!=TYPE_BOOL:return "harvested 类型错误"
	if not _whole(data.held,-1,7):return "held 无效"
	if typeof(data.windows)!=TYPE_ARRAY or data.windows.size()!=16:return "windows 长度错误"
	for i in 16:
		if typeof(data.windows[i])!=TYPE_BOOL:return "windows[%d] 类型错误"%i
	for key in ["night","wet"]:
		if not _number(data[key]) or data[key]<0 or data[key]>1:return key+" 越界"
	if typeof(data.plates)!=TYPE_ARRAY or data.plates.size()>8:return "plates 长度错误"
	if not data.harvested and (data.held!=-1 or not data.plates.is_empty()):return "harvested 缺少来源"
	var allocated := [int(data.held)]
	if data.version>=2:
		if typeof(data.notes)!=TYPE_ARRAY or data.notes.size()!=NOTE_COUNT:return "notes 长度错误"
		for j in NOTE_COUNT:
			if typeof(data.notes[j])!=TYPE_BOOL:return "notes[%d] 类型错误"%j
		if typeof(data.basket)!=TYPE_ARRAY or data.basket.size()>7:return "basket 长度错误"
		if data.held<0 and not data.basket.is_empty():return "basket 缺少在手糕碟"
		for j in data.basket.size():
			if not _whole(data.basket[j],0,7):return "basket[%d] 口味越界"%j
			if int(data.basket[j]) in allocated:return "basket[%d] 口味重复"%j
			allocated.append(int(data.basket[j]))
	var checked: Array = []
	for i in data.plates.size():
		var d: Variant = data.plates[i]
		if typeof(d)!=TYPE_DICTIONARY:return "plates[%d] 类型错误"%i
		var error := _plate_error(d,checked)
		if not error.is_empty():return "plates[%d]."%i+error
		if int(d.flavor) in allocated:return "plates[%d].flavor 重复"%i
		allocated.append(int(d.flavor))
		var canonical := _canonical_plate(d)
		error = _plate_error(canonical,checked)
		if not error.is_empty():return "plates[%d]."%i+error
		checked.append(canonical)
	return ""

func _make_plate(dish: Dictionary) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = "44_镜花糕_"+str(int(dish.flavor))
	obj.mesh = library.form(CAKE,1 if _low else 0)
	obj.material_override = library.colors[int(dish.flavor)]
	obj.visibility_range_end = 36.0
	obj.visibility_range_end_margin = 1.2
	display.root.add_child(obj)
	display.seen[CAKE] = true
	trim_cake(obj,int(dish.flavor))
	obj.transform = _dish_pose(dish)
	return obj

func trim_cake(obj: MeshInstance3D, flavor: int) -> void:
	var sprig := MeshInstance3D.new()
	var code := "44_taste_"+str(flavor)
	sprig.name = code
	sprig.mesh = library.form(code,1 if _low else 0)
	sprig.position.y = 0.107
	sprig.visibility_range_end = 12
	sprig.visibility_range_end_margin = 0.6
	display.seen[code] = true
	obj.add_child(sprig)

func _dish_pose(dish: Dictionary) -> Transform3D:
	var m: Dictionary = display.marks[_table(int(dish.table))]
	return display.transform_for(m)*Transform3D(Basis(Vector3.UP,float(dish.turn)*PI/4.0),Vector3(dish.x,TABLE_Y,dish.z))

func _dish(table: int, pos: Vector2, steps: int) -> Dictionary:
	return {"table":table,"flavor":_held,"x":snappedf(pos.x,0.001),"z":snappedf(pos.y,0.001),"turn":posmod(steps,8)}

static func chair(index: int) -> Vector2:
	return Vector2(COLUMNS[index%4],ROWS[1 if index>=4 else 0])

## 归席快速排位也先预览，直到落碟才替换存档内的坐标。取消完整恢复原摆法。
func _line_up() -> Array:
	var layout := _plates.duplicate(true)
	var count := 0
	for d in layout:
		if int(d.table)!=HOME:continue
		var v := chair(count)
		d.x = snappedf(v.x,0.001)
		d.z = snappedf(v.y,0.001)
		count+=1
	return layout

func propose(table: int) -> Vector2:
	if _held<0:return Vector2.ZERO
	if _plate_error(_dish(table,Vector2.ZERO,0),_plates)=="":return Vector2.ZERO
	for i in 8:
		var v := chair(i)
		if table!=HOME:v.x*=0.647
		if _plate_error(_dish(table,v,0),_plates)=="":return v
	return Vector2.ZERO

func line_up() -> Vector2:
	_packing = true
	var list := _line_up()
	var count := 0
	for j in list.size():
		if int(list[j].table)!=HOME:continue
		_dishes[j].transform = _dish_pose(list[j])
		count+=1
	return chair(mini(7,count))

func preview(table: int, pos: Vector2, steps: int) -> String:
	if _held<0:return "手里没有糕碟"
	var dish := _dish(table,pos,steps)
	var issue := _plate_error(dish,_line_up() if _packing and table==HOME else _plates)
	if not issue.is_empty():
		if is_instance_valid(_draft):_draft.hide()
		return issue
	if not is_instance_valid(_draft):_draft = _make_plate(dish)
	_draft.show()
	_draft.transform = _dish_pose(dish)
	return ""

func hide_preview() -> void:
	if _packing:
		for j in mini(_dishes.size(),_plates.size()):
			_dishes[j].transform = _dish_pose(_plates[j])
		_packing = false
	if is_instance_valid(_draft):
		_draft.visible = false
		_draft.queue_free()
		_draft = null

func nearby(p: Vector3,only_story: bool = false) -> Dictionary:
	if not p.is_finite():return {}
	var q := p-START
	var best := INF
	var result := {}
	for t in _targets:
		var id: String = t.id
		if only_story and not id.begins_with("story_"):continue
		var diff: Vector3 = t.p-q
		if absf(diff.y)>2.08 or absf(diff.x)>t.radius or absf(diff.z)>t.radius:continue
		if (id=="pod" and _harvested) or _gates.get(id,false):continue
		var d := Vector2(diff.x,diff.z).length()
		if d>t.radius:continue
		if id.begins_with("story_"):d+=5.0
		if id.begins_with("table_") and _held<0 and _last_dish(t.i)<0:continue
		if d>=best:continue
		if not id in GATES and id!="return":
			var dest: Vector3 = t.p
			dest.y = maxf(q.y+1.12,dest.y)
			if surface.obstructed(q+Vector3.UP*1.4,dest,id):continue
		result = t.duplicate()
		if id.begins_with("window_"):
			result.title = "合上花窗" if _opened[t.i] else "推窗借景"
		elif id.begins_with("table_") and _held<0:
			result.title = "捧起最后一碟"
		elif id.begins_with("story_") and _notes[t.i]:
			result.title = "重读 · "+str(t.title)
		elif id.begins_with("cook_") and flavors().has(t.i):
			result.title = str(library.terrain.courts[t.i].flavor)+"糕已做好"
		best = d
	return result

func _last_dish(table: int) -> int:
	for k in range(_plates.size()-1,-1,-1):
		if int(_plates[k].table)==table:return k
	return -1

func _sweeps(key: String, q: Vector3, idx: int) -> bool:
	var m: Dictionary = display.marks[key]
	var v: Vector3 = Basis(Vector3.UP,-float(m.a))*(q-m.v)
	var sign_z := -1.0 if idx%2==0 else 1.0
	return v.x> -0.442 and v.z*sign_z> -0.442 and Vector2(v.x,v.z).length()<3.064

func in_swing(q: Vector3) -> bool:
	if absf(q.y)>2.6:return false
	for key in _swing:
		if _sweeps(key,q,_keys.find(key)):return true
	return false

## 先按候选档中的扇角检查落点。此处只读，拒绝坏档时不动现有窗和角色，也不改变宿主开口权限。
func saved_stance(q:Vector3,data:Dictionary) -> String:
	if not q.is_finite() or absf(surface.floor_at(q)-q.y)>.05:return "存档脚下无支承"
	if surface.fixed_obstacle(q):return "存档落在固定实物内"
	for dir in [Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
		if absf(surface.floor_at(q+dir*(Ground.RADIUS*.89))-q.y)>.345:return "存档站位贴近断边"
	for j in _keys.size():
		var item:Dictionary=display.marks[_keys[j]]
		if q.distance_squared_to(item.v)>18.0:continue
		var b:=Basis(Vector3.UP,float(item.a)+(_angle(j) if data.windows[j] else 0.0))
		var leaf:Dictionary=surface.dynamic[_keys[j]].duplicate()
		leaf.inv=b.transposed()
		leaf.p=item.v+b*Vector3(1.3,1.35,0)
		if Ground._touch(leaf,q,Ground.RADIUS,1.68):return "存档落在窗扇内 "+_keys[j]
	for id in GATES:
		if _gates.get(id,false):continue
		var g:Dictionary=library.terrain.gates[id]
		var from_stop:=q-Ground.vec(g.stop)
		if from_stop.dot(Ground.vec(g.out))>-.468 and absf(from_stop.dot(Ground.vec(g.axis)))<6.1:return "存档越过未开终点 "+id
	return ""

func read_story(p: Vector3) -> Dictionary:
	var t := nearby(p,true)
	if t.is_empty():return {"kind":"none","text":"靠近食笺或旧物，再细看"}
	_notes[t.i] = true
	return {"kind":"note","text":library.terrain.stories[t.i][2],"index":int(t.i)}

## 所有交互重新按距离、视线及手持物判断，不接受客户端指定的远程目标。
func interact(p: Vector3) -> Dictionary:
	var t := nearby(p)
	if t.is_empty():return {"kind":"none","text":"再靠近些"}
	var id: String = t.id
	var idx: int = t.i
	if id=="return":
		return {"kind":"return","text":"归程钟"}
	if id in GATES:
		return {"kind":"turn","dir":-Ground.vec(library.terrain.gates[id].out),"text":"本段到此。沿石灯返园，途中可换道。"}
	if id=="pod":
		_harvested = true
		_refresh()
		weather.emit("take",display.marks.harvest_bowl.v+Vector3.UP*.636)
		return {"kind":"take","text":"莲子说「我们有八颗，想请八园的老友同席。」"}
	if id.begins_with("story_"):
		return read_story(p)
	if id.begins_with("window_"):
		if _swing.has(id):return {"kind":"wait","text":"窗扇正转动"}
		if _sweeps(id,p-START,idx):return {"kind":"wait","text":"退到窗扇能展开的地方"}
		_opened[idx] = not _opened[idx]
		var to := _angle(idx) if _opened[idx] else 0.0
		_swing[id] = {"t":0.0,"a":display.rotations[id],"b":to}
		return {"kind":"window","text":"花影入室" if _opened[idx] else "隔窗赏月"}
	if id.begins_with("cook_"):
		if not _harvested:return {"kind":"wait","text":"石埠桥头的莲房已经成熟"}
		if flavors().has(idx):return {"kind":"wait","text":"这一味已经做好，下一颗莲子留给别园"}
		if _held!=-1:_basket.append(_held)
		_held = idx
		_work_id = idx
		_work_timer = 0.67
		_refresh()
		weather.emit("cook",display.marks["basket_"+str(idx)].v+Vector3.UP*.291)
		return {"kind":"cook","text":str(library.terrain.craft[idx][1])+"  ·  随行 %d 碟"%(_basket.size()+1),"index":idx}
	if id.begins_with("table_"):
		if _held>=0:return {"kind":"arrange","table":idx,"text":"摆席"}
		if collect_from_table(p):
			return {"kind":"take","text":"捧起一碟，可以换席"}
	return {"kind":"none","text":"再靠近些"}

func place_plate(p: Vector3, table: int, pos: Vector2, steps: int) -> String:
	if _held<0:return "手里没有糕碟"
	if nearby(p).get("id","")!=_table(table):return "请回到席案旁"
	var dish := _dish(table,pos,steps)
	var layout := _line_up() if _packing and table==HOME else _plates
	var issue := _plate_error(dish,layout)
	if not issue.is_empty():return issue
	if _packing and table==HOME:_plates = layout
	_packing = false
	_plates.append(dish)
	_held = -1 if _basket.is_empty() else int(_basket.pop_front())
	hide_preview()
	_refresh()
	return ""
