extends RefCounted

## 结构复测和总控排期拍摄共用机位。所有向量均在岛内，不叠加宿主偏移。
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Demo = preload("res://demo/23_visit.gd")

static func frames(atlas: Dictionary) -> Array:
	var result := []
	for row in atlas.views:
		if row[0] == "arrival":
			var aim := Demo.START+Vector3.UP*1.62
			var start := aim+Vector3(0,sin(Demo.OPEN_PITCH),cos(Demo.OPEN_PITCH))*4.82
			result.append([row[0],row[1],start,aim])
		else:
			result.append([row[0], row[1], Walk.vec(row[2]), Walk.vec(row[3])])
	result.append(["pot", "前灶沸汤",Vector3(-31.4,-195.46,-103.05),Vector3(-32,-196.61,-105.08)])
	result.append(["trade", "印与砧",Vector3(-60.72,-215.51,21.05),Vector3(-61,-216.55,18.63)])
	result.append(["home", "接引台留灯",Vector3(-31,-225.6,118),Vector3(-31,-225.2,126.8)])
	var center := Vector3(-32,-196.38,-103.6)
	result.append(["lip","灶沿最短镜距",center+Vector3(0,sin(-.42),-cos(-.42))*.609,center])
	return result

static func apply(visit, shot: Array, low: bool, night: float) -> void:
	visit.region.set_focus(shot[2])
	visit.region.set_low_detail(low)
	visit.region.set_night(night)
	visit._lighting()
	visit.cam.position = shot[2]
	visit.cam.look_at(shot[3], Vector3.UP)

static func stage(visit, code: String) -> bool:
	# 只通过演示实际交互创建需要出镜的食物、灯和器具状态。
	var r = visit.region
	r.new_visit()
	visit.p = visit.START
	visit._set_pose()
	if code == "trade":
		var foot := Walk.vec(r.by_id["23_hearth_story_03"].position)
		r.set_focus(foot)
		r.interact(foot)
		r.advance(.39)
		return r.snapshot().stories == 8
	if code in ["pot", "contact", "home", "hall"]:
		if code == "home":
			for i in range(8):
				r.interact(Walk.vec(r.by_id["23_hearth_crop_"+str(i)].position))
		else:
			r.interact(Walk.vec(r.by_id["23_hearth_crop_0"].position))
		for dish in range(8 if code == "home" else 1):
			r.select_dish(dish)
			r.interact(Walk.vec(r.meal_at.position))
			if code == "pot":
				r.advance(2.18)
				return r.gallery.cookware.broth.visible
			r.advance(3.4)
			visit.p = Walk.vec(r.atlas.seats[15].approach)
			r.interact(visit.p)
			visit._set_pose()
			r.advance(.65)
			if r.snapshot().phase != "feast" or visit.seat != 15:
				return false
			if code == "home":
				r.pack_leftovers()
				visit._set_pose()
				r.interact(Walk.vec(r.by_id["23_hearth_share"].position))
		if code == "home":
			visit.p = visit.RETURN
			visit._set_pose()
			return r.snapshot().shared == 255
	return true
