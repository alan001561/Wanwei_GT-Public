extends SceneTree

## 运行时对象与网格的独立回读。没有真实画面时不以层级、材质或文字色值代替视觉通过。
const Demo=preload("res://demo/38_guest.tscn")
const Land=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
const O:=Land.ORIGIN
var g
var z
var errors:=[]
var counts:={}
var vertices:=0
var low:=Vector3.INF
var high:=-Vector3.INF
var mats:={}
var used:={}
var kinds:={}

func _initialize():
	call_deferred("_begin")

func check(ok:bool,label:String,detail:String=""):
	print("通过  " if ok else "失败  ",label,"　",detail)
	if not ok:errors.append(label)

func _material(mesh:Mesh,key:String):
	for j in mesh.get_surface_count():
		var mat:=mesh.surface_get_material(j)
		if mat==null:
			errors.append(key+" /未指定材质")
			continue
		mats[mat.resource_name]=true
		if mat is ShaderMaterial:
			if mat.shader==null or mat.shader.code.length()<150:
				errors.append(key+" /着色器缺失")
			elif mat.resource_name!="38_墙脚与根际" and (mat.get_shader_parameter("albedo_sheet")==null or mat.get_shader_parameter("grain_sheet")==null):
				errors.append(key+" /纹理引用缺失")

func _mesh(node:Node3D,mesh:Mesh):
	if mesh==null:
		errors.append(str(node.name)+" /空网格")
		return
	var key:=mesh.resource_name
	if key=="":
		key=str(node.name)
	_material(mesh,key)
	var cls:=key.replace("38_","")
	if z.forms.catalog.has(cls):
		used[cls]=true
		kinds[z.forms.catalog[cls].label]=true
		return
	if not key.begins_with("38_层理"):
		return
	for j in mesh.get_surface_count():
		var v:PackedVector3Array=mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]
		for p in v:
			low=low.min(p)
			high=high.max(p)
			vertices+=1
			if not p.is_finite():
				errors.append(key+" /非有限数坐标")

func _scene():
	for n in z.find_children("*","MeshInstance3D",true,false):
		_mesh(n,n.mesh)
	for n in z.find_children("*","MultiMeshInstance3D",true,false):
		_mesh(n,n.multimesh.mesh)

func _recognize_all():
	# QA 单独实例化归档模型，和可玩场景统计严格分开。
	var total:=0
	var fail:=[]
	var refs:={}
	var obj:=MeshInstance3D.new()
	obj.visible=false
	z.add_child(obj)
	for key in z.forms.catalog:
		var m:ArrayMesh=z.forms.mesh(key)
		obj.mesh=m
		_material(m,key)
		var triangles:=0
		for i in m.get_surface_count():
			triangles+=m.surface_get_array_index_len(i)/3
		var meta:Dictionary=z.forms.catalog[key]
		if triangles!=int(meta.triangles):
			fail.append(key+" /面数")
		total+=triangles
		var span:=obj.get_aabb().size
		var size:=Vector3(meta.max[0]-meta.min[0],meta.max[1]-meta.min[1],meta.max[2]-meta.min[2])
		if span.distance_to(size)>.00012:
			fail.append(key+" /包围")
		refs[key]=true
	obj.free()
	check(fail.is_empty(),"引擎逐个实例化归档对象","%d 网格 / %d 三角面 / %s"%[refs.size(),total,fail])
	counts["QA专用网格数"]=refs.size()
	counts["QA几何总面数"]=total

func _footing():
	var found:=[]
	var contacts:=0
	for item in z.gallery.work:
		if item[1] not in ["shop0","shop1","shop2","shop3","table","wash","cut","scaffold","sun","lantern"]:
			continue
		var instance:MeshInstance3D=item[0]
		var box:=instance.get_aabb()
		var ground:float=z.land.at(instance.position)
		var bottom:=instance.position.y+box.position.y*instance.scale.y
		contacts+=1
		if not is_finite(ground) or bottom>ground+.035 or bottom<ground-.1:
			found.append([item[1],instance.position,bottom,ground])
	check(found.is_empty(),"铺基、灯座、案脚与采架原点接地","%d 处 / %s"%[contacts,found])
	for i in 4:
		var c:Vector3=Land.SHOP[i]
		var ok:=true
		for j in range(-6,7):
			var q:Vector3=c+Vector3(j*.25,0,3.42).rotated(Vector3.UP,Land.ROT[i])
			ok=ok and is_finite(z.land.at(q)) and not z.land.solid(q)
		check(ok,"第 %d 间铺正门中央净宽三米"%(i+1))

func _occlusion(from:Vector3,to:Vector3,exempt:Node3D) -> Array:
	# 用演示近景的原三角查一个实际视线，不创建纹理或运行绘图器。
	var hits:=[]
	for item in z.gallery.hall.find_children("*","MeshInstance3D",true,false):
		if item==exempt or not item.is_visible_in_tree() or item.mesh==null or item in z.gallery.visiting:
			continue
		var xform:Transform3D=item.global_transform.affine_inverse()
		var p:=xform*(O+from)
		var q:=xform*(O+to)
		if item.get_aabb().intersects_segment(p,q)==null:
			continue
		for j in item.mesh.get_surface_count():
			var a:Array=item.mesh.surface_get_arrays(j)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var ix=a[Mesh.ARRAY_INDEX]
			if ix==null:
				continue
			for h in range(0,ix.size(),3):
				var hit=Geometry3D.segment_intersects_triangle(p,q,v[ix[h]],v[ix[h+1]],v[ix[h+2]])
				if hit!=null:
					hits.append([str(item.name),item.mesh.surface_get_name(j)])
					break
	return hits

func _visibility():
	for row in [["peach",Vector3(0,1.5,0)],["peach",Vector3(1.47,1.5,-6.88)],["pear",Vector3(-6.,4.05,-15.65)]]:
		var obj:MeshInstance3D=z.gallery.changes[row[0]]
		var target:=obj.position-Vector3.UP*(.183 if row[0]=="peach" else .224)
		var occ:=_occlusion(row[1],target,obj)
		check(occ.is_empty(),"从 %s 到 %s 果腹的网格视线"%[row[1],row[0]],str(occ))

func _camera():
	var problem:=[]
	var short:=0
	var n:=0
	g.arm=4.6
	for p in [Vector3(1.53,0,-10.93),Vector3(5.,0,-11.58),Vector3(0,0,-32),Vector3(0,4.65,-32),Vector3(-6,2.55,-16.5)]:
		g.foot=O+p
		g.refresh(true)
		for pitch in [-.84,-.33,.05,.48]:
			for j in 24:
				g.tilt=pitch
				g.yaw=j*PI*11./12.
				g._camera(1.)
				var q:Vector3=g.eye.position-O
				var ground:float=z.floor_height(g.eye.position)
				if z.land.lens_solid(q) or (is_finite(ground) and g.eye.position.y-ground<.063):
					problem.append([p,pitch,j,q])
				if g.shoulder<4.51:
					short+=1
				n+=1
	check(short>0 and problem.is_empty(),"柱边、案前、桥上下及架面急转相机","%d 个视向，收臂 %d 次，异常 %s"%[n,short,problem.slice(0,3)])
	counts["相机检测"]={"视向":n,"收臂":short,"异常数":problem.size()}
	g.arm=0.
	g.foot=O
	g.refresh(true)

func _lum(a:Color) -> float:
	return a.srgb_to_linear().get_luminance()

func _ratio(fg:Color,bg:Color) -> float:
	return (maxf(_lum(fg),_lum(bg))+.05)/(minf(_lum(fg),_lum(bg))+.05)

func _gui():
	var vals:=[]
	for pair in [[g.hud.MIST,g.hud.EMBER],[g.hud.INK,g.hud.PAPER],[g.hud.MOSS,g.hud.PAPER],[g.hud.EMBER,g.hud.PAPER],[Color(1.,.995,.95),Color(.015,.051,.045)]]:
		vals.append(snappedf(_ratio(pair[0],pair[1]),.01))
	check(vals.min()>=4.5,"实色文本对比度，动态背景待实机复看",str(vals))
	counts["文字实色比"]=vals
	var strong:=[_ratio(Color.WHITE,g.hud.RED_INK),_ratio(Color(.016,.052,.049),g.hud.PAPER),_ratio(Color(1.,.995,.95),Color(.015,.051,.045))]
	check(strong.min()>=7.,"高对比焦点、手札底色和描边","最小 %.2f"%strong.min())
	counts["高对比实色比"]=strong
	var f:Font=g.hud.body
	var sample:="花阴百果园蜜脯晴雨桥下霜果"
	var absent:=""
	for j in sample.length():
		if not f.has_char(sample.unicode_at(j)):
			absent+=sample[j]
	check(absent.is_empty(),"当前系统字体抽查","缺字 "+absent)
	var unfit:=[]
	g.foot=O+Vector3(1.51,0,-6.93)
	g.refresh(true)
	var touches:=0
	for size in [Vector2i(1440,810),Vector2i(1010,740),Vector2i(1760,810)]:
		g.hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
		g.hud.size=size
		for mode in ["","menu","map","finished"]:
			g.overlay=mode
			g.touch=true
			g.strong_ink=true
			g.hud.queue_redraw()
			await process_frame
			await process_frame
			var rs:=[]
			var actions:=[]
			for entry in g.hud.hits:
				var r:Rect2=entry[0]
				actions.append(entry[1])
				if not Rect2(Vector2.ZERO,Vector2(size)).encloses(r) or r.size.y<44.:
					unfit.append([size,mode,r])
				for prior in rs:
					if prior.intersects(r):
						unfit.append([size,mode,"热区重叠"])
				rs.append(r)
			if g.hud.hits.is_empty():
				unfit.append([size,mode,"无热区"])
			if mode=="":
				if KEY_E in actions and KEY_SHIFT in actions and g.hand.get("id","")=="38_orchidshade/peach":
					touches+=1
				else:
					unfit.append([size,"缺少近果交互或快跑键"])
	check(unfit.is_empty() and touches==3,"三种逻辑视口、四种界面触控热区","近桃与快跑同屏 %d 组，异常 %s"%[touches,str(unfit)])
	counts["近果同时出现触控与快跑的视口数"]=touches
	var audio_ok:=true
	for key in ["grove","brook","rain","song"]:
		var wav:AudioStreamWAV=g.audio.channels[key].stream
		audio_ok=audio_ok and wav.loop_end*2==wav.data.size() and wav.loop_begin==0 and not wav.stereo and wav.mix_rate==22050
	check(audio_ok,"四路循环点与 PCM 单声道长度相符")

func _begin():
	g=Demo.instantiate()
	g.test_mode=true
	root.add_child(g)
	z=g.zone
	await physics_frame
	_scene()
	check(low.x>=-2048. and high.x<=2048. and low.z>=-2048. and high.z<=2048. and (low.y+O.y)>=-680. and (high.y+O.y)< -96.,"实际静态网格均在本侧","%d 顶点，岛内米 %s 至 %s"%[vertices,low+O,high+O])
	var ok:=true
	for cell in z.forms.pages:
		ok=ok and cell.x>=56 and cell.x<=71 and cell.y>=8 and cell.y<=23
	check(ok,"地形寻址所有权","实际占用 %d 个分组地址，不代表实做面积"%z.forms.pages.size())
	_footing()
	_visibility()
	_camera()
	for k in [1,0]:
		var d:Dictionary=z.snapshot()
		d.season=k
		z.restore(d)
		for low_mode in [false,true]:
			z.set_low_detail(low_mode)
			for tree in z.gallery.trees:
				var p:Vector3=tree[0].position
				if p.length()>52.:continue
				z.set_focus(O+p+Vector3(1.,0.,1.))
				for j in [0,1]:
					_mesh(tree[j],tree[j].mesh)
			for item in z.gallery.work:
				_mesh(item[0],item[0].mesh)
			for insect in z.gallery.visiting:
				_mesh(insect,insect.mesh)
			for gate in z.gates_visual.values():
				_mesh(gate,gate.mesh)
	z.set_focus(O)
	z.set_low_detail(false)
	counts["园内实体网格键"]=used.keys()
	counts["园内对象名"]=kinds.keys()
	counts["材质名"]=mats.keys()
	counts["地形寻址数"]=z.forms.pages.size()
	counts["地形顶点数"]=vertices
	counts["地形岛内最小"]=str(low+O)
	counts["地形岛内最大"]=str(high+O)
	_recognize_all()
	await _gui()
	print("运行时结构检查　异常 ",errors.size(),"　",errors.slice(0,7))
	counts["失败"]=errors
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.38_isolated"))
	var file:=FileAccess.open("res://.38_isolated/38_last_structure.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(counts,"\t"))
	file.close()
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
