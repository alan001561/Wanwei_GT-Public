extends RefCounted
## 使用独立冻结值，从实际碰撞三角形、渲染网格和 Marker3D 三处取证。
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const SEAMS:={
	"D36_37":[Vector3(-6144,-300,-11552),Vector3.LEFT,Vector3.BACK],
	"D37_38":[Vector3(-2048,-264,-12064),Vector3.RIGHT,Vector3.BACK],
	"D37_42":[Vector3(-4448,-312,-10240),Vector3.BACK,Vector3.RIGHT]}
const RIM:=[Vector2(-6,0), Vector2(-6,7), Vector2(-4,9), Vector2(0,10), Vector2(4,9), Vector2(6,7), Vector2(6,0)]
const EPS:=.00027
var land
var check_log:={}
var negative:=""
var repaired:=false
var sound:=false
var err:=""
var done:=0
var samples:=0
var actual:=PackedVector3Array()
var visual_index:={}

func _cache() -> void:
	var manifest:=Walk.data("layout")
	for i in 3:
		var label: String=["D36_37","D37_38","D37_42"][i]
		var found:=[]
		for item in manifest.objects:
			if str(item[0]).begins_with("way"+str(i)+"_"):
				found.append(item)
		found.sort_custom(func(a,b):return a[0]>b[0])
		var capture:=[]
		for level in 3:
			var vertices:=PackedVector3Array()
			for part in range(mini(2,found.size())):
				var row:Array=found[part]
				var mesh:ArrayMesh=land.fabric.get_form(row[0],level)
				var pos:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var center:=Walk.vec(row[1])
				for pt in pos:vertices.append(pt+center)
			capture.append(vertices)
		visual_index[label]=capture

func _has(vertices:PackedVector3Array,at:Vector3) -> bool:
	for p in vertices:
		if p.distance_squared_to(at)<=EPS*EPS:return true
	return false

func validate(id:String,faces:PackedVector3Array) -> String:
	var info:Array=SEAMS[id]
	var center:Vector3=info[0]-land.START
	var outward:Vector3=info[1]
	var side:Vector3=info[2]
	var marker:Marker3D=land.get_node(id)
	var j:Dictionary=land.district.joints[id]
	if marker.position!=info[0] or not (-marker.basis.z).is_equal_approx(outward):return id+" Marker3D 中心或朝向错误"
	if Walk.vec(j.out)!=outward or Walk.vec(j.center)!=center or Walk.vec(j.stop)!=center-outward*10:return id+" 本侧终点位置异常"
	if j.material!="deep_slate_01" or Walk.vec(j.normal)!=Vector3.UP:return id+" 地坪标识或法线异常"
	if j.profile.size()!=7 or j.sample.size()!=5:return id+" 剖面点数异常"
	# 三档实际渲染面端点和接应段内端，含顶拱。
	for n in RIM.size():
		var p:Vector3=center+side*RIM[n].x+Vector3.UP*RIM[n].y
		if Walk.vec(j.profile[n]).distance_to(p)>EPS:return id+" 轮廓登记偏差 "+str(n)
		for lod in 3:
			var vertices:PackedVector3Array=visual_index[id][lod]
			if not _has(vertices,p) or not _has(vertices,p-outward*16.0):
				return "%s 第%d档拱线端点 %d 断接"%[id,lod,n]
	# 对整个边界截面扫碰撞数据，即使重复顶点中只改动一个也要检出。
	for p in faces:
		var d:=p-center
		if absf(d.dot(outward))<=EPS and absf(d.dot(side))<6.001 and absf(d.y)>EPS:
			return "%s 地坪 偏移 %.3f 米 高差 %.3f 毫米"%[id,d.dot(side),d.y*1000.0]
	for i in 5:
		var offset:=float(i*3-6)
		var edge:=center+side*offset
		if Walk.vec(j.sample[i]).distance_to(edge)>EPS:return id+" 样点错位"
		if not _has(faces,edge):return id+" 碰撞剖面缺点 "+str(offset)
		for level in 3:
			if not _has(visual_index[id][level],edge):return id+" 瓦石剖面缺点 "+str(offset)
		for depth in [0,1,4,8,12,15,16]:
			var foot:Vector3=edge-outward*depth
			if absf(land.walk.height(foot)-center.y)>EPS:return id+" 末段路心并非水平"
			if land.walk.material(foot)!="deep_slate_01":return id+" 地坪材质未贯通"
			samples+=1
	for i in range(0,faces.size(),3):
		var v0:=faces[i]
		var v1:=faces[i+1]
		var v2:=faces[i+2]
		var v:Vector3=(v0+v1+v2)/3.0-center
		if absf(v.dot(side))<6.0 and absf(v.dot(outward))<16:
			var normal:Vector3=(v2-v0).cross(v1-v0).normalized()
			if normal.dot(Vector3.UP)<.99999:return id+" 接应段法线错误"
	return ""

func run(region) -> bool:
	land=region
	_cache()
	var node:StaticBody3D=land.get_node("37_Local/37_StoneAndWood")
	var shape:ConcavePolygonShape3D=node.get_child(0).shape
	actual=shape.get_faces()
	for id in SEAMS:
		err=validate(id,actual)
		if err!="":
			print("✘ ",err)
			return false
		done+=1
		check_log[id]={"contour":7,"floor":5,"depth_m":16,"end_lods":3,"ok":true}
	var mutated:=actual.duplicate()
	var needle:Vector3=SEAMS.D36_37[0]-land.START
	var at:=mutated.find(needle)
	if at<0:return false
	mutated[at]+=Vector3.UP*.001
	shape.set_faces(mutated)
	negative=validate("D36_37",shape.get_faces())
	shape.set_faces(actual)
	repaired=validate("D36_37",shape.get_faces())==""
	sound=negative.contains("D36_37") and negative.contains("高差") and repaired
	print("  接缝三档实网格与碰撞 ",done," 处，注入 +1 毫米 → ",negative,"，恢复 ",repaired)
	return done==3 and sound

func result() -> Dictionary:
	return {"seams":check_log,"samples_including_recheck":samples,"counterexample":negative,
		"restored":repaired,"ok":sound,"tolerance_m":EPS,"error":err}
