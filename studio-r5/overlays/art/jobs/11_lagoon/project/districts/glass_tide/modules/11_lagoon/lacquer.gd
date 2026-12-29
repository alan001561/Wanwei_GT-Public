extends RefCounted

const Batch := preload("weave.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const WOOD := Color("995436")
const REED := Color("e2b574")
const WET := Color("36414a")
const ROPE := Color("f1cb89")
const VERMILION := Color("c74c32")
const GOLD := Color("ffba43")
const IVORY := Color("fff5b2")
const INK := Color("153c48")
const JADE := Color("47afa1")
const FRONT_RAFT := Vector3(-498,0.68,10042)
const FRONT_CLEAT := FRONT_RAFT-X*4.98-Z*3.35

var timber := Batch.new()
var fine := Batch.new()
var glow := Batch.new()
var floating := Batch.new()
var afloat_fine := Batch.new()
var columns: Array[Vector3] = []
var footprints: Array[Rect2] = []
var rail_posts: Array[Vector3] = []
var gleam := Batch.new()
var lace := Batch.new()
var afloat_glow := Batch.new()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 110611

func planks(a: Vector3, b: Vector3, width: float, boarding := false) -> void:
	var axis := (b-a).normalized()
	var side := U.cross(axis).normalized()
	var half := side*width*0.5
	var count := ceili(a.distance_to(b)/(0.48 if boarding else 0.56))
	var step := (b-a)/count
	for i in count:
		var start := a+step*i
		var left := half+side*rng.randf_range(0.005,0.086)
		var right := half+side*rng.randf_range(0.005,0.086)
		var c := WOOD.lerp(REED,rng.randf_range(0.36,0.93))
		var edge := start+step-axis*0.016
		timber.face(start-left,start+right,edge+right,edge-left,c,c.darkened(0.18))
		timber.face(edge-left,edge+right,edge+right-U*0.13,edge-left-U*0.13,c.darkened(0.36),WET)
		for s in [-left,right]:
			timber.face(start+s,edge+s,edge+s-U*0.14,start+s-U*0.14,c,WET)
		if i%3 == 0:
			var g := start+U*0.006+step*0.32
			fine.face(g-left*0.85,g+right*0.3,g+right*0.36+step*0.03,g-left*0.7+step*0.08,c.darkened(0.27),c)
	for s in [-half,half]:
		timber.rod(a+s-U*0.23,b+s-U*0.23,0.156,0.156,WET,WOOD)

func pile(p: Vector3, height: float, r := 0.17) -> void:
	var mark := Vector3(p.x,0.504+0.024*sin(p.x*1.79+p.z*0.65),p.z)
	var low := Vector3(p.x,-0.39,p.z)
	timber.rod(low-U*10,low,r*1.13,r*1.025,INK,Color("203c3c"))
	timber.rod(low,mark-U*0.055,r*1.025,r,Color("213b3c"),Color("51705b"))
	timber.rod(mark-U*0.055,mark,r,r,Color("938767"),Color("674534"))
	timber.rod(mark,p+U*height,r,r*0.91,Color("6c4735"),REED)
	if r>0.16 or height>2.0:
		var line := Vector3(p.x,0.024,p.z)
		var t := p.x*0.8+p.z*0.21
		lace.arc(line,Vector2.ONE*r*0.9,t,TAU,0.21,Color("183e46bc"),9)
		lace.arc(line+U*0.006,Vector2.ONE*(r+0.043),t,3.55,0.083,Color("c7f2dda6"),7)
		lace.arc(line,Vector2.ONE*(r+0.22),t+2.9,1.93,0.053,Color("8cdac577"),5)
	timber.rod(p+U*height,p+U*(height+0.04),r,0.003,WOOD,REED)
	for i in 2:
		var knot := p+U*(height-0.18+0.058*i)
		fine.rod(knot,knot+U*0.046,r*1.1,r*1.1,WOOD,ROPE)

func _tie_height(p: Vector3) -> float:
	# 系缆口的绳结略低，保持原栏柱和步行净宽。
	var delta := Vector2(p.x-FRONT_CLEAT.x,p.z-FRONT_CLEAT.z)
	return 0.57 if delta.length_squared()<2.7*2.7 else 0.89

func span(a: Vector3, b: Vector3, width: float, gap_a: float, gap_b: float, blue: bool) -> void:
	planks(a,b,width)
	var side := U.cross(b-a).normalized()
	var axis := (b-a).normalized()
	var first := a+axis*gap_a
	var last := b-axis*gap_b
	if (last-first).dot(axis) < 1.0:
		return
	var count := maxi(1,ceili(first.distance_to(last)/5.6))
	for i in range(count+1):
		var p := first.lerp(last,float(i)/count)
		var offset := side*(width*0.5+0.18)
		timber.rod(p-offset-U*0.33,p+offset-U*0.33,0.14,0.14,WOOD,REED)
		for s in [-1.0,1.0]:
			var post: Vector3 = p+offset*s
			rail_posts.append(post)
			var lit: bool = i%3 == 0 and (1 if i%2 else -1) == s
			pile(post,2.88 if lit else 1.06,0.145)
			if lit:
				var hook: Vector3 = post+U*2.75+side*s*0.82
				timber.rod(post+U*2.75,hook,0.084,0.059,WOOD,REED)
				timber.rod(post+U*2.19,hook-side*s*0.16,0.05,0.042,WOOD,REED)
				lantern(hook,blue)
			if i == count:
				continue
			var next := post+(last-first)/count
			var left := post+U*_tie_height(post)
			var right := next+U*_tie_height(next)
			var middle := (left+right)*0.5-U*0.21
			timber.rod(left,middle,0.036,0.039,ROPE,WOOD,4)
			timber.rod(middle,right,0.039,0.036,WOOD,ROPE,4)
			timber.rod(post-U*0.46,next-U*1.75,0.082,0.082,WOOD,WET,5)
			if i%2 == 0:
				fine.rod(next-U*0.46,post-U*1.75,0.078,0.078,WOOD,WET,5)

func lantern(hook: Vector3, blue := false, raft := false) -> void:
	var frame := floating if raft else timber
	var ribs := afloat_fine if raft else fine
	var light := afloat_glow if raft else glow
	var tint := Color("5be4de") if blue else GOLD
	var p := hook-U*0.59
	frame.rod(hook,p+U*0.29,0.019,0.019,WOOD,REED,4)
	light.bowl(p,[Vector2(0.15,-0.32),Vector2(0.29,-0.16),Vector2(0.305,0.07),Vector2(0.24,0.25),Vector2(0.14,0.33)],
		[tint.darkened(0.38),tint,IVORY.lerp(tint,0.48),tint,tint.darkened(0.32)],10)
	for h in [-0.35,0.29]:
		frame.rod(p+U*h,p+U*(h+0.08),0.18,0.175,INK,REED,8)
	frame.rod(p-U*0.35,p-U*0.62,0.027,0.074,REED,VERMILION)
	for i in 5:
		var radial := X*cos(TAU*i/5)+Z*sin(TAU*i/5)
		var knot := p+radial*0.31
		ribs.rod(p+radial*0.17+U*0.31,knot,0.012,0.012,WOOD,REED,3)
		ribs.rod(knot,p+radial*0.17-U*0.31,0.012,0.012,REED,WOOD,3)
	reflection(p,tint)

func reflection(p: Vector3, tint: Color) -> void:
	var foot := Vector3(p.x,0.028,p.z)
	for i in 19:
		var drift := float(i-9)/9.0
		var center := foot+Z*drift*2.3+X*rng.randf_range(-0.19,0.19)
		var ray := X*(1.1-absf(drift))*rng.randf_range(0.3,0.8)
		var edge := Z*rng.randf_range(0.025,0.087)
		var c := Color(tint,0.72*(1.0-absf(drift)))
		gleam.face(center-ray,center-edge,center+ray,center+edge,c,Color(tint,0.04))

func _contact_skirt(p: Vector3, w: float, d: float) -> void:
	var foot := Vector3(p.x,0.018,p.z)
	for dir in [X,-X,Z,-Z]:
		var along: Vector3 = U.cross(dir)
		var half := w if dir.z else d
		var edge := d if dir.z else w-0.11
		for i in 12:
			var a: Vector3 = foot+dir*edge+along*half*(i/6.0-1)
			var b := a+along*half/6.0
			var run: Vector3 = dir*(0.63+0.23*sin(i+p.x))
			lace.face(a,b,b+run,a+run,Color("0b4248cd"),Color("14696400"))
			if i%3!=1:
				var glint: Vector3 = a+U*0.009+dir*(0.4 if dir==Z else 0.063)
				var tail := glint+(b-a)*0.82
				lace.face(glint,tail,tail+run*0.048,glint+run*0.136,Color("bfe7ceb3"),Color("63acb100"))

func _tile(center: Vector3, w: float, depth: float, u: float, v: float) -> Vector3:
	var lift := (0.22+0.72*absf(v))*pow(absf(u),4)
	return center+X*u*w+Z*v*depth+U*(lift+depth*0.57*pow(1.0-absf(v),1.75))

func house(p: Vector3, w: float, d: float, high: float, roof: Color, raft := false) -> void:
	var m := floating if raft else timber
	var relief := afloat_fine if raft else fine
	var l := afloat_glow if raft else glow
	if raft:
		footprints.append(Rect2(p.x-w,p.z-d,w*2,2*d+0.4))
		var pitch := 2.0*w/17.0
		for i in 17:
			var log_p := p+X*(i-8)*pitch-U*0.48
			var radius := pitch*0.488
			var bow := log_p+Z*(d+0.165*(i%3))
			var stern := log_p-Z*d
			m.rod(stern,bow,radius,radius,Color("435351"),WOOD,8)
			m.rod(bow,bow+Z*0.018,radius,0.0,WOOD,REED,8)
			m.rod(stern,stern-Z*0.018,radius,0.0,WOOD,REED,8)
		for ratio in [-0.86,0.0,0.86]:
			var beam: Vector3 = p+Z*d*ratio-U*0.13
			m.rod(beam-X*w,beam+X*w,0.13,0.13,WET,WOOD,8)
		_contact_skirt(p,w,d)
		for j in 16:
			var ledge := p+Z*d*(j/8.0-1)
			m.face(ledge-X*w,ledge+X*w,ledge+X*w+Z*d/8,ledge-X*w+Z*d/8,WOOD,REED)
	var top := p+U*high
	var arm := X*w*0.76
	var end := Z*d*0.68
	for s in [-1.0,1.0]:
		var e: Vector3 = end*s
		var x: Vector3 = arm*s
		m.rod(top+e-arm,top+e+arm,0.18,0.18,WOOD,REED)
		m.rod(top+x-end,top+x+end,0.18,0.18,WOOD,REED)
		for offset in [x+end,x-end]:
			var post: Vector3 = p+offset
			if not raft:
				columns.append(post)
			m.rod(post,post+U*(high+0.48),0.23,0.17,WET,WOOD,8)
			m.rod(post+U*0.1,post+U*0.38,0.26,0.25,INK,REED,8)
			m.rod(post+U*(high-1.1),top+offset-X*s*1.1,0.11,0.12,WOOD,VERMILION)
		if raft:
			for j in 12:
				var a := p+x+end*(j/6.0-1)
				var b := a+end*0.165
				m.face(a,b,b+U*high,a+U*high,WET,WOOD.lerp(REED,(j%3)*0.23))
			var left := p+e-arm
			m.face(left,left+2*arm,left+2*arm+U*high,left+U*high,WET,WOOD)
			for sign_x in [-1,1]:
				var win: Vector3 = p+e*1.015+arm*sign_x*0.52+U*1.27
				l.face(win-X,win+X,win+X+U*1.43,win-X+U*1.43,VERMILION,GOLD)
				for j in 5:
					var slat := win+X*(j*0.5-1)
					m.rod(slat,slat+U*1.46,0.06,0.055,INK,WOOD,4)
				m.rod(win-X,win+X,0.09,0.09,WOOD,REED)
		# 挑出前檐，灯罩不再穿过承重柱、窗格和垂帘。
		var hook := top+x+Z*(d+0.16)
		m.rod(top+x+end,hook,0.075,0.049,WOOD,REED)
		m.rod(top+x+end-U*0.43,hook-Z*0.18,0.057,0.039,WOOD,REED)
		lantern(hook,false,raft)
		# 瓦垄在两面分段起翘，檐口双层收边，脊端出挑。
		for j in 16:
			var u := j/8.0-1.0
			for row in 5:
				var v: float = row*s/5.0
				var v2: float = (row+1)*s/5.0
				var a := _tile(top,w,d,u,v)
				var b := _tile(top,w,d,u+0.125,v)
				var c := _tile(top,w,d,u+0.125,v2)
				var h := _tile(top,w,d,u,v2)
				var tint := roof.lightened(0.04*(j%3))
				m.face(a,b,c,h,tint.darkened(0.35),tint)
				relief.rod(a,h,0.055,0.071,INK,tint.lightened(0.16),4)
				if row == 4:
					m.rod(h,c,0.157,0.157,INK,roof)
					m.rod(h-U*0.19,c-U*0.19,0.064,0.064,WOOD,ROPE)
				if row == 0 and s > 0:
					m.rod(a,b,0.17,0.17,INK,JADE,8)
		var tip := _tile(top,w,d,s,0)
		m.rod(tip,tip+X*s*0.66+U*0.57,0.24,0.028,INK,REED,8)
		for i in 5:
			var hem := top+e*1.06+arm*(i/2.5-1.0)
			var tail := hem-U*(0.51+0.13*cos(i*PI))+e*0.05
			m.face(hem,hem+arm*0.388,tail+arm*0.36,tail,INK,VERMILION if i%2 else JADE)
			m.rod(tail,tail+arm*0.36,0.03,0.03,WOOD,ROPE,4)

func tide_pole(p: Vector3) -> void:
	timber.rod(p-U*7,p+U*2.3,0.19,0.14,WET,REED,8)
	for h in [-0.35,0.0,0.45]:
		timber.rod(p+U*h,p+U*(h+0.062),0.22,0.22,VERMILION,ROPE,10)
	floating.bowl(p,[Vector2(0.22,0.02),Vector2(0.47,0.12),Vector2(0.32,0.22),Vector2(0.19,0.23)],[WOOD,VERMILION,GOLD,ROPE])
	afloat_glow.rod(p+U*0.12,p+U*0.16,0.477,0.43,GOLD,IVORY,12)
	timber.rod(p+U*2.26,p+U*2.68,0.23,0.01,JADE,REED,8)
