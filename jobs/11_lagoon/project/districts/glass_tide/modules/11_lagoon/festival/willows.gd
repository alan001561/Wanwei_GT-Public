extends "springs.gd"

const BAMBOO := Color("557837")
const DEEP := Color("194d43")
const BUD := Color("bad470")

func grove() -> void:
	for s: Vector4 in [
		Vector4(-465,1.93,9982.45,6.1),Vector4(-483.05,2.3,9982.6,7.86),
		Vector4(-510.8,2.52,9969.25,8.74),Vector4(-467.7,3.1,9962.4,9.68),
		Vector4(-520,4.8,9952,11.7),Vector4(-485.1,5.3,9938.1,8.8),
		Vector4(-515,9.0,9935.6,11.4),Vector4(-473,8.6,9936.1,7.7)]:
		var p := Vector3(s.x,s.y,s.z)
		crag(p,2.16,2.01,p.y+7.0)
		_bamboo(p,s.w)
	for s: Vector4 in [
		Vector4(-512.4,2.96,9957.4,9.1),Vector4(-490.4,6.82,9938.4,7.9),
		Vector4(-507.44,2.5,9976,7.46),Vector4(-466.93,4.16,9955.86,7.12),
		Vector4(-518.88,7.9,9944,7.3),Vector4(-491.27,20.6,9925.7,5.87),
		Vector4(-509.6,19.6,9926.2,6.29)]:
		var p := Vector3(s.x,s.y,s.z)
		if p.y < 4.0:
			crag(p,2.68,2.45,p.y+6.0)
		_willow(p,s.w)

func _blade(batch: Batch, a: Vector3, delta: Vector3, w: float, shade: Color) -> void:
	var side := delta.cross(X if absf(delta.normalized().y)>0.88 else U).normalized()*w
	var mid := a+delta*0.41+U*w*0.57
	var tip := a+delta-U*w
	var keel := mid+U*w*0.53
	batch.tri(a,mid+side,keel,DEEP,shade,shade.lightened(0.18))
	batch.tri(a,keel,mid-side,DEEP,shade,shade.darkened(0.14))
	batch.tri(keel,mid+side,tip,shade,shade.darkened(0.08),BUD)
	batch.tri(keel,tip,mid-side,shade.lightened(0.13),shade,shade.darkened(0.26))

func _bamboo(p: Vector3, h: float) -> void:
	for i in 6:
		var dir := ring(2.4*i+p.x)
		var foot := p+dir*(0.21+0.15*i)-U*0.72
		var stem := (U+dir*rng.randf_range(0.05,0.31))*h*rng.randf_range(0.69,1.18)
		var r := h*0.013
		timber.stem(foot,foot+stem,r,r*0.39,DEEP,BAMBOO,6)
		for k in range(1,10):
			var root := foot+stem*k/10
			var radius := r*(1.13-0.061*k)
			detail.stem(root,root+U*0.059,radius,radius*1.06,BAMBOO,BUD,6)
			if k < 4 or k%2 == i%2:
				continue
			var twig := ring(2.4*i+k*3.68)
			var end := root+(twig+U*0.7)*h*0.14
			timber.stem(root,end,0.041,0.019,DEEP,MOSS,4)
			for j in 7:
				var delta := (twig+ring(j*2.4)*0.72+U*(0.37*sin(j*3.56)-0.30))*h*0.083
				_blade(leaves if j%2==0 else lace,root.lerp(end,0.51+0.08*j),delta,h*0.007,MOSS)

func _willow(p: Vector3, h: float) -> void:
	var bend := ring(p.z*0.3)*h*0.108
	var elbow := p+bend+U*h*0.27
	var fork := p+bend*0.37+U*h*0.54
	timber.stem(p-U*1.28,elbow,h*0.096,h*0.062,INK,BARK,8)
	timber.stem(elbow,fork,h*0.067,h*0.044,BARK,SLATE,8)
	for i in 7:
		var d := ring(2.4*i+p.x*0.37)
		var shin := p+d*h*0.09
		timber.stem(elbow,shin,h*0.038,h*0.031,BARK,SLATE)
		timber.stem(shin,shin+d*h*0.12-U*h*0.17,h*0.032,0.04,SLATE,INK)
		var joint := fork+(d+U*1.05)*h*0.225
		var crown := p+d*h*(0.42+0.065*sin(i*2.4))+U*h*(0.91+0.13*cos(i*3.37))
		timber.stem(fork,joint,h*0.036,h*0.025,BARK,SLATE,5)
		timber.stem(joint,crown,h*0.027,h*0.009,SLATE,BANK,5)
		var tuft := Color("729146").lerp(Color("a1ba50"),rng.randf())
		leaves.lathe(crown,[Vector2(0,-0.035),Vector2(0.19,-0.014),Vector2(0.23,0.069),
			Vector2(0.142,0.147),Vector2(0.027,0.18),Vector2(0,0.187)],
			[DEEP,DEEP,BANK,tuft,BUD,tuft],8,Vector3(h,h*0.76,h*0.91),i*1.4)
		for j in 8:
			var ray := ring(TAU*j/8.0+i*2.61)
			var start := crown + ray*h*0.17 + U*h*0.03
			var run := rng.randf_range(0.22,0.62)*h
			var prev := start
			var layer := leaves if j%3==0 else lace
			for m in 6:
				var t := (m+1)/6.0
				var trail := start + ray*h*(0.063*sin(t*PI*0.97)+0.027*t) - U*run*t
				var w := (0.032-0.022*t)*h/8.0
				var side := U.cross(ray)*w
				layer.quad(prev-side,prev+side,trail+side,trail-side,DEEP,tuft)
				var dir := (ray+U.cross(ray)*cos(m*3.35))*0.35-U*0.76
				_blade(layer,prev,dir*h*0.113,h*0.009,tuft)
				prev = trail
