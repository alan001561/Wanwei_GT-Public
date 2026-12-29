extends SceneTree

const OVEN=preload("res://districts/glass_deep/28_oldoven/module.tscn")
var count:=0
var bad:=[]
var water_strips:=0
var canal_strips:=0
var water_down:=0
func _initialize() -> void:
	run.call_deferred()

func sweep(node:Node) -> void:
	count+=1
	if node is Node3D and not node.transform.is_finite():bad.append("变换非有限值 "+str(node.get_path()))
	if node is MeshInstance3D and (not node.mesh or not node.get_active_material(0)):bad.append("丢失材质 "+str(node.get_path()))
	if node is MultiMeshInstance3D:
		if not node.multimesh.mesh.surface_get_material(0):bad.append("批次缺材质 "+str(node.get_path()))
		for i in node.multimesh.instance_count:
			if not node.multimesh.get_instance_transform(i).is_finite():bad.append("批次变换非有限值 "+str(node.get_path()))
	for sub in node.get_children():sweep(sub)

func water(node:MeshInstance3D,canal:=false) -> void:
	var data:=node.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	# 按实际提交的三角面重读每段清水与白沫。每个断面只能有一处内分点。
	var i:=0
	while i<points.size():
		if tags[i].x!=9.:
			i+=3
			continue
		if i+12>points.size():
			bad.append("水带断面残缺 "+str(node.name))
			return
		var front:Dictionary={}
		var back:Dictionary={}
		var boundary:Dictionary={}
		var inside:Dictionary={}
		var phase:=uv[i].y
		var end_phase:=phase
		for j in range(i,i+12):
			var q:=points[j]
			if tags[j].x!=9.:bad.append("河段材质不连续")
			if j<i+6:boundary[q]=true
			else:inside[q]=true
			if uv[j].y==phase:front[q]=uv[j].x
			else:
				if end_phase!=phase and end_phase!=uv[j].y:bad.append("同一水带尾部里程不连续")
				back[q]=uv[j].x
				end_phase=uv[j].y
		if front.size()!=3 or back.size()!=3 or boundary.size()!=4 or inside.size()!=4:
			bad.append("水带双片未共边 "+str(node.name))
			return
		for row in [front,back]:
			var seam:=0
			for p in row:
				if boundary.has(p) and inside.has(p):
					seam+=1
					if row[p]<=0. or row[p]>=row.values().max():bad.append("白沫压盖水面")
			if seam!=1:bad.append("白沫没有独立分界线")
		var drop:float=front.keys()[0].y-back.keys()[0].y
		if absf(drop)>.0001:
			if (phase-end_phase)*drop<=0.:bad.append("水纹朝上游 "+str(node.name))
			else:water_down+=1
		if canal:
			canal_strips+=1
			if drop<.0029 or drop>.0031:bad.append("村渠水位逆行或跃变")
		water_strips+=1
		i+=12

func run() -> void:
	var district=OVEN.instantiate()
	root.add_child(district)
	await physics_frame
	sweep(district)
	print("28 模块节点 ",count,"，挂点 ",district.anchors().size(),"，实物唯一网格 ",district.bank.active_keys.size())
	print("28 初始实例网格 ",JSON.stringify(district.bank.active_keys.keys()))
	for node in district.land.chunks:
		if String(node.name).begins_with("28_地脉_"):water(node)
	water(district.village.home.get_node("28_回水渠"),true)
	if water_strips<=40 or canal_strips!=40 or water_down<40:bad.append("未读足村渠和峡溪")
	print("28 水带 ",water_strips," 段，村渠 ",canal_strips," 段，顺实测坡度 ",water_down," 段，白沫与水体分面共边")
	for base in district.contact.rock_bases:
		var pos:Vector3=base.p
		pos.y=-228.
		if not base.hits(pos,.32,1.74) or not district.blocked(pos):bad.append("岩脚碰撞遗漏 "+str(pos))
	print("28 谷壁三角面与近地切面凸包 ",district.contact.rock_bases.size()," 组")
	for item in district.village.interiors:
		var path=item.path.duplicate()
		path.reverse()
		path=item.path+path
		var p:Vector3=path[0]
		for q in path:
			p=district.walk(p,q-p,false)
			if p.distance_to(q)>.01:
				bad.append(item.title+" 卡住 "+str(p)+" 至 "+str(q)+" "+district.contact.obstacle(p))
				break
		print("28 ",item.title," 入口 ",path[0]," 离开 ",p)
	for x in bad:printerr(x)
	print("28 区块结构 · 失败 ",bad.size())
	district.free()
	quit(0 if bad.is_empty() else 1)
