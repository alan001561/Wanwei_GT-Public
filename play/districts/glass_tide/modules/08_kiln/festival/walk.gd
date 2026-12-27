extends RefCounted

const CENTER := Vector3(10512,0,-10418)
const PATH := [
	Vector3(-16,14.82,124),Vector3(-16,15.04,119.5),
	Vector3(-22,17.8,107),Vector3(-24,20.3,92),Vector3(-19,23.4,78),
	Vector3(-9,26.5,68),Vector3(1,29.6,59),Vector3(7,33.1,48),
	Vector3(6,35.5,39),Vector3(1,37.5,33),Vector3(1,37.5,27)
]
const HALF := [2.8,2.45,2.45,2.45,2.45,2.45,2.45,2.45,2.75,4.6,4.6]
var left := PackedVector3Array()
var right := PackedVector3Array()
var faces := PackedVector3Array()
var barriers := PackedVector3Array()
var guards := []
var spine := PackedVector3Array(PATH)

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func _init() -> void:
	spine.append(Vector3(1,37.5,24.7))
	for i in spine.size():
		var p := spine[i]
		var a := flat(p-spine[maxi(i-1,0)]).normalized()
		var b := flat(spine[mini(i+1,spine.size()-1)]-p).normalized()
		var t := (a+b).normalized()
		var side := Vector3(-t.y,0,t.x)*float(HALF[mini(i,HALF.size()-1)])/maxf(t.dot(a),t.dot(b))
		# 桥口顺旧道横坡；把接缝吸附到岛内坐标实际可表示的精度。
		if i==0: side.y=side.x*0.042
		side.x=snappedf(side.x,1.0/1024)
		side.z=snappedf(side.z,1.0/1024)
		left.append(p-side)
		right.append(p+side)
		if i==0: continue
		for edge in [left,right]:
			if i>=2: _guard(edge[i-1],edge[i],1.12)
		for strip in [[left,spine],[spine,right]]:
			var u: Vector3 = strip[0][i-1]
			var v: Vector3 = strip[1][i-1]
			var w: Vector3 = strip[1][i]
			var s: Vector3 = strip[0][i]
			faces.append_array(PackedVector3Array([u,w,v,u,s,w]))
	_guard(left[-1],right[-1],0.87)

func _guard(a: Vector3,b: Vector3,h: float) -> void:
	guards.append([flat(a),flat(b)])
	var lift := Vector3.UP*h
	barriers.append_array(PackedVector3Array([a,b,b+lift,a,b+lift,a+lift]))

func height(p: Vector2) -> float:
	if p.x< -29 or p.x>12 or p.y<24 or p.y>124: return -INF
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		var ab := flat(b-a)
		var ac := flat(c-a)
		var v := p-flat(a)
		var d := ab.cross(ac)
		var s := v.cross(ac)/d
		var t := ab.cross(v)/d
		if minf(s,t)>=-0.0001 and s+t<=1.0001:
			return a.y+s*(b.y-a.y)+t*(c.y-a.y)
	return -INF

func fenced(p: Vector2) -> bool:
	if p.x< -30 or p.x>13 or p.y<24 or p.y>120: return false
	for pair in guards:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,pair[0],pair[1]))<0.115:
			return true
	return false
