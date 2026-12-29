extends SceneTree

const J=preload("../districts/glass_deep/32_lacquer/core/32_journey.gd")
const A=preload("../demo/32_archive.gd")
const W=preload("../districts/glass_deep/32_lacquer/core/32_walk.gd")

func _initialize() -> void:
	var state=J.new()
	var archive=A.new(true)
	var walk=W.new()
	walk.add_tri(Vector3(-10,0,-10),Vector3(10,0,-10),Vector3(10,0,10))
	walk.add_tri(Vector3(-10,0,-10),Vector3(10,0,10),Vector3(-10,0,10))
	var ok: bool=not archive.load_into(state,walk)
	print("空档读取 ",archive.diagnostics)
	for i in 2:
		state.revision=i+5
		var written: bool=archive.store(state,walk)
		print("写入新格 ",written," ",archive.loaded_slot," ",archive.diagnostics)
		ok=ok and written
	var bad=state.pack()
	bad.fleet[0].boat.erase("gear")
	var f=FileAccess.open(archive.path(1),FileAccess.WRITE)
	f.store_string(archive.encode(bad,2))
	f.close()
	var copy=J.new()
	var recovered: bool=archive.load_into(copy,walk)
	print("缺字段定位 ",archive.diagnostics," 降级恢复 ",recovered," 修订 ",copy.revision)
	ok=ok and recovered and copy.revision==5 and "fleet[0].boat.gear" in str(archive.diagnostics)
	print("隔离双格验证 ",ok)
	quit(0 if ok else 1)
