extends Node3D

## 业务根与演示解耦。岛内米制，仅下属几何节点以谷口为局部原点。
const Land=preload("38_land.gd")
const Forms=preload("38_forms.gd")
const Gallery=preload("38_gallery.gd")
const Harvest=preload("38_harvest.gd")
const NS:=Harvest.NS
const O:=Land.ORIGIN
signal changed(result:Dictionary)

var land:=Land.new()
var forms:=Forms.new()
var gallery:=Gallery.new()
var harvest:=Harvest.new()
var gates:={"D37_38":false,"D38_39":false,"D38_43":false}
var gates_visual:={}
var gates_physics:={}
var focus:=O
var night:=0.
var rain:=0.
var wind:=.44
var low_detail:=false
var points:=[]
var _active:=false
var _world:Node3D
var last_error:=""

func _ready():
	_world=get_node("38_谷地")
	gallery.build(_world,land,forms)
	_collision()
	_signs()
	_active=true
	gallery.request(focus-O,low_detail,harvest.data,true)
	gallery.climate(night,rain,wind)

func _collision():
	var floors:=StaticBody3D.new()
	floors.name="38_行走层"
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(land.triangles)
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	floors.add_child(collision)
	_world.add_child(floors)
	var obstacles:=StaticBody3D.new()
	obstacles.name="38_足边实物"
	obstacles.collision_layer=2
	_world.add_child(obstacles)
	for b in land.barriers:
		var h:float=b[2]
		if h<=.0:
			continue
		var obj:=CollisionShape3D.new()
		obj.name="38_"+str(b[3])
		if b[4]:
			var cyl:=CylinderShape3D.new()
			cyl.radius=b[1].x
			cyl.height=h
			obj.shape=cyl
		else:
			var box:=BoxShape3D.new()
			box.size=Vector3(b[1].x*2.,h,b[1].y*2.)
			obj.shape=box
		obj.position=b[0]+Vector3.UP*h*.5
		obj.rotation.y=b[5]
		obstacles.add_child(obj,true)
	for id in Land.GATES:
		var g=Land.GATES[id]
		var pos:Vector3=g[0]-g[1]*10.
		var angle:=PI*.5 if g[1].x!=0 else 0.
		var obj:=forms.make("limit_1" if low_detail else "limit_0",_world,pos,angle)
		obj.visible=not gates[id]
		gates_visual[id]=obj
		var fence:=CollisionShape3D.new()
		fence.name="38_旅途终点_"+id
		var box:=BoxShape3D.new()
		box.size=Vector3(12.,7.,.06)
		fence.shape=box
		fence.position=pos+Vector3.UP*3.5
		fence.rotation.y=angle
		fence.disabled=gates[id]
		obstacles.add_child(fence)
		gates_physics[id]=fence

func _station(key:String,label:String,site:Vector3,reach:float,kind:String="craft"):
	points.append({"id":NS+key,"label":label,"position":site+O,"reach":reach,"kind":kind})

func _signs():
	_station("peach","采檐下的绯桃",Land.PEACH+forms.hook("tree02_0","采摘接枝")-Vector3.UP*.15,1.91,"fruit")
	_station("pear","采高枝的秋梨",Land.PEAR+forms.hook("tree11_0","采摘接枝")-Vector3.UP*.15,1.8,"fruit")
	for k in Harvest.SMALL.size():
		var key:String=Harvest.SMALL[k]
		_station(key,"尝一口"+Harvest.SPECIES[k+2],gallery.specimens[key].position-Vector3.UP*.14,1.65,"sample")
	_station("wash","用泉水洗选",Vector3(2.52,1.,-12.54),1.49)
	_station("cut","在青砧上切片",Vector3(5,.93,-12.54),1.49)
	_station("sun","铺入双层晒屉",Vector3(7.48,1.1,-12.54),1.53)
	for j in range(1,4):
		var k:String=["","tea","nectar","seeds"][j]
		_station(k,["","尝一盏茶","尝桂花蜜","留一把种"][j],Land.SHOP[j]+Vector3(-1.62,1.,-1.55).rotated(Vector3.UP,Land.ROT[j]),1.84,"rest")
	_station("calendar","翻一页花历",Land.SHOP[1]+Vector3(1.62,1.14,-1.55).rotated(Vector3.UP,Land.ROT[1]),1.96,"rest")
	_station("springwell","听桥下的泉声",Vector3(-.23,1.,-34.1),2.25,"rest")
	_station("feast","看看留客食案",Vector3(-9.4,1.,28.15),1.48,"rest")
	_station("return","在归雁案留档归程",Land.RETURN_BOOK+Vector3.UP*.075,2.86,"return")
	for i in Harvest.NOTES.size():
		var item=Harvest.NOTES[i]
		_station("note%02d"%i,"读信 · "+item[0],item[1]+Vector3.UP*.85,1.63,"story")
	for id in Land.GATES:
		var g=Land.GATES[id]
		_station("end/"+id,"此行至此，沿路回园",g[0]-g[1]*10.+Vector3.UP,3.53,"end")

func set_focus(p:Vector3):
	if not p.is_finite():
		return
	focus=p
	if _active:
		gallery.request(p-O,low_detail,harvest.data)

func set_night(amount:float):
	night=clampf(amount,0.,1.)
	if _active:
		gallery.climate(night,rain,wind)

func set_low_detail(enabled:bool):
	if low_detail==enabled:
		return
	low_detail=enabled
	if _active:
		for id in gates_visual:
			gates_visual[id].mesh=forms.mesh("limit_1" if enabled else "limit_0")
		gallery.request(focus-O,low_detail,harvest.data,true)
		gallery.climate(night,rain,wind)

func floor_height(p:Vector3) -> float:
	if not p.is_finite():
		return -INF
	return O.y+land.at(p-O)

func blocked(p:Vector3) -> bool:
	return not p.is_finite() or land.obstructed(p-O,gates)

func anchors() -> Array:
	var result:=[{"id":NS+"spawn","kind":"spawn","position":$Spawn.position},{"id":NS+"return","kind":"return","position":$Return.position}]
	for id in Land.GATES:
		result.append({"id":id,"position":get_node(id).position,"kind":"gate","out":Land.GATES[id][1],"open":gates[id]})
	for point in points:
		if point.kind!="return":
			result.append(point.duplicate(true))
	return result

func set_gate_open(id:String,enabled:bool):
	if not gates.has(id):
		return
	gates[id]=enabled
	if _active:
		gates_visual[id].visible=not enabled
		gates_physics[id].set_deferred("disabled",enabled)

func snapshot() -> Dictionary:
	return harvest.snapshot()

func restore(state:Dictionary) -> bool:
	var ok:=harvest.restore(state)
	last_error=harvest.error
	if ok and _active:
		gallery.request(focus-O,low_detail,harvest.data)
	return ok

func weather(water:float,air:float):
	rain=clampf(water,0.,1.)
	wind=clampf(air,0.,1.8)
	if _active:
		gallery.climate(night,rain,wind)

func step(from:Vector3,delta:Vector3) -> Vector3:
	# 长帧也分成足宽以内的小段，严防越门及跨级。
	var count:=maxi(1,ceili(delta.length()/.135))
	var d:=delta/count
	var p:=from
	for j in count:
		for attempt in [d,Vector3(d.x,0,0),Vector3(0,0,d.z)]:
			if attempt.length_squared()<.00000001:
				continue
			var q:Vector3=p+attempt
			var y:=floor_height(q)
			if not is_finite(y) or y-p.y>.211 or y-p.y<-.32:
				continue
			q.y=y
			if blocked(q):
				continue
			p=q
			break
	return p

func target(p:Vector3) -> Dictionary:
	var best:={}
	var nearest:=INF
	var eye:=p+Vector3.UP*1.21
	for item in points:
		var id:String=item.id
		if item.kind=="end" and gates[id.get_slice("/",2)]:
			continue
		if item.kind=="fruit" and (harvest.data.picked.has(id) or harvest.data.season!=0):
			continue
		if item.kind=="sample" and (harvest.data.tasted.has(id) or harvest.data.season!=0):
			continue
		if id==Harvest.HIGH and absf(p.y-(O.y+2.55))>.12:
			continue
		var d:float=eye.distance_to(item.position)
		if d>item.reach or absf(eye.y-item.position.y)>1.12:
			continue
		if item.kind=="story":
			d+=.28
		if item.kind=="craft":
			d-=.12
		if d<nearest and _in_sight(eye,item.position):
			best=item.duplicate()
			nearest=d
	if best.get("id","")==NS+"sun" and harvest.data.phase==4:
		best.label="收起蜜脯" if harvest.data.dry>=Harvest.DRY_TIME else "看看火候"
	return best

func _in_sight(a:Vector3,b:Vector3) -> bool:
	var l:=a.distance_to(b)
	if l<.9:
		return true
	var count:=ceili((l-.77)/.11)
	for i in count:
		var p:=a.move_toward(b,i*.11)
		if land.solid(p-O,.01,.042):
			return false
	return true

func use_near(p:Vector3) -> Dictionary:
	var point:=target(p)
	if point.is_empty():
		return {}
	var id:String=point.id
	if point.kind in ["end","return"]:
		return {"id":id,"kind":point.kind,"changed":false,"text":point.label,"sound":"turn"}
	var result:=harvest.action(id)
	result.kind=point.kind
	if result.changed:
		gallery.action(result.sound)
		gallery.request(focus-O,low_detail,harvest.data)
		changed.emit(result)
	return result

func _process(delta:float):
	if not _active:
		return
	if harvest.tick(delta):
		changed.emit({"id":NS+"dry","text":"晒屉里泛起蜜色，可以收了。","sound":"give","changed":true})
	if harvest.data.phase==4:
		gallery.cure(harvest.data.dry)
	gallery.animate(delta)
