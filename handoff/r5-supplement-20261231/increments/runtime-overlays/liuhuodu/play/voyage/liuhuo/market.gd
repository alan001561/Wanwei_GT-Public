extends Node3D
## 半月湾 · 留火渡。船灶是水面上的独立步道。原海床、航线和原有区域不做位移。
const CENTER := Vector3(-256, 1.42, 100)
const LANDING := CENTER + Vector3(22.81, 0, -2.77)
const POST := [
	Vector3(13.25,0,-5.8), Vector3(3.45,0,-5.8), Vector3(-6.35,0,-5.8), Vector3(-16.15,0,-5.8),
	Vector3(-16.15,0,5.8), Vector3(-6.35,0,5.8), Vector3(3.45,0,5.8), Vector3(13.25,0,5.8),
	Vector3(21.85,0,-5.8)]
const BERTH := Vector3(29.65,-.62,0)
const TABLE := Vector3(-23.14,0,0)
const AZ := [0.,0.,0.,0.,PI,PI,PI,PI,0.]
const MESHES = preload("res://voyage/liuhuo/market.glb")
const BRUSH = preload("res://voyage/art/MaShanZheng-Regular.ttf")
const CAST := "res://voyage/liuhuo/cast/"
var game
var cooks: Array
var rack: Dictionary = {}
var people: Dictionary = {}
var lamps: Array[StandardMaterial3D] = []
var dishes: Array[Node3D] = []
var glows: Array[OmniLight3D] = []
var pantry_lights:Array[OmniLight3D]=[]
var stars: Array[MeshInstance3D] = []
var smoke: Array[CPUParticles3D] = []
var stamps: Array[MeshInstance3D] = []
var sweets: Array[MeshInstance3D] = []
var nameplates:Array[Node3D]=[]
const SIDEBOARD:=Vector3(-22.85,0.,5.841)
var strings: Array[Node3D] = []
var ending_flags: Array[Node3D] = []
var glow: StandardMaterial3D
var ember: StandardMaterial3D
var paints: Dictionary = {}
var low := false
var night := 0.0
var _built := false
var _last := Vector3.INF
var _time := 0.
var _pending := -1
var _wanted: Array[int] = []
var _flames := 0
var _shift := 0
var _last_seat := 0
var _letters := 0
var _light_index := -1
var _camera := Vector3.INF
var _serve_flash := 0.
var closest := -1
var finished := false
var shuttle:Node3D
var stoves:Array=[]
const Cuisine=preload("res://voyage/liuhuo/cookware.gd")
const STEP_IN:=.172

func bind(host, profiles:Array) -> void:
	game=host
	cooks=profiles
	position=CENTER
	set_focus(host.pos)

static func inside(p:Vector3) -> bool:
	return absf(p.x-CENTER.x)<26.56 and absf(p.z-CENTER.z)<9.20

static func hull(p:Vector3) -> bool:
	return (absf(p.x-CENTER.x)<26.81 and absf(p.z-CENTER.z)<10.08) or (absf(p.x-CENTER.x-BERTH.x)<2.61 and absf(p.z-CENTER.z)<7.09)

func floor_height(p:Vector3) -> float:
	return CENTER.y if p.y>.04 and inside(p) else -INF

func blocked(p:Vector3) -> bool:
	var q:=p-CENTER
	if absf(q.x)>25.88 or absf(q.z)>8.65:
		return true
	if absf(q.x-SIDEBOARD.x)<2.727 and absf(absf(q.z)-SIDEBOARD.z)<.78:
		return true
	if absf(q.x-TABLE.x)<1.73 and absf(q.z)<2.99:
		return true
	for gate in [17.94,-19.83]:
		if absf(absf(q.x-gate)-.55)<.39 and absf(absf(q.z)-2.84)<.39:
			return true
	for x in [9.,-1.,-11.]:
		if absf(q.x-x)<.32 and absf(absf(q.z)-8.46)<.32:
			return true
	for i in POST.size():
		var d:Vector3=(q-POST[i]).rotated(Vector3.UP,-AZ[i])
		# 灶内单独留给人物。碰撞与人物距离和画质无关。
		if absf(d.x)<2.56 and d.z> -1.72 and d.z<1.67:
			return true
	return false

func anchors() -> Array:
	var a:Array=[]
	for i in POST.size():
		a.append({"id":"liuhuo/"+str(cooks[i].id),"position":service(i),"kind":"story_stove"})
	a.append({"id":"liuhuo/table","position":CENTER+TABLE+Vector3(2.28,0,0),"kind":"story_table"})
	a.append({"id":"liuhuo/landing","position":LANDING,"kind":"story_ferry"})
	for s in [-1.,1.]:
		a.append({"id":"liuhuo/desserts%d"%int(s),"position":CENTER+Vector3(SIDEBOARD.x,0.,(SIDEBOARD.z-1.48)*s),"kind":"story_dessert"})
	return a

func service(i:int) -> Vector3:
	return CENTER+POST[i]+Vector3.BACK.rotated(Vector3.UP,AZ[i])*2.35

func actor_pos(i:int) -> Vector3:
	return CENTER+POST[i]

func in_market() -> bool:
	return game!=null and game.mode==game.WALK and inside(game.pos) and absf(game.pos.y-CENTER.y)<.23

func set_focus(p:Vector3) -> void:
	_camera=p
	visible=absf(p.x-CENTER.x)<(302. if low else 470.) and absf(p.z-CENTER.z)<(302. if low else 470.)
	if not visible:
		closest=-1
	if visible and not _built and game:
		_build()
	if not _built:
		return
	if p.distance_squared_to(_last)>1. and game:
		_refresh(p)

func set_night(t:float) -> void:
	night=t
	if _built:
		_relight()

func set_low_detail(value:bool) -> void:
	low=value
	if _built:
		_refresh(_camera)
		_relight()

func _material(color:String, emitted:String, power:float) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=.72
	m.emission_enabled=true
	m.emission=Color(emitted)
	m.emission_energy_multiplier=power
	return m

func _set_material(node:MeshInstance3D,m:Material) -> void:
	for k in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(k).resource_name.begins_with("Paper"):
			node.set_surface_override_material(k,m)

func _piece(code:String,at:Vector3,ay:=0.,parent:Node3D=null) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.name=code
	item.mesh=rack[code]
	item.position=at
	item.rotation.y=ay
	for k in item.mesh.get_surface_count():
		var original:=item.mesh.surface_get_material(k)
		if paints.has(original.resource_name):
			item.set_surface_override_material(k,paints[original.resource_name])
		if original.resource_name.begins_with("Paper"):
			item.set_surface_override_material(k,glow if code in ["Bead","Lamp"] else ember)
	if code in ["Lamp","Bead"]:
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:
		parent.add_child(item,true)
	else:
		add_child(item,true)
	return item

func _scripture(words:String,at:Vector3,ay:float,px:float,ink:=Color("ffe299")) -> Label3D:
	var label:=Label3D.new()
	label.font=BRUSH
	label.text=words
	label.position=at
	label.rotation.y=ay
	label.modulate=ink
	label.font_size=90
	label.outline_size=8
	label.outline_modulate=Color("173035")
	label.pixel_size=px
	label.double_sided=false
	label.visibility_range_end=46.
	label.visibility_range_end_margin=4.
	add_child(label)
	return label

func make_ferry(parent:Node3D,passengers:bool) -> Node3D:
	var boat:=Node3D.new()
	boat.name="Ferryboat"
	parent.add_child(boat,true)
	_piece("Ferry",Vector3.ZERO,0.,boat)
	if passengers:_piece("FerryBenches",Vector3.ZERO,0.,boat)
	for s in [-1.,1.]:
		_piece("Lamp",Vector3(s*1.621,1.875,3.84),0.,boat)
		_piece("Bead",Vector3(s*1.702,2.13,-2.45),0.,boat)
		_piece("Bead",Vector3(s*1.702,2.13,-5.),0.,boat)
	return boat

func _build() -> void:
	var raw:=MESHES.instantiate()
	for item:MeshInstance3D in raw.find_children("*","MeshInstance3D",true,false):
		rack[str(item.name)]=item.mesh
	raw.free()
	glow=_material("ffac54","ff852b",.51)
	ember=_material("ff9148","ff5a18",1.1)
	var finishes:Dictionary={"Wood":[.65,.016], "Silk":[.85,.01], "Roof":[.52,.11], "Brass":[.39,.49], "Coal":[.68,.072],"Ceramic":[.31,.033]}
	for id in finishes:
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://voyage/liuhuo/glaze.gdshader")
		mat.set_shader_parameter("weathered",preload("res://voyage/art/Diffuse.jpg"))
		mat.set_shader_parameter("wood",1.0 if id=="Wood" else 0.)
		mat.set_shader_parameter("rough",finishes[id][0])
		mat.set_shader_parameter("metal",finishes[id][1])
		paints[id]=mat
	_piece("Pierveneer",Vector3.ZERO)
	shuttle=make_ferry(self,true)
	shuttle.position=BERTH
	for x in [17.94,-19.83]:
		_piece("Gate",Vector3(x,0,0))
		for side in [1.,-1.]:
			_scripture("留 火 渡" if x>0 else "等 你 动 筷",Vector3(x+side*.736,3.869,0),side*PI/2,.0065)
			for s in [-1,1]:
				_piece("Lamp",Vector3(x+.55*side,2.89,s*1.953))
	for x in [9.,-1.,-11.]:
		_piece("String",Vector3(x,0,0))
		for side in [-1,1]:
			for i in 4:
				var z:float=(1.1+i*1.42)*side
				var light:=_piece("Bead",Vector3(x,2.97+.94*pow(z/8.46,2),z))
				strings.append(light)
	_piece("Banquet",TABLE)
	for s in [-1.,1.]:
		var top:=Vector3(SIDEBOARD.x,0.,SIDEBOARD.z*s)
		var ay:=PI if s>0 else 0.
		var basis:=Basis(Vector3.UP,ay)
		_piece("Sideboard",top,ay)
		for j in 7:
			var i:=j+(7 if s>0 else 0)
			var x:float=(j-3)*.655
			sweets.append(_piece("Taste%d"%i,top+basis*Vector3(x,.921,0),ay))
			nameplates.append(_scripture(game.tales.locals[i].who,top+basis*Vector3(x,.714,.421),ay,.001356))
		var lamp:=OmniLight3D.new()
		lamp.position=top+basis*Vector3(0,2.86,.672)
		lamp.omni_range=4.915
		lamp.light_specular=.24
		lamp.light_color=Color("ffce8c")
		add_child(lamp)
		pantry_lights.append(lamp)
	for i in POST.size():
		var at:Vector3=POST[i]
		var ay:float=AZ[i]
		var b:=Basis(Vector3.UP,ay)
		_piece("Store%d"%i,at,ay)
		_scripture(cooks[i].sign,at+b*Vector3(0,2.563,1.936),ay,.00433)
		var setup:=Cuisine.new()
		stoves.append(setup)
		setup.connect_stove(self,i)
		var material:=_material("fff2cd","ff9129",.3)
		lamps.append(material)
		for side in [-1.,1.]:
			var lamp:=_piece("Lamp",at+b*Vector3(1.752*side,1.785,1.376))
			_set_material(lamp,material)
		var spot:=OmniLight3D.new()
		spot.omni_range=4.85
		spot.light_color=Color("ffd4a4")
		spot.omni_attenuation=1.6
		spot.light_specular=.26
		spot.position=at+b*Vector3(.95,2.3,1.81)
		spot.shadow_enabled=false
		add_child(spot)
		glows.append(spot)
		var steam:CPUParticles3D=game.store.get_node("汤汽2").duplicate()
		steam.position=at+b*Vector3(-1.436,[1.318,1.56,1.55,1.318,1.318,1.318,1.779,1.59,1.318][i],1.046)
		steam.amount=9
		steam.lifetime=.39
		add_child(steam)
		smoke.append(steam)
		if i<8:
			var plate:=TABLE+Vector3(-.325 if i<4 else .325,.848,((i%4)-1.5)*1.22)
			dishes.append(_piece("Food%d"%i,plate,PI*.5))
			var gift:=_piece("Bead",at+b*Vector3(-.606,2.08,1.31))
			gift.scale=Vector3.ONE*.69
			stars.append(gift)
		else:
			dishes.append(_piece("Food8",TABLE+Vector3(.34,.848,0)))
	for i in 14:
		var lamp:=_piece("Bead",Vector3(-25.8,1.47,(i-6.5)*.718))
		lamp.scale=Vector3.ONE*.82
		stamps.append(lamp)
	for s in [-1,1]:
		var text:=_scripture("一 刻 换 班" if s<0 else "桌 随 人 走",Vector3(-25.387,2.4,s*1.66),PI/2,.00382)
		ending_flags.append(text)
	for z in [-2.41,0.,2.41]:
		var light:=OmniLight3D.new()
		light.position=TABLE+Vector3(.5,2.48,z)
		light.light_color=Color("ffd694")
		light.omni_range=4.51
		light.light_specular=.32
		add_child(light)
		glows.append(light)
	_built=true
	apply_record()

func apply_record(animated:=-1) -> void:
	_flames=game.firelights
	_shift=game.signatures
	_last_seat=game.last_table
	_letters=game.logbook>>1
	finished=_last_seat!=0
	if not _built:
		return
	for i in 9:
		stoves[i].remember()
		var on:bool=finished if i==8 else bool(_flames&(1<<i))
		dishes[i].visible=on
		if i<8:
			stars[i].visible=bool(_letters&(1<<i))
		if i==animated and on:
			dishes[i].scale=Vector3.ONE*.28
			dishes[i].create_tween().tween_property(dishes[i],"scale",Vector3.ONE,.39).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_light_index=i
			_serve_flash=.55
	for i in 14:
		stamps[i].visible=bool(_shift&(1<<i))
		sweets[i].visible=stamps[i].visible
		nameplates[i].visible=stamps[i].visible
	for k in 2:
		ending_flags[k].visible=_last_seat==k+1
	_relight()

func _relight() -> void:
	for mat:ShaderMaterial in paints.values():
		mat.set_shader_parameter("night",night)
		mat.set_shader_parameter("rain",1.0 if game.weather==4 else 0.)
	glow.emission_energy_multiplier=.25+night*1.21
	for i in 9:
		var on:bool=bool(_flames&(1<<i)) if i<8 else game.host_met>0
		lamps[i].albedo_color=Color("ffbc67" if on else "8fb8ab")
		lamps[i].emission=Color("ff911e" if on else "5c928f")
		lamps[i].emission_energy_multiplier=(.40+night*1.68) if on else (.11+night*.27)
		glows[i].light_energy=(.78+1.3*night) if on else (.79+1.34*night)
		glows[i].light_color=Color("ffcca0" if on else "ffe2bf")
		var dist:float=_camera.distance_squared_to(CENTER+POST[i])
		glows[i].visible=dist < (12.*12. if low else 26.*26.)
		smoke[i].emitting=not low and i not in [2,7] and dist<18.*18.
	for scene_light in pantry_lights:
		scene_light.visible=_camera.distance_squared_to(CENTER+TABLE)<23.*23.
		scene_light.light_energy=.94+1.32*night
	for i in range(9,glows.size()):
		glows[i].light_energy=(1.47 if finished else .49)*(.55+night)
		glows[i].visible=_camera.distance_squared_to(CENTER+TABLE)<28.*28.

func _refresh(p:Vector3) -> void:
	_last=p
	var radius:=16. if low else 28.
	_wanted.clear()
	for i in 9:
		var d:=p.distance_to(actor_pos(i))
		if d>radius+3. and people.has(i):
			stoves[i].reset()
			people[i].node.queue_free()
			people.erase(i)
		elif d<radius and not people.has(i):
			_wanted.append(i)
	_wanted.sort_custom(func(i,j):return actor_pos(i).distance_squared_to(p)>actor_pos(j).distance_squared_to(p))
	_relight()

func model_path(i:int) -> String:
	return CAST+str(cooks[i].id)+".glb"

func _stream() -> void:
	if _pending>=0:
		var path:=model_path(_pending)
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var packed:=ResourceLoader.load_threaded_get(path) as PackedScene
		var id:=_pending
		_pending=-1
		if not packed:
			push_error("无法载入掌灶人 "+path)
			return
		if id in _wanted and not people.has(id):
			_wanted.erase(id)
			var npc:=packed.instantiate() as Node3D
			var animator:=npc.get_node("AnimationPlayer") as AnimationPlayer
			for action in ["idle","greet","cook"]:
				if not animator.has_animation(action):
					push_error(path+" 缺动作 "+action)
					npc.free()
					return
			npc.position=POST[id]+Vector3.BACK.rotated(Vector3.UP,AZ[id])*STEP_IN
			npc.rotation.y=AZ[id]
			npc.name=cooks[id].id
			add_child(npc)
			animator.get_animation("idle").loop_mode=Animation.LOOP_LINEAR
			animator.play("idle")
			animator.seek(fposmod(id*.73,3.98),true)
			people[id]={"node":npc,"anim":animator}
	if _pending<0 and not _wanted.is_empty():
		_pending=_wanted.back()
		if ResourceLoader.load_threaded_request(model_path(_pending),"PackedScene")!=OK:
			push_error("找不到掌灶人 "+model_path(_pending))
			_wanted.pop_back()
			_pending=-1

func act(i:int, action:String) -> void:
	if not people.has(i):
		return
	var anim:AnimationPlayer=people[i].anim
	if action=="cook":
		if anim.current_animation=="cook" and stoves[i].on_stage:return
		anim.clear_queue()
		anim.get_animation("cook").loop_mode=Animation.LOOP_LINEAR
		anim.play("cook",.19)
		stoves[i].begin(people[i].node)
		return
	stoves[i].reset()
	anim.clear_queue()
	anim.play(action,.21)
	if action!="idle":
		anim.set_blend_time(action,"idle",.26)
		anim.queue("idle")

func dessert_near() -> int:
	if not in_market():return -1
	var q:Vector3=game.pos-CENTER
	if absf(absf(q.z)-SIDEBOARD.z)>2.91 or absf(q.x-SIDEBOARD.x)>3.:return -1
	var side:=1 if q.z>0. else 0
	var direction:=Vector3.FORWARD.rotated(Vector3.UP,game.yaw)
	var top:=Vector3(SIDEBOARD.x,0.,SIDEBOARD.z*(1. if side else -1.))
	if (top-q).normalized().dot(direction) < .21:return -1
	var xpos:=q.x+direction.x*minf(2.61,absf((top.z-q.z)/maxf(.05,absf(direction.z))))
	return side*7+clampi(3+roundi((xpos-SIDEBOARD.x)*(-1. if side else 1.)/.655),0,6)

func who_near() -> int:
	if not in_market() or game.traveling:
		return -1
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,game.yaw)
	for i in POST.size():
		var delta:Vector3=actor_pos(i)-game.pos
		if delta.length_squared()>3.91*3.91:
			continue
		if -delta.normalized().dot(Vector3.BACK.rotated(Vector3.UP,AZ[i]))<.54:
			continue
		if forward.dot(delta.normalized())>.41 and absf(game.pitch)<1.18:
			return i
	return -1

func _process(dt:float) -> void:
	if not _built:
		return
	if not _wanted.is_empty() or _pending>=0:
		_stream()
	if not visible or game.pos.distance_squared_to(CENTER)>83.*83.:
		return
	for i in people:
		if stoves[i].on_stage:
			var anim:AnimationPlayer=people[i].anim
			if anim.current_animation=="cook":stoves[i].animate(anim.current_animation_position)
			else:stoves[i].reset()
	closest=who_near()
	_time+=dt
	shuttle.position.y=BERTH.y+.037*sin(_time*1.34)
	shuttle.rotation.z=.013*sin(_time*.99)
	for i in strings.size():
		strings[i].rotation.x=.098*sin(_time*1.71+i*.37)+.04*sin(_time*.71)
	if _serve_flash>0:
		_serve_flash=maxf(_serve_flash-dt,0.)
		var k:=sin(PI*_serve_flash/.55)
		lamps[_light_index].emission_energy_multiplier=.40+night*1.68+2.11*k
		if _serve_flash==0.:
			_relight()

func _exit_tree() -> void:
	if _pending>=0:
		ResourceLoader.load_threaded_get(model_path(_pending))
		_pending=-1
