extends Node3D
## 玉乳飞瀑。本场景只接受岛内米制坐标。镜头、输入、档案文件和环境全部属于演示层。

signal changed(reason: String)
signal cue(sound: String, origin: Vector3)
signal travel_pose(pose: String, ratio: float, point: Vector3, hand_target: Vector3)

const Index := preload("31_surface_index.gd")
const Book := preload("31_book.gd")
const Data := preload("art/31_district.res")
const SHIFT := Vector3(-8192,0,8192)
const PREFIX := "31_jadefalls/"
const SHADERS := {
	"surface":preload("shaders/31_surface.gdshader"),
	"deep_slate_01":preload("shaders/31_surface.gdshader"),
	"pool":preload("shaders/31_pool.gdshader"),
	"fall":preload("shaders/31_fall.gdshader"),
	"foam":preload("shaders/31_foam.gdshader"),
	"haze":preload("shaders/31_haze.gdshader")
}
var atlas: Dictionary=Data.atlas
var book=Book.new()
var surface=Index.new(Data)
var gates := {"D31_32":false,"D26_31":false}
var materials: Dictionary={}
var parts: Dictionary={}
var doors: Dictionary={}
var removable: Array=[]
var lamps: Array=[]
var actions: Array=[]
var markers: Array=[]
var night:=0.0
var low_detail:=false
var focus:=Vector3(-8192,-228,8192)
var last_detail_focus:=Vector3.INF
var station := 0.0
var slide := 0.0
var installed:=false
var landmark_count:=0
var live_decorations:=0
var _land: Node3D

static func point(q) -> Vector3:
	return Vector3(q[0],q[1],q[2])+SHIFT

func place(key: String) -> Vector3:
	return point(atlas.places[key])

func _ready() -> void:
	_land=get_node("31_岛内")
	for key in SHADERS:
		var mat:=ShaderMaterial.new()
		mat.shader=SHADERS[key]
		mat.resource_name="31_"+key if key!="deep_slate_01" else key
		materials[key]=mat
	_body("31_台面",1,Data.floor_faces)
	_body("31_岩壳",2,Data.cliff_faces)
	for row in atlas.instances:
		var lod:=int(row[4])
		if lod==1 or (lod==2 and row[0]=="引路灯"):
			removable.append({"row":row,"center":point(row[1]),"node":null})
		else:
			_model(row)
		if row[0]=="引路灯":
			lamps.append(point(row[1])+Basis(Vector3.UP,float(row[2]))*Vector3(.708,1.837,0)*float(row[3]))
	for id in gates:
		_gate_collision(id)
	_build_actions()
	installed=true
	set_night(night)
	set_low_detail(low_detail)
	for id in gates:
		set_gate_open(id,gates[id])
	_sync()
	set_focus(focus)

func _body(title: String,layer: int,faces: PackedVector3Array) -> void:
	var body:=StaticBody3D.new()
	body.name=title
	body.collision_layer=layer
	body.collision_mask=0
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	body.add_child(collision)
	_land.add_child(body)

func _model(row: Array) -> MeshInstance3D:
	var key: String=row[0]
	var kind: String=Data.shaders[key]
	var level:=int(row[4])
	var tag: String=row[5]
	if key.begins_with("窟口·"):
		kind="deep_slate_01"
	var node:=MeshInstance3D.new()
	node.name="31_%04d_"%landmark_count+key
	landmark_count+=1
	node.mesh=Data.models[key]
	node.material_override=materials[kind]
	node.transform=Transform3D(Basis(Vector3.UP,float(row[2])).scaled(Vector3.ONE*float(row[3])),Index.vec(row[1]))
	if kind!="surface" or level>0:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var distance:=0.0
	if key in atlas.masters:
		distance=284. if key in ["岩锚","引路灯"] else 136.
		if key in ["合席茶庐","晒盐间","温瓮窑","结索坊","闻钟阁","涌泉豆坊"]:
			distance=660.
	elif key.begins_with("岩脊") or key.begins_with("岩柱"):
		distance=705.
	node.set_meta("_31_range",distance)
	node.set_meta("_31_lod",level)
	if distance>0:
		node.visibility_range_end=distance*(.66 if low_detail else 1.)
		node.visibility_range_end_margin=9.
	if not tag.is_empty():
		parts[tag]=node
	_land.add_child(node)
	return node

func _gate_collision(id: String) -> void:
	var forward:=Index.vec(atlas.gates[id].facing)
	var body:=StaticBody3D.new()
	body.name="31_止步_"+id
	body.position=place(id)-SHIFT-forward*9.51+Vector3.UP*3.5
	body.collision_layer=4
	body.collision_mask=0
	var panel:=BoxShape3D.new()
	panel.size=Vector3(.13,7.,12.) if forward.x>0.5 else Vector3(12.,7.,.13)
	var shape:=CollisionShape3D.new()
	shape.shape=panel
	body.add_child(shape)
	_land.add_child(body)
	doors[id]=shape

# ---------- GT-D1.0 九项岛内接口 ----------

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	focus=p
	if not installed or (last_detail_focus.is_finite() and p.distance_squared_to(last_detail_focus)<36.):
		return
	last_detail_focus=p
	for entry in removable:
		var radius:=57. if entry.row[4]==1 else 149.
		if low_detail:
			radius=0. if entry.row[4]==1 else 79.
		var d2:=p.distance_squared_to(entry.center)
		if entry.node==null and d2<radius*radius:
			entry.node=_model(entry.row)
			live_decorations+=1
		elif entry.node!=null and (radius==0.0 or d2>(radius+13.)*(radius+13.)):
			entry.node.free()
			entry.node=null
			live_decorations-=1

func set_night(amount: float) -> void:
	night=clampf(amount,0.,1.) if is_finite(amount) else 0.
	for mat in materials.values():
		mat.set_shader_parameter("night",night)

func set_low_detail(enabled: bool) -> void:
	low_detail=enabled
	for mat in materials.values():
		mat.set_shader_parameter("lean",enabled)
	if not installed:
		return
	for node in _land.get_children():
		if not node is MeshInstance3D:
			continue
		var d: float=node.get_meta("_31_range",0.)
		if d>0.:
			node.visibility_range_end=d*(.66 if enabled else 1.)
		if node.get_meta("_31_lod",0)==2 and node.name.contains("瀑缘"):
			node.visible=not enabled
		if node.name.contains("天光·") or node.name.contains("岸生·"):
			node.visible=not enabled
	last_detail_focus=Vector3.INF
	set_focus(focus)

func floor_height(p: Vector3) -> float:
	return surface.floor_at(p)

func blocked(p: Vector3) -> bool:
	var h: float=floor_height(p)
	if not is_finite(h) or p.y-h>2.6:
		return true
	if not surface.obstacle(p).is_empty():
		return true
	for id in gates:
		if gates[id]:
			continue
		var q:=p-place(id)
		var g: Dictionary=atlas.gates[id]
		if q.dot(Index.vec(g.facing))>=-9.87 and absf(q.dot(Index.vec(g.axis)))<6.31:
			return true
	return false

func anchors() -> Array:
	if markers.is_empty():
		_build_actions()
	return markers.duplicate(true)

func set_gate_open(id: String,enabled: bool) -> void:
	if not gates.has(id):
		return
	gates[id]=enabled
	if doors.has(id):
		doors[id].disabled=enabled
		parts["gate/"+id].visible=not enabled

func snapshot() -> Dictionary:
	return book.snapshot()

func restore(state: Dictionary) -> void:
	book.restore(state)
	if installed:
		_sync()
	changed.emit("restore")

# ---------- 环境变化和交互锚点 ----------

func _sync() -> void:
	for i in 3:
		parts["rope/"+str(i)].visible=book.marked("ropes",i)
	parts.shared.visible=book.values.served
	parts.curd.visible=book.values.curd and not book.values.served
	parts.filled.visible=book.values.water
	var wetness:=.79 if book.values.water else .25
	for mat in materials.values():
		mat.set_shader_parameter("wet",wetness)
	set_lift(float(book.values.basket_low))
	set_slider(0.)

func set_lift(t: float) -> void:
	station=clampf(t,0.,1.)
	var p:=Index.vec(atlas.hoist.high).lerp(Index.vec(atlas.hoist.low),station)
	parts.basket.position=p
	parts.filled.position=p
	parts.line.scale=Vector3(1,4.11+(Index.vec(atlas.hoist.high).y-p.y)-2.61,1)
	parts.wheel.rotation.x=station*241.733

func set_slider(t: float) -> void:
	slide=clampf(t,0.,1.)
	parts.car.position=path_point(atlas.zip.line,slide)-SHIFT

func path_point(path: Array,t: float) -> Vector3:
	var a:=clampf(t,0.,1.)*(path.size()-1)
	var i:=mini(floori(a),path.size()-2)
	return point(path[i]).lerp(point(path[i+1]),a-i)

func rope_landing(i: int) -> Vector3:
	# 第三台原定落点压在看云台凳沿。穿过两桩后贴右侧换脚，不改桩、岩沿和凳子的实体。
	var r: Dictionary=atlas.action_paths[i]
	var nominal:=point(r.end)
	if not blocked(nominal):
		return nominal
	var inward:=(place(r.hi)-point(r.head)).normalized()
	var right:=inward.cross(Vector3.UP)
	for side in [1.,-1.]:
		var choice:=nominal+right*(2.19*float(side))+inward*1.41
		if not blocked(choice) and not in_water(choice) and absf(floor_height(choice)-nominal.y)<.05:
			return choice
	return place(r.hi)

func _add_action(id: String,kind: String,p: Vector3,n: int,label: String,radius:=2.75) -> void:
	var row:={"id":PREFIX+id,"kind":kind,"position":p,"index":n,"title":label,"radius":radius}
	actions.append(row)
	markers.append(row.duplicate())

func _build_actions() -> void:
	if not markers.is_empty():
		return
	markers.append({"id":PREFIX+"spawn","kind":"spawn","position":place("桥头")})
	_add_action("return","return",place("归碗"),0,"归碗处",2.46)
	for id in gates:
		var g: Dictionary=atlas.gates[id]
		markers.append({"id":id,"kind":"gate","position":place(id),"facing":Index.vec(g.facing)})
		_add_action("end/"+id,"gate",place(id)-10.*Index.vec(g.facing),0,g.title,3.41)
	for i in 3:
		var r: Dictionary=atlas.action_paths[i]
		_add_action("climb/"+str(i),"climb",point(r.start),i,r.label,3.24)
		_add_action("lower/"+str(i),"lower",rope_landing(i),i,r.label,3.06)
	for i in 2:
		_add_action("lift/"+str(i),"lift",point(atlas.hoist.start if not i else atlas.hoist.end),i,
			"桥上绞盘" if not i else "瀑脚水篓",3.93)
	_add_action("zip","zip",point(atlas.zip.start),0,"天蚕滑索",3.29)
	for i in atlas.huts.size():
		var h: Dictionary=atlas.huts[i]
		_add_action("hut/"+h.verb,"hut",point(h.action),i,h.label,2.34)
	for i in atlas.rests.size():
		var r: Dictionary=atlas.rests[i]
		_add_action("rest/"+str(i),"rest",point(r.action),i,r.label,2.64)
	for i in atlas.stories.size():
		var e: Dictionary=atlas.stories[i]
		_add_action("story/"+str(i),"story",point(e.p),i,e.label,2.31)

func nearest(p: Vector3) -> Dictionary:
	var best: Dictionary={}
	var distance:=INF
	for row in actions:
		if row.kind=="gate" and gates.get(row.id.get_file(),false):
			continue
		var d:=p.distance_to(row.position)
		if d<distance and d<=row.radius and absf(p.y-row.position.y)<1.76:
			best=row
			distance=d
	return best

func description(row: Dictionary) -> String:
	if row.is_empty():
		return ""
	match row.kind:
		"rest":return "坐一坐，记住归处"
		"story":return "细看"+row.title
		"climb":return "攀缘上行" if book.marked("ropes",row.index) else "系上"+row.title
		"lower":return "沿索下行" if book.marked("ropes",row.index) else "在上桩系绳"
		"zip":return "握住滑梭，回到瀑脚"
		"lift":
			if int(book.values.basket_low)!=row.index:
				return "摇铃召回吊篮"
			return "随篮回桥上" if row.index==1 else "下放吊篮送水"
		"gate":return "查看返程路"
		"return":return "保存并结束本地旅程"
		"hut":
			if row.index==0 and book.values.served:
				return "看看留给后来人的碗"
			if row.index==5 and book.values.curd:
				return "收好温碗"
			return ["摆下两碗豆花","晒一把石花","添一把炭","试一试绳结","敲一声晚钟","汲清泉，点豆花"][row.index]
	return ""

func transact(row: Dictionary) -> String:
	var k: int=row.index
	var line: String=""
	var sound:="hook"
	match row.kind:
		"climb","lower":
			book.mark("ropes",k)
			line=row.title+"已系牢。拉一拉，再握绳出发。"
		"rest":
			book.mark("rests",k)
			book.values.camp=k
			line="在"+row.title+"歇脚。落水后会回到这里。"
			sound="rest"
		"story":
			book.mark("stories",k)
			line=atlas.stories[k].text
			sound="porcelain"
		"hut":
			book.mark("rooms",k)
			line=["茶庐备着空席。登顶去涌泉豆坊，尝一碗刚醒的豆花吧。",
				"盐筛轻响。薄薄一层石花在笼边晒白了。","温瓮咕噜噜，冷下来的泉水又暖了。",
				"湿麻拧成三股，一拉就紧。","钟声穿过岩孔，远处又回了一声。",
				"豆花醒啦。她想把头一勺留给桥下的挑泉人。"][k]
			sound=["porcelain","rest","porcelain","hook","chime","porcelain"][k]
			if k==5:
				if book.values.curd:
					line="豆花已经装好了。沿天蚕架滑回瀑脚，吊篮通往茶庐。"
				book.values.curd=true
			if k==0 and book.values.curd:
				if book.values.served:
					line="那碗还温着。小桌上又多了一双等人的筷子。"
				else:
					book.values.served=true
					line="一碗随身，一碗留在茶庐。泉水和豆花，今夜都有人作伴。"
					sound="meal"
		"lift":
			book.values.basket_low=(k==0)
			if k==0:
				book.values.water=true
				line="水到瀑脚了。向西找滴苔索，或沿橙湾缓行。"
			else:
				line="已到桥尾。过桥往西就是合席茶庐。"
			sound="splash" if k==0 else "hook"
		"gate":
			line=row.title+"抵达本区尽头。循灯原路返回，或沿送陶横谷折返。"
			sound="chime"
	_sync()
	changed.emit(row.id)
	cue.emit(sound,row.position)
	return line

func safe_camp() -> Vector3:
	if book.values.camp<0:
		return place("桥头")
	return point(atlas.rests[book.values.camp].action)

func in_water(p: Vector3) -> bool:
	if p.y< -354.87:
		return true
	for pool in atlas.volumes:
		var q:=p-point(pool.center)
		if q.y>.22 or q.y< -8.:
			continue
		if Vector2(q.x/pool.rx,q.z/pool.rz).length_squared()<1.:
			return true
	return false

func nearest_lights(p: Vector3,count: int) -> Array:
	var candidates: Array=[]
	for q in lamps:
		if p.distance_squared_to(q)<450.:
			candidates.append(q)
	candidates.sort_custom(func(a,b):return p.distance_squared_to(a)<p.distance_squared_to(b))
	return candidates.slice(0,mini(count,candidates.size()))
