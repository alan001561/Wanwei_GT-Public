extends RefCounted

## 只记录实际写过的字段。换层时不覆盖宿主随后自行设置的值，也不持有旧环境资源。
var _targets: Dictionary = {}


func put(target: Object, key: StringName, value: Variant) -> void:
	var id := target.get_instance_id()
	if not _targets.has(id):
		_targets[id] = {"ref": weakref(target), "before": {}, "applied": {}}
	var fields: Dictionary = _targets[id]
	var current: Variant = target.get(key)
	if not fields.applied.has(key) or fields.applied[key] != current:
		fields.before[key] = current
	if current != value:
		target.set(key, value)
	# 引擎角度与颜色可能量化，比较时采用实际回读值。
	fields.applied[key] = target.get(key)


func configure(target: Object, settings: Dictionary) -> void:
	for key in settings:
		put(target, key, settings[key])


func release() -> void:
	for fields in _targets.values():
		var target: Object = fields.ref.get_ref()
		if not is_instance_valid(target):
			continue
		for key in fields.applied:
			if target.get(key) == fields.applied[key]:
				target.set(key, fields.before[key])
	_targets.clear()
