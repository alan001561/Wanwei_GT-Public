extends RefCounted

const Fixed := {
	"D16_17": [Vector3(-6144,-264,-4640),Vector3.RIGHT,Vector3.BACK],
	"D16_21": [Vector3(-7520,-276,-2048),Vector3.BACK,Vector3.RIGHT]
}
const Arch := [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
const Base := "res://districts/glass_deep/16_cloudwell/models/16_sleeve_"

static func read_mesh(id: String) -> Dictionary:
	var model: ArrayMesh = load(Base+id+".res")
	var result := {"floor":[],"arch":[],"inner":[],"material":true,"normals":true,"extent":true}
	var spec: Array = Fixed[id]
	for i in model.get_surface_count():
		var tag := model.surface_get_name(i)
		result.material = result.material and tag.get_slice("@",0)=="deep_slate_01"
		var a := model.surface_get_arrays(i)
		for j in a[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][j]+Vector3(-8192,-228,-4096)
			var d: Vector3 = p-spec[0]
			var back := -d.dot(spec[1])
			if back<0 or back>16:
				result.extent = false
			if tag.ends_with("@walk"):
				if a[Mesh.ARRAY_NORMAL][j].dot(Vector3.UP)<.99999 or p.y!=spec[0].y:
					result.normals = false
				if back==0 and not result.floor.has(p):
					result.floor.append(p)
				if back==16 and not result.inner.has(p):
					result.inner.append(p)
			elif back==0 and not result.arch.has(p):
				result.arch.append(p)
	return result

static func diagnose(id: String, section: Dictionary) -> String:
	var s: Array = Fixed[id]
	if not section.material:
		return id+" · 材质标识"
	if not section.normals:
		return id+" · 路面法线或坡度"
	if not section.extent:
		return id+" · 内侧长度"
	for key in ["floor","inner","arch"]:
		var profile := Arch if key=="arch" else [[-6,0],[-3,0],[0,0],[3,0],[6,0]]
		if section[key].size()!=profile.size():
			return id+" · "+key+" 轮廓点数"
		for pair in profile:
			var p: Vector3 = s[0]+s[2]*pair[0]+Vector3.UP*pair[1]
			if key=="inner":
				p -= s[1]*16
			var error := INF
			for v in section[key]:
				error = minf(error,p.distance_to(v))
			if error>.0004:
				return "%s · %s 偏移 %+d m，高 %d m，误差 %.3f 毫米"%[id,key,pair[0],pair[1],error*1000.0]
	return ""
