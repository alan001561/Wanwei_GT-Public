extends RefCounted
var host:SceneTree
const Works = preload("res://districts/glass_deep/40_bluecloth/40_objects.gd")

func run(tree:SceneTree) -> bool:
	host=tree
	var pool=Works.new()
	var hang:=Node3D.new()
	host.root.add_child(hang)
	var count:=0
	var faces:=0
	var flaws:=PackedStringArray()
	var worst:=0.
	var mismatches:=0
	for id:String in pool.library:
		var entry:Dictionary=pool.library[id]
		var inst:MeshInstance3D=pool.place(hang,id,Vector3((count%8)*5,0,(count/8)*6),.83)
		count+=1
		var bounds:=inst.transform*inst.mesh.get_aabb()
		if not bounds.is_finite() or bounds.get_longest_axis_size()<.05:flaws.append(id+" 包围")
		if not inst.scale.is_equal_approx(Vector3.ONE):flaws.append(id+" 变换")
		if entry.family not in ["lights","silk"] and absf(inst.mesh.get_aabb().position.y)>.0001:flaws.append(id+" 未落地")
		for side:String in ["high","low"]:
			var mesh:ArrayMesh=entry[side]
			var ntri:=0
			var pins:=0
			for j in mesh.get_surface_count():
				var arrays:=mesh.surface_get_arrays(j)
				var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
				var w:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
				var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				var paint:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
				if uv.size()!=pos.size() or w.size()!=pos.size() or normals.size()!=pos.size() or paint.size()!=pos.size(): flaws.append(id+" 通道")
				for n in pos.size():
					if paint[n].a<.5:pins+=1
					if not (pos[n].is_finite() and uv[n].is_finite() and w[n].is_finite() and normals[n].is_finite()):flaws.append(id+" 非有限数")
					worst=maxf(worst,absf(normals[n].length()-1.))
				for k in range(0,idx.size(),3):
					var a:=idx[k]
					var b:=idx[k+1]
					var c:=idx[k+2]
					var winding:=(pos[c]-pos[a]).cross(pos[b]-pos[a]).normalized()
					if winding.dot(normals[a]+normals[b]+normals[c])<-.001:mismatches+=1
					ntri+=1
			faces+=ntri
			if entry.family=="silk" and entry.traits.cut!="umbrella" and pins==0:flaws.append(id+" 固定横撑")
			if ntri!=entry["triangles" if side=="high" else "low_triangles"]:flaws.append(id+" 面数")
		if entry.triangles<=entry.low_triangles:flaws.append(id+" 简化")
	flaws.append_array(pool.ensure_assigned())
	pool.focus(hang,Vector3.ZERO,true,true)
	for entry:Dictionary in pool.mounted:
		if not entry.low:flaws.append(entry.key+" 低档")
	flaws.append_array(pool.ensure_assigned())
	print("40 资源回读　原件 ",count," 高低档总三角 ",faces," 最大单位法线偏差 %.8f"%worst," 反向面 ",mismatches)
	print("40 资源缺陷 ",flaws)
	hang.queue_free()
	await host.process_frame
	return flaws.is_empty() and mismatches==0 and worst<=.0005 and count==38
