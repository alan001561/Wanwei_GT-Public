extends RefCounted

const L = preload("22_loft.gd")
const C = preload("22_craft.gd")
const R = preload("22_routes.gd")
var mist := ShaderMaterial.new()
var stream: MeshInstance3D
var communal: Array[Node3D] = []
var shimmer: Node3D
var drops: Array[Node3D] = []
var plinks: Array[Node3D] = []
var marks: Array[Node3D] = []
var cursor := 0
var old := Vector3.ZERO
var wet_left := 0
var group: Node3D
var afterglow: Node3D

func _init(parent: Node3D, stock: C, tray: Node3D, table: Node3D) -> void:
	mist.shader = preload("22_mist.gdshader")
	mist.resource_name = "22_热气"
	var strands := L.new()
	for j in 5:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/5)
		var u := radial.cross(Vector3.UP)
		for k in 8:
			var a := k/8.0
			var b := (k+1)/8.0
			var p := radial*(.073+.041*a)+Vector3.UP*a*.643
			var q := radial*(.073+.041*b)+Vector3.UP*b*.643
			var w := .049+.065*a
			var w2 := .049+.065*b
			var dye := Color(j/5.0,1,1)
			strands._v(p-u*w,radial,dye,Vector2(0,a))
			strands._v(p+u*w,radial,dye,Vector2(1,a))
			strands._v(q+u*w2,radial,dye,Vector2(1,b))
			strands._v(p-u*w,radial,dye,Vector2(0,a))
			strands._v(q+u*w2,radial,dye,Vector2(1,b))
			strands._v(q-u*w2,radial,dye,Vector2(0,b))
	stream = strands.place(tray,mist,"开笼汽",53,false)
	stream.position.y = .587
	for side in [-1,1]:
		for n in [-1,0,1]:
			var tea := strands.place(table,mist,"席汽"+str(communal.size()),44,false)
			tea.position = R.TABLE+Vector3.RIGHT*1.16*n+Vector3.UP*1.07+Vector3.BACK*.49*side
			tea.rotation.y = side+n
			tea.scale *= .69
			communal.append(tea)
	group = Node3D.new()
	group.name = "22_岩滴与船光"
	parent.add_child(group)
	stock.detail.append(group)
	var g := L.new()
	g.cable(Vector3.DOWN*.061,Vector3.UP*.053,.024,L.WET,6,true,.006)
	var ripples := L.new()
	ripples.ring(Vector3.ZERO,Vector3.UP,.26,.019,L.ORE,12)
	for i in 8:
		var pos := Vector3(16.81+i*4.14,-17.013,-4.94+sin(i*15.4)*7.0)
		var drop := g.place(group,stock.mat,"滴"+str(i),53,false)
		var ring := ripples.place(group,stock.mat,"涟"+str(i),58,false)
		ring.position = pos
		drops.append(drop)
		plinks.append(ring)
	var gleam := L.new()
	for side in [-1,1]:
		for i in 4:
			var start := Vector3(side*(2.62+.327*i),0,-.211*i)
			gleam.tri(start,start+Vector3(0,0,-2.61-i*.38),start+Vector3(side*.18,0,-1.56),L.GLOW,Vector3.UP)
	shimmer = gleam.place(group,stock.mat,"驳灯流影",128,false)
	var stain := L.new()
	for k in 9:
		var a := Vector3(.078*sin(k*TAU/9),0,.137*cos(k*TAU/9))
		var b := Vector3(.078*sin((k+1)*TAU/9),0,.137*cos((k+1)*TAU/9))
		stain.tri(Vector3.ZERO,a,b,L.DARK,Vector3.UP)
	for i in 12:
		var print_foot := stain.place(group,stock.mat,"湿靴"+str(i),24,false)
		print_foot.visible = false
		marks.append(print_foot)
	var glint := L.new()
	for i in 7:
		var v := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7)
		glint.tri(v*.19,v*.28+Vector3.UP*.076,v*.37,L.GLOW,Vector3.UP)
	afterglow = glint.place(group,stock.mat,"扣合火花",45,false)
	afterglow.visible = false

func burst(at: Vector3) -> void:
	afterglow.position = at
	afterglow.visible = true
	afterglow.scale = Vector3.ONE*.15

func tick(dt: float, t: float, feet: Vector3, hull: Vector3, hot: bool, low: bool) -> void:
	mist.set_shader_parameter("tide",t)
	stream.visible = hot and not low
	for m in communal:
		m.visible = not low
	if low:
		return
	if afterglow.visible:
		afterglow.position.y += dt*.94
		afterglow.scale += Vector3.ONE*dt*3.67
		if afterglow.scale.x>1.22:
			afterglow.visible = false
	for i in 8:
		var progress := fposmod(t+i*.483,2.58)
		var p: Vector3 = plinks[i].position
		drops[i].position = p+Vector3.UP*maxf(0.0,22.27-4.9*progress*progress)
		drops[i].visible = progress<2.13
		plinks[i].visible = progress>=2.13 and progress<2.46
		plinks[i].scale = Vector3.ONE*maxf(.05,(progress-2.13)*3.9)
	shimmer.position = Vector3(hull.x,-16.982,hull.z+6.81)
	shimmer.scale.z = .88+.26*sin(t*2.07)
	if feet.y< -11.92 and feet.y> -12.1 and feet.x<67 and feet.x>49 and absf(feet.z-20)<33:
		wet_left = 12
	if feet.distance_to(old)>.72:
		var dir := (feet-old).normalized()
		if wet_left>0 and absf(feet.y-old.y)<.028 and feet.y> -12.04 and feet.y< -11.96:
			var print_foot: Node3D = marks[cursor]
			print_foot.position = feet+dir.cross(Vector3.UP)*(.11 if cursor%2 else -.11)+Vector3.UP*.009
			print_foot.visible = true
			print_foot.scale = Vector3.ONE
			print_foot.rotation.y = atan2(dir.x,dir.z)
			cursor = (cursor+1)%marks.size()
			wet_left -= 1
		old = feet
	for mark in marks:
		if mark.visible:
			if mark.scale.x<.04:
				mark.visible = false
			else:
				mark.scale *= exp(-dt*.41)
