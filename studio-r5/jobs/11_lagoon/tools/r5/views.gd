extends RefCounted

# 岛内米制；用于无窗口穿线及总控真绘，禁止为前后版本另选机位。
const SHOTS := {
	"泊点原镜":[Vector3(-432,2.8,9962),Vector3(-425,1.4,9953)],
	"根弯原镜":[Vector3(-308,3,10095),Vector3(-298,1.3,10106)],
	"迎船":[Vector3(-385,2.32,9941.8),Vector3(-381,0.89,9949.7)],
	"编绳护舷":[Vector3(-384.48,1.52,9949.19),Vector3(-381.37,0.825,9949.207)],
	"船底":[Vector3(-421,-1.97,9944.8),Vector3(-422,0.18,9948)],
	"莲蕊潮尺":[Vector3(-300.56,2.58,10102.76),Vector3(-299.36,1.69,10101.12)],
	"低灯转弯":[Vector3(-333.01,2.85,10039.58),Vector3(-330.62,2.28,10041.5)],
	"侧下桩脚":[Vector3(-302.8,-3.6,10097),Vector3(-299,-7.0,10101)],
	"归蜜弯":[Vector3(-337.9,3.16,10117.84),Vector3(-341,1.48,10116.5)],
	"三碗合席":[Vector3(-485,3.55,10094.6),Vector3(-482,2.7,10098.4)]
}

var surfaces: Dictionary = {}

func build(bay: Node3D) -> void:
	for mesh: MeshInstance3D in bay.find_children("*","MeshInstance3D",true,false):
		if mesh.name in ["碎金灯影","叶沿与舷边水迹","浅海潟湖","淡水泉眼"]:
			continue
		var triangles := TriangleMesh.new()
		if triangles.create_from_faces(mesh.mesh.get_faces()):
			surfaces[mesh] = triangles

func trace(a: Vector3,b: Vector3,only := "") -> Dictionary:
	var best := {}
	var length := INF
	for mesh: MeshInstance3D in surfaces:
		if not mesh.is_visible_in_tree() or (only!="" and mesh.name!=only):
			continue
		var offset := mesh.global_position
		var hit: Dictionary = surfaces[mesh].intersect_segment(a-offset,b-offset)
		if not hit.is_empty():
			var p: Vector3 = hit.position+offset
			if a.distance_squared_to(p)<length:
				length = a.distance_squared_to(p)
				best = {"构件":mesh.name,"点":p,"距起点":sqrt(length),"距终点":p.distance_to(b)}
	return best
