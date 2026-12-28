extends RefCounted

const Batch := preload("porcelain.gd")
const Path := preload("crossing.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("20383d")
const BARK := Color("623438")
const CINNAMON := Color("ac5633")
const PEACH := Color("e2995b")
const BRASS := Color("ecae50")
const CREAM := Color("fff1c1")
const VERMILION := Color("be3725")
const BLUE := Color("287479")
const JADE := Color("6bb399")
const LIGHT := Color("ffe299")
const MOSS := Color("829b4c")
const MILK := 1.06

var timber := Batch.new()
var rocks := Batch.new()
var enamel := Batch.new()
var lanterns := Batch.new()
var detail := Batch.new()
var soup := Batch.new()
var streams := Batch.new()
var foam := Batch.new()
var petals := Batch.new()
var ruffles := Batch.new()
var leaves := Batch.new()
var lace := Batch.new()
var vapour := Batch.new()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 114612

static func ring(t: float) -> Vector3:
	return Vector3(cos(t),0,sin(t))

func lantern(hook: Vector3, size: float, cool := false) -> void:
	var p := hook - U*size*0.77
	var color := Color("5fd9be") if cool else Color("ff952d")
	var base := BLUE if cool else VERMILION
	timber.stem(hook,p+U*0.39*size,size*0.026,size*0.029,BARK,BRASS,4)
	lanterns.lathe(p,[Vector2(0.14,-0.39),Vector2(0.34,-0.22),Vector2(0.39,0.04),
		Vector2(0.27,0.32),Vector2(0.14,0.40)],[base,color,LIGHT,color,base],12,Vector3.ONE*size)
	for h: float in [-0.455,0.36]:
		var a := p + U*h*size
		timber.stem(a,a+U*0.09*size,0.17*size,0.178*size,INK,BRASS,8)
		timber.stem(a+U*0.09*size,a+U*0.12*size,0.17*size,0.0,BRASS,PEACH,8)
	timber.stem(p-U*0.41*size,p-U*0.8*size,0.031*size,0.099*size,BRASS,base)
	for j in 6:
		var d := ring(j*TAU/6)*size
		var w := d.cross(U)
		var a := p - U*0.42*size + d*0.14
		var h := p - U*0.19*size + d*0.39
		var tip := p + U*0.1*size + d*0.437
		for s in [-0.14,0.14]:
			lanterns.tri(a,h+w*s,h,base,color,LIGHT)
			lanterns.tri(tip,h,h+w*s,color,LIGHT,color)
		detail.stem(tip,p+d*0.16+U*size*0.4,0.011*size,0.014*size,CINNAMON,BRASS,3)
