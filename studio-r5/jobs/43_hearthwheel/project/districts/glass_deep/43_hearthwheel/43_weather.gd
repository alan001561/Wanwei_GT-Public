extends RefCounted

const Art := preload("res://districts/glass_deep/43_hearthwheel/43_art.gd")
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const U := Vector3.UP
const O := Road.ORIGIN
var detail: Array[Node3D] = []
var lanterns: Array[SpotLight3D] = []
var kettles := {}
var residue := {}
var rain: MeshInstance3D
var spray: MeshInstance3D
var lit: MeshInstance3D
var low := false
var previous := -1.0
var cell := Vector2i(-9999,-9999)
var patterns := 0
var dry := 0.0
var crumbs: MeshInstance3D
var left := 0.0

func _plane(b: Batch,p: Vector3,x: Vector3,y: Vector3,tag: int,seed: float) -> void:
	b.quad(p-x-y,p+x-y,p+x+y,p-x+y,tag,seed,-1)
	patterns += 1

func _mount(w,b: Batch,title: String,radius: float,extra:=false) -> MeshInstance3D:
	var m := b.finish(w.art.air,"43_"+title)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = radius
	m.extra_cull_margin = 8.0
	m.ignore_occlusion_culling = false
	w.add_child(m)
	if extra:
		detail.append(m)
	return m

func _sun(w,b: Batch,p: Vector3,length: float,width: float,energy: float,colour: String) -> void:
	# 同一方向的井光由远向近斜落，亮处只在岩厅井孔和檐前。
	var dir := Vector3(-.459,-1,-.343).normalized()
	var bulb := p-dir*length
	var lamp := SpotLight3D.new()
	lamp.name = "43_井下散光"
	lamp.position = bulb
	lamp.basis = Basis.looking_at(dir,U)
	lamp.spot_range = length+4.52
	lamp.spot_angle = rad_to_deg(atan(width/length))
	lamp.spot_attenuation = 1.13
	lamp.light_color = Color(colour)
	lamp.light_energy = energy
	lamp.set_meta("lit43",energy)
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 43.0
	lamp.distance_fade_length = 31.0
	lanterns.append(lamp)
	w.add_child(lamp)
	for j in 4:
		var v := dir.cross(U).normalized().rotated(dir,j*PI/4)
		var pad := v*width
		b.quad(bulb-pad*.24,bulb+pad*.24,p+pad,p-pad,0,float(j)/4,-1)
		patterns += 1

func build(w) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 460313
	var rays := Batch.new(O)
	var dust := Batch.new(O)
	for area in [[Vector3(-2.32,.11,-5.28),13.63,4.71,3.87,"ffdfac"],
		[Vector3(9.64,.12,-4.69),15.41,4.89,3.05,"ffdda2"],
		[Vector3(-6.77,3.22,-12.44),15.91,4.26,3.18,"ffe6b7"],
		[Vector3(-1.67,.03,-33.57),18.7,7.22,3.29,"fee2ab"],
		[Vector3(3.16,.22,-49.2),14.7,4.48,3.01,"e9e6cc"],
		[Vector3(22.17,9.78,-66.27),19.6,9.72,5.23,"ffd996"],
		[Vector3(-15.7,5.26,-57.47),17.9,7.6,4.28,"f7eec6"],
		[Vector3(0,7.49,-110.47),12.4,4.43,3.955,"ffc784"]]:
		var p: Vector3 = O+area[0]
		_sun(w,rays,p,area[1],area[2],area[3],area[4])
		for j in 37:
			var mote := p+Vector3(rng.randf_range(-2.2,2.2),rng.randf_range(.25,6.2),rng.randf_range(-2.43,2.43))
			var r := rng.randf_range(.009,.033)
			_plane(dust,mote,Vector3.RIGHT.rotated(U,j*1.141)*r,U*r,5,rng.randf())
			if j%3==0:
				_plane(dust,mote,Vector3.BACK*r,U*r,5,rng.randf())
	lit = _mount(w,rays,"斜井光",176,true)
	_mount(w,dust,"飘粉",68,true)
	for k in ["steam","fire","shared","returned"]:
		var b := Batch.new()
		var point: Vector3
		if k=="shared" or k=="returned":
			point = w.works[k].position+U*.096
		else:
			point = w.works.machines[k].position+U*.17
		b.base = point
		for i in 17:
			var turn := i*2.399963
			var v := Vector3.RIGHT.rotated(U,turn)
			var wisp := point+v*rng.randf_range(.045,.211)+U*rng.randf_range(.011,.207)
			var s := .56 if k in ["shared","returned"] else 1.0
			_plane(b,wisp,v*.172*s,U*.379*s,1,float(i)/17.0)
		kettles[k] = _mount(w,b,"热气_"+k,39)
		kettles[k].visible = false
		residue[k] = 0.0
	var smoke := Batch.new(O)
	for id in ["steam","fire","inn"]:
		var house: Array = w.road.shops[id]
		var top: Vector3 = house[0]+w.art.hook("roof3" if id=="inn" else "roof1","窑烟").rotated(U,house[1])
		for i in 11:
			var side := Vector3.RIGHT.rotated(U,1.73*i)
			_plane(smoke,top+side*.166+U*.36,side*.61,U*.776,7,float(i)/11.0)
	_mount(w,smoke,"灶烟",161,true)
	var drops := Batch.new()
	for j in 433:
		var q := Vector3(rng.randf_range(-12.7,12.7),rng.randf_range(6.82,7.59),rng.randf_range(-12.7,12.7))
		var side := Vector3.RIGHT.rotated(U,j*2.164)*rng.randf_range(.007,.015)
		_plane(drops,q,side,Vector3(-.023,.218,0),2,rng.randf())
	rain = _mount(w,drops,"天井雨",84)
	rain.visible = false
	var ribbon := Batch.new(O)
	for j in 142:
		var q := O+Vector3(rng.randf_range(-9.431,-8.41),.096,rng.randf_range(-14.226,-13.31))
		var side := Vector3.RIGHT.rotated(U,j*2.164)
		_plane(ribbon,q,side*rng.randf_range(.014,.056),U*rng.randf_range(.036,.096),4,rng.randf())
	spray = _mount(w,ribbon,"返溅水星",61)
	spray.visible = false
	var flour := Batch.new()
	for j in 27:
		_plane(flour,Vector3.RIGHT.rotated(U,j*1.821)*.058,Vector3.RIGHT.rotated(U,j*.7)*.019,U*.029,6,rng.randf())
	crumbs = _mount(w,flour,"粉屑回弹",14)
	crumbs.visible = false
	var amber := Batch.new(O)
	for item in w.works.assets:
		if item==w.works.guest_lantern or item.get_meta("source43")!="43_lantern" or item.position.distance_to(O)>174:
			continue
		var p: Vector3 = item.position+w.art.hook("lantern","灯芯")
		for j in 2:
			_plane(amber,p,Vector3.RIGHT.rotated(U,j*PI/2)*.693,U*.759,3,rng.randf())
	_mount(w,amber,"灯芯晕",163,true)

func set_low(enabled: bool) -> void:
	low = enabled
	for node in detail:
		node.visible = not low
	for i in lanterns.size():
		lanterns[i].visible = not low or i in [0,3,5,7]

func burst(p: Vector3) -> void:
	if low:
		return
	left = .314
	crumbs.visible = true
	crumbs.position = p

func sync(w,dt: float,instant:=false) -> void:
	var s: Dictionary = w.kitchen.state
	var strength: float = (1.0-w.darkness*.9)*(1.0-w.rainfall*.54)
	if strength!=previous or instant:
		previous = strength
		for light in lanterns:
			light.light_energy = float(light.get_meta("lit43"))*strength
	var p: Vector3 = w.focus
	var here := Vector2i(roundi(p.x/6),roundi(p.z/6))
	if cell!=here or instant:
		cell = here
		rain.position = Vector3(cell.x*6,p.y,cell.y*6)
	rain.visible = w.rainfall>.01 and not w.road.in_roof(p)
	spray.visible = s.speed[0]>.046
	for key in kettles:
		var ongoing: bool = s.work==key or (key=="shared" and s.shared>0) or (key=="returned" and s.taken>0)
		residue[key] = 1.0 if ongoing else (0.0 if instant else maxf(0.0,residue[key]-dt*.88))
		kettles[key].visible = residue[key]>.05
	left = 0.0 if instant else maxf(0.0,left-dt)
	crumbs.visible = left>0 and not low
	if crumbs.visible:
		w.art.air.set_shader_parameter("burst",1.0-left/.314)
	dry = float(w.rainfall) if instant else move_toward(dry,w.rainfall,dt*(.46 if w.rainfall>dry else .115))
	w.art.air.set_shader_parameter("weather",w.rainfall)
