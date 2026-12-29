extends SceneTree
const Scene=preload("res://districts/glass_deep/30_honeyreef/module.tscn")
const Sites=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const B=Sites.BASE
const P=Sites.NS
var bad:=0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("失败 ",label)
		bad+=1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var m=Scene.instantiate()
	root.add_child(m)
	if not m.has_method("floor_height") or not m.initialized:
		quit(1)
		return
	m.set_physics_process(false)
	await physics_frame
	print("模块挂点 ",m.anchors().size()," 固体 ",m.ground.obstacles.size())
	var paths:=[Vector3.ZERO,Vector3(-.89,0,-5.86),Vector3(3.43,0,-12.34),Vector3(1.491,0,-9.042),Vector3(11,0,-19.55),Sites.RET]
	for p in paths:
		check(is_equal_approx(m.floor_height(B+p),B.y) and not m.blocked(B+p),"地坪 "+str(p))
	for i in range(1,5):
		if i==3:
			m.sim.advance(9.1)
			m.village.animate(.1)
		var k:String=P+["","first","marten","arch","fire"][i]
		var r=m.interact(paths[i]+B,"use",k)
		print(k," ",r)
		check(r.ok,k)
	var share=m.interact(B+Sites.RET)
	check(share.ok and m.village.sweets.visible,"分食")
	for j in 3:
		m.set_low_detail(j%2==0)
		m.set_night(j*.617)
		m.sim.advance(.13)
		m.village.animate(.13)
		print("低配 ",m.low," 蜂 ",m.village.count," 分区 ",m.atlas.active.size())
		check(m.village.count<=(5 if m.low else 12),"工蜂预算")
		await process_frame
	for key in Sites.GATES:
		var c:Vector3=Sites.GATES[key][0]
		var d:Vector3=Sites.GATES[key][1]
		m.set_focus(c-d*12.)
		check(m.blocked(c-d*9.),"闭口 "+key)
		m.set_gate_open(key,true)
		check(not m.blocked(c-d*9.),"开口 "+key)
		m.set_gate_open(key,false)
		await process_frame
	m.set_focus(B)
	check(m.atlas.misses.is_empty(),"曲面缺件")
	check(m.restore(JSON.parse_string(JSON.stringify(m.snapshot()))),"存还 "+m.problem)
	m.queue_free()
	await process_frame
	print("模块轻测失败数 ",bad)
	quit(1 if bad else 0)
