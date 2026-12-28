extends SceneTree

const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
const Views := preload("r5_views.gd")
var district = Scene.instantiate()

func _initialize() -> void:
	call_deferred("measure")

func measure() -> void:
	root.add_child(district)
	district.set_process(false)
	await physics_frame
	await physics_frame
	for distance in [194.0,335.0]:
		var swaps := 0
		district.set_focus(Ring.ORIGIN+Ring.AIM+Vector3.RIGHT*(distance-9))
		for i in 120:
			var t: int = district._tier
			district.set_focus(Ring.ORIGIN+Ring.AIM+Vector3.RIGHT*(distance+0.23*(-1 if i%2 else 1)))
			if t!=district._tier: swaps+=1
		print("阈值米=",distance," 往复120次切档=",swaps)
	district.set_focus(Ring.ORIGIN+Ring.EYE)
	for night in [0.0,1.0]:
		district._clock=0
		district.set_night(night)
		var powers: Array[float] = []
		var jump := 0.0
		var offset := 0.0
		for i in 840:
			district._process(1.0/60.0)
			var e: float = district._lights[0].light_energy
			powers.append(e)
			offset=maxf(offset,absf(e-district._lights[1].light_energy))
			district.set_night(night)
			jump=maxf(jump,absf(e-district._lights[0].light_energy))
		print("夜色=",night," 灯能量区间=",powers.min(),"..",powers.max()," 重设跳变=",jump," 双灯最大差=",offset)
	print("火星秒=",district._embers[0].lifetime)
	read_paths()
	skyline()
	print("R5_COMPARE_COMPLETE")
	quit()

func read_paths() -> void:
	var lights := PackedVector2Array()
	var peak := 0.0
	var near_white := 0
	for key in ["KilnFire","GuideLanterns","FaultHeat"]:
		var mesh: MeshInstance3D = district._local.get_node_or_null(key)
		if not mesh: continue
		var data := mesh.mesh.surface_get_arrays(0)
		var c: PackedColorArray = data[Mesh.ARRAY_COLOR]
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var p := v[i]
			if p.z< -95 and p.x>=35 and p.x<=58:
				var base: Color = c[i]*mesh.get_active_material(0).albedo_color
				peak=maxf(peak,maxf(base.r,base.g))
				if base.r>0.95 and base.g>0.95: near_white+=1
			if p.x<0 or p.x>96 or p.z< -90 or p.z> -58: continue
			if c[i].g>c[i].r*1.15 and p.y>Ring.height(Vector2(p.x,p.z))+0.95:
				lights.append(Vector2(p.x,p.z))
	var stations := 0
	var visible := 0
	var gap := 0.0
	var worst := 0.0
	var path: PackedVector2Array = Ring.paths()[3].points
	for j in range(1,path.size()):
		var n := ceili(path[j-1].distance_to(path[j]))
		for k in n:
			stations+=1
			var q := path[j-1].lerp(path[j],float(k)/n)
			var found := false
			for p in lights:
				if p.distance_squared_to(q)<100:
					found=true
					break
			if found:
				visible+=1
				gap=0
			else:
				gap+=path[j-1].distance_to(path[j])/n
				worst=maxf(worst,gap)
	print("绕行支路10米内青色高灯覆盖=",visible,"/",stations," 最长空档米=",worst)
	print("熔流色输入峰值=",peak," 红绿同时>0.95顶点=",near_white)

func skyline() -> void:
	# 北坡固体上包络，剔除远后景及透明烟雾；只作几何同机位比较。
	var profile := PackedFloat32Array()
	profile.resize(320)
	profile.fill(180.0)
	for label in ["CalderaGround","DragonKilnsAndBasalt","Celadon","KilnFire","CrownRidge"]:
		var mesh: MeshInstance3D = district._local.get_node_or_null(label)
		if not mesh: continue
		var faces := mesh.mesh.get_faces()
		for j in range(0,faces.size(),3):
			var p := faces[j]
			if p.z> -112 or p.z< -192 or absf(p.x)>78: continue
			for k in 3:
				var a := Views.pixel(faces[j+k],"crown")
				var b := Views.pixel(faces[j+(k+1)%3],"crown")
				if is_equal_approx(a.x,b.x): continue
				for x in range(maxi(0,ceili(minf(a.x,b.x))),mini(320,floori(maxf(a.x,b.x))+1)):
					profile[x]=minf(profile[x],lerpf(a.y,b.y,(x-a.x)/(b.x-a.x)))
	var probes := PackedInt32Array()
	for x in range(48,273,8): probes.append(roundi(profile[x]))
	print("北缘包络Y(320x180/53度;x=48..272每8)=",probes)
	print("北缘峰顶Y=",Array(profile.slice(48,273)).min())
