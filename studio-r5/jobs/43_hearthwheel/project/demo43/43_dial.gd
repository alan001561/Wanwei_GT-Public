extends Control

## 保持画心留白，向标随镜头旋转，近处仅给一个动作。
const GOLD := Color("ffda93")
const PAPER := Color("fff4dc")
const TEAL := Color("a8efdb")
const INK := Color("13252b")
var face: Font
var summary := ""
var target := ""
var direction := 0.0
var action := ""
var cord := ""
var toast := ""
var pad := false
var finished := false
var fraction := -1.0
var response := 0.0
var touch := false
var origin := Vector2(148,719)
var vector := Vector2.ZERO

func touch_point(k: String) -> Vector2:
	match k:
		"act": return size-Vector2(131,136)
		"aim": return size-Vector2(253,93)
		"save": return size-Vector2(109,261)
		"cord": return size-Vector2(249,218)
		"map": return Vector2(size.x-85,174)
	return Vector2.ZERO

func _touch_ring(p: Vector2,r: float,caption: String) -> void:
	draw_circle(p,r,Color(INK,.69))
	draw_arc(p,r,0,TAU,44,GOLD,2,true)
	if not caption.is_empty():
		_text(p+Vector2(-r,8),caption,24,GOLD,HORIZONTAL_ALIGNMENT_CENTER,2*r)

func _text(pos: Vector2,text: String,size_px: int,tint: Color=PAPER,align:=HORIZONTAL_ALIGNMENT_LEFT,width:=-1.0) -> void:
	draw_string_outline(face,pos,text,align,width,size_px,6,INK)
	draw_string(face,pos,text,align,width,size_px,tint)

func _draw() -> void:
	if face==null:
		return
	var bounds := size
	var pad_x := maxf(34.0,bounds.x*.034)
	var base := Vector2(pad_x,58)
	draw_line(base+Vector2(0,-23),base+Vector2(0,36),GOLD,3,true)
	_text(base+Vector2(15,0),"千轮灶栈",30,GOLD)
	_text(base+Vector2(15,35),summary,22)
	if fraction>=0:
		draw_line(base+Vector2(16,51),base+Vector2(231,51),INK,7)
		draw_line(base+Vector2(16,51),base+Vector2(16+215*fraction,51),TEAL,4)
	var loc := Vector2(bounds.x-pad_x-34,62)
	draw_circle(loc,30,Color(INK,.83))
	draw_arc(loc,28,0,TAU,46,GOLD,1.5,true)
	var arrow := PackedVector2Array()
	for p in [Vector2(0,-21),Vector2(12,14),Vector2(0,8),Vector2(-12,14)]:
		arrow.append(loc+p.rotated(direction))
	draw_colored_polygon(arrow,TEAL)
	_text(loc+Vector2(-512,8),target,24,PAPER,HORIZONTAL_ALIGNMENT_RIGHT,465)
	var bottom := bounds.y-34
	if finished:
		_text(Vector2(0,bottom-73),"这一程到栈了",29,GOLD,HORIZONTAL_ALIGNMENT_CENTER,bounds.x)
		var choices := "A  继续走    B  结束旅程" if pad else "回车  继续走    Q  结束旅程"
		_text(Vector2(0,bottom-30),"点左侧继续走      点右侧结束旅程" if touch else choices,25,PAPER,HORIZONTAL_ALIGNMENT_CENTER,bounds.x)
	else:
		var hints := "左杆  行走    右杆  环顾    A  动手    X  朝向目标    视图键  行旅图    Y  存档" if pad else "WASD  行走     右拖  环顾     E  动手     R  朝向目标     M  行旅图     F5 / F9  存读     N / T  时雨     V  静音"
		if touch:
			_touch_ring(origin if not vector.is_zero_approx() else Vector2(152,bounds.y-141),87,"")
			draw_circle(origin+vector*83 if not vector.is_zero_approx() else Vector2(152,bounds.y-141),27,TEAL)
			for item in ["act","aim","save","map"]:
				_touch_ring(touch_point(item),56 if item=="act" else 46,{"act":"动手","aim":"朝向","save":"保存","map":"地图"}[item])
			if cord in ["停水","复闸"]:
				_touch_ring(touch_point("cord"),46,cord)
		else:
			_text(Vector2(pad_x,bottom),hints,19)
		if cord=="靠近朱环":
			_text(Vector2(0,bottom-62),"靠近工位旁的朱环可停水或复闸",22,GOLD,HORIZONTAL_ALIGNMENT_CENTER,bounds.x)
		elif not cord.is_empty() and not touch:
			var pull := ("左肩键" if pad else "F")+"  拉朱环"+cord
			_text(Vector2(0,bottom-62),pull,25,GOLD,HORIZONTAL_ALIGNMENT_CENTER,bounds.x)
		if not action.is_empty():
			var amount := 1.0+.075*sin(PI*response)
			var anchor := Vector2(bounds.x*.5,bottom-62)
			var w := face.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
			draw_circle(anchor+Vector2(-w*.5-18,-7),22*amount,Color(INK,.94))
			draw_arc(anchor+Vector2(-w*.5-18,-7),21*amount,0,TAU,44,GOLD,2,true)
			_text(anchor+Vector2(-w*.5-42,1),"手" if touch else ("A" if pad else "E"),23,GOLD,HORIZONTAL_ALIGNMENT_CENTER,48)
			_text(anchor+Vector2(-w*.5+19,1),action,25)
	if not toast.is_empty():
		_text(Vector2(0,bottom-132),toast,23,TEAL,HORIZONTAL_ALIGNMENT_CENTER,bounds.x)
