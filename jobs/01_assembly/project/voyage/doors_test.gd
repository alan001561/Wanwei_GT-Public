extends "res://voyage/journey.gd"
## 从正常出生点实走，路口之间只发送按键。数字代表必须进出并重新关好的房间。
const HARBOR := [
	[[-58,83],[-55,95],[-108,95],[-112,111],17,18,[-130,115],[-112,111],[-108,95],[-55,95],
	[-55,121],5,[-16,121],[-16,95],[-16,45],1,[-66,64]],
	[[-70,40],7,[-68,26],8,[-97,9],9,[-74,-12],10,11,12,13,[101,-19],[101,-54],[118,-56],14],
]
const MOUNTAIN := [
	[[-16,45],2,[53,31],3,[90.25,11],[95,11],4,[146,-39],[149,-51],15,[183,-84],
	16,[216,-97],19,[257,-129],[272,-148],20,[256,-175],[233,-160],6],
	[[173,-150],[155,-122],[148,-97],[161,-97],[185,-107],[183,-84],[172,-83],[149,-51],
	[146,-39],[136,-39],[125,-39],[118,-56],[130,-71],[142,-71],[148,-97]]
]
var visited:Dictionary={}
var meters:=0.
var climbed:=0.
var largest_step:=0.
var last_point:Vector3
var street

func elevation() -> void:
	if game.traveling:
		last_point=game.pos
		return
	var advance:Vector3=game.pos-last_point
	if advance.length_squared()>.00000001:
		meters+=advance.length()
		climbed+=maxf(0,advance.y)
		if absf(advance.y)>largest_step:
			largest_step=absf(advance.y)
			print("RISE ",stage," ",last_point," -> ",game.pos," / ",largest_step)
		if absf(advance.y)>.19:
			expect(false,"街道单步高差超出19厘米 "+str(last_point))
	last_point=game.pos

func push(key:String,open:bool,threshold:Vector3) -> bool:
	var state:Dictionary=game.rooms.runtime_state[key]
	await tap(KEY_E,2)
	await frames(12)
	expect(state.open==open and state.angle>0. and state.angle<PI/2,"门扇缓动和长按去重")
	await frames(34)
	var angle:=PI/2 if open else 0.
	return expect(is_equal_approx(state.angle,angle) and is_equal_approx(game.rooms.door_nodes[key].rotation.y,angle) and game.island.blocked(threshold)!=open,"开合终态、碰撞、可见门扇一致")

func visit(id:int) -> bool:
	var house:="H%02d"%id
	var key:="04_rooms/"+house+"/door"
	stage=house
	var origin:Vector3=game.rooms.room_nodes[house].position
	var porch:Vector3=street._porch(id)
	var doorstep:=origin+Vector3.BACK*1.6
	var inside:=origin+Vector3.FORWARD*2.85
	if not expect(street._doors[house].distance_to(origin)<.001,"室内外门洞定位一致"):
		return false
	if not await drive(porch) or not await drive(doorstep):
		return false
	if not expect(on_floor() and game.rooms.nearest_door(game.pos)==key and game.island.blocked(origin),"能靠近实体闭门 "+key):
		return false
	if not await push(key,true,origin):
		return false
	var edge:float=game.island.floor_height(origin+Vector3.BACK*.045)-origin.y
	expect(absf(edge)<.012,"门槛接缝米数 "+str(edge))
	if not await drive(inside):
		return false
	var sound:Dictionary=game.rooms.ambience_at(game.pos)
	var stone:=id in [2,7,12]
	expect(on_floor() and sound.step==("stone" if stone else "wood") and sound.weight>.92 and absf(game.pos.y-origin.y)<.01,"室内地材和音景")
	expect(is_equal_approx(sound.reverb,.42 if stone else .26),"石地和木地室内反射")
	await capture(house+"-inside")
	if not await drive(origin):
		return false
	await tap(KEY_E)
	await frames(82)
	expect(game.rooms.runtime_state[key].open and not game.island.blocked(game.pos),"有人停在门槛时应回弹防夹")
	if not await drive(doorstep):
		return false
	expect(game.rooms.ambience_at(game.pos).weight==0. and on_floor(),"退出门廊")
	if not await push(key,false,origin):
		return false
	if not await drive(porch):
		return false
	expect(game.phase==0 and game.met==0 and game.meals==0,"门扇不得误触任务或问候")
	visited[id]=true
	print("DOOR ",key," outside=",doorstep," inside=",inside," seam_m=",edge," closed=true")
	return true

func route(rows:Array) -> bool:
	for item in rows:
		if item is int:
			if not await visit(item):
				return false
		else:
			stage="街心 "+str(item)
			if not await drive(Vector3(item[0],0,item[1])):
				return false
			if not expect(on_floor(),"路口落在街面"):
				return false
	return true

func inspect_subfloor(id:int) -> void:
	var key:="04_rooms/H%02d/door"%id
	var room:Dictionary=game.rooms._rooms[key]
	var terrain:Node3D=game.island.get_module_by_id("02")
	var ground_max:=-INF
	var surface_max:=-INF
	var highest:=Vector3.ZERO
	var count:=0
	var conflicts:=0
	# 采样室内净空，不含四周墙裙和进门的拼口。不以合成 floor_height 替代基岩。
	for i in range(1,roundi(room.depth*4.)):
		for j in range(1,roundi(room.half*8.)):
			var p:Vector3=room.origin+Vector3(j*.25-room.half,0.,-i*.25)
			var under:float=terrain.floor_height(p)-p.y
			var overlay:float=street.floor_height(p)-p.y
			count+=1
			if under>ground_max:
				ground_max=under
				highest=p
			surface_max=maxf(surface_max,overlay)
			if not is_finite(under) or under>-.004 or not is_finite(overlay) or absf(overlay)>.001:
				conflicts+=1
	print("SUBFLOOR ",id," points=",count," conflicts=",conflicts," rock_delta=",ground_max,
		" street_delta=",surface_max," peak=",highest)
	expect(conflicts==0 and count>100,"室内地基未让开木作或外街侵入 "+key)

func run_routes(high:bool) -> void:
	street=game.island.get_module_by_id("03")
	last_point=game.pos
	physics_frame.connect(elevation)
	var parts:=MOUNTAIN if high else HARBOR
	var required:=[2,3,4,6,15,16,19,20] if high else [1,5,7,8,9,10,11,12,13,14,17,18]
	for id:int in required:
		inspect_subfloor(id)
	for part in parts:
		if not await route(part):
			physics_frame.disconnect(elevation)
			return
	physics_frame.disconnect(elevation)
	for id:int in required:
		expect(visited.has(id),"遗漏房间 H%02d"%id)
	expect(visited.size()==required.size(),"独立房屋计数")
	await home()
	if not failures:
		print("STREETS PASS doors=",visited.size()," meters=",meters," ascent=",climbed," largest_step=",largest_step)

func exercise() -> void:
	await run_routes(false)
