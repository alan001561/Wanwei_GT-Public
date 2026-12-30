from far import *
import difflib
guard(128*M)
old=(PLAY/ROPE).read_bytes();assert digest(PLAY/ROPE)=='fa59079c545587513a2ad259b2c9cb28e867cfb4e3ad28993ad1e9f35d94a9da'
a=b'[left,right,left+SIDES,right,right+SIDES,left+SIDES]';b=b'[left,left+SIDES,right,right,left+SIDES,right+SIDES]';assert old.count(a)==1
new=old.replace(a,b);dest=ROOT/'ropework'/ROPE;dest.parent.mkdir(exist_ok=True,parents=True);dest.write_bytes(new)
patch=''.join(difflib.unified_diff(old.decode().splitlines(True),new.decode().splitlines(True),fromfile='a/'+ROPE.as_posix(),tofile='b/'+ROPE.as_posix(),n=4))
(ROOT/'rope.patch').write_bytes(patch.encode());print('rope',digest(dest))
s=(ROOT/'geometry.gd').read_text('utf-8')
s=s.replace('func _initialize() -> void:', '''func inspect_winding(obj) -> Dictionary:
	var out:={"positive":0,"negative":0,"degenerate":0,"min":1.,"max":-1.}
	for i in range(0,obj.indices.size(),3):
		var a:int=obj.indices[i]
		var b:int=obj.indices[i+1]
		var c:int=obj.indices[i+2]
		var raw:Vector3=(obj.points[b]-obj.points[a]).cross(obj.points[c]-obj.points[a])
		var smooth:Vector3=obj.normals[a]+obj.normals[b]+obj.normals[c]
		if raw.length_squared()<1.e-12 or smooth.length_squared()<1.e-12:
			out.degenerate+=1
			continue
		var agreement:=raw.normalized().dot(smooth.normalized())
		if agreement>0.:out.positive+=1
		if agreement<0.:out.negative+=1
		out.min=minf(out.min,agreement);out.max=maxf(out.max,agreement)
	return out

func _initialize() -> void:''')
s=s.replace('var floor_min:=INF','''var plain:=GDScript.new()
		var folder_src:=OS.get_environment("VISUAL_PRIVATE").replace("\\\\","/").get_base_dir().path_join("play/districts/glass_tide/modules/03_streets/dockyard.gd")
		plain.source_code=FileAccess.get_file_as_string(folder_src).replace('extends "joinery.gd"','extends "res://districts/glass_tide/modules/03_streets/joinery.gd"')
		if plain.reload()!=OK:quit(7);return
		var previous=plain.new()
		previous._spare_warp(Vector3(-94.96,1.25,67.69))
		var reference:=Kit.new()
		reference.quad(Vector3(-96,1.25,72),Vector3(-83,1.25,72),Vector3(-83,1.25,56),Vector3(-96,1.25,56),Color.WHITE,8,16)
		var unchanged:bool=previous.points==coil.points and previous.normals==coil.normals and previous.colors==coil.colors and previous.uv==coil.uv and previous.craft==coil.craft
		for i in range(0,coil.indices.size(),3):
			if coil.indices[i]!=previous.indices[i] or coil.indices[i+1]!=previous.indices[i+2] or coil.indices[i+2]!=previous.indices[i+1]:unchanged=false
		var before:=inspect_winding(previous)
		var after:=inspect_winding(coil)
		var deck:=inspect_winding(reference)
		if before.positive!=1500 or after.negative!=1500 or deck.negative!=2 or not unchanged:fails+=1
		report["winding"]={"before":before,"after":after,"deck":deck,"same_attributes_and_triangle_members":unchanged}
		print("WINDING ",report.winding)
		var floor_min:=INF''')
(ROOT/'winding.gd').write_text(s,'utf-8',newline='\n')
s=(ROOT/'pair.gd').read_text('utf-8');a=s.index('\tvar candidate_shader:=');b=s.index('\tgame.queue_free()');s=s[:a]+r'''\tvar baseline_mesh:=current.mesh
	var source:="res://districts/glass_tide/modules/03_streets/dockyard.gd"
	var builder:=GDScript.new()
	builder.source_code=FileAccess.get_file_as_string(source).replace('extends "joinery.gd"','extends "res://districts/glass_tide/modules/03_streets/joinery.gd"').replace("[left,right,left+SIDES,right,right+SIDES,left+SIDES]","[left,left+SIDES,right,right,left+SIDES,right+SIDES]")
	if builder.reload()!=OK or mat!=streets.get("_finish"):
		quit(9);return
	var dummy:=Host.new()
	dummy.material=mat
	var corrected=builder.new()
	corrected.build(dummy,dummy)
	var candidate_mesh:=dummy.geometry.mesh
	dummy.free()
	var src:=baseline_mesh.surface_get_arrays(0)
	var dst:=candidate_mesh.surface_get_arrays(0)
	for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		if src[key]!=dst[key]:quit(10);return
	var count:=0
	for i in range(0,src[Mesh.ARRAY_INDEX].size(),3):
		var left:PackedInt32Array=src[Mesh.ARRAY_INDEX].slice(i,i+3)
		var right:PackedInt32Array=dst[Mesh.ARRAY_INDEX].slice(i,i+3)
		if left!=right:
			count+=1
			if left[0]!=right[0] or left[1]!=right[2] or left[2]!=right[1]:quit(11);return
	if count!=1500:quit(12);return
	var debug_mat:=ShaderMaterial.new()
	debug_mat.shader=Shader.new()
	debug_mat.shader.code="""
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;
varying float up;
void vertex(){up=NORMAL.y;}
void fragment(){
	if(abs(UV2.x-5.)<.45){ALBEDO=FRONT_FACING?vec3(0.,1.,.50+.45*up):vec3(1.,0.,.50+.45*up);}
	else if(abs(UV2.x-8.)<.45){ALBEDO=FRONT_FACING?vec3(.0,.42,1.):vec3(.82,.33,.0);}
	else{ALBEDO=vec3(.12);}
}
"""
	place("mooring")
	var anchor:Transform3D=game.eye.global_transform
	for label in ["faces","clear","rain"]:
		game._apply_sky(4 if label=="rain" else 0)
		game._update_camera(1)
		current.material_override=debug_mat if label=="faces" else null
		var sky=game.get_world_3d().environment
		for step in 2:
			current.mesh=baseline_mesh if step==0 else candidate_mesh
			for _f in range(15):await RenderingServer.frame_post_draw
			if not anchor.is_equal_approx(game.eye.global_transform):quit(13);return
			if label!="faces" and current.get_active_material(0)!=mat:quit(14);return
			var shot:=str(label,"-before" if step==0 else "-after")
			if not capture(shot):quit(15);return
			var record:={"shot":shot,"view":"mooring","position":str(game.eye.global_position),"rotation":str(game.eye.rotation),"fov":game.eye.fov,"sun":str(game.get_node("Sun").global_basis.z),"light":game.get_node("Sun").light_energy,"exposure":sky.tonemap_exposure if sky else 1.,"weather":game.SKIES[game.weather],"rain":mat.get_shader_parameter("rain"),"shader":"FRONT_FACING" if label=="faces" else "original","flipped_faces":1500 if step else 0}
			records.append(record)
			print("ROPE ",record)
	current.mesh=baseline_mesh
	var f:=FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(records,"\t"));f.close()
'''.replace('\\tvar baseline_mesh','\tvar baseline_mesh')+s[b:]
(ROOT/'rope_probe.gd').write_text(s,'utf-8',newline='\n')