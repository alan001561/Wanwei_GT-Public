extends SceneTree
func _initialize() -> void:
	var gpu:=RenderingServer.get_video_adapter_name()
	print("Device ",gpu," ",RenderingServer.get_current_rendering_method()," ",OS.get_user_data_dir())
	var valid:=gpu.contains("Intel") and RenderingServer.get_current_rendering_method()=="mobile" and OS.get_user_data_dir().replace("\\","/").begins_with(OS.get_environment("VISUAL_PRIVATE").replace("\\","/"))
	quit(0 if valid else 2)