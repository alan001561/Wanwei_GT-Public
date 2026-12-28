extends Node3D
## 店匾取自系统中文字族。短花丝逐片绕轴抛起，三分之一秒落尽。
const VAPOR = preload("20_vapor.gdshader")
const FONTS := ["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans SC","WenQuanYi Micro Hei"]
var font := SystemFont.new()
var signs := []
var petals := []
var blade: ArrayMesh
var vapor: MeshInstance3D
var steam := ShaderMaterial.new()
var low := false
var t := 0.0
var hot := false
var area

func setup(district) -> void:
	area = district
	font.font_names = PackedStringArray(FONTS)
	font.font_weight = 600
	for f in area.index.features+area.index.wayfinding:
		if not f.has("sign"):
			continue
		var label := Label3D.new()
		label.name = f.id+"_牌匾"
		label.font = font
		label.text = f.title
		label.font_size = 56
		label.pixel_size = f.get("width",.0066)
		label.outline_size = 5
		label.modulate = Color("ffe3a2")
		label.outline_modulate = Color("38212a")
		label.position = area.island(f.sign)
		label.rotation.y = -float(f.face)
		label.visibility_range_end = 69.0
		label.visibility_range_end_margin = 3.0
		label.shaded = false
		label.double_sided = false
		add_child(label)
		signs.append(label)
	_make_leaf()
	_make_steam()

func _make_leaf() -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-.042,0,0),Vector3(0,.008,.011),Vector3(.061,.018,0),
		Vector3(-.042,0,0),Vector3(.061,.018,0),Vector3(0,0,-.013)])
	var m := StandardMaterial3D.new()
	m.resource_name = "20_saffron_红丝"
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("ffc457")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade = ArrayMesh.new()
	blade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	blade.surface_set_material(0,m)

func _make_steam() -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for k in 5:
		var p := Vector3(sin(k*2.4),0,cos(k*2.4))*.189
		for j in 33:
			for s in 3:
				var i := v.size()
				v.append(p+Vector3(.01*s,.002*j,0))
				uv.append(Vector2(s*.5,j/32.0))
				c.append(Color((k+.5)*.183,0,0,1))
				if s>0 and j>0:
					ix.append_array(PackedInt32Array([i-4,i-3,i,i,i-1,i-4]))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	steam.shader = VAPOR
	mesh.surface_set_material(0,steam)
	vapor = MeshInstance3D.new()
	vapor.name = "20_saffron_初沸"
	vapor.mesh = mesh
	vapor.position = area.ORIGIN+Vector3(4.07,1.197,-14.505)
	vapor.extra_cull_margin = 2.0
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vapor)

func refresh(p: Vector3,lite: bool,served: bool) -> void:
	low = lite
	hot = served
	vapor.visible = p.distance_squared_to(vapor.position)<(289.0 if low else 1225.0)
	steam.set_shader_parameter("warm",1.0 if served else .15)
	for item in signs:
		item.visible = p.distance_squared_to(item.position)<(1024.0 if low else 5329.0)

func burst(p: Vector3) -> void:
	for i in (5 if low else 11):
		var ob := MeshInstance3D.new()
		ob.name = "20_saffron_花丝"+str(petals.size())
		ob.mesh = blade
		ob.position = p
		ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ob)
		var a := i*2.399+sin(t)
		var velocity := Vector3(cos(a)*.83,.81+(i%5)*.28,sin(a)*.86)
		petals.append([ob,p,velocity,t,.252+.024*(i%6)])

func _process(delta: float) -> void:
	t += delta
	for j in range(petals.size()-1,-1,-1):
		var f: Array = petals[j]
		var age: float = t-f[3]
		if age>f[4]:
			f[0].queue_free()
			petals.remove_at(j)
			continue
		f[0].position = f[1]+f[2]*age+Vector3.DOWN*5.83*age*age
		f[0].rotation = Vector3(age*9.0,j*.61+age*4.64,age*6.01)
		f[0].scale = Vector3.ONE*(1.0-smoothstep(.36,1.0,age/f[4]))
