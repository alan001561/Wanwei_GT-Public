from prepare import ROOT,STREET,PLAY,check,digest
from pathlib import Path
import json
s=(ROOT/'probe.gd').read_text('utf-8')
host=(ROOT/'geometry.gd').read_text('utf-8').split('class Host')[1].split('func _initialize')[0]
s=s.replace('var game','class Host'+host+'\nvar game',1)
a=s.index('\tvar looks :=');b=s.index('\tgame.queue_free()')
method='''	var streets:=game.island.get_module_by_id("03") as Node3D
	var current:=streets.find_child("MooringTimbersAndStone",true,false) as MeshInstance3D
	var mat:=current.mesh.surface_get_material(0) as ShaderMaterial
	var candidate_shader:=mat.shader
	var candidate_mesh:=current.mesh
	var source:=OS.get_environment("VISUAL_PRIVATE").replace("\\\\","/").get_base_dir().path_join("source/districts/glass_tide/modules/03_streets")
	var raw:=FileAccess.get_file_as_string(source.path_join("joinery.gd"))
	var baseline_shader:=Shader.new()
	baseline_shader.code=raw.split('"""')[1]
	var builder:=GDScript.new()
	builder.source_code=FileAccess.get_file_as_string(source.path_join("dockyard.gd")).replace('extends "joinery.gd"','extends "res://districts/glass_tide/modules/03_streets/joinery.gd"')
	if builder.reload()!=OK or baseline_shader.code.length()<3000 or mat!=streets.get("_finish"):
		print("PAIR FAIL setup")
		quit(10)
		return
	var dummy:=Host.new()
	dummy.material=mat
	var original=builder.new()
	original.build(dummy,dummy)
	var baseline_mesh:=dummy.geometry.mesh
	if original.indices.size()!=32512*3 or candidate_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()!=34012*3:
		print("PAIR FAIL geometry")
		quit(11)
		return
	dummy.free()
	var params:={}
	for key in ["timber_d","timber_n","timber_r","slate_d","slate_n","slate_r","quay_d","quay_n","quay_r","stall_lamps","night","rain"]:
		params[key]=mat.get_shader_parameter(key)
	var looks:=["harbor","dock","low"]
	for label in looks:
		place(label)
		var anchor: Transform3D = game.eye.global_transform
		for step in 4:
			var old:=step==0 or step==3
			mat.shader=baseline_shader if old else candidate_shader
			current.mesh=baseline_mesh if old else candidate_mesh
			for key in params:
				if params[key]!=null: mat.set_shader_parameter(key,params[key])
			var warmup:=48
			for _f in range(warmup): await RenderingServer.frame_post_draw
			var rec:={"view":label,"step":step,"variant":"before" if old else "after","position":str(game.eye.global_position),"rotation":str(game.eye.rotation),
				"fov":game.eye.fov,"weather":game.weather,"weather_name":game.SKIES[game.weather],"low":game.low,
				"sun":str(game.get_node("Sun").global_basis.z),"resolution":str(root.get_texture().get_size()),
				"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
				"godot":Engine.get_version_info().string,"msaa":root.msaa_3d,"warmup":warmup,
				"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				"triangles":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"start_usec":Time.get_ticks_usec()}
			var sample:=PackedFloat64Array()
			var last:=Time.get_ticks_usec()
			for i in 240:
				await RenderingServer.frame_post_draw
				var finish:=Time.get_ticks_usec()
				sample.append((finish-last)/1000.0)
				last=finish
			rec["frames"]=Array(sample)
			sample.sort()
			rec["median_ms"]=(sample[119]+sample[120])*.5
			rec["p95_ms"]=sample[227]
			rec["p99_ms"]=sample[237]
			print("PAIR ",label," ",step," ",rec.variant," draws=",rec.draws," tris=",rec.triangles," p50=",rec.median_ms," p95=",rec.p95_ms)
			if not anchor.is_equal_approx(game.eye.global_transform):
				print("PAIR FAIL camera")
				quit(4)
				return
			records.append(rec)
		var file:=FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
		if file==null: quit(3);return
		file.store_string(JSON.stringify(records,"\\t"))
		file.close()
	mat.shader=candidate_shader
	current.mesh=candidate_mesh
'''
s=s[:a]+method+s[b:]
(ROOT/'pair.gd').write_text(s,encoding='utf-8',newline='\n')
p=ROOT/'launch.py';t=p.read_text('utf-8')
t=t.replace("'clay','move','preview'","'clay','move','preview','pair'").replace("if action!='perf':", "if action not in ('perf','pair'):")
t=t.replace("str(ROOT/'probe.gd')", "str(ROOT/('pair.gd' if action=='pair' else 'probe.gd'))")
t=t.replace("args+=['--check-only','--script',str(ROOT/('pair.gd' if action=='pair' else 'probe.gd'))]", "args+=['--check-only','--script',str(ROOT/'pair.gd')]")
p.write_text(t,'utf-8',newline='\n')
p=ROOT/'bench.py';t=p.read_text('utf-8').replace("'clay','move','preview'","'clay','move','preview','pair'")
p.write_text(t,'utf-8',newline='\n')