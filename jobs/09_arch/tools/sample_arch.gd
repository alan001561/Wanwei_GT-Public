extends "res://survey.gd"
## 只在隔离工程运行。沿用总装的 height(9, 世界 x, 世界 z)，不调用步行接口。


func _initialize() -> void:
	var plan: Array = JSON.parse_string(OS.get_cmdline_user_args()[0])
	for tile in plan:
		var origin := Vector2i(tile[2], tile[3])
		var data := PackedInt32Array()
		# 含四边各一米的外圈，供 atlas.edges() 计算中心差分。
		for z in range(-1, 258):
			for x in range(-1, 258):
				var h := height(9, origin.x + x, origin.y + z)
				if not is_finite(h) or absf(h) > 1000:
					push_error("无效海床 %s" % [origin + Vector2i(x, z)])
					quit(1)
					return
				data.append(roundi(h * 1000))
		var path := "res://09_x%03d_z%03d.bin" % [tile[0], tile[1]]
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not file or not file.store_buffer(data.to_byte_array()):
			push_error("海床采样写入失败 " + path)
			quit(1)
			return
		file.close()
	print("09_arch survey: PASS")
	quit()
