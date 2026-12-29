extends SceneTree
const Path = preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")
const Mill = preload("res://districts/glass_deep/29_silkstream/29_mill.gd")
const Art = preload("res://districts/glass_deep/29_silkstream/29_finishes.gd")
const Work = preload("res://districts/glass_deep/29_silkstream/29_weaver.gd")

func _initialize() -> void:
	call_deferred("_go")

func _go() -> void:
	var ms := Time.get_ticks_msec()
	var parent := Node3D.new()
	root.add_child(parent)
	var m := Mill.new()
	var w := Work.new()
	var d := Art.new()
	var road := Path.new()
	m.make(parent,d,road)
	print("装配毫秒 ",Time.get_ticks_msec()-ms," 动静网格 ",parent.find_children("*","MeshInstance3D",true,false).size())
	var fails := 0
	w.act("spring")
	w.act("dye")
	for i in 66:
		w.advance(0.1,true)
	w.act("reel")
	m.clutch=2.55
	w.act("loom")
	for i in 289:
		m.tick(1.0/60,i/60.0,w)
		if i%24==0:
			print("帧 %3d  角位 %.5f  小齿 %.5f  离合 %.5f  综一 %.4f  综二 %.4f  梭 X %.4f" % [i,m.theta,m.fast.rotation.x,m.spool_theta,m.heddles[0].position.y,m.heddles[1].position.y,m.shuttle.position.x])
		if absf(angle_difference(m.theta*m.RATIO,m.fast.rotation.x))>0.00001:
			fails+=1
		if absf(m.heddles[0].position.y+m.heddles[1].position.y-2.36)>0.00001:
			fails+=1
		for k in 4:
			var strand: Node3D = m.warps[k]
			if absf((strand.position+strand.basis.z).y-(1.241 if k%2==0 else 1.219))>0.0001:
				fails+=1
		w.advance(1.0/60,true)
	print("验算异常 ",fails," 织单 ",w.status())
	parent.free()
	quit(1 if fails>0 else 0)
