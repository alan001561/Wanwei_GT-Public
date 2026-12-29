extends SceneTree
const Module:=preload("res://districts/glass_deep/37_carvedbeam/module.tscn")
const Seams:=preload("37_seams.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var land=Module.instantiate()
	root.add_child(land)
	var audit:=Seams.new()
	var ok:=audit.run(land)
	print("37 接缝核查 ",JSON.stringify(audit.result()))
	land.queue_free()
	await process_frame
	quit(0 if ok else 1)
