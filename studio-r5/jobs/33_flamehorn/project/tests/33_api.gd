extends SceneTree
func _initialize():
	for item in ClassDB.class_get_method_list("AnimationNodeBlendSpace1D",true):
		if item.name=="add_blend_point":print(item)
	for item in ClassDB.class_get_method_list("PhysicsDirectSpaceState3D",true):
		if item.name=="cast_motion":print(item)
	quit()
