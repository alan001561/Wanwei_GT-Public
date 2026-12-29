extends SceneTree
## 对照逐件距离算法，验证地址筛选不会漏载或留下旧实例。地址中心采样不计入游览面积。
const Zone:=preload("res://districts/glass_deep/27_rootvault/module.tscn")
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var world
var checks:=0
var failures:=0
var rows:=[]
var matched:=0
var per_cell:={}
var visits:=0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,why: String) -> void:
	checks+=1
	if value:return
	failures+=1
	if failures<20:print("失败　",why)

func inspect_cell(p: Vector3,low: bool) -> void:
	world.set_focus(p)
	var art=world.art
	var local:=p-G.ORIGIN
	var address:=G.address(p)
	var scale:=.66 if low else 1.
	var pieces:=0
	var groups:=0
	var mismatch:=0
	var addresses:={}
	for member in art.bins:
		var data: Array=member[0]
		var edge: float=data[4]*scale+member[2]+10.
		var expected: bool=data[4]==0 or (local.distance_to(member[1])<edge and not (low and data[6]))
		var got: bool=member[3]!=null and member[3].visible
		if got:pieces+=1
		if expected!=got:
			mismatch+=1
			if mismatch<=3:print("布景差异 ",address," ",data[0]," 应有 ",expected)
	for member in art.batches:
		var data: Array=member[0]
		var edge: float=(132. if data[3] else 350.)*scale+187.
		var expected: bool=local.distance_to(member[1])<edge and not (data[3] and low)
		var got: bool=member[2]!=null and member[2].visible
		if got:
			groups+=1
			addresses[Vector2i(40+int(data[1]),72+int(data[2]))]=true
		if expected!=got:
			mismatch+=1
			if mismatch<=3:print("群落差异 ",address," ",data[0]," 应有 ",expected)
	check(art.focus_cell==address and world.land.loaded_addresses==addresses,"聚焦地址 "+str(address))
	check(mismatch==0,"逐件对照 "+str(address))
	var row:=[address.x,address.y,low,pieces,groups,art.piece_window.size(),art.batch_window.size(),mismatch]
	rows.append(row)
	per_cell[address]=true
	visits+=art.piece_window.size()+art.batch_window.size()
	matched+=art.bins.size()+art.batches.size()-mismatch

func actor_free() -> void:
	var g=world.garden
	var state: Dictionary=world.snapshot()
	var peer=Zone.instantiate()
	peer.position=Vector3(0,64,0)
	root.add_child(peer)
	peer.suspended=true
	peer.set_night(1.)
	peer.set_low_detail(true)
	peer.set_gate_open("D26_27",true)
	peer.set_focus(G.ORIGIN)
	var site: Dictionary=peer.lookup["27_rootvault.stock.02"]
	var result: Dictionary=peer.interact_27(site.id,"divide",G.ORIGIN+G.vec(site.access),"独立票号")
	check(result.ok and peer.garden.total()==1 and g.total()==0,"双场景各有背篓")
	check(not world.land.enabled.D26_27 and peer.land.enabled.D26_27,"通口状态独立")
	check(world.art.materials.solid!=peer.art.materials.solid and world.art.dim==0. and peer.art.dim==1.,"昼夜和着色器参数独立")
	check(world.snapshot()==state,"另一份可移植场景不修改原实例")
	peer.queue_free()
	await process_frame
	await physics_frame
	check(not is_instance_valid(peer),"移除第二份实例")

func run() -> void:
	world=Zone.instantiate()
	root.add_child(world)
	world.suspended=true
	await physics_frame
	var initial: Dictionary=world.snapshot()
	for low in [false,true]:
		world.set_low_detail(low)
		for iz in range(72,88):
			for j in 16:
				var ix:=40+(j if iz%2==0 else 15-j)
				var p:=Vector3(ix*256-16384+128,-268,iz*256-16384+128)
				inspect_cell(p,low)
			await process_frame
		check(world.snapshot()==initial,"跨区巡检不变更栽培状态")
		print("地址中心交叉复核　","轻量" if low else "精细","　累计 ",rows.size()," 次，差异组 ",failures)
	var savings:=100.-float(visits)*100./float(matched)
	check(per_cell.size()==256 and rows.size()==512,"含首尾 256 个地址")
	world.set_focus(G.ORIGIN)
	world.set_low_detail(false)
	await actor_free()
	await process_frame
	print("地址 ",per_cell.size(),"　候选检查 ",visits," 次，逐件对照 ",matched," 次，筛除 %.2f%%　异常 %d"%[savings,failures])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var out:=FileAccess.open("res://.27_test/27_contract.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":failures,"cells":per_cell.size(),"matched":matched,
		"window_checks":visits,"saved_percent":savings,"columns":["ix","iz","low","pieces","groups","candidate_pieces","candidate_groups","errors"],"rows":rows}))
	out.close()
	world.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
