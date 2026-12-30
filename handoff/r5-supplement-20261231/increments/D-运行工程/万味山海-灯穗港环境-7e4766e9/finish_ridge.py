from pathlib import Path
root=Path(__file__).parent
p=root/'build_far.py';s=p.read_text('utf-8')
s=s.replace('float m=clamp(.38*ridges+.26*fold+.23*scree+.13*brush,0.,1.);','''// 降低投影到亚像素的细纹频率，谷地保留大面积树色和云影。
		float blend=smoothstep(.53,2.25,pixel);
		float greenbelt=smoothstep(-145.,60.,p.x);
		brush=mix(brush,.5,.74*blend+.19*greenbelt);
		scree=mix(scree,fold,.34*blend+.18*greenbelt);
		float m=clamp(.38*ridges+.26*fold+.23*scree+.13*brush,0.,1.);''')
s=s.replace('vec3 cape=mix(mix(strand_color,massif,rock*.79),upland,dry);','''vec3 cape=mix(mix(strand_color,massif,rock*.79),upland,dry);
		vec3 canopy=mix(vec3(.052,.133,.107),vec3(.183,.26,.136),smoothstep(.18,.81,.62*ridges+.38*fold));
		canopy=mix(canopy,vec3(.159,.194,.177),smoothstep(.042,.27,slope));
		cape=mix(cape,canopy,dry*min(.92,.28*blend+greenbelt*(.36+.38*blend)));
		cape=mix(cape,vec3(.111,.161,.144),dry*greenbelt*haze*.49);''')
s=s.replace('vec3(.089,.156,.20)*haze', 'vec3(.094,.164,.214)*haze')
s=s.replace('float warmth=clamp(.40*seed+.29*shades.y+.16*fleck+.15*skylight,0.,1.);','''float leaf=grain(q*5.27+1.21*mottled);
		float warmth=clamp(.40*seed+.29*shades.y+.16*fleck+.15*skylight,0.,1.);''')
s=s.replace('tint*=.33+.39*shades.x+.27*skylight+.25*mottled+.21*fleck;','''tint*=.27+.39*shades.x+.27*skylight+.25*mottled+.21*fleck;
		tint*=1.+(.39*leaf+.35*fleck-.37)*(1.-smoothstep(55.,184.,r));
		tint+=vec3(.042,.048,.011)*smoothstep(.61,.83,.52*leaf+.48*fleck)*skylight;''')
s=s.replace('var proto:={}', 'var proto:={}\nvar small:={}')
s=s.replace('func _prototype(kind:int) -> ArrayMesh:', 'func _prototype(kind:int,coarse:bool=false) -> ArrayMesh:')
s=s.replace('for j in 6:\n\t\t\tvar t:=2.40*j', 'for j in ([0,2,4] if coarse else [0,1,2,3,4,5]):\n\t\t\tvar t:float=2.40*j')
s=s.replace('var level:=.31+.103*j','var level:float=.31+.103*j').replace('var radius:=(.154 if slender', 'var radius:float=(.154 if slender')
s=s.replace('_lobe(tip+Vector3.UP*.067,size*(1.-j*.069),hue,1,6,t)', '''if coarse:size*=1.22
			_lobe(tip+Vector3.UP*.067,size*(1.-j*.069),hue,1,4 if coarse else 6,t)''')
s=s.replace('for i in 4:proto[i]=_prototype(i)','for i in 4:proto[i]=_prototype(i)\n\tfor i in 2:small[i]=_prototype(i,true)')
s=s.replace('if id in [0,1,3]:m.cast_shadow=', 'if id%4<2:m.multimesh.mesh=small[id%4] if on else proto[id%4]\n\t\tif id in [0,1,3]:m.cast_shadow=')
s=s.replace('var hue:=Color("224d43").lerp(Color("638345"),.13+.135*j)','var hue:=Color("224d43").lerp(Color("638345"),.13+.135*float(j))')
p.write_text(s,'utf-8',newline='\n')
p=root/'land_test.gd';s=p.read_text('utf-8');s=s.replace('if not m in cap.light_batches:light+=tri','')
s=s.replace('for m:Node3D in cap.light_batches:expect(not m.visible,"low LOD")','''for m:Node3D in cap.light_batches:expect(not m.visible,"low LOD")
	for m:MultiMeshInstance3D in cap.get_children():
		if m.visible:light+=m.multimesh.instance_count*m.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	expect(light>0 and light<full*.62,"coarse mesh budget")''');p.write_text(s,'utf-8',newline='\n')