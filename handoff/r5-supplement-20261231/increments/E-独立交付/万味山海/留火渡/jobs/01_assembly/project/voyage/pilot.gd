extends RefCounted
## 船底、桅顶均含浪高和操舵余量。采样使用真实船体朝向，绝不以脚下步道代替海床。
const Chart = preload("res://voyage/soundings.gd")
const DRAFT := 1.20
const MAST := 8.57
const STEM := 6.3
const BEAM := 1.95
const STATIONS := [
	Vector2(-6.08,.71),Vector2(-4.5,1.55),Vector2(-3,1.81),Vector2(-1.5,1.94),
	Vector2(0,BEAM),Vector2(1.58,BEAM),Vector2(3,1.72),Vector2(4.5,1.25),Vector2(STEM,.4)
]
var island: Node3D
var soundings: Chart
var reason := ""
var first_obstacle := Vector3.ZERO
var under_keel := INF
var overhead := INF
var unknown_count := 0
var samples := 0
var codes := {}

func bind_chart(scene: Node3D, atlas: Chart) -> void:
	island = scene
	soundings = atlas
	for i in range(2,14):
		codes[i]=scene.get_module_by_id("%02d"%i)

func refuse(pos: Vector3,message: String) -> bool:
	first_obstacle=pos
	reason=message
	return false

func wet(p: Vector3) -> bool:
	if p.x< -16384 or p.x>=16384 or p.z< -16384 or p.z>=16384:
		return refuse(p,"已到海界 · 请转舵")
	var h := soundings.bed(p.x,p.z)
	samples += 1
	if not is_finite(h):
		unknown_count+=1
		return refuse(p,"测深缺失 · 检查文件后按 F5 重载")
	under_keel=minf(under_keel,-h-DRAFT)
	return under_keel>=0.0 or refuse(p,"前方浅滩 · 请倒船转向")

func surface_above(p: Vector3, id: int) -> float:
	# A streamer's far bodies are purposely disabled. Read authored bridge
	# geometry as well as the live physics world, including during F9.
	var region = codes[id]
	var bottom := INF
	if id==7:
		for deck in region.decks:
			var y: float = region._height_on(deck,p)
			if y>0:
				bottom=minf(bottom,y-(.29 if deck.has("polygon") else region.THICKNESS))
	elif id==9:
		var q: Vector3 = p-region.ARCH_CENTER
		if absf(q.z)<=30 and absf(q.x)<68:
			var last:=0.0
			for y: float in region.cliff.LEVELS:
				if y<=0:
					continue
				q.y=y
				if region.cliff.contains(q):
					for i in 10:
						var mid := (last+y)*.5
						q.y=mid
						if region.cliff.contains(q):
							y=mid
						else:
							last=mid
					return last
				last=y
	elif id in [5,10,11]:
		var y: float = region.floor_height(p)
		if y>.0:
			bottom=y-.32
	return bottom

func clearance(p: Vector3, top: float, id: int) -> bool:
	# The facing of the triangles on an overhead deck need not be downward.
	var ray := PhysicsRayQueryParameters3D.create(island.to_global(p+Vector3.UP*.02),
		island.to_global(p+Vector3.UP*48))
	ray.hit_back_faces = true
	ray.hit_from_inside = true
	var hit := island.get_world_3d().direct_space_state.intersect_ray(ray)
	var ceiling := INF
	if top>3.0 or id in [5,7,10,11]:
		ceiling=surface_above(p,id)
	if not hit.is_empty():
		ceiling=minf(ceiling,island.to_local(hit.position).y)
	var gap := ceiling-top
	overhead = minf(overhead,gap)
	return gap>0 or refuse(p,"桅顶净空不足 · 请沿桥孔中线绕行")

func clear(center: Vector3, yaw: float) -> bool:
	reason=""
	under_keel=INF
	overhead=INF
	if not center.is_finite() or not is_finite(yaw) or absf(center.y)>.01:
		return refuse(center,"船位异常 · 请返回渡口")
	if not wet(center):
		return false
	var fore := Vector3(-sin(yaw),0,-cos(yaw))
	var side := Vector3(-fore.z,0,fore.x)
	var cell := Chart.cell(center.x,center.z)
	var kind := soundings.kind_at(cell)
	var u := fposmod(center.x,256)
	var v := fposmod(center.z,256)
	# Entire hull inside one certified deep block. A mathematical 12m lower
	# bound applies only after the data for this address has been verified.
	if kind in [Chart.OPEN,Chart.GATE,Chart.CHANNEL] and u>7 and u<249 and v>7 and v<249:
		for offset: Vector3 in [fore*STEM,-fore*6.08,side*BEAM,-side*BEAM]:
			if not wet(center+offset):
				return false
		return true
	var inside_site := false
	var id := int(island.region_for_chunk(cell).left(2))
	for station: Vector2 in STATIONS:
		var keel := center+fore*station.x
		for lateral in [-1,0,1]:
			var p: Vector3 = keel+side*station.y*lateral
			if not wet(p):
				return false
			if soundings.kind_at(Chart.cell(p.x,p.z))!=Chart.SITE:
				continue
			inside_site = true
			if id==2:
				if island.ferry and island.ferry.hull(p):
					return refuse(p,"前方是留火渡的灶船 · 请沿主航道绕行")
				if codes[3].floor_height(p)>-.3 or codes[3].blocked(p):
					return refuse(p,"前方栈桥 · 请在泊位停船")
			elif codes[id].blocked(p):
				return refuse(p,"前方有礁石或桥墩 · 请转舵")
			if id!=2 and not clearance(p,2.75,id):
				return false
	if inside_site:
		var mast := center+fore*1.58
		# Envelope includes the asymmetric upper batten (8.319 m), not just
		# the 8.16 m mast. Reserve wave height at the starboard clew.
		for offset: Vector2 in [Vector2(0,MAST),Vector2(-1.66,7.34),Vector2(1.68,8.71),Vector2(2.55,6.8)]:
			if not clearance(mast+side*offset.x+fore*(.14-.46*offset.x),offset.y,id):
				return false
	return true
