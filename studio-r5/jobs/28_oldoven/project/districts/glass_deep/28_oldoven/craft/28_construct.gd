extends RefCounted

const Frame=preload("28_joinery.gd")
const Mason=preload("../land/28_mason.gd")
var bank
var contact
var parent:Node3D
var parts:Dictionary={}
var sparks:Dictionary={}
var door_leaves:Dictionary={}
var mills:Dictionary={}
var lamps:Dictionary={}
var stage_ovens:Dictionary={}
var stations:Dictionary={}
var lamp_switches:Dictionary={}
var bread_skin:ShaderMaterial
var preview_node:MeshInstance3D
var ghost_kind:=-1
var _night:=0.
var _low:=false

func _init(host:Node3D,solver,gallery) -> void:
	bank=gallery
	bread_skin=bank.material.duplicate()
	contact=solver
	parent=Node3D.new()
	parent.name="28_自建窑房"
	host.add_child(parent)

static func tag(serial:int) -> String:
	return "28_oldoven_frame_%d"%serial

func remove(serial:int) -> void:
	contact.clear(tag(serial))
	if parts.has(serial):
		parts[serial].free()
	for index in [parts,sparks,door_leaves,mills,lamps,stage_ovens,stations,lamp_switches]:index.erase(serial)

func rebuild(frame) -> void:
	hide_preview()
	for serial in parts.keys():remove(serial)
	for r in frame.records:place(r)

func _shapes(r:Dictionary,node:Node3D) -> void:
	var group:=tag(r.uid)
	contact.clear(group)
	if node.has_node("28_接触"):
		node.get_node("28_接触").free()
	var body:=Node3D.new()
	body.name="28_接触"
	node.add_child(body)
	for box in Frame.specs(r):
		var world:Vector3=r.at+Frame.turn(box[0],r.yaw)
		var angle:float=r.yaw+box[2]
		var size:Vector3=box[1]
		var hit=contact.box(body,world,size,angle,group,group)
		if box[3]:
			hit.walk_top=true
			var surface:Vector3=world+Vector3.UP*size.y*.5
			contact.plane(surface,size.x,size.z,angle,group,"28_stairs" if r.kind in [12,13,26] else "28_deck")

func _legs(r:Dictionary,node:Node3D) -> void:
	var m:=Mason.new(contact,r.at)
	var layer:=tag(r.uid)
	var level:float=r.at.y-(.214 if r.kind==1 else .204)
	for foot in r.legs:
		var height:float=level-foot.y
		if height<.001:continue
		var rock:float=minf(.134,height)
		var shoe:Vector3=foot+Vector3.UP*rock
		m.beam(foot,shoe,.451,.427,Color("807069"),2,true)
		if height>rock+.001:
			m.beam(shoe,Vector3(foot.x,level,foot.z),.228,.218,Color("784327"),0,true)
		contact.box(null,foot+Vector3.UP*height*.5,Vector3(.447,height,.427),r.yaw,layer,layer)
		if height>.369:
			var inward:Vector3=Frame.turn(Vector3(-signf(Frame.turn(foot-r.at,-r.yaw).x),0,0),r.yaw)
			m.beam(shoe,foot+Vector3.UP*height+inward*.453,.089,.097,Color("b06e41"),0,true)
	if not m.positions.is_empty():m.commit(node,bank.material,"落坡脚")

func _cross_beams(r:Dictionary,node:Node3D) -> void:
	# 与首对承重点垂直搭榫，梁端吃入墙顶。三道实梁同步进入 specs 的顶下碰撞。
	var m:=Mason.new(contact,r.at)
	var angle:float=r.yaw+r.joist
	var along:=Frame.turn(Vector3.BACK,angle)
	var across:=Frame.turn(Vector3.RIGHT,angle)
	for x in [-1.28,0.,1.28]:
		var p:Vector3=r.at+across*x-Vector3.UP*.289
		m.beam(p-along*1.833,p+along*1.833,.176,.178,Color("78452d"))
		for side in [-1,1]:
			var cuff:Vector3=p+along*side*1.541
			m.beam(cuff-along*.066,cuff+along*.066,.194,.194,Color("af6734"),4)
			m.beam(cuff-Vector3.UP*.093,cuff-Vector3.UP*.112,.057,.069,Color("d18d4d"),4)
	m.commit(node,bank.material,"楼板穿榫")

func place(r:Dictionary) -> void:
	if parts.has(r.uid):remove(r.uid)
	var node:=Node3D.new()
	node.name=tag(r.uid)
	parent.add_child(node)
	parts[r.uid]=node
	var scale_by:=Vector3(1,r.get("factor",1.),1)
	bank.put(node,"k%02d"%r.kind,r.at,r.yaw,scale_by)
	_shapes(r,node)
	match r.kind:
		0,1:_legs(r,node)
		11:_cross_beams(r,node)
		4:
			var hinge:Vector3=r.at+Frame.turn(Vector3(-.98,0,-1.85),r.yaw)
			door_leaves[r.uid]=bank.put(node,"door",hinge,r.yaw+(PI*.5 if r.open else 0.))
		18:
			var flames:=Node3D.new()
			flames.name="28_温窑"
			node.add_child(flames)
			flames.position=r.at
			flames.rotation.y=r.yaw
			sparks[r.uid]=bank.put(flames,"flame",Vector3(0,1.02,.578))
			bank.put(flames,"embers")
			var glow:=_light(flames,Vector3(0,1.18,.849),3.23,Color("ff853b"))
			var loaf=bank.put(node,"loaf",r.at+Frame.turn(Vector3(0,1.006,.574),r.yaw),r.yaw,Vector3.ONE*.748)
			loaf.material_override=bread_skin
			flames.visible=false
			loaf.visible=false
			stage_ovens[r.uid]=[flames,loaf,glow]
		19:
			bank.put(node,"kneaded",r.at+Vector3.UP*.892,r.yaw,Vector3.ONE,43.)
			stations[r.uid]=[bank.put(node,"dough",r.at+Vector3.UP*.917,r.yaw),bank.put(node,"cut",r.at+Vector3.UP*.917,r.yaw)]
		20:stations[r.uid]=[bank.put(node,"dough",r.at+Vector3.UP*1.671,r.yaw)]
		21:
			mills[r.uid]=bank.put(node,"grind",r.at,r.yaw)
			stations[r.uid]=[Mason.new(contact,r.at).flour_bowl(node,bank.material,r.yaw)]
		25:
			var lamp:=_light(node,r.at+Frame.turn(Vector3(.312,1.799,.124),r.yaw),5.32,Color("ffb560"))
			lamps[r.uid]=lamp
			lamp_switches[r.uid]=false
			lamp.light_energy=1.034*_night
			lamp.visible=not _low
	for model in stations.get(r.uid,[]):model.visible=false

func _light(host:Node3D,pos:Vector3,radius:float,c:Color) -> OmniLight3D:
	var lamp:=OmniLight3D.new()
	lamp.position=pos
	lamp.light_color=c
	lamp.omni_range=radius
	lamp.light_energy=1.81
	lamp.omni_attenuation=1.295
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=25.0
	lamp.distance_fade_length=6.0
	host.add_child(lamp)
	return lamp

func door_change(r:Dictionary) -> void:
	_shapes(r,parts[r.uid])
	var leaf=door_leaves[r.uid]
	var target:float=r.yaw+(PI*.5 if r.open else 0.)
	if leaf.has_meta("_28_swing"):
		var old=leaf.get_meta("_28_swing")
		if old and old.is_valid():old.kill()
	var tween:Tween=leaf.create_tween()
	leaf.set_meta("_28_swing",tween)
	target=leaf.rotation.y+angle_difference(leaf.rotation.y,target)
	tween.tween_property(leaf,"rotation:y",target,.241).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func show_preview(plan:Dictionary,cursor:Vector3,kind:int,angle:float) -> void:
	var r:Dictionary=plan.get("record",{})
	if r.has("kind"):kind=r.kind
	if kind!=ghost_kind or not is_instance_valid(preview_node):
		hide_preview()
		preview_node=bank.put(parent,"k%02d"%kind,cursor,angle)
		preview_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost_kind=kind
	preview_node.material_override=bank.valid if plan.ok else bank.invalid
	preview_node.position=r.get("at",cursor)
	preview_node.rotation.y=r.get("yaw",angle)
	preview_node.scale=Vector3(1.,r.get("factor",1.),1.)

func hide_preview() -> void:
	if is_instance_valid(preview_node):preview_node.free()
	ghost_kind=-1

func stage(recipe) -> void:
	for key in stage_ovens:
		var entry=stage_ovens[key]
		entry[0].visible=key==recipe.oven and recipe.phase in [7,8]
		entry[1].visible=entry[0].visible
		entry[2].visible=not _low
		if entry[1].visible:_roast(entry,recipe)
	for key in stations:
		var table:Array=stations[key]
		var here:bool=tag(key)==recipe.brew_at
		if table.size()==2:
			table[0].visible=here and recipe.phase==3
			table[1].visible=here and recipe.phase==6
		elif mills.has(key):table[0].visible=here and recipe.phase==2 and recipe.grinding<=0.
		else:
			table[0].visible=here and recipe.phase in [4,5]
			if table[0].visible:_rise(table[0],recipe)
	for key in lamps:lamp_switches[key]=recipe.visited.has(tag(key))
	lighting(_night,_low)

func lighting(dusk:float,low:bool) -> void:
	_night=dusk
	_low=low
	bread_skin.set_shader_parameter("dusk",dusk)
	bread_skin.set_shader_parameter("simple",low)
	for key in lamps:
		var node=lamps[key]
		var boost:bool=lamp_switches.get(key,false)
		node.light_energy=1.034*dusk+(.83 if boost else 0.)
		node.visible=not low and (boost or dusk>.12)

func _rise(model:MeshInstance3D,recipe) -> void:
	var progress:float=1.-recipe.time_left/recipe.PROOF_SECONDS
	model.scale=Vector3.ONE.lerp(Vector3(1.16,1.58,1.25),smoothstep(0.,1.,progress))

func _roast(entry:Array,recipe) -> void:
	var progress:float=1.-recipe.time_left/recipe.HEAT_SECONDS
	var dome:=smoothstep(.03,.61,progress)
	var loaf:MeshInstance3D=entry[1]
	var fire:Node3D=entry[0]
	loaf.scale=Vector3(.68+.068*dome,.497+.296*dome,.664+.084*dome)
	loaf.position=fire.position+fire.basis*Vector3(0,1.006,.53+.184*smoothstep(.899,1.,progress))
	bread_skin.set_shader_parameter("browning",progress)

func animate(clock:float,recipe) -> void:
	for key in sparks:
		if stage_ovens[key][0].visible:
			_roast(stage_ovens[key],recipe)
			sparks[key].scale=Vector3(1.+.07*sin(clock*9.),.912+.164*sin(clock*13.2)+.087*cos(clock*19.5),1.)
			sparks[key].position=Vector3(.121,1.013,.398)
			stage_ovens[key][2].light_energy=1.63+.312*sin(clock*10.1)
	if recipe.grinding>0.:
		for key in mills:
			if tag(key)==recipe.brew_at:mills[key].rotation.y=clock*2.84
	if recipe.phase==4:
		for key in stations:
			if tag(key)==recipe.brew_at:_rise(stations[key][0],recipe)
