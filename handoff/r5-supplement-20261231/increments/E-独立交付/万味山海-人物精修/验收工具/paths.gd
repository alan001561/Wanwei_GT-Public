extends SceneTree
func _initialize():
    print("PROFILE_DIR ",OS.get_user_data_dir())
    print("PLAY_ROOT ",ProjectSettings.globalize_path("res://"))
    print("SAVE_PATH ",ProjectSettings.globalize_path("user://voyage_v2.cfg"))
    quit()
