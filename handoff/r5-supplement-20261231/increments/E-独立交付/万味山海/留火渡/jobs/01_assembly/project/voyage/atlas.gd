extends Control
## 航道图和近岸图共用船舶的测深数据；不把地址方格当成陆地。
const RELIEF=preload("res://voyage/relief.gdshader")
const WIDTHS:=[34816.0,8192.0,1024.0,256.0,84.0]
const BARS:=[5000,1000,200,50,10]
const EDGE:=520.0
const JADE:=Color("89ddc7")
const GOLD:=Color("ffd18b")
const INK:=Color("0a2933")
var level:=0
var center:=Vector2.ZERO
var chart
var game
var paper: ColorRect
var relief: ShaderMaterial
var zone:=Vector2i(-99,-99)
var local: Image
var chart_texture: ImageTexture
var waiting: Array[Vector2i]=[]
var lines: Array[PackedVector3Array]=[]
var sites: Array[Dictionary]=[]
var primed:=false
var sunken:=false
var streets: Node3D
var houses: Array=[]
var labels:Array[Rect2]=[]

func _ready() -> void:
	chart=get_parent()
	game=chart.scene
	size=Vector2.ONE*EDGE
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	paper=ColorRect.new()
	paper.show_behind_parent=true
	paper.mouse_filter=MOUSE_FILTER_IGNORE
	paper.size=size
	paper.color=INK
	add_child(paper)
	relief=ShaderMaterial.new()
	relief.shader=RELIEF
	streets=game.island.get_module_by_id("03")
	for house in streets._read("buildings").buildings:
		var f:=Vector2(house.position[0],house.position[1])
		var side:=Vector2.RIGHT.rotated(-house.yaw)*float(house.width)*.5
		var depth:=Vector2.UP.rotated(-house.yaw)*float(house.depth)
		houses.append({"name":house.name,"entrance":house.entrance,"front":f,
			"corners":[f-side,f+side,f+side+depth,f-side+depth]})
	for i in game.trips.size():
		lines.append(game.Navigation.outbound(game.sea.route_manifest(),i,game.MOORING))
	for a: Dictionary in game.island.anchors():
		if a.kind in ["door","entrance","dock","imprint","arrival","summit","spawn","marker"] or a.id.ends_with("/door"):
			sites.append(a)

func reset() -> void:
	zone=Vector2i(-99,-99)
	waiting.clear()
	paper.material=null
	primed=false

func zoom(step: int) -> void:
	level=clampi(level+step,0,WIDTHS.size()-1)
	update_center()

func update_center() -> void:
	center=Vector2.ZERO if level==0 else Vector2(game.pos.x,game.pos.z)
	if chart.roster:
		var pin:Vector3=game.neighbors.feet[chart.selected]
		center=Vector2(pin.x,pin.z)
	relief.set_shader_parameter("focus",center)
	relief.set_shader_parameter("span",WIDTHS[level])
	relief.set_shader_parameter("detail",level>=2)
	queue_redraw()

func _process(_dt: float) -> void:
	if not visible:
		return
	update_center()
	var sea=game.soundings
	if not sea.active or DisplayServer.get_name()=="headless":
		return
	if not primed:
		var base:=Image.create_from_data(513,513,false,Image.FORMAT_RF,PackedFloat32Array(Array(sea.grid)).to_byte_array())
		relief.set_shader_parameter("depths",ImageTexture.create_from_image(base))
		paper.material=relief
		primed=true
	if level<2:
		return
	var cell:Vector2i=sea.cell(center.x,center.y)
	if cell!=zone:
		zone=cell
		sunken=false
		local=Image.create_empty(1281,1281,false,Image.FORMAT_RF)
		local.fill(Color(-1000000.0,0,0))
		waiting.clear()
		for z in range(-2,3):
			for x in range(-2,3):
				var key:=zone+Vector2i(x,z)
				if sea.kind_at(key) in [sea.SITE,sea.APRON]:
					waiting.append(key)
		waiting.sort_custom(func(a,b):return a.distance_squared_to(zone)>b.distance_squared_to(zone))
		relief.set_shader_parameter("local_origin",Vector2(zone-Vector2i(66,66))*256)
		chart_texture=ImageTexture.create_from_image(local)
		relief.set_shader_parameter("shoals",chart_texture)
	if waiting.is_empty():
		return
	# 不冲掉领航器的九块常驻缓存，逐帧补入近岸等深线。
	for i in mini(3,waiting.size()):
		var key:Vector2i=waiting.pop_back()
		var tile:PackedInt32Array=sea._verified(sea.tile_path(key),257*257)
		if tile.is_empty():
			sunken=true
			continue
		var patch:=Image.create_from_data(257,257,false,Image.FORMAT_RF,PackedFloat32Array(Array(tile)).to_byte_array())
		local.blit_rect(patch,Rect2i(0,0,257,257),(key-zone+Vector2i(2,2))*256)
	chart_texture.update(local)

func paper_point(v: Vector3) -> Vector2:
	return (Vector2(v.x,v.z)-center)*(EDGE/WIDTHS[level])+size*.5

func path_line(line: PackedVector3Array, color: Color, thickness: float) -> void:
	if line.size()<2:
		return
	var points:=PackedVector2Array()
	for v in line:
		points.append(paper_point(v))
	draw_polyline(points,color,thickness,true)

func label(p: Vector2, value: String, c: Color, px:=16) -> void:
	draw_string_outline(chart.font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,INK)
	draw_string(chart.font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func caption(p: Vector2,value: String,tint: Color,px:=16) -> void:
	if not Rect2(Vector2.ZERO,size).has_point(p):
		return
	var extent:Vector2=chart.font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	var area:=Rect2(Vector2(7,7),size-Vector2(14,14))
	for offset:Vector2 in [Vector2(10,-extent.y-3),Vector2(-extent.x-10,-extent.y-3),
			Vector2(10,3),Vector2(-extent.x-10,3),Vector2(-extent.x*.5,-extent.y-11),Vector2(-extent.x*.5,11)]:
		var box:=Rect2(p+offset,extent)
		if not area.encloses(box) or labels.any(func(item:Rect2):return item.intersects(box)):
			continue
		labels.append(box.grow(3))
		label(box.position+Vector2(0,px),value,tint,px)
		return

func ground_plan() -> void:
	if absf(center.x)>1800 or absf(center.y)>1800:
		return
	var scale_m:float=EDGE/WIDTHS[level]
	var clip:=Rect2(Vector2.ZERO,size).grow(scale_m*26)
	for seg in streets._street_segments:
		var a:=paper_point(seg.a)
		var b:=paper_point(seg.b)
		var width:float=seg.width*scale_m
		if not Rect2(a,Vector2.ZERO).expand(b).grow(width).intersects(clip):
			continue
		draw_line(a,b,Color("d6cd97a6"),maxf(1,width),true)
		if level>2:
			draw_dashed_line(a,b,Color("4d645a99"),1,6,true,true)
	for house in houses:
		var p:Vector2=(house.front-center)*scale_m+size*.5
		if not clip.has_point(p):
			continue
		var corners:=PackedVector2Array()
		for v:Vector2 in house.corners:
			corners.append((v-center)*scale_m+size*.5)
		draw_colored_polygon(corners,Color("173e46") if house.entrance else Color("315853"))
		corners.append(corners[0])
		draw_polyline(corners,Color("b4cbab"),1,true)
		if house.entrance and level>=3:
			draw_circle(p,3.3,GOLD,true,-1,true)

func ferry_plan() -> void:
	var f=game.market
	if not f or level<2:return
	var middle:=paper_point(f.CENTER)
	var metre:float=EDGE/WIDTHS[level]
	var area:=Rect2(middle-Vector2(26.6,9.2)*metre,Vector2(53.2,18.4)*metre)
	if not area.grow(42).intersects(Rect2(Vector2.ZERO,size)):return
	draw_rect(area,Color("784734"))
	draw_rect(area,GOLD,false,1.35)
	var launch:=paper_point(f.CENTER+f.BERTH)
	draw_rect(Rect2(launch-Vector2(2.21,6.44)*metre,Vector2(4.42,12.88)*metre),Color("edac59"))
	if level<=3:
		caption(middle,"留火渡",GOLD,17)
		return
	var east:=paper_point(f.CENTER+Vector3(24,0,0))
	var west:=paper_point(f.CENTER+f.TABLE)
	draw_dashed_line(west,east,Color("f5bf80"),1.25,4.,true,true)
	draw_rect(Rect2(west-Vector2(9,17),Vector2(18,34)),Color("eac381"))
	for i in 9:
		var place:=paper_point(f.actor_pos(i))
		var mark:bool=(game.host_met>0) if i==8 else bool(game.firelights&(1<<i))
		var tint:=GOLD if mark else JADE
		draw_rect(Rect2(place-Vector2(15,9),Vector2(30,18)),INK)
		draw_rect(Rect2(place-Vector2(15,9),Vector2(30,18)),tint,false,1.25)
		draw_circle(place,3.4,tint,true,-1,true)
		if i==game.nightbook.target:draw_arc(place,12,0,TAU,24,GOLD,1.65,true)
		var label_pos:=place+Vector2(0,44 if i in [4,5,6,7] else -27)
		var who:String=f.cooks[i].who
		label(label_pos-Vector2(who.length()*7.5,0),who,tint,15)
	label(west+Vector2(-15,40),"长桌",GOLD,15)
	label(launch+Vector2(14,6),"小渡",GOLD,15)
	label(middle-Vector2(27,110),"留火渡",GOLD,19)

func _draw() -> void:
	if not visible or game==null:
		return
	if not game.soundings.active or sunken:
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		label(Vector2(99,259),"测深数据有缺失，请校验后按 F5",GOLD,19)
		return
	var player:=paper_point(game.pos)
	labels=[Rect2(player-Vector2(13,13),Vector2(26,26)),Rect2(8,457,135,46),Rect2(473,7,40,34)]
	for i in lines.size():
		if i!=game.course_id:
			path_line(lines[i],Color(JADE,.42),1.2)
	path_line(lines[game.course_id],Color(GOLD,.9),2)
	if level<2:
		for i in game.island.GATE_DEFINITIONS.size():
			var gate: Dictionary=game.island.GATE_DEFINITIONS[i]
			var w:Vector2=gate.position
			var p:=paper_point(Vector3(w.x,0,w.y))
			draw_circle(p,3.0,GOLD if game.gate_marks&(1<<i) else INK,true,-1,true)
			draw_arc(p,3.3,0,TAU,16,JADE,1,true)
		for i in game.PORTS.size():
			var p:=paper_point(game.VIEWS[i])
			var tint:=GOLD if game.site==i and game.mode!=game.SAIL else JADE
			draw_circle(p,7,INK,true,-1,true)
			draw_arc(p,7,0,TAU,32,tint,1.8,true)
			if game.seen&(1<<i):
				draw_circle(p,3.2,tint,true,-1,true)
			caption(p,"%d %s"%[i+1,game.PORTS[i]],tint)
	else:
		ground_plan()
		ferry_plan()
		for a in sites:
			var v:=paper_point(a.position)
			if Rect2(Vector2.ZERO,size).has_point(v):
				draw_circle(v,3.0,JADE,true,-1,true)
		for i in game.island.trails.size():
			var trail:PackedVector3Array=game.island.trails[i]
			if trail.is_empty():
				continue
			path_line(trail,Color(JADE,.85),2)
			var p:=paper_point(trail[-1])
			draw_circle(p,5,GOLD,true,-1,true)
			caption(p,game.island.FETE_NAMES[i],GOLD)
		path_line(game.fair_path,GOLD,2.4)
		if game.festival and game.mode==game.WALK:
			var at:=paper_point(game.fair_path[game.fair_index])
			draw_arc(at,7,0,TAU,34,GOLD,2,true)
		elif game.site==0 and game.mode==game.WALK:
			var at:=paper_point(game.goal())
			draw_arc(at,7,0,TAU,34,GOLD,2,true)
			caption(at,"归灯宴",GOLD)
		if level>=3:
			if chart.roster:
				var selected:=paper_point(game.neighbors.feet[chart.selected])
				draw_arc(selected,12,0,TAU,36,GOLD,2,true)
				caption(selected,game.neighbors.NAMES[chart.selected],GOLD,17)
			for i in game.neighbors.feet.size():
				var place:=paper_point(game.neighbors.feet[i])
				var known:bool=(game.met & (1<<i))!=0
				draw_circle(place,4,INK,true,-1,true)
				draw_arc(place,4,0,TAU,18,JADE if known else GOLD,1.5,true)
				if known:
					draw_circle(place,2,JADE,true,-1,true)
				if level==4 and (not chart.roster or chart.selected!=i):
					caption(place,game.neighbors.NAMES[i],JADE if known else GOLD,14)
			for house in houses:
				if house.entrance:
					caption((house.front-center)*(EDGE/WIDTHS[level])+size*.5,house.name,Color("f2efdb"),14)
	draw_circle(player,10,INK,true,-1,true)
	var ship:=PackedVector2Array()
	for p:Vector2 in [Vector2(0,-12),Vector2(7,8),Vector2(0,4),Vector2(-7,8)]:
		ship.append(player+p.rotated(-game.yaw))
	draw_colored_polygon(ship,GOLD)
	var ruler:float=BARS[level]*EDGE/WIDTHS[level]
	draw_line(Vector2(20,493),Vector2(20+ruler,493),JADE,2,true)
	label(Vector2(20,484),str(BARS[level])+" 米",JADE,14)
	label(Vector2(484,31),"北",GOLD,18)
	draw_rect(Rect2(Vector2.ZERO,size),Color(JADE,.6),false,2)
