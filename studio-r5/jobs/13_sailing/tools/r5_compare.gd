extends SceneTree

const Module = preload("res://districts/glass_tide/modules/13_sailing/module.tscn")

class Missing:
    extends RefCounted
    var active := false
    func bed(_x: float, _z: float) -> float:
        return NAN

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var s = Module.instantiate()
    root.add_child(s)
    s.set_process(false)
    var o = s.ocean_surface
    var w = s.wake
    var p := Vector3(-120, 0, 64)
    print("船体子件 ", s.boat._body.get_child_count(), " 短橹 ", s.boat._body.has_node("Sculls"))
    for v in [0.33, 0.35, 3.0, 14.0, 0.0]:
        p.x -= v / 60.0
        s.set_boat_pose(p, PI/2., v)
        s._process(1./60.)
        print("帧速(m/s) ", v, " 尾流顶点 ", w._count, " 历史 ", w._history.size(),
            " 表面 ", w.mesh.get_surface_count(), " 强度 ", w.get("_drive"))
    var image := Image.create(2, 2, false, Image.FORMAT_RF)
    image.fill(Color(3.,0,0))
    s.set_depth_map(image,Rect2(-128,56,16,16))
    print("局部海床 ", s.floor_height(p))
    s.set_depth_map(null,Rect2())
    print("卸载后贴图仍持有 ", o._depth_texture != null)
    s.set_depth_map(image,Rect2(-128,56,16,16))
    o.bind_soundings(Missing.new())
    print("海图失活后局部图仍持有 ", o._depth != null, " 拒航 ", s.blocked(p))
    w.reset()
    s.set_boat_pose(p, 0., 3.)
    s._process(.1)
    print("测深缺失时泡沫提交 ", w.mesh.get_surface_count())
    s.free()
    print("R5 PASS 对照采样结束（不等同于验收）")
    quit()
