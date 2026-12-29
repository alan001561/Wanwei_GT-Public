extends Node3D
const Beast:=preload("33_beast.gd")
const Trace:=preload("33_mark.gd")
const Duel:=preload("33_duel.gd")
var world
var lib
var pets:=[]
var ram
var shadows:=[]
var hints:=[]
var strikes:=[]
var arms: Node3D
var knife: MeshInstance3D
var bow: MeshInstance3D
var string: MeshInstance3D
var spare: MeshInstance3D
var projectiles:=[]
var coal: MeshInstance3D
var fragrance: MeshInstance3D
var lights:=[]
var local_lamps:=[]
var dirty:=""
var clock:=0.
var effect_clock:=0.
var burst_seq:=0
var last_confirm:=-1
var prop_mount:Node3D
var depth_limit:=0.
var held_flash: Node3D

func setup(district: Node3D) -> void:
	world=district;lib=world.library
	for i in 4:
		var species:String=["tapir","fox","bird","ram"][i]
		var size:float=[.812,.754,.718,1.62][i]
		var beast:=Beast.new();beast.name="33_"+species;add_child(beast)
		beast.make(lib,species,size,[.826,-.731,1.113,0.][i])
		if i==3:ram=beast
		else:pets.append(beast)
		var shade:=Trace.new();add_child(shade)
		shade.shape(null,Vector3.ZERO,Vector3.BACK,3,Color("#1e1324"),0.,1.,PI,0.,Vector2(1.22,1.46)*size)
		shadows.append(shade)
	arms=Node3D.new();arms.name="33_手持器物";add_child(arms)
	knife=lib.put(arms,"knife");bow=lib.put(arms,"bow");string=lib.put(arms,"string");spare=lib.put(arms,"arrow")
	arms.visible=false
	coal=lib.put(self,"ember");coal.visible=false
	var ht: Array=world.place.rooms[4]
	fragrance=lib.put(self,"vapor",ht[2]+Vector3.UP*1.314,0.,Vector3(.59,.71,.59))
	fragrance.visible=false
	for hall in world.place.rooms:
		var lamp:=OmniLight3D.new();lamp.name="33_窗火";lamp.position=hall[1]+Vector3.UP*2.185
		lamp.omni_range=5.61;lamp.light_color=Color("#ffc687");lamp.light_energy=.71;add_child(lamp);local_lamps.append(lamp)
	for i in 3:
		var trace33:=Trace.new();trace33.name="33_预警_%d"%i;add_child(trace33);trace33.visible=false;hints.append(trace33)
	var mote_seed:=RandomNumberGenerator.new();mote_seed.seed=331810
	for i in 18:
		var item: MeshInstance3D=lib.put(self,"spark");item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center: Vector3=world.place.at(mote_seed.randf_range(-14,14),mote_seed.randf_range(-71,-3))
		lights.append([item,center,mote_seed.randf_range(.2,4.9)])
	reset();show_frame(0.)

func reset() -> void:
	dirty="";last_confirm=-1
	for item in strikes:item[0].free()
	strikes.clear()
	for node in hints:node.visible=false
	for arrow in projectiles:arrow.free()
	projectiles.clear()

func emit(p: Vector3,kind: String, total: int) -> void:
	burst_seq+=1
	if world.low_detail:total=maxi(2,int(total/2.))
	for i in total:
		var seed33:=float(i)+burst_seq*.293
		var a:=2.39996*seed33
		var v:=Vector3(cos(a)*2.023,1.97+.723*sin(3.828*a),sin(a)*2.023)
		var part: MeshInstance3D=lib.put(self,kind,p,a,Vector3.ONE*(.56+.164*cos(a*3.)))
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strikes.append([part,0.,.305+.04*sin(a),p,v,a])

func sync_events(battle: Array, notes: Array) -> void:
	var d=world.journey.duel
	for e in battle:
		var center: Vector3=d.pos+Vector3.UP*1.147
		match e.id:
			"impact","counter","final_impact","molt":emit(d.boss+Vector3.UP*1.53+(d.pos-d.boss).normalized()*1.39,"spark",11 if e.id=="impact" else 16)
			"parry","guard":emit(center+d.face*.659,"spark",9)
			"evade","dash":emit(d.pos+Vector3.UP*.236,"petal",7)
			"settled":emit(d.boss+Vector3.UP*1.7,"petal",22)
	for e in notes:
		match e.id:
			"right":emit(world.place.at(2,-9)+Vector3.UP*.701,"spark",9)
			"light":emit(world.place.at(-5,-3)+Vector3.UP*.821,"spark",16)
			"pet":
				if e.has("index"):pets[e.index].nod=1.
			"story":last_confirm=e.index

func update_strikes(dt: float) -> void:
	for i in range(strikes.size()-1,-1,-1):
		var e: Array=strikes[i];e[1]+=dt
		var ratio:float=e[1]/e[2]
		if ratio>=1.:
			e[0].free();strikes.remove_at(i);continue
		var particle: Node3D=e[0]
		particle.position=e[3]+e[4]*e[1]-Vector3.UP*5.28*e[1]*e[1]
		particle.rotation=Vector3(ratio*4.9,e[5]+ratio*4.33,ratio*2.677)
		particle.scale=Vector3.ONE*(.881*(1.-ratio*ratio))

func warning(d) -> void:
	if not d.active or not d.mode in ["wind","hit"]:
		if not dirty.is_empty():
			for node in hints:node.visible=false
			dirty=""
		lib.glazes.ram.set_shader_parameter("alert",0.)
		return
	var label:="%d_%d_%d"%[d.stage,d.move_id,d.sequence]
	if label!=dirty:
		dirty=label
		var zones: Array=d.zones()
		for i in 3:
			var node=hints[i]
			node.visible=i<zones.size()
			if not node.visible:continue
			var area: Array=zones[i]
			var tint:Color=[Color("#ffb646"),Color("#ff7549"),Color("#ff556a")][d.stage-1]
			node.shape(world.terrain,area[1],d.heading,area[0],tint,area[2],area[3],area[4],area[5])
	var t:float=d.warning() if d.mode=="wind" else 1.
	lib.glazes.ram.set_shader_parameter("alert",.326+t*.67)
	for i in 3:
		if not hints[i].visible:continue
		var fade:=1.
		var burning:=1. if d.mode=="hit" else 0.
		if d.move_id==1:hints[i].paint.set_shader_parameter("front",d.charge_front())
		if d.move_id==5:
			if d.mode=="hit":
				var beat:int=d.wave_index()
				if beat>i:fade=0.;burning=0.
				elif beat<i:fade=.55;burning=0.
				elif not d.wave_active(i):fade=.21;burning=0.
			else:fade=.945-.184*i
		hints[i].pressure(t,burning,fade)

func _pose_arms(d) -> void:
	arms.visible=world.interactive and not d.failed
	if not arms.visible:return
	var direction:Vector3=d.face
	if d.attack_tick>=0:direction=d.swing_dir
	var right:=direction.cross(Vector3.UP)
	var height:=.941+sin(d.stride)*.028*minf(1.,d.speed.length()/3.)
	var turn:=atan2(direction.x,direction.z)
	var knife_up:bool=d.arm==0 or d.finishing>=0
	knife.visible=knife_up;bow.visible=not knife_up;string.visible=bow.visible
	spare.visible=bow.visible and d.attack_tick>=0 and d.attack_tick<=37
	arms.position=d.pos+right*(.455 if knife_up else -.34)+direction*(.21 if knife_up else .477)+Vector3.UP*height
	arms.rotation=Vector3(0,turn,0)
	if is_instance_valid(prop_mount):arms.global_position=prop_mount.global_position
	if d.finishing>=0:
		var t:=float(d.finishing)/72.
		knife.rotation=Vector3(lerpf(-1.33,.47,smoothstep(.23,.56,t)),.398*sin(TAU*t),.367)
		arms.position+=Vector3.UP*.59*sin(PI*t)+direction*.732*sin(PI*t)
	elif knife_up:
		if d.guard:knife.rotation=Vector3(-.91,1.131,1.18)
		elif d.attack_tick>=0:
			var t:=float(d.attack_tick)
			var windup:=smoothstep(0.,18.,t)
			var strike:=smoothstep(18.,31.,t)
			var recover:=smoothstep(32.,70.,t)
			knife.rotation=Vector3(.264-.63*windup+.64*strike,-.36-.559*windup+1.838*strike-1.28*recover,1.343*windup*(1.-recover))
			arms.position+=direction*(.189+.419*sin(strike*PI))*(1.-recover)+Vector3.UP*.231
		else:knife.rotation=Vector3(.352,-.346,-.119)
	else:
		var draw:=smoothstep(0.,37.,float(d.attack_tick))*(1.-smoothstep(37.,42.,float(d.attack_tick)))
		arms.position+=Vector3.UP*(.231+draw*.09)
		bow.rotation.z=-.371+.281*draw;string.rotation.z=bow.rotation.z
		string.scale.z=1.+.35*draw;string.position.z=.075*draw
		spare.position=Vector3(0,.02,.527-.416*draw)
	coal.visible=world.journey.has_coal()
	coal.position=d.pos-right*.509+Vector3.UP*(1.133+.046*sin(clock*3.))
	while projectiles.size()<d.arrows.size():projectiles.append(lib.put(self,"arrow"))
	while projectiles.size()>d.arrows.size():projectiles.pop_back().free()
	for i in projectiles.size():
		projectiles[i].position=d.arrows[i].p
		var dir:Vector3=d.arrows[i].v
		projectiles[i].rotation=Vector3(-atan2(dir.y,Vector2(dir.x,dir.z).length()),atan2(dir.x,dir.z),0.)

func show_frame(dt: float) -> void:
	clock+=dt
	var j=world.journey;var d=j.duel
	var away:bool=world.place.distant
	for i in 4:
		shadows[i].visible=not away
		if i<3:pets[i].visible=not away
		else:ram.visible=not away
	for lamp in local_lamps:
		lamp.visible=not away and not world.low_detail and lamp.position.distance_squared_to(world.current)<42.*42.
		lamp.light_energy=.526+world.dusk*.466
	if not away:
		ram.pose_guardian(dt,d,d.boss)
		shadows[3].position=d.boss
		shadows[3].pressure(0.,0.,clampf(1.-(ram.position.y-d.boss.y)*.372,.28,1.))
		for i in 3:
			var q:Vector3=j.pet_pos[i]
			var approach:Vector3=j.pet_targets[i]-q
			var forward:Vector3=(d.pos-q if q.distance_to(d.pos)<6. else Vector3(-q.x,0,8190.-q.z))
			if approach.length()>.06:forward=approach
			var nap:bool=not j.lit and q.distance_to(d.pos)>7.12 and i!=2
			pets[i].pose(dt,q,forward,.33 if i in j.fed else 0.,nap,.0,.041*absf(sin(clock*3.)) if i==2 else 0.,-.071,false)
			shadows[i].position=q
	fragrance.visible=j.incense and not away
	for rec in lights:
		var mote:Node3D=rec[0]
		mote.visible=not away and not world.low_detail and not d.active
		if not mote.visible:continue
		var phase:float=fposmod(clock*.148+rec[2],1.)
		mote.position=rec[1]+Vector3(sin(phase*7.23+rec[2])*.73,.062+phase*3.42,cos(phase*3.41)*.327)
		mote.scale=Vector3.ONE*(.018+.177*sin(phase*PI))
	warning(d);_pose_arms(d);update_strikes(dt)
