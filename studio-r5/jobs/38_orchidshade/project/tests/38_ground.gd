extends SceneTree

## 从实际 ArrayMesh 顶点建立小范围检索，验收树根和路肩。既不使用地坪寻高，也不从种植函数反推高度。
const Module=preload("res://districts/glass_deep/38_orchidshade/module.tscn")
var z
var grid:={}
var falls:={}
var stats:={}
var failures:=[]
var seen:={}
var readback:=0
var overflow:=0

func _initialize():
	call_deferred("_run")

func _bad(label:String):
	if failures.size()<18:
		failures.append(label)
	else:
		overflow+=1

func _key(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/8.),floori(p.z/8.))

func _index():
	for obj in z.get_node("38_谷地").find_children("*","MeshInstance3D",true,false):
		if not str(obj.name).begins_with("38_层理_"):
			continue
		var m:ArrayMesh=obj.mesh
		var name:String=m.surface_get_name(0)
		if name not in ["loam","moss","gneiss","fall","flagstone","cedar","step"]:
			continue
		var v:PackedVector3Array=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for j in range(0,v.size(),3):
			var a:=v[j]
			var b:=v[j+1]
			var c:=v[j+2]
			if name=="fall":
				for k in [a,b,c]:falls[k]=true
				continue
			var det:float=(b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z)
			if absf(det)<.000001:
				continue
			var start:=_key(a.min(b).min(c)-Vector3(.002,0,.002))
			var end:=_key(a.max(b).max(c)+Vector3(.002,0,.002))
			for i in range(start.x,end.x+1):
				for h in range(start.y,end.y+1):
					var k:=Vector2i(i,h)
					if not grid.has(k):
						grid[k]=[]
					grid[k].append([a,b,c,name,det])

func _support(p:Vector3,label:String,accept:Array,limit:float=.002):
	if not stats.has(label):
		stats[label]={"实查":0,"最大高差米":0.,"失配":0}
	var record:Dictionary=stats[label]
	record["实查"]+=1
	var gap:=INF
	for tri in grid.get(_key(p),[]):
		if tri[3] not in accept:continue
		var a:Vector3=tri[0]
		var b:Vector3=tri[1]
		var c:Vector3=tri[2]
		var u:float=((p.x-a.x)*(c.z-a.z)-(p.z-a.z)*(c.x-a.x))/tri[4]
		var v:float=((b.x-a.x)*(p.z-a.z)-(b.z-a.z)*(p.x-a.x))/tri[4]
		if u<-.00035 or v<-.00035 or u+v>1.00035:
			continue
		var y:float=a.y+(b.y-a.y)*u+(c.y-a.y)*v
		gap=minf(gap,absf(p.y-y))
	if is_finite(gap):
		record["最大高差米"]=maxf(record["最大高差米"],gap)
	if gap>limit:
		record["失配"]+=1
		_bad("%s / %s 高差 %.6f 米"%[label,p,gap])

func _rills():
	var strips:Array=z.gallery.channels
	var least:=INF
	var ok:=strips.size()==540
	for i in strips.size():
		var poly:Array=strips[i]
		for p in poly:
			if not falls.has(p):ok=false
		for j in 2:
			var drop:float=poly[3-j].y-poly[j].y
			least=minf(drop,least)
			if i>=10 and poly[j]!=strips[i-10][3-j]:
				ok=false
		if i%5!=0 and (poly[0]!=strips[i-1][1] or poly[3]!=strips[i-1][2]):
			ok=false
		if i<10 and (absf(poly[0].y-.024)>.0001 or absf(poly[1].y-.024)>.0001):
			ok=false
	if not ok or least<=0.:
		_bad("水道顶点、相邻断面或下泄方向异常")
	stats["双股水道"]={"实际条带":strips.size(),"独立顶点":falls.size(),"最小段落差米":least,"落潭接高":.024,"共边与方向":ok and least>0.}

func _road():
	var pages:Dictionary=z.gallery.pages
	var rendered_roots:={}
	var predicted:={}
	for st in z.land.stations:
		for p in st[6]:
			predicted[p]=true
			_support(p,"路树根领落点",["moss"])
	for key in pages:
		z.set_focus(z.O+pages[key][0][0])
		if not z.gallery.current.has(key):
			_bad("焦点未激活园路 "+str(key))
			continue
		var holder:Node3D=z.gallery.current[key]
		seen[key]=true
		for mesh in holder.get_children():
			if mesh is MultiMeshInstance3D:
				var group:MultiMesh=mesh.multimesh
				if not group.mesh.resource_name.begins_with("38_tree"):continue
				for i in group.instance_count:
					var p:=group.get_instance_transform(i).origin
					if p==Vector3.ZERO:continue
					rendered_roots[p]=true
					readback+=1
				continue
			if mesh.mesh.resource_name=="38_lantern_1":
				_support(mesh.position,"路灯底座",["loam"],.012)
				if not z.land.solid(mesh.position):
					_bad("风灯未登记实体 "+str(mesh.position))
			if mesh.mesh.resource_name=="38_herbs_1":
				_support(mesh.position,"坡道草束",["loam"],.012)
	if readback>0:
		for p in predicted:
			if not rendered_roots.has(p):_bad("实例落点与路树不符 "+str(p))
		if rendered_roots.size()!=predicted.size() or readback!=predicted.size():
			_bad("路树实例数量与布设记录不符")
	if seen.size()!=pages.size() or predicted.size()!=2*z.land.stations.size():
		_bad("页面遗漏或路树重复")
	stats["园路"]={"分组":pages.size(),"聚焦检查":seen.size(),"树位":predicted.size(),"引擎回读非零树变换":readback,
		"模拟驱动限制":"驱动未提供实例变换，只报实际坡面与布设点比对" if readback==0 else "已核实实例变换"}

func _letters():
	for i in z.gallery.letters.size():
		var card:MeshInstance3D=z.gallery.letters[i]
		if i not in [7,11]:
			_support(card.position,"地面与桥面手书",["flagstone","loam","gneiss","cedar","step"])
		else:
			_on_table(card,z.Harvest.NOTES[i][1])
	_on_table(z.gallery.changes.book,z.Harvest.NOTES[7][1])
	if z.gallery.letters.size()!=12:_bad("手书数量不符")

func _on_table(card:MeshInstance3D,center:Vector3):
	var box:=card.get_aabb()
	var valid:=true
	for i in 8:
		var p:Vector3=card.transform*box.get_endpoint(i)-center
		if absf(p.x)>.97 or absf(p.z)>.58:valid=false
	var gap:=absf(card.position.y+box.position.y*card.scale.y-.84)
	if not valid or gap>.002:_bad("案边手书越界或离案 "+str(card.position))
	stats["桌面笺与手书"]=stats.get("桌面笺与手书",0)+1

func _run():
	z=Module.instantiate()
	root.add_child(z)
	await physics_frame
	_index()
	_rills()
	_letters()
	for item in z.gallery.trees:
		var p:Vector3=item[0].position
		if p.z< -47.:
			_support(p,"树台与母树",["moss","gneiss"])
		else:
			_support(p,"园内树根",["loam"])
	if stats["树台与母树"]["实查"]!=43 or stats["园内树根"]["实查"]!=26:
		_bad("三层树台、母树或近景树缺失")
	_road()
	for label in stats:
		print("实查 ",label,"　",stats[label])
	print("落点与水道核验　失败 ",failures.size()+overflow,"　",failures.slice(0,6))
	stats["失败"]=failures
	stats["超出显示条数"]=overflow
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.38_isolated"))
	var file:=FileAccess.open("res://.38_isolated/38_last_ground.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(stats,"\t"))
	file.close()
	z.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
