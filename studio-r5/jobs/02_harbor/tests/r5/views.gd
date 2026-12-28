extends RefCounted

# 总控按组内坐标挂接相机。相机仅在调用方主动切换时生效，不接管视口、天空或时间。
const VIEWS := {
	"触水阶退潮":[Vector3(-76.2,2.34,87.2),Vector3(-80.65,.16,85.4),54.0],
	"泊位回望":[Vector3(-62.8,4.18,65.3),Vector3(-86,1.5,64),57.0],
	"礁脚盐线":[Vector3(-93.8,2.34,87.85),Vector3(-94,.54,91.65),48.0],
	"台明掠视":[Vector3(218.2,8.65,-168.5),Vector3(214.52,6.2,-170.62),53.0],
	"客栈转入鱼市":[Vector3(-18.8,4.55,44.6),Vector3(-8,2.88,43),56.0]
}

static func frame(camera: Camera3D, harbor: Node3D, key: String, night: float, low: bool) -> void:
	var v: Array = VIEWS[key]
	camera.fov = v[2]
	camera.near = .05
	camera.global_transform = harbor.global_transform*Transform3D(Basis.IDENTITY,v[0]).looking_at(v[1],Vector3.UP)
	harbor.set_focus(v[1])
	harbor.set_night(night)
	harbor.set_low_detail(low)
