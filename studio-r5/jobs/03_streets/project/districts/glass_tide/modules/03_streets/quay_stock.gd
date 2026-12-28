extends RefCounted
## 装船的盐桶靠外，回收桶放在坡口；货物和可走通道分离。
const Art := preload("source_art.gd")
const STOCK := ["Boulder","Frond","Hoop","Cask"]
var models := {}
var batches := {}

func _scatter(key: String,p: Vector3,angle: float,k: float) -> AABB:
	var mesh: Mesh = models[key]
	var pose := Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*k),p)
	var bounds := pose*mesh.get_aabb()
	if key.begins_with("Cask") or key.begins_with("Hoop"):
		# 两只带箍木桶的模型原点不在底面。只垫平显示，原碰撞和取货径不变。
		pose.origin.y += p.y-bounds.position.y
	if not batches.has(key):
		batches[key]=[]
	batches[key].append(pose)
	return bounds

func _submit(host: Node3D,network: Node3D) -> void:
	# 仅并同一座栈桥上的同网格件，石与桶的独立碰撞、蕨叶的裁切材质均保留。
	for key: String in batches:
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=models[key]
		mm.instance_count=batches[key].size()
		var extent := AABB()
		for i in mm.instance_count:
			var pose: Transform3D=batches[key][i]
			mm.set_instance_transform(i,pose)
			var box := pose*mm.mesh.get_aabb()
			extent=box if i==0 else extent.merge(box)
		mm.custom_aabb=extent
		var part := MultiMeshInstance3D.new()
		part.name=key
		part.multimesh=mm
		var frond := key.begins_with("Frond")
		part.visibility_range_end=48. if frond else 125.
		part.visibility_range_end_margin=6. if frond else 10.
		if frond:
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			host._wharf_leaves.append(part)
		network.add_child(part)

func build(host: Node3D,network: Node3D) -> void:
	for label in STOCK:
		var node := Art.model("res://districts/glass_tide/modules/03_streets/wharf/"+label+".glb")
		if not node:
			push_error("装卸区模型缺失："+label)
			return
		for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
			models[String(part.name)] = part.mesh
		node.free()
	_layout(host,network)
	_submit(host,network)


func _layout(host: Node3D,network: Node3D) -> void:
	var crates := [
		["Hoop0",-92.7,59.26,1.14],["Hoop0",-91.96,59.03,.98],["Cask0",-92.42,58.42,1.05],
		["Cask1",-85.43,68.54,1.13],["Hoop0",-86.33,68.72,1.2],["Hoop0",-85.76,69.37,1.07],
		["Hoop0",-94.31,69.32,.92],["Cask1",-93.5,69.48,1.03],["Hoop0",-93.95,68.68,1.09]
	]
	for row in crates:
		var origin := Vector3(row[1],1.25,row[2])
		var bbox := _scatter(row[0],origin,row[1]*1.7,row[3])
		var diameter: float = (.77 if row[0]=="Hoop0" else .88)*row[3]
		host.wall(network,"Cargo",bbox.get_center()-Vector3.UP*.05,Vector3(diameter,bbox.size.y+.14,diameter))
	# 靠岸的石簇包住坡口，低处在水下，高处嵌入石坪。蕨根落在石缝。
	for s: float in [-1.,1.]:
		for j in 5:
			var x := -73.8+j*1.77
			var p := Vector3(x,1.04+.49*sin(j*.7),64+s*(7.32+.51*cos(j*1.8)))
			if s<0 and j==4:
				# 北堤最东一簇原本占了 NetLane 坡心（高出 30 cm）。
				# 岸石与原尺寸碰撞整体退往坪外，不挪街巷、标高或航道。
				p.x = -63.18
				p.z = 55.68
			var box := _scatter("Boulder%d"%posmod(j+int(s),6),p,j*.97+s*.43,1.39)
			if box.end.y>2.45:
				host.wall(network,"JettyRock",p,Vector3(1.76,2*(box.end.y-p.y),1.65))
			for i in 3:
				var base := Vector3(p.x+.48*(i-1),2.35,64+s*(7.28+.34*sin(i*j)))
				if base.x>=-72.0:
					_scatter("Frond%d"%((i+j)%4),base,j+i*1.45,1.07+.26*cos(i+j))
