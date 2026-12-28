extends SceneTree

# 小尺寸取样只走标准输出，不写截图文件。演示工程专用。
func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if DisplayServer.get_name() == "headless":
        quit(1)
        return
    var stage := preload("res://demo/demo.tscn").instantiate()
    root.add_child(stage)
    stage.process_mode = Node.PROCESS_MODE_DISABLED
    stage.get_node("DemoHUD").visible = false
    var sailing = stage.get_node("SailingModule")
    var camera := stage.get_node("Camera3D") as Camera3D
    for i in 32:
        var p := Vector3(-158., 0., 64. - i)
        sailing.set_focus(p)
        sailing.set_boat_pose(p, 0., 10.)
        sailing._process(.1)
    for offset: Vector3 in [Vector3(-10, 5, 15), Vector3(-10, 5, 15), Vector3(15, 10, -13)]:
        camera.position = sailing.boat.position + Vector3.UP * 3.0 + offset
        camera.look_at(sailing.boat.position + Vector3.UP * 3.0)
        await process_frame
        await process_frame
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        print("FRAME ", Marshalls.raw_to_base64(image.save_jpg_to_buffer(.9)))
        stage._set_night(not stage._night)
    quit()
