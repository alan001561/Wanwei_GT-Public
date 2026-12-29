extends RefCounted
## 六灶共用一双手。未端完的菜留在原灶，已经合席的每道菜独立冷却和保存。

enum Stage { ARRIVE, CHOPPED, BOILED, PLATED, CARRIED, SEATED }
const OWNER := "45_banquetware"
const DISH := "45_banquetware_d00"
const SEAT := "45_seat_06"
const COLD_AFTER := 72.0
const NEXT := ["board", "hearth", "plate", "plate", "table", "return"]
const TASK := ["在青布案前切葱备面", "到左边的炉灶抻面起锅", "到西侧瓷台装盘", "端起装好的金葱清汤面", "将面端到东侧长桌第一席", "回南侧双灯处存退，或留下看一碗面"]
const VERBS := ["切葱备面", "抻面起锅", "青花装盘", "端起面碗", "入席点灯", "保存旅程"]
const LENGTHS := {"chop": .82, "boil": 1.84, "pour": 1.12, "taste": 1.31}
const PLACES := [6,8,9,11]
const PREP := ["切葱备面","理馅收口","淘米配色","切丁调芡","翻签刷蜜","配料入盅","压花理片","煮蜜备果"]
const FIRE := ["抻面起锅","拢褶上笼","翻锅裹香","勾芡收汁","转签上火","小火慢煨","定形开花","淋蜜凝露"]
const AROMA := ["面心还有一点劲道","留一道缝，让蒸汽绕回去","先听米粒落锅的声音","火收小些，等芡在边上亮一下",
	"沿着竹签转，别烤干果皮","让清水漫过食材，等第一串小泡","花边别压断，给春天留一道门","少搅一回，等琥珀色自己浮起来"]
var art
var layout: Dictionary
var index := 0
var kitchen_index := 0
var method := 0
var banquet := {}
var dishes: Dictionary = {}
var unattended: Dictionary = {}
var grip_yaw := 0.
var local_focus := Vector3.ZERO
var work: Node3D
var angles := {}
var courses_seen := {}
var socket := SEAT
var area: Node3D
var stands := {}
var base := {}
var pieces := {}
var tiers: Array = []
var tendrils: Array = []
var fireflies: Array = []
var stage := Stage.ARRIVE
var eaten := false
var age := 0.0
var read_bits := 0
var action := ""
var elapsed := 0.0
var time := 0.0
var low := false
var cup: MeshInstance3D
var wick: MeshInstance3D
var bowl: Node3D
var grip: MeshInstance3D
var pan: MeshInstance3D
var flame: MeshInstance3D
var dough: MeshInstance3D
var knife: MeshInstance3D
var greens: MeshInstance3D
var slices: MeshInstance3D
var tray: MeshInstance3D
var tip: Vector3
var seat: Vector3
var placement: Vector3
var heat: Vector3
var chop: Vector3
var blade: Vector3
var carrier := Transform3D.IDENTITY
var cold_notified := false

func _item(key: String, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var obj: MeshInstance3D = art.show_piece(parent, key + "_" + str(int(low)), pos)
	tiers.append([key, obj])
	return obj

func build(bank, map: Dictionary, container: Node3D, small: bool):
	art = bank
	layout = map
	area = container
	low = small
	_set_order()

func kitchen() -> Dictionary:
	return layout.kitchens[kitchen_index]

func dish() -> Dictionary:
	return art.menus.menu[index]

func course_id(i: int) -> String:
	return OWNER+"_d%02d"%i

func switchable() -> bool:
	return action.is_empty() and stage in [Stage.ARRIVE,Stage.SEATED]

func is_seated(i: int) -> bool:
	return banquet.has(course_id(i))

func next_unserved(k: int) -> int:
	for j in range(4*k,4*k+4):
		if not is_seated(j):
			return j
	return k*4

func can_view(info: Array) -> bool:
	if info.is_empty() or not action.is_empty():
		return false
	return (info[0]=="plate" and info[2]==kitchen_index and stage==Stage.PLATED) or (
		info[0]=="table" and switchable() and is_seated(info[3]))

func objective() -> String:
	if stage==Stage.SEATED:
		return "六灶合席，双灯归处等你回望" if banquet.size()==24 else "换一道菜，或沿双灯回到归处"
	if index==0:
		return TASK[stage]
	return ["走到备料案，"+PREP[method],"到炉前"+FIRE[method],"在瓷台把菜装进"+vessel(),
				"托稳"+dish().name,"循灯带到红绸长桌第%d席"%(index%4+1)][stage]

func verb() -> String:
	return [PREP[method],FIRE[method],"装盘","端起托盘","入席点灯","保存旅程"][stage]

func vessel() -> String:
	return art.menus.vessels[int(dish().vessel)][0]

func choose(i: int) -> bool:
	if not switchable() or i<0 or i>23:
		return false
	if i==index:
		return true
	index=i
	var served_item: Dictionary = banquet.get(course_id(i),{})
	stage=Stage.SEATED if served_item else Stage.ARRIVE
	eaten=served_item.get("eaten",false)
	age=float(served_item.get("seconds",0.))
	cold_notified=age>=COLD_AFTER
	_set_order()
	return true

func _local(kind: String,delta: Vector3) -> Vector3:
	return base[kind]+delta.rotated(Vector3.UP,angles[kind])

func _hook(kind: String,hook_name: String) -> Vector3:
	return _local(kind,art.hook("45_"+kind+"_0",hook_name))

func _set_order():
	if is_instance_valid(work):
		work.free()
		for key in art.cache.keys():
			if key.begins_with("45_d"):
				art.cache.erase(key)
	tiers.clear()
	pieces.clear()
	tendrils.clear()
	fireflies.clear()
	kitchen_index=index>>2
	method=int(dish().method)
	work=Node3D.new()
	work.name="45_Tending"
	area.add_child(work)
	for s in kitchen().stations:
		stands[s.kind] = art.vec(s.stand)
		base[s.kind] = art.vec(s.pos)
		angles[s.kind] = float(s.yaw)
	socket=layout.plates[index].socket
	seat = art.vec(kitchen().table) + art.hook("45_table_0",socket)
	stands.table = art.vec(layout.plates[index].stand)
	stands["return"] = Vector3(0, 0, 8)
	placement = _hook("plate","45_place")
	chop = _hook("board","45_mise")
	blade = _hook("board","45_knife")
	heat = _hook("hearth","45_heat")
	knife = _item("45_blade", work, blade)
	greens = art.show_piece(work, "45_entry_scallions" if method==0 else "45_prep_%d_0"%method, chop)
	slices = art.show_piece(work, "45_entry_slices" if method==0 else "45_prep_%d_1"%method, chop)
	greens.rotation.y=angles.board
	slices.rotation.y=angles.board
	# 锅底落在炉箅上，火舌随起锅升高。
	pan = _item("45_wok", work, heat + Vector3.UP * .003)
	flame = _item("45_flame", work, heat + Vector3.UP * .006)
	dough = art.show_piece(work, "45_morph_%d_0"%method, chop)
	_item("45_ladle", work, _local("plate",Vector3(-.353, .8446, .258))).rotation.y = 1.34+angles.plate
	cup = art.show_piece(work, "45_entry_cup", seat + _lantern(index))
	wick = art.show_piece(work, "45_entry_wick", cup.position)
	bowl = Node3D.new()
	bowl.name = course_id(index)
	work.add_child(bowl)
	_item("45_v%02d"%int(dish().vessel), bowl)
	tray = art.show_piece(bowl, "45_entry_tray")
	var course: Dictionary = dish()
	var code := "45_d%02d_"%index
	var pickup:Dictionary=art.pickups[index]
	tip = art.vec(pickup.center)
	grip_yaw=pickup.yaw
	for layer in course.layers:
		var obj := _item(code + layer, bowl)
		obj.name = "45_" + layer
		pieces[layer] = obj
	grip = _item(pickup.key, bowl, tip)
	for j in 7:
		tendrils.append(_item("45_steam", bowl))
	for j in 11:
		fireflies.append(_item("45_spark", work))
	courses_seen[index]=true
	_sync()
	focus_at(local_focus,true)

func _lantern(i: int) -> Vector3:
	# 避开三把壶嘴和右手筷架。四盏灯都在长桌中线的红绸上。
	return Vector3([.415,-.20,.207,-.405][i%4],.001,-.442)

func _still(i: int):
	var node:=Node3D.new()
	node.name=course_id(i)+"_served"
	var desc: Dictionary = layout.plates[i]
	var order: Dictionary = art.menus.menu[i]
	var archive: Dictionary = banquet[course_id(i)]
	node.position=art.vec(desc.pos)
	area.add_child(node)
	var suffix:="_"+str(int(low))
	var items:={}
	art.show_piece(node,"45_v%02d"%int(order.vessel)+suffix)
	for layer in order.layers:
		if layer!="bite" or not archive.eaten:
			items[layer]=art.show_piece(node,"45_d%02d_"%i+layer+suffix)
	art.show_piece(node,"45_entry_cup",_lantern(i))
	var wick_obj: MeshInstance3D=art.show_piece(node,"45_entry_wick",_lantern(i))
	var wisps:=[]
	for j in (1 if low else 3):
		wisps.append(art.show_piece(node,"45_steam"+suffix))
	dishes[i]=[node,items,wick_obj,wisps]

func _bank_fire(k: int):
	# 即使还未换菜，走近的下一座灶也有架好的锅、亮炭、案边刀与盛器。
	var wet:Dictionary=layout.kitchens[k]
	var node:=Node3D.new()
	node.name="45_Standby_"+wet.hub
	area.add_child(node)
	var suffix:="_"+str(int(low))
	var graph:={}
	for station in wet.stations:
		var angle:=float(station.yaw)
		var p:Vector3=art.vec(station.pos)
		match station.kind:
			"board":
				var blade_at:Vector3=p+art.hook("45_board_0","45_knife").rotated(Vector3.UP,angle)
				var tool:MeshInstance3D=art.show_piece(node,"45_blade"+suffix,blade_at+Vector3.UP*.014)
				tool.rotation=Vector3(PI*.5,angle+.03,0.)
				var ingredient:int=art.menus.menu[k*4].method
				var at:Vector3=p+art.hook("45_board_0","45_mise").rotated(Vector3.UP,angle)
				art.show_piece(node,"45_prep_%d_0"%ingredient if ingredient else "45_entry_scallions",at,angle)
			"hearth":
				var burner:Vector3=p+art.hook("45_hearth_0","45_heat")
				art.show_piece(node,"45_wok"+suffix,burner+Vector3.UP*.003,angle)
				graph.flame=art.show_piece(node,"45_flame"+suffix,burner+Vector3.UP*.006,angle)
			"plate":
				var bowl_at:Vector3=p+art.hook("45_plate_0","45_place").rotated(Vector3.UP,angle)
				art.show_piece(node,"45_v%02d"%art.menus.menu[k*4].vessel+suffix,bowl_at,angle)
				art.show_piece(node,"45_ladle"+suffix,p+Vector3(-.353,.8446,.258).rotated(Vector3.UP,angle),angle+1.34)
	graph.node=node
	unattended[k]=graph

func focus_at(here: Vector3,reset:=false):
	if not is_instance_valid(work):
		return
	local_focus=here
	var close:=here.distance_squared_to(placement)<93.*93.
	work.visible=stage==Stage.CARRIED or close
	if stage==Stage.CARRIED:
		for node in work.get_children():
			if node==bowl or node==wick or node==dough or node==greens or node==slices or node in fireflies:
				continue
			node.visible=close
	for k in unattended.keys():
		if reset or k==kitchen_index or here.distance_squared_to(art.vec(layout.kitchens[k].site))>54.*54.:
			unattended[k].node.free()
			unattended.erase(k)
	for k in layout.kitchens.size():
		if k!=kitchen_index and not unattended.has(k) and here.distance_squared_to(art.vec(layout.kitchens[k].site))<51.*51.:
			_bank_fire(k)
	for i in dishes.keys():
		if reset or i==index or not is_seated(i) or here.distance_squared_to(dishes[i][0].position)>56.*56.:
			dishes[i][0].free()
			dishes.erase(i)
	for i in 24:
		if i==index or not is_seated(i) or dishes.has(i):
			continue
		var p: Vector3 = art.vec(layout.plates[i].pos)
		if here.distance_squared_to(p)<52.*52.:
			_still(i)
	_stills()

func _stills():
	for i in dishes:
		var d: Array=dishes[i]
		var state: Dictionary=banquet[course_id(i)]
		var warmth:=maxf(0.,1.-state.seconds/COLD_AFTER)
		var height := (-.0013*(1.-warmth)-(.00245 if state.eaten else 0.)) if d[1].has("liquid") else 0.
		for k in ["liquid","crown","oil","heart"]:
			if d[1].has(k):
				d[1][k].position.y = height*(.45 if k=="heart" else 1.)-(.00091 if k=="oil" and warmth<=0. else 0.)
		d[2].scale.y=1.+.069*sin(time*6.4+i*1.31)
		for n in d[3].size():
			var w: MeshInstance3D = d[3][n]
			w.visible = warmth>0.
			if w.visible:
				var f := fmod(time*.64+n*.33,1.)
				w.position=Vector3(-.027+.028*n,.079+.133*f,.015*sin(time+n))
				w.scale=Vector3.ONE*maxf(.001,warmth*sin(f*PI))

func level(enabled: bool):
	if enabled == low:
		return
	low = enabled
	for item in tiers:
		item[1].mesh = art.mesh(item[0] + "_" + str(int(low)))
	focus_at(local_focus,true)
	_effects()

func served() -> bool:
	return stage == Stage.SEATED

func hot() -> bool:
	return stage >= Stage.BOILED and age < COLD_AFTER

func can_look(id: String) -> bool:
	return action.is_empty() and ((stage == Stage.PLATED and id == "plate") or (served() and id == "table"))

func act(id: String) -> String:
	if not action.is_empty():
		return "还在忙这一手"
	if id != NEXT[stage]:
		if id == "table" and served():
			return "这一席已经点灯了"
		return objective()
	match stage:
		Stage.ARRIVE:
			action = "chop"
		Stage.CHOPPED:
			action = "boil"
		Stage.BOILED:
			action = "pour"
		Stage.PLATED:
			stage = Stage.CARRIED
			_sync()
			return "托稳了，去长桌第%d席"%(index%4+1)
		Stage.CARRIED:
			stage = Stage.SEATED
			banquet[course_id(index)]={"eaten":eaten,"seconds":age}
			_sync()
			return "二十四道菜齐了，风里全是席铃声" if banquet.size()==24 else "%s · 已点亮 %d 席"%[dish().name,banquet.size()]
	elapsed = 0.0
	_sync()
	return {"chop":AROMA[method],"boil":FIRE[method],"pour":"把%s稳稳盛进%s"%[dish().name,vessel()]}.get(action,"")

func taste(id: String) -> String:
	if not can_look(id):
		return "请在餐具旁停一停"
	if eaten:
		return "把余下的留给同席人"
	action = "taste"
	elapsed = 0.0
	_sync()
	return "夹起一小束" if index<=1 else "夹起一小口"

func set_carrier(pose: Transform3D):
	if not pose.is_finite():
		return
	carrier = pose
	if stage == Stage.CARRIED:
		bowl.transform = pose

func _sync():
	if not is_instance_valid(area):
		return
	knife.position = blade + Vector3.UP*.014
	knife.rotation = Vector3(PI*.5, .03+angles.board, 0.)
	greens.visible = stage == Stage.ARRIVE
	slices.visible = stage in [Stage.CHOPPED, Stage.BOILED]
	slices.position = chop
	dough.visible = stage <= Stage.BOILED
	dough.position = chop + Vector3(-.209,.006,-.046).rotated(Vector3.UP,angles.board)
	dough.rotation=Vector3(0.,angles.board,0.)
	dough.set_blend_shape_value(0, float(stage >= Stage.BOILED))
	pan.position = heat + Vector3.UP * .003
	pan.rotation = Vector3(0,angles.hearth,0)
	if stage >= Stage.BOILED:
		dough.position = pan.position + Vector3.UP * .029
		dough.rotation.y=angles.hearth
	if stage == Stage.CARRIED:
		bowl.transform = carrier
	else:
		bowl.transform = Transform3D(Basis.IDENTITY, seat if served() else placement)
	# 备餐仍能看到瓷台上待用的空器，不影响灶上热气。
	bowl.visible=true
	tray.visible = stage == Stage.CARRIED
	grip.visible = action == "taste"
	grip.position = tip
	grip.rotation = Vector3(.12,0.,-.53) if index==0 else Vector3(.32,grip_yaw,0.)
	for id in pieces:
		pieces[id].visible = stage >= Stage.PLATED and (id != "bite" or not eaten)
		pieces[id].position = Vector3.ZERO
	wick.visible = served()
	_effects()

func _effects():
	var heat_factor := clampf(1.0 - age / COLD_AFTER, 0., 1.)
	for j in tendrils.size():
		var steam: MeshInstance3D = tendrils[j]
		steam.visible = (hot() or action == "boil") and (j < 2 if low else j < 7)
		if steam.visible:
			var f := fmod(time * .71 + j * .3481, 1.0)
			var a := time * .493 + 2.39 * j
			var pos := Vector3(cos(a)*.042+.018*f, maxf(.058,float(art.menus.vessels[int(dish().vessel)][3]))+.102*f, .034*sin(a))
			if stage < Stage.PLATED:
				pos += pan.position - bowl.position + Vector3.UP*.051
			steam.position = pos
			steam.rotation.y = a
			steam.scale = Vector3.ONE * maxf(.001, sin(f * PI) * (.78 + .26 * cos(j)) * heat_factor)
	var in_pot := action == "boil"
	flame.scale.y = (.83 + .23 * sin(time*17.0)) * (1.96 if in_pot else .68)
	flame.rotation.y = time * .178
	for j in fireflies.size():
		var s: MeshInstance3D = fireflies[j]
		s.visible = in_pot and (not low or j < 3)
		if s.visible:
			var f := fmod(time * 3.33 + j * .1809, 1.0)
			s.position = heat + Vector3(cos(j*2.4)*(.16+.099*f),.04+.249*f-.078*f*f,sin(j*2.4)*.192)
			s.scale = Vector3.ONE * maxf(.001, sin(f * PI))
	if stage >= Stage.PLATED:
		# 汤凉后油星收回，液面回落。入口少掉的实际面股随存档保留。
		var yy := -.0013*(1.0-heat_factor) - (.00245 if eaten else 0.0)
		var ripple := .00053 * sin(time * 4.67) * heat_factor if hot() else 0.0
		if pieces.has("liquid"):
			pieces.liquid.position.y = yy + ripple
		if pieces.has("oil"):
			pieces.oil.position.y = yy + ripple - (.00091 if not hot() else 0.0)
		if pieces.has("crown"):
			pieces.crown.position.y = yy if pieces.has("liquid") else 0.
		pieces.heart.position.y = yy * .45 if pieces.has("liquid") else 0.
		wick.scale.y = .987 + .037 * sin(time * 9.43)

func advance(delta: float) -> String:
	if not is_finite(delta) or delta < 0:
		return ""
	time += delta
	for k in unattended:
		unattended[k].flame.scale.y=.63+.087*cos(time*13.8+k)
	if stage >= Stage.BOILED:
		age = minf(COLD_AFTER, age + delta)
	for label in banquet:
		var meal: Dictionary = banquet[label]
		if meal.seconds<COLD_AFTER:
			meal.seconds=minf(COLD_AFTER,meal.seconds+delta)
	if not dishes.is_empty():
		_stills()
	if not work.visible and action.is_empty():
		return ""
	var cue := ""
	if not action.is_empty():
		elapsed += delta
		var f := clampf(elapsed / float(LENGTHS[action]), 0.0, 1.0)
		var u := smoothstep(0., 1., f)
		match action:
			"chop":
				knife.rotation = Vector3.ZERO
				knife.position = chop + Vector3(-.073 + .179*u, .004+.087*absf(sin(f*PI*4)), .018).rotated(Vector3.UP,angles.board)
				knife.rotation.y = PI * .46+angles.board
				greens.visible = f < .64
				slices.visible = not greens.visible
			"boil":
				var travel := smoothstep(0., .41, f)
				var pull := smoothstep(.07, .84, f)
				var lift := smoothstep(.46,.94,f)
				var toss := 1. if method in [0,2,3] else .22
				pan.rotation.z = -.159 * sin(lift * PI)*toss
				pan.position.y = heat.y + .003 + .111*sin(lift*PI)*toss
				dough.rotation.y=lerp_angle(angles.board,angles.hearth,travel)
				dough.position = (chop + Vector3(-.209,.006,-.046).rotated(Vector3.UP,angles.board)).lerp(pan.position + Vector3.UP*.029, travel)
				dough.position.y += .197 * sin(travel * PI) + .061 * sin(lift * PI)
				dough.set_blend_shape_value(0, pull)
				if method==2:
					dough.position.y+=.117*pow(absf(sin(PI*lift*2.)),1.4)
					dough.rotation.z=.31*sin(PI*lift*2.)
				elif method==4:
					dough.position.y+=.106*sin(PI*pull)
					dough.rotation.x=PI*2.*pull
				elif method==6:
					dough.rotation.y+=sin(PI*pull)*.46
			"pour":
				var pour := smoothstep(.11,.84,f)
				var back := smoothstep(.69,1.,f)
				pan.position = (heat + Vector3.UP*.003).lerp(placement + Vector3(.253,.213,0).rotated(Vector3.UP,angles.hearth), sin(PI*u))
				pan.rotation.z = .893 * sin(u*PI)
				dough.position = (heat + Vector3.UP*.03).lerp(placement + Vector3.UP*.071,pour)
				dough.position.y += .346 * sin(PI * pour)
				dough.visible = f < .729
				for part in pieces:
					pieces[part].visible = f >= (.733 if part != "crown" else .839)
				slices.position = chop.lerp(placement + Vector3.UP*.083, smoothstep(.34,.843,f))
				slices.position.y += .421 * sin(smoothstep(.34,.843,f)*PI)
				slices.visible = f < .84
				flame.scale.x = 1.0 - .19*sin(back*PI)
			"taste":
				var approach := 1. - smoothstep(0.,.344,f)
				var lift := smoothstep(.44,.926,f)
				var rise := Vector3(.081,.157,.093)*lift
				grip.position = tip + Vector3(.074,.153,.072)*approach + rise
				if index==0:
					grip.rotation.z = -.53 - .16*lift
				pieces.bite.position = rise
				pieces.bite.visible = f < .939
		if f >= 1.0:
			match action:
				"chop":
					stage = Stage.CHOPPED
					cue = "备好了，移步炉前"+FIRE[method]
				"boil":
					stage = Stage.BOILED
					age = 0.0
					cue = "水滚面浮，趁热装盘" if method==0 else "火候正好，可以装盘了"
				"pour":
					stage = Stage.PLATED
					cue = dish().name+" · 可以近看了"
				"taste":
					eaten = true
					if served():
						banquet[course_id(index)].eaten=true
					cue = dish().say if hot() else dish().cold
			elapsed = 0.0
			action = ""
			_sync()
	if age >= COLD_AFTER and not cold_notified:
		cold_notified = true
		cue = dish().cold
	_effects()
	return cue

func snapshot() -> Dictionary:
	return {
		"owner": OWNER, "schema": 2, "course": course_id(index),
		"stage": int(stage), "eaten": eaten, "seconds": age, "stories": read_bits,
		"seat": socket if served() else "", "banquet":banquet.duplicate(true)
	}

static func _whole(v, low_value: int, high_value: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= low_value and v <= high_value and v == floor(v)

static func validate(d: Dictionary) -> String:
	for key in ["owner", "schema", "course", "stage", "eaten", "seconds", "stories", "seat"]:
		if not d.has(key):
			return "缺字段 " + key
	if not d.owner is String or d.owner != OWNER or not _whole(d.schema, 1, 2) or not d.course is String:
		return "归属、档案版本或菜品不符"
	var i: int=d.course.right(2).to_int()
	if i<0 or i>=24 or d.course!=OWNER+"_d%02d"%i or (d.schema==1 and i!=0):
		return "course 不属于六灶"
	if not _whole(d.stage, 0, Stage.SEATED):
		return "stage 越界"
	if not d.eaten is bool or (d.eaten and d.stage < Stage.PLATED):
		return "eaten 与出锅顺序不符"
	if not (d.seconds is float or d.seconds is int) or not is_finite(float(d.seconds)):
		return "seconds 必须是有限数"
	if d.seconds < 0 or d.seconds > COLD_AFTER or (d.seconds > 0 and d.stage < Stage.BOILED):
		return "seconds 与火候不符"
	if not _whole(d.stories,0,3 if d.schema==1 else 4095):
		return "stories 超出本区"
	if not d.seat is String or d.seat != ("45_seat_%02d"%PLACES[i%4] if d.stage == Stage.SEATED else ""):
		return "seat 与合席状态不符"
	if d.schema==2:
		if not d.has("banquet") or not d.banquet is Dictionary or d.banquet.size()>24:
			return "banquet 缺失或席数不对"
		for label in d.banquet:
			if not label is String or not d.banquet[label] is Dictionary:
				return "banquet 席位格式有误"
			var ix: int=label.right(2).to_int()
			if ix<0 or ix>=24 or label!=OWNER+"_d%02d"%ix:
				return "banquet 席号不符"
			var seat_info: Dictionary=d.banquet[label]
			if not seat_info.get("eaten") is bool:
				return label+" · 缺字段 eaten 或类型错误"
			var seconds=seat_info.get("seconds")
			if not (seconds is float or seconds is int) or not is_finite(float(seconds)) or seconds<0 or seconds>COLD_AFTER:
				return label+" · seconds 越界"
		if d.banquet.has(d.course)!=(d.stage==Stage.SEATED):
			return "banquet 与当前操作冲突"
		if d.stage==Stage.SEATED:
			var meal: Dictionary=d.banquet[d.course]
			if d.eaten!=meal.eaten or d.seconds!=meal.seconds:
				return "banquet 中本席的火候或夹取状态不符"
	elif d.has("banquet"):
		return "旧版首席不能携带新版 banquet"
	return ""

func restore(d: Dictionary):
	if not validate(d).is_empty():
		return
	stage = int(d.stage) as Stage
	eaten = d.eaten
	age = float(d.seconds)
	read_bits = int(d.stories)
	cold_notified = age >= COLD_AFTER
	action = ""
	elapsed = 0.
	index=d.course.right(2).to_int()
	banquet=d.get("banquet",{}).duplicate(true)
	if d.schema==1 and served():
		banquet[DISH]={"eaten":eaten,"seconds":age}
	if is_instance_valid(area):
		_set_order()
