extends Node3D

# 模块只持有窑乡本身。传入的所有位置始终是岛内坐标。
signal feedback(info:Dictionary)
signal stage_changed(phase:int)

const Routes=preload("land/28_routes.gd")
const Contact=preload("land/28_contact.gd")
const Strata=preload("land/28_strata.gd")
const Village=preload("land/28_village.gd")
const Gallery=preload("forms/28_gallery.gd")
const Mason=preload("land/28_mason.gd")
const Frame=preload("craft/28_joinery.gd")
const Construct=preload("craft/28_construct.gd")
const Recipe=preload("craft/28_recipe.gd")
const OWNER="28_oldoven"
const CONTRACT="GT-D1.0"
const FORMAT=3
const ACTIONS={4:"door",18:"bake",19:"knead",20:"proof",21:"mill",22:"granary",23:"sit",24:"dine",25:"lamp",27:"dry"}
var map:=Routes.new()
var contact:=Contact.new()
var bank:=Gallery.new()
var land:=Strata.new()
var village:=Village.new()
var frame:=Frame.new(contact)
var recipe:=Recipe.new()
var construct
var gates:Dictionary={}
var ends:Dictionary={}
var sites:Dictionary={}
var targets:Array=[]
var last_restore_error:=""
var focus_point:=Routes.START
var last_sector:=Vector3.INF
var low_detail:=false
var darkness:=0.
var clock:=0.
var clock_enabled:=true
var initialized:=false
var last_request:=""
var contact_marker:Marker3D

func _ready() -> void:
	if initialized:return
	land.build(self,map,contact,bank)
	village.build(self,contact,bank)
	construct=Construct.new(self,contact,bank)
	contact_marker=Marker3D.new()
	contact_marker.name="28_external_actor"
	contact_marker.position=Routes.START
	add_child(contact_marker)
	for id in Routes.IDS:
		if not gates.has(id):set_gate_open(id,false)
	initialized=true
	_refresh_targets()
	_refresh_presentation()
	set_focus(focus_point)
	set_night(darkness)
	set_low_detail(low_detail)

func set_focus(p:Vector3) -> void:
	if not p.is_finite():return
	focus_point=p
	if not initialized:return
	contact_marker.position=p
	if not last_sector.is_finite() or p.distance_squared_to(last_sector)>9.0:
		land.focus(p)
		village.focus(p)
		last_sector=p

func set_night(amount:float) -> void:
	if not is_finite(amount):return
	darkness=clampf(amount,0,1)
	bank.night(darkness)
	if initialized:
		village.lighting(darkness,low_detail)
		construct.lighting(darkness,low_detail)

func set_low_detail(enabled:bool) -> void:
	low_detail=enabled
	if not initialized:return
	bank.detail(enabled)
	land.detail=enabled
	land.focus(focus_point,true)
	village.lighting(darkness,enabled)
	construct.lighting(darkness,enabled)
	_refresh_presentation()

func floor_height(p:Vector3) -> float:
	var h:=contact.pick_floor(p)
	return h if h>=p.y-Contact.DROP else -INF

func blocked(p:Vector3) -> bool:
	return contact.blocked(p)

func anchors() -> Array:
	var output:=[{"id":"28_oldoven_spawn","position":$Spawn.position,"kind":"spawn"},
		{"id":"28_oldoven_return","position":$Return.position,"kind":"return"}]
	for id in Routes.IDS:
		output.append({"id":id,"position":get_node(id).position,"kind":"gate","normal":Routes.PORTS[id][1],"open":gates.get(id,false)})
	for t in targets:
		if t.action!="return":
			output.append({"id":t.id,"position":t.position,"kind":t.kind})
	return output

func set_gate_open(id:String,enabled:bool) -> void:
	if not Routes.PORTS.has(id):return
	# 宿主也可以在挂入场景树前显式选通。关闭时的绳栏等地形就绪再建。
	if not initialized and contact_marker==null:
		if enabled:gates[id]=true
		else:gates.erase(id)
		return
	if gates.has(id) and gates[id]==enabled:return
	var group:="28_oldoven_seal_"+id
	contact.clear(group)
	if ends.has(id):
		ends[id].free()
		ends.erase(id)
	gates[id]=enabled
	if not enabled:
		var p:=Routes.guide(id)
		var normal:Vector3=Routes.PORTS[id][1]
		var axis:=Routes.edge_axis(id)
		var yaw:=atan2(-normal.x,-normal.z)
		var node:=Node3D.new()
		node.name=group
		add_child(node)
		ends[id]=node
		var m:=Mason.new(contact,p)
		for side in [-1,1]:
			bank.put(node,"way",p+axis*(4.412*side),yaw)
			bank.put(node,"k25",p+axis*(5.27*side),yaw)
		for i in range(-3,4):bank.put(node,"post",p+axis*float(i)*1.908,yaw)
		for j in range(-3,3):
			var a:Vector3=p+axis*(j*1.908)
			for h in [.517,.993]:
				var start:Vector3=a+Vector3.UP*h
				var mid:Vector3=start+axis*.954-Vector3.UP*.137
				m.beam(start,mid,.065,.063,Color("bc7a41"),3)
				m.beam(mid,start+axis*1.908,.065,.063,Color("bc7a41"),3)
		m.commit(node,bank.material,"归途绳_"+id)
		contact.box(node,p+Vector3.UP*.697,Vector3(12.,1.394,.318),yaw,group,group)
	if initialized:_refresh_targets()

func snapshot() -> Dictionary:
	return {"contract":CONTRACT,"owner":OWNER,"format":FORMAT,"frame":frame.pack_state(),"bake":recipe.pack_state(),"night":darkness,"low":low_detail}

func validate_state(state:Dictionary) -> Dictionary:
	for field in ["contract","owner","format","frame","bake","night","low"]:
		if not state.has(field):return Frame.fail("state."+field+" 缺失")
	if not state.owner is String or not state.contract is String or not Frame.number(state.format):return Frame.fail("state.owner/contract/format 类型")
	if state.owner!=OWNER or state.contract!=CONTRACT or state.format!=FORMAT:return Frame.fail("state.owner/contract/format 不匹配")
	if not Frame.number(state.night) or state.night<0 or state.night>1 or not state.low is bool:return Frame.fail("state.night/low 不合法")
	var copy_frame:=Frame.new(contact)
	var error:=copy_frame.decode(state.frame)
	if not error.is_empty():return Frame.fail("state."+error)
	var copy_recipe:=Recipe.new()
	error=copy_recipe.decode(state.bake,copy_frame)
	if not error.is_empty():return Frame.fail("state."+error)
	for id in copy_recipe.seen:
		if not sites.has(id) or sites[id].kind!="story":return Frame.fail("state.bake.seen 非本区旧物")
	if copy_recipe.phase in [2,3,4,5,6]:
		var expected:String={2:"mill",3:"knead",4:"proof",5:"proof",6:"knead"}[copy_recipe.phase]
		var id:=copy_recipe.brew_at
		if id.begins_with("28_oldoven_frame_"):
			var serial:=id.trim_prefix("28_oldoven_frame_")
			if not serial.is_valid_int() or str(int(serial))!=serial:return Frame.fail("state.bake.bench 序号")
			var item:=copy_frame.by_id(int(serial))
			if item.is_empty() or ACTIONS.get(item.kind,"")!=expected:return Frame.fail("state.bake.bench 构件缺失")
		elif not sites.has(id) or sites[id].action!=expected:return Frame.fail("state.bake.bench 工位不符")
	return {"ok":true,"frame":copy_frame,"recipe":copy_recipe}

func restore(state:Dictionary) -> void:
	if not initialized:
		last_restore_error="区块未进树"
		return
	var checked:=validate_state(state)
	if not checked.ok:
		last_restore_error=checked.message
		return
	last_restore_error=""
	var old_revision:=frame.revision
	frame=checked.frame
	frame.revision=old_revision+1
	recipe=checked.recipe
	last_request=""
	construct.rebuild(frame)
	_refresh_targets()
	village.resume_mill(recipe,sites)
	set_night(state.night)
	set_low_detail(state.low)
	_refresh_presentation()

func _refresh_targets() -> void:
	targets=village.landmarks.duplicate()
	targets.append({"id":"28_oldoven_return","kind":"return","position":Routes.BACK,"title":"归窑门","action":"return","radius":3.37})
	for k in Routes.IDS:
		if not gates.get(k,false):
			targets.append({"id":"28_oldoven_trip_"+k,"kind":"end","title":Routes.PORTS[k][2],"position":Routes.guide(k),"radius":4.42,"action":"trip","gate":k})
	for stop in map.camps:
		var camp:Dictionary=stop.duplicate()
		camp["radius"]=2.65
		camp["action"]="rest"
		targets.append(camp)
	for r in frame.records:
		if not ACTIONS.has(r.kind):continue
		var p:Vector3=r.at
		if r.kind in [4,27]:p+=Frame.turn(Vector3(0,0,-1.85),r.yaw)
		targets.append({"id":Construct.tag(r.uid),"action":ACTIONS[r.kind],"kind":"built","position":p,"radius":2.525,"title":Frame.NAMES[r.kind],"serial":r.uid})
	sites.clear()
	for item in targets:sites[item.id]=item

func _refresh_presentation() -> void:
	village.update_recipe(recipe)
	construct.stage(recipe)
	stage_changed.emit(recipe.phase)

func action_matches(item:Dictionary,goal:String) -> bool:
	if item.action==goal:return true
	if goal=="cut" and item.action=="knead":return true
	if goal=="take" and item.action=="bake":return item.get("serial",0)==recipe.oven
	return false

func goal_from(p:Vector3) -> Dictionary:
	var goal:=recipe.objective(frame)
	if goal in ["wait","home"]:return {}
	var best:={}
	var dist:=INF
	for target in targets:
		if not action_matches(target,goal):continue
		if goal=="bake" and not frame.shelter(frame.by_id(target.serial)):continue
		var d:=p.distance_squared_to(target.position)
		if d<dist:
			best=target
			dist=d
	return best

func candidate(p:Vector3,look:=Vector3.ZERO) -> Dictionary:
	var pick:={}
	var best:float=INF
	var goal:=recipe.objective(frame)
	for t in targets:
		var delta:Vector3=t.position-p
		var d:=delta.length()
		if d>t.radius or absf(delta.y)>1.1:continue
		var score:=d-.477*look.dot(delta.normalized())
		if action_matches(t,goal):score-=.617
		if score<best and reachable(t,p):
			pick=t
			best=score
	return pick

func reachable(t:Dictionary,p:Vector3) -> bool:
	if not Contact.inside(p) or absf(p.y-t.position.y)>1.1 or p.distance_to(t.position)>t.radius:return false
	var base:=p+Vector3.UP*.903
	var to:Vector3=t.position+Vector3.UP*.903
	if t.action in ["door","trip"]:return true
	var dist:=base.distance_to(to)
	var n:=maxi(1,ceili((dist-.715)/.129))
	for i in range(1,n):
		var q:=base.lerp(to,minf(1.,i*.129/maxf(.001,dist)))
		var obs:=contact.obstacle(q,.04,.102)
		if obs=="" or obs==t.id:continue
		if obs in ["28_侧墙","28_背墙","28_门柱","28_烟道"] or obs.begins_with("28_oldoven_frame_"):return false
	return true

func use(id:String,p:Vector3,request:="") -> Dictionary:
	if not sites.has(id):return Frame.fail("没有找到这个物件")
	if not request.is_empty() and request==last_request:return Frame.fail("已经收下这次操作")
	var target:Dictionary=sites[id]
	if not reachable(target,p):return Frame.fail("请靠近，站在物件同一侧")
	var result:Dictionary
	if target.action=="door":
		result=frame.door(target.serial,p)
		if result.ok:
			construct.door_change(result.record)
			result["sound"]="wood"
	else:
		result=recipe.act(target,frame)
	if result.ok:
		last_request=request
		result["target"]=id
		if result.get("event","")=="flour":village.start_dust(target.position)
		_refresh_presentation()
	feedback.emit(result)
	return result

func build_plan(plan:Dictionary,p:Vector3) -> Dictionary:
	var result:=frame.commit(plan,p)
	if result.ok:
		construct.place(result.record)
		construct.hide_preview()
		result["sound"]="wood"
		_refresh_targets()
		_refresh_presentation()
	feedback.emit(result)
	return result

func salvage(serial:int,p:Vector3) -> Dictionary:
	if recipe.phase in [2,3,4,5,6] and recipe.brew_at==Construct.tag(serial):
		return Frame.fail("等面食送到下一道工序，再回收这件器具")
	var result:=frame.remove(serial,p,recipe.oven)
	if result.ok:
		recipe.visited.erase(Construct.tag(serial))
		construct.remove(serial)
		result["sound"]="wood"
		_refresh_targets()
		_refresh_presentation()
	feedback.emit(result)
	return result

func walk(p:Vector3,delta:Vector3,slide:=true) -> Vector3:
	if not Contact.inside(p) or not delta.is_finite():return p
	return contact.step_to(p,delta,slide)

func advance(seconds:float) -> void:
	if not initialized or not is_finite(seconds) or seconds<=0.:return
	clock+=seconds
	var was_grinding:=recipe.grinding>0.
	var message:=recipe.advance(seconds)
	construct.animate(clock,recipe)
	village.animate(seconds,clock,recipe)
	if was_grinding and recipe.grinding<=0.:_refresh_presentation()
	if not message.is_empty():
		_refresh_presentation()
		feedback.emit({"ok":true,"message":message,"sound":"bell","event":"ready"})

func _process(delta:float) -> void:
	if clock_enabled:advance(delta)
