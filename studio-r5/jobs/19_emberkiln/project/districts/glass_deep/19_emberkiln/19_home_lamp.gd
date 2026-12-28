extends Node3D

# 小满席的回礼。灯下的碗铃只是一件摆设，始终从已落席的 last 取样。
# 不持有炉记，不负责读写。首看借用原有十二处记忆中的最后一位。
const P = preload("19_plan.gd")
const M = preload("19_materials.gd")
const B = preload("19_mesh.gd")
const J = preload("19_joinery.gd")
const MEMORY := 11
const REACH := 1.84
const HOOK := Vector3(-0.65,1.667,0)
const DURATION := 2.65
const TINT := [Color("84e5ce"),Color("ff9951")]
const Y := Vector3.UP
var shade := MeshInstance3D.new()
var skins: Array[ArrayMesh] = []
var glow := OmniLight3D.new()
var hanger := Node3D.new()
var bell := MeshInstance3D.new()
var tongue := Node3D.new()
var item := -1
var title := ""
var elapsed := DURATION
var cheap := false

func build(parent: Node3D, bank: RefCounted, ground: RefCounted) -> void:
	name = "19_小满归灯"
	# 沿窑背折回的视线安放灯架。灯身和碰撞留在归灯操作圈外。
	basis = Basis.looking_at((P.HOME-P.O).normalized(),Y)
	position = P.HOME+basis*Vector3(0.8,0,-2.56)
	parent.add_child(self)
	var post := B.new(bank)
	J.lamp_post(post,Vector3.ZERO,-1.0)
	# 柱、灯骨只建一次。用现有灯绡的同一份剖面做素胎、青灯、暖灯。
	var shell := post.surface(M.PAPER)
	post.surfaces.erase(M.PAPER)
	post.surfaces.erase(M.SILK) # 原短穗的位置改挂碗铃。
	post.mount(self,"窑背灯架",Vector3.ZERO,110)
	for i in range(3):
		var skin := B.new(bank)
		var recipe := M.BISQUE if i==0 else M.PAPER
		shell.colors.fill(Color("807372") if i==0 else TINT[i-1])
		skin.surfaces[recipe] = shell
		skins.append(skin.build(["素胎灯罩","青釉灯绡","红釉灯绡"][i]))
	shade.name = "19_留灯"
	shade.mesh = skins[0]
	shade.visibility_range_end = 110.0
	add_child(shade)
	glow.name = "19_檐下返照"
	glow.position = HOOK+Y*0.18
	glow.omni_range = 3.65
	glow.light_energy = 1.16
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 12.0
	glow.distance_fade_length = 7.0
	glow.visible = false
	add_child(glow)
	ground.add_solid(transform*Transform3D(Basis.IDENTITY,Y*1.28),Vector3(0.43,2.56,0.43),"归灯柱")
	ground.add_solid(transform*Transform3D(Basis.IDENTITY,HOOK),Vector3(0.43,1.01,0.43),"归灯绡")
	_hang(bank)

func _hang(bank: RefCounted) -> void:
	hanger.name = "19_灯下悬结"
	hanger.position = HOOK
	hanger.visible = false
	add_child(hanger)
	var cord := B.new(bank)
	# 一股拧绳结在圈足上，口沿向下。铜舌的小坠露出盏口。
	for sign_side in [-1,1]:
		var a := Vector3.ZERO
		for j in range(1,13):
			var t := j/12.0
			var b := Vector3(sign_side*0.0044*sin(TAU*1.5*t),-0.167*t,sign_side*0.0044*cos(TAU*1.5*t))
			cord.rod(M.CEDAR,Color("b94529") if sign_side<0 else Color("f0ae57"),a,b,0.0036,0.0036,6)
			a = b
	cord.spin(M.BRONZE,J.GOLD,-Y*0.171,[[0,0],[0.034,0],[0.037,0.005],[0.017,0.013],[0.01,0.032],[0,0.032]],16)
	cord.band(M.BRONZE,Color("efbc6c"),-Y*0.154,0.017,0.003,16)
	cord.mount(hanger,"并蒂绳扣",Vector3.ZERO,24)
	bell.name = "19_回礼碗铃"
	bell.position = -Y*0.17
	bell.rotation.x = PI
	bell.visibility_range_end = 34.0
	hanger.add_child(bell)
	tongue.name = "19_铃舌"
	tongue.position = -Y*0.18
	hanger.add_child(tongue)
	var drop := B.new(bank)
	drop.rod(M.BRONZE,J.GOLD,Vector3.ZERO,-Y*0.136,0.0036,0.0048,7)
	drop.spin(M.BRONZE,Color("e6af63"),-Y*0.165,[[0,0],[0.011,0.004],[0.017,0.024],[0.012,0.035],[0,0.042]],12)
	drop.band(M.RED,Color("bd4332"),-Y*0.14,0.016,0.0024,12)
	drop.mount(tongue,"铜穗",Vector3.ZERO,24)

func in_reach(p: Vector3) -> bool:
	return p.distance_squared_to(P.HOME)<=REACH*REACH

func focus_point() -> Vector3:
	# 取盏腹为中心，给铜穗下方的回话留出画幅。
	return transform*(HOOK-Y*0.225)

func sync(served: int, last: int, pottery: RefCounted) -> void:
	var now := last if served>0 else -1
	if now==item:
		return
	item = now
	settle()
	hanger.visible = item>=0
	glow.visible = item>=0 and not cheap
	if item<0:
		shade.mesh = skins[0]
		bell.mesh = null
		title = ""
		return
	var form := item >> 1
	var glaze := item & 1
	shade.mesh = skins[1+glaze]
	glow.light_color = TINT[glaze]
	bell.mesh = pottery.bowl(form,glaze,false)
	title = str(P.FIRES[glaze]).get_slice(" · ",1)+str(P.FORMS[form][0])

func detail(low: bool) -> void:
	cheap = low
	glow.visible = item>=0 and not low

func settle() -> void:
	elapsed = DURATION
	hanger.rotation.z = 0.0
	tongue.rotation.z = 0.0

func swing() -> void:
	elapsed = 0.0

func advance(delta: float) -> void:
	if elapsed>=DURATION:
		return
	elapsed += delta
	if elapsed>=DURATION:
		settle()
		return
	# 小角摆，悬点至盏身约 20 厘米。铜舌比盏身短，余摆逐渐收住。
	var fade := exp(-1.33*elapsed)*(1.0-smoothstep(1.95,DURATION,elapsed))
	hanger.rotation.z = 0.24*sin(sqrt(9.81/0.20)*elapsed)*fade
	tongue.rotation.z = -0.15*sin(sqrt(9.81/0.14)*elapsed)*fade
