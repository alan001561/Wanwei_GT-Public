extends SceneTree

const Kit = preload("res://districts/glass_deep/21_mossdelta/21_mesh.gd")

func _initialize() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(Kit.PATH+"21_craft.gdshader")
	var files := DirAccess.get_files_at(Kit.PATH+"craft/")
	var n := 0
	var tris := 0
	var titles := {}
	var errors := 0
	for file in files:
		if not file.ends_with(".m21"): continue
		var key := file.trim_prefix("21_").trim_suffix(".m21")
		var a = Kit.new()
		var m = a.unpack(key,material)
		if not m is ArrayMesh: errors+=1; continue
		var bounds:AABB = m.get_aabb()
		var ok:bool = a.points.size()==a.colors.size() and a.points.size()==a.normals.size() and a.points.size()==a.uv.size() and bounds.has_volume() and bounds.is_finite()
		for i in a.faces:
			if i<0 or i>=a.points.size(): ok=false
		for normal in a.normals:
			if absf(normal.length()-1.0)>.0005: ok=false
		if not ok: errors+=1
		print("21_",key,"   顶点 ",a.points.size(),"  面 ",a.faces.size()/3,"  包围 ",bounds,"  校验 ",ok)
		n+=1
		tris+=a.faces.size()/3
		titles[key.trim_suffix("_lo")]=true
	print("去重 ", titles.size(),"  简化版在内 ",n,"  三角面 ",tris,"  结构异常 ",errors)
	quit(0 if n>=33 and errors==0 else 1)
