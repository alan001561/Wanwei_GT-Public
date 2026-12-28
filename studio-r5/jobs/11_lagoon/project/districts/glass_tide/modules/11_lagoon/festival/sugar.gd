extends "moon_bridge.gd"

## A shrunken jujube and a lotus kernel have different profiles, pole scars and skins.
const DATE := [Vector2(0.0,-1.12),Vector2(0.55,-1.16),Vector2(0.88,-0.87),
	Vector2(1,-0.31),Vector2(0.97,0.36),Vector2(0.83,0.90),Vector2(0.46,1.18),
	Vector2(0.19,1.09),Vector2(0,0.92)]
const SEED := [Vector2(0.0,-0.96),Vector2(0.58,-0.90),Vector2(0.92,-0.54),
	Vector2(1,0.06),Vector2(0.85,0.64),Vector2(0.56,0.90),Vector2(0.30,0.93),
	Vector2(0.20,0.79),Vector2(0,0.76)]

func morsel(p: Vector3, r: float, angle: float, red: bool, tilt := 0.32) -> void:
	var axis := (ring(angle)+U*tilt).normalized()
	var side := U.cross(axis).normalized()
	var up := axis.cross(side)
	var form: Array = DATE if red else SEED
	var slices := 18 if red and r > 0.55 else (12 if red else 9)
	var crease := Color("4b1021") if red else Color("bc7738")
	var glaze := Color("c0341f") if red else Color("fff3ce")
	var edge := Color("ff8950") if red else Color("fff9e7")
	var skin := enamel if red else timber
	var row := PackedVector3Array()
	var hues := PackedColorArray()
	for k in form.size():
		var knot: Vector2 = form[k]
		var pos := PackedVector3Array()
		var colors := PackedColorArray()
		for j in slices:
			var t := TAU*j/slices
			var d := side*cos(t)+up*sin(t)
			var fold := sin(t*7.0+0.7*sin(k*1.71+angle))*sin(t*2.0+1.3)
			var ripple := 0.067*fold if red else 0.019*sin(t*3)
			var crown := axis*(knot.y+knot.x*ripple*0.44)
			pos.append(p+r*(crown+d*knot.x*(1.0+ripple)))
			var sun := clampf(0.55+0.43*d.y+(0.18*fold if red else 0.085*sin(t*2.0)),0.14,1.0)
			var tint := crease.lerp(glaze,sun).lerp(edge,pow(maxf(0.0,d.y),6)*0.32)
			if k > 5:
				tint = tint.lerp(crease,0.26+0.33*(k-6))
			colors.append(tint)
		if k:
			for j in slices:
				var next := (j+1)%slices
				skin.quad(row[j],row[next],pos[next],pos[j],hues[j],colors[j])
		row = pos
		hues = colors
	if red:
		detail.stem(p+axis*r*0.98,p+(axis*1.28+U*0.08)*r,0.093*r,0.045*r,BARK,PEACH,5)
	else:
		detail.stem(p+axis*r*0.76,p+axis*r*0.84,0.114*r,0.055*r,BLUE,MOSS,6)

func snow(p: Vector3, r: float, seed: float) -> void:
	# A dense opaque heart supports the light-scattering translucent lobes.
	timber.lathe(p,[Vector2(0.11,-0.22),Vector2(0.57,0.12),Vector2(0.45,0.43),Vector2(0,0.59)],
		[Color("916038"),Color("e8b877"),CREAM,Color("ffffef")],10,Vector3.ONE*r,seed)
	for tier in 3:
		var count := 7-tier*2
		for i in count:
			var phase := seed + i*TAU/count + tier*1.36
			var reach := r*(1.0+0.11*sin(phase*4.7+seed))
			_fold(p,reach,phase,tier,petals if tier!=1 else ruffles)

func _fold(p: Vector3, r: float, t: float, tier: int, batch: Batch) -> void:
	var wings := 22 if r>2.6 else (14 if r>1.25 else 9)
	var layers := 5 if r>2.6 else 3
	var start := batch.positions.size()
	var axis := ring(t)
	var side := axis.cross(U)
	var reach := axis*(0.94-0.29*tier)+U*(0.35+0.28*tier)
	var normal := (U*reach.dot(axis)-axis*reach.y).normalized()
	for k in layers+1:
		var h := float(k)/layers
		for j in wings+1:
			var w := j*2.0/wings-1.0
			var fold := w*(8.62 if wings>13 else 5.62)+2.1*t+0.52*sin(h*3.14+t)
			var fray := 0.085*sin(fold)+0.019*cos(fold*1.7+t)
			var length := (0.135+0.87*sin(1.76*h))*(1.0-0.24*w*w+fray*0.6)
			var curl := (0.13+0.48*sin(h*1.66))*w
			var crest := h*(fray+0.14*w*w)-0.12*sin(PI*h)+0.08*h*h*h
			var v := p+r*(reach*length+side*curl+normal*crest+U*0.083*tier)
			var n := (normal-side*cos(fold)*0.69-reach*(h-0.45)).normalized()
			var tint := Color("c97b31").lerp(Color("fff2c5"),h).darkened(0.053*(1.0+sin(fold)))
			batch.point(v,n,tint,Vector2((w+1.0)*0.5,h))
	batch.grid(start,wings,layers,true)

func tea_service() -> void:
	var crown := Path.TEA + U*8.38
	snow(crown,3.62,0.36)
	for i in 9:
		var angle := 0.16+TAU*i/9
		var p := crown+ring(angle)*3.43-U*1.64
		if i%3 == 0:
			morsel(p+U*0.59,1.12,angle+1.25,true,0.57)
		else:
			snow(p,1.75+0.35*sin(angle),angle)
			morsel(p+U*1.3,0.72,angle,false)
	morsel(crown+U*3.85+X*0.22,1.48,0.24,true,0.35)
	morsel(crown+U*2.91-X*1.76+Z*0.73,0.93,1.82,false)
	# The tasting bowl is deliberately off the through line between both doors.
	var table := Path.TEA+Z*4.36
	timber.lathe(table,[Vector2(0.81,0),Vector2(0.7,0.16),Vector2(0.38,0.67),Vector2(1.08,0.87),
		Vector2(1.08,0.99),Vector2(0,0.99)],[BLUE,BRASS,BARK,CINNAMON,BRASS,PEACH],12)
	var p := table+U*0.99
	enamel.lathe(p,[Vector2(0.35,0),Vector2(0.38,0.075),Vector2(0.62,0.22),Vector2(0.74,0.48),
		Vector2(0.70,0.49),Vector2(0.67,0.36),Vector2(0,0.36)],[INK,BRASS,JADE,CREAM,BRASS,PEACH,CREAM],24)
	snow(p+U*0.36,0.38,0.7)
	for j in 8:
		var d := ring(j*TAU/8)
		morsel(p+d*0.43+U*0.43,0.112,j*TAU/8+1.3,j%3==0)
	detail.stem(p+U*0.4+X*0.44,p+U*0.72+X*0.96,0.042,0.028,PEACH,BRASS,8)
