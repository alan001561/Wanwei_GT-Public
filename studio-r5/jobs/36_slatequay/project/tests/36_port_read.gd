extends SceneTree

## 只在 36_to_game.py --verify 的副本中调用。检查实际解包后的顶点。
const ART:=preload("res://districts/glass_deep/36_slatequay/36_assets.gd")

func _initialize() -> void:
	var source:=ART.new()
	source.install()
	var faults:=0
	var original:=0.
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--tip36="):original=option.get_slice("=",1).to_float()
	if original<=0.:
		print("缺少试编前的高度，只能在复建试编副本中核对")
		quit(2)
		return
	for id in ["stair_03","creel","kitchen"]:
		for low in [false,true]:
			var mesh:=source.model(id,low)
			var array:=mesh.surface_get_arrays(0)
			var pts: PackedVector3Array=array[Mesh.ARRAY_VERTEX]
			if pts.size()!=int(source.models[id].triangles[int(low)])*3:faults+=1
			if array[Mesh.ARRAY_NORMAL].size()!=pts.size() or array[Mesh.ARRAY_TEX_UV].size()!=pts.size():faults+=1
			if not mesh.surface_get_material(0) is ShaderMaterial:faults+=1
			if id=="creel" and not low:
				var hi:=-INF
				for p in pts:hi=maxf(hi,p.y)
				var shift:=(hi-original)*1000.
				print("试编前高度 %.5f 米，读回 %.8f 米，实测抬高 %.4f 毫米。"%[original,hi,shift])
				if absf(shift-1.25)>.006:faults+=1
	print("三类母件回送 6 个网格，异常 ",faults)
	quit(0 if faults==0 else 1)
