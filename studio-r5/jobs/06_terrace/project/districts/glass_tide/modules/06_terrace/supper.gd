extends "weave.gd"

## 茶寮留饭。坐席旁并排两副，不添加角色、交互结算或碰撞。
const Y := Vector3.UP
const JADE := Color("#437e71")
const CREAM := Color("#ffedc1")
const RIM := Color("#cc8237")
const WEAVE := Color("#ce9050")

func _point(p: Vector3, radii: Vector2, angle: float) -> Vector3:
	return p+Vector3(radii.x*cos(angle),0,radii.y*sin(angle))

func _turn(p: Vector3, profile: Array, palette: Array, stretch := 1.0) -> void:
	for j in 16:
		var a := j*TAU/16
		var b := (j+1)*TAU/16
		for k in profile.size()-1:
			var u: Vector2 = profile[k]
			var v: Vector2 = profile[k+1]
			var lower := Vector2(1,stretch)*u.x
			var upper := Vector2(1,stretch)*v.x
			var l := _point(p+Y*u.y,lower,a)
			var r := _point(p+Y*u.y,lower,b)
			var top := _point(p+Y*v.y,upper,a)
			if v.x==0:
				tri(l,r,top,palette[k])
			else:
				quad(l,r,_point(p+Y*v.y,upper,b),top,palette[k])

func _bowl(p: Vector3, glaze: Color, turn: float) -> void:
	_turn(p,[Vector2(0.071,0),Vector2(0.074,0.024),Vector2(0.117,0.047),
		Vector2(0.151,0.098),Vector2(0.168,0.16),Vector2(0.17,0.172),
		Vector2(0.156,0.171),Vector2(0.147,0.141),Vector2(0.095,0.181),Vector2(0,0.189)],
		[glaze.darkened(0.34),glaze,glaze,RIM,glaze,CREAM,glaze.lightened(0.38),CREAM,CREAM])
	for i in 9:
		var t := turn+i*2.4
		var r := 0.02+i*0.012
		var sprout := p+Vector3(cos(t)*r,0.194-r*0.23,sin(t)*r)
		var tip := sprout+Vector3(cos(t+1.8),0.22,sin(t+1.8))*0.045
		leaf(sprout,tip,0.015,Color("#8ba03a") if i%3 else RIM)
	# 一片笋尖和两片青叶从饭上探头。
	var root := p+Y*0.176
	rod(root,root+Vector3(0.029,0.113,-0.038),0.052,0.008,Color("#f6bd59"),8)
	for sign_x in [-1,1]:
		leaf(root,root+Vector3(sign_x*0.075,0.085,0.013),0.033,JADE)
		var chop := p+Vector3(0.205+0.026*sign_x,0.009,-0.175)
		rod(chop,chop+Vector3(0.026,0.001,0.34),0.005,0.009,WEAVE.darkened(0.27),5)

func prepare(c: Vector3) -> void:
	_turn(c,[Vector2(0.76,0),Vector2(0.79,0.024),Vector2(0.79,0.070),
		Vector2(0.767,0.072),Vector2(0.74,0.039),Vector2(0,0.039)],
		[WEAVE.darkened(0.3),WEAVE,CREAM,RIM,WEAVE.darkened(0.19)],0.49)
	for j in range(-8,9):
		var x := j*0.079
		var z := 0.339*sqrt(1.0-x*x/0.54)
		var a := c+Vector3(x,0.043,-z)
		var b := c+Vector3(x,0.043,z)
		rod(a,b,0.005,0.005,WEAVE.lightened(0.17),4)
	_bowl(c+Vector3(-0.32,0.049,-0.04),JADE,0.0)
	_bowl(c+Vector3(0.21,0.049,0.038),Color("#b45135"),0.84)
