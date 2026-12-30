extends Node3D
const IDS := ["youtiao","hongshu","guokui","zongzi","lvdou","taohua","ciba","guihua",
	"tangyuan","hetao","xueli","tuanzi","tangou","tanghulu"]
const POSTS := [
	Vector3(-71,2.4,66.38),Vector3(-58,2.46,58.83),Vector3(-47,2.55,59.02),
	Vector3(-53,4.2,99),Vector3(-35,2.67,49.94),Vector3(-7,3.05,45.22),
	Vector3(17,3.78,39.48),Vector3(37,4.39,34.05),Vector3(-14,3.0,53),
	Vector3(-37,4.2,96.58),Vector3(-18,3.68,78),Vector3(-56,3.62,84.6),
	Vector3(-41,5.2,119.4),Vector3(-62,2.43,64.82)]
const FACING := [PI,.36,3.5,-PI/2,.36,3.37,3.37,3.37,-PI/2,PI,PI/2,-PI/2,0.,3.5]
var feet:Array[Vector3]=[]
func blocked(p:Vector3) -> bool:
	if absf(p.x)>85. or p.z<24. or p.z>124.:
		return false
	for i in feet.size():
		var diff:Vector3=p-feet[i]
		if absf(diff.y)>.96 or diff.length_squared()>1.55:
			continue
		var d:=diff.rotated(Vector3.UP,-FACING[i])
		if Vector2(d.x,d.z).length_squared()<.61**2:
			return true
		if absf(d.x)<.87 and d.z>0. and d.z<.58:
			return true
	return false


var game
func _model_origin(i:int) -> Vector3:
	var base:Vector3=feet[i]
	if not game.island or not game.island.has_method("get_module_by_id"):
		return base
	var street:Node=game.island.get_module_by_id("03")
	if street and street.has_method("actor_paving_lift"):
		var lift:float=street.actor_paving_lift(base)
		if is_finite(lift) and lift>0. and lift<=.03:
			return base+Vector3.UP*lift
	return base

