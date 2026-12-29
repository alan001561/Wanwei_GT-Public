extends SceneTree
const Module=preload("res://districts/glass_deep/35_reunion/module.tscn")
const Walk=preload("res://districts/glass_deep/35_reunion/demo/35_walk.gd")
const Lens=preload("res://districts/glass_deep/35_reunion/demo/35_lens.gd")
const Save=preload("res://districts/glass_deep/35_reunion/demo/35_cabinet.gd")
const Feast=preload("res://districts/glass_deep/35_reunion/35_banquet.gd")
const HOME=Vector3(8192,-228,8192)
var world=Module.instantiate()
var walker=Walk.new()
var eye=Lens.new()
var errors=[]
var distance:=0.
var steps:=0
var clips:=0
var failed:=false
var out: Array=[]
var shelf
var checks:=0

func _initialize() -> void:
	rehearse.call_deferred()

func expect(ok: bool,context: String) -> void:
	checks+=1
	if not ok:
		errors.append(context)
		printerr("异常　",context,"　相对位置 ",walker.position-HOME)

func advance(dir: Vector3) -> void:
	await physics_frame
	distance+=walker.step(dir,false,1./60.)
	eye.frame(walker.position,1./60.)
	if eye.last_hit:clips+=1
	steps+=1
	if steps%15==0:out.append([steps,walker.position.x,walker.position.y,walker.position.z,eye.actual])

func go(x: float,z: float) -> void:
	if failed:return
	var dest:=HOME+Vector3(x,0,z)
	var limit:=int(walker.position.distance_to(dest)*23.)+81
	for j in limit:
		var dir: Vector3=dest-walker.position
		dir.y=0.
		if dir.length()<.343:break
		await advance(dir.normalized()*minf(1.,dir.length()*1.91))
	for i in 9:await advance(Vector3.ZERO)
	var error: float=Vector2(walker.position.x-dest.x,walker.position.z-dest.z).length()
	if error>.435:
		expect(false,"停步误差 %.3f m，目标 %.2f, %.2f"%[error,x,z])
		failed=true

func act(cmd: String,index: int=-1) -> void:
	if failed:return
	var r: Dictionary=world.interact(Feast.HOST,cmd,{"index":index},walker.position)
	expect(r.ok,cmd+" "+r.text)
	var held: bool=world.party.data.players[Feast.HOST].dishes.max()>0
	walker.holding=held
	print("第 ",steps," 帧　",cmd,"　",r.text,"　位置 ",walker.position-HOME,"　携带 ",held)

func rehearse() -> void:
	root.add_child(world)
	root.add_child(walker)
	walker.place(world,HOME)
	root.add_child(eye)
	await physics_frame
	shelf=Save.new("first_"+str(Time.get_ticks_usec()))
	expect(shelf.load_into(world).is_empty(),"无档新开")
	await go(-2.965,-6.1)
	act("pick")
	await go(3.383,-8.127)
	act("rice")
	await go(1.911,-12.386)
	act("lay",0)
	act("seat",0)
	for i in 3:
		await go(3.333,-12.556)
		await go(3.844,-16.391)
		act("cook",i)
		await go(2.51,-15.03)
		act("serve",i)
	if not failed:
		expect(shelf.write(world,walker.position,eye.yaw,eye.pitch),"落席存档")
	await go(2.667,-12.886)
	await go(-2.653,-12.758)
	await go(-3.888,-16.146)
	act("letter")
	if not failed:
		expect(shelf.write(world,walker.position,eye.yaw,eye.pitch),"读笺存档")
		var corrupt=shelf.read_latest(world)
		corrupt.state.banquet.erase("chairs")
		var f:=FileAccess.open(shelf.folder+shelf.source_page,FileAccess.WRITE)
		f.store_string(JSON.stringify(corrupt))
		f.close()
		var previous=shelf.load_into(world)
		print("故障定位　",shelf.report,"　回退页 ",shelf.source_page)
		expect(not previous.is_empty() and "state.banquet.chairs" in str(shelf.report) and not world.party.data.reply,"缺字段退页")
		act("letter")
	await go(-2.857,-18.79)
	await go(0.,-20.)
	await go(0.,-51.597)
	act("ring")
	for i in 105:await advance(Vector3.ZERO)
	if not failed:
		expect(world.party.data.ending and world.scene.row_energy[5]>.98,"拱廊全亮")
		expect(Feast.audit(world.party.data)=="","首席守恒")
		expect(shelf.write(world,walker.position,eye.yaw,eye.pitch),"修复坏页")
		var res=shelf.load_into(world)
		expect(not res.is_empty() and world.party.data.ending and shelf.report.is_empty(),"恢复新页")
		world.set_low_detail(true)
		eye.yaw=PI
		await go(0.,-19.04)
		await go(2.72,-18.61)
		await go(2.713,-11.633)
		await go(0.,-5.16)
		await go(0.,7.)
		expect(world.nearby(walker.position).get("id","")=="35_reunion/return","回到归程灯")
		world.set_low_detail(false)
		expect(walker.reset_count==0,"没有脱困重置")
		var log_file:=FileAccess.open(shelf.folder+"35_trace.json",FileAccess.WRITE)
		log_file.store_string(JSON.stringify(out))
		log_file.close()
		print("相对测试目录 ",shelf.folder)
	print("35 独行首席　脚下实走 %.3f m，%d 物理帧，缩臂 %d 帧，坠落回退 %d 次，断言 %d，错误 %d"%[distance,steps,clips,walker.reset_count,checks,errors.size()])
	world.queue_free()
	walker.queue_free()
	eye.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
