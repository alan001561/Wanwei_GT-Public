extends MeshInstance3D
# 跟随行走范围的雨幕。每滴的位置以城内米为基准，转身不拖着雨走。
const Q=preload("41_quarters.gd")
const Geo=preload("41_ground.gd")
const HIGH:=746
const LOW:=238
var full:ArrayMesh
var small:ArrayMesh
var line:ShaderMaterial
var sheltered:=false
var falling:=false
var sample:=Vector3.INF
var cover:=""
var roofs:=PackedVector4Array()
var rooms:Dictionary

func _streaks(amount:int) -> ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=410953
	var xyz:=PackedVector3Array()
	var tex:=PackedVector2Array()
	var attributes:=PackedColorArray()
	for j in amount:
		var p:=Vector3(rng.randf()*18.,rng.randf()*11.,rng.randf()*18.)
		var values:=Color(rng.randf(),rng.randf(),rng.randf(),1.)
		for corner in [Vector2(-1,0),Vector2(-1,1),Vector2(1,1),Vector2(1,1),Vector2(1,0),Vector2(-1,0)]:
			xyz.append(p)
			tex.append(corner)
			attributes.append(values)
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=xyz
	data[Mesh.ARRAY_TEX_UV]=tex
	data[Mesh.ARRAY_COLOR]=attributes
	var result:=ArrayMesh.new()
	result.resource_name="41_Rain_"+str(amount)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	result.surface_set_material(0,line)
	return result

func setup(city) -> void:
	visible=false
	name="41_Rain"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line=ShaderMaterial.new()
	line.shader=preload("41_rain.gdshader")
	custom_aabb=AABB(Vector3(-11,-4,-11),Vector3(22,16,22))
	rooms=city.journey.rooms
	for room in rooms.values():
		roofs.append(Vector4(room.pos[0],room.pos[2],room.dims[0]*.5,room.dims[2]*.5))
	line.set_shader_parameter("roofs",roofs)
	small=_streaks(LOW)
	full=_streaks(HIGH)
	mesh=full

func shelter(p:Vector3) -> String:
	for id in rooms:
		if Q.protected_space(rooms[id],p):return id
	if p.y<-5.:
		if absf(p.x+38.)<6. and p.z>=-422. and p.z<=-254.:return "北桥底"
		if absf(p.z-45.)<6. and p.x>=252. and p.x<=440.:return "东桥底"
	if absf(p.x+4.777)<.95 and absf(p.z+13.)<2.:return "市摊"
	return ""

func update_sky(city,p:Vector3,on:bool) -> void:
	var q:Vector3=p-city.ORIGIN
	if falling!=on:
		falling=on
		city.view.library.stone.set_shader_parameter("shower",on)
	if not on:
		visible=false
		return
	if sample.distance_squared_to(q)>.04:
		cover=shelter(q)
		sheltered=cover!=""
		sample=q
	visible=not sheltered
	var required:=small if city.low_detail else full
	if mesh!=required:mesh=required
	position=p
	line.set_shader_parameter("focus",q)
