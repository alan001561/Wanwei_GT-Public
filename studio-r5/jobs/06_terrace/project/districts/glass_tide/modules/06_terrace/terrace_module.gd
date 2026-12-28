extends Node3D
class_name TerraceModule06

const Batch = preload("weave.gd")
const CENTER := Vector3(-9472, 0, -10240)
const UP := Vector3.UP
const SAGE := Color("#79995d")
const ROCK := Color("#71837b")
const WOOD := Color("#834930")
const GOLD := Color("#efb554")
const ROOT := "res://districts/glass_tide/modules/06_terrace/data/"
var land := Node3D.new()
var steps := Batch.new()
var details := Batch.new()
var leaves := Batch.new()
var canopy := Batch.new()
var upper_leaves: MeshInstance3D
var forms := Batch.new()
var water := Batch.new()
var lit := Batch.new()
var fog := Batch.new()
var routes: Array = []
var streams: Array = []
var marks: Array = []
var recovery: Array = []
var fields: Array = []
var barriers: Array[AABB] = []
var gate: Node3D
const SILL := Vector3(-103,38.68,-119)
const AXLE := Vector3(-0.55,0,0.835)
var open := false
var lamps: Array[OmniLight3D] = []
var sparse: MeshInstance3D
var meal: MeshInstance3D
var supper_at := Vector3.ZERO
var glow: StandardMaterial3D
var veil: ShaderMaterial
var current: ShaderMaterial
var leaf_mat: ShaderMaterial
var paints: Array[ShaderMaterial] = []
var shade := PackedByteArray()
var spill: Tween
var gate_ready := false
var night := 0.0
var low := false
var focus := CENTER

func _ready() -> void:
	land.name = "云笋岫"
	land.position = CENTER
	add_child(land)
	shade.resize(512*512)
	_ground()
	_paths()
	_irrigation()
	_terraces()
	_houses()
	_groves()
	_clouds()
	var density := Image.create_from_data(512,512,false,Image.FORMAT_R8,shade)
	density.generate_mipmaps()
	var footprint := ImageTexture.create_from_image(density)
	for kind in 3:
		var surface := _effect(preload("hillside.gdshader"))
		surface.set_shader_parameter("kind",kind)
		surface.set_shader_parameter("grain",preload("festival/grain.res"))
		surface.set_shader_parameter("grove",footprint)
		paints.append(surface)
	land.get_node("四块连坡").material_override = paints[0]
	gate.material_override = paints[2]
	steps.index_steps()
	steps.finish(land,"石径与桥板",paints[1],true)
	forms.finish(land,"竹木与石岸",paints[2])
	sparse = details.finish(land,"石缝与新芽",paints[2])
	leaf_mat = _effect(preload("leaves.gdshader"))
	leaves.finish(land,"风竹",leaf_mat)
	upper_leaves = canopy.finish(land,"竹冠细叶",leaf_mat)
	current = _effect(preload("water.gdshader"))
	water.finish(land,"分水渠",current).cast_shadow = 0
	veil = _effect(preload("mist.gdshader"))
	fog.finish(land,"溪岚",veil).cast_shadow = 0
	glow = _paint()
	glow.emission_enabled = true
	glow.emission = Color("#ff8b32")
	lit.finish(land,"灶火",glow)
	_marks()
	set_night(night)
	set_low_detail(low)
	set_focus(focus)
	set_gate(open)

func _paint() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.89
	return mat

func _effect(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func set_focus(p: Vector3) -> void:
	focus = p
	if sparse:
		sparse.visible = not low and p.distance_to(CENTER) < 460
		upper_leaves.visible = sparse.visible
		var dist := p.distance_squared_to(CENTER+supper_at)
		var near_table := not low and dist < (54.0*54.0 if meal and meal.visible else 48.0*48.0)
		if near_table and not meal:
			var tray := preload("supper.gd").new()
			tray.prepare(supper_at)
			meal = tray.finish(land,"邻座留笋饭",paints[2])
		if meal:
			meal.visible = near_table
			if dist>170.0*170.0:
				meal.queue_free()
				meal = null

func set_low_detail(enabled: bool) -> void:
	low = enabled
	set_focus(focus)
	if veil:
		veil.set_shader_parameter("thin",enabled)
		current.set_shader_parameter("thin",enabled)
		leaf_mat.set_shader_parameter("thin",enabled)
		for mat in paints:
			mat.set_shader_parameter("thin",enabled)

func set_night(amount: float) -> void:
	night = clampf(amount,0,1)
	if veil:
		veil.set_shader_parameter("night",night)
		current.set_shader_parameter("night",night)
		for mat in paints:
			mat.set_shader_parameter("night",night)
		glow.emission_energy_multiplier = lerpf(0.45,2.8,night)
	for lamp in lamps:
		lamp.light_energy = lerpf(0.28,4.2,night)

func set_gate(raised: bool) -> void:
	var changed := raised != open
	open = raised
	if gate:
		gate.position.y = 3.1 if open else 0.0
	if not current or (gate_ready and not changed):
		return
	if spill and spill.is_valid():
		spill.kill()
	var amount := 1.0 if raised else 0.0
	if not gate_ready:
		current.set_shader_parameter("release",amount)
		gate_ready = true
	else:
		# 碰撞与闸板同步，闸下的急流稍后消退，快速反复拉闸从当前水势接续。
		spill = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		spill.tween_property(current,"shader_parameter/release",amount,0.36)

func _inside(p: Vector3) -> bool:
	return p.x >= -256 and p.x < 256 and p.z >= -256 and p.z < 256

func floor_height(p: Vector3) -> float:
	var q := p-CENTER
	if not _inside(q):
		return -INF
	# 桥下保留独立溪径。桥端与坡道只需短距离上探。
	return maxf(_bed(q.x,q.z),steps.top(q, maxf(q.y,_bed(q.x,q.z))+0.65))

func blocked(p: Vector3) -> bool:
	var q := p-CENTER
	if not _inside(q):
		return false
	if gate:
		var rel := q-SILL-gate.position
		var axis := AXLE.normalized()
		if absf(rel.dot(axis)) <= 2.35 and absf(rel.dot(axis.cross(UP))) < 0.158 and rel.y >= -0.368 and rel.y <= 1.123:
			return true
	for bounds in barriers:
		if bounds.has_point(q):
			return true
	return false

func anchors() -> Array:
	return marks.duplicate(true)

func route_records() -> Array:
	return routes.duplicate(true)

func waterway_records() -> Array:
	return streams.duplicate(true)

func hazard_records() -> Array:
	return [{"id":"06_terrace_hazard_cloud_edge","trigger":"reach_pine_ridge_outer_edge",
		"warning_seconds":2.0,"recovery":"06_terrace_tea_recovery","return_route":recovery.duplicate()},
		{"id":"06_terrace_hazard_rope_landing","trigger":"miss_flying_rope_landing",
		"warning_seconds":1.5,"recovery":"06_terrace_watermill_route","return_route":recovery.duplicate()}]

func _bed(x: float, z: float) -> float:
	var ridge := 0.42*sin((x+z)*0.024)+0.28*cos((x-z)*0.019)
	var swell := 0.38*sin((x*0.62+z*0.78)*0.047)
	return 30.0-0.036*x-0.032*z+ridge+swell-1.2*maxf(0,1-absf(x+0.78*z)/170.0)

func _at(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x,_bed(x,z)+lift,z)

func _ground() -> void:
	# 单张索引网覆盖四块，避免中央碰撞缝。边缘法线沿用同一函数的外圈。
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	var heights := PackedFloat32Array()
	for z in range(-256,257,2):
		for x in range(-256,257,2):
			var i := points.size()
			var p := _at(x,z)
			points.append(p)
			heights.append(p.y)
			normals.append(Vector3(_bed(x-1,z)-_bed(x+1,z),2,_bed(x,z-1)-_bed(x,z+1)).normalized())
			var band := 0.5+0.21*sin(x*0.084+sin(z*0.09))+0.19*cos(0.06*z)+0.075*sin((x-z)*0.74)
			var moss := Color("#486f56").lerp(Color("#a2b968"),band)
			colors.append(moss.lerp(Color("#486864"),1.0-smoothstep(0,18,absf(x-1.14*z))))
			if x < 256 and z < 256:
				faces.append_array(PackedInt32Array([i,i+1,i+257,i+257,i+1,i+258]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = _paint()
	ground.name = "四块连坡"
	land.add_child(ground)
	var shape := HeightMapShape3D.new()
	shape.map_width = 257
	shape.map_depth = 257
	shape.map_data = heights
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	hit.shape = shape
	body.scale = Vector3(2,1,2)
	ground.add_child(body)
	body.add_child(hit)

func _read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROOT+file+".json"))

func _paths() -> void:
	var data := _read("routes")
	routes = data.routes
	for path in routes:
		path.points = _trail(path.knots_xz,path.width_m,path.kind)
	recovery = _trail(data.return_xz,2.2,"return")

func _trail(knots: Array, width: float, kind: String) -> Array:
	var nodes: Array[Vector3] = []
	for xz in knots:
		nodes.append(Vector3(xz[0],0,xz[1])-CENTER)
	var points: Array[Vector3] = []
	for j in nodes.size()-1:
		var a := nodes[j]
		var b := nodes[j+1]
		var length_m := a.distance_to(b)
		var count := ceili(length_m/1.35)
		var before := nodes[maxi(j-1,0)]
		var after := nodes[mini(j+2,nodes.size()-1)]
		if kind == "safe" and (j == 6 or j == 8):
			# 桥长 70 m，两端接坡仅 6/8 m。保留切向，但限制切线长度，避免接坡回折。
			before = b-(b-before).normalized()*2.0*length_m
			after = a+(after-a).normalized()*2.0*length_m
		for k in count:
			var t := float(k)/count
			var p := a.cubic_interpolate(b,before,after,t)
			if kind == "safe" and j == 7:
				p = a.lerp(b,t)
				p.y = 4.95*pow(sin(PI*t),2)
			p.y += _bed(p.x,p.z)+0.085
			points.append(p)
	points.append(_at(nodes[-1].x,nodes[-1].z,0.085))
	var result := []
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	var track := 0.0
	for j in points.size():
		var p := points[j]
		result.append(CENTER+p)
		var tangent := points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]
		var side := tangent.cross(UP).normalized()*width*0.5
		var deck := kind == "safe" and p.x >= -32 and p.x <= 38 and absf(p.z-4) < 0.01
		var ridge := kind == "challenge" and p.x < -135
		var a := p-side
		var b := p+side
		if not deck:
			a.y = _bed(a.x,a.z)+0.085
			b.y = _bed(b.x,b.z)+0.085
		if j:
			var mid := (left+right)*0.5
			var boards := deck or ridge
			var ink := Color("#bf9965") if not boards else Color("#995f38")
			if kind == "return":
				ink = Color("#92a697")
			var lane := 8.0 if boards else (10.0 if kind=="return" else 6.0)
			var end := track+p.distance_to(mid)
			steps.mapped(left,a,b,right,ink,Vector2(track,lane),Vector2(end,lane+1.0))
			track = end
			for flank in [[left,a],[right,b]]:
				var q: Vector3 = flank[0]
				var r: Vector3 = flank[1]
				var depth := 0.39 if boards else 0.20
				forms.quad(q,r,r-UP*depth,q-UP*depth,WOOD if boards else ROCK)
				if boards:
					forms.rod(q+UP*1.06,r+UP*1.06,0.067,0.067,WOOD)
					forms.rod(q+UP*0.49,r+UP*0.49,0.036,0.036,GOLD)
					if j%2 == 0:
						forms.rod(q-UP*depth,q+UP*1.21,0.115,0.085,WOOD)
						forms.rod(q+UP*1.17,q+UP*1.25,0.13,0.07,GOLD)
					if deck:
						forms.rod(q-UP*0.45,r-UP*0.45,0.19,0.19,ROCK)
						if j%4 == 0 and absf(q.x) > 11:
							forms.rod(_at(q.x,q.z,-0.2),q,0.42,0.28,ROCK)
				elif j%3 == 0:
					details.rod(q-UP*0.06,q.lerp(r,0.72),0.12,0.08,ROCK,5)
			if deck:
				forms.quad(left-UP*0.36,right-UP*0.36,b-UP*0.36,a-UP*0.36,WOOD)
				for f in [0.32,0.65]:
					var u := left.lerp(a,f)+UP*0.008
					var v := right.lerp(b,f)+UP*0.008
					forms.rod(u,v,0.014,0.014,WOOD.darkened(0.5),4)
		left = a
		right = b
	return result

func _irrigation() -> void:
	streams = _read("waterways").waterways
	for canal in streams:
		var knots: Array[Vector3] = []
		for j in canal.points_xz.size():
			var pair: Array = canal.points_xz[j]
			knots.append(Vector3(pair[0],canal.levels_m[j],pair[1])-CENTER)
		var line: Array[Vector3] = []
		for j in knots.size()-1:
			var a := knots[j]
			var b := knots[j+1]
			var n := ceili(a.distance_to(b))
			for k in n:
				var t := float(k)/n
				var p := a.cubic_interpolate(b,knots[maxi(0,j-1)],knots[mini(knots.size()-1,j+2)],t)
				# 过堰的末段水面收陡，渠底随地势抬高，逆向回算以免倒流。
				p.y = maxf(_bed(p.x,p.z)+0.32,lerpf(a.y,b.y,0.73*t+0.27*smoothstep(0.76,0.89,t)))
				line.append(p)
		line.append(knots[-1])
		for j in range(line.size()-2,-1,-1):
			line[j].y = maxf(line[j].y,line[j+1].y)
		var station := PackedFloat32Array([0.0])
		var weir := 0
		for j in range(1,line.size()):
			station.append(station[-1]+line[j].distance_to(line[j-1]))
			if line[j].distance_squared_to(SILL)<line[weir].distance_squared_to(SILL):
				weir = j
		var branch := 2.0 if canal.kind=="irrigation" else 0.0
		var left := Vector3.ZERO
		var right := Vector3.ZERO
		canal.points = []
		for j in line.size():
			var p := line[j]
			canal.points.append(CENTER+p)
			var tangent := line[mini(j+1,line.size()-1)]-line[maxi(j-1,0)]
			var side := tangent.cross(UP).normalized()*float(canal.width_m)*(0.5+0.055*sin(j*0.17))
			var a := p-side
			var b := p+side
			if j:
				var drop := (left.y-p.y)/(station[j]-station[j-1])
				var tint := Color("#43aca3") if branch==0.0 else Color("#70bfaa")
				tint.a = smoothstep(0.045,0.163,drop)
				water.mapped(left,a,b,right,tint,Vector2(station[j-1]-station[weir],branch),
					Vector2(station[j]-station[weir],branch+1.0))
				for bank in [[left,a],[right,b]]:
					var u: Vector3 = bank[0]
					var v: Vector3 = bank[1]
					forms.quad(u,v,_at(v.x,v.z,-0.1),_at(u.x,u.z,-0.1),ROCK.darkened(0.26))
					forms.rod(u,v,0.15,0.14,ROCK.lightened(0.045*(j%4)),5,false)
				if (left.y+right.y)*0.5-p.y > 0.125:
					forms.rod(left-UP*0.12,right-UP*0.12,0.15,0.14,ROCK)
			left = a
			right = b
	_pool(Vector3(-128,39.68,-134),5.7,4.9)
	_pool(Vector3(148,22.36,113),8.8,5.3)
	var sill := SILL
	var normal := AXLE.normalized()
	var boards := Batch.new()
	for j in 6:
		var p := sill+UP*(j*0.235-0.21)
		boards.rod(p-normal*2.35,p+normal*2.35,0.158,0.158,WOOD.lightened(0.024*j))
	gate = boards.finish(land,"分水闸",_paint(),true)
	for sign_value in [-1,1]:
		var post: Vector3 = sill+normal*2.6*sign_value
		_solid(post+UP*1.65,Vector3(0.39,5.9,0.39))
		forms.rod(post-UP*1.3,post+UP*4.6,0.24,0.17,WOOD)
		forms.rod(post+UP*4.4,post+UP*4.65,0.21,0.14,GOLD)
	forms.rod(sill-normal*2.9+UP*4.44,sill+normal*2.9+UP*4.44,0.21,0.21,WOOD)

func _pool(center: Vector3, rx: float, rz: float) -> void:
	var last := Vector3.ZERO
	for j in 41:
		var t := TAU*j/40
		var p := center+Vector3(rx*cos(t),0,rz*sin(t))*(1+0.10*cos(3*t)+0.05*sin(5*t))
		if j:
			water.tri(center,last,p,Color("#66ccbb"))
			for i in range(water.uv.size()-3,water.uv.size()):
				var delta := water.vertices[i]-center
				water.uv[i] = Vector2(delta.x/rx,-3.0+delta.z/rz)
			forms.quad(last,p,_at(p.x,p.z,-0.04),_at(last.x,last.z,-0.04),ROCK)
			if absf(sin(t-0.63)) > 0.42:
				forms.rod(last,p,0.36,0.41,ROCK.lightened(0.05*(j%4)),6)
		last = p

# u 沿西南至东北，v 沿落坡方向。逐列反解田埂标高，末梢自然并拢。
func _contour(u: float, h: float) -> float:
	var lo := -108.0
	var hi := 106.0
	for i in 15:
		var v := (lo+hi)*0.5
		if _bed(v+u,v-u) > h:
			lo = v
		else:
			hi = v
	return (lo+hi)*0.5

func _terraces() -> void:
	for patch in [[-124,-33,29.3,8],[16,49,33.7,6],[80,128,32.4,7]]:
		for tier in int(patch[3]):
			var level: float = patch[2]-tier*0.66
			var start: float = patch[0]+4.1*sin(tier*1.15)
			var end: float = patch[1]-3.2*cos(tier*1.32)
			var n := ceili((end-start)*0.83)
			var edge: Array[Vector3] = []
			var inner := Vector3.ZERO
			var outer := Vector3.ZERO
			var course := 0.0
			for j in n+1:
				var t := float(j)/n
				var u := lerpf(start,end,t)
				var v := _contour(u,level)
				var span := (_contour(u,level-0.62)-v)*(0.07+0.91*pow(sin(t*PI),0.48))
				var a := Vector3(v+u,level+0.11,v-u)
				var b := a+Vector3(span,-0.025,span)
				if j==0:
					_revet(a,b,0.0,0.10)
				elif j==n:
					_revet(b,a,0.0,0.10)
				if j:
					var crop := Color("#90ac43").lerp(Color("#b8c764"),0.5+0.34*sin(tier*1.83)+0.12*sin(t*9))
					steps.quad(inner,a,b,outer,crop)
					course = _revet(outer,b,course,0.16+0.02*cos(j+tier))
					forms.quad(a,inner,_at(inner.x,inner.z,-0.055),_at(a.x,a.z,-0.055),Color("#7c7144"))
					for f in [0.29,0.68]:
						var p := inner.lerp(outer,f)
						var q := a.lerp(b,f)
						var bush := Color("#447c38").lerp(SAGE,0.43+0.3*sin(tier+j*0.71))
						var rise := UP*(0.18+0.33*sin(PI*t))
						var s := (b-a).normalized()*minf(span*0.18,0.51)
						forms.quad(p-s,q-s,q+rise,p+rise,bush)
						forms.quad(p+rise,q+rise,q+s,p+s,bush.lightened(0.14))
						if j%3 == 1:
							details.leaf(p+rise,p+rise+Vector3(0.19,0.24,0.12),0.064,Color("#c7df66"))
							details.leaf(p+rise,p+rise+Vector3(-0.18,0.21,0.08),0.072,Color("#99cd49"))
				inner = a
				outer = b
				edge.append(b)
			fields.append(edge)

# 护坡沿田坎实长排砌，接缝藏在同一条泥芯下。整块压顶切两面，避免每段做封口柱。
func _revet(a: Vector3, b: Vector3, distance_m: float, width: float) -> float:
	var base_a := _at(a.x,a.z,-0.055)
	var base_b := _at(b.x,b.z,-0.055)
	var next := distance_m+a.distance_to(b)
	forms.mapped(a,b,base_b,base_a,ROCK.darkened(0.18),Vector2(distance_m,4),Vector2(next,5))
	var normal := (b-a).cross(UP).normalized()
	var f := minf(0.12,0.019/a.distance_to(b))
	var p := a.lerp(b,f)
	var q := b.lerp(a,f*1.4)
	var ink := ROCK.lerp(Color("#a1ab88"),0.38+0.25*sin(next*2.7))
	var lip := normal*width
	var cut := UP*(width*0.53)
	var p1 := p+lip*0.67+cut
	var q1 := q+lip*0.55+cut*0.78
	forms.quad(p-lip,q-lip,q1,p1,ink)
	forms.quad(p1,q1,q+lip-cut,p+lip-cut,ink.darkened(0.17))
	forms.tri(p-lip,p1,p+lip-cut,ink.darkened(0.23))
	forms.tri(q-lip,q+lip-cut,q1,ink.darkened(0.24))
	return next

func _groves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 602624
	for cluster in [Vector2(-132,-70),Vector2(-161,-94),Vector2(-147,-36),
			Vector2(-192,-70),Vector2(-180,-137),Vector2(-121,-157),
			Vector2(-68,-10),Vector2(-52,-31),Vector2(49,-16),
			Vector2(110,28),Vector2(153,72),Vector2(-41,129),Vector2(-163,96)]:
		for j in 13:
			var site: Vector2 = cluster+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3,15)
			if _on_trail(site) or site.distance_to(Vector2(-51,-26)) < 10.0:
				continue
			var p := _at(site.x,site.y,-0.11)
			var height := rng.randf_range(6.0,13.5)
			var tint := Color("#356342").lerp(Color("#9ab746"),rng.randf()*0.7)
			var axis := Vector3(rng.randf_range(-0.75,0.92),height,rng.randf_range(-0.7,0.7))
			forms.rod(p,p+axis,0.16,0.039,tint)
			for i in 7:
				var joint := p+axis*(i+0.5)/8.0
				var radius := 0.175-i*0.014
				forms.rod(joint,joint+UP*0.078,radius,radius*0.92,tint.lightened(0.21),5)
				var dir := Vector3(cos(j+i*2.4),0,sin(j+i*2.4))
				if i <= 2:
					details.rod(p+UP*0.38,p+dir*0.86,0.11,0.028,WOOD,4)
					continue
				var twig := joint+dir*rng.randf_range(1.3,2.45)+UP*1.04
				_shadow(twig,twig.y-p.y)
				forms.rod(joint,twig,0.047,0.016,tint,4)
				for k in 9:
					var tip := joint.lerp(twig,0.4+k*0.074)
					var fan := dir.rotated(UP,0.83 if k%2 else -0.91)
					var layer := leaves if k%2 == 0 else canopy
					layer.leaf(tip,tip+fan*0.94-UP*(k*0.064),0.122,tint.lightened(0.04*k))

# 以演示斜阳 (-34°, -48°) 投下每枝叶簇的柔影。仅作林下环境遮蔽，实影仍交主光。
func _shadow(twig: Vector3, height: float) -> void:
	var center := Vector2(twig.x,twig.z)+Vector2(1.10,-0.99)*height
	for z in range(floori(center.y)-4,floori(center.y)+5):
		for x in range(floori(center.x)-4,floori(center.x)+5):
			var d := Vector2(x+0.5,z+0.5).distance_squared_to(center)
			if d<14.0 and x>=-256 and x<256 and z>=-256 and z<256:
				var i := (z+256)*512+x+256
				shade[i] = mini(255,shade[i]+roundi((1.0-smoothstep(0.0,14.0,d))*148))

func _on_trail(site: Vector2) -> bool:
	for line in [routes[0].points,routes[1].points,recovery,streams[0].points,streams[1].points]:
		for pt in line:
			if site.distance_squared_to(Vector2(pt.x-CENTER.x,pt.z-CENTER.z)) < 23.0:
				return true
	return false

func _clouds() -> void:
	for spec in [[21,35,1,32,5], [37,37,-6,46,8], [-65,42,-89,84,9],
			[75,39,-131,126,14], [-84,53,-197,138,16], [67,51,-208,139,18]]:
		var c := Vector3(spec[0],spec[1],spec[2])
		var dx := Vector3(spec[3],0,spec[3]*-0.21)
		var dy := UP*float(spec[4])
		fog.quad(c-dx-dy,c+dx-dy,c+dx+dy,c-dx+dy,Color.WHITE)

func _houses() -> void:
	var tea := _at(-52,-26,0.46)
	supper_at = tea+Vector3(-2.24,0.001,2.51)
	_pavilion(tea)
	_pavilion(_at(-63,-65,0.55))
	var wheel := _at(-69,-60,3.25)
	for j in 24:
		var a := Vector3(0,cos(TAU*j/24),sin(TAU*j/24))
		var b := Vector3(0,cos(TAU*(j+1)/24),sin(TAU*(j+1)/24))
		for dx in [-0.68,0.68]:
			var hub := wheel+Vector3(dx,0,0)
			forms.rod(hub+a*3.08,hub+b*3.08,0.14,0.14,WOOD)
			if j%3 == 0:
				forms.rod(hub,hub+a*3.08,0.12,0.084,WOOD)
		var blade := wheel+a*3.03
		forms.quad(blade-Vector3.RIGHT*0.74,blade+Vector3.RIGHT*0.74,
			blade+Vector3.RIGHT*0.74+a*0.43,blade-Vector3.RIGHT*0.74+a*0.43,WOOD.lightened(0.19))
	forms.rod(wheel-Vector3.RIGHT,wheel+Vector3.RIGHT*6,0.22,0.23,WOOD)
	# 木架两端偏出步道，主绳呈缓悬链。
	var start := _at(-134,-132,5.2)
	var end := _at(-86,-51,3.9)
	for p in [start,end]:
		for s in [-1.0,1.0]:
			var head: Vector3 = p+Vector3.RIGHT*s*1.95
			forms.rod(_at(head.x,head.z,-0.12),head,0.21,0.16,WOOD)
		forms.rod(p-Vector3.RIGHT*2.32,p+Vector3.RIGHT*2.32,0.15,0.15,WOOD)
	var last := start
	for j in range(1,31):
		var t := j/30.0
		var next := start.lerp(end,t)-UP*4*t*(1-t)
		forms.rod(last,next,0.079,0.079,GOLD)
		last = next
	for c in [_at(-86,-51),_at(146,105),_at(-190,-100)]:
		for j in 12:
			var z: float = c.z+(j-6)*0.44
			steps.quad(_at(c.x-2.2,z,0.108),_at(c.x+2.2,z,0.108),
				_at(c.x+2.2,z+0.44,0.108),_at(c.x-2.2,z+0.44,0.108),WOOD.lightened(0.13*(j%2)))
		for dx in [-2,2]:
			for dz in [-2.2,2.2]:
				var foot: Vector3 = c+Vector3(dx,0,dz)
				forms.rod(foot-UP,foot+UP*0.34,0.16,0.14,WOOD)

func _pavilion(c: Vector3) -> void:
	var tile := Color("#365c60")
	for i in 16:
		var p := c+Vector3(-4.8+i*0.6,0,-3.4)
		steps.quad(p,p+Vector3.RIGHT*0.6,p+Vector3(0.6,0,6.8),p+Vector3.BACK*6.8,WOOD.lightened(0.08*(i%3)))
	for sx in [-1,1]:
		for sz in [-1,1]:
			var post := c+Vector3(sx*4,0,sz*2.8)
			forms.rod(post-UP,post+UP*4.35,0.21,0.15,WOOD,8)
			forms.rod(post+UP*3.23,post+Vector3(-sx*1.3,4.15,0),0.11,0.085,WOOD)
			_solid(post+UP*1.9,Vector3(0.39,4.4,0.39))
		var lamp := c+Vector3(sx*3.2,3.12,3.25)
		forms.rod(lamp,lamp+UP*1.3,0.027,0.027,WOOD)
		lit.rod(lamp-UP*0.42,lamp+UP*0.23,0.26,0.21,GOLD,9)
		forms.rod(lamp-UP*0.46,lamp-UP*0.4,0.24,0.27,WOOD)
		forms.rod(lamp+UP*0.21,lamp+UP*0.29,0.26,0.19,WOOD)
	for side in [-1,1]:
		for j in 30:
			var x := -6.0+j*0.4
			for k in 5:
				var a := _roof(c,x,side*k*0.2)
				var b := _roof(c,x+0.4,side*k*0.2)
				var d := _roof(c,x,side*(k+1)*0.2)
				forms.quad(a,b,_roof(c,x+0.4,side*(k+1)*0.2),d,tile.lightened(0.034*(j%3)))
				forms.rod(a,d,0.046,0.046,tile.lightened(0.16),4)
				if k == 4:
					forms.rod(d,_roof(c,x+0.4,side),0.118,0.118,WOOD)
	forms.rod(c+Vector3(-6.2,6.53,0),c+Vector3(6.2,6.53,0),0.17,0.17,tile)
	forms.rod(c,c+UP*0.55,0.94,0.76,ROCK,10)
	lit.rod(c+UP*0.55,c+UP*1.02,0.42,0.068,GOLD)
	_solid(c+UP*0.34,Vector3(1.55,0.7,1.55))
	var lamp := OmniLight3D.new()
	lamp.position = c+UP*1.87
	lamp.light_color = Color("#ffac53")
	lamp.omni_range = 13
	land.add_child(lamp)
	lamps.append(lamp)

func _roof(c: Vector3,x: float,t: float) -> Vector3:
	var u := absf(t)
	return c+Vector3(x,4.25+2.25*(1-u)*(1-u)+0.78*pow(absf(x)/6,4)*u,t*4.45)

func _solid(p: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	body.position = p
	hit.shape = shape
	land.add_child(body)
	body.add_child(hit)
	barriers.append(AABB(p-size*0.5,size))

func _marks() -> void:
	for item in _read("anchors").anchors:
		var xyz: Array = item.position
		var p := Vector3(xyz[0],xyz[1],xyz[2])
		if item.get("floor",false):
			p.y = floor_height(p+UP*70)
		item.position = p
		marks.append(item)
