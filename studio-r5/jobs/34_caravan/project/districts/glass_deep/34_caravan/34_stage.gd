extends RefCounted
## 局部装配。这里只管理本区网格、碰撞和材质，镜头与输入由宿主持有。
const Routes=preload("34_roads.gd")
const Loom=preload("34_loom.gd")
const GLAZE=preload("34_glaze.gdshader")
const ART:="res://districts/glass_deep/34_caravan/art/34_"
const DIM:=Vector3(0,-9000,0)
const SPAN:=10.0
const LAMP_STATIONS:=[61.,84.,109.,134.,158.,201.,234.]

var coat:=ShaderMaterial.new()
var catalog:={}
var live:={}
var holds:={}
var lights:={}
var plates:={}
var stamps:={}
var stakes: Array[Vector3]=[]
var font:=SystemFont.new()
var _root: Node3D
var _ground
var _sites
var _low:=false
var _returned:=false
var _last_grid:=DIM
var _last_light:=DIM
var _light_frame:=Transform3D.IDENTITY

func _init(root: Node3D,ground,sites) -> void:
	_root=root
	_ground=ground
	_sites=sites
	coat.shader=GLAZE
	coat.resource_name="34_石脊与枣灯"
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC"])
	# 柱脚与装配使用相同的横向放样，离开加载半径后查询也保持一致。
	for i in 2:
		for k in [-1,1]: stakes.append(Routes.ORIGIN+Vector3(5.68*k,0,-28-i*11))
	var e: Dictionary=_ground.net.edges.lamp
	for s in LAMP_STATIONS:
		var n:=(Routes.sample(e,s+1)-Routes.sample(e,s-1)).cross(Vector3.UP).normalized()
		for k in [-1,1]:
			var base: Vector3=Routes.sample(e,s)+n*k*(e.w-.32)
			base.y=_ground.floor_at(base)
			stakes.append(base)

func asset(id: String) -> ArrayMesh:
	if not catalog.has(id):
		var path:=ART+id+".res"
		var mesh:=ResourceLoader.load(path,"ArrayMesh") as ArrayMesh
		if not mesh:
			push_error("34_caravan 缺少母件 "+path)
			return null
		catalog[id]=mesh
	return catalog[id]

func mount(parent: Node3D,id: String,p: Vector3,yaw:=0.,size:=1.) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.mesh=asset(id)
	item.material_override=coat
	item.name="34_"+id+"_%d"%parent.get_child_count()
	item.position=p
	item.rotation.y=yaw
	item.scale=Vector3.ONE*size
	if _low or id.begins_with("lantern"):
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _group(tag: String) -> Node3D:
	var area:=Node3D.new()
	area.name="34_"+tag
	_root.add_child(area)
	live[tag]=area
	lights[tag]=[]
	return area

func _label(parent: Node3D,text: String,p: Vector3,yaw: float) -> void:
	var title:=Label3D.new()
	title.name="34_sign_%d"%parent.get_child_count()
	title.text=text
	title.font=font
	title.font_size=52
	title.pixel_size=.006
	title.modulate=Color("ffe6aa")
	title.outline_modulate=Color("40201b")
	title.outline_size=9
	title.position=p
	title.rotation.y=yaw
	title.visibility_range_end=45
	title.double_sided=false
	parent.add_child(title)

func _lamp(parent: Node3D,key: String,p: Vector3,scale_factor: float) -> MeshInstance3D:
	var lantern:=mount(parent,"lantern_far" if _low else "lantern",p,0,scale_factor)
	lights[key].append([lantern,p-Vector3.UP*.56*scale_factor])
	return lantern

func _hub(tag: String,k: String) -> void:
	var area:=_group(tag)
	_ground.pad_build(area,k,coat,_low)
	_sites.build_bodies(area,k)
	for record in _sites.stores[k]:
		var id: String=record.asset
		if record.when=="delivered" or (_low and record.optional): continue
		if id.begins_with("name:"):
			_label(area,id.trim_prefix("name:"),record.p,record.yaw)
		elif id=="lantern":
			var lamp:=_lamp(area,tag,record.p,record.size)
			if record.when=="returned":
				lamp.name="34_return_light"
				lamp.visible=_returned
				stamps[tag]=lamp
		else:
			mount(area,id,record.p,record.yaw,record.size)
	if k=="yard":
		for i in 2:
			var p:=Routes.ORIGIN+Vector3(0,0,-28-i*11)
			_garland(area,tag,p,Vector3.RIGHT,5.68)
		# 避开四米出生坪。袋装摊后的湿石上有两簇萤伞。
		if not _low:
			for p in [Vector3(-8.17,0,-7.4),Vector3(-7.72,0,-6.32),Vector3(7.89,0,-10.87)]:
				mount(area,"sprig",Routes.ORIGIN+p,.5,.88)
				mount(area,"fern",Routes.ORIGIN+p+Vector3(-.43,0,.24),.4,.94)

func _garland(area: Node3D,tag: String,center: Vector3,right: Vector3,half: float) -> void:
	var span:=Loom.new()
	var prev:=Vector3.ZERO
	for k in [-1,1]:
		var foot: Vector3=center+right*k*half
		var y: float=_ground.floor_at(foot)
		if is_finite(y): foot.y=y
		mount(area,"wick",foot,atan2(-right.z,right.x)+(PI if k==1 else 0.))
		var post:=StaticBody3D.new()
		var holder:=CollisionShape3D.new()
		var cylinder:=CylinderShape3D.new()
		cylinder.height=4.31
		cylinder.radius=.315
		holder.shape=cylinder
		post.collision_layer=2
		post.collision_mask=0
		post.position=foot+Vector3.UP*2.155
		post.add_child(holder)
		area.add_child(post)
	for i in 17:
		var f:=i/8.-1.
		var v:=center+right*f*(half-1.04)+Vector3.UP*(3.43+.33*f*f)
		if i>0: span.tube(prev,v,.021,Color("663a30"),18)
		if i in [2,8,14] or (not _low and i in [5,11]):
			_lamp(area,tag,v,.86 if i==8 else .66)
		prev=v
	span.realize(area,"cord_%d"%area.get_child_count(),coat,2,false)

func _page(tag: String,page: Dictionary) -> void:
	var area:=_group(tag)
	_ground.page_build(area,page,coat,_low)
	if page.edge!="lamp": return
	var e: Dictionary=_ground.net.edges[page.edge]
	for s in LAMP_STATIONS:
		if s<e.arc[page.first] or s>=e.arc[page.last]: continue
		var point:=Routes.sample(e,s)
		var right:=(Routes.sample(e,s+1)-Routes.sample(e,s-1)).cross(Vector3.UP).normalized()
		_garland(area,tag,point,right,e.w-.32)

func _border(tag: String,id: String,opened: bool) -> void:
	var area:=_group(tag)
	_ground.portal_build(area,id,coat)
	var q: Array=Routes.SEAMS[id]
	var p: Vector3=q[0]-q[1]*SPAN
	var axis: Vector3=q[2]
	var wall:=StaticBody3D.new()
	wall.name="34_stop_"+id
	wall.collision_layer=2
	wall.collision_mask=0
	area.add_child(wall)
	var guard:=CollisionShape3D.new()
	var size:=BoxShape3D.new()
	size.size=Vector3(.26,6.98,12) if axis.z==1. else Vector3(12,6.98,.26)
	guard.position=p+q[1]*.13+Vector3.UP*3.49
	guard.shape=size
	wall.add_child(guard)
	var cord:=Loom.new()
	for j in 12:
		var a:=p+axis*(j-6)+Vector3.UP*(1.04+.019*(j-6)*(j-6))
		var b:=p+axis*(j-5)+Vector3.UP*(1.04+.019*(j-5)*(j-5))
		cord.tube(a,b,.056,Color("ad3934"),17,8)
		cord.tube(a-Vector3.UP*.14,b-Vector3.UP*.14,.028,Color("e7ac5d"),18,6)
		if j in [2,10]: _lamp(wall,tag,a,.68)
	cord.realize(wall,"red_braid",coat,2,false)
	var back: Vector3=-q[1]
	_label(wall,"循灯返程",p+back*.14+Vector3.UP*1.79,atan2(back.x,back.z))
	holds[id]=wall
	plates[id]=guard
	gate(id,opened)

func gate(id: String,opened: bool) -> void:
	if holds.has(id):
		holds[id].visible=not opened
		plates[id].disabled=opened
		_last_light=DIM

func return_lamp(enabled: bool) -> void:
	_returned=enabled
	for lamp in stamps.values(): lamp.visible=enabled
	coat.set_shader_parameter("wake",1. if enabled else 0.)
	_last_light=DIM

func _release(tag: String) -> void:
	if tag.begins_with("pass_"):
		var gate_id:=tag.trim_prefix("pass_")
		holds.erase(gate_id)
		plates.erase(gate_id)
	stamps.erase(tag)
	lights.erase(tag)
	var area: Node3D=live[tag]
	live.erase(tag)
	_root.remove_child(area)
	area.queue_free()

func _glow(p: Vector3) -> void:
	if _last_light.distance_squared_to(p)<1.0 and _light_frame==_root.global_transform: return
	_last_light=p
	_light_frame=_root.global_transform
	var nearest:=[DIM,DIM,DIM]
	var d2:=[225.,225.,225.]
	for bunch in lights.values():
		for item in bunch:
			if not item[0].is_visible_in_tree(): continue
			var d:=p.distance_squared_to(item[1])
			for i in 3:
				if d>=d2[i]: continue
				nearest.insert(i,item[1])
				nearest.pop_back()
				d2.insert(i,d)
				d2.pop_back()
				break
	for i in 3:
		coat.set_shader_parameter(["pool_a","pool_b","pool_c"][i],_root.to_global(nearest[i]))

func focus(p: Vector3,low: bool,gates: Dictionary) -> void:
	if _low!=low:
		_low=low
		coat.set_shader_parameter("sparse",low)
		for tag in live.keys(): _release(tag)
		_last_grid=DIM
	if p.distance_squared_to(_last_grid)>36.:
		_last_grid=p
		_last_light=DIM
		var radius:=141. if low else 228.
		var wanted:={}
		# 分页半径包含首尾半页。卸载稍迟，避免在交界来回分配。
		for key in _ground.pages:
			var data: Dictionary=_ground.pages[key]
			var tag: String="way_"+key
			if p.distance_to(data.center)>radius+52.+(20. if live.has(tag) else 0.): continue
			wanted[tag]=true
			if not live.has(tag): _page(tag,data)
		for k in Routes.HUB_RADIUS:
			var tag: String="site_"+k
			if p.distance_to(Routes.SITE[k])>radius+Routes.HUB_RADIUS[k]+(18. if live.has(tag) else 0.): continue
			wanted[tag]=true
			if not live.has(tag): _hub(tag,k)
		for id in Routes.SEAMS:
			if p.distance_to(Routes.SITE[id])>radius+53.: continue
			var tag: String="pass_"+id
			wanted[tag]=true
			if not live.has(tag): _border(tag,id,gates[id])
		for tag in live.keys():
			if not wanted.has(tag): _release(tag)
	_glow(p)
