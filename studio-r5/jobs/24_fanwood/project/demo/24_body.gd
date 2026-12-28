extends CharacterBody3D
## 只作步行碰撞和相机标尺，无人物网格、材质或占位演员。
const Motion=preload("res://districts/glass_deep/24_fanwood/24_motion.gd")

func _init() -> void:
	name="24_步行标尺"
	collision_layer=0
	# 台阶在原三角面上精确取高，扫掠检测柱、檐、器物和边帘。
	collision_mask=2|4
	var shape:=CollisionShape3D.new()
	shape.name="24_身位净空"
	var capsule:=CapsuleShape3D.new()
	capsule.radius=Motion.BODY_WIDTH
	capsule.height=Motion.BODY_HEIGHT
	shape.shape=capsule
	shape.position.y=.907
	add_child(shape)
