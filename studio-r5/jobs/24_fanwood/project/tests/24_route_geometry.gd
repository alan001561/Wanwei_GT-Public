extends SceneTree
const Routes=preload("24_routes.gd")

func _initialize() -> void:
	print("青扇风林  几何路径与计程器自检  本步没有加载试玩或移动身位")
	var land:=Routes.Geo.new()
	land.build()
	if not Routes.check_geometry(land):
		printerr("失败  冻结口、路网连接、路径高度或去重路床长度异常")
		quit(1)
	elif not Routes.check_meter():
		printerr("失败  计程器反例未被正确处理")
		quit(1)
	else:
		print("24_fanwood 几何自检通过")
		quit(0)
