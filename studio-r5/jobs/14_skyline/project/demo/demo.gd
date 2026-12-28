extends Node3D

const MODULE_SCENE := "res://districts/glass_tide/modules/14_skyline/module.tscn"
const Skyline := preload("res://districts/glass_tide/modules/14_skyline/module.gd")
const PRESETS := ["dawn_fog", "clear_day", "sunset", "night_sailing", "local_shower"]
const FOCUS_POINTS := [
	Vector3(-96.0, 1.25, 64.0),
	Vector3(210.0, 45.0, -158.0),
	Vector3(736.0, 190.0, -736.0),
	Vector3(7180.0, 1.5, 359.0),
	Vector3(-66.0, 2.4, 64.0)
]
const LOOK_AT := [
	Vector3(-10240, 160, 0), Vector3(-9472, 320, -10240), Vector3(10496, 310, -10496),
	Vector3(10240, 145, 512), Vector3(-10150, 200, 10150)
]
const STATIONS := ["港口", "上坡", "望海", "洞口", "灯下"]

@onready var _environment: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _module: Skyline = $SkylineModule
@onready var _camera: Camera3D = $Camera
@onready var _label: Label = $HUD/Panel/Label

var _preset_index := 1
var _focus_index := 0
var _night_override := -1.0


func _ready() -> void:
	_module.bind_environment(_environment, _sun)
	_module.set_focus(FOCUS_POINTS[_focus_index])
	_apply_preset()
	_update_camera()
	_update_hud()


func _process(_delta: float) -> void:
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_preset_index = event.keycode - KEY_1
			_night_override = -1.0
			_apply_preset()
		KEY_L:
			_module.set_low_detail(not bool(_module.current_state().get("low_detail", false)))
		KEY_N:
			_night_override = 1.0 if _module.current_state().night_amount < 0.5 else 0.0
			_module.set_night(_night_override)
		KEY_F:
			_focus_index = (_focus_index + 1) % FOCUS_POINTS.size()
			_module.set_focus(FOCUS_POINTS[_focus_index])
			_update_camera()


func _apply_preset() -> void:
	_module.set_preset(PRESETS[_preset_index])


func _update_camera() -> void:
	_camera.position = FOCUS_POINTS[_focus_index] + Vector3.UP*1.65
	_camera.look_at(LOOK_AT[_focus_index], Vector3.UP)


func _update_hud() -> void:
	var state := _module.current_state()
	var policy := _module.performance_policy()
	var focus_name: String = STATIONS[_focus_index]
	_label.text = (
		"14_skyline｜天气光影与远景演示\n"
		+ "预设：%s    关注点：%s\n"
		% [str(state.get("preset", "clear_day")), focus_name]
		+ "夜色 %.2f  湿度 %.2f  低配 %s\n"
		% [float(state.get("night_amount", 0.0)), float(state.get("wetness", 0.0)), str(state.get("low_detail", false))]
		+ "代理 %d  特征 %d  灯火 %d\n"
		% [int(state.get("proxy_count", 0)), int(state.get("feature_count", 0)), int(state.get("lantern_count", 0))]
		+ "按 1-5 切天气｜L 低配｜N 夜色｜F 关注点｜近/中/远 %dm/%dm/%dm"
		% [int(policy.get("near_distance_m", 0)), int(policy.get("mid_distance_m", 0)), int(policy.get("far_distance_m", 0))]
	)
