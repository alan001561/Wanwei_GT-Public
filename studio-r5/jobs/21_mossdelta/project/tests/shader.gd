extends SceneTree
## 只检查资源载入与接口，不建立图形设备，不能推断真实驱动编译和色彩。
const Kit = preload("res://districts/glass_deep/21_mossdelta/21_mesh.gd")
func _initialize() -> void:
	var errors:=0
	for key in ["veil","craft","current"]:
		var s:Shader=load(Kit.PATH+"21_"+key+".gdshader")
		if s==null:errors+=1;continue
		var source:=s.code
		var list:=s.get_shader_uniform_list()
		var keys:=[]
		for entry in list:keys.append(entry.name)
		var req:Dictionary={"veil":["dusk","speed","opacity"],"craft":["dusk","low","flood"],"current":["dusk","low","flood","falls"]}
		for f in req[key]:
			if not source.contains(" "+f+" ") and not source.contains(" "+f+"="):errors+=1
			if not keys.is_empty() and f not in keys:errors+=1
		if source.count("{")!=source.count("}") or source.count("(")!=source.count(")"):errors+=1
		print("21_",key,"   着色器文本 ",source.length()," 字，当前后端可列举参数 ",keys)
	print("界面结果 ",DisplayServer.get_name(),"  异常 ",errors,"。未做 GPU 编译或渲染。")
	quit(0 if errors==0 else 1)
