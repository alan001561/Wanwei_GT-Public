extends RefCounted

const Ring := preload("ring.gd")
const Workshop := preload("workshop.gd")
const Clay := preload("clay.gd")
const BASALT := Color("#354052")
const BURNT := Color("#82443a")
const LICHEN := Color("#537968")
const SLATE := Color("#637584")

# 北缘旧熔壳沿两条断隙错落，背向采道的一侧留出负形。位置、半径、露头高度、倾角。
const FINS := [
	[Vector2(-48,-154),4.1,7.3,-0.14],
	[Vector2(-42,-157),4.8,15.4,-0.13],
	[Vector2(-36,-155),3.4,11.3,-0.09],
	[Vector2(-29,-151),3.2,5.7,0.06],
	[Vector2(-17,-159),5.1,10.4,0.08],
	[Vector2(-11,-160),5.4,17.7,0.077],
	[Vector2(-5,-157),4.3,13.2,0.056],
	[Vector2(0,-153),3.5,7.2,0.04],
	[Vector2(16,-157),4.9,11.6,-0.12],
	[Vector2(22,-154),3.7,9.2,-0.13],
	[Vector2(27,-151),3.0,5.1,-0.14]
]

func build(art: Workshop) -> void:
	for i in FINS.size():
		var s: Array = FINS[i]
		_outcrop(art,s[0],s[1],s[2],s[3],i)
	_vent(art)

func _outcrop(art: Workshop,q: Vector2,r: float,h: float,lean: float,index: int) -> void:
	var pivot := Ring.at(q)
	var offset := Vector3(lean,0,-0.074)
	var previous := PackedVector3Array()
	var extents := Vector2.ZERO
	var max_height := 0.0
	var facets := 7+index%3
	var crown := BASALT.lerp(LICHEN,0.47+0.24*sin(index*2.86))
	# 每根岩笋的底口逐点贴旧地表。上部斜断，夹一条氧化铁层，不以一圈平顶截断。
	for k in 7:
		var u: float = [-0.18,0.22,0.53,0.58,0.79,0.96,1.0][k]
		var taper: float = [1.09,1.0,0.91,0.83,0.80,0.63,0.49][k]
		var row := PackedVector3Array()
		for j in facets:
			var a := TAU*j/facets+index*0.39
			var chip := 0.12*sin(a*2.36+index)+0.055*cos(a*3.72+k*1.54)
			var y := h*u+r*(0.29*sin(a+index)+chip)*maxf(0,u)
			var p := pivot+Vector3(cos(a),0,sin(a))*r*taper*(1+chip)+(offset+Vector3.UP)*y
			var xz := Vector2(p.x,p.z)
			if k==0: p.y=minf(p.y,Ring.height(xz)-1.6)
			extents=extents.max((xz-q).abs())
			max_height=maxf(max_height,p.y-pivot.y)
			row.append(p)
		if k>0:
			for j in facets:
				var layer: Color = [BASALT,BASALT,BASALT.lerp(SLATE,0.4),BURNT,
					SLATE.darkened(0.28),SLATE,crown][k]
				var tone := layer.darkened(0.115*(1.0+cos(j*1.84+index)))
				var a := previous[j]
				var b := previous[j-1]
				var c := row[j-1]
				var d := row[j]
				art.body.tri(a,b,c,tone.darkened(0.065))
				art.body.tri(a,c,d,tone)
				# 迎风面裂理中保留一道退色的青釉矿脉，沿棱嵌入，避免贴面叠片。
				if k in [2,4,5] and (j+index)%3==0:
					art.trim.rod(a,d,r*0.025,LICHEN if k>=4 else BASALT.darkened(0.47),r*0.009,5)
		previous=row
	var top := pivot+(offset+Vector3.UP)*h
	for j in facets:
		art.body.tri(previous[j],previous[j-1],top,crown.lightened(0.024*(j%3)))
	art.solid(q,extents+Vector2.ONE*0.14,max_height+0.12)

func _vent(art: Workshop) -> void:
	var sink := Vector3.DOWN*0.47
	var slag := BASALT.darkened(0.37)
	for i in 28:
		var a := _lip(i)
		var b := _lip(i+1)
		art.fault.quad(a[0],b[0],b[1],a[1],Color("#bd4930"),Color("#f69b46"))
		art.body.quad(a[1],b[1],b[2],a[2],BURNT,BASALT)
		# 热缝高出原地表，内侧是烧结暗红断层，外侧是冷壳；低视角不能看透底边。
		art.body.quad(b[0],a[0],a[0]+sink,b[0]+sink,BURNT.darkened(0.14),slag)
		art.body.quad(a[2],b[2],b[2]+sink,a[2]+sink,BASALT,slag)
		if i==0 or i==27:
			var end := a if i==0 else b
			if i>0: end.reverse()
			for j in 2:
				art.body.quad(end[j],end[j+1],end[j+1]+sink,end[j]+sink,BURNT,slag)

func _lip(i: int) -> PackedVector3Array:
	var along := Vector2.from_angle(3.26+i*0.063)
	var r := 19.0+0.24*sin(i*1.71)
	var width := 0.31+0.23*(1+sin(i*0.71))
	return PackedVector3Array([Ring.at(along*r,0.13),Ring.at(along*(r+width),0.17),
		Ring.at(along*(r+width+0.36),0.25)])
