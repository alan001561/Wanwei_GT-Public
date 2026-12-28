extends RefCounted
## 只用玩家可见罗盘的方向和距离前进。无预存途经点，不对里程验收重复计数。
const Guide=preload("res://demo/26_guide.gd")
const Steps=preload("res://demo/26_steps.gd")
var guide:=Guide.new()
var feet:=Steps.new()
var region: Node3D
var errors:=[]
var calls:=0
var sample_time:=PackedInt64Array()
var moves:=0
var failures_at:=[]
var streamed:=0.

func check(ok: bool, note: String) -> bool:
	if not ok:
		errors.append(note)
		printerr("罗盘失败 · ",note)
	return ok

func approach(choice: int,kind: String,limit: int) -> bool:
	var last:={}
	for i in limit:
		var p:=feet.feet()
		var before:=Time.get_ticks_usec()
		last=guide.pointer(p,choice)
		sample_time.append(Time.get_ticks_usec()-before)
		calls+=1
		if last.length<.59:
			var here: Dictionary=region.nearby(p)
			if not check(here.get("kind","")==kind,"目的工位 "+kind+" 实到 "+str(here)+" "+str(p-region.HOME)): return false
			if kind=="gate":
				return check(here.id==Guide.GOALS[choice],"通口方向不符 "+here.id)
			return true
		var direction: Vector3=last.target-p
		direction.y=0.
		var distance:=minf(.89 if kind in ["gate","return"] else .36,direction.length())
		var shifted:=feet.go(direction.limit_length(distance))
		moves+=1
		if shifted<.001:
			return check(false,"罗盘受阻 "+kind+" "+str(p-region.HOME)+" 指向 "+str(last.target-region.HOME)+" 余 "+str(last.length))
		streamed+=shifted
		if streamed>11.:
			region.set_focus(feet.feet())
			streamed=0.
		if moves%330==0:
			await region.get_tree().physics_frame
	return check(false,"超出步数 "+kind+" "+str(feet.feet()-region.HOME)+" 指向 "+str(last.target-region.HOME)+" 余 "+str(last.length))

func work(op: String, i: int=0) -> bool:
	var site: Dictionary=region.nearby(feet.feet())
	var options:=guide.choices(site)
	var allowed:=false
	for row in options:
		if row[1]==op and row[2]==i: allowed=true
	if not check(allowed,op+" 不在可见选项 "+str(options)): return false
	var result: Dictionary=region.interact(feet.feet(),op,i,region.workshop.s.serial+1)
	return check(result.ok,op+" "+result.message)

func supper() -> bool:
	if not await approach(0,"draw",120) or not work("draw"): return false
	if not await approach(0,"pool",120) or not work("cut"): return false
	if not check(guide.task(feet.feet()-region.HOME)[0].contains("倒入"),"开池后倒卤提示"): return false
	if not work("pour"): return false
	region.advance_time(7.)
	if not work("reverse"): return false
	if not await approach(0,"pool",120) or not work("pour"): return false
	region.advance_time(14.)
	if not work("rake"): return false
	if not await approach(0,"stove",190) or not work("build") or not work("cook"): return false
	region.advance_time(4.)
	if not work("lift"): return false
	if not await approach(0,"pick",160) or not work("pick",1): return false
	if not await approach(0,"pickle",160) or not work("pickle",1): return false
	if not await approach(0,"serve",250) or not work("serve",1): return false
	if not await approach(0,"return",120): return false
	print("罗盘一餐 · 梅心雪摆摊与返回 · ",snappedf(feet.walked,.01)," m，未指定途经点")
	return true

func run(root: Node, district: Node3D, full: bool) -> Array:
	region=district
	var old: Dictionary=region.snapshot()
	region.restore(region.workshop.fresh())
	guide.setup(region)
	feet.setup(region)
	root.add_child(feet)
	await root.get_tree().physics_frame
	if await supper() and full:
		for i in [2,3,4]:
			var before:=feet.walked
			if not await approach(i,"gate",3600): break
			if not await approach(1,"return",3600): break
			print("罗盘往返 · ",Guide.DEST[i]," · ",snappedf(feet.walked-before,.01)," m，回到归程石")
	region.restore(old)
	region.set_focus(region.HOME)
	feet.queue_free()
	await root.get_tree().process_frame
	sample_time.sort()
	if not sample_time.is_empty():
		print("罗盘 · ",calls," 次指向 · CPU 时长中位 ",sample_time[calls/2]," μs，P95 ",sample_time[floori(calls*.95)]," μs · 失败 ",errors.size())
	return errors
