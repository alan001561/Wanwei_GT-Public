extends Node3D

const TRACE := preload("res://districts/glass_deep/36_slatequay/36_trace.gdshader")
const AIR := preload("res://districts/glass_deep/36_slatequay/36_air.gdshader")
var area
var spots: Array = []
var clouds: Array = []
var fall: MultiMeshInstance3D
var rain_mat: ShaderMaterial
var elapsed:=0.0
var current_shelter:=false
var center:=Vector3.ZERO
var _last_check:=Vector3(999,999,999)
var _impression:=0

func install(owner) -> void:
	area=owner
	for i in range(20):
		var m:=ShaderMaterial.new()
		m.shader=AIR
		m.resource_name="36_笼汽"
		m.set_shader_parameter("phase",i*.579)
		var vapor:=MeshInstance3D.new()
		vapor.name="36_蒸汽_%02d"%i
		var q:=QuadMesh.new()
		q.size=Vector2(1.13,1.3)
		q.material=m
		vapor.mesh=q
		vapor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(vapor)
		clouds.append([vapor,m])
	_rain()

func _rain() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=3636038
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.instance_count=886
	var ribbon:=QuadMesh.new()
	ribbon.size=Vector2(.018,.326)
	rain_mat=ShaderMaterial.new()
	rain_mat.shader=AIR
	rain_mat.resource_name="36_斜雨"
	rain_mat.set_shader_parameter("effect",1)
	ribbon.material=rain_mat
	batch.mesh=ribbon
	for j in range(batch.instance_count):
		var pos:=Vector3(rng.randf_range(-10,10),-2.48,rng.randf_range(-10,10))
		var basis:=Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.BACK,.094)
		batch.set_instance_transform(j,Transform3D(basis,pos))
		batch.set_instance_custom_data(j,Color(rng.randf(),rng.randf(),rng.randf(),1))
	batch.custom_aabb=AABB(Vector3(-11,-3,-11),Vector3(22,15,22))
	fall=MultiMeshInstance3D.new()
	fall.name="36_洞雨"
	fall.multimesh=batch
	fall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)

func _print_mesh(q: Vector3, angle: float, splash: bool) -> ArrayMesh:
	# 小片逐点投到脚下同一层，只连接连续三角。阶鼻、路沿和水膜边缘都裁去越界部分。
	var cols:=8 if splash else 6
	var rows:=8 if splash else 12
	var spread:=Vector2(.74,.74) if splash else Vector2(.174,.336)
	var points:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var valid:=PackedByteArray()
	var indices:=PackedInt32Array()
	for z in range(rows+1):
		for x in range(cols+1):
			var st:=Vector2(float(x)/cols,float(z)/rows)
			var at:=(st-Vector2.ONE*.5)*spread
			var step:=Vector3(at.x,0,at.y).rotated(Vector3.UP,angle)
			var y: float=area.film_at(q+step) if splash else area.ground.sample(q+step)
			var accepted:=is_finite(y) and absf(y-q.y)<.063
			if accepted:step.y=y-q.y
			valid.append(int(accepted))
			points.append(step)
			uvs.append(st)
			if x==0 or z==0:continue
			var end:=points.size()-1
			var first:=end-cols-2
			if valid[first] and valid[end]:
				if valid[first+1]:indices.append_array(PackedInt32Array([first,first+1,end]))
				if valid[end-1]:indices.append_array(PackedInt32Array([first,end,end-1]))
	if indices.is_empty():return null
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_TEX_UV]=uvs
	data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _mark(q: Vector3, side: int,damp: float,angle: float,splash: bool) -> void:
	var mesh:=_print_mesh(q,angle,splash)
	if mesh==null:return
	var k:=MeshInstance3D.new()
	k.name="36_鞋底水影" if not splash else "36_踏水环"
	var mat:=ShaderMaterial.new()
	mat.shader=TRACE
	mat.resource_name=k.name
	mat.set_shader_parameter("side",float(side))
	mat.set_shader_parameter("freshness",damp)
	mat.set_shader_parameter("splash",splash)
	mat.set_shader_parameter("mark_seed",fmod(.61803*_impression,1.))
	mesh.surface_set_material(0,mat)
	k.mesh=mesh
	k.position=q+Vector3.UP*(.010 if not splash else .007)
	k.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(k)
	spots.append([k,mat,.33 if splash else 4.3+3.7*damp,0.0,damp])
	if spots.size()>52:
		var old: Array=spots.pop_front()
		old[0].queue_free()

func on_foot(p: Vector3,side: int,kind: String,damp: float,angle: float) -> void:
	if damp<=.08:
		return
	var local: Vector3=p-area.BASE
	_impression+=1
	_mark(local,side,damp,angle,false)
	if area.film_at(local)!=-INF and kind!="屋内" and kind!="木廊":
		_mark(local,side,damp,angle,true)

func weather_focus(p: Vector3) -> void:
	center=p
	if _last_check.distance_squared_to(p)<.227:
		return
	_last_check=p
	var info:={"ask":true}
	area.ground.sample(p,info)
	var kind: String=info.get("kind","")
	current_shelter=kind in ["屋内","接应"] or (kind=="木廊" and p.z < -28.6) or (kind=="桥下" and absf(p.z+24.)<3.78)
	fall.position=Vector3(roundf(p.x),p.y,roundf(p.z))

func dry(delta: float) -> void:
	for i in range(spots.size()-1,-1,-1):
		var row: Array=spots[i]
		row[3]+=delta
		var t: float=1.-row[3]/row[2]
		if t<=0.0:
			row[0].queue_free()
			spots.remove_at(i)
		else:
			row[1].set_shader_parameter("freshness",t*row[4])

func _process(delta: float) -> void:
	elapsed+=delta
	dry(delta)
	var fog: float=1.0 if area.stage==2 else (.58 if area.stage>=3 else .18)
	var src: Vector3=area.ground.v(area.layout.special.lid)
	var cam:=get_viewport().get_camera_3d()
	for i in range(clouds.size()):
		var k: MeshInstance3D=clouds[i][0]
		var soup:=i>=10
		var table: Vector3=src
		if soup:
			var served: int=(i-10)/2
			if area.stage<(5 if served==4 else 4) or (served<4 and not area.view.moving["上菜%d"%served].visible):
				k.visible=false
				continue
			if served==4:table=area.ground.v(area.layout.special.home_meal)
			else:table=area.ground.v(area.layout.special.meal)+Vector3((served-1.5)*.405,0,(-.094 if served%2 else .094))
			table.y+=.11
		k.visible=center.distance_squared_to(table)<(260. if soup else 3900.) and (not area.low_detail or i%2==0)
		if not k.visible:continue
		var phase:=fmod(elapsed*.548+i*.11,1.)
		var w:=float(i)*2.4
		var r: float=.33 if area.stage==2 else .14
		var lift:=.313 if soup else 1.
		k.position=table+Vector3(cos(w)*r+.203*sin(phase*4.+i),.064+phase*1.216,sin(w)*r)*lift
		k.scale=Vector3.ONE*(.29+.63*phase)*lift
		if cam!=null:
			k.global_basis=cam.global_basis.scaled(k.scale)
		clouds[i][1].set_shader_parameter("strength",sin(PI*phase)*fog)
	fall.visible=area.rain>.034 and not current_shelter
	if fall.visible:
		rain_mat.set_shader_parameter("strength",area.rain)
		fall.multimesh.visible_instance_count=int(lerpf(52,315 if area.low_detail else 886,area.rain))
