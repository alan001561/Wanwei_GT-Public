extends SceneTree

const Demo := preload("res://demo/main.tscn")
const West := Vector3(-16384, 1.48, -1024)
const Bay := Vector3(-10240, 1.48, -215)
var errors := 0

func _initialize() -> void:
	call_deferred("audit")

func check(ok: bool, why: String) -> void:
	if not ok:
		errors += 1
		push_error(why)

func audit() -> void:
	var demo := Demo.instantiate()
	root.add_child(demo)
	await process_frame
	var place = demo.get_node("CeladonModule")
	var before := "before" in OS.get_cmdline_user_args()
	print("版本 ", Engine.get_version_info().string, "，用户目录 ", OS.get_user_data_dir().get_file())
	demo._snap_to_boat()
	print("旧 2 号机位 ", demo.player.camera.global_position, "，可航船体 ", demo.has_node("PilotBoat"))
	check(demo.has_node("PilotBoat") != before, "操舵船体预期不符")
	if not before:
		marine(place,demo.get_node("PilotBoat"))
	print("实地半开范围 ", place.C.x - 256, "…", place.C.x + 256)
	for eye in [West, Vector3(-15700,1.48,-1024), Bay, Vector3(-10240,3.32,-111)]:
		for low in [false,true]:
			place.set_low_detail(low)
			place.set_focus(eye)
			inventory(place, eye, low, before)
	print("海床 W0=",place.floor_height(West), " 背风接驳=",place.floor_height(Vector3(-15612,0,-1122)),
		" 果埠接驳=",place.floor_height(Vector3(-10246,0,-129)))
	print("地表碰撞 ",place._body.get_child_count(),"，挂点 ",place.anchors().size(),"，审计错误 ",errors)
	quit(1 if errors else 0)

func inventory(place: Node3D, eye: Vector3, low: bool, before: bool) -> void:
	var batches := 0
	var faces := 0
	var total := 0
	for obj in place.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = obj.mesh
		for i in mesh.get_surface_count():
			var tris := maxi(mesh.surface_get_array_index_len(i),mesh.surface_get_array_len(i))/3
			check(obj.get_active_material(i) is ShaderMaterial,"缺少自制材质 "+obj.name)
			total += tris
			if obj.is_visible_in_tree():
				faces += tris
				batches += 1
	print("眼位 ",eye," 低配 ",low," 节点可见面/批次 ",faces,"/",batches," 总面 ",total)
	if not before:
		check(faces < (11000 if eye.x < -15000 else 245000),"几何预算超限")
		check(batches <= (5 if eye.x < -15000 else 18),"可见表面批次超限")

func marine(place: Node3D, boat: Node3D) -> void:
	var shore = place.Shore
	var lace: MeshInstance3D = place.get_node("CeladonInlet/TidalLace")
	var verts: PackedVector3Array = lace.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var err := 0.0
	for p in verts:
		err = maxf(err,absf(shore.mm(p.x,p.z)*0.001-p.y))
	check(err<0.00001 and verts.size()>0,"潮线母网与地表高度不符")
	print("潮线母网顶点 ",verts.size(),"，最大偏差 %.6f 米"%err)
	var craft: MeshInstance3D = boat.get_node("CitrusTender")
	var hull: ConvexPolygonShape3D = boat.get_child(0).shape
	var aabb := craft.mesh.get_aabb()
	var max_dev := 0.0
	for p in hull.points:
		max_dev = maxf(max_dev,aabb.get_center().distance_to(p))
		check(aabb.grow(0.001).has_point(p),"碰撞凸包脱离船身")
	check(absf(aabb.position.y+0.46)<0.001 and max_dev>=3.05,"船底/船长")
	for node in boat.find_children("*","MeshInstance3D",true,false):
		check(node.get_active_material(0) is ShaderMaterial,"缺少船身材质")
		print("引航艇独立批次 ",node.name," ",node.mesh.surface_get_array_len(0)/3," 面，局部包围 ",node.mesh.get_aabb())
	for layer in ["Near1","Far1"]:
		var lamps: MeshInstance3D = place.get_node("Lights_W0_WC/"+layer)
		beacon(lamps)

func beacon(node: MeshInstance3D) -> void:
	var arrays := node.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bulbs := {}
	var extent := [0.0,0.0]
	for i in pts.size():
		var p := node.global_transform*pts[i]
		if absf(p.x+15808.0)>7.25 or p.y<9.0 or roundi(uv[i].x)==6: continue
		var cool := p.z<-1024.0
		var dz := absf(p.z+(1075.0 if cool else 973.0))
		if dz>7.25: continue
		extent[int(cool)] = maxf(extent[int(cool)],dz)
		if roundi(uv[i].x)!=10 or dz>1.73 or absf(p.x+15808.0)>1.73: continue
		check((colors[i].g>colors[i].r)==cool,"灯芯颜色颠倒")
		bulbs[("青" if cool else "橙")+("上" if p.y>13.2 else "下")] = true
	check(bulbs.size()==3 and bulbs.has("橙下") and bulbs.has("青上") and bulbs.has("青下"),"远近灯数不符")
	check(extent[0]>5.5 and extent[1]>4.6 and maxf(extent[0],extent[1])<7.215,"灯耳越出防护礁")
	print(node.name," 实体灯芯 ",bulbs.keys(),"，灯耳半宽（橙/青）",extent)
