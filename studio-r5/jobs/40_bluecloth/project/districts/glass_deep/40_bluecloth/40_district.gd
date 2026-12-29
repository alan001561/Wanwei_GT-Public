extends Node3D
## 宿主仅移动根。公开坐标始终是岛内米，所有几何在根下以入口作精度锚点。
const Paths=preload("40_paths.gd")
const Objects=preload("40_objects.gd")
const Ground=preload("40_ground.gd")
const Market=preload("40_market.gd")
const Life=preload("40_life.gd")
const Weather=preload("40_weather.gd")
const Basin=preload("40_basin.gd")

signal street_event(details:Dictionary)

var floor_data=Ground.new()
var works=Objects.new()
var town=Market.new()
var life=Life.new(works.library)
var rainwork=Weather.new()
var basin=Basin.new()
var yard:Node3D
var holder:Node3D
var user_left:Node3D
var user_right:Node3D
var focus:=Vector3.ZERO
var heading:=0.
var low_detail:=false
var last_error:=""
var cloth:=PackedFloat32Array()
var fire:=PackedFloat32Array()
var cadence:=0.
var next_lights:=0.
var lit_count:=0
var travelling:=false
var raised:=false
var prepared:=false
var show_carry:=false
var _last_revision:=-1
var _clock:=0.
var _flicker_start:=0.
var _open_events:Dictionary={}
var _light_position:=Vector3(1.e6,0.,0.)
var _umbrella_damp:=-1.

func _ready() -> void:
	yard=Node3D.new()
	yard.name="40_靛雨灯街"
	yard.position=Paths.ORIGIN
	add_child(yard)
	floor_data.build(yard,works.material)
	town.build(yard,floor_data,works)
	basin.build(yard,works,floor_data)
	rainwork.build(yard,works,town,floor_data)
	holder=Node3D.new()
	holder.name="40_手持物接口"
	yard.add_child(holder)
	_make_socket("40_伞柄",Vector3(.394,1.29,-.127))
	_make_socket("40_提梁",Vector3(-.428,1.071,-.22))
	_make_socket("40_足下",Vector3.ZERO)
	cloth.resize(8)
	fire.resize(20)
	town.trim.visible=not low_detail
	prepared=true
	for id in _open_events:set_gate_open(id,_open_events[id])
	_sync(true)
	set_focus(focus+Paths.ORIGIN)

func _make_socket(label:String,p:Vector3) -> void:
	var socket:=Marker3D.new()
	socket.name=label
	socket.position=p
	holder.add_child(socket)

func set_focus(p:Vector3) -> void:
	if not p.is_finite():return
	focus=p-Paths.ORIGIN
	if not prepared:return
	holder.position=focus
	basin.set_focus(focus,low_detail)
	works.focus(yard,focus,low_detail)
	if _light_position.distance_squared_to(focus)>.37:_light_budget()

func set_night(amount:float) -> void:
	if not is_finite(amount):return
	life.state.night=clampf(amount,0.,1.)
	if prepared:
		works.apply_climate(life.state.damp,life.state.rain,life.state.night,true)
		_light_budget()

func set_low_detail(enabled:bool) -> void:
	low_detail=enabled
	if not prepared:return
	town.trim.visible=not enabled
	basin.set_focus(focus,enabled,true)
	works.focus(yard,focus,low_detail,true)
	_sync(true)

func floor_height(p:Vector3) -> float:
	if not prepared or not Paths.contains(p) or not p.is_finite():return -INF
	var h:float=floor_data.floor_at(p-Paths.ORIGIN)
	return h+Paths.ORIGIN.y if is_finite(h) else -INF

func blocked(p:Vector3) -> bool:
	return not prepared or not p.is_finite() or not Paths.contains(p) or floor_data.stops(p-Paths.ORIGIN)

func anchors() -> Array:
	var base:=Paths.ORIGIN
	var result:Array=[
		{"id":Life.TAG+"spawn","position":base,"kind":"spawn"},
		{"id":Life.TAG+"return","position":base+Vector3.BACK*7.,"kind":"return"}
	]
	for id in Paths.GATES:
		var info:Array=Paths.GATES[id]
		result.append({"id":id,"position":base+info[0],"kind":"gate","normal":info[1],"open":floor_data.opened[id]})
	for item:Dictionary in life.stops:
		if item.kind=="return":continue
		result.append({"id":item.id,"position":item.pos+base,"kind":item.kind,"title":item.title})
	return result

func set_gate_open(id:String,enabled:bool) -> void:
	if not Paths.GATES.has(id):return
	if not prepared:
		_open_events[id]=enabled
		return
	floor_data.set_gate(id,enabled)
	basin.portal_covers[id].visible=not enabled
	for part:Node3D in town.seam_rope[id]:
		part.visible=not enabled

func snapshot() -> Dictionary:
	return life.state.duplicate(true)

func restore(state:Dictionary) -> void:
	if not life.restore(state):
		last_error=life.last_error
		return
	last_error=""
	if prepared:_sync(true)

# 可选的宿主持物绑定。只读取外部节点变换，人物、输入、镜头均留在宿主。
func bind_hands(left:Node3D=null,right:Node3D=null) -> void:
	user_left=left
	user_right=right

func set_traveller(p:Vector3,yaw:float,moving:bool,can_carry:=true) -> void:
	if not p.is_finite() or not is_finite(yaw):return
	heading=yaw
	travelling=moving
	show_carry=can_carry
	set_focus(p)
	if prepared:_hold()

func available(p:Vector3) -> Array:
	if not prepared or not p.is_finite() or not Paths.contains(p):return []
	var close:Array=life.near(p-Paths.ORIGIN)
	if close.is_empty() or blocked(p):return []
	for item:Dictionary in close.duplicate():
		if item.kind=="end" and floor_data.opened[item.key.get_slice("/",1)]:
			close.erase(item)
		elif not floor_data.can_reach(p-Paths.ORIGIN,item.pos):
			close.erase(item)
	return close

func use_near(p:Vector3,selected:=0) -> Dictionary:
	var close:=available(p)
	if close.is_empty():return {}
	var result:Dictionary=life.action(close[posmod(selected,close.size())])
	return _feedback(result)

func fold_umbrella() -> Dictionary:
	return _feedback(life.umbrella())

func _feedback(result:Dictionary) -> Dictionary:
	if result.is_empty():return {}
	_flicker_start=_clock
	_sync(false)
	street_event.emit(result)
	return result

func set_raining(raining:bool) -> void:
	life.state.raining=raining

func _hold() -> void:
	var stage:int=life.state.stage
	var wave:=sin(cadence)*.028 if travelling else sin(_clock*1.7)*.005
	holder.rotation.y=heading
	holder.get_node("40_伞柄").position.y=1.29+wave
	holder.get_node("40_提梁").position.y=1.071-wave
	var umbrella:MeshInstance3D=town.fabrics[1]
	var caddy:MeshInstance3D=town.caddy
	var personal:=stage in [2,3,5,6]
	umbrella.visible=not personal or show_carry
	if stage<2:
		var s:Array=Life.FABRICS[1]
		umbrella.transform=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(s[0],s[1],s[2]))
	elif stage==4:
		umbrella.transform=Transform3D(Basis(Vector3.UP,.38),Life.RACK+Vector3.UP*1.211)
	else:
		var hand:Transform3D=yard.global_transform.affine_inverse()*(user_right.global_transform if is_instance_valid(user_right) else holder.get_node("40_伞柄").global_transform)
		var tilt:=Basis(Vector3.BACK,-.082+wave*.31)
		umbrella.transform=hand*Transform3D(tilt,-(tilt*works.library.cloth02.hooks["握处"]))
	caddy.visible=stage<=2 or (stage in [3,5] and show_carry)
	if stage<=2:caddy.transform=Transform3D(Basis(Vector3.UP,.48),Life.FOOD+Vector3.UP*.798)
	elif stage==3 or stage==5:
		var hand:Transform3D=yard.global_transform.affine_inverse()*(user_left.global_transform if is_instance_valid(user_left) else holder.get_node("40_提梁").global_transform)
		var tilt:=Basis(Vector3.RIGHT,wave*2.1)
		caddy.transform=hand*Transform3D(tilt,-(tilt*works.library.caddy.hooks["握处"]))

func _silk(force:=false) -> void:
	var s:Dictionary=life.state
	var wet:float=1.-s.dry if s.stage==4 else s.rain if s.stage>4 else s.damp
	if not force and absf(wet-_umbrella_damp)<.004 and wet>0. and wet<1.:return
	if not force and wet==_umbrella_damp:return
	_umbrella_damp=wet
	for mat:ShaderMaterial in works.silks[1]:mat.set_shader_parameter("silk_damp",wet)

func _light_budget() -> void:
	if not prepared:return
	_light_position=focus
	var candidates:=[]
	for i in town.hearts.size():
		var l:Dictionary=town.hearts[i]
		var light:OmniLight3D=l.light
		light.visible=false
		var range2:float=(l.base-focus).length_squared()
		if range2<(17.*17. if low_detail else 26.*26.) and fire[i]>.01:
			candidates.append([range2,i])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	lit_count=mini(3 if low_detail else 6,candidates.size())
	for j in lit_count:
		var i:int=candidates[j][1]
		var l:Dictionary=town.hearts[i]
		var light:OmniLight3D=l.light
		light.visible=true
		light.light_energy=(.53+1.34*life.state.night)*l.energy*fire[i]*(.982+.018*sin(_clock*3.+l.phase))

func _sync(force:bool) -> void:
	var s:Dictionary=life.state
	if force or _last_revision!=life.revision:
		town.supper.visible=s.servings==1
		town.parcel.visible=s.gifts==1
		for i in town.chores.size():town.chores[i].visible=s.craft[i]
		_last_revision=life.revision
	_hold()
	if force:
		for i in 8:
			cloth[i]=1. if s.cloth[i] else 0.
			works.reveal(i,cloth[i])
		for i in 20:
			fire[i]=1. if s.lamps[i] else 0.
			works.shine(i,fire[i])
		works.apply_climate(s.damp,s.rain,s.night,true)
		_silk(true)
		_light_budget()
		rainwork.update(focus,s,cloth,0.,low_detail,true)

func _process(dt:float) -> void:
	if not prepared:return
	advance(minf(dt,.14))

func advance(dt:float) -> void:
	_clock+=dt
	if travelling:cadence+=dt*9.51
	life.advance(dt)
	var s:Dictionary=life.state
	basin.animate(focus,dt,s.rain)
	works.apply_climate(s.damp,s.rain,s.night)
	_silk()
	_hold()
	for i in 8:
		var goal:=1. if s.cloth[i] else 0.
		# 走近有帘的门洞时自动让出通路，不改变玩家选定的收展状态。
		if i in [0,3,6]:
			var p:Array=Life.FABRICS[i]
			if absf(p[0]-focus.x)<1.41 and absf(p[2]-focus.z)<1.87:goal=0.
		var before:=cloth[i]
		cloth[i]=move_toward(before,goal,dt*2.04)
		if absf(cloth[i]-before)>.000001:
			works.reveal(i,smoothstep(0.,1.,cloth[i]))
	for i in 20:
		var was:=fire[i]
		fire[i]=move_toward(was,1. if s.lamps[i] else 0.,dt*4.48)
		if absf(fire[i]-was)>.000001:works.shine(i,fire[i])
		var fixture:Dictionary=town.hearts[i]
		if fixture.base.distance_squared_to(focus)<(13.*13. if low_detail else 35.*35.):
			fixture.fixture.rotation.z=sin(_clock*1.52+fixture.phase)*(.023+.057*s.rain)
			if i==17:fixture.fixture.rotation.y=_clock*.34
	next_lights-=dt
	if next_lights<=0.:
		next_lights=.12
		_light_budget()
	rainwork.update(focus,s,cloth,dt,low_detail)
