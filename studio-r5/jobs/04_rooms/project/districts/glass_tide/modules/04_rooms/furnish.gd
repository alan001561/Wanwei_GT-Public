extends "joinery.gd"

const Tableware := preload("tableware.gd")
const ICE := preload("tableware/ice.gdshader")
const FIRST_TRAY := Vector3(-4.49,0.939,-4.35)
const TRAY_PITCH := 1.126

var room: Dictionary
var cap: float

func solid(p: Vector3, size: Vector3) -> void:
	room.obstacles.append(AABB(p-size*0.5,size))

func table(p: Vector3, length: float, depth: float, height:=0.88, stain:="cedar") -> void:
	solid(p+Vector3.UP*height/2,Vector3(length,height,depth))
	for i in [-1,0,1]:
		plank(p+Vector3(0,height-0.056,i*depth/3),Vector3(length,0.112,depth/3-0.008),"honey" if i==0 else stain)
	for s: int in [-1,1]:
		var x := s*(length/2-0.16)
		for t in [-1,1]:
			var leg := p+Vector3(x,0,t*(depth/2-0.105))
			rail(leg,leg+Vector3.UP*(height-0.1),0.103,0.103,"dark")
			plank(leg+Vector3.UP*0.09,Vector3(0.12,0.054,0.12),"bronze")
		plank(p+Vector3(x,height-0.19,0),Vector3(0.13,0.17,depth-0.06),"dark")
		plank(p+Vector3(0,height-0.171,s*(depth/2-0.094)),Vector3(length-0.16,0.12,0.072),stain)
		plank(p+Vector3(0,height-0.158,s*(depth/2-0.053)),Vector3(length-0.23,0.023,0.015),"gold")

func stool(p: Vector3) -> Vector3:
	solid(p+Vector3.UP*0.23,Vector3(0.51,0.46,0.51))
	for i in 3:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3)
		rod(p+axis*0.21,p+axis*0.15+Vector3.UP*0.395,0.04,"dark")
	ring(p+Vector3.UP*0.17,0.184,0.023,"bronze",Vector3.UP,10)
	turn(p,[0,0.36,0.244,0.36,0.275,0.39,0.25,0.44,0,0.46],"jade")
	ring(p+Vector3.UP*0.44,0.24,0.013,"gold")
	return p+Vector3.UP*0.46

func jar(p: Vector3, color: String, scale:=1.0) -> void:
	var v := Vector3.ONE*scale
	turn(p,[0.1,0,0.164,0.11,0.17,0.26,0.081,0.32,0.09,0.375,0,0.375],color,10,v)
	turn(p,[0.085,0.366,0.106,0.38,0.095,0.41,0,0.42],"honey",10,v)
	ring(p+Vector3.UP*0.252*scale,0.169*scale,0.009*scale,"gold",Vector3.UP,10)

func bowl(p: Vector3, meal:=true) -> void:
	turn(p,[0.068,0,0.075,0.028,0.143,0.083,0.185,0.174,0.165,0.174,0.105,0.07,0,0.053],"porcelain",16)
	ring(p+Vector3.UP*0.169,0.177,0.011,"jade")
	if meal:
		rod(p+Vector3.UP*0.125,p+Vector3.UP*0.143,0.155,"clay",16)
		for i in 4:
			var offset := Vector3.RIGHT.rotated(Vector3.UP,i*1.52)*0.085
			drop(p+Vector3.UP*0.154+offset,Vector3(0.052,0.028,0.04),"ivory" if i%2 else "tea")
		for z in [0.205,0.242]:
			rod(p+Vector3(-0.24,0.019,z),p+Vector3(0.245,0.018,z+0.042),0.011,"dark")

func shelf(p: Vector3, goods: String, length:=2.25) -> void:
	solid(p+Vector3.UP*1.17,Vector3(length,2.34,0.64))
	for i in [-1,1]:
		for j in [-1,1]:
			plank(p+Vector3(i*(length/2-0.072),1.17,j*0.26),Vector3(0.112,2.34,0.118),"dark")
		rail(p+Vector3(i*(length/2-0.07),0.17,-0.265),p+Vector3(-i*(length/2-0.07),2.27,-0.265),0.052,0.07,"cedar")
	for tier in 4:
		var board := p+Vector3.UP*(0.16+tier*0.685)
		plank(board,Vector3(length,0.095,0.63),"cedar")
		plank(board+Vector3.BACK*0.32,Vector3(length,0.044,0.025),"honey")
		if tier==3:
			continue
		for i in 4:
			var q := board+Vector3((i-1.5)*(length-0.36)/4,0.05,0)
			if goods=="scroll":
				rod(q+Vector3(0,0.095,-0.22),q+Vector3(0,0.095,0.24),0.095,"ivory")
				ring(q+Vector3(0,0.095,0.24),0.057,0.014,"bronze",Vector3.BACK,8)
			elif goods=="bowls" and tier%2==0:
				bowl(q,false)
				bowl(q+Vector3.UP*0.077,false)
			else:
				var palette := ["jade","clay","porcelain","bronze"] if goods!="spice" else ["clay","tea","red","honey"]
				jar(q,palette[(i+tier)%4],0.88+((2*i+tier)%3)*0.13)

func layer(label: String) -> Node3D:
	finish(label)
	var node := Node3D.new()
	node.name = label
	room.node.add_child(node)
	begin(node)
	return node

func stove(p: Vector3) -> void:
	solid(p+Vector3.UP*0.67,Vector3(1.37,1.34,1.37))
	turn(p,[0.68,0,0.67,0.15,0.61,0.2,0.53,0.77,0.63,0.82,0.61,0.89,0,0.89],"clay",16)
	for y in [0.11,0.79]:
		ring(p+Vector3.UP*y,0.644 if y<0.4 else 0.58,0.036,"slate")
	drop(p+Vector3(0,0.399,0.56),Vector3(0.35,0.296,0.1),"ink")
	turn(p,[0.28,0.86,0.46,0.97,0.52,1.19,0.55,1.26,0.488,1.26,0.39,1.04,0,1.01],"ink",20)
	ring(p+Vector3.UP*1.255,0.525,0.034,"bronze")
	rod(p+Vector3.UP*1.145,p+Vector3.UP*1.17,0.464,"honey",20)
	for s in [-1,1]:
		ring(p+Vector3(s*0.53,1.155,0),0.11,0.028,"bronze",Vector3.BACK)
		for i in 3:
			drop(p+Vector3((i-1)*0.225,1.168,0.17*s),Vector3(0.105,0.053,0.079),"ivory" if i%2 else "tea")
	rod(p+Vector3(0.03,1.18,-0.07),p+Vector3(0.41,1.86,-0.35),0.025,"dark")
	room.fire = layer("灶间")
	for i in 5:
		drop(p+Vector3((i-2)*0.083,0.326,0.675),Vector3(0.054,0.124+0.078*(i%2),0.032),"ember" if i%2 else "paper")
	room.lights.append({"p":p+Vector3(0,0.58,0.84),"main":false,"fire":true})
	finish("炉心")
	begin(room.node)

func fish(p: Vector3, hue: String) -> void:
	turn(p,[0,-0.35,0.095,-0.24,0.135,-0.089,0.109,0.11,0.032,0.315,0,0.345],hue,10,Vector3(1,1,0.64),Vector3.RIGHT)
	for s in [-1,1]:
		rail(p+Vector3(0.26,0,0),p+Vector3(0.465,0.015,0.105*s),0.068,0.035,hue)
		drop(p+Vector3(-0.213,0.055,s*0.054),Vector3.ONE*0.031,"gold")
		drop(p+Vector3(-0.219,0.077,s*0.058),Vector3.ONE*0.018,"ink")
	for x in [-0.075,0.014,0.103]:
		rod(p+Vector3(x,0.064,-0.065),p+Vector3(x+0.051,0.083,0.049),0.011,"pearl",5)

func inn() -> Dictionary:
	stove(Vector3(-3.44,0,-6.42))
	shelf(Vector3(-3.15,0,-9.2),"bowls",2.64)
	table(Vector3(-2.98,0,-4.06),3.05,0.82,1.04,"jade")
	table(Vector3(2.83,0,-5.65),2.16,1.1)
	table(Vector3(2.48,0,-8.48),1.71,0.88)
	var seat := stool(Vector3(2.83,0,-4.52))
	stool(Vector3(2.83,0,-6.73))
	stool(Vector3(1.95,0,-7.58))
	stool(Vector3(3.83,0,-8.5))
	# 过菜架、铜勺和锅盖。
	for x in [-4.27,-1.69]:
		plank(Vector3(x,1.86,-4.36),Vector3(0.088,1.66,0.088),"dark")
	plank(Vector3(-2.98,2.67,-4.36),Vector3(2.77,0.105,0.109),"honey")
	for i in 4:
		var p := Vector3(-4.01+0.25*i,2.67,-4.34)
		rod(p,p-Vector3.UP*0.53,0.017,"bronze")
		drop(p-Vector3.UP*0.55,Vector3(0.097,0.126,0.045),"gold")
	# 暖帘各片下沿拱起，配金色汤碗纹。
	room.trim = layer("潮汤暖帘")
	Tableware.new().inn(room.trim,room.trim)
	# 近、对两席筷尾朝各自右手，嵌漆小环和一对鱼形筷枕；竹席面高 0.888。
	for side: int in [-1,1]:
		var seat_top := Vector3(2.83+(-0.26 if side>0 else 0.15),0.888,-5.65+side*0.438)
		var rest := seat_top-Vector3.RIGHT*side*0.098
		drop(rest+Vector3.UP*0.009,Vector3(0.019,0.009,0.041),"jade")
		for row: int in [-1,1]:
			var handle := seat_top+Vector3(side*0.157,0.005,row*0.013)
			var tip := seat_top+Vector3(-side*0.158,0.024,row*0.008)
			var axis := tip-handle
			var stem := axis.length()
			turn(handle,[0,0,0.005,0,0.005,0.09,0.0028,stem,0,stem],"dark",6,Vector3.ONE,axis)
			rod(handle+axis*0.012,handle+axis*0.18,0.0055,"clay",6)
			rod(handle+axis*0.18,handle+axis*0.202,0.0058,"gold",6)
	for i in 5:
		var a := Vector3(-4.01+i*0.51,2.64,-4.29)
		var hem := 0.32+0.068*absf(i-2)
		plank(a-Vector3.UP*hem/2,Vector3(0.486,hem,0.022),"clay")
		plank(a-Vector3.UP*(hem-0.036),Vector3(0.489,0.018,0.027),"gold")
		ring(a+Vector3(0,-0.152,0.015),0.067,0.009,"ivory",Vector3.BACK)
	finish("手绣汤纹")
	room.simple = layer("远席")
	for x in [-3.55,-2.84,-2.28]:
		bowl(Vector3(x,1.04,-4.06),false)
	jar(Vector3(3.04,0.88,-8.66),"porcelain",0.79)
	bowl(Vector3(2.27,0.88,-8.51),false)
	for side in [-1,1]:
		bowl(Vector3(2.83+side*0.24,0.88,-5.65-side*0.25),false)
	jar(Vector3(3.44,0.88,-5.61),"clay",0.6)
	finish("瓷盏与茶汤")
	begin(room.node)
	return {"rest":Vector3(1.18,0,-7.55),"cook":Vector3(-2.29,0,-6.42),"seat":seat,"counter":Vector3(-2.35,0,-3.13)}

func market() -> Dictionary:
	room.trim = layer("当日鲜货")
	Tableware.new().market(room.trim)
	# 铜尺沿三格前沿嵌入。每五小格加深一齿，三格共享一条标尺。
	plank(Vector3(-3.37,1.0,-3.632),Vector3(3.37,0.104,0.012),"bronze")
	for i in 61:
		var length := 0.074 if i%5==0 else 0.035
		plank(Vector3(-5.02+0.055*i,1.042-length/2,-3.624),Vector3(0.009,length,0.005),"gold")
	for x in [-4.47,-3.37,-2.27]:
		rod(Vector3(x,0.971,-3.63),Vector3(x,0.971,-3.619),0.019,"jade")
	room.simple = layer("远秤案")
	jar(Vector3(4.36,0.86,-5.82),"clay",1.16)
	bowl(Vector3(3.74,0.86,-5.50),false)
	fish(Vector3(3.24,0.963,-5.60),"silver")
	for column in 3:
		for row in 3:
			fish(Vector3(-4.53+1.126*column,1.045,-4.35+(row-1)*0.37),
				["silver","surf","jade"][(row+column)%3])
	finish("待秤青鳞")
	begin(room.node)
	table(Vector3(-3.37,0,-4.35),3.48,1.4,0.92,"jade")
	# 案边木挡与包铜尺也在腰高胶囊碰撞内。
	solid(Vector3(-3.37,1.0075,-4.342),Vector3(3.54,0.175,1.45))
	for z in [-5.02,-3.68]:
		plank(Vector3(-3.37,1,z),Vector3(3.54,0.19,0.085),"cedar")
	for i in 4:
		plank(Vector3(-5.06+i*TRAY_PITCH,1,-4.35),Vector3(0.062,0.18,1.3),"honey")
	var frost := ShaderMaterial.new()
	frost.resource_name = "盐冰融水"
	frost.shader = ICE
	frost.set_shader_parameter("first_tray",Vector2(FIRST_TRAY.x,FIRST_TRAY.z))
	frost.set_shader_parameter("pitch",TRAY_PITCH)
	materials["ice"] = frost
	for i in 3:
		var p := FIRST_TRAY+Vector3.RIGHT*i*TRAY_PITCH
		plank(p,Vector3(1.045,0.039,1.22),"ice")
		Tableware.catch_tray(room.trim,p+Vector3.UP*0.0195,i)
	shelf(Vector3(3.55,0,-9.91),"jars",3.22)
	shelf(Vector3(-3.53,0,-9.91),"bowls",2.81)
	table(Vector3(3.39,0,-5.69),2.92,1.12,0.86,"dark")
	# 秤杆一端挂两盘，刻度和铜砝码留在操作侧。
	var pivot := Vector3(3.37,2.38,-5.64)
	rod(pivot,pivot+Vector3(0,cap-2.38,0),0.025,"bronze")
	rod(pivot-Vector3.RIGHT*1.19,pivot+Vector3.RIGHT*1.19,0.047,"gold")
	ring(pivot,0.127,0.027,"bronze",Vector3.BACK)
	for s: int in [-1,1]:
		var hook := pivot+Vector3.RIGHT*s*0.924
		var pan := hook-Vector3.UP*0.94
		turn(pan,[0,0,0.224,0.038,0.359,0.165,0.323,0.161,0.2,0.069,0,0.031],"gold",16)
		for i in 3:
			rod(hook,pan+Vector3.UP*0.16+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3)*0.34,0.012,"dark")
		jar(pan+Vector3.UP*0.04,"bronze" if s>0 else "silver",0.61)
	for i in 3:
		var tub := Vector3(-4.28+i*1.22,0,-7.82)
		tank(tub,0.514,"water")
		fish(tub+Vector3.UP*0.632,"silver")
	net(Vector3(3.44,0,-8.46),2.7)
	return {"trade_hook":Vector3(-2.59,0,-3.05),"storage":Vector3(1.63,0,-9.28),
		"seat":stool(Vector3(3.35,0,-4.5)),"weigh":Vector3(1.46,0,-5.64)}

func tank(p: Vector3,r: float,color: String) -> void:
	solid(p+Vector3.UP*0.38,Vector3(2*r,0.76,2*r))
	turn(p,[r*0.84,0,r,0.72,r*0.93,0.72,r*0.87,0.46],"cedar",16)
	for y in [0.14,0.62]:
		ring(p+Vector3.UP*y,r*(0.85+0.22*y),0.026,"bronze")
	rod(p+Vector3.UP*0.52,p+Vector3.UP*0.56,r*0.91,color,16)

func net(p: Vector3, length: float) -> void:
	solid(p+Vector3.UP*1.22,Vector3(length+0.16,2.44,0.16))
	for s: int in [-1,1]:
		var foot := p+Vector3.RIGHT*s*length/2
		plank(foot+Vector3.UP*1.31,Vector3(0.106,2.62,0.106),"cedar")
	plank(p+Vector3.UP*2.47,Vector3(length+0.36,0.109,0.105),"dark")
	for i in 8:
		var a := p+Vector3((float(i)/8-0.5)*length,2.39,0)
		var b := a+Vector3.RIGHT*length/8
		drop(a+Vector3(0.13,-0.068,0),Vector3(0.07,0.107,0.071),"clay" if i%2 else "ivory")
		for j in 4:
			rail(a-Vector3.UP*j*0.38,b-Vector3.UP*(j+1)*0.38,0.018,0.018,"honey")
			rail(b-Vector3.UP*j*0.38,a-Vector3.UP*(j+1)*0.38,0.018,0.018,"honey")

func spyglass(p: Vector3) -> void:
	solid(p+Vector3.UP*0.82,Vector3(1.2,1.64,1.21))
	var center := p+Vector3.UP*1.39
	for i in 3:
		rod(p+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3)*0.57,center,0.058,"dark")
	var axis := Vector3(-0.92,0.37,-0.084).normalized()
	turn(center,[0.079,-0.64,0.08,-0.17,0.13,-0.16,0.13,0.32,0.173,0.35,0.173,0.7,0,0.7],"bronze",12,Vector3.ONE,axis)
	ring(center+axis*0.68,0.17,0.032,"gold",axis)
	rod(center+axis*0.7,center+axis*0.72,0.149,"surf")

func star_deck() -> void:
	# 榫箱、实木踏板、铜鼻口共用实体尺寸。黄铜星位与楼梯等高嵌入。
	for step: AABB in room.steps:
		var c := step.get_center()
		var h := step.end.y
		var front := step.end.z
		plank(Vector3(c.x,(h-0.046)/2,c.z),Vector3(step.size.x-0.012,h-0.046,step.size.z-0.008),"dark")
		var boards := ceili(step.size.z/0.26)
		var pitch := step.size.z/boards
		for i in boards:
			plank(Vector3(c.x,h-0.023,front-(i+0.5)*pitch),Vector3(step.size.x,0.046,pitch-0.003),"cedar" if i%2==0 else "honey")
		for s in [-1,1]:
			plank(Vector3(s*1.12,h-0.077,front-0.004),Vector3(0.19,0.085,0.008),"jade")
			plank(Vector3(s*0.92,h-0.014,front-0.028),Vector3(0.59,0.029,0.046),"bronze")
		plank(Vector3(0,h-0.036,front-0.009),Vector3(2.36,0.012,0.018),"gold")
	var center := Vector3(0,0.45,-9.75)
	for r in [0.39,0.55,0.59]:
		ring(center,r,0.006,"gold" if r!=0.55 else "jade",Vector3.UP,32)
	for i in 16:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16)
		rail(center+axis*(0.44 if i%4 else 0.405),center+axis*0.525,0.009,0.009,"gold")
	for i in 4:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/4)
		for s in [-1,1]:
			var end := center+axis.rotated(Vector3.UP,s*PI/4)*0.088
			rail(end,center+axis*0.369,0.008,0.012,"gold")

func workshop() -> Dictionary:
	var s: Dictionary = room.spec
	var side := 1.0 if s.window_side=="right" else -1.0
	var rear := -float(room.depth)+1.04
	var work := Vector3(-side*(room.half-2.05),0,-room.depth*0.46)
	var end := Vector3(side*(room.half-1.98),0,rear+0.47)
	var rack := Vector3(work.x,0,rear)
	var top := work+Vector3.UP*0.88
	var hooks := {"seat":stool(work+Vector3.BACK*1.04),"view":Vector3(side*(room.half-1.14),0,room.window.z),
		"save_hook":Vector3(0,0,-3),"storage":rack+Vector3.BACK*0.91}
	var props := "jars"
	if s.theme in ["bookshop","archive","post_station","observatory","lookout"]:
		props = "scroll"
	elif s.theme in ["tea_house","salt_kitchen","kiln","bath_house"]:
		props = "bowls"
	elif s.theme=="spice_shop":
		props = "spice"
	shelf(rack,props)
	table(work,2.08,0.94)
	if "cook" in s.facilities:
		stove(end)
		hooks.cook = end+Vector3.BACK*1.22
	match s.theme:
		"sugar_lantern","lantern_store":
			for i in 3:
				lantern(top+Vector3((i-1)*0.62,1.44+0.21*(i%2),0),cap-0.12,i==1)
				jar(top+Vector3((i-1)*0.53,0,0),"clay")
			if s.theme=="lantern_store":
				shelf(end,"jars",2.63)
		"tea_house":
			bowl(top+Vector3.LEFT*0.52,false)
			jar(top,"porcelain")
			bowl(top+Vector3.RIGHT*0.52,false)
			table(end,2.2,0.64,0.54,"jade")
		"warehouse","post_station":
			shelf(end,props,2.86)
			if s.theme=="warehouse":
				for x in [-0.75,0.75]:
					tank(end+Vector3(x,0,1.45),0.6,"salt")
			else:
				for i in 4:
					plank(top+Vector3(0,0.061+0.12*i,0),Vector3(0.58,0.112,0.37),"ivory")
					drop(top+Vector3(0,0.061+0.12*i,0.19),Vector3(0.055,0.051,0.026),"red")
		"observatory","lookout":
			spyglass(end)
			if s.theme=="observatory":
				star_deck()
				for axis in [Vector3.UP,Vector3.BACK,Vector3(0,1,1)]:
					ring(top+Vector3.UP*0.43,0.43,0.022,"gold",axis)
				drop(top+Vector3.UP*0.43,Vector3.ONE*0.14,"jade")
			else:
				lantern(top+Vector3.UP*1.18,cap-0.14,true)
		"bath_house":
			tank(end,1.05,"water")
			hooks.water_hook = end+Vector3.BACK*1.59
			hooks.rest = work+Vector3.RIGHT*side*1.49
			jar(top,"jade")
		"sail_repair","net_room","music_shed":
			net(end,2.4 if s.theme=="net_room" else 1.66)
			if s.theme=="music_shed":
				turn(top,[0.32,0,0.42,0.39,0.32,0.75,0,0.75],"clay")
				rod(top+Vector3.UP*0.75,top+Vector3.UP*0.77,0.33,"ivory")
			else:
				for i in 3:
					rod(top+Vector3(-0.62,0.105,i*0.25-0.27),top+Vector3(0.62,0.105,i*0.25-0.27),0.11,"ivory" if s.theme=="sail_repair" else "jade")
		"clinic":
			table(end,2.43,1.06,0.46)
			drop(end+Vector3.UP*0.51,Vector3(1.18,0.14,0.512),"ivory")
			drop(end+Vector3(-0.87,0.63,0),Vector3(0.22,0.116,0.366),"surf")
			hooks.rest = end+Vector3.BACK*1.06
			jar(top,"jade")
		"archive","bookshop":
			shelf(end,props,2.78 if s.theme=="archive" else 1.82)
			plank(top+Vector3.UP*0.015,Vector3(1.43,0.02,0.75),"ivory")
			for x in [-0.74,0.74]:
				rod(top+Vector3(x,0.079,-0.421),top+Vector3(x,0.079,0.421),0.084,"honey")
			hooks.map_hook = work+Vector3.RIGHT*side*1.49
		"kiln","spice_shop","salt_kitchen":
			for i in 4:
				var pt := top+Vector3((i-1.5)*0.444,0,0)
				if s.theme=="kiln":
					bowl(pt,false)
				else:
					jar(pt,["clay","tea","red","honey"][i] if s.theme=="spice_shop" else "ivory",0.87+0.088*i)
		"ticket_booth":
			table(end,2.25,0.47,0.45)
			for i in 8:
				rod(top+Vector3((i-3.5)*0.184,0,0),top+Vector3((i-3.5)*0.184,0.041+i*0.034,0),0.08,"gold")
	for kind in s.facilities:
		if not hooks.has(kind):
			hooks[kind] = work+Vector3.RIGHT*side*1.49
	return hooks

func arrange(r: Dictionary) -> Dictionary:
	room = r
	cap = room.spec.height
	var stone: bool = room.spec.id in ["H02","H07","H12"]
	var width: float = room.half*2
	var depth: float = room.depth
	var count := ceili(width/(0.74 if stone else 0.37))
	var pitch := width/count
	# 仅铺 03 基板上方 22 毫米的饰面，顶面与门槛齐平。
	for i in count:
		var x := -width/2+pitch*(i+0.5)
		var length := 1.37 if stone else 3.75
		var start := 0.0
		while start<depth-0.01:
			var run := minf(depth-start,length*(0.57 if i%2 and start==0.0 else 1.0))
			plank(Vector3(x,-0.011,-start-run/2),Vector3(pitch-0.006,0.022,run-0.008),"slate" if stone else "cedar")
			start += run
	for s in [-1,1]:
		plank(Vector3(s*1.04,0.006,-depth/2),Vector3(0.057,0.009,depth-0.11),"bronze")
		plank(Vector3(s*1.13,0.006,-depth/2),Vector3(0.104,0.008,depth-0.11),"jade")
		plank(Vector3((room.half-0.06)*s,0.138,-depth/2),Vector3(0.11,0.276,depth),"dark")
	var hooks: Dictionary
	match room.spec.id:
		"H01": hooks = inn()
		"H02": hooks = market()
		_: hooks = workshop()
	room.lamp = layer("灯火")
	begin(room.node)
	if room.spec.id in ["H01","H02"]:
		preload("window_lining.gd").new().install(room)
	for s in [-1,1]:
		var p := Vector3(1.52*s,cap-0.984,-depth*(0.315 if s<0 else 0.678))
		lantern(p,cap-0.1,stone)
		room.lights.append({"p":p-Vector3.UP*0.47,"main":s<0,"fire":false})
	finish("琥珀纸灯")
	var fixture := room.node.get_node("琥珀纸灯") as MeshInstance3D
	for idx in fixture.mesh.get_surface_count():
		if fixture.mesh.surface_get_material(idx)==materials.paper:
			var glow: StandardMaterial3D = materials.paper.duplicate()
			fixture.set_surface_override_material(idx,glow)
			room.glow = glow
	begin(room.node)
	return hooks
