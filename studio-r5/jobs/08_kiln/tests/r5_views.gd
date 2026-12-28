extends RefCounted

# 岛心局部米制，门限和光照继承同一份演示场景。第三、第四组从不同距离看同一北缘。
const FOV := 53.0
const VIEWS := {
	"kiln":[Vector3(91,20.5,-85),Vector3(86,19.15,-103.7)],
	"slope":[Vector3(138,53.15,-44.7),Vector3(86,19.15,-103.7)],
	"ring":[Vector3(160,301,320),Vector3(0,16,0)],
	"crown":[Vector3(1,23.5,-70),Vector3(-7,43,-149)],
	"fork":[Vector3(3.4,17.2,-82.25),Vector3(17,15.1,-79)],
	"return":[Vector3(93.6,17.9,-90.25),Vector3(84,15.3,-76)],
	"flow":[Vector3(60.5,41.8,-120),Vector3(49.5,28.35,-142.1)],
	"meal":[Vector3(57.55,19.18,-64.8),Vector3(56,17.65,-61.25)]
}

static func pixel(p: Vector3,key: String) -> Vector2:
	var pair: Array = VIEWS[key]
	return project(p,pair[0],pair[1])

static func project(p: Vector3,eye: Vector3,aim: Vector3) -> Vector2:
	var frame := Basis.looking_at(aim-eye,Vector3.UP)
	var v := (p-eye)*frame
	if v.z>=-0.1: return Vector2.INF
	return Vector2(160,90)+Vector2(v.x,-v.y)*(-90.0/v.z)/tan(deg_to_rad(FOV*0.5))
