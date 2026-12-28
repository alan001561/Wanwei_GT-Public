extends SceneTree

const MODULE_SCENE := "res://districts/glass_tide/modules/14_skyline/module.tscn"
const Skyline := preload("res://districts/glass_tide/modules/14_skyline/module.gd")
const PRESETS := ["dawn_fog", "clear_day", "sunset", "night_sailing", "local_shower"]

var _samples: Array[float] = []
var _frame_count := 0
var _sample_started_usec := 0
var _module: Skyline
var _preset_index := 0


func _init() -> void:
	_module = load(MODULE_SCENE).instantiate()
	root.add_child(_module)
	_module.set_focus(Vector3(-96.0, 1.25, 64.0))
	_sample_started_usec = Time.get_ticks_usec()
	process_frame.connect(_on_process_frame)
	call_deferred("_run_sample")


func _on_process_frame() -> void:
	if _sample_started_usec == 0:
		return
	var now := Time.get_ticks_usec()
	_samples.append(float(now - _sample_started_usec) / 1000.0)
	_sample_started_usec = now
	_frame_count += 1
	if _frame_count >= 150:
		_sample_started_usec = 0
		_run_next_preset()


func _run_sample() -> void:
	if _preset_index >= PRESETS.size():
		_emit_report()
		quit(0)
		return
	_module.set_preset(PRESETS[_preset_index])
	_module.set_low_detail(_preset_index % 2 == 1)
	_frame_count = 0
	_sample_started_usec = Time.get_ticks_usec()
	_preset_index += 1


func _run_next_preset() -> void:
	call_deferred("_run_sample")


func _emit_report() -> void:
	var sorted := _samples.duplicate()
	sorted.sort()
	var p95_index := clampi(int(ceil(float(sorted.size()) * 0.95)) - 1, 0, max(0, sorted.size() - 1))
	var p95 := float(sorted[p95_index]) if not sorted.is_empty() else 0.0
	var peak := 0.0
	for value in sorted:
		peak = maxf(peak, float(value))
	var payload := {
		"mode": "headless_compatibility_benchmark",
		"measured_frames": sorted.size(),
		"p95_frame_ms": snappedf(p95, 0.001),
		"peak_frame_ms": snappedf(peak, 0.001),
		"proxy_count": _module.current_state().get("proxy_count", 0),
		"feature_count": _module.current_state().get("feature_count", 0),
		"lantern_count": _module.current_state().get("lantern_count", 0),
		"gpu_metric": "headless: unavailable; adapter is recorded by verify_skyline.ps1",
		"device_metric": "recorded by verify_skyline.ps1"
	}
	print("SKYLINE_BENCHMARK_JSON=" + JSON.stringify(payload))
