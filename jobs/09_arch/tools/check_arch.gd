extends SceneTree
## 独立核验，不导出。直接从拱心向四个象限展开，按实际网格两片三角形的坡度求高。
const Arch := preload("res://districts/glass_tide/modules/09_arch/module.gd")


func expected_mm(x: int, z: int) -> int:
	var left := floori(x / 4.0) * 4
	var top := floori(z / 4.0) * 4
	var u := (x - left) / 4.0
	var v := (z - top) / 4.0
	var a := Arch.seabed(left, top)
	var c := Arch.seabed(left + 4, top + 4)
	if u > v:
		var b := Arch.seabed(left + 4, top)
		return roundi((a + (b - a) * u + (c - b) * v) * 1000)
	var d := Arch.seabed(left, top + 4)
	return roundi((a + (c - d) * u + (d - a) * v) * 1000)


func _initialize() -> void:
	var count := 0
	for dz in [-1, 0]:
		for dx in [-1, 0]:
			var name := "09_x%03d_z%03d.bin" % [104 + dx, 66 + dz]
			var data := FileAccess.get_file_as_bytes("res://" + name).to_int32_array()
			if data.size() != 259 * 259:
				printerr("Invalid grid ", name)
				quit(1)
				return
			for i in data.size():
				var x: int = dx * 256 + i % 259 - 1
				var z: int = dz * 256 + floori(i / 259.0) - 1
				var expected := expected_mm(x, z)
				if data[i] != expected:
					printerr(name, " local ", Vector2i(x, z), " mm=", data[i], " expected=", expected)
					quit(1)
					return
				count += 1
	print("09_arch local seabed including halo: ", count, " samples: PASS")
	quit()
