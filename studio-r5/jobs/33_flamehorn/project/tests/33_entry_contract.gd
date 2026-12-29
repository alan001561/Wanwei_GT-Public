extends RefCounted
## 主入口所引用的本区模块。只检查已经加载的数据，绝不实例化邻区或写入冻结坐标。
const Ground:=preload("res://districts/glass_deep/33_flamehorn/33_ground.gd")
const PORTS:={
	"set_focus":1,"set_night":1,"set_low_detail":1,"floor_height":1,"blocked":1,
	"anchors":0,"set_gate_open":2,"snapshot":0,"restore":1
}
const MOUTHS:={
	"D32_33":[Vector3(-2048,-252,8864),Vector3.LEFT,Vector3.BACK],
	"D33_34":[Vector3(2048,-288,8608),Vector3.RIGHT,Vector3.BACK],
	"D28_33":[Vector3(160,-288,6144),Vector3.FORWARD,Vector3.RIGHT]
}
const PROFILE:=[
	[-6,0],[-3,0],[0,0],[3,0],[6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7]
]

func matches_profile(points:PackedVector3Array,outward:Vector3,axis:Vector3) -> bool:
	var expected:={}
	for depth in [0,16]:
		for pt in PROFILE:
			expected[Vector3i(pt[0]*1000,pt[1]*1000,depth*1000)]=true
	var present:={}
	for p in points:
		var mm:=Vector3i(roundi(axis.dot(p)*1000.),roundi(p.y*1000.),roundi(-outward.dot(p)*1000.))
		if not expected.has(mm):return false
		present[mm]=true
	return present.size()==expected.size()

func run(host,m) -> void:
	var previous:int=host.errors.size()
	var methods:={}
	for method in m.get_method_list():
		if PORTS.has(method.name):methods[method.name]=method.args.size()
	for name in PORTS:
		host.check(m.has_method(name) and methods.get(name,-1)==PORTS[name],"入口接口缺失或参数数量不符 "+name)
	var cells:={}
	for ix in 16:
		for iz in 16:
			var sample:=Vector3(-2048.+ix*256.,-228.,6144.+iz*256.)
			var cell:=Ground.address(sample)
			host.check(Ground.contains(sample) and cell==Vector2i(56+ix,88+iz),"地址不符 "+str(sample))
			cells[cell]=true
	host.check(cells.size()==256 and Ground.contains(Vector3(-2048,-680,6144)) and Ground.contains(Vector3(2047.999,-96.001,10239.999)),"地址去重或下界")
	for outside in [Vector3(2048,-228,8192),Vector3(0,-228,10240),Vector3(0,-96,8192),Vector3(-2048.001,-228,8192),Vector3(0,-228,6143.999),Vector3(0,-680.001,8192)]:
		host.check(m.blocked(outside) and not is_finite(m.floor_height(outside)),"边界不应给出可站立面 "+str(outside))
	var gates:={}
	for item in m.anchors():
		if item.kind=="gate":gates[item.id]=item
	host.check(gates.size()==3,"三处接缝标记数")
	for id in MOUTHS:
		var center:Vector3=MOUTHS[id][0];var outward:Vector3=MOUTHS[id][1];var axis:Vector3=MOUTHS[id][2]
		var node=m.get_node_or_null(id)
		host.check(node is Marker3D and node.position==center and (-node.basis.z).is_equal_approx(outward),"冻结标记或朝向偏移 "+id)
		host.check(gates.has(id) and gates[id].position==center and gates[id].outward==outward,"出口坐标或朝向 "+id)
		var mesh:MeshInstance3D=m.terrain.route_meshes[id]
		var shape:ConcavePolygonShape3D=mesh.get_child(0).get_child(0).shape
		var vertices:PackedVector3Array=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		host.check(mesh.position==center and mesh.mesh.surface_get_material(0).resource_name=="deep_slate_01","口部网格中心或材质 "+id)
		host.check(vertices.size()==40 and matches_profile(vertices,outward,axis),"口部断面 "+id)
		host.check(shape.get_faces().size()==60 and matches_profile(shape.get_faces(),outward,axis),"碰撞断面 "+id)
		var altered:=vertices.duplicate()
		altered[0]+=Vector3.UP*.001
		host.check(not matches_profile(altered,outward,axis),"未检出一毫米错位 "+id)
		altered[0]=vertices[0]
		host.check(matches_profile(altered,outward,axis),"一毫米错位复原 "+id)
		var lip:=center-outward*.5
		host.check(m.blocked(lip) and m.place.gate_nodes[id].visible and not m.place.gate_collision[id].disabled,"初始门禁 "+id)
		m.set_gate_open(id,true)
		host.check(not m.blocked(lip) and not m.place.gate_nodes[id].visible and m.place.gate_collision[id].disabled,"开门后的内侧通行 "+id)
		m.set_gate_open(id,false)
		host.check(m.blocked(lip) and m.place.gate_nodes[id].visible and not m.place.gate_collision[id].disabled,"关门恢复 "+id)
	var saved:Dictionary=m.snapshot()
	for cheap in [true,false]:
		m.set_low_detail(cheap);m.set_night(1. if cheap else 0.)
		host.check(m.terrain.low==cheap and m.place.restricted==cheap and m.place.near_detail.visible!=cheap and m.dusk==(1. if cheap else 0.),"画质或昼夜切换")
		for y in [-230.,-243.]:
			var p:=Vector3(0,y,8076)
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.85,p-Vector3.UP*.85)
			var hit:Dictionary=m.get_world_3d().direct_space_state.intersect_ray(ray)
			host.check(not m.blocked(p) and absf(m.floor_height(p)-y)<.001 and hit.has("position") and absf(hit.position.y-y)<.002,"桥上下层脚点或射线 "+str(p))
	host.check(saved==m.snapshot(),"切换后修改了玩家进度")
	print("33_入口契约 接口=",methods.size()," 地址=",cells.size()," 冻结口=",gates.size()," 注入位置=本地顶点副本 偏移毫米=1 桥面及谷底射线=4 失败=",host.errors.size()-previous)
