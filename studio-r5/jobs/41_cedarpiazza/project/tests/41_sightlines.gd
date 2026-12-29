extends RefCounted

# 同时核对实体物理面与当前档位网格。独立逐三角面查询不读取主镜头内部的 cast_motion 结果。
var tables: Dictionary={}
var samples:=0
var tightened:=0
var issues: Array[String]=[]
var checked_models:=0
var coverage: Array=[]
var nearest:=INF
var shortest:=""
var worst_release:=0.0
var release_cases:=0

func _visible_near(city, eye: Vector3, radius: float) -> Array:
	var result:=[]
	var local:=eye-Vector3(city.ORIGIN)
	for group in city.view.batches:
		if group.node==null or not group.node.visible:continue
		var mesh: ArrayMesh=city.view.library.objects[group.detail]
		var bounds:=mesh.get_aabb()
		for instance in group.frames:
			var frame: Transform3D=instance
			var world_box:=frame*bounds
			if not world_box.grow(radius).has_point(local):continue
			if not tables.has(group.detail):
				var bvh:=TriangleMesh.new()
				if not bvh.create_from_faces(mesh.get_faces()):
					issues.append("无法生成网格遮挡查询 "+group.detail)
					continue
				tables[group.detail]=bvh
			result.append([group.detail,tables[group.detail],frame.affine_inverse(),world_box])
	for node in [city.view.wheel,city.view.mill,city.view.food,city.view.bowl]+city.view.cords.values()+city.view.extra_food+city.view.crafts.nodes:
		if not node.visible:continue
		var frame: Transform3D=node.transform
		var world_box: AABB=frame*node.mesh.get_aabb()
		if not world_box.grow(radius).has_point(local):continue
		var ident: String=node.mesh.resource_name
		if not tables.has(ident):
			var bvh:=TriangleMesh.new()
			if not bvh.create_from_faces(node.mesh.get_faces()):issues.append("不能读取动态物 "+ident)
			tables[ident]=bvh
		result.append([ident,tables[ident],frame.affine_inverse(),world_box])
	checked_models+=result.size()
	return result

func _cast(models: Array, a: Vector3, b: Vector3) -> String:
	for row in models:
		var bound: AABB=row[3]
		if not bound.has_point(a) and bound.intersects_segment(a,b)==null:continue
		var t: Transform3D=row[2]
		var hit: Dictionary=row[1].intersect_segment(t*a,t*b)
		if not hit.is_empty():return row[0]
	return ""

func survey(game, title: String, detailed:=false) -> void:
	var pawn=game.pawn
	var city=game.city
	var lens: Camera3D=pawn.lens
	var old:=[pawn.yaw,pawn.pitch,pawn.zoom,pawn.camera_distance]
	var pos: Vector3=pawn.global_position
	var eye: Vector3=pos+Vector3.UP*pawn.EYE
	var local: Vector3=eye-city.ORIGIN
	var physics: PhysicsDirectSpaceState3D=pawn.get_world_3d().direct_space_state
	var query:=PhysicsRayQueryParameters3D.create(eye,eye,1,[pawn.get_rid()])
	query.hit_back_faces=true
	var r:=lens.near*tan(deg_to_rad(lens.fov*.5))
	var side:=r*maxf(16.0/9.0,lens.get_viewport().get_visible_rect().size.aspect())
	var models:=_visible_near(city,eye,5.66)
	var n:=16 if detailed else 8
	var angles: Array=[-.128,-.658,.338] if detailed else [-.128]
	var closest:=INF
	var longest:=0.0
	var clear_pose:=Vector3.ZERO
	var start:=samples
	var secure:=tightened
	var failed:=issues.size()
	for depth in ([3.157,5.32] if detailed else [3.157]):
		pawn.zoom=depth
		for pitch in angles:
			pawn.pitch=pitch
			for i in n:
				pawn.yaw=i*TAU/n
				# 先从完全伸展的位置快速掉头，再检验贴墙立刻收臂。
				pawn.camera_distance=depth+.1
				pawn.view_update(1.0/60.0)
				var dist: float=pawn.camera_distance
				var center:=lens.global_position
				var label:="%s 转角 %.1f° 俯仰 %.1f° 镜距 %.3f"%[title,rad_to_deg(pawn.yaw),rad_to_deg(pitch),dist]
				samples+=1
				closest=minf(closest,dist)
				if dist>longest:
					longest=dist
					clear_pose=Vector3(pawn.yaw,pitch,depth)
				if dist<depth-.12:tightened+=1
				if dist<nearest:
					nearest=dist
					shortest=label
				if dist<.16 or not center.is_finite() or absf((center-eye).length()-dist)>.003:
					issues.append(label+" 镜头变换越界")
				var rays:=[center]
				for u in [-side,0.,side]:
					for v in [-r,0.,r]:
						if u!=0 or v!=0:rays.append(center+lens.global_basis*Vector3(u,v,-lens.near))
				for j in rays.size():
					var to: Vector3=rays[j]
					query.to=to
					if not physics.intersect_ray(query).is_empty():
						issues.append(label+" 实体穿越，探针 %d"%j)
						break
					var hit:=_cast(models,local,to-city.ORIGIN)
					if hit!="":
						issues.append(label+" 网格遮挡 "+hit+" 探针 %d"%j)
						break
	# 从最短臂退到实测最开阔的姿态，既要限制单帧突跳，也要在一秒内恢复。
	var release_step:=0.0
	var release_gap: Variant=null
	if closest<1.86 and longest>2.97:
		release_cases+=1
		pawn.yaw=clear_pose.x
		pawn.pitch=clear_pose.y
		pawn.zoom=clear_pose.z
		pawn.camera_distance=closest
		for j in 60:
			var last: float=pawn.camera_distance
			pawn.view_update(1.0/60.0)
			if pawn.camera_distance<last-.001:
				issues.append(title+" 空旷处镜臂反复收缩")
				break
			release_step=maxf(release_step,pawn.camera_distance-last)
		worst_release=maxf(worst_release,release_step)
		release_gap=absf(longest-pawn.camera_distance)
		if release_step>.595 or release_gap>.012:issues.append(title+" 回弹速度或最终镜距异常")
	coverage.append({"point":title,"island":[pos.x,pos.y,pos.z],"tests":samples-start,"contracted":tightened-secure,
		"release_step_max":snappedf(release_step,.0001),"release_gap_1s":release_gap,
		"min":snappedf(closest,.0001),"max":snappedf(longest,.0001),"faults":issues.size()-failed,"models":models.size()})
	pawn.yaw=old[0]
	pawn.pitch=old[1]
	pawn.zoom=old[2]
	pawn.camera_distance=old[3]
	pawn.view_update(.0)
