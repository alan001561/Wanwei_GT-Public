extends Node3D

## 可拆模块。公开输入为岛内米，不读取玩家按键，不持有 Camera3D 或 WorldEnvironment。
signal changed(event: String, detail: String)
signal gate_changed(id: String, enabled: bool)
signal journey_ended
const REGION := "36_slatequay"
const VERSION := 1
const BASE := Vector3(-8192,-228,-12288)
const ROOT := "res://districts/glass_deep/36_slatequay/"
const GROUND := preload("res://districts/glass_deep/36_slatequay/36_ground.gd")
const STATIONS := ["take","steam","steam","share","home","home"]
const ACTIONS := ["扛起春笋","把笋放进笼屉","揭开竹盖","给船工分笋","放下带回的笋羹","存下这段旅程"]
const OBJECTIVES := ["沿灯阶下到半月埠","经船巷去竹汽蒸房","等笋熟，揭开笼盖","把热笋送到停桨饭堂","带一碗回到来时的灯下","一饭已聚，可继续逛埠"]
const TRAILS := ["","D36_37","D36_41","rainhall","under","fork_e","fork_s"]
const TRAIL_NAMES := ["送笋","东侧归程口","南侧归程口","听雨廊","桥下纤道","烧窑岔","分水埠"]
const REPLIES := [
	"“我还带着春天的露水呢。”　筐里轻轻晃了两下。",
	"竹屉接住了春笋。听见水声转轻，就可以开笼了。",
	"“趁现在，我最甜。”　热气里多了一点竹叶香。",
	"船工收了桨，空碗一只只盛满。给来时的灯下也留一份吧。",
	"一碗笋羹让旧埠有了新香。今夜，这盏灯会一直亮着。"
]
var layout: Dictionary
var ground := GROUND.new()
var town: Node3D
var view
var focus := BASE
var night := 0.18
var low_detail := false
var rain := 0.26
var wetness := 0.76
var stage := 0
var steam_left := 0.0
var notes: Array = []
var last_note:=""
var restored_error := ""
var return_guide := false
var trail := ""
var _adopted := false
var _spots := {}
var _links := {}
var _graph := {}
var _points := {}
var _stories := {}
var _guide_cache := {}
var _lengths := {}
var _carry_hook: Node3D
var _focus_cell := Vector2i(-9999,-9999)

func _ready() -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"data/36_layout.json"))
	town = Node3D.new()
	town.name = "36_街区"
	town.position = BASE
	add_child(town)
	ground.bind(town, layout)
	for id in layout.spots:
		_spots[id] = BASE + GROUND.v(layout.spots[id])
	for row in layout.story:
		_stories[row.id] = row
	for id in layout.nodes:
		_points[id] = GROUND.v(layout.nodes[id])
		_graph[id] = []
	for link in layout.links:
		_install_link(link)
	_adopted = true
	for id in ground.opening:
		ground.open(id,ground.opening[id])
	if DisplayServer.get_name()!="headless" or "--load-visuals" in OS.get_cmdline_user_args():
		bind_presentation(load(ROOT+"36_present.gd").new())
	set_focus(focus)

func bind_presentation(presenter) -> void:
	if view != null:
		return
	view = presenter
	town.add_child(view)
	view.install(self)
	if is_instance_valid(_carry_hook):view.follow_hand(_carry_hook)
	view.update_focus(focus-BASE,true)

func _install_link(link: Array) -> void:
	var a: String = link[1]
	var b: String = link[2]
	var curve := PackedVector3Array()
	var total := 0.0
	for item in link[4]:
		var p := GROUND.v(item)
		if not curve.is_empty():
			total += p.distance_to(curve[-1])
		curve.append(p)
	_graph[a].append([b,total])
	_graph[b].append([a,total])
	_links[a+"/"+b] = curve
	_lengths[a+"/"+b] = total
	var reverse := curve.duplicate()
	reverse.reverse()
	_links[b+"/"+a] = reverse

func _process(delta: float) -> void:
	if stage == 2 and steam_left > 0:
		steam_left = maxf(0,steam_left-delta)
		if steam_left == 0:
			changed.emit("ready","笼边起白汽了，轻轻开盖吧。")
	wetness = move_toward(wetness,clampf(rain*1.9,0.055,1.0),delta*(0.16 if rain>0.05 else 0.016))

# 九个冻结接口
func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus = p
	if not _adopted:
		return
	_focus_cell = Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))
	if view != null:
		view.update_focus(p-BASE,false)

func set_night(amount: float) -> void:
	if is_finite(amount):
		night = clampf(amount,0.0,1.0)

func set_low_detail(enabled: bool) -> void:
	if low_detail == enabled:
		return
	low_detail = enabled
	if view != null:
		view.update_focus(focus-BASE,true)

func floor_height(p: Vector3) -> float:
	var h := ground.sample(p-BASE)
	return h + BASE.y if h != -INF else -INF

func blocked(p: Vector3) -> bool:
	return ground.blocked(p-BASE)

func anchors() -> Array:
	var out := []
	for id in ["Spawn","Return","D36_37","D36_41"]:
		var node := get_node(NodePath(id)) as Marker3D
		var kind: String = "gate" if id.begins_with("D36") else id.to_lower()
		out.append({"id":id,"position":node.position,"kind":kind})
	for key in _spots:
		out.append({"id":REGION+"_"+key,"position":_spots[key],"kind":"interaction"})
	for id in _stories:
		out.append({"id":id,"position":BASE+GROUND.v(_stories[id].q),"kind":"story"})
	return out

func set_gate_open(id: String, enabled: bool) -> void:
	if not ground.opening.has(id):
		return
	ground.open(id,enabled)
	if view != null:
		view.sync_gates()
	gate_changed.emit(id,enabled)

func snapshot() -> Dictionary:
	return {"owner":REGION,"schema":VERSION,"stage":stage,"steam":steam_left,
		"notes":notes.duplicate(),"rain":rain,"damp":wetness,"night":night,"guide":return_guide,"trail":trail}

static func _range_valid(value: Variant, lo: float, hi: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= lo and value <= hi

func validate(state: Dictionary) -> String:
	for field in ["owner","schema","stage","steam","notes","rain","damp","night","guide"]:
		if not state.has(field):
			return "缺字段 "+field
	if not state.owner is String or state.owner != REGION:
		return "归属错误 owner"
	if not _range_valid(state.schema,VERSION,VERSION):
		return "版本错误 schema"
	if not _range_valid(state.stage,0,5) or float(state.stage)!=floorf(state.stage):
		return "进度错误 stage"
	if not _range_valid(state.steam,0,4.8) or (state.stage!=2 and state.steam>0):
		return "蒸制错误 steam"
	for field in ["rain","damp","night"]:
		if not _range_valid(state[field],0,1):
			return "天气错误 "+field
	if not state.guide is bool:
		return "引导错误 guide"
	if state.has("trail") and (not state.trail is String or not state.trail in TRAILS):
		return "目的地错误 trail"
	if not state.notes is Array or state.notes.size()>_stories.size():
		return "记录错误 notes"
	var found := {}
	for item in state.notes:
		if not item is String or not _stories.has(item) or found.has(item):
			return "记录无效或重复 notes"
		found[item] = true
	return ""

func restore(state: Dictionary) -> void:
	restored_error = validate(state)
	if not restored_error.is_empty():
		return
	stage = int(state.stage)
	steam_left = state.steam
	notes = state.notes.duplicate()
	last_note=""
	rain = state.rain
	wetness = state.damp
	night = state.night
	return_guide = state.guide
	trail = state.get("trail","")
	if view != null:
		view.effects.dry(12.)
		view.effects._impression=0
		view.sync_story(true)
	changed.emit("restore","已回到上次停步处。")

# 独立体验与可由宿主调用的语义操作
func bind_carry_hook(hook: Node3D) -> void:
	# 只跟随宿主提供的挂点。人物、输入与动画仍归宿主。
	_carry_hook=hook
	if view!=null:view.follow_hand(hook)

func spot(id: String) -> Vector3:
	return _spots.get(id, BASE)

func film_at(local: Vector3) -> float:
	# 与水膜生成器用同一组长短轴和不规则岸线。返回入口相对高度。
	for j in range(layout.puddles.size()):
		var pool: Dictionary=layout.puddles[j]
		var q: Vector3=GROUND.v(pool.q)
		var v:=local-q
		if absf(v.y)>.107 or absf(v.x)>pool.rx*1.25 or absf(v.z)>pool.rz*1.25:continue
		var norm:=Vector2(v.x/pool.rx,v.z/pool.rz)
		var a:=norm.angle()
		var scale36:=1.+.132*sin(a*3+j)+.032*cos(a*7-j*3)+.062*sin(a*9)
		var r:=norm.length()/scale36
		if r<=1.:return q.y+.009+(.013+.004*sin(a*4+r*11))*(1.-r*r)
	return -INF

func current_goal() -> String:
	if return_guide:return "循着回程灯回到青砖埠"
	if not trail.is_empty():return "沿朱线去"+trail_title()
	return OBJECTIVES[stage]

func trail_title() -> String:
	if return_guide:return "回埠"
	if trail=="" and stage==5:return "归灯庭"
	return TRAIL_NAMES[TRAILS.find(trail)]

func next_trail() -> void:
	trail=TRAILS[(TRAILS.find(trail)+1)%TRAILS.size()]
	return_guide=false

func check_arrival(p: Vector3) -> bool:
	if return_guide or trail.is_empty() or trail.begins_with("D36_"):return false
	if not _within(p,goal_position(),2.4):return false
	var arrived:=trail_title()
	trail=""
	changed.emit("guide","已到"+arrived+"。去留随意，埠图上还可以另选去处。")
	return true

func goal_key() -> String:
	if return_guide:return "home"
	return trail if not trail.is_empty() else STATIONS[stage]

func goal_position() -> Vector3:
	if not return_guide and not trail.is_empty():return BASE+_points[trail]
	return _spots[goal_key()]

func _within(a: Vector3,b: Vector3,r: float) -> bool:
	return absf(a.y-b.y)<1.13 and a.distance_squared_to(b)<r*r

func prompt(p: Vector3,inspect_only := false) -> Dictionary:
	if not inspect_only:
		var id: String = STATIONS[stage]
		if _within(p,_spots[id],2.64):
			var text: String = ACTIONS[stage]
			if stage==2 and steam_left>0:
				text = "听笼里的水声  ·  %d 秒" % ceili(steam_left)
			return {"id":id,"label":text,"action":"meal"}
		if _within(p,_spots.home,2.23):
			return {"id":"home","label":"存下旅程，在埠边歇脚","action":"rest"}
		for g in layout.gates:
			var target := BASE+GROUND.v(g.center)-GROUND.v(g.out)*10.0
			if not ground.opening[g.id] and _within(target,p,3.7):
				return {"id":g.id,"label":"查看返程路标","action":"edge"}
	var nearest := 2.62*2.62
	var item := {}
	for id in _stories:
		var row: Dictionary = _stories[id]
		var q := BASE+GROUND.v(row.q)
		var gap := p.distance_squared_to(q)
		if gap<nearest and absf(q.y-p.y)<1.22:
			item = {"id":id,"label":row.title,"action":"note"}
			nearest = gap
	return item

func interact(p: Vector3,inspect_only := false) -> String:
	var detail := prompt(p,inspect_only)
	if detail.is_empty():
		return ""
	match detail.action:
		"edge":
			trail=""
			return_guide = true
			changed.emit("guide","沿原路折回，循着埠灯可返回起点。旅途的另一侧由宿主开启。")
			return "guide"
		"note":
			last_note=detail.id
			if not notes.has(detail.id):
				notes.append(detail.id)
			changed.emit("note",_stories[detail.id].text)
			return "note"
		"meal":
			if stage < 5:
				if stage==2 and steam_left>0:
					changed.emit("wait","再等一会儿，笋衣里还含着一口水。")
					return "wait"
				var result: String = REPLIES[stage]
				stage += 1
				steam_left = 4.8 if stage==2 else 0.0
				return_guide = false
				trail=""
				if view != null:
					view.sync_story(false)
				changed.emit("meal",result)
				return "meal"
	return_guide = false
	trail=""
	journey_ended.emit()
	return "rest"

func _distances(target: String) -> Array:
	if _guide_cache.has(target):
		return _guide_cache[target]
	var cost := {target:0.0}
	var next := {}
	var todo := [target]
	while not todo.is_empty():
		var k: String = todo.pop_front()
		for edge in _graph[k]:
			var alt: float = cost[k]+edge[1]
			if alt < cost.get(edge[0],INF):
				cost[edge[0]]=alt
				next[edge[0]]=k
				todo.append(edge[0])
	_guide_cache[target]=[cost,next]
	return _guide_cache[target]

func guide_line(p: Vector3) -> PackedVector3Array:
	# 先投到最近街段，避免桥上指向下方纤道。让路径沿弯道而非穿过岩层。
	var q := p-BASE
	var id: String = {"take":"quay","home":"back"}.get(goal_key(),goal_key())
	if not _guide_cache.has(id):
		_distances(id)
	var data: Array = _guide_cache[id]
	var path := PackedVector3Array()
	var best := INF
	var remaining := INF
	var last := ""
	for link in layout.links:
		var a: String = link[1]
		var b: String = link[2]
		if not data[0].has(a):
			continue
		var curve: PackedVector3Array = _links[a+"/"+b]
		var s := 0.0
		for j in range(1,curve.size()):
			var r := Geometry3D.get_closest_point_to_segment(q,curve[j-1],curve[j])
			var gap := q.distance_squared_to(r)+pow(q.y-r.y,2.0)*3.0
			var shared:=path.size()>1 and path[1].distance_squared_to(r)<.0025
			if gap < best or shared:
				var t := s+curve[j-1].distance_to(r)
				var len_all: float = _lengths[a+"/"+b]
				var via_a: float=data[0][a]+t
				var via_b: float=data[0][b]+len_all-t
				# 饭堂、回巷和烧窑长街共用桥头几米引道。投点重合时比较两端余程。
				if shared and minf(via_a,via_b)>=remaining:
					s+=curve[j-1].distance_to(curve[j])
					continue
				remaining=minf(via_a,via_b)
				best=gap
				path=PackedVector3Array([q,r])
				if via_a < via_b:
					last=a
					for k in range(j-1,-1,-1):
						path.append(curve[k])
				else:
					last=b
					path.append_array(curve.slice(j))
			s+=curve[j-1].distance_to(curve[j])
	var watchdog := _graph.size()+1
	while last!=id and data[1].has(last) and watchdog>0:
		var n: String = data[1][last]
		path.append_array(_links[last+"/"+n])
		last=n
		watchdog-=1
	# 地图始终使用埠内相对米。长路端点已经在折线末端，不经岛内大坐标往返舍入。
	var finish: Vector3=_points[trail] if not return_guide and not trail.is_empty() else GROUND.v(layout.spots[goal_key()])
	if path.is_empty() or path[-1]!=finish:path.append(finish)
	return path
