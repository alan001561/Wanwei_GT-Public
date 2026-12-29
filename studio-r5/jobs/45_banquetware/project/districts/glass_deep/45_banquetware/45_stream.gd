extends RefCounted
## 局部米制的可见性索引。只更换视觉节点，行走剖面、屏障和状态不随焦点被卸载。

const PAGE := 96.0
const RING := Vector3(0,22,-211)
var art
var parent: Node3D
var pages := {}
var models: Array = []
var active := {}
var lamps: Array = []
var managed := {}
var last := Vector3.INF
var low := false
var peak := 0
var page_swaps := 0
var old_page := Vector2i(-500,-500)
var far_ring: MeshInstance3D
var wheels: Array = []
var rainline: MeshInstance3D
var wet := false
var night := 0.
var seen := {}
const STATIC := ["45_grass","45_bamboo","45_reef","45_waylamp","45_lamp","45_valley_pier",
	"45_trellis","45_table","45_stool","45_urn"]
const BLOCK:=48.
var bundled:={}
var clusters:={}
var dirty:={}
var flow_time:=0.

func _tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/PAGE),floori(p.z/PAGE))

func _index(pos: Vector3, r: float, record: Array):
	var first := _tile(pos-Vector3(r,0,r))
	var end := _tile(pos+Vector3(r,0,r))
	var key := models.size()
	models.append(record)
	# 以街段和楼层为粒度合批。每个实例保留原偏航、非等比轴、落脚点和独立物理体。
	if record[0] in STATIC:
		var cell:=Vector3i(floori(pos.x/BLOCK),floori(pos.y/18.),floori(pos.z/BLOCK))
		var ref:=Vector3((cell.x+.5)*BLOCK,cell.y*18.,(cell.z+.5)*BLOCK)
		var basis:=Basis(Vector3.UP,record[2])*Basis.from_scale(record[3])
		var tag:String=record[0]+"_%d_%d_%d_"%[cell.x,cell.y,cell.z]
		bundled[key]=[tag,Transform3D(basis,pos-ref),ref]
	for x in range(first.x,end.x+1):
		for z in range(first.y,end.y+1):
			var tile := Vector2i(x,z)
			if not pages.has(tile):
				pages[tile] = []
			pages[tile].append(key)

func _static(k: String, p: Vector3, shadow: bool) -> MeshInstance3D:
	var obj: MeshInstance3D = art.show_piece(parent,k,p)
	if not shadow:
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return obj

func build(bank, layout: Dictionary, court: Node3D):
	art = bank
	parent = court
	for spec in layout.assets:
		var p: Vector3 = art.vec(spec[1])
		var k: String = spec[0]
		var r := float(spec[2])
		if k.ends_with("rainline"):
			rainline = _static(k,p,false)
			rainline.visible = false
		elif k.begins_with("45_entry_vault_") or k.begins_with("45_entry_road_"):
			_static(k,p,true)
		else:
			var group := "near" if spec[3] else "piece"
			if k.begins_with("45_eaves_"):
				group = "roof"
			elif k.begins_with("45_cavern_") or k.begins_with("45_seal_"):
				group = "geology"
			_index(p,r,[k,p,0.,Vector3.ONE,r,-1.,group,bool(spec[4])])
	for item in layout.props:
		var p: Vector3 = art.vec(item[1])
		var r := float(item[4])
		var g: String = item[6]
		if item[0] in ["45_lamp","45_trellis"] and absf(Vector2(p.x,p.z+211.).length()-76.)<13.0:
			g = "roof"
		_index(p,r,[item[0],p,float(item[2]),art.vec(item[3]),r,float(item[5]),g,g not in ["ceiling","crag","ridge"]])
	for desc in layout.lights:
		var lamp := OmniLight3D.new()
		lamp.name = "45_Lantern"
		lamp.position = art.vec(desc[0])
		lamp.light_color = Color(desc[1][0],desc[1][1],desc[1][2])
		lamp.omni_range = desc[3]
		lamp.omni_attenuation = 1.48
		lamp.shadow_enabled = false
		lamp.visible = false
		parent.add_child(lamp)
		lamps.append([lamp,float(desc[2])])
	far_ring = _static("45_entry_ring_silhouette",RING,false)
	far_ring.visible = false
	for p in layout.wheels:
		var wheel := _static("45_waterwheel",art.vec(p),true)
		wheels.append(wheel)

func light(amount: float, moisture: float, here: Vector3):
	night = amount
	wet = moisture>.1
	rainline.visible = wet and not low
	for pair in lamps:
		var node: OmniLight3D = pair[0]
		node.light_energy = pair[1]*(.5+.86*night)
		var limit := 17. if low else 43.
		node.visible = node.position.distance_squared_to(here)<limit*limit

func tick(time: float, rain: float):
	if art.library.has("water"):
		flow_time=fposmod(flow_time+maxf(0.,time-last_time)*(.119+.042*rain),1.)
		art.library.water.uv1_offset=Vector3(.015*sin(time*.64),-flow_time,0.)
	last_time=time
	for n in wheels.size():
		var wheel: MeshInstance3D = wheels[n]
		if wheel.visible:
			wheel.rotation.z = fmod(time*(.16+n*.035)+rain*.08,TAU)

var last_time:=0.

func _register_batch(i:int,tier:int,key:String):
	var group:String=bundled[i][0]+str(tier)
	if not clusters.has(group):
		var obj:=MultiMeshInstance3D.new()
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=art.mesh(key)
		obj.multimesh=mm
		obj.name=group
		obj.position=bundled[i][2]
		parent.add_child(obj)
		clusters[group]=[obj,{}]
	var row:Array=clusters[group]
	row[1][i]=true
	dirty[group]=true
	seen[i]=true
	active[i]=[row[0],tier,group]

func _commit_batches():
	for group in dirty:
		var row:Array=clusters[group]
		var obj:MultiMeshInstance3D=row[0]
		var count:int=row[1].size()
		if count==0:
			obj.free()
			clusters.erase(group)
			continue
		var mm:MultiMesh=obj.multimesh
		if mm.instance_count!=count:
			mm.instance_count=count
		var bounds:=AABB()
		var source:AABB=mm.mesh.get_aabb()
		var j:=0
		for id in row[1]:
			var t:Transform3D=bundled[id][1]
			mm.set_instance_transform(j,t)
			bounds=t*source if j==0 else bounds.merge(t*source)
			j+=1
		mm.custom_aabb=bounds.grow(.01)
	dirty.clear()

func _unload(i: int):
	var row: Array = active[i]
	if row.size()==3:
		clusters[row[2]][1].erase(i)
		dirty[row[2]]=true
		active.erase(i)
		return
	var node: MeshInstance3D = row[0]
	var key: String = models[i][0]
	node.free()
	active.erase(i)
	# 独有的地景切片离开视距后，连解压后的资源一并释放。
	if models[i][5]<0. and art.cache.has(key):
		art.cache.erase(key)

func update(here: Vector3, lite: bool, force := false):
	if not force and low == lite and last.distance_squared_to(here)<8.41:
		return
	low = lite
	last = here
	var cell := _tile(here)
	if old_page!=cell:
		old_page=cell
		page_swaps+=1
	var radial := here.distance_squared_to(RING)
	var far := radial>(272.*272. if low else 369.*369.)
	far_ring.visible = far and radial<684.*684.
	for w in wheels:
		w.visible = w.position.distance_squared_to(here) < 265.*265.
	managed.clear()
	for id in pages.get(cell,[]):
		var spec: Array = models[id]
		var pos: Vector3 = spec[1]
		var r: float = spec[4]
		var group: String = spec[6]
		var d := pos.distance_squared_to(here)
		if group in ["ridge","crag","ceiling"]:
			# 岩根深埋，按与岩壁的水平距离选档。
			d=Vector2(pos.x-here.x,pos.z-here.z).length_squared()
		if group=="roof" and far:
			continue
		if low:
			if group=="near":
				r = minf(r,87.)
			elif group=="edge":
				if id%3!=0 and spec[0]=="45_grass":
					continue
				r *= .76
			elif group not in ["geology","roof"]:
				r *= .81
		if d > r*r:
			continue
		managed[id] = true
		var tier := -1
		if spec[5]>=0.:
			var limit := float(spec[5])
			if spec[0]=="45_tower":
				limit=55.
			elif spec[0]=="45_grass":
				limit=10.5
			if active.has(id):
				limit+=1.46 if active[id][1]==0 else -.51
			tier = int(low or d>limit*limit)
			if spec[0] in ["45_table","45_lamp"]:
				var far_limit:=58. if low else 91.
				if active.has(id) and active[id][1]<2:
					far_limit+=3.
				if d>far_limit*far_limit:
					tier=2
		var key: String = spec[0] if tier==-1 else spec[0]+"_"+str(tier)
		if bundled.has(id):
			if active.has(id):
				if active[id][1]==tier:
					continue
				_unload(id)
			_register_batch(id,tier,key)
			continue
		if active.has(id):
			var row: Array = active[id]
			if tier!=row[1]:
				row[0].mesh = art.mesh(key)
				row[1] = tier
			continue
		var obj := _static(key,pos,spec[7])
		obj.rotation.y = spec[2]
		obj.scale = spec[3]
		if group=="ceiling":
			obj.rotation.z = PI
		active[id] = [obj,tier]
		seen[id] = true
	for i in active.keys():
		if not managed.has(i):
			_unload(i)
	_commit_batches()
	peak = maxi(peak,active.size())
	light(night,float(wet),here)
