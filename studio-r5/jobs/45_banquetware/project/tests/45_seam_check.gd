extends RefCounted
## 参考值独立于制件器，诊断里始终指出接口号、字段、样点和坐标轴。
const PORTS := {
	"D44_45":[Vector3(6144,-312,-7712),Vector3.RIGHT,Vector3.BACK],
	"D40_45":[Vector3(7584,-264,-10240),Vector3.BACK,Vector3.RIGHT]
}
const OFFSETS := [-6.,-3.,0.,3.,6.]
const ARCH := [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
const TOL := .00018

static func compare(id: String, field: String, actual: Vector3, wanted: Vector3) -> String:
	for k in 3:
		var d := actual[k]-wanted[k]
		if absf(d)>TOL:
			return "%s %s.%s 偏差 %+.3f 毫米" % [id,field,["X","Y","Z"][k],d*1000.]
	return ""

static func survey(m) -> String:
	if m.yard.gates.size()!=2:
		return "接口总数"
	for id in PORTS:
		var g := {}
		for desc in m.yard.gates:
			if desc.id==id:
				g = desc
		if g.is_empty():
			return "缺少 " + id
		var c: Vector3 = PORTS[id][0]
		var inward: Vector3 = PORTS[id][1]
		var along: Vector3 = PORTS[id][2]
		for item in [["中心",m.get_node(id).position,c],["方向",m.get_node(id).basis.z,inward],
			["制件",m.HOME+m.art.vec(g.point),c],["终点",m.HOME+m.art.vec(g.terminal),c+inward*10]]:
			var err := compare(id,item[0],item[1],item[2])
			if err: return err
		if g.material!="deep_slate_01" or g.height!=7 or g.samples.size()!=5 or g.cut.size()!=7:
			return id + " 剖面规模或材质"
		var strip := "45_entry_road_000" if id=="D44_45" else "45_entry_road_001"
		var obj: MeshInstance3D = m.court.get_node(strip)
		var roof: MeshInstance3D = m.court.get_node("45_entry_vault_"+str(id))
		var arch_vertices: PackedVector3Array = roof.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var floor_vertices: PackedVector3Array = obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if obj.mesh.surface_get_material(0).resource_name!="deep_slate_01":
			return id+" 实际网格材质"
		for v in floor_vertices:
			var world: Vector3 = m.HOME+obj.transform*v
			if absf(world.y-c.y)>TOL or (world-c).dot(inward)<-TOL:
				return id+" 实际边面越界"
		for k in OFFSETS.size():
			var at: Vector3 = c+along*OFFSETS[k]
			var err := compare(id,"地坪[%d]"%k,m.HOME+m.art.vec(g.samples[k]),at)
			if err: return err
			for step in [0.,.5,4.,9.,10.,12.,16.]:
				var p: Vector3 = at+inward*step
				if absf(m.floor_height(p)-p.y)>TOL:
					return id + " 坡高偏移 " + str(k)
		for k in ARCH.size():
			var at: Vector3 = c+along*ARCH[k][0]+Vector3.UP*ARCH[k][1]
			var err := compare(id,"拱[%d]"%k,m.HOME+m.art.vec(g.cut[k]),at)
			if err: return err
			var found := false
			for p in arch_vertices:
				if (m.HOME+roof.transform*p).distance_to(at)<TOL:
					found = true
					break
			if not found:
				return id + " 拱网格缺端点 " + str(k)
	return ""
