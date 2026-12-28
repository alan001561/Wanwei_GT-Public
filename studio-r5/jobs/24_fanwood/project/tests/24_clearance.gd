extends SceneTree
## 不参与行走碰撞的岩体也不能穿过玩家。对可见三角形做轴线与肩线相交检查。
const Views=preload("24_views.gd")
const Walk=Views.Walk
const A=Walk.A
const Geo=Walk.Motion.Geo
const P=Walk.P
var g:Walk
var start:=0
var mesh_faces:Dictionary={}
var index:Dictionary={}
var count:=0
var candidates:=0
var segments:=0
var tests:=0
var hits:Dictionary={}
var issues:=0

func _initialize() -> void: call_deferred("_run")

func _process(_dt:float) -> bool:
	if start and Time.get_ticks_msec()-start>60000:
		printerr("失败  街巷净空核验超时")
		quit(3)
	return false

func _check(ok:bool,msg:String) -> void:
	if ok: return
	issues+=1
	if issues<24: printerr("失败  ",msg)

func _bucket(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/26.),floori(p.z/26.))

func _cache() -> void:
	var grove:=g.zone.grove
	for k:Vector2i in grove.all_far:
		for style:String in ["crag","scree","flowstone"]:
			if not grove.all_far[k].has(style): continue
			var mesh:Mesh=g.zone.craft.models[style]
			if not mesh_faces.has(style): mesh_faces[style]=mesh.get_faces()
			for tf:Transform3D in grove.all_far[k][style]:
				tf.origin+=grove.cell_origin(k)
				var box:=tf*mesh.get_aabb()
				var lo:=_bucket(box.position)
				var hi:=_bucket(box.end)
				var record:=[count,style,tf.affine_inverse(),box,tf.origin]
				count+=1
				for x in range(lo.x,hi.x+1):
					for y in range(lo.y,hi.y+1):
						var cell:=Vector2i(x,y)
						if not index.has(cell): index[cell]=[]
						index[cell].append(record)

func _segment(a:Vector3,b:Vector3,label:String) -> void:
	segments+=1
	var lo:=_bucket(a.min(b))
	var hi:=_bucket(a.max(b))
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for record:Array in index.get(Vector2i(x,y),[]):
				if hits.has(record[0]): continue
				var box:AABB=record[3]
				if box.intersects_segment(a,b)==null: continue
				candidates+=1
				var src:Vector3=record[2]*a
				var dst:Vector3=record[2]*b
				var faces:PackedVector3Array=mesh_faces[record[1]]
				for i in range(0,faces.size(),3):
					tests+=1
					var hit=Geometry3D.segment_intersects_triangle(src,dst,faces[i],faces[i+1],faces[i+2])
					if hit==null: continue
					hits[record[0]]=true
					_check(false,"岩面挡路 "+str([label,record[1],record[4],record[2].affine_inverse()*hit]))
					break

func _roads() -> void:
	var land:=g.zone.land
	for road:Dictionary in land.roads:
		var road_name:String=road.a+"→"+road.b
		var points:=land.polyline(road.a,road.b)
		for i in points.size()-1:
			var a:=points[i]
			var b:=points[i+1]
			var cross:=Geo.side(Geo.flat(b-a).normalized())
			for h in [.12,1.12,1.77]:
				for offset in [-1.5,0.,1.5]:
					var shift:Vector3=cross*offset+Vector3.UP*h
					_segment(a+shift,b+shift,road_name)
	for i in Views.NAMES.size():
		var target:=Views.set_view(g,i,0)
		_segment(g.camera.position,target,Views.NAMES[i])
	print("无碰撞岩面  实例 ",count,"  31 路三层三线与机位  线段 ",segments,"  粗筛 ",candidates,"  三角判交 ",tests,"  相交物件 ",hits.size())

func _stops() -> void:
	var z:=g.zone
	var b:=z.bag
	var sides:=0
	var no_wall:=0
	var collected:=0
	var displayed:=0
	var base:=z.snapshot()
	for id:String in P.STOPS:
		var target:=P.point(id)
		var reachable:=0
		var which:=Vector3.INF
		for i in 24:
			var dir:=Vector3(cos(TAU*i/24.),0,sin(TAU*i/24.))
			var here:=target+dir*(2.73 if id=="bench" else 2.11)
			if not z.blocked(here) and z.near(here)==id:
				which=here
				reachable+=1
				sides+=1
		_check(reachable>0,"没有可接触的站位 "+id)
		if not which.is_finite(): continue
		_check(not z._reachable(which+Vector3.UP*1.7,id),"悬空交互 "+id)
		no_wall+=1
		if z.craft.objects[id].is_visible_in_tree(): displayed+=1
		if P.kind(id)=="harvest":
			var start_grain:=b.grain
			z.interact(which)
			z.interact(which)
			_check(b.grain==start_grain+2 and not z.craft.sheaves[id].visible,"采穗防重或外观 "+id)
			collected+=1
			print("穗簇触点  ",id,"  ",P.STOPS[id][3],"  有效方向 ",reachable,"  新增 ",b.grain-start_grain)
	_check(collected==8 and b.grain==16 and b.picked.size()==8,"全区穗簇")
	_check(no_wall==25 and displayed==25,"实物数量或半空拦截")
	var trial:=z.snapshot()
	z.restore(base)
	_check(z.bag.grain==0 and z.craft.sheaves.values().all(func(node):return node.visible),"另一份初始数据可以复原八簇")
	z.restore(trial)
	_check(z.bag.grain==16 and z.craft.sheaves.values().all(func(node):return not node.visible),"收穗状态恢复")
	print("工位方向抽查  25 件实物  每件 24 向  可达 ",sides,"  悬空拒绝 ",no_wall,"  八处双击只收 16 把  不计道路里程")

func _run() -> void:
	start=Time.get_ticks_msec()
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	await physics_frame
	await physics_frame
	g.set_physics_process(false)
	g.zone.set_physics_process(false)
	_cache()
	print("层崖退让  调整 ",g.zone.grove.setbacks,"  最大平移 %.3f 米  原模型不缩放  路床不偏移"%g.zone.grove.furthest)
	_roads()
	_stops()
	g.queue_free()
	await process_frame
	await process_frame
	print("净空汇总  异常 ",issues)
	if not issues: print("24_fanwood 净空通过")
	quit(0 if not issues else 1)
