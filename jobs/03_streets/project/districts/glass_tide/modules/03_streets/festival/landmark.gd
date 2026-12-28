extends Node3D

const Dough := preload("confection.gd")
const Shop := preload("patisserie.gd")

## 绞糖桥：横断面中心 XYZ + 半宽。西接石坪，东接下港环路的斜坡。
const SECTIONS := [
	Vector4(-60, 2.4, 67.15, 1.68),
	Vector4(-56, 2.86, 66.28, 2.05),
	Vector4(-51, 3.5, 65.3, 2.46),
	Vector4(-46, 3.78, 64.45, 3.04),
	Vector4(-40, 3.78, 63.85, 3.16),
	Vector4(-34, 3.56, 63.35, 3.55),
	Vector4(-28, 3.42, 63.35, 3.55),
	Vector4(-22, 3.42, 64, 3.6),
	Vector4(-18.6, 3.288945, 64, 2.55)
]
const CENTER := Vector3(-38, 4, 64)
const STAMP := Vector3(-22, 3.42, 62.3)
const STOVES := [
	Vector3(-41.5, 3.78, 67.58), Vector3(-38.8, 3.736, 59.78),
	Vector3(-35.9, 3.63, 67.65), Vector3(-32.7, 3.53, 58.95),
	Vector3(-25, 3.42, 68.08)
]
const TOWERS := [
	Vector3(-32.6, 3.46, 57.27), Vector3(-36.3, 3.4, 70.49),
	Vector3(-25.1, 3.42, 55.6), Vector3(-24.55, 3.42, 71.02)
]

func trail() -> PackedVector3Array:
	var route := PackedVector3Array()
	for i in SECTIONS.size() - 1:
		var s: Vector4 = SECTIONS[i]
		route.append(Vector3(s.x, s.y, s.z))
	route.append(STAMP)
	return route

func vista() -> PackedVector3Array:
	return PackedVector3Array([Vector3(-54.2, 4.94, 65.06), Vector3(-34, 8.4, 63.9)])

func anchors() -> Array:
	return [
		{"id":"03_streets_braid_bridge", "kind":"lookout", "position":trail()[2]},
		{"id":"03_streets_sweet_seal", "kind":"festival_stamp", "position":STAMP}
	]

func _section(x: float) -> Vector4:
	for i in range(1, SECTIONS.size()):
		var b: Vector4 = SECTIONS[i]
		if x <= b.x:
			var a: Vector4 = SECTIONS[i-1]
			return a.lerp(b, inverse_lerp(a.x, b.x, x))
	return SECTIONS.back()

func floor_height(p: Vector3) -> float:
	if p.x < -60.0 or p.x > SECTIONS[-1].x or absf(p.z - 64) > 5.0:
		return -INF
	var s := _section(p.x)
	return s.y if absf(p.z - s.z) <= s.w else -INF

func blocked(p: Vector3) -> bool:
	if p.x < -60 or p.x > -18.6 or p.z < 51 or p.z > 75 or p.y < 1.0:
		return false
	var s := _section(p.x)
	var edge := absf(p.z - s.z) - s.w
	# 两端栏杆退进桥面，旧石坪和环路的最外沿仍可贴边行走。
	if p.x > -59.74 and p.x < -18.86 and p.y < s.y + 1.24 and absf(edge) < .19:
		return true
	for t: Vector3 in TOWERS:
		if p.y < t.y + 9.0 and Vector2(p.x - t.x, p.z - t.z).length_squared() < 2.26 ** 2:
			return true
	if p.y > 7.5:
		return false
	for stove: Vector3 in STOVES:
		if absf(stove.x - p.x) < 2.35 and absf(stove.z - p.z) < 1.0:
			return true
	for x: float in [-46., -28.]:
		var gate := _section(x)
		if Vector2(p.x - x, absf(p.z - gate.z) - gate.w - .32).length_squared() < 1.03:
			return true
	return Vector2(p.x + 22, p.z - 60.0).length_squared() < 1.48 ** 2

var _night := 0.0
var _low := false
var _focus := CENTER
var _finish: ShaderMaterial
var _market: Node3D
var _close: Node3D
var _lights: Array[OmniLight3D] = []

func _ready() -> void:
	_refresh()

func set_focus(p: Vector3) -> void:
	if p.is_finite() and p.distance_squared_to(_focus) > 1.0:
		_focus = p
		_refresh()

func set_low_detail(low: bool) -> void:
	_low = low
	_refresh()

func set_night(t: float) -> void:
	_night = clampf(t, 0., 1.)
	if _finish:
		_finish.set_shader_parameter("night", _night)
	for light in _lights:
		light.light_energy = .46+_night*2.6

func _refresh() -> void:
	if not is_inside_tree():
		return
	var d := _focus.distance_squared_to(CENTER)
	if d > 460.0 ** 2:
		if _market:
			# 归港是每条航程的必经点，复用这一处已建好的市集。
			_market.hide()
			_market.process_mode=Node.PROCESS_MODE_DISABLED
		return
	if not _market and d < 390.0 ** 2:
		_build()
		set_night(_night)
	elif _market and not _market.visible and d < 390.0 ** 2:
		_market.process_mode=Node.PROCESS_MODE_INHERIT
		_market.show()
	if _close:
		_close.visible = not _low and d < 95.0 ** 2

func _build() -> void:
	_finish = ShaderMaterial.new()
	_finish.shader = preload("honey.gdshader")
	_market = Node3D.new()
	_market.name = "BraidedMarket"
	add_child(_market)
	_close = Node3D.new()
	_close.name = "CounterDetails"
	_market.add_child(_close)
	var road := Dough.new()
	_bridge(road)
	road.bake(_market, "AmberPromenade", _finish)
	var gates := Dough.new()
	for x: float in [-46., -28.]:
		var s := _section(x)
		var p := Vector3(x, s.y, s.z)
		if x < -40.:
			gates.braid(p, s.w+.32)
		else:
			gates.berry_gate(p, s.w+.32)
		for side: float in [-1.,1.]:
			var foot := p+Vector3.BACK*side*(s.w+.32)
			gates.lathe(foot, [-1.6,.92, .06,.92, .24,.82, .6,.73, .84,.81], Dough.JADE, Dough.GLAZE)
			gates.lathe(foot, [.62,.76, .79,.85, .88,.82], Dough.GOLD, Dough.BRASS)
	gates.bake(_market, "TwelveStrandsAndHawthorn", _finish)
	var shops := Shop.new()
	var details := Shop.new()
	for i in TOWERS.size():
		shops.tower(TOWERS[i], [4,3,5,4][i],i,details)
		var facing := 1. if TOWERS[i].z<64 else -1.
		for j in range(1,3):
			shops.pennant(TOWERS[i]+Vector3(-1.25,3.54*j+2.6,facing*1.15),facing,
				Shop.PLUM if j%2 else Shop.JADE)
	shops.bake(_market, "CitrusPagodas", _finish)
	shops = Shop.new()
	for i in STOVES.size():
		shops.stall(STOVES[i], i)
		details.display(STOVES[i], i)
	shops.bowl(Vector3(-22,3.42,60))
	shops.bake(_market, "FiveKitchens", _finish)
	details.bake(_close, "EavesAndSkewers", _finish)
	_kitchen_steam()
	var strings := Dough.new()
	strings.chain(Vector3(-46,9.1,61.25),Vector3(-36.3,12.7,70.49),1.06,8)
	strings.chain(Vector3(-32.6,13.18,57.27),Vector3(-36.3,12.7,70.49),1.73,10)
	strings.chain(Vector3(-28,8.42,59.61),Vector3(-24.55,12.8,71.02),1.12,9)
	for side: float in [-1.,1.]:
		var start := _section(-56.)
		var post := Vector3(-56.,start.y,start.z+side*start.w)
		strings.rod(post,post+Vector3.UP*4.4,.099,Dough.INK)
		strings.lantern(post+Vector3.UP*4.5,.38,Dough.JAM)
		strings.chain(post+Vector3.UP*4.31,Vector3(-46,9.1,64.45+side*3.31),.84,7)
	strings.bake(_market, "RiceLanternWalk", _finish)
	for p: Vector3 in [Vector3(-46,6.95,64.45),Vector3(-39.2,6.64,64.3),
			Vector3(-31.8,6.8,62.8),Vector3(-23.8,6.3,63.6)]:
		var light := OmniLight3D.new()
		light.light_color = Color("#ffac58")
		light.position = p
		light.omni_range = 7.6
		light.shadow_enabled = false
		_close.add_child(light)
		_lights.append(light)

func _kitchen_steam() -> void:
	var vapor := Dough.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("steam.gdshader")
	for stove: Vector3 in STOVES + [Vector3(-22,3.42,60)]:
		for i in 10:
			var p := stove+Vector3(.28*cos(i*2.),1.91,.22*sin(i*2.))
			vapor.puff(p,Vector3(.14,.245,.14),Color(1.,.93,.81,i*.1),0,8,5)
	for i in 95:
		var p := Vector3(-54+i*.343,4.62+2.9*sin(i*19.)**2,64.37+2.8*sin(i*23.))
		vapor.puff(p,Vector3(.027,.014,.02),Color(1.,.66,.21,fmod(i*.618,1.)),0,5,3)
	var mist := vapor.bake(_close,"KitchenSteam",mat)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.extra_cull_margin = 3.

func _bridge(art: Dough) -> void:
	for i in range(1, SECTIONS.size()):
		var a: Vector4 = SECTIONS[i-1]
		var b: Vector4 = SECTIONS[i]
		var p := Vector3(a.x, a.y+.027, a.z)
		var q := Vector3(b.x, b.y+.027, b.z)
		var u := Vector3.BACK*a.w
		var v := Vector3.BACK*b.w
		art.quad(p+u,q+v,q-v,p-u, Color("#b67744"), Dough.SYRUP)
		art.quad(p-u-Vector3.UP*.35,q-v-Vector3.UP*.35,q+v-Vector3.UP*.35,
			p+u-Vector3.UP*.35, Dough.INK)
		for side: float in [-1.,1.]:
			var left := p+u*side
			var right := q+v*side
			var trim := Vector3.BACK*side*.29
			art.bar(left-Vector3.UP*.24,right-Vector3.UP*.24,.32,.54,Dough.JADE,Dough.GLAZE)
			art.bar(left-trim,right-trim,.065,.027,Dough.GOLD,Dough.BRASS)
			var inset := (right-left).normalized()*.43
			if i == 1:
				left += inset
			if i == SECTIONS.size()-1:
				right -= inset
			art.bar(left+Vector3.UP*.56,right+Vector3.UP*.56,.1,.12,Dough.RED)
			art.bar(left+Vector3.UP*.22,right+Vector3.UP*.22,.064,.085,Dough.INK)
			var count := ceili(left.distance_to(right)/2.3)
			for j in count+int(i==SECTIONS.size()-1):
				var foot := left.lerp(right, float(j)/count)
				art.rod(foot-Vector3.UP*1.8,foot,.23,Dough.ROCK,Dough.SLATE,7,.16)
				art.rod(foot,foot+Vector3.UP*.74,.109,Dough.INK,Dough.WOOD,7)
				art.rod(foot+Vector3.UP*.66,foot+Vector3.UP*.74,.14,Dough.GOLD,Dough.BRASS,7)
				art.puff(foot+Vector3.UP*.82, Vector3.ONE*.122, Dough.FLOUR, Dough.LAMP, 8, 4)
				if i <= 3:
					art.bar(foot-Vector3.UP*.1,foot+Vector3(0,-1.45,-side*1.1),.14,.17,Dough.CEDAR)
			if i <= 3:
				var cap := Vector3.UP*.85
				art.bar(left+cap,right+cap,.13,.085,Dough.GOLD,Dough.BRASS)
			if i == 1 or i == 8:
				var post := left.lerp(right,.5)
				art.rod(post,post+Vector3.UP*3.18,.095,Dough.RED)
				art.lantern(post+Vector3.UP*2.84,.4,Dough.FLOUR)
