extends SceneTree

## 对实际可见网格另建只存在于测试内的射线层。捕捉“脚能走，但人穿进了岩面”。
const Module=preload("res://districts/glass_deep/42_inkreef/module.tscn")
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
var d
var checks:=0
var errors:=[]
var surfaces:={}
var samples:=0
var strays:=[]
var threshold:=.043
var n_parts:=0
var placed:=0
var deepest:=0.
var conflicts:=[]
var marks:=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition:bool,title:String) -> void:
	checks+=1
	if not condition:
		errors.append(title)
		printerr("失败　",title)
	else: print("通过　",title)

func _measure(a:Vector3,label:String,tolerance:=.043) -> void:
	var y:float=d.floor_height(a)
	var dist:=absf(y-a.y)
	deepest=maxf(deepest,dist)
	placed+=1
	if dist>tolerance:
		strays.append([label,str(a-L.S),dist])

func _contact() -> void:
	for item in d.layout.props:
		var key:String=item[0]
		var a:Vector3=item[1]
		var rot:=Basis(Vector3.UP,item[2]).scaled(Vector3.ONE*item[3])
		if key=="canopy":
			for s:int in [-1,1]:
				for f:int in [-1,1]: _measure(a+rot*Vector3(s*3.131,0,f*2.375),"亭柱")
		elif key=="arch":
			for s:int in [-1,1]: _measure(a+rot*Vector3(s*3.34,0,0),"券脚")
		elif key=="table":
			for s:int in [-1,1]:
				for f:int in [-1,1]: _measure(a+rot*Vector3(s*.911,0,f*.36),"案脚")
		elif key=="drying":
			for s:int in [-1,1]: _measure(a+rot*Vector3(s*1.329,0,0),"晾架")
		elif item[4]=="" and key!="bell" and a.y<L.S.y+.01: _measure(a,key)
		elif key=="bowl" and a.y>L.S.y+.4:
			var surface:float=d.palette.socket("table","dish").y
			if absf(a.y-L.S.y-surface)>.008: strays.append(["碗与桌面",str(a)])
	for point in d.decor.lamps:
		if absf(point.x-L.S.x)<48. and point.z>L.S.z-219.: continue
		_measure(point-Vector3.UP*d.palette.socket("lamp","wick").y*.86,"栈灯")
	if not strays.is_empty(): print("贴地明细　",strays.slice(0,35))
	check(strays.is_empty(),"主要器物、四柱、券脚、桌脚、晾架和沿线栈灯 %d 个落点，最大差 %.5f 米"%[placed,deepest])
	for f in [Vector3.ZERO,Vector3.FORWARD*4.,Vector3.LEFT*4.,Vector3.BACK*4.,Vector3.RIGHT*4.]:
		check(not d.blocked(L.S+f) and absf(d.floor_height(L.S+f)-L.S.y)<.001,"出生边缘 "+str(f))
	var blocked:=0
	for x in range(-12,13):
		for z in range(-12,13):
			var p:=Vector3(x/3.,0,z/3.)
			if p.length()<=4. and (d.blocked(L.S+p) or absf(d.floor_height(L.S+p)-L.S.y)>.003): blocked+=1
	for i in 21:
		for x in [-1.5,-.65,0.,.65,1.5]:
			if d.blocked(L.p(x,i*.35)): blocked+=1
	check(blocked==0 and L.R.distance_to(L.S)>=4. and L.R.distance_to(L.S)<=12.,"半径四米安全地坪与三米返回线，受阻 %d"%blocked)

func _rays() -> void:
	for rec in d.ground.road_samples:
		var a:Vector3=rec[0]
		var b:Vector3=rec[1]
		var v:=a.direction_to(b).cross(Vector3.UP)
		for lane:float in [-1.45,0.,1.45]:
			for h:float in [.5,1.52,1.86]:
				var offset:=v*lane+Vector3.UP*h
				_trace(a+offset,b+offset,rec[2])
	for r in d.layout.roads:
		if r.id not in ["wglass","eglass","bridge"]: continue
		for i in range(1,r.pts.size()-1):
			var a:Vector3=r.pts[i]
			_trace(a+Vector3.UP*.1,a+Vector3.UP*2.31,r.id+" 净高")
	if not conflicts.is_empty(): print("穿面明细　",JSON.stringify(conflicts.slice(0,140)))
	check(conflicts.is_empty(),"实物通行带射线 %d 条，穿面 %d 处"%[samples,conflicts.size()])

func _trace(a:Vector3,b:Vector3,id:String) -> void:
	var q:=PhysicsRayQueryParameters3D.create(a,b,32)
	q.hit_back_faces=true
	var result:Dictionary=d.get_world_3d().direct_space_state.intersect_ray(q)
	samples+=1
	if not result.is_empty(): conflicts.append([id,str(result.collider.name),str(result.position-L.S)])

func _register(node:Node3D) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mesh:Mesh=child.mesh
			n_parts+=1
			for i in mesh.get_surface_count():
				var mat:=mesh.surface_get_material(i)
				if mat==null or not mat is ShaderMaterial or mat.shader==null: marks.append(child.name)
			if child.name.contains("潮池_") or child.name.contains("潮霭") or child.name.contains("雨丝"): continue
			var faces:=mesh.get_faces()
			if faces.is_empty(): continue
			var xf:Transform3D=d.global_transform.affine_inverse()*child.global_transform
			if not xf.is_equal_approx(Transform3D.IDENTITY): faces=xf*faces
			var key:="检查"+str(child.name)
			var proxy:StaticBody3D=d.ground._wall(d,key,faces,32)
			surfaces[proxy.name]=faces.size()/3
		elif child is Node3D and not child is CollisionObject3D: _register(child)

func run() -> void:
	d=Module.instantiate()
	root.add_child(d)
	await physics_frame
	await physics_frame
	_contact()
	_register(d)
	check(n_parts>=17 and marks.is_empty(),"运行实物静态网格使用指定着色材质，网格数 %d"%n_parts)
	await physics_frame
	await physics_frame
	_rays()
	print("42 落点与穿面汇总　",JSON.stringify({"checks":checks,"errors":errors,"probes":samples,"grounded":placed,"faces":surfaces.size(),"contact_max_m":deepest}))
	d.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
