extends SceneTree

## 从可见网格只取地貌三角面，检测指定近水平射线。此处不使用角色、遮挡贴片或 GPU 深度图。
const Demo=preload("res://demo/38_guest.tscn")
const Land=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
var z
var shell:=TriangleMesh.new()
var entries:=[]
var problems:=[]
var vertical_tests:=0
var narrow:=[]
var camera_far:=0.
var page_tests:=0
var outside:=0

func _initialize():
	call_deferred("_begin")

func _scan(key:String,p:Vector3):
	for low in [true,false]:
		z.set_low_detail(low)
		z.set_focus(z.O+p)
		for cell in z.forms.pages:
			var a:=Vector2(256.*cell.x-16384.,256.*cell.y-4096.)
			var foot:=Vector2(p.x,p.z)
			if foot.distance_to(foot.clamp(a,a+Vector2.ONE*256.))<=camera_far:
				page_tests+=1
				if not z.forms.pages[cell].is_visible_in_tree():
					problems.append(key+" 地貌在镜头内卸载 "+str(cell))
	var eye:=p+Vector3.UP*1.5
	var missing:=[]
	var extended:=[]
	var nearest:=INF
	var farthest:=0.
	for slope in [-.09,0.,.09]:
		for j in 120:
			var angle:=TAU*j/120.
			var ray:=Vector3(cos(angle),slope,sin(angle)).normalized()
			var hit:Dictionary=shell.intersect_segment(eye,eye+ray*360.)
			if hit.is_empty():
				missing.append([j*3,slope])
				var far_hit:Dictionary=shell.intersect_segment(eye,eye+ray*1600.)
				if far_hit.is_empty():
					extended.append({"方位":j*3,"升降比":slope,"延长仍未命中":true})
					outside+=1
				else:
					extended.append({"方位":j*3,"升降比":slope,"远处米":eye.distance_to(far_hit.position),"命中点":str(far_hit.position)})
					if eye.distance_to(far_hit.position)>camera_far:
						outside+=1
				continue
			var length:float=eye.distance_to(hit.position)
			nearest=minf(nearest,length)
			farthest=maxf(farthest,length)
	var shots:={"名称":key,"谷口相对脚位":[p.x,p.y,p.z],"射线":360,"穿出数":missing.size(),
		"穿出方位度与升降比":missing,"延长追踪":extended,"最近命中米":nearest,"最远命中米":farthest}
	if not extended.is_empty():print("延长追踪 ",extended)
	print("断面 ",key,"　360 条，穿出 ",missing.size(),"　命中 %.3f 至 %.3f 米"%[nearest,farthest])
	entries.append(shots)

func _vertical():
	# 复查新增岩层是否侵入实走通道，三条横向采样线，检查高度七米。
	for i in z.land.paths.size():
		var route:PackedVector3Array=z.land.paths[i]
		for j in range(1,route.size()):
			var a:=route[j-1]
			var b:=route[j]
			if a.length()<47.:continue
			var dir:=(b-a).cross(Vector3.UP).normalized()
			for offset in [-1.5,0.,1.5]:
				for step in 4:
					var foot:Vector3=a.lerp(b,step*.25)+dir*offset
					var hit:=shell.intersect_segment(foot+Vector3.UP*.19,foot+Vector3.UP*7.)
					vertical_tests+=1
					if not hit.is_empty():
						narrow.append([Land.ROUTE_NAMES[i],j,str(foot),str(hit.position)])
	if not narrow.is_empty():
		problems.append("净空不足 "+str(narrow.size()))
	print("长路上方净空　",vertical_tests," 处，侵入 ",narrow.size(),"　",narrow.slice(0,4))

func _begin():
	var guest:=Demo.instantiate()
	guest.test_mode=true
	root.add_child(guest)
	z=guest.zone
	camera_far=guest.eye.far
	await physics_frame
	var vertices:=PackedVector3Array()
	for node in z.get_node("38_谷地").find_children("*","MeshInstance3D",true,false):
		if not str(node.name).begins_with("38_层理_"):continue
		vertices.append_array(node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	if not shell.create_from_faces(vertices):
		printerr("地貌网格建立失败")
		quit(2)
		return
	_scan("谷口",Vector3.ZERO)
	_scan("望桥",z.land.bridge_over)
	_scan("归途",Vector3(0,0,7))
	for i in 3:
		_scan("岔路%d"%i,Land.JUNCTIONS[i])
	for i in 6:
		var path:PackedVector3Array=z.land.paths[i]
		_scan(Land.ROUTE_NAMES[i],path[path.size()/2])
	_vertical()
	if outside>0:
		problems.append("超过镜头远裁面或延长仍未命中 "+str(outside))
	var report:={"说明":"三角面来自实际静态地貌，含各地形页，未计树、房屋、灯具和雾。每站眼高 1.5 米，方位从 +X 朝 +Z，间隔 3 度，升降比 -0.09、0、0.09。保留 360 米初筛穿出数，逐条延长至 1600 米，另计相机远裁面内未命中数。无屏幕取图。",
		"三角面":vertices.size()/3,"断面":entries,"净高样本":vertical_tests,"净高异常":narrow,"实际相机远裁米":camera_far,
		"高低档地貌页检查":page_tests,"镜头范围内未命中":outside,"失败":problems}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.38_isolated"))
	var file:=FileAccess.open("res://.38_isolated/38_last_horizon.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("地貌视线　",entries.size()*360," 个方位样本　镜头 ",camera_far," 米内未命中 ",outside,"　高低档地貌页检查 ",page_tests,"　异常 ",problems.size())
	guest.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems.is_empty() else 1)
