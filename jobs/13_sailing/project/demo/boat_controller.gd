extends Node3D

# 独立演示仅回放一段弯航。实机输入由总控负责。
var time := 0.0

func _ready() -> void:
    _sample()

func _process(delta: float) -> void:
    time += delta
    _sample()
    get_node("../SailingModule").set_boat_pose(position, rotation.y, 7.2)

func _sample() -> void:
    var angle := time * 0.18
    position = Vector3(-194 + 40 * cos(angle), 0, 64 - 40 * sin(angle))
    rotation.y = angle
