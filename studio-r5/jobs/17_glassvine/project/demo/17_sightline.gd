extends RefCounted

# 俯仰扫掠使用同一批母件的包围。近果与叶幕只占自身高度，不加整片不可见围墙。
var shapes:Array=[]
var last_piece:=""
var path_clip_count:=0
var garment_clearance:=.315

func _remember(mesh:MeshInstance3D,bowl:Node3D,label:String,body:bool) -> void:
	var local:Transform3D=bowl.global_transform.affine_inverse()*mesh.global_transform
	var aabb:AABB=local*mesh.get_aabb()
	shapes.append({"id":label,"node":mesh,"box":aabb,"body":body,
		"base":mesh.global_position.y,"pivot":aabb.get_center()})

func build(d) -> void:
	for i in 12:
		_remember(d.span.fruit[i],d.basin,"果串%02d"%(i+1),true)
		_remember(d.span.frames[i],d.basin,"藤架%02d"%(i+1),false)
		_remember(d.span.knots[i],d.basin,"绳结%02d"%(i+1),false)
	_remember(d.craft.banners,d.basin,"分杯旗",false)
	for i in d.craft.presses.size():
		var press:Node3D=d.craft.presses[i].piston.get_parent()
		for child in press.get_children():
			if child is MeshInstance3D and child.mesh.resource_name=="17_press":
				_remember(child,d.basin,"木榨%d"%i,false)

func updated_box(item:Dictionary) -> AABB:
	var hull:AABB=item.box
	hull.position.y+=item.node.global_position.y-item.base
	return hull

func allow_step(from:Vector3,to:Vector3) -> bool:
	if to.y< -3.2 or to.z> -9. or to.z< -58. or absf(to.x)<2.07 or absf(to.x)>3.5:return true
	if absf(to.x)<absf(from.x):return true
	for item in shapes:
		if not item.body or not item.node.visible or absf(to.z-item.pivot.z)>1.1:continue
		var box:=updated_box(item)
		var x:=clampf(to.x,box.position.x,box.end.x)-to.x
		var z:=clampf(to.z,box.position.z,box.end.z)-to.z
		if x*x+z*z<garment_clearance*garment_clearance:return false
	return true

func clip(start:Vector3,ray:Vector3,length17:float,radius:float) -> float:
	last_piece=""
	var reach2:=pow(length17+4.,2.)
	var dir:=ray.normalized()
	for item in shapes:
		if start.distance_squared_to(item.pivot)>reach2 or not item.node.visible:continue
		var box:=updated_box(item).grow(radius+.029)
		if box.has_point(start):continue
		var point=box.intersects_segment(start,start+dir*length17)
		if point!=null:
			var front:float=start.distance_to(point)-.021
			if front<length17:
				length17=maxf(.16,front)
				last_piece=item.id
	if not last_piece.is_empty():path_clip_count+=1
	return length17
