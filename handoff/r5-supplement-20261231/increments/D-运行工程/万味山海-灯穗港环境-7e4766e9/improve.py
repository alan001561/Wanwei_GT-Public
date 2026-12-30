from pathlib import Path
root=Path(__file__).parent
p=root/'land_test.gd';s=p.read_text('utf-8');s=s.replace('var ws=game.get_world_3d().direct_space_state','''# 让受检区域完整落入原 Streamer 的 3×3 可碰撞分块。
	game._place(Vector3(-350,8,-96),game.VIEW,1.,-.03)
	game.island.set_focus(Vector3(-350,8,-96))
	for step in 8:await physics_frame
	var ws=game.get_world_3d().direct_space_state''').replace('"ray contact "+str(ray_count,ray_error)','"ray contact "+str(ray_count,"/",eligible," ",ray_error)');p.write_text(s,'utf-8',newline='\n')
p=root/'build_far.py';s=p.read_text('utf-8')
a=s.index('\tvar fold:=sin');b=s.index('\tvar top:=0.',a)
s=s[:a]+'''\tvar fold:=sin(.058*p.x-.046*p.y)+.55*sin(.103*p.x+.073*p.y)
	var flute:=sin(.167*p.x+.09*p.y+.6*fold)+.56*sin(.114*p.x-.178*p.y)
	var warped:=p+Vector2(9.*sin(.027*p.y+.021*p.x)+3.5*fold+1.35*flute,8.*sin(.041*p.x+.023*p.y)+3.1*fold-2.27*flute)
'''+s[b:]
s=s.replace('var radius:=delta.length()/summit.z','''var radius:=(delta.length()*.77+.23*maxf(absf(delta.y),absf(delta.x)))/summit.z''')
s=s.replace('var rise:=summit.w*(1.-smoothstep(.014,1.,radius))*(1.-.21*radius)','''var rise:=summit.w*pow(maxf(.0,1.-radius),1.16)*(1.+.4*radius)''')
s=s.replace('var ridge:=(top+.215*saddle)*(1.+.056*fold+.032*sin(.156*p.x-.083*p.y))','''var ridge:=(top+.29*saddle)*(1.+.079*fold+.044*flute-.028*absf(fold-flute))
	var bench:=sin(.51*ridge+.057*p.x+.029*p.y)
	ridge+=minf(ridge*.062,1.5)*bench''')
a=s.index('\tfloat haze = smoothstep');b=s.index('\t\tfloat correction =',a)
s=s[:a]+'''\tfloat haze = smoothstep(110.,740.,reach);
	if (dressed && path<.99 && reach>24.) {
		vec2 side=vec2(.82*p.x-.57*p.y,.57*p.x+.82*p.y);
		float ridges=mottling(side*vec2(.031,.013)+.004*island.y);
		float fold=mottling(vec2(.073*p.x+.023*p.y,.037*p.y-.031*p.x)+.024*island.y+1.22*ridges);
		vec2 t=side*vec2(.18,.105)+vec2(.19,.074)*island.y+fold*1.56;
		float scree=mottling(t+wash*.75);
		float brush=low_detail ? wash : mottling(.67*p+.25*island.y+vec2(.63,-.37)*scree);
		float sharp=1.-smoothstep(.29,1.18,pixel);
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
'''+s[b:]
s=s.replace('vec3(.64,.80,.95),haze','vec3(.59,.70,.88),haze').replace('vec3(.064,.144,.173)*haze','vec3(.089,.156,.20)*haze')
s=s.replace('var colors:=PackedColorArray()','var shades:=PackedVector2Array()')
s=s.replace('varying float seed;','varying float seed;\nvarying vec2 shades;').replace('seed=INSTANCE_CUSTOM.r;', 'seed=INSTANCE_CUSTOM.r;\n\tshades=UV2;')
a=s.index('\tvec3 tint=COLOR.rgb;');b=s.index('\tROUGHNESS=.89;',a)
s=s[:a]+'''\tfloat r=length(VERTEX);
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
		float warmth=clamp(.40*seed+.29*shades.y+.16*fleck+.15*skylight,0.,1.);
		tint=mix(vec3(.028,.10,.082),vec3(.231,.313,.096),smoothstep(.17,.90,warmth));
		tint*=.33+.39*shades.x+.27*skylight+.25*mottled+.21*fleck;
		NORMAL=normalize(mix(NORMAL,up,.44));
		bounce=vec3(.019,.034,.024)*(.55+.56*skylight);
	}
	ALBEDO=tint*mix(vec3(1.),vec3(.59,.70,.88),haze)*mix(vec3(1.),vec3(.54,.72,.87),night);
	EMISSION=(bounce+vec3(.084,.151,.195)*haze)*(1.-.90*night);
'''+s[b:]
s=s.replace('colors.append(Color(hue.r*factor,hue.g*factor,hue.b*factor))','shades.append(Vector2(factor,hue.g))').replace('colors.append_array([Color("493b29"),Color("806044")])','shades.append_array([Vector2.ZERO,Vector2.ONE])').replace('colors.clear()','shades.clear()').replace('a[Mesh.ARRAY_COLOR]=colors','a[Mesh.ARRAY_TEX_UV2]=shades')
s=s.replace('var drift:=.045 if slender else .18','var drift:=.022 if slender else .096').replace('var t:=2.40*j+.48','var t:=2.40*j+(.48 if slender else 1.33)').replace('var size:=Vector3(.212,.184,.186) if slender else Vector3(.248,.123,.217)','var size:=Vector3(.207,.184,.179) if slender else Vector3(.24,.114,.20)')
s=s.replace('var yaw:=rng.randf_range(-.89,.89) if kind==0 else rng.randf_range(0.,TAU)','var yaw:=rng.randf_range(0.,TAU)').replace('var major:=rng.randf_range(6.1,10.5)','var major:=rng.randf_range(4.75,9.12)').replace('for i in 15:', 'for i in 20:').replace('i<9:_place','i<10:_place').replace(',i in [6,7,8])',',false)').replace('rng.randf_range(1.35,4.35),i>12','rng.randf_range(1.12,4.05),i>13').replace('rng.randf_range(.44,2.81)','rng.randf_range(.51,2.23)')
s=s.replace('var taper:=w*(1.+.14*sin(t*3.+twist*4.)+.115*cos(t*5.+float(band)))','var taper:=w*(1.+.23*sin(t*3.+twist*4.)+.145*cos(t*5.+float(band)))')
s=s.replace('draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF','draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if id in [0,1,3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF')
s=s.replace('for branch:Node3D in light_batches:branch.visible=not on','''for branch:Node3D in light_batches:branch.visible=not on
	for m:MultiMeshInstance3D in get_children():
		var id:=str(m.name).get_slice("_",1).to_int()
		if id in [0,1,3]:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON''')
p.write_text(s,'utf-8',newline='\n')