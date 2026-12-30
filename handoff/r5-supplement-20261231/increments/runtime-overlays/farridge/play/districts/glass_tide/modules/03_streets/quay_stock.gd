extends RefCounted
## 沿用原装卸区、碰撞和木桶。原铁桶仅提供尺寸，六个竹篓合并成一批。
const STOCK := {
	"Boulder":preload("wharf/Boulder.glb"),"Frond":preload("wharf/Frond.glb"),
	"Hoop":preload("wharf/Hoop.glb"),"Cask":preload("wharf/Cask.glb")
}
var models := {}

func _scatter(parent: Node3D,key: String,p: Vector3,angle: float,k: float) -> AABB:
	var mesh: Mesh = models[key]
	var node := MeshInstance3D.new()
	node.name = key
	node.mesh = mesh
	node.position = p
	node.rotation.y = angle
	node.scale = Vector3.ONE*k
	node.visibility_range_end = 48.0 if key.begins_with("Frond") else 125.0
	node.visibility_range_end_margin = 10
	parent.add_child(node)
	return node.transform*mesh.get_aabb()

func build(host: Node3D,network: Node3D) -> void:
	for packed: PackedScene in STOCK.values():
		var node := packed.instantiate()
		for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
			models[String(part.name)] = part.mesh
		node.free()
	var crates := [
		["Hoop0",-92.7,59.26,1.14],["Hoop0",-91.96,59.03,.98],["Cask0",-92.42,58.42,1.05],
		["Cask1",-85.43,68.54,1.13],["Hoop0",-86.33,68.72,1.2],["Hoop0",-85.76,69.37,1.07],
		["Hoop0",-94.31,69.32,.92],["Cask1",-93.5,69.48,1.03],["Hoop0",-93.95,68.68,1.09]
	]
	var baskets:=preload("fish_basket.gd").new()
	var serial:=0
	for row in crates:
		var origin := Vector3(row[1],1.25,row[2])
		var diameter: float = (.77 if row[0]=="Hoop0" else .88)*row[3]
		var bbox:AABB
		if row[0]=="Hoop0":
			var xform:=Transform3D(Basis(Vector3.UP,row[1]*1.7).scaled(Vector3.ONE*row[3]),origin)
			bbox=xform*models["Hoop0"].get_aabb()
			baskets.basket(origin,diameter*.486,bbox.size.y,serial)
			serial+=1
		else:
			bbox=_scatter(network,row[0],origin,row[1]*1.7,row[3])
		host.wall(network,"Cargo",bbox.get_center()-Vector3.UP*.05,Vector3(diameter,bbox.size.y+.14,diameter))
	var stock:=baskets.bake(network,"归船鱼篓",host._finish)
	stock.visibility_range_end=125.0
	stock.visibility_range_end_margin=10.0
	# 靠岸的石簇包住坡口，低处在水下，高处嵌入石坪。蕨根落在石缝。
	for s: float in [-1.,1.]:
		for j in 5:
			# 北侧石坪出口接渔网巷，路心 x≈−67.3。石簇沿坡脚
			# 西收，连同岩体、蕨根及碰撞一并留出整条巷的宽度。
			var x := (-76.95+j*1.58) if s<0 else (-73.8+j*1.77)
			var p := Vector3(x,1.04+.49*sin(j*.7),64+s*(7.32+.51*cos(j*1.8)))
			var box := _scatter(network,"Boulder%d"%posmod(j+int(s),6),p,j*.97+s*.43,1.39)
			if box.end.y>2.45:
				host.wall(network,"JettyRock",p,Vector3(1.76,2*(box.end.y-p.y),1.65))
			for i in 3:
				var base := Vector3(x+.48*(i-1),2.35,64+s*(7.28+.34*sin(i*j)))
				if base.x>=-72.0:
					_scatter(network,"Frond%d"%((i+j)%4),base,j+i*1.45,1.07+.26*cos(i+j))
