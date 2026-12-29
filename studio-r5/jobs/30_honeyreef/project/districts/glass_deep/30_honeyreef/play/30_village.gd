extends RefCounted
## 与玩家互动的器物、蜂群、近景动作。没有输入总控或主相机。

const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const Shapes=preload("res://districts/glass_deep/30_honeyreef/play/30_ground.gd")
const Atlas=preload("res://districts/glass_deep/30_honeyreef/play/30_atlas.gd")
const Keeper=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const P=Map.NS
const HIGH_INSECTS:=12
const LOW_INSECTS:=5
var gallery:Atlas
var ground:Shapes
var apiary:Keeper
var hall:Node3D
var pieces:={}
var anchors:={}
var beds:={}
var hives:={}
var bees:=[]
var lamps:=[]
var spark:MultiMeshInstance3D
var pollen:MultiMeshInstance3D
var pollen_start:=Vector3.ZERO
var pollen_end:=Vector3.ZERO
var pollen_path:=PackedVector3Array()
var glow:Node3D
var food:Node3D
var head:Node3D
var sweets:Node3D
var rotor:Node3D
var chimes:Node3D
var count:=0
var last:=-1
var phase:=0.
var pop:=0.
var center:=Vector3.ZERO
var player:=Vector3.ZERO
var low:=false
var night:=0.
var pulse_site:=""
var calm:=0.

func _node(parent: Node3D, id: String, p: Vector3, yaw: float) -> Node3D:
	var node:=Node3D.new()
	node.name="30_"+id.get_file()
	node.position=p
	node.rotation.y=yaw
	parent.add_child(node,true)
	return node

func _house(room: Array) -> void:
	var site:=Vector3(room[2],0,room[3])
	var yaw:=float(room[4])
	var parent:=_node(hall,room[1],site,yaw)
	gallery.piece(parent,"hall")
	gallery.piece(parent,"roof%d"%int(room[5]))
	for sign_x in [-1.,1.]:
		for sign_z in [-1.,1.]:
			var frame:=Vector3(3.645*sign_x,0,4*sign_z)
			ground.solid(site+frame.rotated(Vector3.UP,yaw),Vector3(3.87,3.896,.66),yaw,room[1]+"格扇")
		var side:=Vector3(5.25*sign_x,0,0)
		ground.solid(site+side.rotated(Vector3.UP,yaw),Vector3(.64,3.972,8.49),yaw,room[1]+"侧墙")
	for sign_z in [-1.,1.]:
		var beam:=Vector3(0,3.306,4*sign_z)
		ground.solid(site+beam.rotated(Vector3.UP,yaw),Vector3(4.18,.831,.423),yaw,room[1]+"门楣")
	ground.solid(site+Vector3.UP*3.82,Vector3(11.92,.24,10.85),yaw,room[1]+"屋檐")
	# 檐内的工作台、侧灯和摆放过的器物。
	for side in [-1.,1.]:
		var post:=Vector3(side*4.59,0,-3.415 if side>0 else 3.272)
		var prop:String=[["jars","basket"],["jars","measures"],["basket","jars"],["lantern","jars"],["jars","basket"],["jars","measures"]][int(room[5])][0 if side<0 else 1]
		gallery.piece(parent,prop,post,side*1.519)
		ground.solid(site+post.rotated(Vector3.UP,yaw),Vector3(1.14,.986,.97),yaw,room[1]+"储物")

func _spot(key: String, item: Dictionary) -> void:
	var p:Vector3=item.p
	var yaw:float=item.yaw
	var node:=_node(hall,key,p,yaw)
	anchors[key]=node
	match item.kind:
		"bed":
			gallery.piece(node,"bed")
			ground.solid(p,Vector3(1.989,.326,1.589),yaw,item.label)
			beds[key]={"mark":"","patch":null}
		"box":
			gallery.piece(node,"dock")
			var hive:=gallery.piece(node,"hive",Vector3.UP*.355)
			var cells:=gallery.piece(hive,"comb0")
			hives[key]=[hive,cells]
			ground.solid(p,Vector3(1.436,.374,1.06),yaw,item.label)
		"guard":
			gallery.piece(node,"warden")
			head=gallery.piece(node,"nose",Vector3(0,.618,.399))
			food=gallery.piece(node,"offering",Vector3(.103,0,1.155))
			ground.solid(p+Vector3(0,0,-.142).rotated(Vector3.UP,yaw),Vector3(1.06,.972,2.11),yaw,item.label)
		"cook":
			pieces[key]=gallery.piece(node,"stove")
			ground.solid(p,Vector3(1.728,1.07,1.64),yaw,item.label)
		"table":
			gallery.piece(node,"table")
			sweets=gallery.piece(node,"sweets",Vector3.UP*.86)
			ground.solid(p,Vector3(2.776,.846,1.14),yaw,item.label)
		"season":
			chimes=gallery.piece(node,"bell")
			ground.solid(p,Vector3(2.48,2.982,1.461),yaw,item.label)
		"seed":
			gallery.piece(node,"measures")
			ground.solid(p,Vector3(1.274,1.124,.819),yaw,item.label)
		"story":
			var model:String=item.art
			if model=="sweets":
				gallery.piece(node,"table")
				gallery.piece(node,"sweets",Vector3.UP*.863)
			else:
				gallery.piece(node,model)
			if model=="wheel": rotor=gallery.piece(node,"rotor",Vector3(0,.911,-.104))
			var dims:Vector3={"sweets":Vector3(2.778,.898,1.143),"wheel":Vector3(1.66,1.736,.91),
				"basket":Vector3(1.18,.964,.84),"lantern":Vector3(.647,1.69,.647),
				"chime":Vector3(1.566,2.3,.416),"jars":Vector3(1.12,.735,1.04)}.get(model,Vector3(1.31,1.248,.857))
			var shift:=Vector3(.23,0,.138).rotated(Vector3.UP,yaw) if model=="jars" else Vector3.ZERO
			ground.solid(p+shift,dims,yaw,item.label)

func _light(p: Vector3, d: float, energy: float, tone: Color) -> void:
	var lamp:=OmniLight3D.new()
	lamp.name="30_暖灯"
	lamp.position=p
	lamp.light_color=tone
	lamp.omni_range=d
	lamp.light_energy=energy
	lamp.omni_attenuation=1.2
	lamp.shadow_enabled=false
	hall.add_child(lamp,true)
	lamps.append([lamp,energy])

func build(root: Node3D, art: Atlas, terrain: Shapes, simulation: Keeper) -> void:
	gallery=art
	ground=terrain
	apiary=simulation
	hall=root
	for room in Map.ROOMS: _house(room)
	for key in apiary.places: _spot(key,apiary.places[key])
	for j in 10:
		var a:float=TAU*(j+.5)/10.
		var p:=Vector3(0,0,-61)+Vector3(sin(a),0,cos(a))*16
		ground.solid(p,Vector3(5.91,14.,5.968),a,"殿柱")
	for sign_x in [-1,1]:
		ground.solid(Vector3(sign_x*4.66,0,-4.38),Vector3(.63,4.8,.63),0.,"架柱")
	ground.solid(Vector3(0,3.65,-4.38),Vector3(10.,1.21,.59),0.,"花架")
	for prop in gallery.country.objects:
		var p:=Atlas.vec(prop[1])
		if prop[0]=="lightpost":
			ground.solid(p,Vector3(.48,3.342,.48),prop[2],"灯杆")
		elif prop[0]=="guide":
			ground.solid(p,Vector3(.413,2.892,.413),prop[2],"路牒")
		elif prop[0].begins_with("wax") and p.y> -1. and p.length()<88:
			ground.solid(p,Vector3(5.94,7.73,5.944),prop[2],"礁座")
	_light(Vector3(-2.71,3.194,-5.),9.5,1.24,Color("ffd184"))
	_light(Vector3(3.1,2.69,-10.9),8.5,1.46,Color("ffbf68"))
	_light(Vector3(10.86,2.15,-20.4),7.,1.88,Color("ff9951"))
	_light(Vector3(0,7.55,-61),24.,2.6,Color("ffd67b"))
	_light(Vector3(6.14,2.92,2.1),6.9,1.19,Color("ffd992"))
	for i in HIGH_INSECTS:
		var b:=gallery.piece(hall,"bee")
		b.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible=false
		bees.append(b)
	var poses:=[]
	for i in 36: poses.append(Transform3D.IDENTITY)
	spark=gallery.batch(hall,"mote",poses,false)
	pollen=gallery.batch(hall,"mote",poses,false)
	spark.visible=false
	refresh()

func _patch(key: String, b: Dictionary) -> void:
	var bed:Dictionary=beds[key]
	var bloom:=apiary.blooming(b)
	var id:="%d-%s-%s"%[b.plant,bloom,low]
	if id==bed.mark: return
	bed.mark=id
	if is_instance_valid(bed.patch):
		bed.patch.get_parent().remove_child(bed.patch)
		bed.patch.queue_free()
	var list:=[]
	var model:=("bloom%d"%b.plant+("_far" if low else "")) if bloom else "fern1"
	var n:int=(6 if low else 11) if bloom else 4
	for j in n:
		var a:=2.39996*j
		var dist:=.736*sqrt((j+.051)/n)
		var size:float=(.89+.13*sin(j*7.)) if bloom else (.32 if b.plant<0 else .647)
		var origin:=Vector3(sin(a)*dist,.204,cos(a)*dist*.783)
		list.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3.ONE*size),origin))
	bed.patch=gallery.batch(anchors[key],model,list,not low)

func _trace_pollen() -> void:
	pollen.visible=false
	if apiary.s.carrying!="" or apiary.s.colonies.is_empty(): return
	var first:String=P+"first"
	if apiary.s.bed[first].plant<0:
		pollen_start=Vector3(0,.159,-1.07)
		pollen_end=anchors[first].position+Vector3.UP*.856
	else:
		var family:Dictionary=apiary.s.colonies[0]
		if family.stock>=Keeper.CAP: return
		var source:String=family.target if family.stage==1 else apiary.choose_bed(family)
		if source=="" or not apiary.blooming(apiary.s.bed[source]): return
		pollen_start=anchors[source].position+Vector3.UP*.74
		pollen_end=anchors[family.site].position+Vector3.UP*.918
	pollen.visible=true

func refresh() -> void:
	if apiary.change==last: return
	last=apiary.change
	for key in beds: _patch(key,apiary.s.bed[key])
	_trace_pollen()
	for key in hives:
		var g:=apiary.resident(key)
		hives[key][0].visible=not g.is_empty()
		if not g.is_empty():
			var state:=2 if g.stock>Keeper.KEEP else (1 if g.pending>0 else 0)
			hives[key][1].mesh=gallery.mesh("comb%d"%state)
	sweets.visible=apiary.s.shared>0
	food.visible=apiary.s.soothed
	gallery.material.set_shader_parameter("tide",[.43,.86,.32,.071][apiary.s.season])

func feedback(site: String, event: String) -> void:
	if not anchors.has(site): return
	pulse_site=site
	center=anchors[site].position+Vector3.UP*(.64 if event=="plant" else 1.17)
	pop=.343
	spark.visible=true
	refresh()

func set_scene(p: Vector3, amount: float, cheap: bool) -> void:
	player=p
	hall.visible=Vector2(p.x,p.z).length()<267.
	if low!=cheap:
		low=cheap
		last=-1
		refresh()
	night=amount
	for i in lamps.size():
		var pair:Array=lamps[i]
		pair[0].visible=not cheap or i in [1,2,3]
		pair[0].light_energy=pair[1]*(1.+.38*night)
	if not hall.visible:
		count=0
		for b in bees: b.visible=false

func _flight() -> void:
	var limit:=LOW_INSECTS if low else HIGH_INSECTS
	count=0
	for g in apiary.s.colonies:
		if g.uid==apiary.s.carrying or count>=limit: continue
		var house:Node3D=anchors[g.site]
		var from:Vector3=house.position+house.basis*Vector3(0,.548,.61)
		if player.distance_squared_to(from)>1600.: continue
		var traveling:bool=g.stage==1
		var end:Vector3=anchors[g.target].position+Vector3.UP*.884 if traveling else from+Vector3.UP*.481
		var d:=end-from
		for j in range(2 if low else int([4,3,5][g.style])):
			if count>=limit: break
			var insect:MeshInstance3D=bees[count]
			var t:=phase*3.71+j*1.74
			var progress:float=(float(g.tick)+apiary.s.subtick)/Keeper.SPAN[g.style] if traveling else 0.
			var u:=clampf(progress*1.17-.036*j,0.,1.)
			var f:=sin(u*PI)
			var s:=smoothstep(0.,.906,f)
			var pos:Vector3=from.lerp(end,s)
			pos.y+=sin(s*PI)*(.899+.153*j)+.112*sin(t*.827)+.13*j/3.
			if not traveling: pos.y+=.36+.056*j
			pos+=Vector3(sin(t),.158*cos(t*2.),cos(t))*(.194+.046*j)
			insect.visible=pos.distance_squared_to(player+Vector3.UP*1.45)>.593
			insect.position=pos
			insect.rotation.y=atan2(-d.x,-d.z)+(0. if u<.5 else PI) if traveling else -t
			count+=1
	for i in range(count,HIGH_INSECTS): bees[i].visible=false

func animate(delta: float) -> void:
	phase=fmod(phase+delta,1200.)
	refresh()
	if not hall.visible: return
	rotor.rotation.z=fmod(phase*.537+.026*sin(phase*3.),TAU)
	calm=move_toward(calm,1. if apiary.s.soothed else 0.,delta*1.42)
	head.position=Vector3(0,.62-.286*calm+.017*sin(phase*2.4),.399+.089*calm)
	head.rotation=Vector3(.08+.412*calm+.051*sin(phase*2.2),.244*sin(phase*1.68)*(1.-.83*calm),.049*cos(phase))
	_flight()
	var n:=(14 if low else 36) if pollen.visible else 0
	pollen.multimesh.visible_instance_count=n
	if pollen_path.size()!=n: pollen_path.resize(n)
	for j in n:
		var a:=fmod(.215*phase+j*1.991,TAU)
		var t:=fmod(.11*phase+float(j)/n,1.)
		pollen_path[j]=pollen_start.lerp(pollen_end,t)+Vector3(.153*sin(a),.784*sin(t*PI)+.17*cos(a*1.37),.163*sin(a*3.))
		pollen.multimesh.set_instance_transform(j,Transform3D(Basis.from_scale(Vector3.ONE*(.56+.283*sin(a*5.))),pollen_path[j]))
	if pop>0:
		pop=maxf(0.,pop-delta)
		var v:=1.-pop/.343
		var total:=11 if low else 28
		spark.multimesh.visible_instance_count=total
		for j in total:
			var a:=j*2.39997
			var q:=Vector3(sin(a),.424+(j%6)*.23,cos(a))
			var p:=center+q*(.08+v*.762)-Vector3.UP*(v*v*.688)
			spark.multimesh.set_instance_transform(j,Transform3D(Basis.from_scale(Vector3.ONE*(1.73-v*1.69)),p))
		spark.visible=pop>0
		var bounce:=sin(v*PI*2.05)*(1.-v)*.18
		sweets.scale=Vector3(1.-bounce*.56,1.+bounce,1.-bounce*.56)
		if pulse_site==P+"seasons": chimes.rotation.z=.039*sin(13.*v)*(1.-v)
