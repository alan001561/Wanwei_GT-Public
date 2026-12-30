from far import *
import difflib

guard(360*M)
(W/MOD).mkdir(parents=True,exist_ok=True)
def write(name,t): (W/MOD/name).write_text(t,'utf-8',newline='\n')
def read(name):return (S/MOD/name).read_text('utf-8')

old=read('terrain_profile.gd')
fn='''
# 半月湾原有干地。峰顶沿海风方向错位，外侧向陆架收束，主航道和水下断面不抬升。
# 每项为中心 x、z、横向半径和相对峰高。东西两组海岬各留一条内谷。
const CAPES := [
	Vector4(-176,-26,53,6),Vector4(-219,-69,72,13),Vector4(-278,-66,74,21),
	Vector4(-324,-102,103,32),Vector4(-368,-169,80,39),Vector4(-417,-136,85,35),
	Vector4(-481,-198,115,57),Vector4(-524,-278,127,85),Vector4(-603,-253,99,112),
	Vector4(-565,-323,105,83),Vector4(-442,-360,155,54),Vector4(-389,-254,116,38),
	Vector4(-191,164,49,5),Vector4(-235,189,74,12),Vector4(-298,223,97,23),
	Vector4(-340,201,80,35),Vector4(-399,173,76,29),Vector4(-449,152,85,39),
	Vector4(-499,112,76,55),Vector4(-538,81,68,29),Vector4(-524,18,87,24),
	Vector4(-571,-17,55,45),Vector4(-604,-42,60,62),Vector4(-631,-73,39,36)
]

static func _cap_height(p:Vector2, h:float) -> float:
	if h<=.86 or p.x>=-140. or p.x< -690. or p.y< -540. or p.y>340.: return h
	var shallow:=_section(p,HARBOR_CHANNEL,[],113.).x
	if shallow<=49.: return h
	var coast:=((p-Vector2(215.,-240.))/Vector2(1050.,850.)).length()
	var mask:=(1.-smoothstep(.783,.849,coast))*smoothstep(49.,101.,shallow)
	mask*=smoothstep(.86,2.20,h)*(1.-smoothstep(-172.,-140.,p.x))
	mask*=smoothstep(1.13,1.66,((p-Vector2(-277.,64.))/Vector2(198.,62.)).length())
	if mask<=.001: return h
	var fold:=sin(.058*p.x-.046*p.y)+.55*sin(.103*p.x+.073*p.y)
	var flute:=sin(.167*p.x+.09*p.y+.6*fold)+.56*sin(.114*p.x-.178*p.y)
	var warped:=p+Vector2(9.*sin(.027*p.y+.021*p.x)+3.5*fold+1.35*flute,8.*sin(.041*p.x+.023*p.y)+3.1*fold-2.27*flute)
	var top:=0.
	var saddle:=0.
	for summit:Vector4 in CAPES:
		var delta:=warped-Vector2(summit.x,summit.y)
		if absf(delta.x)>summit.z*1.25 or absf(delta.y)>summit.z*1.33: continue
		delta.y+=.34*delta.x
		delta.x*=1.17
		var radius:=(delta.length()*.77+.23*maxf(absf(delta.y),absf(delta.x)))/summit.z
		if radius>1.: continue
		var rise:=summit.w*pow(maxf(.0,1.-radius),1.16)*(1.+.4*radius)
		if rise>top:
			saddle=top
			top=rise
		else: saddle=maxf(saddle,rise)
	var ridge:=(top+.29*saddle)*(1.+.079*fold+.044*flute-.028*absf(fold-flute))
	var bench:=sin(.51*ridge+.057*p.x+.029*p.y)
	ridge+=minf(ridge*.062,1.5)*bench
	return h+mask*ridge

'''
old=old.replace('static func _relief(',fn+'static func _relief(').replace('return Vector4(h,water,stone,reef)','if p.x< -140. and h>maxf(.86,water+.65) and stone>3. and reef<.05:\n\t\th=_cap_height(p,h)\n\treturn Vector4(h,water,stone,reef)')
write('terrain_profile.gd',old)

old=read('harbor_module.gd').replace('var _colonies: MeshInstance3D','var _colonies: MeshInstance3D\nvar _headland: Node3D')
old=old.replace('focus = p\n','focus = p\n',1).replace('night_amount = clampf(amount, 0.0, 1.0)','night_amount = clampf(amount, 0.0, 1.0)\n\tif _headland: _headland.set_night(night_amount)').replace('low_detail = enabled','low_detail = enabled\n\tif _headland: _headland.set_low_detail(enabled)')
old=old.replace('return Profile.blocked(p)','return Profile.blocked(p) or (_headland!=null and p.y>.45 and _headland.trunk_at(p))')
old=old.replace('\t_cold_axes.clear()\n\treturn overlapped','''\t_cold_axes.clear()
	if not _headland and not _grids.is_empty():
		_headland=preload("headland.gd").new()
		_headland.name="半月湾岬林"
		add_child(_headland)
		_headland.grow_on(self)
		_headland.set_night(night_amount)
		_headland.set_low_detail(low_detail)
	return overlapped''')
write('harbor_module.gd',old)

s=read('tidal_stone.gdshader')
s=s.replace('base = mix(base,slab,path);','''// 近滩、青灰裸岩和林带分开着色。远处按覆盖率去掉重复的细颗粒，保留地形起伏。
	float reach = length(VERTEX);
	float distant = smoothstep(34.,160.,reach);
	float haze = smoothstep(110.,740.,reach);
	if (dressed && path<.99 && reach>24.) {
		vec2 side=vec2(.82*p.x-.57*p.y,.57*p.x+.82*p.y);
		float ridges=mottling(side*vec2(.031,.013)+.004*island.y);
		float fold=mottling(vec2(.073*p.x+.023*p.y,.037*p.y-.031*p.x)+.024*island.y+1.22*ridges);
		vec2 t=side*vec2(.18,.105)+vec2(.19,.074)*island.y+fold*1.56;
		float scree=mottling(t+wash*.75);
		float brush=low_detail ? wash : mottling(.67*p+.25*island.y+vec2(.63,-.37)*scree);
		float sharp=1.-smoothstep(.29,1.18,pixel);
		// 降低投影到亚像素的细纹频率，谷地保留大面积树色和云影。
		float blend=smoothstep(.53,2.25,pixel);
		float greenbelt=smoothstep(-145.,60.,p.x);
		brush=mix(brush,.5,.74*blend+.19*greenbelt);
		scree=mix(scree,fold,.34*blend+.18*greenbelt);
		float m=clamp(.38*ridges+.26*fold+.23*scree+.13*brush,0.,1.);
		float valley=smoothstep(.16,.74,m+.12*wash);
		float face=smoothstep(.03,.152,slope+.16*(fold-.50)+.18*(scree-.5)+.059*(brush-.5));
		float forest=smoothstep(.19,.81,m+.11*(wash-.5));
		vec3 foliage=mix(vec3(.042,.108,.091),vec3(.235,.33,.145),forest);
		foliage=mix(foliage,vec3(.069,.158,.122),.53*smoothstep(13.,110.,level));
		float crown=smoothstep(.33,.76,brush*.53+wash*.47);
		foliage*=(.60+.55*valley+.19*scree)*mix(1.,.79+.34*crown,sharp);
		vec3 massif=mix(vec3(.081,.132,.136),vec3(.375,.36,.284),.33*ridges+.67*scree);
		float strata=.157*island.y+.018*p.x-.044*p.y+.45*fold+.19*scree;
		float ledge=smoothstep(.27,.81,mottling(vec2(side.x*.086,strata)+.17*brush));
		massif*=(.61+.65*ledge+.19*brush)*(.73+.37*valley);
		massif=mix(massif,vec3(.29,.292,.219),.20*smoothstep(.63,.93,scree));
		vec3 upland=mix(foliage,massif,face);
		float dry=smoothstep(.22,2.53,level+.49*(fold-.5)+.44*(brush-.5));
		vec3 strand_color=mix(vec3(.175,.211,.17),vec3(.48,.407,.266),smoothstep(.1,.9,fold*.62+scree*.38));
		strand_color*=.71+.31*wash+.18*brush;
		vec3 cape=mix(mix(strand_color,massif,rock*.79),upland,dry);
		vec3 canopy=mix(vec3(.052,.133,.107),vec3(.183,.26,.136),smoothstep(.18,.81,.62*ridges+.38*fold));
		canopy=mix(canopy,vec3(.159,.194,.177),smoothstep(.042,.27,slope));
		cape=mix(cape,canopy,dry*min(.92,.28*blend+greenbelt*(.36+.38*blend)));
		cape=mix(cape,vec3(.111,.161,.144),dry*greenbelt*haze*.49);
		float correction = smoothstep(24.,80.,reach)*(.69+.29*distant);
		base = mix(base,cape,correction);
		base *= mix(vec3(1.),vec3(.59,.70,.88),haze);
		wet *= 1.-.59*correction;
	}
	base = mix(base,slab,path);''')
s=s.replace('base *= (0.83 + 0.19 * wash + 0.15 * fleck);','base *= mix(.83+.19*wash+.15*fleck,1.,distant*(1.-path));')
s=s.replace('if (dressed && night > .001) {','''// 只向山体本身掺入天光色，夜雨仍由宿主环境控制。
	EMISSION += vec3(.094,.164,.214)*haze*(1.-.86*night)*(1.-path);
	if (dressed && night > .001) {''')
write('tidal_stone.gdshader',s)

write('headland.gd',r'''extends Node3D
## 适合从海上观看的松林和潮岩。每株在原地形三角面上落点，四类网格合批。
const CHANNEL:=[Vector2(-1472,-384),Vector2(-832,-224),Vector2(-512,-96),Vector2(-320,32),Vector2(-192,64),Vector2(-128,64),Vector2(-96,64)]
const GROVES:=[
	Vector3(-156,-29,11),Vector3(-167,-12,14),Vector3(-189,-7,9),Vector3(-214,-12,12),Vector3(-235,-24,12),
	Vector3(-256,-16,12),Vector3(-290,-25,16),Vector3(-324,-43,14),Vector3(-358,-69,17),Vector3(-393,-95,18),
	Vector3(-442,-141,19),Vector3(-479,-153,21),Vector3(-535,-192,28),Vector3(-569,-220,26),Vector3(-605,-267,26),
	Vector3(-169,130,11),Vector3(-193,139,15),Vector3(-227,147,15),Vector3(-265,151,19),Vector3(-324,152,17),
	Vector3(-367,142,17),Vector3(-404,141,19),Vector3(-434,126,16),Vector3(-480,111,17),Vector3(-525,39,17),
	Vector3(-503,12,16),Vector3(-556,-12,14),Vector3(-579,-25,17),Vector3(-602,-51,12),
	Vector3(-202,-55,19),Vector3(-231,-86,20),Vector3(-307,-102,18),Vector3(-386,-153,19),Vector3(-458,-214,19),
	Vector3(-254,192,16),Vector3(-322,204,21),Vector3(-398,181,17),Vector3(-442,164,14),
	Vector3(-129,-30,18),Vector3(-103,-71,22),Vector3(-66,-110,19),Vector3(13,-166,19),Vector3(87,-222,22),
	Vector3(208,-326,21),Vector3(280,-431,28),Vector3(347,-518,27),Vector3(440,-630,29),Vector3(549,-754,28),
	Vector3(285,-105,19),Vector3(340,-137,23),Vector3(423,-248,27),Vector3(499,-316,27),Vector3(573,-390,26)
]
const ROCKS:=[Vector2(-155,9),Vector2(-182,7),Vector2(-216,3),Vector2(-242,1),Vector2(-282,-3),Vector2(-312,-14),Vector2(-343,-29),Vector2(-386,-64),Vector2(-440,-100),Vector2(-475,-130),Vector2(-538,-166),Vector2(-182,120),Vector2(-205,124),Vector2(-227,128),Vector2(-296,131),Vector2(-344,128),Vector2(-390,116),Vector2(-429,105),Vector2(-493,30),Vector2(-508,4),Vector2(-122,-5),Vector2(-134,-33)]
var rng:=RandomNumberGenerator.new()
var trees:={}
var ground:Node3D
var mat:=ShaderMaterial.new()
var batches:={}
var light_batches:=[]
var proto:={}
var small:={}
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var shades:=PackedVector2Array()
var uv:=PackedVector2Array()
var indices:=PackedInt32Array()
var sample_positions:=PackedVector3Array()

func _appearance() -> void:
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
uniform float night=0.;
uniform bool low_detail=false;
varying vec3 position_m;
varying float species;
varying float seed;
varying vec2 shades;
void vertex(){
	position_m=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	species=UV.x;
	seed=INSTANCE_CUSTOM.r;
	shades=UV2;
	if (!low_detail && UV.x>.5 && UV.x<1.5) {
		VERTEX.x+=.009*UV.y*sin(.91*TIME+.42*position_m.x+.39*position_m.z+seed*6.28);
	}
}
float scatter(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float grain(vec2 p){
	vec2 a=floor(p),b=fract(p); b=b*b*(3.-2.*b);
	return mix(mix(scatter(a),scatter(a+vec2(1,0)),b.x),mix(scatter(a+vec2(0,1)),scatter(a+vec2(1)),b.x),b.y);
}
void fragment(){
	float r=length(VERTEX);
	float haze=smoothstep(110.,740.,r);
	vec2 q=position_m.xz+position_m.y*vec2(.28,.84);
	float fleck=grain(q*2.16);
	float mottled=grain(q*.86);
	vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	float skylight=clamp(.54+.46*dot(NORMAL,up),0.,1.);
	vec3 tint=mix(vec3(.093,.065,.042),vec3(.249,.204,.146),.55*fleck+.45*shades.x);
	vec3 bounce=vec3(.012,.015,.016);
	if (species>1.5){
		float plane=grain(q*.48+seed);
		float vein=smoothstep(.41,.58,grain(q*vec2(1.3,.8)+position_m.y*1.7));
		tint=mix(vec3(.11,.142,.138),vec3(.36,.346,.28),.32*seed+.31*plane+.22*fleck+.15*vein);
		tint*=(.54+.55*shades.x)*(.69+.4*skylight+.16*mottled);
		tint=mix(tint,vec3(.064,.104,.09),.5*(1.-smoothstep(.16,.84,position_m.y)));
		bounce=vec3(.021,.025,.028);
	} else if (species>.5){
		float leaf=grain(q*5.27+1.21*mottled);
		float warmth=clamp(.40*seed+.29*shades.y+.16*fleck+.15*skylight,0.,1.);
		tint=mix(vec3(.028,.10,.082),vec3(.231,.313,.096),smoothstep(.17,.90,warmth));
		tint*=.27+.39*shades.x+.27*skylight+.25*mottled+.21*fleck;
		tint*=1.+(.39*leaf+.35*fleck-.37)*(1.-smoothstep(55.,184.,r));
		tint+=vec3(.042,.048,.011)*smoothstep(.61,.83,.52*leaf+.48*fleck)*skylight;
		NORMAL=normalize(mix(NORMAL,up,.44));
		bounce=vec3(.019,.034,.024)*(.55+.56*skylight);
	}
	ALBEDO=tint*mix(vec3(1.),vec3(.59,.70,.88),haze)*mix(vec3(1.),vec3(.54,.72,.87),night);
	EMISSION=(bounce+vec3(.084,.151,.195)*haze)*(1.-.90*night);
	ROUGHNESS=.89;
}
"""
	mat.shader=shader

# 非对称三维树冠、岩块和风折枝干。每个原型只构建一次。
func _lobe(c:Vector3,r:Vector3,hue:Color,kind:int,n:int,twist:float) -> void:
	var base:=vertices.size()
	for band in 4:
		var y:float=[-.96,-.37,.39,.97][band]
		var w:float=[.12,.98,.80,.13][band]
		for j in n:
			var t:float=TAU*j/n+.25*band+twist
			var taper:=w*(1.+.23*sin(t*3.+twist*4.)+.145*cos(t*5.+float(band)))
			var offset:=Vector3(cos(t)*taper+.14*y,y+(.13 if band in [1,2] else .053)*sin(t*3.+twist),sin(t)*taper-.10*y)
			vertices.append(c+offset*r)
			normals.append((offset/Vector3(maxf(.12,r.x),maxf(.11,r.y),maxf(.12,r.z))).normalized())
			var factor:=.69+.26*(y+.5)+.075*sin(t+twist*3.)
			shades.append(Vector2(factor,hue.g))
			uv.append(Vector2(kind,maxf(.0,c.y+y*r.y)))
			if band>0:
				var a:=base+(band-1)*n+j
				var b:=base+(band-1)*n+(j+1)%n
				indices.append_array([a,b,a+n,b,b+n,a+n])
	for j in range(1,n-1):
		indices.append_array([base,base+j+1,base+j,base+3*n,base+3*n+j,base+3*n+j+1])

func _limb(a:Vector3,b:Vector3,r:float) -> void:
	var k:=vertices.size()
	var d:=(b-a).normalized()
	var u:=d.cross(Vector3.FORWARD).normalized()
	var v:=d.cross(u)
	for j in 5:
		var n:=u*cos(TAU*j/5.)+v*sin(TAU*j/5.)
		vertices.append(a+n*r)
		vertices.append(b+n*r*.52)
		normals.append_array([n,n]);shades.append_array([Vector2.ZERO,Vector2.ONE]);uv.append_array([Vector2.ZERO,Vector2.ZERO])
		var x:=k+j*2
		var z:=k+((j+1)%5)*2
		indices.append_array([x,x+1,z,z,x+1,z+1])

func _prototype(kind:int,coarse:bool=false) -> ArrayMesh:
	vertices.clear(); normals.clear(); shades.clear(); indices.clear(); uv.clear()
	if kind==3:
		_lobe(Vector3(.0,.16,.0),Vector3(1.04,.61,.72),Color("556b68"),2,9,.34)
		_lobe(Vector3(.30,.23,.15),Vector3(.81,.41,.62),Color("889080"),2,7,.05)
	elif kind==2:
		_lobe(Vector3(0,.20,0),Vector3(.73,.34,.51),Color("526e32"),1,7,1.6)
		_lobe(Vector3(.23,.35,.13),Vector3(.40,.28,.38),Color("799444"),1,6,1.)
	else:
		var slender:=kind==1
		var drift:=.022 if slender else .096
		var trunk:=Vector3(drift,.76,.037)
		_limb(Vector3(0,-.08,0),trunk,.028)
		_limb(trunk,Vector3(drift*.8,.99,.016),.013)
		for j in ([0,2,4] if coarse else [0,1,2,3,4,5]):
			var t:float=2.40*j+(.48 if slender else 1.33)
			var level:float=.31+.103*j if slender else .42+.085*j
			var radius:float=(.154 if slender else .242)*(1.-.12*j)
			var elbow:=Vector3(drift*level/.76,level,.037*level/.76)
			var tip:=elbow+Vector3(radius*cos(t),.079+.036*sin(t*2.),radius*sin(t))
			_limb(elbow,tip,.012)
			var hue:=Color("224d43").lerp(Color("638345"),.13+.135*float(j))
			var size:=Vector3(.207,.184,.179) if slender else Vector3(.24,.114,.20)
			if coarse:size*=1.22
			_lobe(tip+Vector3.UP*.067,size*(1.-j*.069),hue,1,4 if coarse else 6,t)
		_lobe(Vector3(drift*.8,.946,.016),Vector3(.113,.152,.124) if slender else Vector3(.169,.105,.153),Color("708f48"),1,6,.5)
	var a:=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_TEX_UV2]=shades;a[Mesh.ARRAY_INDEX]=indices;a[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);mesh.surface_set_material(0,mat)
	return mesh

func _clear(q:Vector2,r:float) -> bool:
	if q.x< -94.:
		for k in range(1,CHANNEL.size()):
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q,CHANNEL[k-1],CHANNEL[k]))<34.+r: return false
	# 码头吊脚楼、进山双路和河道均不种树。
	if q.x> -144. and q.x<266. and q.y> -185.: return false
	if q.x> -75. and absf(q.x+q.y)<57.: return false
	return true

func _place(q:Vector2,kind:int,k:float,spare:bool=false) -> void:
	if not _clear(q,k*.3): return
	var p:=Vector3(q.x,0,q.y)
	p.y=ground.floor_height(p)
	if not is_finite(p.y) or p.y<(.22 if kind==3 else 1.37) or (kind==3 and p.y>4.85): return
	var cell:=Vector2i(floori(q.x/3.),floori(q.y/3.))
	if kind<2:
		if trees.has(cell):return
		trees[cell]=Vector4(p.x,p.y,p.z,k)
	var yaw:=rng.randf_range(0.,TAU)
	var stretch:=Vector3(rng.randf_range(.87,1.2),rng.randf_range(.89,1.15),rng.randf_range(.8,1.14))
	if kind==3:stretch.y*=rng.randf_range(.62,1.16)
	var pose:=Transform3D(Basis(Vector3.UP,yaw).scaled(stretch*k),p)
	var sector:=0 if p.x< -144. else 1
	var key:=kind+4*sector+8*int(spare)
	if not batches.has(key):batches[key]=[]
	batches[key].append(pose)
	sample_positions.append(p)

func grow_on(terrain:Node3D) -> void:
	ground=terrain
	_appearance()
	for i in 4:proto[i]=_prototype(i)
	for i in 2:small[i]=_prototype(i,true)
	rng.seed=513039
	for g:Vector3 in GROVES:
		var center:=Vector2(g.x,g.y)
		var major:=rng.randf_range(4.75,9.12)
		for i in 20:
			var a:=rng.randf()*TAU
			var q:=center+Vector2(cos(a),sin(a)*.71)*g.z*sqrt(rng.randf())
			if i<10:_place(q,1 if rng.randf()<.42 else 0,major*rng.randf_range(.53,1.15),false)
			else:_place(q,2,rng.randf_range(1.12,4.05),i>13)
	for q:Vector2 in ROCKS:
		for i in 11:
			var delta:=Vector2(rng.randfn(0,5.2),rng.randfn(0,2.85))
			_place(q+delta,3,rng.randf_range(.51,2.23),i>7)
	for id:int in batches:
		var items:Array=batches[id]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true;mm.mesh=proto[id%4];mm.instance_count=items.size()
		for i in items.size():
			mm.set_instance_transform(i,items[i]);mm.set_instance_custom_data(i,Color(rng.randf(),0,0,1))
		var draw:=MultiMeshInstance3D.new();draw.name="林带_%02d"%id;draw.multimesh=mm
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if id in [0,1,3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		add_child(draw)
		if id>=8:light_batches.append(draw)
	batches.clear();ground=null

func trunk_at(p:Vector3) -> bool:
	var cell:=Vector2i(floori(p.x/3.),floori(p.z/3.))
	for j in range(-1,2):
		for i in range(-1,2):
			var k:=cell+Vector2i(i,j)
			if not trees.has(k):continue
			var t:Vector4=trees[k]
			if absf(t.y-p.y)<1.8 and Vector2(p.x-t.x,p.z-t.z).length_squared()<pow(.19+.026*t.w,2.):return true
	return false

func set_night(v:float) -> void:
	mat.set_shader_parameter("night",v)

func set_low_detail(on:bool) -> void:
	mat.set_shader_parameter("low_detail",on)
	for branch:Node3D in light_batches:branch.visible=not on
	for m:MultiMeshInstance3D in get_children():
		var id:=str(m.name).get_slice("_",1).to_int()
		if id%4<2:m.multimesh.mesh=small[id%4] if on else proto[id%4]
		if id in [0,1,3]:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
''')
patch=''
for p in FILES+[NEW]:
 a=(S/p).read_text('utf-8').splitlines(keepends=True) if (S/p).is_file() else []
 b=(W/p).read_text('utf-8').splitlines(keepends=True)
 patch+=''.join(difflib.unified_diff(a,b,fromfile='a/'+p.as_posix() if a else '/dev/null',tofile='b/'+p.as_posix(),n=4))
(ROOT/'headland.patch').write_text(patch,'utf-8',newline='\n')
print('Stage ready',len(patch))