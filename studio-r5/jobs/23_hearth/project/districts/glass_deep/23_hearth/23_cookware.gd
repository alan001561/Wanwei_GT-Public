extends Node3D

## 前灶剖面与 h23_craft.great_hearth 对齐。火候直接取账本，读档还原同一锅。
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Feast = preload("res://districts/glass_deep/23_hearth/23_banquet.gd")
const BRASS := 0xd6974e
const RIM := 0xf7ce7c
const JADE := 0x367477
const CREAM := 0xffe6c1
var recipes := []
var objects := {}
var glaze: ShaderMaterial
var broth: MeshInstance3D
var tray: MeshInstance3D
var coaster: MeshInstance3D
var ingredients := []
var bubbles := []
var bowls := []
var last_dish := -1
var elapsed := 0.0
var heat := 0.0

# 每层给出高度、半径、材质族和釉色。纹线刻在同一片网格中，圈与圈共边。
func _throw_clay(label: String, profile: Array, segments: int) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var paints := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(1, profile.size()):
		var from: Array = profile[i-1]
		var to: Array = profile[i]
		var tone: int = to[3]
		var paint := Vector2(tone >> 8, int(to[2])*256 + (tone & 255))
		var dy := float(to[0]) - float(from[0])
		var dr := float(to[1]) - float(from[1])
		var first := vertices.size()
		for j in range(segments+1):
			var angle := TAU * j / segments
			var radial := Vector3(cos(angle), 0, sin(angle))
			var n := (radial*dy - Vector3.UP*dr).normalized()
			for ring in [from, to]:
				vertices.append(radial*float(ring[1]) + Vector3.UP*float(ring[0]))
				normals.append(n)
				uvs.append(Vector2(angle * float(ring[1]), float(ring[0])))
				paints.append(paint)
			if j < segments:
				var start := first + 2*j
				if float(from[1]) > 0:
					indices.append_array(PackedInt32Array([start, start+2, start+1]))
				if float(to[1]) > 0:
					indices.append_array(PackedInt32Array([start+1, start+2, start+3]))
	a[Mesh.ARRAY_VERTEX] = vertices
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_TEX_UV2] = paints
	a[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	result.surface_set_material(0, glaze)
	result.resource_name = "23_hearth_" + label
	return result

func _mount(title: String, mesh: ArrayMesh = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = "H23_" + title
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visible = false
	add_child(part)
	return part

func setup(atlas: Dictionary, loaded: Dictionary, material: ShaderMaterial, pot: Vector3) -> void:
	glaze = material
	recipes = atlas.recipes
	objects = loaded
	position = pot
	broth = _mount("JadeSoup")
	for recipe in recipes:
		var c := int(recipe.tone)
		bowls.append(_throw_clay("stock_" + str(bowls.size()), [
			[-.031,.664],[-.025,.673,11,c],[-.018,.647,11,c],[-.016,.615,11,CREAM],
			[-.022,.576,11,c],[-.025,.31,11,c],[-.026,0,11,c]], 44))
	# 出锅停在灶圈上，端到席上换为薄釉托碟。托碟底面贴桌布，顶面与碗足同高。
	tray = _mount("HotPlate", _throw_clay("copper_plate", [
		[-.029,.699],[-.018,.72,4,BRASS],[.002,.711,4,RIM],[.012,.578,4,BRASS],
		[.012,.539,4,RIM],[.005,.49,4,JADE],[0,.40,4,BRASS],[0,0,4,BRASS]], 40))
	coaster = _mount("SupperPlate", _throw_clay("celadon_plate", [
		[-.012,.182],[-.003,.29,12,JADE],[.021,.352,12,JADE],[.025,.361,4,RIM],
		[.024,.342,12,CREAM],[.009,.28,12,CREAM],[.002,.216,12,JADE],[0,.194,12,CREAM],
		[0,0,12,CREAM]], 36))
	var foam := _throw_clay("boiling_ring", [[0,.035],[.002,.047,11,CREAM],[.008,.042,11,RIM],[.003,.032,11,CREAM],[0,.035,11,CREAM]], 10)
	for i in range(12):
		bubbles.append(_mount("Froth%d" % i, foam))
	for i in range(7):
		ingredients.append(_mount("Morsel%d" % i))

func _lay_food(dish: int) -> void:
	var foods: Array = recipes[dish].ingredients
	broth.mesh = bowls[dish]
	for j in range(ingredients.size()):
		var part: MeshInstance3D = ingredients[j]
		part.mesh = objects["obj_sample_" + str(int(foods[j % foods.size()]))]
		part.scale = Vector3.ONE * (.49 + .04 * (j % 3))
	last_dish = dish

func follow(s: Dictionary, seat_point: Vector3) -> void:
	tray.visible = s.phase == "ready"
	coaster.visible = s.phase == "feast"
	if coaster.visible:
		coaster.position = seat_point - position
	broth.visible = s.phase == "simmer"
	for item in ingredients + bubbles:
		item.visible = broth.visible
	visible = tray.visible or coaster.visible or broth.visible
	if broth.visible:
		if int(s.dish) != last_dish:
			_lay_food(int(s.dish))
		seethe(float(s.heat))
	else:
		elapsed = 0.0
		heat = 0.0

func seethe(seconds: float) -> void:
	elapsed = seconds
	heat = clampf(seconds / Feast.FIRE_TIME, 0.0, 1.0)
	var stir := seconds*(.48 + .55*heat)
	for j in range(ingredients.size()):
		var angle := 2.399963 * j + stir
		var radius := .145 + .054*j
		var roll := sin(stir*5.0+j)
		var item: MeshInstance3D = ingredients[j]
		item.position = Vector3(cos(angle)*radius, -.042 + .017*roll, sin(angle)*radius)
		item.rotation = Vector3(.23*roll,-angle, .16*cos(seconds*4.9 + j))
	for j in range(bubbles.size()):
		var cycle := fposmod(seconds*(3.1 + .21*(j % 3)) + j*.773, 1.0)
		var angle := 1.942*j + .34*stir
		var radius := .18+.068*(j%7)
		var item: MeshInstance3D = bubbles[j]
		item.position = Vector3(cos(angle)*radius,-.021+.009*sin(cycle*PI),sin(angle)*radius)
		item.scale = Vector3.ONE * (.015 + sin(cycle*PI)*(.46 + .98*heat))
		item.visible = heat > (j%4)*.17
