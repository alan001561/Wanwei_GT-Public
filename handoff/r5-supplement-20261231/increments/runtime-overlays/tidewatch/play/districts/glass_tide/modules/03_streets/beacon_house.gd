extends "joinery.gd"
## 听潮灯楼。尺寸单位为米。石座的迎海面向东南，背面收进原有岬角。
const Kit = preload("joinery.gd")
const CENTER := Vector3(-207.,0.,4.)
const LENS_Y := 24.18
const METAL := Color("#886039")
const VERMILION := Color("#a23d26")
const OYSTER := Color("#efdcb2")
const EAVES := Color("#24555c")
const EIGHTH := PI/4.
var trim:=Kit.new()
var light:=Kit.new()
var rng:=RandomNumberGenerator.new()
var steps:Array[Dictionary]=[]

func build(root: Node3D,finish:Material,lens:Material,ground:Node3D) -> void:
	rng.seed=464211
	var tower:=Node3D.new()
	tower.name="岬角引航台"
	tower.position=CENTER
	root.add_child(tower)
	_foundation(ground)
	_storey(4.04,12.92,5.18,4.62,true)
	_storey(14.25,20.97,3.87,3.62,false)
	_roof(12.52,7.34,3.69,2.53)
	lathe(Vector3.ZERO,[20.38,3.6,20.71,4.18,21.04,4.48,21.31,5.72,21.64,5.72,21.76,5.52],INK,WOOD,8)
	lathe(Vector3.ZERO,[21.31,5.76,21.42,5.76,21.46,5.72],GOLD,BRASS,8)
	rod(Vector3.UP*21.61,Vector3.UP*21.77,5.54,CEDAR,WOOD,8)
	_rail(5.22,21.77)
	_lantern()
	_roof(26.37,6.32,.22,3.88)
	lathe(Vector3.ZERO,[30.,.78,30.37,.63,30.52,.83,30.91,.52,31.05,.32,31.53,.51,31.83,.28,32.78,.037],GOLD,BRASS,12)
	lathe(Vector3.ZERO,[30.17,.8,30.33,.82,30.41,.59],JADE,GLAZE,12)
	var body:=bake(tower,"八角楼与叠瓦",finish)
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var detail:=trim.bake(tower,"斗拱与窗棂",finish)
	detail.visibility_range_end=266.
	detail.visibility_range_end_margin=8.
	var glass:=light.bake(tower,"转灯折光镜",lens)
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _dir(i:float)->Vector3:
	return Vector3(cos(i*EIGHTH),0,sin(i*EIGHTH))

func _foundation(ground:Node3D)->void:
	# 两道压顶石和八皮错缝条石。最下端深入斜坡，朝海侧可见潮痕。
	lathe(Vector3.ZERO,[-1.26,8.32,3.75,6.67,4.06,6.67],ROCK.darkened(.53),SLATE,8)
	for course in range(9):
		var y:=-1.17+course*.548
		var r:=8.40-.182*course
		var count:=5 if course%2==0 else 4
		for k in 8:
			var a:=_dir(k);var b:=_dir(k+1)
			for j in count:
				var u:=a.lerp(b,(j+.009)/count);var v:=a.lerp(b,(j+.991)/count)
				var s:=r+rng.randf_range(.0,.052)
				var tint:=Color("#797e73").lerp(Color("#465e62"),rng.randf())
				var foot:=Vector3.UP*y;var head:=foot+Vector3.UP*.52
				quad(foot+u*s,head+u*(s-.176),head+v*(s-.176),foot+v*s,tint,ASHLAR,clampf(y/1.7,0,1))
				quad(head+u*(s-.176),head+u*(s-.59),head+v*(s-.59),head+v*(s-.176),tint,ASHLAR,1.)
				quad(foot+u*s,foot+u*(s-.57),head+u*(s-.59),head+u*(s-.176),tint.darkened(.14),ASHLAR,1.)
				quad(foot+v*(s-.57),foot+v*s,head+v*(s-.176),head+v*(s-.59),tint.darkened(.14),ASHLAR,1.)
	rod(Vector3.UP*3.66,Vector3.UP*4.07,7.16,Color("#a6a491"),ASHLAR,8)
	lathe(Vector3.ZERO,[3.67,7.22,3.86,7.24,4.11,7.1],ROCK,SLATE,8)
	lathe(Vector3.ZERO,[4.06,5.65,4.44,5.65,4.69,5.34,5.13,5.34],ROCK,SLATE,8)
	# 朝陆侧的踏步，底部被原地面吃进。无可进入门洞。
	var n:=_dir(-1.5);var t:=n.cross(Vector3.UP)
	for i in 8:
		var q:=n*(6.8+.41*i)+Vector3.UP*(3.99-.17*i)
		var lo:=INF
		for j in 9:
			var side:=t*lerpf(-1.84,1.84,j/8.)
			for edge:float in [-.22,.22]:
				lo=minf(lo,ground.floor_height(CENTER+q+side+n*edge))
		var base_y:=lo-.19
		var mid:=Vector3(q.x,(q.y+base_y)*.5,q.z)
		bar(mid-t*1.77,mid+t*1.77,.41,q.y-base_y,Color("#656a5c"),SLATE)
		bar(q-t*1.78,q+t*1.78,.428,.158,Color("#a8a190"),SLATE)
		steps.append({"at":q+CENTER,"base":base_y,"grade":lo})
	for s:float in [-1.,1.]:
		var p:=t*1.67*s
		bar(p+n*6.64+Vector3.UP*4.17,p+n*9.98+Vector3.UP*2.79,.28,.46,ROCK,SLATE)

func _storey(y:float,h:float,r:float,top:float,lower:bool)->void:
	lathe(Vector3.ZERO,[y,r,h,top],OYSTER if lower else VERMILION,LIME if lower else WOOD,8)
	lathe(Vector3.ZERO,[y+.27,r+.19,y+.64,r+.19,y+.79,r],INK,WOOD,8)
	lathe(Vector3.ZERO,[h-.87,top+.14,h-.65,top+.21,h-.27,top+.21,h-.12,top+.64],VERMILION,WOOD,8)
	lathe(Vector3.ZERO,[h-.7,top+.25,h-.6,top+.25],GOLD,BRASS,8)
	for i in 8:
		var a:=_dir(i);var n:=_dir(i+.5);var t:=n.cross(Vector3.UP)
		var bottom:=Vector3.UP*y;var high:=Vector3.UP*h
		var p:=bottom+a*r;var q:=high+a*top
		rod(p,q,.265,VERMILION if lower else INK,WOOD,10,.208)
		lathe(p,[.06,.37,.45,.37,.6,.27,1.12,.28],ROCK,SLATE,8)
		for f:float in [.18,.87]:
			var pos:=p.lerp(q,f)
			trim.rod(pos-Vector3.UP*.055,pos+Vector3.UP*.055,.278,METAL,BRASS,10)
		var radius:=lerpf(r,top,.535)*cos(PI/8.)
		var level:=lerpf(y,h,.535)
		var center:=n*(radius+.165)+Vector3.UP*level
		var portal:=i==6 and lower
		var half:=1.08 if portal else .53 if lower else .86
		var height:=3.68 if portal else 2.56 if lower else 3.03
		if portal: center=n*(r*cos(PI/8.)+.10)+Vector3.UP*(y+height*.5+.06)
		var d:=t*half;var v:=Vector3.UP*height*.5
		if portal:
			bar(center-d,center+d,.18,height,VERMILION,WOOD)
			for j in range(-4,5):
				var x:=center+d*(j*.24)+n*.092
				trim.rod(x-v,x+v,.014,INK,WOOD,5)
			for j:float in [-1.,1.]:
				var handle:=center+n*.11+d*j*.22
				trim.rod(handle,handle+n*.058,.116,GOLD,BRASS,12)
		else:
			var ix:=points.size()
			quad(center+d-v,center-d-v,center-d+v,center+d+v,Color("#644335"),WINDOW,.16+.76*rng.randf())
			uv[ix]=Vector2.ZERO;uv[ix+1]=Vector2.RIGHT;uv[ix+2]=Vector2.ONE;uv[ix+3]=Vector2.DOWN
			for j in range(-2,3):
				var x:=center+n*.053+d*(j*.33)
				trim.bar(x-v,x+v,.055,.056,INK)
			for j:float in [-.66,.44,.65]:
				var p0:=center+n*.061+v*j
				trim.bar(p0-d,p0+d,.052,.07,INK)
		for s:float in [-1.,1.]:
			bar(center+s*d-v,center+s*d+v,.26,.18,INK)
			bar(center+s*v-d*1.21,center+s*v+d*1.21,.42,.20,CEDAR)
			trim.bar(center+s*v-d*1.21+n*.225,center+s*v+d*1.21+n*.225,.022,.047,GOLD,BRASS)
		var end:=q+a*(1.16 if lower else 1.4)
		bar(q-Vector3.UP*1.58,end-Vector3.UP*.04,.29,.33,VERMILION)
		bar(end-a*1.45,end+a*.34,.46,.3,INK)
		for j in 3:
			var bracket:=q+Vector3.UP*(j*.226-.96)+a*(.56+j*.31)
			var wing:=a.cross(Vector3.UP)*(.57+.26*j)
			trim.bar(bracket-wing,bracket+wing,.34,.22,[JADE,RED,GOLD][j])

func _rail(r:float,h:float)->void:
	for i in 8:
		var a:=_dir(i)*r+Vector3.UP*h;var b:=_dir(i+1)*r+Vector3.UP*h
		for y:float in [.18,.71,1.2]:
			bar(a+Vector3.UP*y,b+Vector3.UP*y,.126,.13,VERMILION)
		for k in 6:
			var q:=a.lerp(b,k/6.)
			if k%3==0:
				rod(q,q+Vector3.UP*1.44,.112,INK,WOOD,8)
				lathe(q,[1.32,.145,1.45,.164,1.67,.026],GOLD,BRASS,8)
			else:trim.rod(q+Vector3.UP*.18,q+Vector3.UP*1.18,.042,CEDAR,WOOD,5)

func _lantern()->void:
	rod(Vector3.UP*21.76,Vector3.UP*22.43,2.62,JADE,TILE,16,2.26)
	lathe(Vector3.ZERO,[22.32,2.33,22.5,2.33,22.65,2.1,22.68,1.75],GOLD,BRASS,24)
	for i in 8:
		var n:=_dir(i);var p:=n*3.52
		rod(p+Vector3.UP*21.77,p+Vector3.UP*26.86,.195,VERMILION,WOOD,10,.162)
		for h:float in [22.12,25.86]:lathe(p,[h,.21,h+.16,.23],GOLD,BRASS,10)
		bar(p+Vector3.UP*25.1,p+n*1.55+Vector3.UP*26.78,.21,.26,INK)
		bar(p+Vector3.UP*26.21,_dir(i+1)*3.52+Vector3.UP*26.21,.32,.34,INK)
		var rib:=n*1.92
		trim.rod(rib+Vector3.UP*22.44,rib+Vector3.UP*25.86,.063,METAL,BRASS,6)
	# Lens profile, fixed guard ribs and rotating optical lobe have separate shading.
	var profile:Array=[]
	for j in 20:
		var b:=float(j)/19.;var radius:=1.42+.54*sin(PI*b)
		profile.append(LENS_Y+3.23*(b-.5));profile.append(radius)
	light.lathe(Vector3.ZERO,profile,Color.WHITE,0,32)
	for height:float in [22.61,23.18,25.18,25.77]:
		var r:=1.45+.54*sin(PI*((height-LENS_Y)/3.23+.5))
		trim.lathe(Vector3.ZERO,[height-.034,r,height+.034,r],GOLD,BRASS,32)
	rod(Vector3.UP*25.78,Vector3.UP*26.62,1.77,INK,WOOD,16,2.3)

func _point(i:int,t:float,f:float,radius:float,inner:float,y:float,rise:float)->Vector3:
	var outside:=1.-f
	var uplift:=pow(absf(2.*t-1.),3.)*pow(outside,2.3)*.96
	var p:=_dir(i).lerp(_dir(i+1),t)*lerpf(radius,inner,f)
	p.y=y+rise*(.13*f+.87*f*f)+uplift
	return p

func _roof(y:float,radius:float,inner:float,rise:float)->void:
	for i in 8:
		for j in 12:
			var u:=j/12.;var v:=(j+1)/12.
			for k in 6:
				var f:=k/6.;var f2:=(k+1)/6.
				var a:=_point(i,u,f,radius,inner,y,rise);var b:=_point(i,v,f,radius,inner,y,rise)
				var c:=_point(i,v,f2,radius,inner,y,rise);var d:=_point(i,u,f2,radius,inner,y,rise)
				quad(a,d,c,b,EAVES.lightened(.019*((i*7+j*3)%5)),TILE)
				quad(a-Vector3.UP*.22,b-Vector3.UP*.22,c-Vector3.UP*.22,d-Vector3.UP*.22,INK)
				if not j:
					rod(a,d,.148,JADE,TILE,8)
					trim.rod(a+Vector3.UP*.132,d+Vector3.UP*.132,.048,GOLD,BRASS,6)
				elif j%2==0:
					trim.rod(a,d,.065,JADE,TILE,5)
				if k==0:
					quad(b,a,a-Vector3.UP*.23,b-Vector3.UP*.23,VERMILION)
					bar(a,b,.12,.08,GOLD,BRASS)
		var corner:=_point(i,0,0,radius,inner,y,rise)
		var tip:=corner+_dir(i)*.38+Vector3.UP*.48
		rod(corner,tip,.15,GOLD,BRASS,8,.045)
		if y<20. and i%2==1:
			trim.hang(corner-Vector3.UP*1.14,.97)
		else:
			trim.rod(corner,corner-Vector3.UP*.58,.028,METAL,BRASS,5)
			trim.lathe(corner,[-.83,.163,-.77,.117,-.63,.078,-.58,.041],GOLD,BRASS,8)
