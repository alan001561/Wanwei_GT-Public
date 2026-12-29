extends RefCounted
const Geo=preload("res://districts/glass_deep/41_cedarpiazza/41_ground.gd")
const SEAMS={
	"D36_41":[Vector3(-7712,-288,-10240),Vector3.FORWARD,Vector3.RIGHT],
	"D41_42":[Vector3(-6144,-300,-7456),Vector3.RIGHT,Vector3.BACK]
}
const ARCH=[[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
const ERR:=.0002
var tests:=0
var problems: Array[String]=[]
var counterexample:=""

func ok(value: bool, label: String) -> void:
	tests+=1
	if not value:problems.append(label)

func _scan(id: String, data: Dictionary, origin: Vector3) -> Array[String]:
	var want: Array=SEAMS[id]
	var issues: Array[String]=[]
	var c: Vector3=want[0]-origin
	if Geo.vec(data.center)!=c:issues.append(id+" 中心坐标")
	if Geo.vec(data.normal)!=want[1] or Geo.vec(data.tangent)!=want[2]:issues.append(id+" 剖面朝向")
	if data.material!="deep_slate_01":issues.append(id+" 材质")
	if Geo.vec(data.stop)!=c-want[1]*10.0:issues.append(id+" 独立端点")
	if data.profile.size()!=7 or data.pad.size()!=5:
		issues.append(id+" 端点数")
		return issues
	for i in 7:
		for axis in 2:
			if absf(data.profile[i][axis]-ARCH[i][axis])>ERR:issues.append("%s profile[%d][%d]"%[id,i,axis])
	for i in 5:
		var expected: Vector3=c+want[2]*(i-2)*3
		for j in 3:
			var err: float=data.pad[i][j]-expected[j]
			if absf(err)>ERR:issues.append("%s pad[%d].%s 偏差 %+.3f 米"%[id,i,"XYZ"[j],err])
	return issues

func audit(scene) -> void:
	var area=scene.city
	var start:=Vector3(-8192,-228,-8192)
	ok(area.position==Vector3.ZERO and area.global_transform==Transform3D.IDENTITY,"根节点重复偏移")
	ok(area.get_node("Spawn").position==start and scene.pawn.position==start,"出生点坐标")
	var dist:=start.distance_to(area.get_node("Return").position)
	ok(dist>=4 and dist<=12,"归程距离")
	for key in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		ok(area.has_method(key),key+" 未实现")
	for kind in ["Camera3D","WorldEnvironment","DirectionalLight3D","CanvasLayer","CharacterBody3D"]:
		ok(area.find_children("*",kind,true,false).is_empty(),"模块里有不该接管的 "+kind)
	for i in 32:
		for radius in [1.,2.,3.,4.]:
			var p: Vector3=start+Vector3(cos(i*TAU/32),0,sin(i*TAU/32))*radius
			ok(area.floor_height(p)==start.y and not area.blocked(p),"出生地不安全 "+str(p))
	for a in [Vector3(-6144,-300,-7456),Vector3(-8192,-228,-6144),Vector3(-10241,-200,-7660),Vector3(-8192,-96,-8192),Vector3(-8192,-681,-8192),Vector3(-7100,-212,-9159)]:
		ok(area.floor_height(a)==-INF and area.blocked(a),"半开边界或无地面 "+str(a))
	for id in SEAMS:
		var contract: Array=SEAMS[id]
		var c: Vector3=contract[0]
		var n: Vector3=contract[1]
		var t: Vector3=contract[2]
		var data: Dictionary=area.city.gates[id]
		var rows: Array=area.anchors().filter(func(row):return row.id==id)
		ok(rows.size()==1 and rows[0].kind=="gate" and rows[0].position==c and rows[0].outward==n and not rows[0].open,"接缝登记 "+id)
		ok(area.get_node(id) is Marker3D and area.get_node(id).position==c,id+" 边口标记")
		ok(_scan(id,data,start).is_empty(),id+" 冻结剖面")
		var mesh: ArrayMesh=area.view.library.read("seam_"+id)
		var arrays:=mesh.surface_get_arrays(0)
		var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		for v in verts:ok(v.dot(n)<=ERR and v.dot(n)>=-16.0-ERR,id+" 接应段越界")
		for pair in ARCH:
			for inward in [0,16]:
				var pos: Vector3=t*pair[0]+Vector3.UP*pair[1]-n*inward
				ok(verts.has(pos),id+" 拱端点与印模不符 "+str(pos))
		for offset in [-6,-3,0,3,6]:
			for inward in [0,16]:
				var found:=false
				for i in verts.size():
					if verts[i]==t*offset-n*inward and normals[i].dot(Vector3.UP)>.9999 and roundi(colors[i].a*32)==3:found=true
				ok(found,id+" 地坪朝向、基材或采样点 "+str(offset))
			for step in range(1,17):
				var p: Vector3=c+t*offset-n*step
				ok(absf(area.floor_height(p)-c.y)<ERR,id+" 坡度未归零 "+str(p))
		ok(area.blocked(c-3*n) and not area.blocked(c-10*n),id+" 缺省封口")
		area.set_gate_open(id,true)
		ok(not area.blocked(c-3*n) and not area.view.cords[id].visible and area.ground.gate_physics[id].disabled,id+" 宿主开口")
		area.set_gate_open(id,false)
		ok(area.blocked(c-3*n) and area.view.cords[id].visible and not area.ground.gate_physics[id].disabled,id+" 重新关闭")
		if id=="D41_42":
			var wrong:=data.duplicate(true)
			wrong.pad[2][1]+=0.001
			var finding:=_scan(id,wrong,start)
			counterexample=", ".join(finding)
			ok(finding.size()==1 and counterexample.contains("D41_42 pad[2].Y") and counterexample.contains("+0.001"),"一毫米反例未定位")
			wrong.pad[2][1]-=0.001
			ok(_scan(id,wrong,start).is_empty() and _scan(id,data,start).is_empty(),"反例恢复后仍然异常")
	print("接缝反例  ",counterexample,"  核对修复副本与原数据")
	print("入口和接缝  检查 ",tests,"  异常 ",problems.size())
