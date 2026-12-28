extends SceneTree

const Module = preload("res://districts/glass_tide/modules/13_sailing/module.tscn")
var errors: Array[String] = []
var checks := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        errors.append(label)
        push_error(label)

func _run() -> void:
    var sailing = Module.instantiate()
    var p := Vector3(-144, 0, 64)
    sailing.set_ocean_enabled(false)
    sailing.set_boat_pose(p, 0., 0.)
    root.add_child(sailing)
    sailing.set_process(false)
    var ship: Node3D = sailing.get_node("Boat")
    var body: MeshInstance3D = ship.get_node("RiceBowlJunk")
    var trail = sailing.get_node("Wake")
    var ocean = sailing.get_node("OceanSurface")
    var guides: Node3D = sailing.get_node("RouteLayer/RouteGuides")
    check(not ocean.visible and not trail.visible and ship.visible, "初始化海面关闭")
    check(ship.position == p and -ship.basis.z == Vector3.FORWARD, "船头沿 -Z")
    check(not guides.visible and guides.get_child_count() == 0, "默认无辅助线")
    check(sailing.floor_height(p) == -INF and not sailing.blocked(p), "空海无地面")
    check(sailing.route_manifest().gates.size() == 13, "接口数量")
    var ids := {}
    for anchor in sailing.anchors():
        check(anchor.id.begins_with("13_sailing_") and not ids.has(anchor.id), "挂点前缀与唯一性")
        ids[anchor.id] = true
    var vertices := 0
    var sculls: MultiMeshInstance3D = body.get_node("Sculls")
    check(sculls.multimesh.instance_count == 2, "双橹共用网格")
    for model: ArrayMesh in [body.mesh, sculls.multimesh.mesh]:
        for i in model.get_surface_count():
            vertices += model.surface_get_array_len(i)
            check(model.surface_get_material(i) is ShaderMaterial, "显式船用材质")
    check(body.mesh.get_aabb().size.x < 5.0 and body.mesh.get_aabb().size.z > 11.0, "船体尺度")
    sailing.set_ocean_enabled(true)
    sailing.set_focus(p)
    sailing.set_weather(Vector2(2, -3), Vector2(.08, .03), Color("#166679"), Color("#a4ccdb"))
    sailing.set_night(1.)
    check(body.mesh.surface_get_material(0).get_shader_parameter("night_amount") == 1., "夜间船灯参数")
    sailing.set_night(0.)
    sailing.set_boat_pose(p, PI / 2., 7.)
    check((-ship.basis.z).is_equal_approx(Vector3.LEFT), "弧度航向")
    var original: float = ocean.height_at(p)
    sailing.position = Vector3(2048, 0, -768)
    sailing.set_focus(p + Vector3(44, 0, -48))
    sailing.set_low_detail(true)
    check(not guides.visible and is_equal_approx(ocean.height_at(p), original), "低配及原点切换波相")
    sailing.set_route_guides_enabled(true)
    check(guides.visible and guides.get_child_count() == 6, "六条辅助线可选")
    sailing.set_route_guides_enabled(false)
    sailing.set_low_detail(false)
    check(not guides.visible, "换档不恢复辅助线")
    for i in 48:
        var yaw := (i / 47.0) * TAU
        p += Vector3.FORWARD.rotated(Vector3.UP, yaw) * .8
        sailing.set_boat_pose(p, yaw, 8.)
        sailing._process(.1)
    check(trail._history.size() > 8 and trail.mesh.get_surface_count() == 1 and trail._count > 96, "转弯记录与合批尾流")
    check(absf(ship.position.y) < .25 and ship.position.is_finite(), "浮力振幅")
    sailing.set_boat_pose(p, 0., -3.)
    sailing._process(.1)
    check(trail._history.size() == 1 and trail._history[0].p.z < p.z, "倒车换端")
    sailing.set_boat_pose(p, 0., 0.)
    sailing._process(3.3)
    check(trail.mesh.get_surface_count() == 0, "停船消浪")
    sailing.set_boat_pose(p, 0., 5.)
    sailing._process(.1)
    sailing.set_boat_pose(Vector3(-16384, 0, -1024), 0., 5.)
    check(trail._history.is_empty() and trail.mesh.get_surface_count() == 0, "跨区不拉长尾浪")
    sailing.set_ocean_enabled(false)
    check(not trail.visible and not ocean.visible and ship.position.y == 0., "关海清浪")
    var depth := Image.create(3, 1, false, Image.FORMAT_RF)
    depth.set_pixel(0, 0, Color(12., 0., 0.))
    depth.set_pixel(1, 0, Color(.6, 0., 0.))
    depth.set_pixel(2, 0, Color(-.1, 0., 0.))
    sailing.set_depth_map(depth, Rect2(-16384, -1024, 3, 1))
    var gate := Vector3(-16384, 0, -1024)
    check(sailing.floor_height(gate) == -12. and not sailing.blocked(gate), "深水")
    check(sailing.blocked(gate + Vector3.RIGHT), "浅礁")
    check(sailing.blocked(gate + Vector3.RIGHT * 2) and ocean.height_at(gate + Vector3.RIGHT * 2) == 0., "岸上遮水")
    check(sailing.floor_height(gate + Vector3.RIGHT * 3) == -INF, "图外空值")
    sailing.set_depth_map(null, Rect2())
    check(not sailing.blocked(gate + Vector3.RIGHT), "卸载水深图")
    print("[13_sailing] checks=%d failures=%d vertices=%d anchors=%d" % [checks, errors.size(), vertices, ids.size()])
    sailing.free()
    quit(0 if errors.is_empty() else 1)
