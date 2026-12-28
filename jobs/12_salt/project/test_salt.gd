extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/12_salt/module.tscn")
const R := preload("res://districts/glass_tide/modules/12_salt/relief.gd")
const O := R.ORIGIN
var salt = Scene.instantiate()
var errors := 0
var probes := 0
var max_grade := 0.0
var rays := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, what: String) -> void:
	probes += 1
	if not ok:
		if errors < 12:
			push_error(what)
		errors += 1

func ray(start: Vector3, end: Vector3) -> Dictionary:
	rays += 1
	var query := PhysicsRayQueryParameters3D.create(O+start,O+end)
	return salt.get_world_3d().direct_space_state.intersect_ray(query)

func walk(a: Vector2, b: Vector2) -> void:
	var steps := ceili(a.distance_to(b)*2)
	var previous := 0.0
	for i in steps+1:
		var p := a.lerp(b,i/float(steps))
		var at := Vector3(p.x,0,p.y)
		var y: float = salt.floor_height(O+at)
		check(is_finite(y) and not salt.blocked(O+at),"路径阻断 %s" % p)
		if i > 0:
			var grade := absf(y-previous)*steps/a.distance_to(b)
			max_grade = maxf(grade,max_grade)
			check(grade <= 0.23,"坡度 %.3f %s" % [grade,p])
		previous = y
		if i%6 == 0:
			var hit := ray(at+Vector3.UP*(y+2.0),at+Vector3.UP*(y-0.4))
			check(not hit.is_empty() and absf(hit.position.y-y)<0.018,"地表与碰撞不符 %s %s" % [p,hit])

func exercise() -> void:
	if not salt.has_method("floor_height"):
		quit(1)
		return
	root.add_child(salt)
	await physics_frame
	await physics_frame
	check(salt.position == Vector3.ZERO,"偏移")
	for v in [Vector3(256,0,0),Vector3(0,0,256),Vector3(-257,0,12),Vector3(4,0,-258)]:
		check(salt.floor_height(O+v)==-INF and not salt.blocked(O+v),"边界")
	for x in [-78,98]:
		for z in [-79,83]:
			var v := Vector3(x,0,z)
			var hit := ray(v+Vector3.UP*80,v-Vector3.UP*10)
			check(not hit.is_empty() and absf(hit.position.y-salt.floor_height(O+v))<0.02,"四块地表 %s" % v)
	for z in [37.6,40,42.0]:
		walk(Vector2(-122,z),Vector2(140,z))
	for z in [-54,0,-2,2]:
		walk(Vector2(0,z),Vector2(140,z))
	walk(Vector2(0,-54),Vector2(0,40))
	walk(Vector2(140,-54),Vector2(140,40))
	for x in [-71,-41]:
		walk(Vector2(x,-54),Vector2(x,24))
	for col in 3:
		var x: float = R.BASINS[col]
		for z: float in R.ROWS:
			var center := Vector3(x,0,z)
			var h := R.brine(col)
			for dz in [-8,0,8]:
				for dx in [-11,0,11]:
					var p := center+Vector3(dx,0,dz)
					check(salt.blocked(O+p) and salt.land.height(p.x,p.z)<h,"盐池底 %s" % p)
			for s in [-1,1]:
				var inner := center+Vector3(0,h+0.16,s*10.1)
				var outer := center+Vector3(0,h+0.16,s*10.6)
				check(salt.blocked(O+inner) and not salt.blocked(O+outer),"池沿 %s" % inner)
				var hit := ray(outer,inner)
				check(not hit.is_empty() and absf(hit.position.z-O.z-z-s*10.2)<0.02,"池边实碰 %s" % inner)
				check(not salt.blocked(O+center+Vector3(12.6,0,10*s)),"切角")
			if col>0:
				check(R.brine(col-1)>h,"水位")
	check(not ray(Vector3(81,18,0),Vector3(81,18,6)).is_empty(),"穿廊墙")
	check(ray(Vector3(71,15.2,0),Vector3(91,18.4,0)).is_empty(),"穿廊净空")
	check(ray(Vector3(-119,0.65,32),Vector3(-119,0.65,48)).is_empty(),"堤下通航")
	check(salt.blocked(O+Vector3(26,6,-13)) and not salt.blocked(O+Vector3(26,6,-6)),"风磨塔")
	var ids := {}
	for entry in salt.anchors():
		check(entry.id.begins_with("12_salt_") and not ids.has(entry.id),"挂点 %s" % entry.id)
		ids[entry.id]=true
		if entry.kind!="water_gate":
			check(is_finite(entry.position.y) and not salt.blocked(entry.position),"挂点被挡 %s" % entry.id)
	var before: float = salt.floor_height(O+Vector3(80,0,0))
	var rotor: Basis = salt.sails.basis
	salt.set_focus(R.VIEW)
	salt.set_night(1.2)
	salt.set_low_detail(true)
	await process_frame
	await process_frame
	check(not salt.detail.visible and salt.sails.is_visible_in_tree() and salt.sails.basis!=rotor,"风轮与低配")
	check(salt.sails.basis.z.is_equal_approx(rotor.z),"风轮轴向漂移")
	var hub: Vector3 = salt.sails.position
	var sight := R.VIEW-O
	for target: Vector3 in [R.LOOK-O,hub+Vector3.LEFT,Vector3(-56,3.2,-14),Vector3(81,22,0)]:
		check(ray(sight,target).is_empty(),"观景遮挡 %s" % target)
	for col in 3:
		var y := R.brine(col)
		for z: int in R.ROWS:
			for i in range(-12,13):
				for j in range(-9,10):
					var x: int = R.BASINS[col]+i
					check(salt.land.height(x,z+j)<y-0.05,"池底穿插 %s" % Vector2(x,z+j))
	for i in range(-40,27):
		var drain := 1.98-0.0025*(i+40)
		check(drain<R.brine(2) and salt.land.height(-9,i)<drain,"排水反坡 %d" % i)
	check(salt.wheel.position.y-2.28<0 and salt.wheel.position.y+2.28>4.02,"取水轮扬程")
	var sweep := INF
	for angle in 72:
		var tip := hub + Vector3.UP.rotated(Vector3.RIGHT,angle*TAU/72)*11.3
		sweep = minf(sweep,tip.y-salt.land.height(tip.x,tip.z))
		check(ray(tip,tip+Vector3.DOWN*2.3).is_empty(),"帆尖净空 %s" % tip)
	check(sweep>3.0,"帆尖距地")
	check(salt.finishes.window.get_shader_parameter("dusk")==1.0 and salt.floor_height(O+Vector3(80,0,0))==before,"日夜与坡道")
	salt.set_low_detail(false)
	salt.set_night(0)
	check(salt.detail.visible and salt.finishes.window.get_shader_parameter("dusk")==0.0,"恢复")
	print("12_salt | checks=",probes," rays=",rays," max_grade=",snappedf(max_grade,0.0001)," hooks=",ids.size()," sweep_m=",snappedf(sweep,0.01)," failed=",errors)
	quit(1 if errors else 0)
