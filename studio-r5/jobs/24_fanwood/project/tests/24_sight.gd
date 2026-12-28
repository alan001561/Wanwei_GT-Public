extends SceneTree
## 固定机位、材质、物理视线与场景层级。没有图形设备，不将任何数值当作渲染验收。
const Views=preload("24_views.gd")
const Walk=Views.Walk
const A=Walk.A
const P=Walk.P
const Geo=Walk.Motion.Geo
var g:Walk
var start:=0
var errors:=0
var checks:=0
var pairs:=0
var foliage_hits:=0
var timing:=PackedFloat64Array()
var bounds_count:=0
var transformed:=0
var clipped:=0
var closest:=INF

func _initialize() -> void: call_deferred("_exercise")

func _process(_dt:float) -> bool:
	if start and Time.get_ticks_msec()-start>120000:
		printerr("失败  固定机位检查超时")
		quit(3)
	return false

func _check(ok:bool,label:String) -> void:
	checks+=1
	if ok: return
	if errors<22: printerr("失败  ",label)
	errors+=1

func _key(code:Key,down:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	root.push_input(e,true)

func _tap(code:Key) -> void:
	_key(code,true)
	await physics_frame
	_key(code,false)
	await physics_frame

func _ray(a:Vector3,b:Vector3,mask:=7) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b,mask)
	query.hit_back_faces=true
	return root.world_3d.direct_space_state.intersect_ray(query)

func _lod() -> int:
	var trees:=g.zone.grove
	var count:=0
	for k:Vector2i in trees.nearby:
		var row:Node3D=trees.nearby[k]
		for item:MultiMeshInstance3D in row.get_children():
			count+=item.multimesh.instance_count
			_check(item.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED and item.material_override is ShaderMaterial,"林页渐隐或材质错误")
			var model:=str(item.name).trim_prefix("24_群_")
			if model not in ["crown","bonsai"]: continue
			var far:=item.get_node_or_null(item.visibility_parent) as MultiMeshInstance3D
			if far==null:
				_check(false,"树冠缺失远档 "+model)
				continue
			var overlap:float=item.visibility_range_end-item.visibility_range_end_margin-far.visibility_range_begin-far.visibility_range_begin_margin
			_check(overlap>0. and far.multimesh.instance_count==item.multimesh.instance_count,"近远切换留白或计数不一")
			_check(far.visibility_range_begin==(63. if trees.low else 94.) and far.visibility_range_end==(237. if trees.low else 408.),"低档切换漏页")
			pairs+=1
	return count

func _detail() -> void:
	var z:=g.zone
	var trees:=z.grove
	var old_solid:=trees.solids.size()
	var old_height:=z.floor_height(A.START)
	var initial:=_lod()
	await _tap(KEY_L)
	var low:=_lod()
	_check(z.reduced and trees.low and low<initial and not g.get_node("24_入隙光").shadow_enabled,"演示低配开关")
	_check(z.craft.mats.object.get_shader_parameter("simple") and trees.solids.size()==old_solid and old_height==z.floor_height(A.START),"低配不改变实际树干和地坪")
	await _tap(KEY_N)
	for i in 132: await physics_frame
	var night:float=g.get_node("24_入隙光").light_energy
	_check(z.dim==1. and night<.5 and z.craft.mats.object.get_shader_parameter("night")==1. and z.craft.mats.river.get_shader_parameter("night")==1.,"夜景灯光与水面")
	await _tap(KEY_N)
	for i in 132: await physics_frame
	await _tap(KEY_L)
	var restored:=_lod()
	_check(not z.reduced and initial==restored and z.dim==0. and g.get_node("24_入隙光").light_energy>1.4,"日景或高配未还原")
	print("真实按键  L 切低再恢复  入口近景实例 ",initial," → ",low," → ",restored,"  树干碰撞组始终 ",old_solid,"  N 日夜主光 ",g.get_node("24_入隙光").light_energy," / ",night)
	g.set_physics_process(false)
	z.set_physics_process(false)
	var count:=0
	for row:Array in z.craft.windflags:
		var n:MeshInstance3D=row[2]
		_check(n.basis.x.dot(row[1])>.999 and n.material_override==z.craft.mats.object,"旗尾和风向错位")
		count+=1
	for w:Dictionary in z.land.winds:
		var spot:=z.land.sample(w.road,w.f)
		var controls:=0
		for row:Array in z.craft.windflags:
			if row[0].distance_to(spot.p)<spot.w+1. and row[1].dot(spot.d)>.995: controls+=1
		_check(controls>0,"风口缺导向旗 "+w.name)
		z.set_focus(spot.p)
		trees.update_drafts(spot.p,1.7)
		var bits:Array=trees.drafts[w.id][1]
		var origin:Vector3=bits[5].position
		z.set_low_detail(true)
		trees.update_drafts(spot.p,2.15)
		var sparse:=bits.filter(func(n):return n.visible).size()
		z.set_low_detail(false)
		trees.update_drafts(spot.p,2.15)
		_check(sparse==12 and bits.size()==24 and bits[5].visible and bits[5].position.distance_to(origin)>1.,"孢絮低配、朝向或运动异常 "+w.name)
		await process_frame
	var before:=z.craft.wheel.rotation.z
	z.advance_mill(.3)
	_check(absf(z.craft.wheel.rotation.z-before)>.05 and absf(z.craft.mats.object.get_shader_parameter("gust")-z.bag.wind())<.001,"风磨、旗与叶未同步")
	print("风旗 ",count," 根  六风口首旗对齐  孢絮每段 24/12  林下数量 ",trees.grouped.get("sprout")," 嫩蕨  ",trees.grouped.get("curl")," 卷尖  ",trees.grouped.get("reed")," 水芦  ",trees.grouped.get("leaf_cup")," 叶盏")

func _bounds() -> void:
	var z:=g.zone
	var high:=-INF
	var low:=INF
	for bank:Dictionary in [z.grove.all_far,z.grove.seasonal]:
		for key:Vector2i in bank:
			for model:String in bank[key]:
				var source:AABB=z.craft.models[model].get_aabb()
				for tf:Transform3D in bank[key][model]:
					var box:=tf*source
					box.position+=z.grove.cell_origin(key)
					_check(A.owns(box.position) and A.owns(box.end),"群落越层 "+model)
					high=maxf(high,box.end.y)
					low=minf(low,box.position.y)
					transformed+=1
	for node:MeshInstance3D in z.find_children("*","MeshInstance3D",true,false):
		var mesh:=node.mesh
		if mesh==null: continue
		_check(node.get_active_material(0) is ShaderMaterial,"可见物件缺少自有材质 "+str(node.get_path()))
		var box:=node.global_transform*mesh.get_aabb()
		bounds_count+=1
		_check(box.position.x>=2047.999 and box.end.x<=6144.001 and box.position.z>=-2048.001 and box.end.z<=2048.001 and box.position.y>=-680. and box.end.y< -96.,"岛内包围越界 "+str([node.name,box]))
		high=maxf(high,box.end.y)
		low=minf(low,box.position.y)
	for key:String in z.craft.rooms:
		var roof:MeshInstance3D=z.craft.rooms[key]
		var mesh:=roof.mesh
		_check(absf(mesh.get_aabb().position.y)<.002,"柱脚离地 "+key)
		for x in [-4.2,4.2]:
			for side in [-3.5,3.5]:
				var p:=roof.to_global(Vector3(x,0,side))
				var hit:=_ray(p+Vector3.UP*.11,p-Vector3.UP*.11,1)
				_check(not hit.is_empty() and absf(hit.position.y-p.y)<.002,"柱脚不接地 "+key)
	var desk:MeshInstance3D=z.craft.objects.bench
	_check(absf(z.craft.supper.position.y-.84)<.002 and absf(desk.mesh.get_aabb().position.y)<.009,"桌足或盘底接触")
	print("包围与接触  旋转群落实例 ",transformed,"  单体网格 ",bounds_count,"  高程 %.3f 至 %.3f  十一屋 44 柱脚  桌足及盘底抽查"%[low,high])

func _leaf_count(camera:Vector3,eye:Vector3) -> int:
	var n:=0
	var z:=g.zone
	for key:Vector2i in z.grove.seasonal:
		var center:Vector3=z.grove.cell_origin(key)
		if Geo.flat(eye-center).length()>85.: continue
		for model in ["crown","bonsai"]:
			if not z.grove.seasonal[key].has(model): continue
			var mesh:Mesh=z.craft.models[model]
			var arr:=mesh.surface_get_arrays(0)
			var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
			var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var tag:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
			for tf:Transform3D in z.grove.seasonal[key][model]:
				var inv:=tf.affine_inverse()
				var a:=inv*(camera-center)
				var b:=inv*(eye-center)
				if mesh.get_aabb().intersects_segment(a,b)==null: continue
				for j in range(0,ids.size(),3):
					if roundi(tag[ids[j]].x) not in [3,4]: continue
					if Geometry3D.segment_intersects_triangle(a,b,points[ids[j]],points[ids[j+1]],points[ids[j+2]])!=null: n+=1
	return n

func _canopy() -> void:
	# 在实树周围转动实际镜头，找到叶片切过视线且木质部分没有遮人的位置。
	var found:=false
	var before:=g.motor.recovery_count
	var spot:=Vector3.ZERO
	for row in [[-6.55,-33.],[-9.1,-13.6],[12.,-9.3],[7.6,13.7],[6.5,-38.]]:
		if found: break
		var tree:=A.START+Vector3(row[0],0,row[1])
		for j in 18:
			if found: break
			var dir:=Vector3(cos(TAU*j/18.),0,sin(TAU*j/18.))
			spot=tree+dir*3.52
			spot.y=g.zone.floor_height(spot)
			if not spot.is_finite() or g.zone.blocked(spot): continue
			g.motor.reseat(spot)
			g.pitch=-.86
			g.distance=7.4
			g.yaw=atan2(-dir.x,-dir.z)+.19
			g._aim(0.,true)
			var eye:=g.motor.feet+Vector3.UP*1.33
			var eye_cam:=g.camera.position
			var hits:=_leaf_count(eye_cam,eye)
			if hits<1 or not _ray(eye_cam,eye).is_empty(): continue
			foliage_hits=hits
			_check(g.zone.craft.mats.object.get_shader_parameter("observer").distance_to(eye)<.001,"叶幕观察点错误")
			_check(g.zone.craft.mats.object.shader.code.contains("if(shade_dots(FRAGCOORD.xy)>opacity) {discard;}"),"本区叶幕材质未接入")
			print("实树标尺视线  足点 ",spot,"  相机 ",eye_cam,"  转向 ",g.yaw,"  俯仰 ",g.pitch,"  穿过叶片三角形 ",hits,"  无木质遮挡  透视效果待真绘")
			found=true
	_check(found and before==g.motor.recovery_count,"未找到树冠穿视用例或发生意外恢复")

func _turns() -> void:
	for i in [6,7,8,9,10]:
		Views.set_view(g,i,0)
		var eye:=g.motor.feet+Vector3.UP*1.42
		for frame in 96:
			g.yaw=frame*TAU/96.
			g.pitch=-.52+.60*sin(frame*TAU/48.)
			g.distance=6.9
			var clock:=Time.get_ticks_usec()
			g._aim(1./60.,false)
			g._refresh()
			timing.append((Time.get_ticks_usec()-clock)*.001)
			var eye_cam:=g.camera.global_position
			var ray:=_ray(eye,eye_cam)
			_check(ray.is_empty() and eye_cam.is_finite() and eye.distance_to(eye_cam)>.14,"转角穿过实体 "+Views.NAMES[i]+" "+str(frame))
			closest=minf(closest,eye.distance_to(eye_cam))
			if g.retract<6.5: clipped+=1
	_check(clipped>0,"转角未实际触发收镜")
	timing.sort()
	print("急转与收镜  视线 ",timing.size(),"  收镜 ",clipped,"  最近 %.4f 米  镜头及提示 CPU 耗时中位 %.4f 毫秒  P95 %.4f 毫秒  无显示帧时"%[closest,timing[timing.size()/2],timing[ceili(timing.size()*.95)-1]])

func _exercise() -> void:
	start=Time.get_ticks_msec()
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	await physics_frame
	await physics_frame
	await _detail()
	_bounds()
	var base:=g.zone.snapshot()
	for i in Views.NAMES.size():
		Views.stage(g,i,base)
		var original:=Transform3D.IDENTITY
		for mode in Views.MODES.size():
			var target:=Views.set_view(g,i,mode)
			var pose:=g.camera.global_transform
			var foot:=g.motor.feet
			_check(g.motor.recovery_count==0 and not g.zone.blocked(foot) and g.camera.is_position_in_frustum(target),"机位落点或目标错误 "+Views.NAMES[i])
			_check(_ray(pose.origin,foot+Vector3.UP*1.42).is_empty(),"视线遮挡 "+Views.NAMES[i])
			if mode==0:
				original=pose
				var hit:=_ray(pose.origin,target)
				var where:="无遮拦" if hit.is_empty() else str(hit.collider.get_parent().name)
				print("机位  %02d  "%i,Views.NAMES[i],"  脚点 ",foot,"  相机 ",pose.origin,"  靶 ",target,"  靶向首次物理命中 ",where)
				if i in [0,1,3,4,5,6,8,9,10]: _check(hit.is_empty(),"关键靶点遮挡 "+Views.NAMES[i])
				if i==6:
					_check(_leaf_count(pose.origin,foot+Vector3.UP*1.33)>0,"总控树冠机位未穿过叶片")
				if i==4:
					_check((-pose.basis.z).dot(g.get_node("24_入隙光").global_basis.z)>.77,"逆光机位背离主光")
			else: _check(original.is_equal_approx(pose),"高低档或明暗换机位 "+Views.NAMES[i])
			if i==8: _check(g.zone.bag.grinding and g.zone.craft.powder.visible,"磨盘机位没有在磨")
			if i==9: _check(g.zone.bag.cooked==1 and g.zone.craft.fresh.visible and g.zone.craft.steam_signal.visible,"开笼机位未出饼")
			if i==10: _check(g.zone.bag.served and g.zone.craft.supper.visible,"留席机位没上桌")
			if i==11: _check(g.zone.bag.read.has("glow") and g.zone.craft.fireflies.is_visible_in_tree(),"夜灯未真亮")
			await process_frame
	_canopy()
	_turns()
	g.queue_free()
	await process_frame
	await process_frame
	print("视点汇总  断言 ",checks,"  失败 ",errors,"  同机位 ",Views.NAMES.size()," × ",Views.MODES.size(),"  近远树父级配对检查 ",pairs,"  实树穿叶 ",foliage_hits,"  引擎静态内存峰值字节 ",OS.get_static_memory_peak_usage())
	if errors==0: print("24_fanwood 视点通过")
	quit(0 if errors==0 else 1)
