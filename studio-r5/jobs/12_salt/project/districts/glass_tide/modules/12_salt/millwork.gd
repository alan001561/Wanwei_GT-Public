extends RefCounted

## 两个相交节锥共用虚拟锥顶，轴到啮合点的距离等于另一只轮的节半径。
const Craft := preload("craft.gd")
const INPUT := 24
const OUTPUT := 16
const RATIO := float(INPUT)/float(OUTPUT)
const SMALL := 0.88
const LARGE := SMALL*RATIO
const TIMBER := Color("72422e",0.50)
const EBONY := Color("40292c",0.50)
const GILT := Color("e5a34e",0.75)
const TOOTH := Color("dbad6f",0.50)
const ENAMEL := Color("256c6f",0.25)

static func frame(wood: Craft,fine: Craft,mill: Vector3,knee: Vector3,apex: Vector3) -> void:
	# 立柱在旧磨座四角内，膝节以上才随斜轴倾斜。上端挑出一只风轴托架。
	var cap := knee.lerp(apex,0.74)
	for sx: float in [-1,1]:
		var side := Vector3.RIGHT*1.12*sx
		for sz: float in [-1,1]:
			var shift := side+Vector3.BACK*1.12*sz
			var foot := mill+shift
			wood.spindle(foot-Vector3.UP*0.13,foot+Vector3.UP*0.37,0.18,0.163,EBONY,8)
			wood.spindle(foot,knee+shift,0.134,0.123,TIMBER,8)
			wood.spindle(knee+shift,cap+shift,0.125,0.11,TIMBER,8)
			for base: Vector3 in [knee,cap]:
				fine.spindle(base+shift-Vector3.UP*0.17,base+shift+Vector3.UP*0.07,0.143,0.142,GILT,8)
			for t: float in [0.0,0.37,0.74]:
				var j := knee.lerp(apex,t)
				if sx<0:
					wood.beam(j+shift,j+Vector3(-shift.x,0,shift.z),0.19,0.22,EBONY)
				if sz<0:
					wood.beam(j+shift,j+Vector3(shift.x,0,-shift.z),0.19,0.22,EBONY)
			var mid := knee.lerp(cap,0.5)
			var other := Vector3(-shift.x,0,shift.z) if sx<0 else Vector3(shift.x,0,-shift.z)
			wood.beam(knee+shift,mid+other,0.113,0.123,TIMBER)
			wood.beam(mid+other,cap+shift,0.113,0.123,TIMBER)
		var start := cap+side
		var tip := cap+Vector3.RIGHT*sx*0.218
		wood.beam(start,tip,0.29,0.22,EBONY)
		wood.spindle(tip-Vector3.UP*0.21,tip+Vector3.UP*0.21,0.061,0.057,GILT,8)
	var bearing := apex+Vector3.RIGHT*1.73
	wood.beam(cap+Vector3(1.12,0,1.12),bearing,0.22,0.26,EBONY)
	wood.beam(cap+Vector3(1.12,0,-1.12),bearing,0.2,0.23,TIMBER)
	wood.spindle(bearing-Vector3.RIGHT*0.16,bearing+Vector3.RIGHT*0.16,0.34,0.34,GILT,12,false,false)

static func gear(batch: Craft,apex: Vector3,axis: Vector3,contact: Vector3,main: bool) -> void:
	var count := INPUT if main else OUTPUT
	var radius := LARGE if main else SMALL
	var offset := SMALL if main else LARGE
	var center := apex+axis*offset
	var pitch := TAU/count
	var phase := 0.0 if main else pitch*0.5
	batch.spindle(center-axis*0.17,center+axis*0.24,0.265,0.224,EBONY,12)
	batch.spindle(center+axis*0.17,center+axis*0.235,0.249,0.248,GILT,12,false,false)
	for i in count:
		var v := contact.rotated(axis,phase+i*pitch)
		var w := v.rotated(axis,pitch)
		var spoke := center+axis*0.115
		if i%4==0:
			batch.spindle(spoke+v*0.18,spoke+v*(radius-0.14),0.098,0.077,TIMBER,6,false,false)
		_sector(batch,apex,axis,v,w,radius,offset,-0.214,-0.085,ENAMEL if i%4==0 else TIMBER)
		var flank := pitch*0.173
		_sector(batch,apex,axis,v.rotated(axis,-flank),v.rotated(axis,flank),
				radius,offset,-0.09,0.064,GILT if i%4==0 else TOOTH)

static func _sector(batch: Craft,apex: Vector3,axis: Vector3,v: Vector3,w: Vector3,
		radius: float,offset: float,inside: float,outside: float,tint: Color) -> void:
	var points := PackedVector3Array()
	for u: Vector3 in [v,w]:
		var at := axis*offset+u*radius
		var n := (u*offset-axis*radius).normalized()
		for f: Vector2 in [Vector2(0.85,inside),Vector2(1.10,inside),
				Vector2(1.10,outside),Vector2(0.85,outside)]:
			points.append(apex+(at+n*f.y)*f.x)
	var center := (points[0]+points[2]+points[4]+points[6])*0.25
	for i in 4:
		var j := (i+1)%4
		batch.face(points[i],points[j],points[j+4],points[i+4],
				tint.darkened(0.06*absi(i-2)),(points[i]+points[j+4])*0.5-center)
	if outside>0:
		for k in [0,4]:
			batch.face(points[k],points[k+1],points[k+2],points[k+3],tint.darkened(0.21),v-w if k==0 else w-v)
