extends "res://tests/17_compile.gd"

# 增量编译，原先 41 个母件和声轨保持原样。
func _initialize() -> void:
	var records=JSON.parse_string(FileAccess.get_file_as_string(RAW+"waymarks.json"))
	if not records is Array or records.size()!=5:
		quit(1)
		return
	for rec in records:
		if not ["honey_path","approach_rock","spring_water","twin_bough","curtains"].has(rec.key) or not _make_mesh(rec):
			quit(1)
			return
	print("17_WAYMARKS_OK 首圈五件原生网格已编译回读")
	quit(0)
