extends "joinery.gd"
## 扁篾鱼篓。每道底圈、收口和提手按原货位的直径与高度定尺。
const REED:=Color("#c48745")
const RIM:=Color("#743b1c")
const CORDAGE:=Color("#efe0aa")
const DYES:=[Color("#a22f21"), Color("#154954"),Color("#295c55")]

func basket(at:Vector3,r:float,h:float,index:int)->void:
	var tint:Color=DYES[index%3]
	var oat:=REED.lerp(Color("#f7ca7a"),.13*(index%4))
	var y:=h*.785;var edge:=r*.887
	var spin:=index*1.71
	var tangent:=Vector3.RIGHT.rotated(Vector3.UP,spin)
	var cross_axis:=tangent.cross(Vector3.UP)
	# 竹篾纵筋被宽箍束在上下沿。篓肚鼓起，留缝处能看见暗褐内胆。
	lathe(at,[.0,.59*r,.055*h,.685*r,.19*h,.78*r,.52*h,.918*r,.68*h,.91*r,y,.843*r],oat,BAMBOO,24)
	for j in 18:
		var u:=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/18.+spin)
		var a:=at+u*r*.67+Vector3.UP*.058*h
		var b:=at+u*r*.908+Vector3.UP*.52*h
		var c:=at+u*r*.925+Vector3.UP*.68*h
		var d:=at+u*r*.84+Vector3.UP*y
		var rib:=RIM.lerp(oat,.36+.24*sin(j*1.586))
		quad(a-u.cross(Vector3.UP)*.011,b-u.cross(Vector3.UP)*.011,b+u.cross(Vector3.UP)*.011,a+u.cross(Vector3.UP)*.011,rib,BAMBOO)
		quad(b-u.cross(Vector3.UP)*.011,c-u.cross(Vector3.UP)*.011,c+u.cross(Vector3.UP)*.011,b+u.cross(Vector3.UP)*.011,rib,BAMBOO)
		quad(c-u.cross(Vector3.UP)*.011,d-u.cross(Vector3.UP)*.011,d+u.cross(Vector3.UP)*.011,c+u.cross(Vector3.UP)*.011,rib,BAMBOO)
	for hoop:Vector3 in [Vector3(.033,.708,.066),Vector3(.20,.827,.047),Vector3(.55,.96,.042),Vector3(.703,.929,.054),Vector3(.787,.915,.065)]:
		var band:=tint if hoop.x>.53 and hoop.x<.76 else RIM
		var level:=hoop.x*h
		lathe(at,[level-hoop.z*h*.5,r*(hoop.y-.045),level-hoop.z*h*.28,r*hoop.y,level+hoop.z*h*.28,r*hoop.y,level+hoop.z*h*.5,r*(hoop.y-.045)],band,BAMBOO,24)
		if band==tint:lathe(at,[level+.003,r*hoop.y+.003,level+.011,r*hoop.y+.003],CORDAGE,LINEN,24)
	var top:=at+Vector3.UP*(y+.013)
	if index%3==1:
		# 开口的一篓保留内壁和束口，里面是码好的银鱼。
		lathe(at,[y+.012,r*.83,y-.089,r*.877],oat.darkened(.29),BAMBOO,24)
		rod(top-Vector3.UP*.096,top-Vector3.UP*.079,r*.866,Color("#293e39"),LINEN,24)
		for i in range(-2,3):
			var offset:=i*.269*r
			var a:=top+tangent*offset+Vector3.DOWN*(.055+.004*i)
			var along:=cross_axis*(-1. if i%2 else 1.)
			var size:=(.722-.094*absf(i))*r
			_fish(a,along,size,tangent)
	else:
		rod(top-Vector3.UP*.029,top+Vector3.UP*.011,edge*.94,oat,BAMBOO,24)
		for j in 6:
			var q:=top+Vector3.UP*.011
			var rad:=edge*(.164+j*.148)
			lathe(q,[.0,rad,.004,rad+.006,.0,rad+.011],oat.darkened(.21),BAMBOO,24)
		for j:float in [-1.,1.]:
			var pos:=top+Vector3.UP*.019+tangent*r*.21*j
			bar(pos-cross_axis*r*.85,pos+cross_axis*r*.85,.027,.013,tint,LINEN)
	# 海草绳提手，两侧绳头压在上箍下。
	for s:float in [-1.,1.]:
		var p:=at+cross_axis*s*r*.904+Vector3.UP*.69*h
		for j in 10:
			var t:=PI*j/10.;var t2:=PI*(j+1)/10.
			var x:=p+tangent*cos(t)*.31*r+Vector3.UP*sqrt(sin(t))*.303*h
			var z:=p+tangent*cos(t2)*.31*r+Vector3.UP*sqrt(maxf(0,sin(t2)))*.303*h
			rod(x,z,.014,REED if j%2==1 else CORDAGE,LINEN,6)
		for end:float in [-1.,1.]:
			var knot:=p+tangent*.31*r*end
			rod(knot-Vector3.UP*.018,knot+Vector3.UP*.026,.022,tint,LINEN,8)

func _fish(p:Vector3,axis:Vector3,size:float,side:Vector3)->void:
	# 顶侧可见弧面、背线和鳍。沿鱼身收腹，末端留出分叉尾鳍。
	var rings:=[Vector3(-.64,.047,.045),Vector3(-.38,.112,.11),Vector3(.04,.178,.149),Vector3(.38,.181,.157),Vector3(.68,.133,.125),Vector3(.92,.058,.061),Vector3(.99,.017,.025)]
	var profile:=PackedVector3Array()
	for section:Vector3 in rings:
		for j in 11:
			var a:=j*PI/10.
			profile.append(p+size*(axis*section.x+side*(section.y*cos(a))+Vector3.UP*section.z*sin(a)))
	for k in range(1,rings.size()):
		for j in 10:
			var idx:=(k-1)*11+j
			var tone:=Color("#e1d9b6").lerp(Color("#6da7aa"),smoothstep(.02,.72,j/10.))
			if j>7:tone=Color("#295364")
			if j==5:tone=Color("#95b6ac")
			quad(profile[idx],profile[idx+11],profile[idx+12],profile[idx+1],tone,GLAZE)
	var tail:=p-axis*size*.627
	for s:float in [-1.,1.]:
		var wing:=side*s*.196*size
		var end:=tail-axis*size*.324+wing+Vector3.UP*.142*size
		quad(tail+wing*.24,tail+Vector3.UP*.035*size,end-wing-axis*(-.132*size),end,Color("#748478"),GLAZE)
	var eye:=p+size*(axis*.655+Vector3.UP*.122+side*.038)
	rod(eye,eye+Vector3.UP*.004,.012,Color("#f3dda4"),GLAZE,10)
	rod(eye+Vector3.UP*.004,eye+Vector3.UP*.006,.007,INK,GLAZE,8)
