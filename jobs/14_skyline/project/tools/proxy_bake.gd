extends SceneTree

const MANIFEST_PATH := "res://districts/glass_tide/modules/14_skyline/data/proxy_manifest.json"
const OUTPUT_PATH := "res://districts/glass_tide/modules/14_skyline/data/proxy_manifest.generated.json"


func _init() -> void:
	var input_path := ProjectSettings.globalize_path(MANIFEST_PATH)
	if not FileAccess.file_exists(MANIFEST_PATH):
		print("PROXY_BAKE FAIL missing manifest: %s" % input_path)
		quit(1)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Array or parsed.is_empty():
		print("PROXY_BAKE FAIL empty manifest")
		quit(1)
		return
	var seen := {}
	var errors: Array[String] = []
	for record in parsed:
		var id := str(record.get("id", "")) if record is Dictionary else ""
		if id.is_empty() or not id.begins_with("14_skyline_"):
			errors.append("invalid id: %s" % id)
		if seen.has(id):
			errors.append("duplicate id: %s" % id)
		seen[id] = true
		if not record.has("position") or not record.has("scale") or not record.has("features"):
			errors.append("incomplete proxy: %s" % id)
	if not errors.is_empty():
		print("PROXY_BAKE FAIL")
		for error in errors:
			print(error)
		quit(1)
		return
	var output := {
		"contract": "GT-1.1",
		"owner": "14_skyline",
		"source": MANIFEST_PATH,
		"proxy_count": parsed.size(),
		"generated_at": Time.get_datetime_string_from_system(true),
		"proxies": parsed
	}
	var file := FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(output, "\t"))
	file.close()
	print("PROXY_BAKE PASS proxies=%d output=%s" % [parsed.size(), OUTPUT_PATH])
	quit(0)
