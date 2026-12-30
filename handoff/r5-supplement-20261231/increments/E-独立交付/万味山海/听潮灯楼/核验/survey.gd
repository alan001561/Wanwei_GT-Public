extends SceneTree
# 1 m ground sections taken from module 02, the same triangulation used for walking.
func _initialize() -> void:
	var coast := preload("res://districts/glass_tide/modules/02_harbor/harbor_module.gd").new()
	coast.build_runtime_mesh=false
	var folder := OS.get_environment("TIDE_OUTPUT").replace("\\","/")
	var f:=FileAccess.open(folder.path_join("shore.csv"),FileAccess.WRITE)
	f.store_line("x,z,height")
	for x in range(-325,-64):
		for z in range(-44,166):
			var h:float=coast.floor_height(Vector3(x,0,z))
			f.store_line("%d,%d,%.4f"%[x,z,h])
	f.close()
	coast.free()
	print("SURVEY PASS")
	quit()
