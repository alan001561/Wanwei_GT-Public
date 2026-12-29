extends Node3D

const KIT := preload("res://districts/glass_deep/36_slatequay/36_assets.gd")
const FX := preload("res://districts/glass_deep/36_slatequay/36_effects.gd")
const RANGE_HIGH := {"body":212.0,"arch":274.0,"fine":46.0,"far":481.0,"river":251.0,"flow":95.0,"pool":74.0,"edge":426.0}
const RANGE_LOW := {"body":125.0,"arch":162.0,"fine":0.0,"far":289.0,"river":154.0,"flow":51.0,"pool":51.0,"edge":248.0}
var area
var bank:=KIT.new()
var effects:=FX.new()
var specs: Array=[]
var patches:={}
var groups:={}
var level:={}
var lights: Array[OmniLight3D]=[]
var points: Array[Vector3]=[]
var moving:={}
var gate_props:={}
var sight:=Vector3(0,5000,0)
var clock_time:=0.0
var soot:=0.0
var last_night:=-2.0
var last_damp:=-2.0
var scatter:=true
var sponsor: Node3D
var refs:={}
var _wheel: MeshInstance3D
var _shelf: Node3D
var _meter:=0.0
var _serving:=0.
var _pickup:=0.

func install(owner) -> void:
	area=owner
	name="36_近景与动效"
	bank.install()
	for key in bank.land:
		var q: Array=bank.land[key][4]
		var lo: Vector3=area.ground.v(q[0])
		var hi: Vector3=area.ground.v(q[1])
		specs.append([key,key.get_slice("_",0),lo,hi])
	for q in area.layout.lights:
		points.append(area.ground.v(q))
	for n in range(6):
		var lantern:=OmniLight3D.new()
		lantern.name="36_灯芯_%d"%n
		lantern.light_color=Color("ffd891") if n%2==0 else Color("ffba70")
		lantern.omni_range=6.93
		lantern.omni_attenuation=1.624
		lantern.shadow_enabled=false
		add_child(lantern)
		lights.append(lantern)
	for entry in area.layout.occlusion:
		var occ:=OccluderInstance3D.new()
		var box:=BoxOccluder3D.new()
		box.size=Vector3(entry[3],entry[4],entry[5])*.90
		occ.occluder=box
		occ.position=area.ground.v(entry)
		occ.rotation.y=entry[6]
		occ.name="36_实墙内挡"
		add_child(occ)
	add_child(effects)
	effects.install(area)
	_build_story()
	sync_story(true)
	_build_gates()
	sync_gates()
	_weather()

func _item(name36: String,id: String, pos: Vector3, size := 1.0) -> Node3D:
	var obj:=bank.piece(id,pos,area.low_detail)
	obj.scale=Vector3.ONE*size
	obj.name="36_"+name36
	add_child(obj)
	moving[name36]=obj
	refs[name36]=id
	return obj

func _build_story() -> void:
	var props: Dictionary=area.layout.special
	var bp: Vector3=area.ground.v(props.basket)
	_item("满筐","creel",bp)
	_item("空筐","creel_empty",bp)
	_item("笼盖","lid",area.ground.v(props.lid))
	_item("带回","bowl",area.ground.v(props.home_meal))
	_item("家碗","empty_bowl",area.ground.v(props.home_meal))
	_item("守候","lantern",area.ground.v(props.home_meal)+Vector3(-.347,1.46,-.70),.806)
	for j in range(props.returned_oars.size()):
		var where: Array=props.returned_oars[j]
		var paddle:=_item("收桨%d"%j,"oar",area.ground.v(where[0]))
		paddle.rotation.y=where[1]
	for j in range(4):
		var offset:=Vector3((j-1.5)*.405,0,(-.094 if j%2 else .094))
		var q: Vector3=area.ground.v(props.meal)+offset
		_item("上菜%d"%j,"bowl",q)
		_item("待客%d"%j,"empty_bowl",q)
	_wheel=_item("水轮","wheel",area.ground.v(props.wheel)) as MeshInstance3D
	_shelf=Node3D.new()
	_shelf.name="36_可搬运"
	add_child(_shelf)
	for item in ["creel","bowl"]:
		var obj:=bank.piece(item,Vector3.ZERO,area.low_detail)
		obj.name="36_"+item
		_shelf.add_child(obj)
	var amber:=OmniLight3D.new()
	amber.name="36_留饭灯"
	amber.position=moving["守候"].position+Vector3.UP*.42
	amber.omni_range=4.3
	amber.light_color=Color("ffb46c")
	amber.light_energy=1.42
	add_child(amber)
	moving["留饭灯"]=amber

func follow_hand(hook: Node3D, near_camera:=false) -> void:
	sponsor=hook
	for obj in _shelf.get_children():
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if near_camera else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sync_story(true)

func _ladle() -> void:
	for j in range(4):
		var served: bool=area.stage>=4 and _serving>=j*.155
		moving["上菜%d"%j].visible=served
		moving["待客%d"%j].visible=not served

func _lift_lid() -> void:
	# 沿左侧铜轴转动，屉盖的边沿在全过程保持与铰座相接。
	var a: float=(1.-pow(1.-soot,3.))*1.961
	var pivot:=Vector3(-.412,.037,0)
	var rest: Vector3=area.ground.v(area.layout.special.lid)
	moving["笼盖"].position=rest+pivot-pivot.rotated(Vector3.BACK,a)
	moving["笼盖"].rotation.z=a

func _carry() -> void:
	if not is_instance_valid(sponsor):
		_shelf.visible=false
		return
	if not _shelf.visible:return
	_shelf.global_transform=sponsor.global_transform
	var swing:=sin(_pickup*TAU*2.)*(1.-_pickup)
	_shelf.rotate_object_local(Vector3.FORWARD,.013*sin(clock_time*3.673)+.082*swing)
	_shelf.translate_object_local(Vector3(0.,-.062*pow(1.-_pickup,2.)+.012*swing,0.))

func sync_story(jump: bool) -> void:
	var phase: int=area.stage
	moving["满筐"].visible=phase==0
	moving["空筐"].visible=phase>=1
	moving["带回"].visible=phase==5
	moving["家碗"].visible=phase!=5
	moving["守候"].visible=phase==5
	moving["留饭灯"].visible=phase==5
	for j in range(area.layout.special.returned_oars.size()):
		moving["收桨%d"%j].visible=phase>=4
	_serving=1. if jump or phase!=4 else 0.
	_pickup=1. if jump or phase not in [1,3] else 0.
	_ladle()
	if jump:
		soot=1.0 if phase>=3 else 0.0
	_lift_lid()
	_shelf.get_child(0).visible=phase==1
	_shelf.get_child(1).visible=phase==3 or phase==4
	_shelf.visible=is_instance_valid(sponsor) and phase in [1,3,4]
	_carry()

func _build_gates() -> void:
	for gate in area.layout.gates:
		var base:=Node3D.new()
		base.position=area.ground.v(gate.limit)
		base.name=gate.id+"_旅程止步"
		base.rotation.y=PI*.5 if gate.id=="D36_37" else 0.
		add_child(base)
		gate_props[gate.id]=base
		for k in range(7):
			var pillar:=bank.piece("bridge_04",Vector3(-5.84+k*1.947,0,0),true)
			pillar.scale=Vector3.ONE*.913
			base.add_child(pillar)
			if k<6:
				var rail:=bank.piece("bridge_08",Vector3(-4.866+k*1.947,.02,0),true)
				rail.scale.x=.792
				base.add_child(rail)
		for s in [-1,1]:
			base.add_child(bank.piece("guide_light",Vector3(s*4.621,0,-.386),true))
			base.add_child(bank.piece("bundle5",Vector3(s*2.94,.786,-.113),true))

func sync_gates() -> void:
	for id in gate_props:
		gate_props[id].visible=not area.ground.opening[id]

func _local_light(q: Vector3) -> void:
	var nearest:=PackedFloat32Array()
	var idxs:=PackedInt32Array()
	for idx in range(points.size()):
		var d:=q.distance_squared_to(points[idx])
		if d>2371.0:continue
		var k:=nearest.bsearch(d)
		if k>=6:continue
		nearest.insert(k,d)
		idxs.insert(k,idx)
		if idxs.size()>6:
			idxs.resize(6)
			nearest.resize(6)
	var globals:=[]
	for n in range(lights.size()):
		var on:=n<idxs.size() and (n<3 if area.low_detail else true)
		lights[n].visible=on
		if on:
			lights[n].position=points[idxs[n]]
			globals.append(lights[n].global_position)
	bank.update_lamps(globals)

func _patches(q: Vector3) -> void:
	var ranges:=RANGE_LOW if area.low_detail else RANGE_HIGH
	for row in specs:
		var key: String=row[0]
		var max_d: float=ranges[row[1]]
		if row[1]=="fine" and not scatter:max_d=0
		var dist: float=q.distance_squared_to(q.clamp(row[2],row[3]))
		if max_d>0 and dist<max_d*max_d:
			if not patches.has(key):
				var node:=bank.patch(key)
				add_child(node)
				patches[key]=node
		elif patches.has(key) and (max_d==0 or dist>pow(max_d+9.0,2)):
			patches[key].queue_free()
			patches.erase(key)

func _instances(q: Vector3) -> void:
	var limits: Array=[22.0,61.0,168.0,351.0] if not area.low_detail else [0.0,35.0,113.0,202.0]
	for idx in range(bank.clusters.size()):
		var entries: Array=bank.clusters[idx]
		var tier:=int(entries[2])
		var d:=Vector2(q.x-entries[0],q.z-entries[1]).length()
		var near: float=d-[18.,30.,64.,125.][tier]
		var lod: bool=area.low_detail or near>[12.,29.,36.,8.][tier]
		var margin:=8.0 if groups.has(idx) else 0.0
		var on: bool=near<limits[tier]+margin and (tier!=0 or (scatter and not area.low_detail))
		if groups.has(idx) and (not on or lod!=level[idx]):
			groups[idx].queue_free()
			groups.erase(idx)
			level.erase(idx)
		if on and not groups.has(idx):
			var group:=bank.batch(entries[3],lod,tier)
			group.name="36_陈设_%d"%idx
			add_child(group)
			groups[idx]=group
			level[idx]=lod

func update_focus(q: Vector3, refresh: bool) -> void:
	effects.weather_focus(q)
	if not refresh and sight.distance_squared_to(q)<11.5:return
	sight=q
	if refresh:
		for name36 in refs:
			moving[name36].mesh=bank.model(refs[name36],area.low_detail)
		_shelf.get_child(0).mesh=bank.model("creel",area.low_detail)
		_shelf.get_child(1).mesh=bank.model("bowl",area.low_detail)
		_weather()
	_patches(q)
	_instances(q)
	_local_light(q)

func _weather() -> void:
	bank.update_weather(area.night,area.wetness,area.low_detail)
	last_night=area.night
	last_damp=area.wetness
	for lamp in lights:
		lamp.light_energy=1.22+area.night*2.37

func _process(delta: float) -> void:
	clock_time+=delta
	_meter+=delta
	if _meter>.17:
		_meter=0
		if absf(last_night-area.night)>.008 or absf(last_damp-area.wetness)>.006:
			_weather()
		for j in range(lights.size()):
			lights[j].light_energy=(1.22+area.night*2.37)*(.978+.029*cos(clock_time*2.65+float(j)))
	_wheel.rotation.z=-clock_time*.1361
	soot=move_toward(soot,1.0 if area.stage>=3 else 0.0,delta*1.871)
	_lift_lid()
	if _serving<1.:
		_serving=minf(1.,_serving+delta)
		_ladle()
	_pickup=minf(1.,_pickup+delta*1.514)
	_carry()
