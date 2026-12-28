extends CharacterBody3D

## 输入按岛内米给出。横向以胶囊扫掠实体，脚下采承重铺面的同一三角剖分。
const RADIUS:=0.31
const HEIGHT:=1.72
var district
var motion_total:=0.0
var last_wall:=""
var locked:=false

func setup(d,point: Vector3) -> void:
	district=d
	name="25_行走碰撞体"
	collision_layer=4
	collision_mask=2
	var capsule:=CapsuleShape3D.new()
	capsule.radius=RADIUS
	capsule.height=HEIGHT
	var foot:=CollisionShape3D.new()
	foot.shape=capsule
	foot.position=Vector3.UP*(HEIGHT*.5+.012)
	add_child(foot)
	position=point
	district.set_focus(position)

func _take(delta: Vector3) -> bool:
	var dst:=position+delta
	var h: float=district.floor_height(dst)
	if not is_finite(h) or absf(h-position.y)>.40: return false
	dst.y=h
	if district.blocked(dst): return false
	# 半只脚掌伸出时提前停步，桥边和洞口不能跌进空层。
	if not is_finite(district.floor_height(dst+delta.normalized()*.18)): return false
	var contact:=move_and_collide(dst-position,true,.002)
	if contact:
		last_wall=contact.get_collider().name
		return false
	motion_total+=dst.distance_to(position)
	position=dst
	return true

func go(delta: Vector3,slide:=true) -> bool:
	if locked or not delta.is_finite(): return false
	delta.y=0
	var n:=maxi(1,ceili(delta.length()/.155))
	var step:=delta/n
	var did:=false
	for j in n:
		if _take(step):
			did=true
		elif slide and absf(step.x)>.0005 and _take(Vector3(step.x,0,0)):
			did=true
		elif slide and absf(step.z)>.0005 and _take(Vector3(0,0,step.z)):
			did=true
		else:
			break
	if did: district.set_focus(position)
	return did
