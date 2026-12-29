extends SceneTree
## 独立结构验收。每条路对照三角剖分、物理地面、实际可达宽度与去向。
const Module = preload("res://districts/glass_deep/45_banquetware/module.tscn")
const Cut = preload("45_seam_check.gd")
const HOME := Vector3(8192,-228,-8192)
var module
var fails := 0
var checked := 0
var casts := 0
var samples := 0
var worst := 0.
var addresses := {}
var worst_fit := 0.

func _initialize():
	call_deferred("run")

func check(result: bool, text: String):
	checked+=1
	if not result:
		fails+=1
		if fails<=24:
			print("45_SEAM_FAIL | ",text)

func ray(p: Vector3,dy: float) -> Dictionary:
	casts+=1
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*dy,p-Vector3.UP*.43,1)
	return module.get_world_3d().direct_space_state.intersect_ray(query)

func surface(p: Vector3,label: String,physics: bool):
	var expected := p+HOME
	var h: float = module.floor_height(expected)
	samples+=1
	var error:=absf(expected.y-h)
	worst=maxf(worst,error)
	check(error<.18,label+" 线形偏离地坪 "+str(error))
	check(not module.blocked(expected),label+" 无净空 "+str(expected))
	var tile: Vector2i=module.routes.address(expected)
	check(tile.x>=88 and tile.x<=103 and tile.y>=24 and tile.y<=39,label+" 地址越界 "+str(tile))
	addresses[tile]=true
	if physics:
		var hit:=ray(expected,1.82)
		var gap:=INF if hit.is_empty() else absf(hit.position.y-h)
		worst_fit=maxf(worst_fit,gap)
		check(gap<.003 and hit.normal.y>.92,label+" 未命中本层碰撞 "+str(expected)+" "+str(hit))

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	module=Module.instantiate()
	root.add_child(module)
	for n in 3:
		await physics_frame
	var nav=module.routes
	print("45_SEAMS | ",Engine.get_version_info().string," | 本组独立端口、分层、图连通和碰撞")
	check(Cut.survey(module)=="","五点或拱剖面")
	check(module.yard.seals.size()==6,"封岩段数")
	check(nav.address(Vector3(6144,-680,-10240))==Vector2i(88,24),"最小地址")
	check(nav.address(Vector3(10239.99,-96.01,-6144.01))==Vector2i(103,39),"最大地址")
	for p in [Vector3(10240,-228,-8192),Vector3(8192,-228,-6144),Vector3(8192,-96,-8192),
			Vector3(6143.99,-228,-8192),Vector3(8192,-680.01,-8192),Vector3(8192,-123,-10240.1)]:
		check(nav.address(p)==Vector2i(-1,-1) and module.blocked(p) and module.floor_height(p)==-INF,"半开边界 "+str(p))
	for g in module.yard.gates:
		check(not module.gate_open[g.id] and module.blocked(HOME+module.art.vec(g.terminal)),g.id+" 初始封闭")
		module.set_gate_open(g.id,true)
	await physics_frame
	await physics_frame
	for i in nav.lines.size():
		var line: Array=nav.lines[i]
		var points: PackedVector3Array=line[3]
		var begin:=fails
		for n in range(1,points.size()):
			var a:=points[n-1]
			var b:=points[n]
			var steps:=ceili(a.distance_to(b)/.411)
			for j in range(steps+1):
				var pos:=a.lerp(b,float(j)/steps)
				var tag: String=line[0]+" [%d,%d]"%[n-1,j]
				surface(pos,tag,j%7==0 or j==steps)
				if not line[4] in ["court","ring"] and j%5==0:
					var side: Vector3=Vector3.UP.cross(b-a).normalized()
					for v in [-1.49,1.49]:
						var offset: Vector3=pos+side*v
						if line[4]=="gate" and (offset.x < -2048 or offset.z< -2048):
							continue
						check(not module.blocked(offset+HOME),tag+" 近缘不通 "+str(offset))
		if begin!=fails:
			print("45_LINE_FAIL | ",line[0]," | 异常 ",fails-begin)
	for g in module.yard.gates:
		module.set_gate_open(g.id,false)
	var business:=0
	for ref in module.anchors():
		if ref.kind in ["service","seat","story","rest","return"]:
			var info: Array=module.point_info(ref.position)
			check(not info.is_empty(),ref.id+" 无输入落点")
			surface(ref.position-HOME,ref.id,true)
			business+=1
		if ref.kind not in ["spawn","return","gate"]:
			check(ref.id.begins_with("45_banquetware_"),ref.id+" 前缀")
	for key in nav.keys:
		var path: PackedVector3Array=nav.graph.get_point_path(nav.keys.A,nav.keys[key])
		check(not path.is_empty(),"断路 "+key)
	for x in [-76.,0.,76.]:
		for y in [-8.,22.]:
			var p:=Vector3(x,y,-211.)
			surface(p,"桥下" if y<0 else "桥上",true)
			check(module.floor_height(p+HOME+Vector3.UP*1.63)==HOME.y+y,"层高查询 "+str(p))
		check(module.floor_height(HOME+Vector3(x,8.,-211.))==-INF,"架空层误作地坪")
	var damaged: Array=module.yard.gates[1].cut[3]
	var original: float=damaged[1]
	damaged[1]=original-.001
	var detected:=Cut.survey(module)
	damaged[1]=original
	check("D40_45" in detected and "拱[3].Y" in detected and Cut.survey(module)=="","拱顶一毫米反例")
	print("45_SEAM_NEGATIVE | ",detected," | 恢复后重新核对两端")
	print("45_GEOMETRY | ",nav.lines.size()," 边，",nav.keys.size()," 个路径点，",business,
		" 个交互落点，",addresses.size()," 个实际路网地址。每 0.411 米以内取样，共 ",samples," 点，射线 ",casts)
	print("45_HEIGHT | 设计中线与剖分最大偏差 ",snappedf(worst,.00001)," 米，物理和逐层查询最大差 ",snappedf(worst_fit,.00001)," 米")
	if not fails:
		print("45_SEAMS_OK | ",checked," 项，结构与物理射线，不计步行里程")
	else:
		print("45_SEAMS_FAIL | ",fails," / ",checked)
	module.queue_free()
	await process_frame
	await process_frame
	quit(1 if fails else 0)
