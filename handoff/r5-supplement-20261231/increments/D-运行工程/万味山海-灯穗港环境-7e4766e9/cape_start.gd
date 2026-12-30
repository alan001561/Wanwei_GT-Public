extends SceneTree
## 新入口只在本进程挂载变更的源码。所有关卡与材质仍在挂载后由原场景加载。
func _initialize() -> void:
	var home:=OS.get_environment("VISUAL_PRIVATE").replace("\\","/")
	if home.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(home+"/"):
		push_error("独立存档未生效")
		quit(2)
		return
	var archive:=OS.get_environment("DENGSUI_PACK").replace("\\","/")
	if not archive.is_empty():
		if not ProjectSettings.load_resource_pack(archive,true) or not FileAccess.file_exists("res://districts/glass_tide/modules/02_harbor/headland.gd"):
			push_error("无法加载半月湾覆盖文件")
			quit(3)
			return
		print("CAPE ",archive.get_file()," ",FileAccess.get_sha256("res://districts/glass_tide/modules/02_harbor/harbor_module.gd").left(14)," ",FileAccess.get_sha256("res://districts/glass_tide/modules/03_streets/dockyard.gd").left(14))
	var probe:=OS.get_environment("DENGSUI_PROBE").replace("\\","/")
	if probe.is_empty():
		if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
			push_error("无法进入灯穗港")
			quit(4)
		return
	var script:=load(probe) as GDScript
	if not script or not script.can_instantiate():
		quit(5)
		return
	call_deferred("_initialize")
	set_script(script)