extends RefCounted
const M = preload("29_mesh.gd")
const Ink = preload("29_ink.gdshader")
const Spring = preload("29_spring.gdshader")
const Silk = preload("29_silk.gdshader")
const NAMES := ["杉木旋纹","青石凿痕","旧鎏铜","黛瓦鱼鳞","草木","透纸灯","泉埠错缝","渠水","回沫","苎绳","青瓷","沉岩","檐影","deep_slate_01","悬瀑","桑皮纸","朱漆"]
const PALETTE := [Color("227494"),Color("c24632"),Color("e8a532"),Color("815182")]
const THREAD := [Color("ffe8aa"),Color("ffe594"),Color("8d382d"),Color("f3cca0")]
var mat := {}
var time := 0.0
var night := 0.0
var wind := 0.53
var low := false
var textiles := []

func _init() -> void:
	for i in NAMES.size():
		var fx := ShaderMaterial.new()
		fx.resource_name = "29_"+NAMES[i] if i!=M.SEAM else NAMES[i]
		fx.shader = Spring if i in [M.WATER,M.FOAM,M.CASCADE] else Ink
		fx.set_shader_parameter("surface",i)
		mat[i] = fx

func update_grade() -> void:
	for m in mat.values():
		m.set_shader_parameter("evening",night)
		m.set_shader_parameter("draft",low)
	for p in textiles:
		if is_instance_valid(p.node):
			p.fx.set_shader_parameter("evening",night)
			p.fx.set_shader_parameter("draft",low)

func unbind_cloth(node: MeshInstance3D) -> void:
	for j in range(textiles.size()-1,-1,-1):
		if not is_instance_valid(textiles[j].node) or textiles[j].node==node:
			textiles.remove_at(j)

func animate(t: float,focus: Vector3,eye: Vector3,flow: float) -> void:
	time = t
	wind = flow
	for i in [M.PATH,M.LEAF,M.LAMP,M.WATER,M.FOAM,M.CASCADE]:
		mat[i].set_shader_parameter("epoch",t)
	mat[M.LEAF].set_shader_parameter("breeze",flow)
	for j in range(textiles.size()-1,-1,-1):
		var p: Dictionary = textiles[j]
		if not is_instance_valid(p.node) or p.node.is_queued_for_deletion():
			textiles.remove_at(j)
			continue
		var fx: ShaderMaterial = p.fx
		var node: MeshInstance3D = p.node
		if not node.is_inside_tree():
			continue
		var tr := node.global_transform
		var mid: Vector3 = tr.origin-Vector3.UP*p.height*0.48
		if focus.distance_squared_to(mid)>62500.0 and p.seen:
			continue
		p.seen = true
		fx.set_shader_parameter("epoch",t+p.phase)
		fx.set_shader_parameter("breeze",flow*(0.87+0.13*sin(t*1.25+p.phase)))
		if p.split:
			var inv := tr.affine_inverse()
			var a: Vector3 = inv*focus
			var b: Vector3 = inv*eye
			var nearest := minf(Vector2(a.x*0.74,a.z).length(), Vector2(b.x*0.74,b.z).length())
			var through := a.z*b.z < 0.0 and minf(absf(a.x),absf(b.x)) < 1.75 and absf(a.z)+absf(b.z)<9.0
			var part := 1.0 if through else 1.0-smoothstep(0.33,1.97,nearest)
			fx.set_shader_parameter("parting",part)

func fabric(parent: Node3D,label: String,at: Vector3,width: float,height: float,pattern: int,dye: int,split: bool=false,wt: float=1.0,damp: float=0.0,folds: int=6) -> MeshInstance3D:
	var fx := ShaderMaterial.new()
	fx.shader = Silk
	fx.resource_name = "29_丝样_%d_%s" % [pattern,label]
	fx.set_shader_parameter("pigment",PALETTE[dye])
	fx.set_shader_parameter("floss",THREAD[dye])
	fx.set_shader_parameter("motif",pattern)
	fx.set_shader_parameter("wet",damp)
	fx.set_shader_parameter("draft",low)
	fx.set_shader_parameter("evening",night)
	fx.set_shader_parameter("weight",wt)
	fx.set_shader_parameter("split_drape",split)
	fx.set_shader_parameter("repeats",Vector2(maxf(2,round(width/0.43)),maxf(2,round(height/0.43))))
	var b := M.new()
	var halves := 2 if split else 1
	var usteps := maxi(9,ceili(float(folds)*5.0/halves))
	var vsteps := 8 if height < 3.0 else 13
	for part in halves:
		var signum := -1.0 if part==0 else 1.0
		var tint := Color(0 if part==0 else 1,1,1)
		var prev := []
		for j in range(vsteps+1):
			var row := []
			var v := float(j)/vsteps
			for i in range(usteps+1):
				var u := (part+float(i)/usteps)/halves
				var phase := u*TAU*folds
				var scallop := sin(phase+v*0.4)
				var x := (u-0.5)*width + (signum*0.011 if split else 0.0)
				var y := -v*height - sin(PI*u)*minf(0.074,width*0.023) + scallop*0.017*v
				var z := (0.042+v*0.024)*scallop + wt*0.041*v*v*cos(phase*0.41)
				row.append(Vector3(x,y,z))
				if j>0 and i>0:
					var du := 1.0/(usteps*halves)
					var dv := 1.0/vsteps
					b.quad(prev[i-1],prev[i],row[i],row[i-1],tint,0,Vector3.BACK,
						[Vector2(u-du,v-dv),Vector2(u,v-dv),Vector2(u,v),Vector2(u-du,v)])
				if j == vsteps and i>0 and height>0.75:
					var a: Vector3 = (row[i-1]+row[i])*0.5
					var stem := a-Vector3.UP*(0.051+0.028*sin(i*4.7))
					var tw := Vector3.RIGHT*minf(0.009,width/usteps*0.136)
					b.quad(a-tw,a+tw,stem+tw*0.5,stem-tw*0.5,tint,0,Vector3.BACK,
						[Vector2(u,1.0),Vector2(u,1.0),Vector2(u,1.04),Vector2(u,1.04)])
			prev = row
	var node := b.create(parent,label,{0:fx},at)
	node.extra_cull_margin = 2.0
	node.set_meta("silk29_pattern",pattern)
	node.set_meta("silk29_dye",dye)
	textiles.append({"node":node,"fx":fx,"split":split,"height":height,"phase":float(pattern)*0.97,"seen":false})
	return node
