extends SceneTree
const Library := preload("res://districts/glass_deep/33_flamehorn/33_library.gd")
const Valley := preload("res://districts/glass_deep/33_flamehorn/33_ground.gd")
const House := preload("res://districts/glass_deep/33_flamehorn/33_place.gd")
func _initialize():call_deferred("test")
func test():
	var parent:=Node3D.new();root.add_child(parent)
	var lib := Library.new();var field := Valley.new(lib,parent)
	var house:=House.new();parent.add_child(house);house.setup(lib,field)
	var p:=Vector3(0,-228,8192)
	house.focus(p,false);house.state(false,false,false,true)
	var count:=0
	for k in field.layout.routes:
		var last: Array=field.layout.routes[k][0]
		var prev:=Vector3(last[0],last[1],last[2]);var bad:=false
		for point in field.layout.routes[k]:
			var dest:=Vector3(point[0],point[1],point[2])
			for j in 24:
				var pt:=prev.lerp(dest,j/24.)
				if maxf(absf(pt.x),absf(pt.z-8192.))>2037.:continue
				pt.y=field.sample(pt.x,pt.z)
				if k=="north" and Valley.BRIDGE.has_point(Vector2(pt.x,pt.z)):pt.y=-230.
				if house.blocked(pt):
					if not bad:print("BLOCK ",k," ",pt);count+=1
					bad=true
				else:bad=false
			prev=dest
	print("33_PLACES ",house.anchors.size()," / ",house.tilt_y," / ",house.lid_y," 独立阻塞 ",count)
	parent.free();quit(0 if count==0 else 1)
