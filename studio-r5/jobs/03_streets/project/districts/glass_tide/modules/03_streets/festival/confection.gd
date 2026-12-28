extends "../joinery.gd"

## 共用旧街的顶点通道，平滑曲面按环共用顶点。颜色由本区烘焙材质解码。
const CRUST := 10
const RICE := 11
const LAMP := 12
const SYRUP := 13
const JAM := Color("#d53226")
const HONEY := Color("#ffad39")
const FLOUR := Color("#fff1cd")
const MINT := Color("#4aafa0")
const PLUM := Color("#902536")

func _vertex(p: Vector3, n: Vector3, tint: Color, kind: int, coord: Vector2) -> void:
	points.push_back(p)
	normals.push_back(n)
	colors.push_back(tint)
	uv.push_back(coord)
	craft.push_back(Vector2(kind, 0.0))

func _stitch(base: int, count: int, sides: int, poles := false) -> void:
	for j in count:
		for i in sides:
			var a := base + j*sides + i
			var b := base + j*sides + (i+1)%sides
			if not poles or j > 0:
				indices.append_array([a, a+sides, b])
			if not poles or j < count-1:
				indices.append_array([b, a+sides, b+sides])

func puff(p: Vector3, r: Vector3, tint: Color, kind: int, sides := 10, rings := 6, folds := 0) -> void:
	var base := points.size()
	for j in rings + 1:
		var h := PI * (float(j)/rings - .5)
		for i in sides:
			var a := TAU*i/sides
			var dir := Vector3(cos(a)*cos(h), sin(h), -sin(a)*cos(h))
			var pinch := 1.0 - .065*(1.0 - cos(folds*a))*cos(h)
			_vertex(p + r*dir*pinch, (dir/r).normalized(), tint, kind, Vector2(a, h))
	_stitch(base, rings, sides, true)

## 沿上一环的法线平行搬运，拱顶转向时不跳股。
func strand(path: PackedVector3Array, r: float, tint: Color, kind: int, sides := 7) -> void:
	var base := points.size()
	var up := Vector3.RIGHT
	var distance := 0.0
	for i in path.size():
		var before := path[maxi(0, i-1)]
		var axis := (path[mini(i+1, path.size()-1)] - before).normalized()
		if absf(up.dot(axis)) > .998:
			up = Vector3.UP if absf(axis.y) < .9 else Vector3.BACK
		up = up.slide(axis).normalized()
		var side := axis.cross(up)
		distance += before.distance_to(path[i])
		for j in sides:
			var a := j*TAU/sides
			var normal := up*cos(a) + side*sin(a)
			_vertex(path[i] + r*normal, normal, tint, kind, Vector2(distance, a*r))
	_stitch(base, path.size()-1, sides)

func tassel(p: Vector3, k: float) -> void:
	rod(p, p-Vector3.UP*.48*k, .031*k, JAM, LINEN, 7, .094*k)
	rod(p-Vector3.UP*.04*k, p-Vector3.UP*.11*k, .065*k, GOLD, BRASS)

func lantern(p: Vector3, r: float, color: Color) -> void:
	puff(p, Vector3(r, r*1.035, r), color, LAMP, 14, 8)
	for end: float in [-1., 1.]:
		rod(p+Vector3.UP*r*.92*end, p+Vector3.UP*r*1.12*end, .4*r, GOLD, BRASS, 10, .31*r)
	tassel(p-Vector3.UP*1.11*r, r*2.3)

func hawthorn(p: Vector3, count: int, r: float, offset := 0) -> void:
	var tip := p - Vector3.UP*(count*2*r+.22)
	rod(p, tip, .024, GOLD, WOOD, 5)
	for j in count:
		puff(p - Vector3.UP*((j*2+1)*r+.18), Vector3.ONE*r,
			[JAM, PLUM, HONEY][(j+offset)%3], GLAZE)
	tassel(tip, 1.2)

## 直柱与圆弧按同一弧长取样；三束面团交错，每束再分四缕。
func _bow(p: Vector3, width: float, height: float, along: float, radial: float) -> Vector3:
	var angle := clampf((along-height)/width, 0., PI)
	var vertical := minf(along, minf(height, 2*height+width*PI-along))
	return p + Vector3(0, vertical+sin(angle)*(width+radial), -cos(angle)*(width+radial))

func braid(p: Vector3, width: float) -> void:
	var length := 8.8+PI*width
	for bundle in 3:
		for thread in 4:
			var path := PackedVector3Array()
			for j in 161:
				var t := j/160.
				var a := TAU*(t*5.5+bundle/3.)
				var b := a*.54+TAU*thread/4.
				var radial := .414*cos(a) + .175*cos(b)
				var depth := .39*sin(a) + .178*sin(b)
				path.append(_bow(p, width, 4.4, t*length, radial) + Vector3.RIGHT*depth)
			var color: Color = [HONEY, Color("#ee8325"), Color("#ffcb67")][bundle]
			strand(path, .162, color.lightened(.056*thread), CRUST, 8)
	for i in range(-3, 4):
		var at := _bow(p, width, 4.4, length*.5+i*1.15, -.46)
		if i == 0:
			lantern(at-Vector3.UP*.69, .65, FLOUR)
		else:
			hawthorn(at, 2+absi(i), .18 if i%2 else .14, absi(i))

func berry_gate(p: Vector3, width: float) -> void:
	var length := 7.2+PI*width
	var path := PackedVector3Array()
	for i in 57:
		path.append(_bow(p, width, 3.6, length*i/56., 0.))
	strand(path, .38, GOLD, CRUST)
	for j in 25:
		var d := length*j/24.
		var pastry := _bow(p, width, 3.6, d, .14)
		puff(pastry, Vector3(.6,.56,.6), HONEY if j%2 else Color("#f68a35"), CRUST, 12, 7)
		for side: float in [-1., 1.]:
			var q := _bow(p, width, 3.6, d, -.3)+Vector3.RIGHT*side*.43
			puff(q, Vector3.ONE*.36, JAM if j%3 else PLUM, GLAZE)
	for s: float in [-1.,1.]:
		hawthorn(_bow(p, width, 3.6, length*.5+s*3, -.24), 4, .21)

func chain(a: Vector3, b: Vector3, sag: float, count: int) -> void:
	var cord := PackedVector3Array()
	for i in (count+1)*2+1:
		var t := float(i)/(2.*(count+1))
		var p := a.lerp(b,t)-Vector3.UP*(4.*sag*t*(1.-t))
		cord.append(p)
		if i>0 and i%2==0 and i/2<=count:
			var r := .31 if i%4 else .243
			var drop := .52+.23*sin(i*5.)
			rod(p,p-Vector3.UP*drop,.018,CORD,LINEN,5)
			lantern(p-Vector3.UP*(drop+r),r,[FLOUR,JAM,HONEY][(i/2)%3])
	strand(cord,.033,INK,WOOD,5)
