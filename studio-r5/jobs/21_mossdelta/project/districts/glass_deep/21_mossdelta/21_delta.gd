extends Node3D
## 21_mossdelta。接口只接受岛内米，泽心子树负责局部精度。无相机、环境、输入与磁盘副作用。
const Land = preload("21_land.gd")
const Kit = preload("21_mesh.gd")
const Water = preload("21_watershed.gd")
const Court = preload("21_court.gd")
const Catch = preload("21_catch.gd")
const Shoal = preload("21_shoal.gd")
const OWNER := "21_mossdelta"
const LIMIT := 1.08
const O := Land.O
const SHORT := [Vector2(0,0),Vector2(-2.56,-12),Vector2(-3.45,-21.1),Vector2(-3.6,-27.),Vector2(-2.5,-31.5),Vector2(1.7,-36.),Vector2(3.7,-46.),Vector2(3.,-51.)]
const COOK := [Vector2(-3.45,-21.1),Vector2(-3.6,-27.),Vector2(-2.5,-31.5),Vector2(1.7,-36.),Vector2(12.,-36.),Vector2(21.6,-43.),Vector2(23.,-53.),Vector2(23.,-58.)]
const HIGH := [Vector2(23.,-58.),Vector2(23.,-53.),Vector2(17.,-53.),Vector2(15.6,-65.),Vector2(19.6,-72.),Vector2(19.6,-78.),Vector2(-26.6,-78.),Vector2(-26.6,-74.),Vector2(-21.,-63.),Vector2(-19.8,-43.),Vector2(-16.6,-23.),Vector2(-13.7,-10.),Vector2(-10.,-1.),Vector2(-4.,0.),Vector2(-1.78,5.1),Vector2(-1.72,7.62)]
const APPROACH := {
	"D21_22":[Vector2(0,0),Vector2(21.,0.),Vector2(40.,12.),Vector2(89.,12.),Vector2(93.,-18.),Vector2(114.,-36.),Vector2(144.,-36.)],
	"D16_21":[Vector2(0,0),Vector2(22.,0.),Vector2(33.,-29.),Vector2(32.,-77.),Vector2(32.,-144.)],
	"D21_26":[Vector2(0,0),Vector2(24.,2.),Vector2(32.,51.),Vector2(32.,90.),Vector2(32.,144.)]
}
signal feedback(text:String, cue:String)
signal change(stage:int)
signal visited(id:String)
var land = Land.new()
var water = Water.new()
var court = Court.new()
var catch = Catch.new()
var shoal = Shoal.new()
var materials := {}
var sites := {}
var markers := []
var focus := O
var low := false
var seconds := 0.0
var last_swim := -1.0
var loaded := false
var _external:Node3D
var _bubbles := []
var _footprints := []
var _i := 0

func _exit_tree() -> void:
	court.cancel_animation()
	_external=null

func _ready() -> void:
	land.initialise()
	var parent := get_node("21_泽心") as Node3D
	for key in ["craft","river","falls","mist","steam","slate"]:
		var mat := ShaderMaterial.new()
		mat.resource_name="deep_slate_01" if key=="slate" else "21_"+key
		var file := "current" if key in ["river","falls"] else ("veil" if key in ["mist","steam"] else "craft")
		mat.shader=load(Kit.PATH+"21_"+file+".gdshader")
		if key=="falls":mat.set_shader_parameter("falls",true)
		if key=="steam":
			mat.set_shader_parameter("opacity",.51)
			mat.set_shader_parameter("speed",.62)
		materials[key]=mat
	water.build(parent,land,materials)
	court.build(parent,land,materials,water)
	shoal.build(parent,land,court)
	_build_sites()
	_setup_rings(parent)
	loaded=true
	_apply_state(true)
	set_low_detail(false)

func _build_sites() -> void:
	markers=[{"id":OWNER+"/spawn","kind":"spawn","position":$Spawn.position},{"id":OWNER+"/return","kind":"return","position":$Return.position}]
	for id in Land.GATES:
		markers.append({"id":id,"kind":"gate","position":get_node(id).position,"outward":Land.GATES[id][1]})
		_site(id,Land.GATES[id][2],land.landing[id],4.4,"返程引导")
	_site("trap","双口虾笼",court.basket_floor,3.0,"下笼")
	_site("shoal","伞叶回水",_ground(Court.OBSERVE),3.25,"辨虾")
	_site("table","归舟食案",Court.TABLE,2.48,"留饭")
	_site("return","渡口",Vector3(0,0,7),1.41,"保存并歇脚")
	for room in land.huts: _site(room.key,room.title,room.p+Vector3.FORWARD*1.26,2.35,room.act)
	for j in range(Court.TRACES.size()):
		var t:Array=Court.TRACES[j]
		markers.append({"id":OWNER+"/note/"+str(j),"kind":"story","position":O+_ground(Vector2(t[1],t[2])),"title":t[0]})
	for j in range(3):
		markers.append({"id":OWNER+"/falls/"+str(j),"kind":"landmark","position":O+water.fall_positions[j]})

func _site(key:String,title:String,q:Vector3,radius:float,action:String) -> void:
	sites[key]={"title":title,"point":q,"radius":radius,"action":action}
	if key!="return":
		markers.append({"id":OWNER+"/"+key,"kind":"stop" if Land.GATES.has(key) else "interaction","position":O+q,"title":title})

func _ground(v:Vector2) -> Vector3:
	return Vector3(v.x,land.grid(v.x,v.y),v.y)

func set_focus(p:Vector3) -> void:
	if not Land.inside(p):return
	focus=p
	if loaded:
		water.focus(p-O,low)
		court.focus(p-O,low)

func set_night(amount:float) -> void:
	if not is_finite(amount):return
	catch.night=clampf(amount,0.,1.)
	for mat in materials.values(): mat.set_shader_parameter("dusk",catch.night)
	if loaded:
		for glow in court.glow_points:
			if glow[0]!=court.lamp_glow and glow[0]!=court.fire_glow: glow[0].light_energy=glow[2]*(.66+.75*catch.night)

func set_low_detail(enabled:bool) -> void:
	low=enabled
	if loaded:
		for key in ["craft","river","falls","slate"]:materials[key].set_shader_parameter("low",low)
		water.focus(focus-O,low,true)
		court.focus(focus-O,low,true)
		shoal.update(seconds,focus-O,low)

func floor_height(p:Vector3) -> float:
	if not loaded or not Land.inside(p):return -INF
	return land.floor_local(p-O)+O.y

func blocked(p:Vector3) -> bool:
	if not loaded or not Land.inside(p):return true
	var q := p-O
	var floor_y:float=land.floor_local(q)
	if not is_finite(floor_y):return true
	q.y=floor_y
	if land.obstructed(q):return true
	if land.surface(q.x,q.z)-q.y>LIMIT:return true
	return false

func anchors() -> Array:
	return markers.duplicate(true)

func set_gate_open(id:String,enabled:bool) -> void:
	if not Land.GATES.has(id) or not loaded:return
	land.gate_open[id]=enabled
	water.open_gate(id,enabled)

func snapshot() -> Dictionary:
	return catch.dump()

func restore(state:Dictionary) -> bool:
	if not catch.read(state):return false
	if loaded:_apply_state(true)
	return true

func _apply_state(instant:bool=false) -> void:
	if instant:
		for mark in _footprints+_bubbles:mark[0].visible=false
	land.wet=catch.wet
	for key in ["craft","slate","river","falls"]: materials[key].set_shader_parameter("flood",1. if land.wet else 0.)
	set_night(catch.night)
	court.refresh(catch.stage,instant,catch.packed)
	shoal.update(seconds,focus-O,low)
	change.emit(catch.stage)

func use_actor(subject:Node3D) -> void:
	# 仅登记宿主已有对象，不克隆、不接管其输入，也不强行重新挂载。
	_external=subject
	if is_instance_valid(_external) and _external.is_inside_tree() and is_inside_tree():
		set_focus(to_local(_external.global_position))

func foot_info(p:Vector3) -> Dictionary:
	var y := floor_height(p)
	if not is_finite(y):return {"kind":"封岩","depth":0.,"wet":false,"bridge":false,"safe":false}
	var q := p-O
	q.y=y-O.y
	var depth := maxf(0.,land.surface(q.x,q.z)-q.y)
	var bridge:bool=land.on_bridge(q)
	var kind := "湿木栈桥" if bridge else ("青石甬道" if absf(q.x)>144 or absf(q.z)>144 else "苔岸")
	if not bridge and depth>.015:kind=Land.BIOME[Land.environment_kind(Land.channel(q.x),q.z)]
	if absf(q.z+36.-.17*q.x)<3. and absf(q.x)<8.: kind="砂脊明滩"
	if Land.ford(q.x,q.z)>.4 and depth>.015:kind="石根浅濑"
	return {"kind":kind,"depth":depth,"wet":depth>.025,"bridge":bridge,"safe":not blocked(p)}

func _try_step(p:Vector3,dx:Vector3) -> Vector3:
	var n := p+dx
	var h := floor_height(n)
	if not is_finite(h) or absf(h-p.y)>.185+dx.length()*.94:return p
	n.y=h
	if blocked(n):
		# 季节切换时若脚下变深，允许循更浅方向撤出。
		var d:float = land.surface(n.x-O.x,n.z)-h+O.y
		var before:float = land.surface(p.x-O.x,p.z)-p.y+O.y
		if before<=LIMIT or d>before+.0001 or land.obstructed(n-O):return p
	return n

func stride(p:Vector3,motion:Vector3,slide:bool=true) -> Vector3:
	# 演示、短线和长路自测走同一函数。限制步幅，防跨墙、过界及桥上掉层。
	if not Land.inside(p) or not motion.is_finite():return p
	var dx:=Vector3(motion.x,0,motion.z).limit_length(6.0)
	var n:=maxi(1,ceili(dx.length()/.165))
	var step:=dx/n
	for _j in range(n):
		var q:=_try_step(p,step)
		if p==q and slide:
			q=_try_step(p,Vector3(step.x,0,0))
			if p==q:q=_try_step(p,Vector3(0,0,step.z))
		if p==q:break
		p=q
	return p

func _near(q:Vector3,key:String) -> bool:
	var site:Dictionary=sites[key]
	if Land.GATES.has(key):
		return absf((q-site.point).dot(Land.GATES[key][1]))<=site.radius and q.distance_to(site.point)<7.6 and not land.gate_open[key]
	if key in court.huts and (absf(q.x-site.point.x)>2.99 or q.z<site.point.z-1.39):return false
	return Vector2(q.x-site.point.x,q.z-site.point.z).length()<=site.radius and absf(q.y-site.point.y)<1.86

func context(p:Vector3) -> Dictionary:
	if not loaded or not Land.inside(p):return {}
	var q:=p-O
	var best:=INF
	var result:={}
	for key in sites:
		if not _near(q,key):continue
		var action:String=sites[key].action
		var verb:String=key
		var dist:float=q.distance_to(sites[key].point)
		match key:
			"trap":
				verb="drop" if catch.stage==0 else "lift"
				action="放下竹笼" if catch.stage==0 else ("看笼扣" if catch.stage==1 else ("提起竹笼" if catch.stage==2 else "看空笼"))
			"shoal":
				verb="watch"
				action="看伞叶下的虾须"
			"steam":
				verb="take" if catch.stage==5 else "cook"
				action="荷叶蒸虾" if catch.stage==3 else ("收进提篓" if catch.stage==5 and not catch.packed else "看蒸甑")
			"table":
				verb="serve"
				action="把蒸虾摆上桌" if catch.stage==5 and catch.packed else "看双碗"
			"return":
				dist=-1.
		if dist<best:
			best=dist
			result={"id":OWNER+"/"+key,"key":key,"title":sites[key].title,"verb":verb,"action":action}
	return result

func act(p:Vector3,expected:String="") -> Dictionary:
	var info:=context(p)
	if info.is_empty() or (not expected.is_empty() and info.verb!=expected) or blocked(p) or absf(floor_height(p)-p.y)>.34:
		return {"ok":false,"changed":false,"text":"请靠近对应的实物。","sound":""}
	var result:Dictionary
	if Land.GATES.has(info.key):
		var first:bool=not info.key in catch.visits
		if first:
			catch.visits.append(info.key)
			catch.revision+=1
		result={"ok":true,"changed":first,"text":"本段到此。沿两排路荧往回走，过洞口跟琥珀灯归岸。","sound":"chime"}
		visited.emit(info.key)
	else:
		result=catch.check_action(info.verb)
	if result.changed:_apply_state()
	feedback.emit(result.text,result.sound)
	return result

func nearby_note(p:Vector3) -> int:
	var q:=p-O
	var best:=2.8
	var index:=-1
	for j in range(Court.TRACES.size()):
		var a:Array=Court.TRACES[j]
		var d:=Vector2(q.x-a[1],q.z-a[2]).length()
		if d<best:
			best=d
			index=j
	return index

func read_note(p:Vector3) -> String:
	var i:=nearby_note(p)
	if i<0:return ""
	if not str(i) in catch.notes:
		catch.notes.append(str(i))
		catch.revision+=1
	var t:Array=Court.TRACES[i]
	var msg:String=t[0]+"　"+t[3]
	feedback.emit(msg,"click")
	return msg

func _physics_process(delta:float) -> void:
	if not loaded:return
	seconds+=delta
	if is_instance_valid(_external) and _external.is_inside_tree():set_focus(to_local(_external.global_position))
	if catch.tick(delta):
		_apply_state()
		feedback.emit("荷叶展开了。到竹甑前接下这盘热虾吧。","ready")
	if seconds-last_swim>(.086 if low else .035):
		shoal.update(seconds,focus-O,low)
		last_swim=seconds
	court.animate(seconds,catch.stage)
	for a in _bubbles:
		if a[0].visible:
			var t:float=(seconds-a[1])/.36
			a[0].visible=t<1.
			a[0].scale=Vector3(1.,.9,1.)*maxf(.01,.17+t*.53)
	for f in _footprints:
		if f[0].visible:
			var t:float=(seconds-f[1])/5.
			f[0].visible=t<1.
			f[0].scale=Vector3(1.,1.,1.)*clampf(1.3-t,.02,1.)

func _setup_rings(parent:Node3D) -> void:
	var strokes:=Kit.new()
	var mark:=Kit.new()
	for j in range(3):
		var pts:=PackedVector3Array()
		for l in range(12):
			var a:=TAU*(j*.333+l*.023)
			pts.append(Vector3(cos(a),0,sin(a)))
		strokes.cane(pts,.014,Kit.tone("aedbcc",10),4)
	for j in range(10):
		var a:=TAU*j/10.
		var b:=TAU*(j+1)/10.
		mark.panel(Vector3.ZERO,Vector3(cos(a)*.069,0,sin(a)*.124),Vector3(cos(b)*.069,0,sin(b)*.124),Vector3.ZERO,Kit.tone("42534a",2),Vector3.UP)
	var water_mark:=strokes.arraymesh(materials.craft,"21_短波")
	var damp_mark:=mark.arraymesh(materials.craft,"21_湿迹")
	for j in range(16):
		var p:=MeshInstance3D.new()
		p.name="21_脚下"
		p.mesh=water_mark if j<4 else damp_mark
		p.visible=false
		p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(p)
		if j<4:_bubbles.append([p,0.])
		else:_footprints.append([p,0.])

func footprint(p:Vector3,yaw:float,damp:bool) -> void:
	var info:=foot_info(p)
	if not info.wet and not damp:return
	var pool:Array=_bubbles if info.wet else _footprints
	var slot:Array=pool[_i%pool.size()]
	var q:=p-O
	q.y+=info.depth+.012
	var piece:MeshInstance3D=slot[0]
	piece.position=q
	piece.rotation=Vector3(0,yaw,0)
	piece.visible=true
	slot[1]=seconds
	_i+=1
