extends RefCounted

# 单位米。模型已经在 Blender 内归底，旋转只绕竖轴。所有桌面共用 GLB 的网格和材质。
const TEA := preload("tableware/tea_set_01.glb")
const BLUE := preload("tableware/antique_ceramic_vase_01.glb")
const BOWL := preload("tableware/wooden_bowl_01.glb")
const PLATE := preload("tableware/carved_wooden_plate.glb")
const ONION := preload("tableware/yellow_onion.glb")
const BRASS := preload("tableware/brass_pot_01.glb")
const CLAY := preload("tableware/ceramic_pot.glb")
const SOUP := preload("tableware/osmanthus_rice.glb")
const BASKET := preload("tableware/bamboo_steamer.glb")
const SWEET := preload("tableware/hawthorn.glb")
const WEIGHTS := preload("tableware/weights.glb")
const REED := preload("tableware/reed.gdshader")
const BREAM := preload("tableware/tide_bream.glb")
const CONTACT := {SOUP:0.12,BASKET:0.22,PLATE:0.149,BOWL:0.16,BLUE:0.134,
	CLAY:0.30,BRASS:0.183,TEA:0.23,BREAM:0.22}

func _put(host: Node3D, asset: PackedScene, label: String, p: Vector3, yaw := 0.0) -> Node3D:
	var model := asset.instantiate() as Node3D
	model.name = label
	model.position = p
	model.rotation.y = yaw
	host.add_child(model)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 17.0
		part.visibility_range_end_margin = 1.0
		part.lod_bias = 0.8
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if asset == BRASS:
			# 旧铜保留金属贴图的变化，压低暗部全反射。
			var patina := part.get_active_material(0).duplicate() as BaseMaterial3D
			patina.metallic = 0.57
			part.material_override = patina
	if asset in CONTACT:
		var shadows: PackedVector3Array = host.get_meta("contacts")
		shadows.append(Vector3(p.x,p.z,CONTACT[asset]))
		host.set_meta("contacts",shadows)
	return model

static func _batch(host: Node3D, label: String, asset: PackedScene, pose: Array, tints: Array) -> void:
	var source := asset.instantiate()
	var part := source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = part.mesh
	group.use_colors = not tints.is_empty()
	group.instance_count = pose.size()
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = group
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 17.0
	instance.visibility_range_end_margin = 1.0
	for i in pose.size():
		var a: Vector4 = pose[i]
		group.set_instance_transform(i,Transform3D(Basis(Vector3.UP,a.w),Vector3(a.x,a.y,a.z))*part.transform)
		if group.use_colors:
			group.set_instance_color(i,tints[i])
	host.add_child(instance)
	source.free()

static func catch_tray(host: Node3D, p: Vector3, index: int) -> void:
	var tray := Node3D.new()
	tray.name = "冰鲜%d"%index
	tray.position = p
	host.add_child(tray)
	var angle := PI-0.028 if index==1 else 0.0
	var tones := [Color("ecffe2"),Color("ffd49a"),Color("bbe5ff")]
	_batch(tray,"当潮鲜鱼",BREAM,[Vector4(-0.067,0,-0.369,angle+0.08),
		Vector4(0.06,0,0,angle-0.07),Vector4(-0.08,0,0.365,angle+0.03)],
		[tones[index],tones[(index+1)%3],tones[(index+2)%3]])

func _group(host: Node3D, label: String, p: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = p+Vector3.UP*0.008
	node.set_meta("contacts",PackedVector3Array())
	host.add_child(node)
	return node

func _reed(top: Node3D, width: float, depth: float, edge: Color) -> void:
	var panel := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = REED
	mat.set_shader_parameter("half_size",Vector2(width,depth)*0.5)
	mat.set_shader_parameter("edge",edge)
	var shade: PackedVector3Array = top.get_meta("contacts")
	top.remove_meta("contacts")
	while shade.size()<5:
		shade.append(Vector3(9,9,0))
	mat.set_shader_parameter("shade",shade)
	var matting := BoxMesh.new()
	matting.size = Vector3(width,0.008,depth)
	matting.material = mat
	panel.name = "回菱竹席"
	panel.mesh = matting
	panel.position.y = -0.004
	panel.visibility_range_end = 17.0
	panel.visibility_range_end_margin = 1.0
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top.add_child(panel)

func _steam(detail: Node3D, p: Vector3) -> void:
	var plume := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.46,0.48)
	var mist := ShaderMaterial.new()
	mist.shader = preload("tableware/steam.gdshader")
	mist.set_shader_parameter("offset",p.x)
	quad.material = mist
	plume.mesh = quad
	plume.name = "竹屉热气"
	plume.position = p+Vector3.UP*0.457
	plume.visibility_range_end = 9.5
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	detail.add_child(plume,true)

func inn(host: Node3D, detail: Node3D) -> void:
	var pass_top := _group(host,"过菜台",Vector3(-2.98,1.04,-4.06))
	_put(pass_top,BRASS,"铜煲",Vector3(-1.01,0,0.03),0.25)
	var basket := _put(pass_top,BASKET,"竹屉",Vector3(-0.49,0,-0.03),0.3)
	_steam(detail,pass_top.position+basket.position)
	_put(pass_top,SOUP,"待送甲",Vector3(-0.05,0,0.08),-0.05)
	_put(pass_top,SOUP,"待送乙",Vector3(0.38,0,0.06),0.06)
	_put(_put(pass_top,PLATE,"雕花碟",Vector3(0.93,0,0.02),0.24),SWEET,"糖渍山楂",Vector3.ZERO)
	_reed(pass_top,2.42,0.56,Color("9a2d1f"))
	var meal := _group(host,"窗下双席",Vector3(2.83,0.88,-5.65))
	_put(meal,SOUP,"近席",Vector3(-0.26,0,0.28),-0.07)
	_put(meal,SOUP,"对席",Vector3(0.15,0,-0.29),PI-0.1)
	basket = _put(meal,BASKET,"莲叶蒸点",Vector3(0.61,0,0.04),-0.6)
	_steam(detail,meal.position+basket.position)
	_put(meal,BRASS,"糖浆煲",Vector3(-0.66,0,-0.24),-0.48)
	_put(_put(meal,PLATE,"果碟",Vector3(-0.04,0,0.01)),SWEET,"山楂",Vector3.ZERO)
	_reed(meal,1.88,0.96,Color("146060"))
	var tea := _group(host,"品茶席",Vector3(2.48,0.88,-8.48))
	_put(tea,TEA,"花瓷茶具",Vector3(-0.21,0,-0.03),-0.91)
	_put(tea,BLUE,"青花瓶",Vector3(0.56,0,-0.18),0.4)
	_put(_put(tea,PLATE,"点心盘",Vector3(0.27,0,0.19)),SWEET,"茶点",Vector3.ZERO)
	_reed(tea,1.53,0.76,Color("903421"))

func market(host: Node3D) -> void:
	var desk := _group(host,"分秤案",Vector3(3.39,0.86,-5.69))
	_put(desk,CLAY,"双耳腌缸",Vector3(0.97,0,-0.13),-0.17)
	_put(_put(desk,PLATE,"秤砣盘",Vector3(-0.96,0,0.19),-0.25),WEIGHTS,"铜砝码",Vector3.ZERO)
	_put(desk,BRASS,"卤汁铜罐",Vector3(-0.63,0,-0.23),0.59)
	var bowl := _put(desk,BOWL,"配菜钵",Vector3(0.35,0,0.19),0.42)
	_put(desk,BREAM,"待秤青鳞",Vector3(-0.15,0,0.09),0.16)
	_reed(desk,2.79,0.94,Color("1c4948"))
	# 逐粒由木碗内表面与洋葱底部的双向射线计算，位置 xyz 和旋角。
	var pose := [
		Vector4(0,0.019203,0,0),Vector4(0.077369,0.059114,-0.032711,1.744),
		Vector4(0.010356,0.050041,-0.083359,3.488),Vector4(-0.067013,0.037551,-0.050648,5.232),
		Vector4(-0.077369,0.041335,0.032711,6.976),Vector4(-0.010356,0.046103,0.083359,8.72),
		Vector4(0.067013,0.066375,0.050648,10.464)]
	_batch(bowl,"洋葱",ONION,pose,[])
