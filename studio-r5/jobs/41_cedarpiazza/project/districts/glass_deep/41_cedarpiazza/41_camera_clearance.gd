# 物理臂之外，只对近处已显示的构件做镜头查询。树冠、挑檐和悬绳不会因此阻挡行走。
extends RefCounted

var _nearby: Array=[]
var _trees: Dictionary={}
var _origin:=Vector3.INF
var _focus:=Vector3.INF
var _low:=false
var _revision:=-1
var last_cover:=""

func _tree(model: ArrayMesh) -> TriangleMesh:
	var key:=model.get_instance_id()
	if not _trees.has(key):
		var bvh:=TriangleMesh.new()
		if not bvh.create_from_faces(model.get_faces()):return null
		_trees[key]=bvh
	return _trees[key]

func _gather(view, pos: Vector3) -> void:
	_origin=pos
	_focus=view.last_focus
	_low=view.economical
	_revision=view.crafts.revision
	_nearby.clear()
	var retained:={}
	for group in view.batches:
		if group.node==null or not group.node.visible:continue
		var mesh: ArrayMesh=view.library.objects[group.detail]
		var box:=mesh.get_aabb()
		for frame in group.frames:
			var transform: Transform3D=frame
			var bounds:=transform*box
			if not bounds.grow(8.5).has_point(pos):continue
			_nearby.append([bounds.grow(.09),transform,transform.affine_inverse(),mesh,null])
			retained[mesh.get_instance_id()]=true
	# 动态物按实时可见性与变换检验，关闭外口后绳架立即重新参与。
	for node in [view.wheel,view.mill,view.food,view.bowl]+view.cords.values()+view.extra_food+view.crafts.nodes:
		var mesh: ArrayMesh=node.mesh
		if node.position.distance_to(pos)>14.0:continue
		_nearby.append([null,null,null,mesh,node])
		retained[mesh.get_instance_id()]=true
	for id in _trees.keys():
		if not retained.has(id):_trees.erase(id)

func limit(view, eye: Vector3, offset: Vector3, lens_basis: Basis, camera: Camera3D, requested: float) -> float:
	if not eye.is_finite() or requested<=.174:return requested
	if _origin.distance_squared_to(eye)>4.0 or _low!=view.economical or _focus!=view.last_focus or _revision!=view.crafts.revision:
		_gather(view,eye)
	var direction:=offset.normalized()
	var aspect:=maxf(1.0,camera.get_viewport().get_visible_rect().size.aspect())
	var h:=camera.near*tan(deg_to_rad(camera.fov*.5))
	var w:=aspect*h
	var result:=requested
	last_cover=""
	for row in _nearby:
		var model: ArrayMesh=row[3]
		var bounds: AABB
		var frame: Transform3D
		var inverse: Transform3D
		if row[4]!=null:
			var node: MeshInstance3D=row[4]
			if not node.visible:continue
			frame=node.transform
			inverse=frame.affine_inverse()
			bounds=(frame*model.get_aabb()).grow(.075)
		else:
			bounds=row[0]
			frame=row[1]
			inverse=row[2]
		if not bounds.grow(w+.058).has_point(eye) and bounds.grow(w+.058).intersects_segment(eye,eye+direction*result)==null:continue
		var tree:=_tree(model)
		if tree==null:continue
		var from:=inverse*eye
		for j in 9:
			# 中轴、近裁面四角和四边中点。各次按当前最短臂重算。
			var aim:=eye+direction*result
			if j!=4:
				aim+=lens_basis.x*(j%3-1)*w+lens_basis.y*(floori(j/3.0)-1)*h-lens_basis.z*camera.near
			var hit:=tree.intersect_segment(from,inverse*aim)
			if hit.is_empty():continue
			var point: Vector3=frame*hit.position
			var distance: float=(point-eye).dot(direction)
			if distance<result:
				result=clampf(distance-.13,.174,result)
				last_cover=model.resource_name
	return result
