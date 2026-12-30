extends Node3D
## 灯下捎信的竹骨绢鲤，在各条原航线的收尾点上空认船。只负责视觉反馈。
const DYES:=["56b6a7","78b6d3","577fc4","df492e","e78d42","57bfc6","d7839c","e4aa39"]
var game
var market
var tip:Node3D
var fish:MeshInstance3D
var tail:MeshInstance3D
var beacon:MeshInstance3D
var tone:StandardMaterial3D
var letter:StandardMaterial3D
var at:=-1
var stamp:=false
var pivot:=Vector3.ZERO
var arrival:=Vector3.ZERO
var age:=0.
var burst:=0.
var waterline:=0.

func bind(host) -> void:
	game=host
	market=game.market
	name="信鲤"
	hide()

func _build() -> void:
	tip=Node3D.new()
	add_child(tip)
	fish=market._piece("CarpLetter",Vector3.ZERO,0.,tip)
	tail=market._piece("CarpTail",Vector3(-1.474,0,0),0.,tip)
	beacon=market._piece("Bead",Vector3(0,-2.368,0),0.,tip)
	beacon.scale=Vector3.ONE*1.41
	tone=market._material("ec9633","f39c48",.31)
	letter=market._material("fff7dc","ffe7ad",.43)
	for i in fish.mesh.get_surface_count():
		if fish.mesh.surface_get_material(i).resource_name.begins_with("CarpSilk"):
			fish.set_surface_override_material(i,tone)
	market._set_material(fish,letter)
	for piece in [fish,tail,beacon]:piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reset() -> void:
	hide()
	at=-1
	burst=0.

func tune() -> void:
	if at<0:return
	var has_letter:=bool(game.logbook&(1<<(at+1)))
	if has_letter and not stamp:burst=1.
	stamp=has_letter
	beacon.visible=stamp
	var base:=Color(DYES[at])
	tone.albedo_color=base
	tone.emission=base.lerp(Color("ff9c32"),.55 if stamp else .0)
	letter.albedo_color=Color("ffcb6a") if stamp else Color("fff4d3")
	letter.emission=Color("ffb853") if stamp else Color("9cdcc9")

func refresh(delta:float) -> void:
	if not game:return
	var i:int=game.course_id-1
	if game.mode!=game.SAIL or game.inbound or i<0 or i>7 or game.course.size()<2 or not game.harbor_departure:
		if at>=0:reset()
		return
	var end:Vector3=game.course[-1]
	if end.distance_squared_to(game.pos)>320.*320.:
		if at>=0:reset()
		return
	if not tip:_build()
	if at!=i or arrival!=end:
		at=i
		arrival=end
		var forward:Vector3=game.course[-2].direction_to(end)
		var right:=Vector3(-forward.z,0,forward.x)
		pivot=end+forward*14.4+right*(-8.61 if i in [1,3,4,7] else 8.61)+Vector3.UP*12.81
		global_position=pivot
		age=i*.81
		stamp=bool(game.logbook&(1<<(at+1)))
		burst=0.
		tune()
		show()
	age+=delta
	if stamp!=bool(game.logbook&(1<<(at+1))):tune()
	burst=move_toward(burst,0.,delta*.69)
	var pulse:=sin(PI*burst)
	global_position=pivot+Vector3(.59*sin(age*.83),.385*sin(age*1.712)+pulse*.681,.44*cos(age*.76))
	var dir:Vector3=game.eye.global_position-global_position
	rotation.y=atan2(dir.x,dir.z)
	tip.rotation=Vector3(-.174+.056*sin(age*1.4),.224*sin(age*.88),.141*sin(age*1.59)-.074)
	tail.rotation=Vector3(.016,.56*sin(age*2.31),.165*sin(age*1.88)+.12*pulse)
	beacon.rotation.z=.26*sin(age*2.31)
	waterline=global_position.y-3.2
	tone.emission_energy_multiplier=.394+(.349+.51*pulse if stamp else .064*sin(age*1.66))
	letter.emission_energy_multiplier=.95+1.32*pulse if stamp else .31

func _process(dt:float) -> void:
	refresh(dt)
