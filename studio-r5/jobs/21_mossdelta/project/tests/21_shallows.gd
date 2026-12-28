extends SceneTree
const Land=preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
func _initialize() -> void:
	var land=Land.new()
	land.initialise()
	land.wet=true
	print("丰水季剖面，列从 X=-6 至 X=10，每列 1 米，数字以米计")
	for i in range(17,54):
		var line:="%3d " % (-i)
		for j in range(-6,11):
			var d:float=land.depth_at(j,-i)
			line+=("%4.2f "%d if d<=1.08 else " 深  ")
		print(line)
	quit()
