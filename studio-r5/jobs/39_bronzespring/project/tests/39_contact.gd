extends RefCounted

# 测量引擎装配后的网格，检查水流和汤面的实际顶点。此处为接触试验，输入实走另验。
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const K=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")

static func wrong_side(n:MeshInstance3D) -> int:
	var a:Array=n.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var norms:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var faults:=0
	for j in range(0,idx.size(),3):
		var x:=idx[j]
		var y:=idx[j+1]
		var z:=idx[j+2]
		var front:=(points[z]-points[x]).cross(points[y]-points[x])
		if front.dot(norms[x]+norms[y]+norms[z])<=0.:faults+=1
	return faults

static func run(test) -> void:
	var part=test.app.part
	var p=part.palace
	var original:Dictionary=part.snapshot()
	var bad:=0
	for skin in [p.bowl_surface,p.dings[0].pool,p.jet,p.short_jet]:
		bad+=wrong_side(skin)
	test.expect(bad==0,"汤、池面、两股泉流的正面绕序与法向一致，异常 %d"%bad)
	var stream:MeshInstance3D=p.short_jet
	var arrays:Array=stream.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var at:Vector3=p.options.pour.position
	part.set_focus(at)
	var count:=0
	var max_y:=0.
	var min_clear:=INF
	var bottom_faults:=0
	var wet_faults:=0
	var any_miss:=0
	for low in [false,true]:
		part.set_low_detail(low)
		for i in 12:
			var s:Dictionary=K.fresh()
			s.vessel=i
			s.selected=i
			s.mix=2
			s.flow=1+i%2
			s.wet=true
			test.expect(part.restore(s),"空器起始状态 %s"%K.VESSELS[i])
			if not part.kitchen.use("pour"):
				test.expect(false,"无法接泉")
				continue
			part.run_moment(0.)
			var seat:Vector3=p.tray.transform*p.tray_seat
			if seat.distance_to(p.holder.position)>.00003:bottom_faults+=1
			var last_height:=0.
			while part.kitchen.active=="fill":
				part.run_moment(1./60.)
				if not stream.visible:break
				if not p.bowl_surface.visible or p.jet.visible:wet_faults+=1
				var level:float=p.bowl_surface.position.y
				if level<=last_height:wet_faults+=1
				last_height=level
				for j in verts.size():
					if uv[j].y<.999:continue
					# 仅平移在大坐标系中计算，避免毫米误差反复叠加。
					var local:Vector3=(stream.position-p.holder.position)+stream.basis*verts[j]
					max_y=maxf(max_y,absf(level-local.y-.0006))
					min_clear=minf(min_clear,p.bowl_surface.scale.x-Vector2(local.x,local.z).length())
				count+=1
			var parked:Vector3=p.tray.transform*p.tray_seat
			if parked.distance_to(p.fill_position)<.24 or not p.jet.visible or stream.visible:any_miss+=1
			test.expect(part.kitchen.state.water_ml==K.CAPACITY and not stream.visible,"接满切回大股 %d"%i)
	test.expect(count>2600 and max_y<.00005 and min_clear>.001,"十二器两档每帧落水环留在汤面以内")
	test.expect(bottom_faults+wet_faults+any_miss==0,"转臂盏托、汤面单调性与长短流互斥")
	print("接泉接触 · 两档十二器 %d 帧，水流末环在汤面下 0.600 毫米，最大高度误差 %.4f 毫米，最窄径向余量 %.3f 毫米，绕序异常 %d，托座或互斥异常 %d"%[count,max_y*1000.,min_clear*1000.,bad,bottom_faults+wet_faults+any_miss])
	part.set_focus(T.BASE)
	part.set_low_detail(false)
	test.expect(part.restore(original),"接触试验还原新档")
