extends Node3D

# 只接岛内坐标。镜头、输入总控、整场环境、文件存盘均在独立演示层。
const AREA:="res://districts/glass_deep/17_glassvine/"
const OWNER:="17_glassvine"
const PFX:="17_glassvine/"
const O:=Vector3(-4096,-228,-4096)
const PORTS:={
	"D16_17":{"point":Vector3(-2048,-36,-544),"normal":Vector3.LEFT,"title":"西口 · 松烟栈"},
	"D17_18":{"point":Vector3(2048,-72,672),"normal":Vector3.RIGHT,"title":"东口 · 回流道"},
	"D17_22":{"point":Vector3(416,-84,2048),"normal":Vector3.BACK,"title":"南口 · 暖石坡"}
}
const WALK=preload("17_walk.gd")
const BREW=preload("17_cellar.gd")
const SPAN=preload("17_bridge.gd")
const CRAFT=preload("17_craft.gd")
const SHADER17=preload("17_grain.gdshader")
signal changed(text:String,kind:String)
signal trip_endpoint(id:String)
signal local_finish
var layout:Dictionary
var basin:Node3D
var walk=WALK.new()
var brew=BREW.new()
var span=SPAN.new()
var craft=CRAFT.new()
var focus:=O
var night:=0.
var low:=false
var simulated:=0.
var material17:=ShaderMaterial.new()
var meshes:Dictionary={}
var end_boards:Dictionary={}
var entries:Array=[]
var details:Dictionary={}
var waiting:Dictionary={}
var lamps:Array=[]
var landmarks:Array=[]
var last_issue:=""
var committed:=false
var prepared:=false
var tick17:=0

func _ready() -> void:
	basin=get_node("17_Basin")
	layout=JSON.parse_string(FileAccess.get_file_as_string(AREA+"17_map.json"))
	# 首圈地标独立成层。沿用原可达面，只给六个实体灯座补碰撞。
	var waymarks:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(AREA+"17_waymarks.json"))
	for layer in ["details","lights","hulls"]:
		layout[layer].append_array(waymarks[layer])
	material17.shader=SHADER17
	material17.resource_name="17_刻痕与树脂"
	var ground:=_mesh(basin,"ground",Vector3.ZERO)
	_mesh(basin,"portal",Vector3.ZERO)
	for tag in ["west_home","east_home","south_salt","south_looms","lower_pots","lower_well","workrooms","traces"]:
		landmarks.append(_mesh(basin,tag,Vector3.ZERO))
	span.name="17_双峡荷桥"
	basin.add_child(span)
	span.build(_mesh,BREW.GRADE_BY_RACK)
	walk.configure(basin,ground.mesh,layout.hulls,span,PORTS)
	craft.install(basin,layout.stations,_mesh)
	_build_stops()
	_build_entries()
	for l in layout.lights:
		var light:=OmniLight3D.new()
		light.name="17_琥光_%02d"%lamps.size()
		light.position=WALK.vec(l[0])
		light.light_color=Color(l[3])
		light.light_energy=l[1]
		light.omni_range=l[2]
		light.omni_attenuation=1.49
		light.shadow_enabled=false
		basin.add_child(light)
		lamps.append(light)
	prepared=true
	_set_visual_state()
	set_focus(focus)
	set_night(night)
	set_low_detail(low)

func _mesh(parent:Node3D,tag:String,p:Vector3) -> MeshInstance3D:
	if not meshes.has(tag):
		meshes[tag]=load(AREA+"assets/17_"+tag+".res")
	var instance:=MeshInstance3D.new()
	instance.name="17_"+tag
	instance.mesh=meshes[tag]
	instance.material_override=material17
	instance.position=p
	parent.add_child(instance)
	return instance

func _build_stops() -> void:
	for id in PORTS:
		var data:Dictionary=PORTS[id]
		var d:Vector3=data.normal
		var stop:=StaticBody3D.new()
		stop.name="17_Stop_"+id
		stop.position=data.point-d*10.
		stop.rotation.y=PI*.5 if d.x!=0 else 0.
		basin.add_child(stop)
		var wall:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=Vector3(12.,2.5,.36)
		wall.shape=box
		wall.position.y=1.25
		stop.add_child(wall)
		var cord:=_mesh(stop,"journey_end",Vector3.ZERO)
		end_boards[id]=[stop,wall,cord]

func _entry(key:String,role:String,index:int,pos:Vector3,title:String,radius:float,extra:="") -> void:
	entries.append({"id":PFX+key,"kind":role,"index":index,"pos":pos,"title":title,"range":radius,"body":extra})

func _build_entries() -> void:
	for i in 12:
		var grade:int=BREW.GRADE_BY_RACK[i]
		_entry("vine_%02d"%(i+1),"pick",i,span.fruit_sites[i],BREW.GRADES[grade]+"果架",3.26)
	for e in layout.stations:
		var n:=int(String(e[0]).get_slice("_",1))
		var r:float=2.92 if e[1]=="press" or e[1]=="serve" else 2.56
		_entry(e[0],e[1],n,WALK.vec(e[2]),e[3],r)
	for i in layout.stories.size():
		var e:Array=layout.stories[i]
		_entry("trace_"+str(e[0]),"story",i,WALK.vec(e[1]),e[2],2.52,e[3])
	for id in PORTS:
		_entry(id,"endpoint",0,PORTS[id].point-PORTS[id].normal*10.,PORTS[id].title,4.5,id)

func set_focus(p:Vector3) -> void:
	if not p.is_finite():return
	focus=p
	if not prepared:return
	if tick17%6==0:_visibility()

func set_night(amount:float) -> void:
	if not is_finite(amount):return
	night=clampf(amount,0.,1.)
	if not prepared:return
	material17.set_shader_parameter("dusk",night)
	for i in lamps.size():
		lamps[i].light_energy=layout.lights[i][1]*(.88+.69*night)
	for cup in craft.cups:cup.material_override.set_shader_parameter("dusk",night)
	craft.toast_material.set_shader_parameter("dusk",night)

func set_low_detail(enabled:bool) -> void:
	low=enabled
	if not prepared:return
	material17.set_shader_parameter("lean",low)
	for cup in craft.cups:cup.material_override.set_shader_parameter("lean",low)
	craft.toast_material.set_shader_parameter("lean",low)
	_visibility()

func _visibility() -> void:
	var rel:=focus-O
	var village:=rel.distance_squared_to(Vector3(0,0,-41))<pow(165. if low else 342.,2.)
	for item in landmarks:item.visible=village
	span.visible=village
	for light in lamps:
		light.visible=rel.distance_squared_to(light.position)<pow((15. if low else 35.)+light.omni_range,2.)
	for group in layout.details:
		var tag:String=group[0]
		var distance:float=rel.distance_to(WALK.vec(group[1]))
		var near:bool=distance<group[2]*(.66 if low else 1.) and (not low or not group[3])
		var file:=AREA+"assets/17_"+tag+".res"
		if details.has(tag):
			if not near and (distance>group[2]+34. or (low and group[3])):
				details[tag].queue_free()
				details.erase(tag)
				meshes.erase(tag)
			else:details[tag].visible=near
		elif near and not waiting.has(tag):
			if ResourceLoader.load_threaded_request(file,"ArrayMesh",false)==OK:waiting[tag]=file

func _collect_details() -> void:
	for tag in waiting.keys():
		var status:=ResourceLoader.load_threaded_get_status(waiting[tag])
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			meshes[tag]=ResourceLoader.load_threaded_get(waiting[tag])
			details[tag]=_mesh(basin,tag,Vector3.ZERO)
			waiting.erase(tag)
			_visibility()
		elif status==ResourceLoader.THREAD_LOAD_FAILED or status==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			last_issue="未能加载本地细节 "+tag
			waiting.erase(tag)

func _exit_tree() -> void:
	# 用户刚进场就退出时也回收已发出的请求。正常游玩只在状态为完成时取件。
	for tag in waiting.keys():
		if ResourceLoader.load_threaded_get_status(waiting[tag]) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(waiting[tag])
	waiting.clear()

func floor_height(p:Vector3) -> float:
	if not prepared:return -INF
	return walk.height(p-O)+O.y

func blocked(p:Vector3) -> bool:
	return not prepared or walk.blocked(p-O)

func walk_to(p:Vector3,direction:Vector3) -> Vector3:
	if not prepared:return p
	return walk.move(p-O,direction)+O

func anchors() -> Array:
	var data:Array=[
		{"id":PFX+"spawn","kind":"spawn","position":$Spawn.position},
		{"id":PFX+"return","kind":"return","position":$Return.position}]
	for id in PORTS:
		data.append({"id":id,"kind":"gate","position":get_node(id).position,"normal":PORTS[id].normal,"material":"deep_slate_01"})
	for e in entries:
		if e.kind not in ["return","endpoint"]:data.append({"id":e.id,"kind":e.kind,"position":e.pos+O,"title":e.title})
	return data

func set_gate_open(id:String,enabled:bool) -> void:
	if not end_boards.has(id):return
	walk.unlocked[id]=enabled
	end_boards[id][1].set_deferred("disabled",enabled)
	end_boards[id][2].visible=not enabled

func snapshot() -> Dictionary:
	var p:=focus
	if blocked(p):p=O
	return {"owner":OWNER,"version":5,"focus":[p.x,p.y,p.z],"cellar":brew.s.duplicate(true)}

func assess(state:Dictionary) -> String:
	if state.get("owner")!=OWNER or state.get("version")!=5:return "档头版本或区域不符"
	if not state.get("cellar") is Dictionary:return "cellar 缺字段"
	if not state.get("focus") is Array or state.focus.size()!=3:return "focus 缺字段"
	for f in state.focus:
		if not (f is int or f is float) or not is_finite(float(f)):return "focus 含非法坐标"
	return brew.assess(state.cellar)

func restore(state:Dictionary) -> void:
	last_issue=assess(state)
	committed=false
	if not last_issue.is_empty():return
	if not brew.apply(state.cellar):return
	var p:=WALK.vec(state.focus)
	if prepared:
		if blocked(p):
			p=O
			last_issue="位置不可达，回到本区入口"
		p.y=floor_height(p)
	set_focus(p)
	committed=true
	if prepared:
		craft.sync_visuals()
		_set_visual_state()

func _set_visual_state() -> void:
	span.show_cuts(brew.s.picked)
	craft.update(brew,simulated)

func nearest(p:Vector3) -> Dictionary:
	var local:=p-O
	var best:=INF
	var option:Dictionary={}
	for e in entries:
		if e.kind=="endpoint" and walk.unlocked[e.body]:continue
		var origin:Vector3=e.pos
		if e.kind=="pick":origin=span.fruit_sites[e.index]
		if absf(local.y-origin.y)>1.34:continue
		var range17:float=local.distance_to(origin)
		if range17>e.range:continue
		if e.kind=="pick" and brew.s.picked[e.index]>0.:range17+=1.42
		if range17<best:
			best=range17
			option=e
	return option.duplicate(true)

func interact(p:Vector3,serial:int=-1) -> bool:
	if blocked(p):return false
	var e:=nearest(p)
	if e.is_empty():return false
	if serial<0:serial=brew.s.serial+1
	if serial<=brew.s.serial:return false
	if e.kind=="return":
		brew.s.serial=serial
		local_finish.emit()
		return true
	if e.kind=="endpoint":
		brew.s.serial=serial
		trip_endpoint.emit(e.body)
		return true
	var done:bool=brew.command(e.kind,e.index,serial)
	if done:_set_visual_state()
	var text:String=e.body if e.kind=="story" else brew.message
	if text.is_empty() and not done:text="先把手头的事做完。"
	changed.emit(text,brew.event)
	return done

func season() -> void:
	brew.command("season",0,brew.s.serial+1)
	changed.emit(brew.message,brew.event)

func step_simulation(delta:float) -> void:
	if not prepared or delta<=0. or not is_finite(delta):return
	var d:=minf(delta,.05)
	simulated+=d
	tick17+=1
	span.animate(d,focus-O)
	var response:String=brew.advance(d)
	_set_visual_state()
	if not response.is_empty():
		var notes={"juice":"新汁已入碗。再按一次取鲜饮，也可拿去封坛。","rest":"封泥已合，去走走吧。","ready":"窖里响了一声，果醋能开坛了。","shared":"分好了。桥头添了一杯，也多了一位等你的人。"}
		changed.emit(notes.get(response,""),response)
	if not waiting.is_empty():_collect_details()
	if tick17%12==0:_visibility()

func _physics_process(delta:float) -> void:
	step_simulation(delta)
