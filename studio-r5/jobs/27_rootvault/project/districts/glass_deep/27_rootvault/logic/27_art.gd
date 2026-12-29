extends Node3D
## 本区独占的局部坐标，用作可拆布景、碰撞、运动物件及湿痕的父节点。
const BASE := "res://districts/glass_deep/27_rootvault/"
const Ground := preload("27_ground.gd")
const Surface := preload("../fx/27_surface.gdshader")
const Glass := preload("../fx/27_glass.gdshader")
const Vapor := preload("../fx/27_steam.gdshader")
var land: Ground
var geo: Dictionary
var meshes := {}
var metadata := {}
var materials := {}
var bins := []
var batches := []
const CELLS:=Rect2i(40,72,16,16)
var piece_cells:={}
var batch_cells:={}
var piece_window:=[]
var batch_window:=[]
var focus_cell:=Vector2i(-1,-1)
var props := {}
var gates := {}
var lights := []
var garden_nodes := {}
var active_ids := {}
var near_position := Vector3.INF
var quality_low := false
var dim := 0.
var shared_cup: MeshInstance3D
var shared_lamp: MeshInstance3D
var shared_steam: MeshInstance3D
var table_cup: MeshInstance3D
var table_steam: MeshInstance3D
var wheel_leaves: Array[MeshInstance3D]=[]
var last_served:=-2
var transfers:={}
var welcome_light: OmniLight3D
var drawer_tweens:={}
var moving_axles:={}
var rotor_phase:=0.
var eff: Node3D
var body: StaticBody3D
var dirty := true
var completed := false
var active_plants := 0

func index_range(table: Dictionary,record: Array,center: Vector3,radius: float) -> void:
	# 先用 256 米地址剪去整个远区，再由实际包围和视距决定加载。跨地址的根、岩层只保留一个实例。
	var bounds:=CELLS
	if radius>0.:
		var corner:=Ground.address(Ground.ORIGIN+center-Vector3.ONE*radius)
		var stop:=Ground.address(Ground.ORIGIN+center+Vector3.ONE*radius)
		bounds=Rect2i(corner,stop-corner+Vector2i.ONE).intersection(CELLS)
	record.append(bounds)
	for ix in range(bounds.position.x,bounds.end.x):
		for iz in range(bounds.position.y,bounds.end.y):
			var cell:=Vector2i(ix,iz)
			if not table.has(cell):table[cell]=[]
			table[cell].append(record)

func advance_window(p: Vector3) -> void:
	var cell:=Ground.address(Ground.ORIGIN+p).clamp(CELLS.position,CELLS.end-Vector2i.ONE)
	if cell==focus_cell:return
	for entry in piece_window:
		if entry[3]!=null and not entry[4].has_point(cell):
			moving_axles.erase(entry[3])
			entry[3].visible=false
			entry[3].queue_free()
			entry[3]=null
	for entry in batch_window:
		if entry[2]!=null and not entry[3].has_point(cell):
			entry[2].visible=false
			entry[2].queue_free()
			entry[2]=null
	focus_cell=cell
	piece_window=piece_cells.get(cell,[])
	batch_window=batch_cells.get(cell,[])

func setup(source: Dictionary,ground: Ground) -> void:
	geo=source
	land=ground
	for item in geo.assets:metadata[item.key]=item
	# 落脚时已知的十二种远景只预热一次，跨地址不在一帧解压整批叶片。
	for j in 12:asset("herb_%02d_4"%j)
	asset("guide_far")
	asset("drawers_far")
	for style in ["solid","glass","slate","path","water","steam"]:
		var mat:=ShaderMaterial.new()
		mat.shader=Glass if style=="glass" else Vapor if style=="steam" else Surface
		mat.resource_name="deep_slate_01" if style in ["path","slate"] else "27_rootvault."+style
		materials[style]=mat
	materials["offering"]=materials.steam.duplicate()
	materials.offering.resource_name="27_rootvault.offering"
	body=StaticBody3D.new()
	body.name="27_地层"
	body.collision_layer=1
	body.collision_mask=0
	add_child(body)
	for row in geo.pieces:
		var q:=Ground.vec(row[1])
		var meta: Dictionary=metadata.get(row[0],{})
		var radius:=2.
		var center:=q
		if not meta.is_empty():
			var hi:=Ground.vec(meta.max)
			var lo:=Ground.vec(meta.min)
			center+=((hi+lo)*.5).rotated(Vector3.UP,row[2])*float(row[3])
			radius=(hi-lo).length()*.5*float(row[3])
		var entry:=[row,center,radius,null]
		index_range(piece_cells,entry,center,0. if row[4]==0 else float(row[4])+radius+16.)
		bins.append(entry)
		if row[7]:
			var shape:=CollisionShape3D.new()
			shape.name="27_"+row[0]
			shape.shape=asset(row[0]).create_trimesh_shape()
			shape.shape.backface_collision=true
			shape.position=q
			body.add_child(shape)
	for row in geo.batches:
		var c:=Vector3(-1920+256*row[1],0,-1920+256*row[2])
		var batch:=[row,c,null]
		index_range(batch_cells,batch,c,(132. if row[3] else 350.)+193.)
		batches.append(batch)
	var scenery:=StaticBody3D.new()
	scenery.name="27_梁柱畦架"
	scenery.collision_layer=2
	scenery.collision_mask=0
	add_child(scenery)
	for ob in geo.boxes:
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=Vector3(ob[3],ob[4],ob[5])
		shape.shape=box
		shape.position=Ground.vec(ob)
		shape.rotation.y=ob[6]
		shape.name="27_"+str(scenery.get_child_count())+"_"+str(ob[7])
		scenery.add_child(shape)
	for id in land.gates:
		var def: Array=land.gates[id]
		var end:=Node3D.new()
		end.name="27_"+id
		add_child(end)
		end.position=def[0]-def[1]*10.
		end.rotation.y=atan2(-def[1].x,-def[1].z)
		var wall:=StaticBody3D.new()
		wall.collision_layer=2
		wall.collision_mask=0
		var blocker:=CollisionShape3D.new()
		blocker.shape=BoxShape3D.new()
		blocker.shape.size=Vector3(12.,9.8,.25)
		blocker.position=Vector3(0,4.9,-.148)
		wall.add_child(blocker)
		end.add_child(wall)
		var relief:=piece("terminus",Vector3(0,0,-1.32),0,1,"solid",end)
		relief.visibility_range_end=234.
		gates[id]=[end,blocker]
	for item in geo.lights:
		var bulb:=OmniLight3D.new()
		bulb.name="27_灯_"+str(lights.size())
		bulb.position=Ground.vec(item)
		bulb.light_color=Color("9ae9dc") if item[5] else Color("ffbb71")
		bulb.omni_range=item[3]
		bulb.omni_attenuation=1.32
		bulb.visible=false
		add_child(bulb)
		lights.append([bulb,item[4]])
	shared_cup=piece("cup_empty",Vector3(3.74,.91,6.29),0,1)
	shared_lamp=piece("moon_light",Vector3(3.193,.91,6.58),0,.69)
	shared_lamp.visible=false
	shared_steam=piece("tea_mist",Vector3(3.74,1.096,6.29),0,.55,"offering")
	shared_steam.visible=false
	table_cup=piece("cup_empty",Vector3(20,.91,20.52),PI,.853)
	table_steam=piece("tea_mist",Vector3(20,1.074,20.52),PI,.48,"offering")
	table_steam.visible=false
	for j in 12:
		var t:=j*TAU/12.
		var leaf:=piece("wheel_leaf",Vector3(2.992*cos(t),16.86+2.992*sin(t),-32.98),0,.82)
		leaf.rotation.z=t+PI*.5
		leaf.visible=false
		wheel_leaves.append(leaf)
	welcome_light=OmniLight3D.new()
	welcome_light.name="27_等客的灯"
	welcome_light.light_color=Color("ffd074")
	welcome_light.omni_range=3.33
	welcome_light.light_energy=1.54
	welcome_light.position=Vector3(3.26,1.46,6.57)
	add_child(welcome_light)
	eff=Node3D.new()
	eff.name="27_手边"
	add_child(eff)
	completed=true

func asset(key: String) -> ArrayMesh:
	if not meshes.has(key):
		meshes[key]=load(BASE+"art/27_"+key+".res")
	return meshes[key]

func piece(key: String,p: Vector3,angle: float=0.,size: float=1.,style: String="solid",parent: Node3D=null) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	var hold:=parent if parent!=null else self
	m.name="27_"+key+"_"+str(hold.get_child_count())
	m.mesh=asset(key)
	m.material_override=materials[style]
	m.position=p
	m.rotation.y=angle
	m.scale=Vector3.ONE*size
	m.extra_cull_margin=.14
	if style in ["water","glass","steam","offering"]:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if style in ["path","slate"]:m.set_meta("material_id","deep_slate_01")
	hold.add_child(m)
	return m

func grouping(info: Array,center: Vector3) -> MultiMeshInstance3D:
	var key: String=info[0]
	var out:=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=asset("guide_far" if key=="guide" else key)
	mm.instance_count=info[4].size()
	for i in mm.instance_count:
		var data: Array=info[4][i]
		var t:=Transform3D(Basis(Vector3.UP,data[3]).scaled(Vector3.ONE*float(data[4])),Ground.vec(data)-center)
		mm.set_instance_transform(i,t)
	out.name="27_%s_%02d_%02d"%[key,info[1],info[2]]
	out.position=center
	out.multimesh=mm
	out.material_override=materials.solid
	out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
	return out

func set_gate(id: String,open: bool) -> void:
	if not gates.has(id):return
	gates[id][0].visible=not open
	gates[id][1].set_deferred("disabled",open)

func set_time(amount: float) -> void:
	dim=amount
	for mat in materials.values():mat.set_shader_parameter("night",amount)
	for light in lights:light[0].light_energy=light[1]*(.64+1.19*dim)

func configure_low(enabled: bool) -> void:
	if quality_low==enabled:return
	quality_low=enabled
	for mat in materials.values():mat.set_shader_parameter("spare",enabled)
	dirty=true

func update_focus(p: Vector3,force: bool=false) -> void:
	if not completed:return
	if not force and not dirty and near_position.is_finite() and p.distance_squared_to(near_position)<9.:return
	near_position=p
	advance_window(p)
	active_ids.clear()
	var range_factor:=.66 if quality_low else 1.
	for entry in piece_window:
		var data: Array=entry[0]
		var threshold: float=data[4]*range_factor+entry[2]+10.
		var live: bool=data[4]==0 or (not (quality_low and data[6]) and p.distance_squared_to(entry[1])<threshold*threshold)
		if live:
			var lod: String=data[0]
			if lod in ["guide","drawers"] and (quality_low or p.distance_squared_to(entry[1])>42.*42.):
				lod+="_far"
			if lod.begins_with("herb_") and lod.ends_with("_2") and (quality_low or p.distance_squared_to(entry[1])>29.*29.):
				lod=lod.left(-1)+"4"
			if entry[3]==null:
				entry[3]=piece(lod,Ground.vec(data[1]),data[2],data[3],data[5])
				if data[0] in ["waterwheel","windreed"]:
					moving_axles[entry[3]]=[data[2],.531 if data[0]=="waterwheel" else -.864]
				if data[0].begins_with("herb_") and data[0].ends_with("_3"):
					# 阴干楼的标本平铺，按旋转后的真实最低顶点落到架板
					var n: MeshInstance3D=entry[3]
					n.rotation=Vector3(0.,data[2],PI*.5)
					n.position.y-=n.mesh.get_aabb().position.x*float(data[3])
			elif entry[3].mesh!=asset(lod):
				entry[3].mesh=asset(lod)
			entry[3].visible=true
			active_ids[lod]=true
			if data[6]:entry[3].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif entry[3]!=null:
			entry[3].visible=false
			if data[6] or p.distance_squared_to(entry[1])>(threshold+126.)**2:
				moving_axles.erase(entry[3])
				entry[3].queue_free()
				entry[3]=null
	land.loaded_addresses.clear()
	for entry in batch_window:
		var data: Array=entry[0]
		var usable: bool=not (data[3] and quality_low)
		var span:=((132. if data[3] else 350.)*range_factor+187.)
		if usable and p.distance_squared_to(entry[1])<span*span:
			if entry[2]==null:entry[2]=grouping(data,entry[1])
			entry[2].visible=true
			active_ids[data[0]]=true
			land.loaded_addresses[Vector2i(40+int(data[1]),72+int(data[2]))]=true
		elif entry[2]!=null:
			entry[2].visible=false
			entry[2].queue_free()
			entry[2]=null
	for r in lights:
		r[0].visible=p.distance_squared_to(r[0].position)<(13.5 if quality_low else 27.)**2
	dirty=false

func _process(delta: float) -> void:
	if moving_axles.is_empty():return
	rotor_phase+=delta
	for rotor in moving_axles:
		if not is_instance_valid(rotor) or not rotor.visible:continue
		var info: Array=moving_axles[rotor]
		rotor.rotation=Vector3(0.,info[0],rotor_phase*info[1]+.078*sin(rotor_phase*1.72))

func garden_item(token: String,key: String,p: Vector3,rot: float=0.,size: float=1.,style: String="solid") -> MeshInstance3D:
	var n: MeshInstance3D=garden_nodes.get(token)
	if not key:
		if n:n.visible=false
		return null
	if not n:
		n=piece(key,p,rot,size,style)
		garden_nodes[token]=n
	elif n.mesh!=asset(key):
		n.mesh=asset(key)
	n.visible=true
	n.position=p
	n.rotation.y=rot
	n.scale=Vector3.ONE*size
	return n

func garden_refresh(garden) -> void:
	if not completed:return
	var state: Dictionary=garden.state
	var shared: bool=state.served_tea>=0
	if last_served!=state.served_tea:
		last_served=state.served_tea
		if shared:
			var tint:=Color(garden.species[last_served].colors[2])
			materials.offering.set_shader_parameter("fragrance",Vector3(tint.r,tint.g,tint.b))
		shared_cup.mesh=asset("tea_dish" if shared else "cup_empty")
		table_cup.mesh=shared_cup.mesh
	shared_cup.visible=near_position.length()<153.
	table_cup.visible=near_position.distance_to(table_cup.position)<92.
	shared_lamp.visible=shared and shared_cup.visible
	shared_steam.visible=shared and not quality_low and near_position.length()<56.
	table_steam.visible=shared and not quality_low and near_position.distance_to(table_cup.position)<56.
	welcome_light.visible=shared and near_position.length()<45.
	for i in 12:
		wheel_leaves[i].visible=state.shared[i]>0 and near_position.length()<320.
	active_plants=0
	for site in geo.sites:
		var p:=Ground.vec(site.p)
		var dist:=p.distance_to(near_position)
		var id: String=site.id
		if site.kind in ["wild","stock"]:
			if dist>126.:
				garden_item(id,"",p)
				continue
			var st:=4 if (quality_low and dist>11.) or dist>35. else 2
			if state.wait.get(id,0.)>state.clock:st=1
			var h: int=site.get("herb",site.i)
			garden_item(id,"herb_%02d_%d"%[h,st],p+Vector3.UP*float(site.base),site.rot,site.scale)
			active_plants+=1
		elif site.kind=="plot":
			if dist>128.:
				for suffix in ["","_soil","_shade","_wet","_border"]:garden_item(id+suffix,"",p)
				continue
			var bed: Dictionary=state.plots[site.i]
			garden_item(id+"_soil","soil_"+str(int(bed.soil)),p)
			garden_item(id+"_shade","shade_"+str(int(bed.shade)),p)
			garden_item(id+"_wet","wet_soil" if bed.moist>.66 else "",p,0,1.,"water")
			garden_item(id+"_border","border_"+str(int(bed.border)) if bed.border>0 else "",p)
			var st: int=garden.stage(bed)
			if st>=0:
				var size: float=garden.plant_scale(bed)
				if st==2 and dist>33.:st=4
				var live:=garden_item(id,"herb_%02d_%d"%[bed.herb,st],p+Vector3.UP*.37,site.i*1.83,size)
				live.visible=not transfers.has(id)
				active_plants+=1
			else:garden_item(id,"",p)

func cancel_transfer(id: String) -> void:
	if not transfers.has(id):return
	var data: Dictionary=transfers[id]
	if data.tween.is_valid():data.tween.kill()
	data.mover.visible=false
	data.mover.queue_free()
	transfers.erase(id)

func cancel_responses() -> void:
	for key in transfers.keys():cancel_transfer(key)
	for tween in drawer_tweens.values():
		if tween.is_valid():tween.kill()
	drawer_tweens.clear()
	for entry in bins:
		if entry[0][0]=="seed_drawer" and entry[3]!=null:entry[3].position=Ground.vec(entry[0][1])
	for n in eff.get_children():
		n.visible=false
		n.queue_free()

func transfer_tilt(crop: Dictionary) -> float:
	if crop.grain or crop.stage!=2:return .32
	var crown:=asset("herb_%02d_%d"%[crop.herb,crop.stage]).get_aabb().end.y
	return 1.11 if crown*crop.factor>1.48 else .92

func transfer_pose(u: float,bed: Vector3,hold: Vector3,tilt: float) -> Transform3D:
	# u=0 扎根，u=1 双手托稳。先把高茎往畦内收，给阴帘留空，再抬根越过篱口。
	# 择近侧的正轴收梢，避免植株朝向来客面部或畦角的两根支竿。
	var d:=bed-hold
	var bend:=Vector3(signf(d.x),0.,0.) if absf(d.x)>absf(d.z) else Vector3(0.,0.,signf(d.z))
	var axis:=Vector3.UP.cross(bend) if not bend.is_zero_approx() else Vector3.RIGHT
	var t:=smoothstep(.09,.99,u)
	var anchor:=bed.lerp(hold,t)
	anchor.y=lerpf(bed.y,hold.y+.144,smoothstep(.04,.43,u))-.144*smoothstep(.445,1.,u)
	var angle:=tilt*smoothstep(0.,.37,u)*(1.-.16*smoothstep(.48,1.,u))
	return Transform3D(Basis(axis,angle),anchor)

func move_transfer(u: float,moving: Node3D,bed: Vector3,hold: Vector3,tilt: float) -> void:
	moving.transform=transfer_pose(u,bed,hold,tilt)

func plant_motion(site: Dictionary,crop: Dictionary,feet: Vector3,placing: bool) -> void:
	var id: String=site.id
	if placing:
		# 快速托起又放下时，同一根团只显示最后一次动作。
		for key in transfers.keys():
			if not transfers[key].placing:cancel_transfer(key)
	cancel_transfer(id)
	var moving:=Node3D.new()
	moving.name="27_舒根落土" if placing else "27_带土托根"
	eff.add_child(moving)
	if crop.grain:
		piece("grain",Vector3.ZERO,0,1.58,"solid",moving)
	else:
		piece("root_ball",Vector3.ZERO,0,1.,"solid",moving)
		piece("herb_%02d_%d"%[crop.herb,crop.stage],Vector3.ZERO,site.i*1.83,crop.factor,"solid",moving)
	var bed:=Ground.vec(site.p)+Vector3.UP*.37
	var approach:=feet-bed
	approach.y=0.
	approach=approach.normalized()
	var hold:=feet+Vector3.UP*.88-approach*.32
	var start:=1. if placing else 0.
	var tilt:=transfer_tilt(crop)
	move_transfer(start,moving,bed,hold,tilt)
	var tween:=moving.create_tween()
	transfers[id]={"mover":moving,"tween":tween,"placing":placing}
	if placing and garden_nodes.has(id):garden_nodes[id].visible=false
	tween.tween_method(move_transfer.bind(moving,bed,hold,tilt),start,1.-start,.368)
	tween.tween_callback(func():
		transfers.erase(id)
		moving.queue_free()
		if placing and garden_nodes.has(id) and near_position.distance_to(bed)<127.:
			garden_nodes[id].visible=true
	)

func pour_leaves(site: Dictionary,feet: Vector3) -> void:
	var kettle:=Ground.vec(site.p)
	if site.i==0:kettle+=Vector3.UP*2.12
	elif site.i==1:kettle+=Vector3.UP*1.61
	else:
		var axis:=(feet-kettle).normalized()
		kettle+=Vector3.UP*1.73+axis.cross(Vector3.UP)*-.1-axis*.12
	var from:=feet+Vector3.UP*1.1
	for j in (2 if quality_low else 4):
		var leaf:=piece("leaf_chip",from,j*2.17,.173,"solid",eff)
		var via:=kettle.lerp(from,.31)+Vector3(.118*cos(j*3),.64+.061*j,.124*sin(j*1.3))
		var tween:=leaf.create_tween()
		tween.tween_interval(.022*j)
		tween.tween_property(leaf,"position",via,.132).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(leaf,"rotation:z",.67,.132)
		tween.tween_property(leaf,"position",kettle,.183).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(leaf,"scale",Vector3.ONE*.005,.183)
		tween.parallel().tween_property(leaf,"rotation:x",3.84,.183)
		tween.tween_callback(leaf.queue_free)

func response(site: Dictionary,result: Dictionary,feet: Vector3) -> void:
	if not result.ok:return
	var q:=Ground.vec(site.p)+Vector3.UP*.71
	var tag: String=result.fx
	if tag=="drawer":
		for entry in bins:
			if entry[0][0]!="seed_drawer" or entry[3]==null:continue
			var node: MeshInstance3D=entry[3]
			var start:=Ground.vec(entry[0][1])
			if q.distance_to(start)>2.2:continue
			if drawer_tweens.has(site.id) and drawer_tweens[site.id].is_valid():drawer_tweens[site.id].kill()
			var drawer:=node.create_tween()
			drawer_tweens[site.id]=drawer
			drawer.tween_property(node,"position",start+node.basis.z*.47,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			drawer.tween_interval(.49)
			drawer.tween_property(node,"position",start,.36).set_trans(Tween.TRANS_CUBIC)
	if tag in ["lift","plant"] and result.has("crop"):plant_motion(site,result.crop,feet,tag=="plant")
	if tag=="tea":pour_leaves(site,feet)
	if tag=="share" and site.kind=="return":q=Vector3(3.74,.49,6.29)
	if tag in ["tea","share"]:q.y+=.71
	var s:=3 if quality_low else 7
	for i in s:
		var theta:=float(i)*2.39996+float(site.i)
		var size:=.031+.022*float(i%3)
		var key: String={"plant":"clod","soil":"clod","water":"drop","leaf":"leaf_chip","harvest":"leaf_chip","divide":"leaf_chip"}.get(tag,"pollen")
		var petal:=piece(key,q,theta,size,"solid",eff)
		petal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var offset:=Vector3(cos(theta)*.25,.22+.06*(i%4),sin(theta)*.22)
		var time:=.24+.017*(i%6)
		var tween:=petal.create_tween().set_parallel(true)
		tween.tween_property(petal,"position",q+offset,time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(petal,"rotation:z",1.62*sin(theta),time)
		tween.tween_property(petal,"scale",Vector3.ONE*.001,time)
		tween.chain().tween_callback(petal.queue_free)
