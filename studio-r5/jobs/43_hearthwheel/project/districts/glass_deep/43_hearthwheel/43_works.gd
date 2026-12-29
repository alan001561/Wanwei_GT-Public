extends RefCounted

## 装配原有母件。门、灶、轴瓦和索架的挂点及实体盒均来自同一份制坯记录。
const Art := preload("res://districts/glass_deep/43_hearthwheel/43_art.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const Feed := preload("res://districts/glass_deep/43_hearthwheel/43_feed.gd")
const Ingredients := preload("res://districts/glass_deep/43_hearthwheel/43_ingredients.gd")
const O := Road.ORIGIN
const U := Vector3.UP
const F := Vector3.FORWARD
const PIER := 1.62
var host: Node3D
var art: Art
var road: Road
var assets: Array[MeshInstance3D] = []
var removable: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var gear := {}
var machines := {}
var ends := {}
var suspended := []
var shared: MeshInstance3D
var returned: MeshInstance3D
var guest_lantern: MeshInstance3D
var guest_lamp: OmniLight3D
var lanyards := {}
var seats := 0
var bounce := 0.0
var water_sheet: MeshInstance3D
var sluice_y := 0.0
var last_focus := Vector3.INF
var feed := Feed.new()
var ingredients := Ingredients.new()
var journals := []
var turning := []
var cord_ends := []
var clamps := []
var marks := []
var traces := []
var remembered := -1
var linkages := {}
var view_cull := false
var rests := {}

func _put(key: String,p: Vector3,yaw:=0.0,tangible:=true,small:=false) -> MeshInstance3D:
	var item := art.make(key,p,yaw,p.distance_squared_to(O)>36.0*36.0)
	item.name = "43_%s_%03d" % [key,assets.size()]
	host.add_child(item)
	item.visibility_range_end = 80.0 if small else (420.0 if key=="crown" else 237.0)
	item.visibility_range_end_margin = 7.0
	assets.append(item)
	if small:
		removable.append(item)
	if tangible:
		for hull in art.models["43_"+key].hulls:
			var c := p+Art.vec(hull.center).rotated(U,yaw)
			road.add_obstacle(c,Art.vec(hull.size),yaw+float(hull.yaw),item.name)
	return item

func _lamp(p: Vector3,radius: float,intensity: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color("ffc37b")
	l.light_energy = intensity
	l.set_meta("base43",intensity)
	l.omni_range = radius
	l.omni_attenuation = 1.48
	l.distance_fade_enabled = true
	l.distance_fade_begin = 19.0
	l.distance_fade_length = 16.0
	l.shadow_enabled = false
	host.add_child(l)
	lamps.append(l)

func _ferry(p: Vector3,heading: float) -> void:
	# 旧岩舟的十道肋骨、首尾翘头、三道坐板与撑篙。独立靠在冲积沙脊上。
	var hull := Batch.new()
	var last := PackedVector3Array()
	for j in 15:
		var t := float(j-7)/7.0
		var z := t*4.12
		var w := .123+1.067*(1-t*t)
		var rise := t*t*t*t*.726
		var row := PackedVector3Array()
		for u in [-1.0,-.82,-.61,.61,.82,1.0]:
			var h := .71 if absf(u)>.96 else (.24 if absf(u)>.71 else .0)
			row.append(Vector3(w*u,rise+h,z))
		if j>0:
			for k in 5:
				hull.quad(last[k],last[k+1],row[k+1],row[k],1 if k!=2 else 2,.83+.147*cos(k*1.7),1.24)
			for k in [0,5]:
				hull.prism(last[k],row[k],.085,.099,2)
		if j%2 or j in [0,4,14]:
			for k in 5:
				hull.prism(row[k]+U*.038,row[k+1]+U*.038,.08,.092,1)
		if j in [4,7,10]:
			hull.prism(row[0]-U*.133,row[-1]-U*.133,.387,.084,2)
		last = row
	hull.rope(Vector3(-.694,1.02,-3.371),Vector3(.809,.74,3.328),.047,1,8)
	var ship := hull.finish(art.surface,"43_回舟滩小舟")
	ship.rotation.y = heading
	ship.position = p
	ship.visibility_range_end = 163
	host.add_child(ship)

func _rest_places() -> void:
	var gallery = host.ground.gallery
	for key in gallery.alcoves:
		var data: Array = gallery.alcoves[key]
		var x: Vector3 = data[4]
		var middle: Vector3 = data[2]+x*4.55
		var yaw := atan2(-x.x,-x.z)
		var along := Vector3.RIGHT.rotated(U,yaw)
		var outward := -x
		var h := -INF
		for a in [-1,1]:
			for side in [-1,1]:
				var probe: Vector3 = middle+along*2.658*a+outward*.83*side
				h = maxf(h,road.floor_at(probe))
		middle.y = h+.089
		var holder := Batch.new(middle)
		var slab := middle-U*.077
		holder.prism(slab-along*2.77,slab+along*2.77,1.772,.154,0)
		for j in range(-4,5):
			var step: Vector3 = middle+along*j*.61
			holder.prism(step-U*.153,step-U*.721,.601,1.62,12 if j%4==1 else 0)
		road.add_obstacle(middle+U*1.55,Vector3(5.54,4.36,1.772),yaw,"临岸小栈 "+data[5])
		var seat := _at(middle,yaw,"rest",Vector3(-.06,0,.227),false)
		var left := middle-along*2.39
		var right := middle+along*2.39
		var mat := 14 if data[0]=="D43_44" else 6
		for post in [left,right]:
			holder.prism(post,post+U*3.19,.165,.173,1)
			holder.prism(post,post+U*.235,.272,.277,0)
			holder.prism(post+U*.67,post+U*.811,.193,.189,8)
			holder.prism(post+U*2.21,post+outward*.771+U*2.967,.092,.088,2)
			holder.prism(post+U*3.105-outward*.827,post+U*2.945+outward*.994,.122,.173,1)
		for j in range(-5,6):
			var beam: Vector3 = outward*j*.19+U*(3.133-j*.017+.004*j*j)
			holder.prism(left+beam-along*.309,right+beam+along*.309,.198,.117,mat,.88+.135*sin(j*1.8))
		for j in 17:
			var eave: Vector3 = left-along*.283+along*j*.336
			holder.rope(eave-outward*1.04+U*3.369,eave+outward*1.022+U*3.185,.057,mat,6)
		holder.prism(left+U*2.738,right+U*2.738,.211,.189,1)
		var board := middle+U*2.742+outward*.16
		_put("sign",board,yaw,false)
		host.add_child(art.label(data[5],board+outward*.083,yaw,.0086))
		var lantern := left+U*2.93+outward*.717
		_put("lantern",lantern,yaw,false)
		_lamp(lantern-U*.61,6.77,1.719)
		var nook := middle-along*1.682
		var stop := middle+along*1.714
		match key:
			"rest0":
				_put("jar",nook,yaw,false)
				_put("basket",stop,yaw,false)
				holder.prism(left+U*1.08,right+U*1.08,.095,.125,13)
				_at(middle,yaw,"trough",Vector3(0,.92,-.479),false).rotation.y += PI*.5
				for a in [-.737,.737]:
					var v: Vector3 = middle+along*a-outward*.477
					holder.prism(v,v+U*.923,.139,.128,1)
			"rest1":
				_put("coil",nook,yaw,false)
				_put("bollard",stop,yaw,false)
				var brink: PackedVector3Array = gallery.sections[data[0]][data[1]].bank[-1]
				var pier := brink[2].lerp(brink[3],.44)
				var weathered := _put("rock",pier-U*1.21,yaw,false)
				weathered.scale = Vector3(2.3,1.38,6.7)
				_ferry(pier-U*.11,yaw+PI*.5)
			"rest2":
				_put("coil",nook,yaw,false)
				_put("woodpile",stop,yaw,false)
				_put("coil",stop+U*.782,yaw,false)
			"rest3":
				_put("woodpile",nook,yaw,false)
				_put("jar",stop,yaw,false)
				for j in 5:
					var brick := right+U*(.309*j+.337)-outward*.389
					holder.prism(brick-along*.252,brick+along*.252,.479,.294,14)
			"rest4":
				_put("crate",nook,yaw,false)
				_put("grain",stop,yaw,false)
				_put("banner",right+U*2.989+outward*.713,yaw,false)
			"rest5":
				_put("lantern",right+U*2.784+outward*.71,yaw,false)
				_put("brake",nook,yaw,false)
				_put("sack",stop,yaw,false)
			"rest6":
				_put("jar",nook,yaw,false)
				_put("jar",stop,yaw,false)
				_put("fern",stop+U*.667,yaw,false)
			"rest7":
				_put("basket",nook,yaw,false)
				_put("bowl",stop,yaw,false)
				holder.rope(stop+U*3.081,stop+U*1.467,.021,4)
				_put("bowl",stop+U*1.402,yaw,false)
			"rest8":
				_put("grain",nook,yaw,false)
				_put("carrier",stop,yaw,false)
				_put("banner",right+U*2.969+outward*.693,yaw,false)
		var canopy := holder.finish(art.surface,"43_歇脚_"+data[5])
		canopy.visibility_range_end = 223
		host.add_child(canopy)
		rests[key] = [middle,seat,lantern]

func _at(c: Vector3,angle: float,key: String,offset: Vector3,solid:=true,small:=false) -> MeshInstance3D:
	return _put(key,c+offset.rotated(U,angle),angle,solid,small)

func _bell_pull(key: String,c: Vector3,yaw: float) -> void:
	# 两根贯梁之间吊闸索。上端穿过导向铜套，下端朱漆环只在工位附近可拉。
	var beam := Batch.new()
	var eye := Vector3(.91,3.626,-.927)
	beam.prism(Vector3(-1.98,3.713,eye.z),Vector3(1.98,3.713,eye.z),.168,.186,1)
	for x in [-1.978,1.978]:
		beam.prism(Vector3(x,3.57,eye.z),Vector3(x,3.82,eye.z),.219,.249,4)
	beam.rope(eye-U*.177,eye+U*.123,.065,4,10)
	beam.rope(eye-U*.078,eye-U*.193,.079,3,10)
	beam.rope(eye-U*.068,eye-U*2.061,.014,9)
	var bracket := beam.finish(art.surface,"43_料闩梁_"+key)
	bracket.position = c
	bracket.rotation.y = yaw
	host.add_child(bracket)
	var handle := Batch.new()
	for j in 20:
		var a := TAU*j/20.0
		var b := TAU*(j+1)/20.0
		handle.rope(Vector3(cos(a),sin(a),0)*.119,Vector3(cos(b),sin(b),0)*.119,.021,4 if j in [4,5] else 8,8)
	handle.rope(U*.116,U*.486,.019,9,8)
	for j in 4:
		handle.rope(U*(.137+j*.023),U*(.158+j*.023),.029,8 if j%2==0 else 4,9)
	var ring := handle.finish(art.surface,"43_朱环_"+key)
	ring.rotation.y = yaw
	ring.position = c+Vector3(eye.x,1.271,eye.z).rotated(U,yaw)
	ring.visibility_range_end = 45.0
	host.add_child(ring)
	lanyards[key] = ring

func _room(key: String) -> void:
	var shop: Array = road.shops[key]
	var c: Vector3 = shop[0]
	var yaw: float = shop[1]
	var roof := "roof0"
	if key in ["steam","fire"]:
		roof = "roof1"
	if key.begins_with("send"):
		roof = "roof2"
	if key=="inn":
		roof = "roof3"
	_put("hall",c,yaw)
	_put(roof,c,yaw)
	var sign := art.hook("hall","门额")
	_at(c,yaw,"sign",sign)
	host.add_child(art.label(shop[2],c+(sign+Vector3.BACK*.084).rotated(U,yaw),yaw))
	var hook := art.hook("hall","左灯")
	var l := _at(c,yaw,"lantern",hook)
	_lamp(l.position+art.hook("lantern","灯芯"),4.8,1.12)
	_at(c,yaw,"banner",art.hook("hall","右灯"),false,true)
	_at(c,yaw,"dust",Vector3(-1.22,0,1.38),false,true)
	_at(c,yaw,"sack",Vector3(3.92 if key=="steam" else -3.92,0,-2.93))
	_at(c,yaw,"jar",Vector3(3.72,0,-2.79 if key=="inn" else 2.79))
	_lamp(c+Vector3(0,2.96,.23).rotated(U,yaw),5.5,1.48)
	var station := Vector3(0,0,-1.58)
	var side := -signf(c.x)
	if key=="inn":
		side = 1.0
	var relic := Vector3(side*3.87,0,-1.53)
	if key in ["catch","grind","steam"]:
		_bell_pull(key,c,yaw)
	match key:
		"catch","foot":
			var foot := station+Vector3(-1.12,0,.279)
			_at(c,yaw,"handpress",foot)
			machines[key+"_arm"] = _at(c,yaw,"hammer",foot+art.hook("handpress","支点"))
			ingredients.mount(self,key,_at(c,yaw,"mortar",station))
			machines[key] = _at(c,yaw,"pestle",station+art.hook("mortar","臼心"))
			var pin := Batch.new()
			pin.rope(Vector3.ZERO,U*.871,.038,3,9)
			for h in [0.0,.871]:
				pin.rope(U*h+Vector3.BACK*.129,U*h+F*.39,.031,4,10)
			var link := pin.finish(art.surface,"43_滑销与杵耳")
			link.rotation.y = yaw
			host.add_child(link)
			linkages[key] = link
			var guard := c+(foot+Vector3(-.73,.59,0)).rotated(U,yaw)
			road.add_obstacle(guard,Vector3(1.05,1.18,.33),yaw,"踏板行程 "+key)
			_at(c,yaw,"grain",Vector3(1.25,0,-1.53))
			if key=="catch":
				var old_basket := _at(c,yaw,"basket",relic)
				var willow := Batch.new()
				for j in 3:
					var x := .129*(j-1)
					willow.rope(Vector3(x,.007,.254),Vector3(x,.064,.357),.011,5)
					willow.rope(Vector3(x,.064,.357),Vector3(x,.246,.424),.011,5)
				old_basket.add_child(willow.finish(art.surface,"43_补筐三篾"))
				traces.append([4,old_basket,Vector3(0,.255,.426)])
			else:
				var pivot := _at(c,yaw,"handpress",relic)
				var pedal := Batch.new()
				pedal.prism(Vector3(.38,.85,0),Vector3(-.93,.32,.034),.123,.106,1)
				pedal.prism(Vector3(-1.12,.34,.034),Vector3(-.73,.34,.034),.339,.061,2)
				var pressed := pedal.finish(art.surface,"43_矮踏杆")
				pivot.add_child(pressed)
				traces.append([1,pivot,Vector3(-.95,.374,.056)])
			_at(c,yaw,"crate",Vector3(side*3.62,0,-.24))
		"stone","grind":
			_at(c,yaw,"millbase",station)
			machines[key] = _at(c,yaw,"millstone",station+art.hook("millbase","上磨座"))
			ingredients.mount(self,key,_at(c,yaw,"sieve",Vector3(side*3.08,0,-.13)))
			var witness := _at(c,yaw,"millstone" if key=="grind" else "jar",relic)
			if key=="grind":
				road.add_obstacle(witness.position+U*.28,Vector3(1.236,.56,1.236),yaw,"旧磨石")
				traces.append([0,witness,Vector3(.192,.284,.183)])
			else:
				traces.append([2,witness,Vector3(0,.575,.215)])
		"steam","fire":
			_at(c,yaw,"kiln",station)
			var seat := station+art.hook("kiln","笼座")
			var pot := _at(c,yaw,"steamer",seat)
			machines[key] = _at(c,yaw,"lid",seat+U*.269)
			ingredients.mount(self,key,pot)
			_at(c,yaw,"press",Vector3(side*3.34,0,-.28))
			if key=="fire":
				var wood := _at(c,yaw,"woodpile",relic)
				traces.append([6,wood,Vector3(0,.466,.465)])
			else:
				var table := _at(c,yaw,"board",Vector3(-3.31,0,-2.288))
				traces.append([5,table,Vector3(.02,.842,.308)])
				for j in [-.29,.29]:
					_at(c,yaw,"bowl",Vector3(-3.31+j,.839,-2.288))
			_lamp(c+Vector3(0,.48,-.44).rotated(U,yaw),2.15,1.19)
		"send0","send1":
			_at(c,yaw,"board",station)
			_at(c,yaw,"carrier",station+U*.839)
			_at(c,yaw,"brake",Vector3(side*3.42,0,-.12))
			var witness := _at(c,yaw,"coil" if key=="send1" else "basket",relic)
			traces.append([3,witness,Vector3(.118,.101,.174)] if key=="send1" else [7,witness,Vector3(0,.467,.449)])
		"inn":
			_at(c,yaw,"board",station)
			shared = _at(c,yaw,"cake",station+U*.839)
			_at(c,yaw,"bowl",station+Vector3(-.579,.839,.043))
			_at(c,yaw,"bowl",station+Vector3(.579,.839,.043))
			_at(c,yaw,"rest",Vector3(-2.517,0,.873))
			var sill := _at(c,yaw,"board",Vector3(3.36,0,3.008))
			traces.append([11,sill,Vector3(.332,.843,-.268)])
			_at(c,yaw,"tray",Vector3(2.73,.839,3.008))
			for x in [3.51,4.013]:
				_at(c,yaw,"bowl",Vector3(x,.839,3.008))
	# 灶台短边正对入口，后檐的挡光体留在实体墙内。
	var occlusion := OccluderInstance3D.new()
	var plane := BoxOccluder3D.new()
	plane.size = Vector3(9.45,3.45,.108)
	occlusion.occluder = plane
	occlusion.position = c+Vector3(0,1.76,-3.89).rotated(U,yaw)
	occlusion.rotation.y = yaw
	host.add_child(occlusion)

func _drive() -> void:
	var gate := O+Vector3(-3.1,0,-8.05)
	_put("sluice",gate)
	gear.shutter = _put("shutter",gate+art.hook("sluice","升降槽"))
	sluice_y = gear.shutter.position.y
	gear.handle = _put("ratchet",gate+art.hook("sluice","闸柄"))
	_put("valve",gate+Vector3(-.52,.91,.02))
	_put("bollard",gate+Vector3(1.42,0,.035))
	var axle := O+Vector3(-6.59,2.96,-13.98)
	var b := Batch.new(O)
	var wet := Batch.new(O)
	var falls := Batch.new(O)
	var drum := gate+Vector3(0,2.947,-.777)
	gear.windlass = _put("windlass",drum)
	for side in [-1,1]:
		var pad := drum+Vector3(.644*side,0,0)
		b.prism(Vector3(pad.x,O.y,pad.z),pad,.162,.162,1)
		b.rope(pad-Vector3.RIGHT*.084,pad+Vector3.RIGHT*.084,.195,4,12)
		b.rope(drum+Vector3(.356*side,.199,0),gate+Vector3(.356*side,2.674,0),.025,9)
		road.add_obstacle(pad-U*1.474,Vector3(.162,2.947,.162),0,"卷闸轴座")
	gear.wheel = _put("paddle",axle)
	var x1 := float(art.models["43_gear36"].radius)+float(art.models["43_gear24"].radius)
	var x2 := float(art.models["43_gear20"].radius)+float(art.models["43_gear30"].radius)
	var second := axle+Vector3.RIGHT*x1
	var third := second+Vector3.RIGHT*x2
	# 二、三轴均从轮叶扫掠面之前起步。两级齿轮分属两个深度，凸轮与前轴瓦独立。
	gear.g36 = _put("gear36",axle+Vector3.BACK*2.035)
	gear.g24 = _put("gear24",second+Vector3.BACK*2.035)
	gear.g30 = _put("gear30",second+Vector3.BACK*2.592)
	gear.g20 = _put("gear20",third+Vector3.BACK*2.592)
	gear.cam = _put("cam",third+Vector3.BACK*3.158)
	var foot_offset := art.hook("journal","脚榫")-art.hook("trestle","瓦座")
	for center in [axle,second,third]:
		var start := -1.52 if center==axle else 1.52
		var shaft: Vector3 = center+Vector3.BACK*((start+4.16)*.5)
		var spindle := _put("axle",shaft)
		var coupling := _put("coupler",center+Vector3.BACK*3.68)
		turning.append([spindle,coupling])
		for depth in [start,4.16]:
			var journal: Vector3 = center+Vector3.BACK*depth
			var bearing := _put("journal",journal)
			var leg := _put("trestle",journal+foot_offset,PI if depth==start else 0.0)
			journals.append([bearing,leg])
			var ground: Vector3 = journal+foot_offset
			b.prism(ground,Vector3(ground.x,O.y,ground.z),2.06,1.55,0)
			b.rope(shaft,journal,.125,3,12)
	road.add_obstacle(axle+Vector3(1.29,-.03,1.32),Vector3(8.25,5.86,7.25),0.0,"轮架和铜衬轴座")
	# 高架木渡槽在下水唇处结束。水幕随闸门衰减。
	for i in 4:
		var f := O+Vector3(-8.91,6.15,axle.z-O.z-1.7-3.4*i)
		_put("flume",f)
		var v := f+U*.42
		wet.top(v+Vector3(-.76,0,-1.7),v+Vector3(-.76,0,1.7),v+Vector3(.76,0,1.7),v+Vector3(.76,0,-1.7),0)
		for side in [-1,1]:
			var foot := f+Vector3(.797*side,-.147,0.0 if i==0 else -1.281)
			b.prism(foot,foot-U*6.003,.236,.233,1)
			road.add_obstacle(foot-U*3.0015,Vector3(.236,6.003,.233),0,"渡槽桩")
	var pour := Vector3(O.x-8.91,O.y+6.57,axle.z)
	falls.quad(pour+Vector3.LEFT*.57,pour+Vector3.RIGHT*.57,pour+Vector3(.57,-6.546,.323),pour+Vector3(-.57,-6.546,.323),2)
	host.add_child(wet.finish(art.water,"43_木槽蓄水"))
	water_sheet = falls.finish(art.water,"43_泄水")
	host.add_child(water_sheet)
	var big := O+Vector3(24,9.7,-67)
	gear.crown = _put("crown",big)
	for dz in [-3.0,3.0]:
		var seat: Vector3 = big+Vector3.BACK*dz
		b.prism(seat-U*14,seat,1.35,1.63,1)
		b.prism(seat+Vector3(-6,-14,0),seat,1.07,1.08,1)
		b.prism(seat+Vector3(6,-14,0),seat,1.07,1.08,1)
		b.rope(big,seat+Vector3.BACK*signf(dz),.78,3,14)
	# 折廊下的水道承接两层视线，水面低于桥下路。
	var basin := Batch.new(O)
	for x in range(-625,625,25):
		var p := O+Vector3(x*.1,-2.84,14)
		basin.top(p,p+Vector3(2.5,0,0),p+Vector3(2.5,0,-143),p+Vector3(0,0,-143),0,1.0,1.9)
	host.add_child(basin.finish(art.water,"43_岩厅下潭"))
	host.add_child(b.finish(art.surface,"43_轮座与挑梁"))
	_lamp(gate+Vector3(-1.42,2.77,1.512),7.3,1.8)
	_lamp(second+Vector3(.47,2.08,3.18),8.0,1.85)

func _lines() -> void:
	var b := Batch.new(O)
	for i in road.line_anchors.size():
		var pair: Array = road.line_anchors[i]
		var a: Vector3 = pair[0]+U*PIER
		var d: Vector3 = pair[1]+U*PIER
		var yaw := atan2(a.x-d.x,a.z-d.z)
		var slope := a.direction_to(d)
		var normal := (U-slope*slope.y).normalized()
		var radius := art.hook("sheave","绳槽").y+.031
		var from := a+art.hook("gantry","承载轴")+normal*radius
		var to := d+art.hook("gantry","承载轴")+normal*radius
		var pulleys := []
		for pos in [a,d]:
			for s in [-1,1]:
				var anchor: Vector3 = pos+Vector3(1.16*s,0,0).rotated(U,yaw)
				var along := Vector3.BACK.rotated(U,yaw)*1.023
				for height in 4:
					var mid := anchor-U*(.5+height)*PIER*.25
					var size := .526+.024*height
					b.prism(mid-along,mid+along,size,PIER*.25,12 if height==3 else 0,.79+height*.047)
				for h in [.088,.401,1.201]:
					b.prism(anchor-along-U*h,anchor+along-U*h,.624,.067,4 if h==.088 else 1)
				road.add_obstacle(anchor-U*PIER*.5,Vector3(.624,PIER,2.046),yaw,"索柱压脚基座")
			var frame := _put("gantry",pos,yaw)
			var wheel := _put("sheave",pos+art.hook("gantry","承载轴"),yaw+PI*.5)
			pulleys.append(wheel)
			clamps.append([frame,wheel,normal,radius])
		b.rope(from,to,.031,9)
		# 到站时两只滑轮仍在直绳段上，篮子离开斜撑。向上法线决定绳与轮心的切点。
		var lift := from+normal*(.103+.031)+slope*1.12
		var trolley := _put("trolley",lift,yaw)
		trolley.basis = Basis(U,yaw)*Basis(Vector3.RIGHT,asin(slope.y))
		var hook := lift+trolley.basis*art.hook("trolley","提吊环")-art.hook("carrier","提环")
		var basket := _put("carrier",hook,yaw)
		var load := Node3D.new()
		load.name = "43_双糕提篮"+str(i+1)
		load.position = hook+art.hook("carrier","盛放面")
		load.rotation.y = yaw
		host.add_child(load)
		for side in [-1,1]:
			var piece := _put("cake",load.position,yaw,false)
			piece.reparent(load,false)
			piece.position = Vector3(.164*side,0,0)
			piece.rotation.y = side*.26
		suspended.append([lift,to-from-slope*2.24,trolley,basket,load,hook-lift])
		cord_ends.append([from,to,pulleys,yaw])
	host.add_child(b.finish(art.surface,"43_三条牵索"))

func _arrival() -> void:
	# 栈口横向过道以 z=7 为中心；糕案、两盏挑灯和凳子全部退到南侧。
	var table := O+Vector3(1.42,0,9.71)
	_put("board",table)
	returned = _put("cake",table+U*.839)
	_put("bowl",table+Vector3(.664,.839,0))
	_put("roll",table+Vector3(-.633,.839,0))
	var lamp_edge := table+Vector3(.872,.839,.329)
	var bent := Batch.new(lamp_edge)
	bent.prism(lamp_edge,lamp_edge+U*1.617,.069,.065,1)
	bent.prism(lamp_edge+U*1.558,lamp_edge+Vector3(-.972,1.558,0),.071,.082,2)
	bent.prism(lamp_edge+U*1.192,lamp_edge+Vector3(-.323,1.555,0),.046,.039,1)
	bent.rope(lamp_edge,lamp_edge+U*.107,.064,4,10)
	host.add_child(bent.finish(art.surface,"43_留饭灯架"))
	guest_lantern = _put("lantern",lamp_edge+Vector3(-.833,1.516,0),0,false)
	_lamp(guest_lantern.position+art.hook("lantern","灯芯"),3.94,1.66)
	guest_lamp = lamps.back()
	var bench := _put("rest",O+Vector3(-7.48,0,10.14))
	traces.append([8,bench,Vector3(.401,.499,-.101)])
	_put("dust",O+Vector3(-7.48,0,9.36),0,false,true)
	var post := _put("bollard",O+Vector3(10.08,Road.RISE,-102.74))
	traces.append([9,post,Vector3(0,.927,0)])
	var coil := _put("coil",O+Vector3(2.43,0,-84.58))
	traces.append([10,coil,Vector3(.041,.101,-.239)])
	_put("brake",O+Vector3(7.42,0,-45.28))
	for side in [-1,1]:
		for n in 2:
			_put("railing",O+Vector3(side*(5.41+n*3.31),0,-49.72))
		_put("railing",O+Vector3(side*10.91,Road.RISE,-96.37))
	var seedling := RandomNumberGenerator.new()
	seedling.seed = 43357
	for side in [-1,1]:
		var p := O+Vector3(side*4.69,0,9.61)
		_put("lampstand",p,PI if side==1 else 0.0)
		var light := p+art.hook("lampstand","挑灯").rotated(U,PI if side==1 else 0.0)
		_put("lantern",light)
		_lamp(light+art.hook("lantern","灯芯"),5.67,1.57)
		for j in 12:
			var z := 1.46-12*(j%4)-seedling.randf_range(0.0,1.08)
			var q := O+Vector3(side*(10.72-seedling.randf()*.48),0,z)
			_put("fern" if j%3 else "grass",q,seedling.randf()*TAU,false,true)
		for j in 6:
			if j>=5:
				continue
			var q := O+Vector3(side*(22+seedling.randf_range(1,12)), -4.7,-7-j*9)
			var outcrop := _put("rock",q,seedling.randf_range(-1,1),false)
			outcrop.scale = Vector3(seedling.randf_range(4,7.5),seedling.randf_range(8,18),seedling.randf_range(5,9))
	for id in Road.PORTS:
		var port: Array = Road.PORTS[id]
		var normal: Vector3 = port[1]
		var yaw := atan2(-normal.x,-normal.z)
		var p: Vector3 = port[0]-normal*10
		var node := _put("terminal",p,yaw)
		var title := art.label("循灯回栈",p+U*1.67-normal*.08,yaw,.012)
		host.add_child(title)
		ends[id] = [node,title]

func _mementos() -> void:
	# 工坊给用过的器物系谷穗结。小坠贴在实物表面，读过后露出朱线，存退时复原。
	var attachments := Batch.new(O)
	marks.resize(12)
	for record in traces:
		var id: int = record[0]
		var item: MeshInstance3D = record[1]
		var eye: Vector3 = item.transform*record[2]
		var flat: bool = id in [0,1,3,5,8,9,10,11]
		var z := U if flat else item.basis.z
		var x := item.basis.x
		var y := x.cross(z)
		var centre := eye+z*.008
		var loop := Batch.new(centre)
		var r := .062 if id!=7 else .097
		for j in 12:
			var a := TAU*j/12
			var b := TAU*(j+1)/12
			var p := centre+(cos(a)*x+sin(a)*y)*r
			var q := centre+(cos(b)*x+sin(b)*y)*r
			attachments.rope(p,q,.009,8 if id==7 else 4,5)
			if j<6:
				var knot := centre+z*.012+y*(.038-.017*j)
				loop.rope(knot,knot+x*(-.036 if j%2 else .036)-y*.022,.009,8,5)
		loop.rope(centre+z*.009-y*.066,centre+z*.009+y*.055,.006,9)
		var mark := loop.finish(art.surface,"43_朱线谷结_%02d" % id)
		mark.visibility_range_end = 22
		host.add_child(mark)
		marks[id] = mark
	# 桥底回篮铃的两片铜圈与拱梁相连。局部桥面高程减去梁厚。
	var bell := O+Vector3(2.42,0,-85.4)
	attachments.rope(bell+U*5.37,bell+U*2.776,.023,9)
	for k in [-1,1]:
		var hub: Vector3 = bell+Vector3(.093*k,2.62,.072*k)
		attachments.rope(bell+U*2.776,hub+U*.12,.019,9)
		for j in 17:
			var a := TAU*j/17
			var b := TAU*(j+1)/17
			attachments.rope(hub+Vector3(sin(a),cos(a),0)*.12,hub+Vector3(sin(b),cos(b),0)*.12,.022,4,6)
	var detail := attachments.finish(art.surface,"43_十二道铜扣与回篮铃")
	detail.visibility_range_end = 132
	host.add_child(detail)

func build(parent: Node3D,world: Road,catalog: Art) -> void:
	host = parent
	art = catalog
	road = world
	_drive()
	feed.build(self)
	_arrival()
	for key in road.shops:
		_room(key)
	_lines()
	_mementos()
	_rest_places()
	host.ground.foundation.make_detail(self)

func focus(p: Vector3,force:=false) -> void:
	if not force and last_focus.is_finite() and p.distance_squared_to(last_focus)<9:
		return
	last_focus = p
	for item in assets:
		if item.has_meta("split43"):
			continue
		var id: String = item.get_meta("source43")
		var coarse := art.low or (host.to_local(item.global_position) if item.get_parent()!=host else item.position).distance_squared_to(p)>36*36
		var expected := id+("L" if coarse else "H")
		if item.mesh.resource_name!=expected:
			item.mesh = art.mesh(id,coarse)
	for item in removable:
		item.visible = not art.low
	var small := art.low or Feed.BASE.distance_squared_to(p)>36*36
	if small!=feed.coarse:
		feed.detail(art,small)
	view_cull = p.distance_squared_to(O)>245.0*245.0

func lighting(dusk: float) -> void:
	for light in lamps:
		light.light_energy = float(light.get_meta("base43"))*(1.0+.39*dusk)

func sync(s: Dictionary,dt: float,instant:=false) -> void:
	var water := float(s.speed[0])
	var gate := float(s.sluice)
	var ratio := 1.5
	var turn := float(s.phase[0])
	var middle := PI/24.0-turn*ratio
	gear.shutter.position.y = move_toward(gear.shutter.position.y,sluice_y+gate*.956,1.0 if instant else dt*1.12)
	for ring in lanyards.values():
		ring.position.y = O.y+1.271+(gear.shutter.position.y-sluice_y)*.151
	gear.handle.rotation.z = (gear.shutter.position.y-sluice_y)*4.9
	gear.windlass.rotation.x = (gear.shutter.position.y-sluice_y)/.206
	gear.wheel.rotation.z = turn
	gear.crown.rotation.z = float(s.phase[3])*.25
	host.ground.foundation.sync(s)
	gear.g36.rotation.z = turn
	gear.g24.rotation.z = middle
	gear.g30.rotation.z = middle
	gear.g20.rotation.z = PI/20.0-middle*ratio
	gear.cam.rotation.z = gear.g20.rotation.z
	for i in 3:
		for item in turning[i]:
			item.rotation.z = [turn,middle,PI/20.0-middle*ratio][i]
	feed.sync(s,not view_cull,instant)
	water_sheet.visible = water>.001
	ingredients.sync(s)
	for key in ["catch","foot","grind","stone"]:
		var node: MeshInstance3D = machines[key]
		var progress := float(s.progress) if s.work==key else 0.0
		if key in ["catch","foot"]:
			var phase := float(s.phase[1])*3 if key=="catch" else TAU*progress*4
			var lift := .187*(1.0-cos(phase))
			node.position.y = O.y+.14+lift
			var angle := asin(lift/.952)
			var arm: MeshInstance3D = machines[key+"_arm"]
			arm.basis = Basis(U,road.shops[key][1])*Basis(Vector3.BACK,angle)
			linkages[key].position = arm.transform*art.hook("hammer","杵榫")
		elif key in ["grind","stone"]:
			node.rotation.y = road.shops[key][1]+(float(s.phase[3]) if key=="grind" else TAU*progress*3)
	for i in suspended.size():
		var v: Array = suspended[i]
		var active: bool = s.line==i
		var u := float(s.travel) if active else float(s.rewind[i])
		var center: Vector3 = v[0]+v[1]*u
		v[2].position = center
		v[3].position = center+v[5]
		v[4].position = v[3].position+art.hook("carrier","盛放面")
		v[4].visible = active
		for pulley in cord_ends[i][2]:
			pulley.basis = Basis(U,cord_ends[i][3]+PI*.5)*Basis(Vector3.BACK,-u*v[1].length()/.271)
	shared.visible = s.shared>0
	returned.visible = s.taken>0
	guest_lantern.visible = returned.visible
	guest_lamp.visible = returned.visible
	if instant:
		bounce = 0
	elif seats<int(s.shared):
		bounce = .5
	seats = int(s.shared)
	bounce = maxf(0,bounce-dt)
	var ease := bounce*2.0
	var beat := sin((1.0-ease)*PI*3.0)*ease*ease
	shared.scale = Vector3(1.0+beat*.13,1.0-beat*.21,1.0+beat*.13)
	shared.rotation.z = beat*.051
	if instant or remembered!=s.stories.size():
		for i in marks.size():
			marks[i].visible = i in s.stories
		remembered = s.stories.size()
