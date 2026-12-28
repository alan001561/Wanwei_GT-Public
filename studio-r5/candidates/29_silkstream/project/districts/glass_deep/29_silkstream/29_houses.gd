extends RefCounted
const M = preload("29_mesh.gd")
const P = preload("29_craft.gd")
const Art = preload("29_finishes.gd")
const Road = preload("29_waterway.gd")
const Order = preload("29_weaver.gd")

const HOME := {
	"dye":["染泉堂",Vector3(9,0,-6),-PI/2,11.7,9.5,Color("96452e"),Color("375760")],
	"loom":["听梭坊",Vector3(9,0,-21),-PI/2,11.8,10.45,Color("91382c"),Color("3b6365")],
	"hall":["合席廊",Vector3(9,0,-36),-PI/2,12.2,9.4,Color("b63e29"),Color("40546a")],
	"inn":["暖食轩",Vector3(9,0,13.8),-PI/2,11.6,10.1,Color("915135"),Color("385457")],
	"market":["风秤铺",Vector3(-26,0,-10.8),PI/2,11.8,9.9,Color("924336"),Color("50475c")],
	"ferry":["归舟舍",Vector3(-26,0,-34),PI/2,13.35,9.3,Color("915035"),Color("3e5e6e")]
}
const NOTES := [
	["四盏留色","栀子将四盏染汤排成一行，最浅的那盏留给刚学会提线的小豆。她说，颜色也要慢慢尝。"],
	["雨前药箕","茜根从山背回来，见雨脚近了，便把药箕垫在两根短竹上。红根背面还沾着湿土。"],
	["留着的梭","米团把金色纬线多绕了一圈。往年小满来得晚，这一梭总要等她坐下才打进去。"],
	["换下的索","老麦把磨得发亮的踏索换掉，连同一小块蜂蜡留在机后。踏板又能一高一低地唱了。"],
	["一双空箸","藕圆把四只小碗摆齐，又添一双箸。她不问你从哪一条路来，端起碗就算同桌。"],
	["团花未合","绣绷上的藕花还有一瓣没收针。最后一瓣由带菜赴席的人挑色，这是织坊的老习惯。"],
	["饭盒的结","小粟叠了三层食盒。上层放花糕，底层盛甜汤，包巾的结要落在提梁两边。"],
	["一勺泉汤","芋头将第一勺汤留在暖壶里。赶上夜渡的人推门就能闻到姜香。"],
	["秤盘里的风","麦穗把晾过的布和刚出缸的布各称一次。雨后的店旗垂得低，先挂远离门的那根杆。"],
	["折角寄信","山药把包巾角折成一叶小舟。看到船头朝着西边，就知道这份饭要捎到下游。"],
	["褪去的水线","青瓷罐上留了三圈浅痕。泉水涨得最高的那夜，绿豆借它把新纱托过了水沟。"],
	["最后一盏","归舟舍的灯每晚比别处迟熄一刻。香菱说，听见系舟铃再开饭，末班的客人就不落单。"]
]
var d: Art
var w: Road
var court: Node3D
var halls := {}
var letters := []
var racks := {}
var detail := []
var curtain_masters := []
var lights := []
var signs := []
var font: SystemFont

func make(parent: Node3D,paint: Art,terrain: Road) -> void:
	d = paint
	w = terrain
	court = M.group(parent,"织坊六院")
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Droid Sans Fallback"])
	font.font_weight = 600
	var n := 0
	for key in HOME:
		_house(key,n)
		n+=1
	_drying_frames()

func _solid(tr: Transform3D,p: Vector3,size: Vector3,label: String) -> void:
	w.add_solid(tr*p,size,tr.basis.get_euler().y,label)

func _sign(parent: Node3D,title: String,at: Vector3,pixel: float=0.0046) -> Label3D:
	var text := Label3D.new()
	text.name = "29_匾_"+title
	text.text = title
	text.font = font
	text.pixel_size = pixel
	text.font_size = 80
	text.outline_size = 5
	text.modulate = Color("ffdb89")
	text.outline_modulate = Color("48211c")
	text.position = at
	text.visibility_range_end = 58
	text.double_sided = false
	parent.add_child(text)
	signs.append(text)
	return text

func _house(key: String,n: int) -> void:
	var data: Array = HOME[key]
	var house := M.group(court,data[0],data[1],data[2])
	var tr := house.transform
	var detail_root := M.group(house,"可卸木饰")
	detail.append(detail_root)
	var width: float = data[3]
	var depth: float = data[4]
	var h := width*0.5
	var lacquer: Color = data[5]
	var tile: Color = data[6]
	var b := M.new()
	var fine := M.new()
	var shadow := Color("565150")
	# 原石同高地坪，青砖围边，不设跨门槛台阶。
	for j in range(12):
		var z := -depth*(j+0.5)/12.0
		var tone := Color("9e7353").darkened((j*5%7)*0.018)
		b.timber(Vector3(0,-0.065,z),Vector3(width-0.23,0.14,depth/12-0.008),tone,M.WOOD,Basis.IDENTITY,0.006)
	for side in [-1,1]:
		var x: float = side*h
		for row in [0,-depth*0.51,-depth]:
			var p := Vector3(x,0,row)
			_post(b,fine,p,lacquer)
			_solid(tr,p+Vector3.UP*1.84,Vector3(0.51,3.68,0.51),data[0]+"柱脚")
		for span in 2:
			var z := -depth*(0.25+span*0.5)
			_screen(b,fine,Vector3(x,0,z),depth*0.48,PI/2,side)
		_solid(tr,Vector3(x,1.86,-depth/2),Vector3(0.214,3.72,depth),data[0]+"窗壁")
		_post(b,fine,Vector3(side*2.32,0,0),lacquer)
		_solid(tr,Vector3(side*2.32,1.88,0),Vector3(0.518,3.76,0.518),data[0]+"门柱")
		for level in [0.17,0.83,3.09]:
			b.timber(Vector3(side*(h+2.32)*0.5,level,-0.01),Vector3(h-2.27,0.124,0.148),M.TEA)
		var center: float = side*(h+2.32)*0.5
		b.timber(Vector3(center,0.494,-0.026),Vector3(h-2.5,0.615,0.117),M.CEDAR)
		_solid(tr,Vector3(center,0.45,0),Vector3(h-2.32,0.96,0.18),data[0]+"前槛")
		for k in 6:
			var dx := center+(h-2.53)*(k-2.5)/6.0
			fine.timber(Vector3(dx,0.482,0.054),Vector3((h-2.65)/6.58,0.465,0.044),lacquer)
			if k%2==0:
				fine.rim(Vector3(dx,0.487,0.086),Vector3.BACK,0.108,0.019,0.017,M.GOLD,M.COPPER,8)
		P.lamp(fine,Vector3(side*2.48,3.495,0.481),1.128,n%3!=2)
		_screen(b,fine,Vector3(side*width*0.25,0,-depth),width*0.485,0,side)
		for i in 3:
			var z := -depth*(i*0.5)
			var c := Vector3(x,3.37,z)
			b.timber(c,Vector3(0.79,0.177,0.766),M.DARK)
			b.timber(c+Vector3.UP*0.127,Vector3(0.92,0.118,0.923),lacquer)
			b.timber(c+Vector3.UP*0.244,Vector3(1.142,0.171,1.118),M.TEA)
			b.timber(c+Vector3.UP*0.339,Vector3(1.292,0.099,1.289),M.JADE)
			for direction in [-1,1]:
				b.beam(c-Vector3.UP*0.545,c+Vector3.BACK*direction*0.803,0.11,0.134,lacquer)
		b.timber(Vector3(side*h,3.835,-depth*0.5),Vector3(0.217,0.281,depth+1.536),lacquer)
	_solid(tr,Vector3(0,1.885,-depth),Vector3(width,3.77,0.218),data[0]+"后屏")
	for z in [0,-depth]:
		b.timber(Vector3(0,3.437,z),Vector3(width+1.103,0.242,0.285),lacquer)
		b.timber(Vector3(0,3.685,z),Vector3(width+1.359,0.226,0.321),M.DARK)
		b.timber(Vector3(0,3.554,z+0.163),Vector3(width+1.397,0.029,0.021),M.GOLD,M.COPPER)
		for k in 14:
			var x := (k-6.5)*(width/14)
			fine.timber(Vector3(x,3.433,z+0.151),Vector3(width/14-0.144,0.144,0.032),M.JADE,M.LACQUER)
			fine.rim(Vector3(x,3.435,z+0.177),Vector3.BACK,0.069,0.026,0.023,M.GOLD,M.COPPER,6)
	# 屋檐挑出，晴昼仍留一条连续天光。
	_roof(b,fine,width,depth,tile,n)
	b.timber(Vector3(0,3.245,0.308),Vector3(2.641,0.737,0.137),M.GOLD,M.COPPER)
	b.timber(Vector3(0,3.245,0.372),Vector3(2.552,0.657,0.064),Color("29474c"),M.LACQUER)
	_sign(house,data[0],Vector3(0,3.239,0.413),0.0051)
	for i in 5:
		b.timber(Vector3(0,3.724,-depth*(i+0.5)/5),Vector3(width+0.39,0.17,0.143),M.CEDAR)
	if key in Order.RACKS:
		_rack(house,b,key,tr)
	if key=="loom":
		P.bench(b,Vector3(0,0,-6.8),3.03,0.726,0.77)
		_solid(tr,Vector3(0,0.368,-6.8),Vector3(3.03,0.736,0.77),"后机台")
		for i in 7:
			P.spool(fine,Vector3((i-3)*0.369,0.963,-6.8),Vector3.UP,0.406,0.128,Art.PALETTE[i%4])
	elif key=="dye":
		for i in 4:
			var x := (i-1.5)*1.34
			P.vase(b,Vector3(x,0,-depth+0.92),1.472,M.JADE.lightened(i*0.063))
			_solid(tr,Vector3(x,0.41,-depth+0.92),Vector3(0.76,0.83,0.76),"染料瓮")
	elif key in ["inn","hall"]:
		P.bench(b,Vector3(0,0,-6.42),3.45,0.79,1.22,true)
		_solid(tr,Vector3(0,0.412,-6.42),Vector3(3.45,0.826,1.22),"合席木桌")
		for k in 4:
			var px := (k-1.5)*0.798
			P.bowl(fine,Vector3(px,0.79,-6.45),M.CELADON,1.377)
			for offset in [-0.023,0.023]:
				fine.spindle(Vector3(px+0.24+offset,0.802,-6.561),Vector3(px+0.188+offset,0.802,-6.215),0.008,M.CEDAR,M.WOOD,6)
			b.spindle(Vector3(px,0,-7.492),Vector3(px,0.472,-7.492),0.214,M.TEA,M.WOOD,12,0.268)
			_solid(tr,Vector3(px,0.253,-7.492),Vector3(0.538,0.51,0.538),"圆凳")
	else:
		P.bench(b,Vector3(0,0,-depth+1.79),3.2,0.65,0.826)
		_solid(tr,Vector3(0,0.34,-depth+1.79),Vector3(3.2,0.68,0.826),"迎客柜")
		for i in 3:
			P.meal_box(fine,Vector3((i-1)*0.782,0.65,-depth+1.79),1.179,M.CEDAR if i%2 else M.RED)
	for i in 2:
		var side := 1 if i==1 else -1
		var table := Vector3(side*(h-1.644),0,-(3.48 if i==0 else depth-3.19))
		_story(b,fine,table,n*2+i)
		_solid(tr,table+Vector3.UP*0.559,Vector3(2.24,1.119,0.987),NOTES[n*2+i][0])
		letters.append({"key":"note_%02d"%(n*2+i+1),"at":tr*(table+Vector3.BACK*1.12),
			"prop":tr*(table+Vector3.UP*1.07),"title":NOTES[n*2+i][0],"text":NOTES[n*2+i][1],"hall":key})
	b.create(house,data[0]+"木构",d.mat)
	fine.create(detail_root,"花格与器具",d.mat)
	halls[key] = {"root":house,"at":tr.origin,"tr":tr,"width":width,"depth":depth,"tone":shadow,
		"entry":tr*Vector3(0,0,2.3),"inside":tr*Vector3(0,0,-1.035)}
	var light := OmniLight3D.new()
	light.name = "29_檐下暖灯"
	light.position = Vector3(0,2.85,-2.17)
	light.light_color = Color("ffd49d")
	light.light_energy = 0.64
	light.omni_range = 8.2
	light.omni_attenuation = 1.83
	light.shadow_enabled = false
	house.add_child(light)
	lights.append(light)

func _post(b: M,fine: M,p: Vector3,col: Color) -> void:
	b.turn(p,[[0.26,0],[0.255,0.165],[0.196,0.225],[0.231,0.289],[0.204,0.345],[0.141,0.352]],M.SLATE,M.STONE,8)
	b.spindle(p+Vector3.UP*0.332,p+Vector3.UP*3.78,0.166,col,M.LACQUER,12,0.148)
	for level in [0.389,0.469,2.926,3.163]:
		fine.rim(p+Vector3.UP*level,Vector3.UP,0.178,0.021,0.032,M.GOLD,M.COPPER,12)

func _screen(b: M,fine: M,c: Vector3,wid: float,yaw: float,signum: int) -> void:
	var before := b.frame
	var second := fine.frame
	b.frame = Transform3D(Basis(Vector3.UP,yaw),c)
	fine.frame = b.frame
	b.timber(Vector3(0,0.532,0),Vector3(wid,1.064,0.204),M.CEDAR)
	b.timber(Vector3(0,2.073,0),Vector3(wid,2.058,0.062),Color("ead3a1"),M.PAPER)
	for level in [1.014,1.291,2.752,3.034,3.283]:
		b.timber(Vector3(0,level,0),Vector3(wid+0.085,0.096,0.157),M.DARK)
	for j in 9:
		var x := (j-4)*wid/8.0
		b.timber(Vector3(x,2.082,0),Vector3(0.051,2.231,0.14),M.CEDAR)
		if j==8:
			continue
		for face in [-1,1]:
			var z: float = face*0.068
			var center := Vector3(x+wid/16,2.032,z)
			var diamond := [center+Vector3.UP*0.703,center+Vector3.RIGHT*wid/16.2,center-Vector3.UP*0.703,center-Vector3.RIGHT*wid/16.2,center+Vector3.UP*0.703]
			fine.cord(diamond,0.021,M.DARK,M.WOOD,4)
			if j%2==0 and signum!=0:
				fine.rim(center,Vector3.BACK,0.103,0.024,0.023,M.TEA,M.WOOD,8)
	b.frame = before
	fine.frame = second

func _roof_point(x: float,s: float,h: float,depth: float,signum: int,extra: float=0.0) -> Vector3:
	var bend := pow(absf(x)/h,3.2)*s
	var rise := 1.96*pow(1.0-s,1.66)+0.62*bend
	return Vector3(x,3.932+rise+extra,-depth*0.5+signum*(depth*0.5+1.43)*s)

func _roof(b: M,fine: M,width: float,depth: float,col: Color,n: int) -> void:
	var half := width*0.5+1.101
	var count := 18
	for s in [-1,1]:
		for i in count:
			var x := (float(i)/count*2-1)*half
			var next := (float(i+1)/count*2-1)*half
			for j in 6:
				var a := _roof_point(x,j/6.0,half,depth,s)
				var e := _roof_point(next,j/6.0,half,depth,s)
				var c := _roof_point(next,(j+1)/6.0,half,depth,s)
				var f := _roof_point(x,(j+1)/6.0,half,depth,s)
				var uv := [Vector2(x,j*1.12),Vector2(next,j*1.12),Vector2(next,(j+1)*1.12),Vector2(x,(j+1)*1.12)]
				b.quad(a,e,c,f,col,M.TILE,Vector3.UP,uv)
				if j==5:
					b.beam(c,f,0.158,0.185,M.DARK)
					b.spindle(c+Vector3.UP*0.082,f+Vector3.UP*0.082,0.044,M.JADE,M.PORCELAIN,6)
					for l in 3:
						var loc := c.lerp(f,(l+0.51)/3.0)
						fine.spindle(loc,loc+Vector3.BACK*s*0.121,0.093,col.lightened(0.2),M.PORCELAIN,8)
						fine.spindle(loc+Vector3.BACK*s*0.119,loc+Vector3.BACK*s*0.136,0.036,M.GOLD,M.COPPER,6)
				if i%3==0 or i==count-1:
					fine.spindle(a,f,0.063,col.lightened(0.123),M.PORCELAIN,7,-1,false)
				if i==0 or i==count-1:
					var u := a if i==0 else e
					var v := f if i==0 else c
					b.spindle(u+Vector3.UP*0.079,v+Vector3.UP*0.079,0.124,M.JADE,M.PORCELAIN,8)
		for x in [-half,half]:
			var end := _roof_point(x,1,half,depth,s)
			var hook := end+Vector3(signf(x)*0.198,0.313,s*0.461)
			b.spindle(end,hook,0.151,M.JADE,M.PORCELAIN,8,0.047)
			b.spindle(hook,hook+Vector3.UP*0.243,0.074,M.GOLD,M.COPPER,8,0.011)
	for signum in [-1,1]:
		var end := Vector3(half*signum,5.925,-depth*0.5)
		b.spindle(end,end+Vector3.UP*0.267,0.157,M.JADE,M.PORCELAIN,8,0.095)
		b.rim(end+Vector3.UP*0.427,Vector3.BACK,0.214,0.083,0.141,M.GOLD,M.COPPER,12)
		b.tri(end-Vector3.RIGHT*signum*1.132,Vector3((half-1.132)*signum,3.81,0.61),Vector3((half-1.132)*signum,3.81,-depth-0.61),M.CEDAR,M.WOOD,Vector3.RIGHT*signum)
	b.spindle(Vector3(-half,5.909,-depth*0.5),Vector3(half,5.909,-depth*0.5),0.148,M.JADE,M.PORCELAIN,12)
	for k in range(2+n%3):
		var x := -0.49+k*0.35
		fine.spindle(Vector3(x,5.933,-depth*0.5),Vector3(x,6.208,-depth*0.5),0.107,M.GOLD,M.COPPER,8,0.033)

func _story(b: M,small: M,table: Vector3,no: int) -> void:
	P.bench(b,table,2.24,0.743,0.987,no in [4,6,9])
	var p := table+Vector3.UP*0.743
	var pin := p+Vector3(0.78,0.0,0.34)
	# 每个席边都有同样的红线札，旁边的器物各异。
	b.timber(pin+Vector3.UP*0.112,Vector3(0.284,0.224,0.038),M.MILK,M.PAPER,Basis(Vector3.RIGHT,-0.12))
	b.spindle(pin+Vector3(-0.153,0.182,0.012),pin+Vector3(0.161,0.182,0.012),0.013,M.RED,M.ROPE,5)
	for i in 4:
		var px := p+Vector3(-0.75+i*0.41,0.0,0.02*cos(i*2.1))
		match no:
			0:
				P.bowl(small,px,Art.PALETTE[i],1.231,false)
				small.spindle(px+Vector3.UP*0.066,px+Vector3.UP*0.094,0.131,Art.PALETTE[i],M.PORCELAIN,12)
				small.spindle(px+Vector3.UP*0.071,px+Vector3(-0.09,0.341,-0.143),0.018,M.TEA,M.WOOD,6)
			1:
				if i==0:
					for x in [-0.445,0.445]:
						b.spindle(p+Vector3(x,0.042,0.403),p+Vector3(x,0.042,-0.403),0.042,M.BAMBOO,M.WOOD,7)
					b.turn(p+Vector3.UP*0.083,[[0,0],[0.36,0],[0.436,0.12],[0.411,0.131],[0.368,0.045],[0,0.045]],M.TEA,M.ROPE,18)
				for j in 4:
					var root := p+Vector3((i-1.5)*0.118,0.147+0.012*j,-0.19+j*0.126)
					small.cord([root,root+Vector3(0.118,0.048,0.046),root+Vector3(0.19,0.036,0.119)],0.025,M.RED,M.WOOD,6)
					small.leaf(root,root+Vector3(-0.116,0.177,0.067),0.045,Vector3.UP*0.072,M.MOSS)
			2:
				P.spool(b,px+Vector3.UP*0.208,Vector3.UP,0.307,0.133,Art.PALETTE[(i+3)%4])
				small.cord([px+Vector3(0.09,0.166,0.06),px+Vector3(0.123,0.016,0.167),px+Vector3(0.241,0.011,0.287)],0.009,M.GOLD)
			3:
				for j in 2:
					b.rim(px+Vector3.UP*(0.02+j*0.038),Vector3.UP,0.171,0.041,0.042,M.TEA,M.ROPE,14)
				if i==2:
					b.spindle(px+Vector3.UP*0.093,px+Vector3.UP*0.203,0.137,M.GOLD,M.PORCELAIN,8)
			4:
				P.bowl(small,px,M.CELADON,1.18)
				for j in [-1,1]:
					small.spindle(px+Vector3(0.164+j*0.016,0.011,0.206),px+Vector3(0.121+j*0.016,0.011,-0.163),0.009,M.CEDAR,M.WOOD,6)
			5:
				if i==0:
					b.rim(p+Vector3.UP*0.38,Vector3.BACK,0.379,0.044,0.036,M.TEA,M.WOOD,22)
					b.spindle(p+Vector3.UP*0.38,p+Vector3(0,0.38,0.009),0.342,M.MILK,M.PAPER,22)
				var base := p+Vector3(0,0.378,0.014)
				var u := Vector3(cos(i*PI/2),sin(i*PI/2),0)
				small.leaf(base,base+u*0.259,0.065,Vector3.BACK*0.031,M.RED)
			6:
				if i<3:
					P.meal_box(b,p+Vector3((i-1)*0.611,0,0.0),1.063,M.RED if i%2==1 else M.DARK)
			7:
				if i==0:
					P.vase(b,px,1.173,M.JADE)
					b.rim(px+Vector3(0,0.591,0),Vector3.BACK,0.19,0.027,0.023,M.GOLD,M.COPPER,12)
				else:
					P.bowl(small,px,M.CELADON,1.013)
			8:
				if i==0:
					b.spindle(p,p+Vector3.UP*0.99,0.051,M.DARK,M.WOOD,8,0.033)
					b.spindle(p+Vector3(-0.681,0.871,0),p+Vector3(0.681,0.928,0),0.034,M.GOLD,M.COPPER,7)
					for side in [-1,1]:
						var top := p+Vector3(0.548*side,0.9+side*0.024,0)
						for j in [-1,1]:
							small.spindle(top,top+Vector3(0.17*j,-0.429,0),0.007,M.TEA,M.ROPE,5)
						b.turn(top-Vector3.UP*0.46,[[0,0],[0.145,0.011],[0.209,0.04],[0.205,0.051],[0,0.015]],M.GOLD,M.COPPER,14)
			9:
				var a := px+Vector3(-0.192,0.113,0)
				var e := px+Vector3(0.192,0.133,0)
				for side in [-1,1]:
					var deck := px+Vector3(0,0.015,0.092*side)
					b.tri(a,deck,e,M.MILK,M.PAPER,Vector3.UP)
					b.tri(a,deck,px+Vector3.UP*0.241,M.MILK,M.PAPER,Vector3.BACK)
					b.tri(px+Vector3.UP*0.241,deck,e,M.TEA,M.PAPER,Vector3.BACK)
			10:
				P.vase(b,px,0.753,Color("729e91"),false)
				for j in 3:
					small.rim(px+Vector3.UP*(0.174+j*0.032),Vector3.UP,0.19,0.009,0.009,M.CELADON,M.PORCELAIN,14)
			11:
				if i==0:
					P.lamp(b,px+Vector3.UP*1.093,1.031,false)
					b.beam(px+Vector3(0,0,-0.268),px+Vector3(0,1.12,-0.268),0.061,0.059,M.TEA)
					b.beam(px+Vector3(0,1.1,-0.268),px+Vector3(0,1.1,0.108),0.061,0.059,M.TEA)
				else:
					b.turn(px,[[0,0.012],[0.149,0.012],[0.109,0.132],[0.065,0.229],[0,0.246]],M.GOLD,M.COPPER,12)
					b.rim(px+Vector3.UP*0.281,Vector3.BACK,0.061,0.017,0.019,M.GOLD,M.COPPER,10)

func _rack(house: Node3D,b: M,key: String,tr: Transform3D) -> void:
	var post := Vector3(3.27,0,1.226)
	b.spindle(post,post+Vector3.UP*3.119,0.069,M.BAMBOO,M.WOOD,10,0.047)
	b.spindle(post,post+Vector3.UP*0.327,0.169,M.SLATE,M.STONE,8,0.112)
	b.spindle(post+Vector3(-0.132,2.786,0),post+Vector3(1.927,2.786,0),0.057,M.CEDAR,M.WOOD,10)
	b.rim(post+Vector3.UP*3.142,Vector3.BACK,0.104,0.034,0.043,M.GOLD,M.COPPER,10)
	_solid(tr,post+Vector3.UP*1.54,Vector3(0.34,3.163,0.34),"店旗座")
	var left := Vector3(-3.73,0,1.12)
	P.bench(b,left,1.297,0.779,0.742)
	_solid(tr,left+Vector3.UP*0.412,Vector3(1.297,0.825,0.742),"食盒案")
	b.spindle(Vector3(-2.32,2.622,0.238),Vector3(2.32,2.622,0.238),0.054,M.TEA,M.WOOD,10)
	for x in [-1.81,1.81]:
		b.spindle(Vector3(x,2.626,0.238),Vector3(x,3.304,-0.065),0.026,M.GOLD,M.ROPE,7)
	racks[key] = {"root":house,"item_node":null,"drape":null,"stamp":"","pole":tr*post,"box":tr*left,"tr":tr}

func _mount(record: Dictionary,item: Dictionary) -> void:
	var mount := M.group(record.root,"席间新作_%d"%item.id)
	var cloth: MeshInstance3D
	var model := M.new()
	match item.form:
		0:
			cloth = d.fabric(mount,"穿堂帘",Vector3(0,2.567,0.239),3.788,2.038,item.motif,item.dye,true,1.0,item.wet,10)
			for i in 14:
				model.rim(Vector3(-1.82+i*0.28,2.613,0.238),Vector3.RIGHT,0.084,0.011,0.014,M.GOLD,M.COPPER,9)
		1:
			var center := Vector3(-3.73,0.781,1.12)
			P.meal_box(model,center,1.472,M.RED)
			cloth = d.fabric(mount,"食盒包巾",center+Vector3(0,0.482,0.292),0.814,0.454,item.motif,item.dye,false,0.098,item.wet,3)
			var t: Color = Art.PALETTE[item.dye]
			for signum in [-1,1]:
				var a := center+Vector3(-0.369,0.072,signum*0.29)
				var v := center+Vector3(0.369,0.072,signum*0.29)
				var top := center+Vector3(0,0.653,signum*0.037)
				model.quad(a,v,center+Vector3(0.374,0.476,signum*0.268),center+Vector3(-0.374,0.476,signum*0.268),t,M.ROPE,Vector3.BACK*signum)
				model.tri(center+Vector3(-0.379,0.468,signum*0.268),center+Vector3(0.379,0.468,signum*0.268),top,t,M.ROPE,Vector3.UP)
				model.cord([top,top+Vector3(signum*0.185,0.11,0),top+Vector3(signum*0.212,0.056,0.07),top+Vector3(0,0.01,0.07)],0.036,t)
		2:
			cloth = d.fabric(mount,"挑檐店旗",Vector3(4.297,2.713,1.226),1.626,1.704,item.motif,item.dye,false,1.336,item.wet,5)
			for i in 6:
				model.rim(Vector3(3.529+i*0.305,2.782,1.226),Vector3.RIGHT,0.086,0.014,0.019,M.GOLD,M.COPPER,9)
	model.create(mount,"挂装与铜环",d.mat)
	record.item_node = mount
	record.drape = cloth

func sync_items(s: Dictionary) -> void:
	for key in racks:
		var obj: Dictionary = racks[key]
		var item: Dictionary = s.hung.get(key,{})
		var id := "" if item.is_empty() else "%d/%d/%d/%d"%[item.id,item.motif,item.dye,item.form]
		if obj.stamp != id:
			if is_instance_valid(obj.item_node):
				# 整个支架退出树后，子布面要到帧尾才会真正释放。
				if is_instance_valid(obj.drape):
					d.unbind_cloth(obj.drape)
				obj.item_node.get_parent().remove_child(obj.item_node)
				obj.item_node.queue_free()
			obj.stamp = id
			obj.drape = null
			obj.item_node = null
			if not item.is_empty():
				_mount(obj,item)
		if not item.is_empty():
			obj.drape.mesh.surface_get_material(0).set_shader_parameter("wet",item.wet)

func _drying_frames() -> void:
	for row in 2:
		var z := -25.46+row*7.78
		var root := M.group(court,"晒绫竹架_%d"%row,Vector3(-19.534,0,z))
		var frame := M.new()
		for x in [-4.56,4.56]:
			for side in [-1,1]:
				var p := Vector3(x,0,side*0.644)
				var tip := Vector3(x,3.758,-side*0.104)
				frame.spindle(p,tip,0.108,M.BAMBOO,M.WOOD,9,0.079)
				for j in 7:
					var knot := p.lerp(tip,(j+0.5)/7.0)
					frame.spindle(knot,knot+Vector3.UP*0.051,0.118,M.TEA,M.WOOD,8)
				_solid(root.transform,p+Vector3.UP*1.79,Vector3(0.248,3.58,0.493),"晒架")
			for i in 5:
				frame.rim(Vector3(x,3.186+i*0.052,0),Vector3.UP,0.174,0.021,0.035,M.TEA,M.ROPE,9)
		frame.spindle(Vector3(-4.979,3.476,0),Vector3(4.979,3.476,0),0.093,M.BAMBOO,M.WOOD,10)
		for k in 3:
			var n := row*3+k
			var x := (k-1)*2.854
			var length := [2.24,2.659,2.482,2.686,2.534,2.267]
			var cloth := d.fabric(root,"母件_%02d_%s"%[n,Order.PATTERNS[n]],Vector3(x,3.394,0),2.492,length[n],n,(n+1)%4,true,1.0,n/6.0,8)
			curtain_masters.append(cloth)
			for i in 8:
				frame.rim(Vector3(x-1.113+i*0.318,3.447,0),Vector3.RIGHT,0.129,0.021,0.022,M.TEA,M.ROPE,9)
		frame.create(root,"双叉叠竹与麻绳",d.mat)

func grade(low: bool,night: float) -> void:
	for root in detail:
		root.visible = not low
	for light in lights:
		light.light_energy = 0.628+night*1.482
		light.visible = not low or night>0.37
