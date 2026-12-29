extends SceneTree
## 港湾的连续生成剖面与玩家行走的三角网分别测试。
const Terrain=preload("res://districts/glass_tide/modules/02_harbor/harbor_module.gd")
const Relief=preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")

func _initialize() -> void:
	var coast:=Terrain.new()
	coast.build_runtime_mesh=false
	var faults:=0
	for z:float in [52.,64.,76.]:
		var step:=0.
		var grid_step:=0.
		var normal:=0.
		var prev:=Vector3(-490.,0,z)
		var gap:=0.
		for index in range(1,81):
			var p:=prev+Vector3.RIGHT*.5
			step=maxf(step,absf(Relief.floor_height(p)-Relief.floor_height(prev)))
			normal=maxf(normal,Relief.normal_at(prev,.5).angle_to(Relief.normal_at(p,.5)))
			grid_step=maxf(grid_step,absf(coast.floor_height(p)-coast.floor_height(prev)))
			gap=maxf(gap,absf(coast.floor_height(p)-Relief.floor_height(p)))
			prev=p
		print("SEAM z=",z," relief=",step," mesh=",grid_step," angle=",rad_to_deg(normal)," mismatch=",gap)
		if step>.23 or grid_step>.23 or normal>.28 or gap>.29:
			faults+=1
	var deep:=100.
	for offset in range(-48,49):
		var p:=Vector3(-410.,0.,-28.)+Vector3(2.,0.,-3.).normalized()*offset*.5
		deep=minf(deep,minf(-coast.floor_height(p),Relief.water_depth(p)))
	print("CHANNEL width=48 n=97 minimum=",deep)
	if deep<3.:
		faults+=1
	coast.free()
	print("REVIEW ", "PASS" if faults==0 else "FAIL"," west_bank=",faults)
	quit(int(faults!=0))
